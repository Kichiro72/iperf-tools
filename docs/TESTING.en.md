# Testing

[Русский](TESTING.md) · [Home](../README.en.md)

Run the automated checks in Windows PowerShell 5.1 from the repository root:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests/Test-Summary.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests/Test-Interface.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests/Test-History.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests/Test-Profiles.ps1
```

The first suite checks output parsing and summaries for TCP, UDP and bidirectional tests. The second covers translations, format placeholders, settings and server state. Results are written to `tests/results`. GitHub Actions runs the same checks.

These tests do not run network measurements or replace window and keyboard testing on Windows.

## Manual checks

Network checks require a working iperf3. Use `127.0.0.1` and an available port to avoid relying on an external network.

1. Run a server and a short client test. Repeat with the client and server in the current window and in separate windows.
2. Stop an idle server, an active server and a client using Q and Esc. Check that no iperf3 processes remain.
3. Save completed and interrupted measurements; also check skipping a save and the log contents.
4. Check repeat and edit actions, an occupied port and an invalid EXE path.
5. Change the language, theme and window modes, then restart the app.
6. Check UDP, IPv6, `--bidir` and `--logfile` if your iperf3 build supports them.

## 4.8.0 coverage

Before release, the working build was tested on Windows 11 with iperf3 3.21: current and separate windows, stopping, saving, port conflicts and settings write failures. Automated checks are repeated for the file with the final version number.

Closing a window with its close button should be checked separately. Child process cleanup uses a Windows Job Object; if unavailable, the app warns and continues in fallback mode.

Profile checks cover writes, edits, deletion, cross-process conflicts, damaged entries and results screen restoration. Before 4.8.0, a full local network run and profile window checks with Russian names were completed; subsequent changes received targeted checks. Clipboard paste and held keys in Windows Terminal have not been separately tested.

## 4.9.0 checks

Added history checks for the enable setting, cross-process writes, damaged entries, size limits, `json-stream`, shared file ranges and changes to a saved file. Tests cover log truncation during reading, deferred client exit status and the 16 MiB range boundary. Oversized or unavailable ranges use the retained excerpt.

History received targeted local network tests with iperf3 3.22.2. A full network run was performed earlier on the development branch; subsequent fixes received separate targeted checks. Automated checks are repeated for the release BAT. Held keys and clipboard paste in Windows Terminal have not been separately tested.
