# iperf-tools

[Русский](README.md) · [Download 4.9.0](https://github.com/Kichiro72/iperf-tools/releases/latest) · [Changelog](CHANGELOG.en.md)

A Windows console interface for iperf3. Run clients and servers, repeat measurements and save results without typing commands each time.

## Getting started

1. Download `iperf-tools-v4.9.0.bat` from the [release](https://github.com/Kichiro72/iperf-tools/releases/tag/v4.9.0).
2. Place a working `iperf3.exe` and its required DLLs next to the BAT, or select the EXE path in the app.
3. Run the BAT and choose a language.

Requires Windows and Windows PowerShell 5.1. iperf3 is not included. Tested on Windows 11 with iperf3 3.21 and 3.22.2.

## Features

- Client and server sections with new, repeat and edit actions for each.
- Run in the current window or a separate one. Client and server settings are independent; both use separate windows by default.
- Additional iperf3 arguments, including UDP, parallel streams and bidirectional tests.
- A compact measurement summary and optional saving of the original output to a file.
- Russian and English interfaces, with Dracula, Nord and GitHub Light themes. Nord is the default.
- Named client and server profiles: save, run, edit, rename and delete.
- Optional measurement history with repeat and result viewing actions.
- An iperf3 path setting and server port availability checks.

## Controls

Press an item number in the main menu without Enter. In forms, Enter accepts the suggested value and Esc goes back. During a test, Q or Esc stops iperf3. After a measurement, S saves the result, P opens profile saving, and Enter or Esc skips saving.

iperf3 output and system errors retain their original language.

## Profiles

Main menu item 7 opens profiles, item 8 opens history, and item 9 opens options. Client and server profiles appear in separate sections. Press a profile number to run it.

Save a profile after a test or from the last settings through the profiles menu. You can edit settings before saving. Enter after the name writes the profile; an existing name within the same role requires replacement confirmation. Russian names are supported.

Running a profile updates the last settings for its role. The saved profile changes only through an explicit edit. If individual entries are damaged, valid profiles remain available to run, while writes are blocked until the damage is resolved.

## History

History is off by default. Enable it in Options → Test history. Separate test windows inherit the setting when launched.

History retains the last 100 measurements: time, settings, summary and an output excerpt. From an entry you can repeat a test, create a profile or view its result. If the result file is unavailable or has changed, the retained excerpt of the selected measurement is shown.

Saving a file with S works independently of history. Disabling history preserves existing entries; history does not delete manually saved result files.

## Settings and result files

Files are stored in `%LOCALAPPDATA%\iperf-tools`:

| File or folder | Contents |
| --- | --- |
| `preferences.json` | Language, theme, window modes and history setting |
| `client.json`, `server.json` | Last launch settings |
| `profiles.json` | Named client and server profiles |
| `history.json` | Measurement history |
| `iperf3.path` | Selected iperf3 path |
| `log` | Saved results |

The saved EXE path is checked first, followed by the BAT folder and `PATH`. Candidates that fail to run are skipped. You can change the path in options.

With `--logfile`, iperf3 manages the result file; the wrapper does not offer a second save.

## Development

The wrapper uses [ESnet iperf3](https://github.com/esnet/iperf). iperf3 source code and changes are available in the [upstream repository](https://github.com/esnet/iperf) and [releases](https://github.com/esnet/iperf/releases).

Tested with iperf3 **3.21** (a full local network run) and **3.22.2** (targeted TCP, UDP, bidirectional tests, `--json-stream`, history, and interoperability with 3.21 in both directions).

[Testing](docs/TESTING.en.md) · [Report a bug](https://github.com/Kichiro72/iperf-tools/issues)
