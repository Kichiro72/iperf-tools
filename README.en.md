# iperf-tools

[Русский](README.md) · [Download 4.7.0](https://github.com/Kichiro72/iperf-tools/releases/latest) · [Changelog](CHANGELOG.en.md)

A Windows console interface for iperf3. Run clients and servers, repeat measurements and save results without typing commands each time.

## Getting started

1. Download `iperf-tools-v4.7.0.bat` from the [release](https://github.com/Kichiro72/iperf-tools/releases/tag/v4.7.0).
2. Place a working `iperf3.exe` and its required DLLs next to the BAT, or select the EXE path in the app.
3. Run the BAT and choose a language.

Requires Windows and Windows PowerShell 5.1. iperf3 is not included. Tested on Windows 11 with iperf3 3.21.

## Features

- Client and server sections with new, repeat and edit actions for each.
- Run in the current window or a separate one. Client and server settings are independent; both use separate windows by default.
- Additional iperf3 arguments, including UDP, parallel streams and bidirectional tests.
- A compact measurement summary and optional logging of the original output.
- Russian and English interfaces, with Dracula, Nord and GitHub Light themes.
- An iperf3 path setting and server port availability checks.

## Controls

Press an item number in the main menu without Enter. In forms, Enter accepts the suggested value and Esc goes back. During a test, Q or Esc stops iperf3. After a measurement, S saves the result; Enter or Esc skips saving.

iperf3 output and system errors retain their original language.

## Settings and logs

Files are stored in `%LOCALAPPDATA%\iperf-tools`:

| File or folder | Contents |
| --- | --- |
| `preferences.json` | Language, theme and window modes |
| `client.json`, `server.json` | Last launch settings |
| `iperf3.path` | Selected iperf3 path |
| `log` | Saved results |

The saved EXE path is checked first, followed by the BAT folder and `PATH`. Candidates that fail to run are skipped. You can change the path in options.

With `--logfile`, iperf3 manages the log; the wrapper does not offer a second save.

## Development

[Testing](docs/TESTING.en.md) · [Report a bug](https://github.com/Kichiro72/iperf-tools/issues)
