unit LfmToLrjGenerator;

{$mode objfpc}{$H+}
{$codepage utf8}

interface

uses
  Forms,
  Classes,
  SysUtils,
  Controls,
  TypInfo,
  LResources,
  LazUTF8;

type
  TTranslateStringItem = record
    Name: string;
    Value: string;
  end;

  TTranslateStrings = class
  private
    FList: array of TTranslateStringItem;
    function CalcHash(const S: string): cardinal;
    function GetSourceBytes(const S: string): string;
    function GetValue(const S: string): string;
  public
    destructor Destroy; override;
    procedure Add(const AName, AValue: string);
    function Count: integer;
    function Text: string;
  end;

  TLRJGrubber = class
  private
    FGrubbed: TTranslateStrings;
    FWriter: TWriter;
    FRootClassName: string;
    FRuntimeRootClassName: string;
  public
    constructor Create(TheWriter: TWriter; const ARootClassName, ARuntimeRootClassName: string);
    destructor Destroy; override;
    procedure Grub(Sender: TObject; const Instance: TPersistent; PropInfo: PPropInfo; var Content: string);
    property Grubbed: TTranslateStrings read FGrubbed;
    property Writer: TWriter read FWriter;
  end;

  TLfmToLrjGenerator = class
  private
    FRootClassResolved: boolean;
    procedure FindComponentClass(Reader: TReader; const AClassName: string; var ComponentClass: TComponentClass);
  public
    procedure Execute(const ALfmFilename: string);
    procedure IgnoreEvent(Reader: TReader; Instance: TPersistent; PropInfo: PPropInfo; const AEventName: string;
      var Handled: boolean);
  end;

implementation

type
  TLRJComponent = class(TComponent)
  public
    procedure SetDesigning(Value: boolean);
  end;

  // Adds the missing QWord support required by newer FPC versions.
  TLRJObjectWriter = class(TLRSObjectWriter)
  public
    procedure WriteUInt64(Value: QWord); override;
  end;

procedure TLRJComponent.SetDesigning(Value: boolean);
begin
  inherited SetDesigning(Value);
end;

procedure TLRJObjectWriter.WriteUInt64(Value: QWord);
begin
  // Use the same compact representation as the FPC binary writer.
  if Value <= QWord(High(int64)) then
    WriteInteger(int64(Value))
  else
  begin
    WriteValue(vaQWord);
    WriteInt64Content(int64(Value));
  end;
end;

function JsonEscape(const S: string): string;
var
  I: integer;
  C: cardinal;
begin
  Result := string.Empty;

  for I := 1 to Length(S) do
  begin
    C := Ord(S[I]);

    case C of
      8: Result := Result + '\b';
      9: Result := Result + '\t';
      10: Result := Result + '\n';
      12: Result := Result + '\f';
      13: Result := Result + '\r';
      34: Result := Result + '\"';
      92: Result := Result + '\\';
      else
        if C < 32 then
          Result := Result + '\u' + HexStr(C, 4)
        else
          Result := Result + S[I];
    end;
  end;
end;

function TTranslateStrings.CalcHash(const S: string): cardinal;
var
  G: cardinal;
  I: longint;
begin
  Result := 0;

  for I := 1 to Length(S) do
  begin
    Result := Result shl 4;
    Inc(Result, Ord(S[I]));

    G := Result and ($F shl 28);

    if G <> 0 then
    begin
      Result := Result xor (G shr 24);
      Result := Result xor G;
    end;
  end;

  if Result = 0 then
    Result := $FFFFFFFF;
end;

function TTranslateStrings.GetSourceBytes(const S: string): string;
var
  I: integer;
begin
  Result := string.Empty;

  for I := 1 to Length(S) do
  begin
    Result := Result + IntToStr(Ord(S[I]));

    if I <> Length(S) then
      Result := Result + ',';
  end;
end;

function TTranslateStrings.GetValue(const S: string): string;
var
  I: integer;
  U: unicodestring;
  C: cardinal;
