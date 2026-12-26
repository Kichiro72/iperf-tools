# iperf-tools

English | [Русский](README.md)

A Windows console interface for **iperf3**, with Russian and English UI.

Current stable version: **4.6.0** — [iperf-tools-v4.6.0.bat](iperf-tools-v4.6.0.bat).

## Features

- Run a client or a server, with a separate server window.
- Repeat and edit the last client test.
- Enter options manually or pick common options from a list.
- Check server ports and select an alternative when a port is busy.
- IPv4, IPv6, TCP, UDP, reverse and bidirectional tests.
- Compact summaries, including separate bidirectional results.
- Save results with clear interrupted/truncated output notices.
- Remember your language and console color theme.

## Getting started

1. Put the BAT beside your `iperf3.exe` and its required DLLs. You can also select the executable at startup.
2. Run the BAT.
3. On first launch, select **2 — English**. Language selection is remembered.
4. Choose a test. The default server port is `5201`.

The iperf executable and DLLs are not included. The application was tested with Windows PowerShell 5.1 and iperf 3.21.

## Menu and controls

| Item | Action |
|---|---|
| 1 | New client test |
| 2 | Server in a separate window |
| 3 | Repeat the last client test |
| 4 | Edit the last test |
| 5 | Options: language and appearance |

Items 3 and 4 require a saved client. Esc returns to the previous input field or to the menu. Enter accepts a default or retains the current value when editing. In the options input field, `?` opens the picker and `-` clears the options.

During a test, Q or Esc stops iperf. After a test, S saves the result; Enter or Esc skips saving. Russian-layout equivalents are also recognized.

**Options → Language** switches the UI. **Options → Appearance** offers Classic (yellow on dark gray), Dark (gray on black), and Light (black on white). Themes change console colors, not Windows Terminal settings. New server windows inherit their parent's active language and theme.

The wrapper's UI and saved-result notices are translated. Raw iperf output and operating-system exception messages retain their original language.

## Stored data

- Last client: `%LOCALAPPDATA%\iperf-tools\client.json`.
- Remembered executable: `%LOCALAPPDATA%\iperf-tools\iperf3.path`.
- Language/theme: `%LOCALAPPDATA%\iperf-tools\preferences.json`.
- Results: the `log` folder beside the selected `iperf3.exe`.

Result files retain the original iperf output. When `--logfile` is supplied, iperf manages that file and the wrapper does not offer a duplicate save.

## Tests

These tests do not require iperf or send network traffic:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests/Test-Summary.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests/Test-Interface.ps1
```

They run 28 checks covering summaries, both languages, formatting, preferences and concurrent writes. Output goes to the ignored `tests/results/` directory. A further 40 checks were run locally, including 11 full-console scenarios with real iperf; see [the testing report](docs/TESTING.md).

Stopping is forceful, so interrupted JSON may be incomplete. The retained output buffer is limited to about 4 MiB of character data. Partial text summaries show the last available interval. A persistent JSON server cannot always confirm its active measurement when stopped, so potentially stale statistics are not presented as current.

Profiles, test history and autosave are planned for 4.7.0 and are not implemented yet. See [the roadmap](ROADMAP.md). Version 4.5.2 remains available through its tag and release.
