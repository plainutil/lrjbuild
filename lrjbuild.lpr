program LrjBuild;

{$mode objfpc}{$H+}
{$codepage utf8}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF}
  Interfaces,
  Forms,
  Classes,
  SysUtils,
  Controls,
  StdCtrls,
  ExtCtrls,
  ComCtrls,
  Menus,
  Buttons,
  Dialogs,
  Grids,
  ActnList,
  ImgList,
  CheckLst,
  ValEdit,
  Spin,
  ColorBox,
  EditBtn,
  PrintersDlgs,
  printer4lazarus,
  LfmToLrjGenerator,
  RichMemo,
  SpellChecker,
  Translate,
  ConfigManager,
  AppDialogs,
  FormGrip,
  LocalizeMenu,
  TagEdit;

var
  Generator: TLfmToLrjGenerator;
  LfmFileName: string;
begin
  Application.Initialize;

  RegisterClasses([
    // Standard LCL classes
    TAction, TActionList, TApplicationProperties, TEdit, TImage, TLabel, TListBox, TMainMenu, TMemo, TMenuItem,
    TOpenDialog, TPageControl, TPanel, TPopupMenu, TSaveDialog, TSelectDirectoryDialog, TShape, TSpeedButton,
    TSplitter, TStatusBar, TStringGrid, TTabSheet, TImageList, TGroupBox, TButton, TCheckBox, TSpinEdit,
    TEditButton, TScrollBox, TComboBox, TCheckListBox, TValueListEditor, TFontDialog, TTimer, TFlowPanel,
    TTrayIcon, TColorBox, TTrackBar, TColorDialog, TRadioGroup, TTabControl, TPageSetupDialog, TPrintDialog,


    // Third-party components
    TRichMemo, TSpellChecker, TTranslate, TConfigManager, TAppDialogs, TFormGrip, TTagEdit, TLocalizeMenu]);

  ExitCode := 0;

  if ParamCount <> 1 then
  begin
    WriteLn('Usage: LfmToLrj.exe <file.lfm>');
    ExitCode := 1;
  end
  else
  begin
    LfmFileName := ParamStr(1);

    Generator := TLfmToLrjGenerator.Create;
    try
      try
        Generator.Execute(LfmFileName);
        WriteLn('LRJ generated successfully');
      except
        on E: Exception do
        begin
          WriteLn(StdErr, 'Error: ', E.Message);
          ExitCode := 2;
        end;
      end;
    finally
      Generator.Free;
      LfmFileName := string.Empty;
    end;
  end;
end.