begin
  Result := string.Empty;
  U := UTF8Decode(S);

  for I := 1 to Length(U) do
  begin
    C := Ord(U[I]);

    case C of
      8: Result := Result + '\b';
      9: Result := Result + '\t';
      10: Result := Result + '\n';
      12: Result := Result + '\f';
      13: Result := Result + '\r';
      34: Result := Result + '\"';
      92: Result := Result + '\\';
      else
        if C < 32 then
          Result := Result + '\u' + HexStr(C, 4)
        else if C >= 127 then
          Result := Result + '\u' + HexStr(C, 4)
        else
          Result := Result + char(C);
    end;
  end;
end;

destructor TTranslateStrings.Destroy;
begin
  SetLength(FList, 0);
  inherited Destroy;
end;

procedure TTranslateStrings.Add(const AName, AValue: string);
begin
  SetLength(FList, Length(FList) + 1);

  with FList[High(FList)] do
  begin
    Name := AName;
    Value := AValue;
  end;
end;

function TTranslateStrings.Count: integer;
begin
  Result := Length(FList);
end;

function TTranslateStrings.Text: string;
var
  I: integer;
  R: TTranslateStringItem;
begin
  Result := string.Empty;

  if Length(FList) = 0 then
    Exit;

  Result := '{"version":1,"strings":[' + LineEnding;

  for I := Low(FList) to High(FList) do
  begin
    R := FList[I];

    Result := Result + '{"hash":' + IntToStr(CalcHash(R.Value)) + ',"name":"' + JsonEscape(R.Name) +
      '","sourcebytes":[' + GetSourceBytes(R.Value) + '],"value":"' + GetValue(R.Value) + '"}';

    if I < High(FList) then
      Result := Result + ',' + LineEnding
    else
      Result := Result + LineEnding;
  end;

  Result := Result + ']}' + LineEnding;
end;

constructor TLRJGrubber.Create(TheWriter: TWriter; const ARootClassName, ARuntimeRootClassName: string);
begin
  inherited Create;

  FGrubbed := TTranslateStrings.Create;
  FWriter := TheWriter;
  FRootClassName := ARootClassName;
  FRuntimeRootClassName := ARuntimeRootClassName;

  FWriter.OnWriteStringProperty := @Grub;
end;

destructor TLRJGrubber.Destroy;
begin
  FGrubbed.Free;
  inherited Destroy;
end;

procedure TLRJGrubber.Grub(Sender: TObject; const Instance: TPersistent; PropInfo: PPropInfo; var Content: string);
var
  LRSWriter: TLRSObjectWriter;
  Path: string;
begin
  if not Assigned(Instance) then
    Exit;

  if not Assigned(PropInfo) then
    Exit;

  if SysUtils.CompareText(PropInfo^.PropType^.Name, 'TTRANSLATESTRING') <> 0 then
    Exit;

  if (SysUtils.CompareText(Instance.ClassName, 'TMENUITEM') = 0) and (Content = '-') then
    Exit;

  if Writer.Driver is TLRSObjectWriter then
  begin
    LRSWriter := TLRSObjectWriter(Writer.Driver);
    Path := LRSWriter.GetStackPath;

    // Restore the original root class name from the LFM file.
    if SameText(Copy(Path, 1, Length(FRuntimeRootClassName)), FRuntimeRootClassName) and
      ((Length(Path) = Length(FRuntimeRootClassName)) or (Path[Length(FRuntimeRootClassName) + 1] = '.')) then
      Path := FRootClassName + Copy(Path, Length(FRuntimeRootClassName) + 1, MaxInt);
  end
  else
    Path := Instance.ClassName + '.' + PropInfo^.Name;

  FGrubbed.Add(LowerCase(Path), Content);
end;

procedure TLfmToLrjGenerator.IgnoreEvent(Reader: TReader; Instance: TPersistent; PropInfo: PPropInfo;
  const AEventName: string; var Handled: boolean);
begin
  Handled := True;
end;

procedure TLfmToLrjGenerator.FindComponentClass(Reader: TReader; const AClassName: string; var ComponentClass: TComponentClass);
var
  PersistentClass: TPersistentClass;
