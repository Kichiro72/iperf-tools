# Changelog

[Русский](CHANGELOG.md)

## 4.9.0

- Added measurement history with repeat, create profile and view result actions. Enable it in options; it is off by default.
- Added support for streaming JSON and multiple measurements in a shared result file. Viewing an entry shows the selected test's result.
- Improved handling of damaged entries, locked files and long-running server sessions.

## 4.8.0

- Added client and server profiles with save, run, edit, rename and delete actions.
- Save a profile after a test or from the last settings. Replacement confirmation shows both sets of settings.
- Fixed Russian name input and restoration of the results screen after saving a profile.
- Nord is now the default theme. Existing theme selections are preserved.

## 4.7.0

- The main menu now has client and server sections, each with repeat and edit actions for the last launch.
- Clients and servers can run in the current window or a separate one, with independent settings.
- Refreshed the interface, added Dracula, Nord and GitHub Light themes, and an iperf3 path setting.
- Simplified stopping tests and saving results. Logs now live alongside settings.
- Fixed summaries for TCP, UDP and bidirectional tests; improved handling of startup failures, occupied ports and settings write errors.

## 4.6.0

- Added Russian and English interfaces, first-run language selection and an options menu.
- Language and appearance settings persist between runs.

## 4.5.2

- Fixed measurement summaries, including bidirectional tests and different bitrate units.
- Refined the behavior when stopping an idle server.
