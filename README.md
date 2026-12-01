# LrjBuild

[![Lazarus](https://img.shields.io/badge/Lazarus-4.8-orange.svg)](http://www.lazarus-ide.org/)
[![Free Pascal](https://img.shields.io/badge/Free%20Pascal-3.2.2-blue.svg)](https://www.freepascal.org/)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](https://opensource.org/licenses/MIT)

**LrjBuild** is a command-line utility for Lazarus that generates a binary Lazarus resource file (`.lrj`) from a textual form description (`.lfm`).

It runs the very same conversion pipeline that the Lazarus IDE uses when saving a form, so the resulting `.lrj` file is exactly the one the IDE would have produced for that form.

```bash
lrjbuild <path/to/YourForm.lfm>
```

The `.lrj` file is created right next to the source `.lfm` file.

## Table of Contents

- [LrjBuild](#lrjbuild)
  - [Table of Contents](#table-of-contents)
  - [Overview](#overview)
  - [Features](#features)
  - [How It Works](#how-it-works)
  - [Installation](#installation)
    - [Requirements](#requirements)
    - [From source](#from-source)
    - [Prebuilt binary](#prebuilt-binary)
  - [Usage](#usage)
    - [Example](#example)
  - [Exit Codes](#exit-codes)
  - [Development](#development)
  - [License](#license)

## Overview

Lazarus keeps the layout of every form as a binary resource (`.lrj`) that lives next to the human-readable `.lfm` file. Whenever you save a form in the Lazarus IDE, the IDE converts the textual `.lfm` representation into this binary stream and writes it out.

**LrjBuild** brings that same engine to the command line. Give it a path to an `.lfm` file and it will generate the matching `.lrj` file, exactly as the IDE would have.

The generated file is a faithful reproduction of the IDE output:

- Converts the textual `.lfm` format into the Lazarus binary resource stream (`LRSObjectTextToBinary`).
- Resolves the root component class and streams the form in design-time mode.
- Writes the component out through the standard Lazarus resource writer (`LRSObjectWriter`).
- Collects design-time translatable strings (`TTRANSLATESTRING`) into the same JSON payload used by Lazarus (`version`, `strings` with `hash`, `name`, `sourcebytes` and `value`).

## Features

- **IDE-identical output** - reuses the official Lazarus resource reader/writer pipeline instead of inventing a new format.
- **Simple CLI** - a single argument with the path to the `.lfm` file is enough.
- **Design-time fidelity** - uses design-time component streaming with the same root-class resolution and event handling as the IDE.
- **Full binary support** - includes the `QWord` handling required by newer Free Pascal versions.
- **Translatable strings** - gathers string properties into the canonical Lazarus JSON structure.
- **Sidecar output** - creates `<name>.lrj` next to the source file and overwrites an existing one.
- **Cross-platform** - implemented with Lazarus / Free Pascal; no OS-specific code.

## How It Works

1. The tool checks that the given `.lfm` file exists.
2. The textual LFM is converted into a Lazarus binary resource stream with `LRSObjectTextToBinary`.
3. The root component class is resolved from the binary stream.
4. The root component is instantiated in design-time mode and read back through the LRS reader, with the same custom component-class lookup and event filtering used by the IDE.
5. The component is written out through the LRS writer using a custom object writer with full `QWord` support.
6. A writer callback collects all `TTRANSLATESTRING` properties into the Lazarus JSON format.
7. The resulting resource is saved as a `.lrj` file next to the original `.lfm`.

## Installation

### Requirements

- [Lazarus](http://www.lazarus-ide.org/) 4.8 or later with Free Pascal 3.2.2, or any recent Lazarus / Free Pascal toolchain with the LCL.

### From source

1. Open `lrjbuild.lpi` in Lazarus.
2. Build the project.

### Prebuilt binary

A ready-to-use `lrjbuild.exe` is provided for convenient out-of-the-box usage.

## Usage

```bash
lrjbuild <path/to/YourForm.lfm>
```

The tool accepts exactly one argument - the path to a `.lfm` file.

```bash
# Generates MyForm.lrj next to MyForm.lfm
lrjbuild MyForm.lfm
```

```bash
# Generates forms/MyForm.lrj next to forms/MyForm.lfm
lrjbuild forms/MyForm.lfm
```

### Example

```console
$ lrjbuild MyForm.lfm
LRJ generated successfully
```

If something goes wrong:

```console
$ lrjbuild Missing.lfm
Error: LFM file not found: Missing.lfm
```

## Exit Codes

| Code | Meaning                                                      |
| ---- | ------------------------------------------------------------ |
| `0`  | Success                                                      |
| `1`  | Usage error - the `.lfm` path was not provided             |
| `2`  | Runtime error - e.g. file not found or no strings found     |

## Development

The project is written in Object Pascal and built with the Lazarus IDE / Free Pascal compiler.

- Main program: `lrjbuild.lpr`
- Generator unit: `lfmtolrjgenerator.pas`

## License

Released under the [MIT License](LICENSE) - Copyright (c) 2026 Alexander Tverskoy.