begin
  PersistentClass := GetClass(AClassName);

  // Substitute the unknown root form class with TForm.
  if (PersistentClass = nil) and not FRootClassResolved then
  begin
    PersistentClass := TForm;
    FRootClassResolved := True;
  end;

  if PersistentClass = nil then
    raise EClassNotFound.CreateFmt('Component class not registered: %s', [AClassName]);

  if not PersistentClass.InheritsFrom(TComponent) then
    raise EClassNotFound.CreateFmt('Class is not a component: %s', [AClassName]);

  ComponentClass := TComponentClass(PersistentClass);
end;

procedure TLfmToLrjGenerator.Execute(const ALfmFilename: string);
var
  LfmStream: TFileStream;
  Component: TComponent;
  Writer: TWriter;
  Grubber: TLRJGrubber;
  OutputStream: TFileStream;
  WriterStream: TMemoryStream;
  LrjFilename: string;
  OutputText: string;
  Reader: TReader;
  BinStream: TMemoryStream;
  DestroyDriver: boolean;
  RootClassName: string;
  RootClass: TComponentClass;
  IsInherited: boolean;
  PreviousWriterClass: TLRSObjectWriterClass;
begin
  if not FileExists(ALfmFilename) then
    raise Exception.CreateFmt('LFM file not found: %s', [ALfmFilename]);

  Component := nil;
  Writer := nil;
  Grubber := nil;
  WriterStream := nil;
  DestroyDriver := False;

  LfmStream := TFileStream.Create(ALfmFilename, fmOpenRead or fmShareDenyNone);

  try
    FRootClassResolved := False;

    BinStream := TMemoryStream.Create;
    try
      // Convert textual LFM into Lazarus binary stream.
      LRSObjectTextToBinary(LfmStream, BinStream);
      BinStream.Position := 0;

      // Resolve the root component class.
      RootClassName := GetClassNameFromLRSStream(BinStream, IsInherited);

      RootClass := nil;
      FindComponentClass(nil, RootClassName, RootClass);

      if RootClass = nil then
        raise EClassNotFound.CreateFmt('Component class not registered: %s', [RootClassName]);

      // Create the root component in design-time mode.
      Component := RootClass.NewInstance as TComponent;
      Component.Create(nil);
      TLRJComponent(Component).SetDesigning(True);

      BinStream.Position := 0;

      // Create the Lazarus resource reader.
      Reader := CreateLRSReader(BinStream, DestroyDriver);
      try
        Reader.Root := Component;
        Reader.Owner := nil;
        Reader.Parent := nil;
        Reader.OnFindComponentClass := @FindComponentClass;
        Reader.OnSetMethodProperty := @IgnoreEvent;

        Reader.BeginReferences;
        try
          Reader.Driver.BeginRootComponent;
          Component := Reader.ReadComponent(Component);
          Reader.FixupReferences;
        finally
          Reader.EndReferences;
        end;
      finally
        Reader.Free;
      end;
    finally
      BinStream.Free;
    end;

    if Component = nil then
      raise Exception.Create('Unable to load LFM component');

  finally
    LfmStream.Free;
  end;

  try
    // Create the LRS writer using the custom driver.
    WriterStream := TMemoryStream.Create;

    PreviousWriterClass := LRSObjectWriterClass;
    LRSObjectWriterClass := TLRJObjectWriter;
    try
      Writer := CreateLRSWriter(WriterStream, DestroyDriver);
    finally
      LRSObjectWriterClass := PreviousWriterClass;
    end;

    // Collect translatable properties during component streaming.
    Grubber := TLRJGrubber.Create(Writer, RootClassName, Component.ClassName);

    Writer.WriteDescendent(Component, nil);

    if Grubber.Grubbed.Count = 0 then
      raise Exception.Create('No translatable strings found');

    OutputText := Grubber.Grubbed.Text;
    LrjFilename := ChangeFileExt(ALfmFilename, '.lrj');

    // Overwrite the existing LRJ file.
    OutputStream := TFileStream.Create(LrjFilename, fmCreate);
    try
      if OutputText <> string.Empty then
        OutputStream.WriteBuffer(OutputText[1], Length(OutputText));
    finally
      OutputStream.Free;
    end;

  finally
    Grubber.Free;

    if Assigned(Writer) then
    begin
      if DestroyDriver then
        Writer.Driver.Free;
      Writer.Free;
    end;

    WriterStream.Free;
    Component.Free;
  end;
end;

end.
