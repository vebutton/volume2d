# volume2d

A macOS menu bar volume control that replaces the one-dimensional slider with a square
pad: vertical movement nudges the volume, horizontal position sets how fine the control
is. It is also an experiment in local-LLM software development. All code in this repo is
written by a local coding model working from requirements tracked in Plane, and every
snag along the way is logged.

- [docs/requirements.md](docs/requirements.md): what the app does, split into epics and work items
- [docs/pipeline.md](docs/pipeline.md): how requirements become merged code, and who does what
- [docs/lab-notebook.md](docs/lab-notebook.md): what worked and what broke
- [TODO.md](TODO.md): planning task register
- [CLAUDE.md](CLAUDE.md): context for AI-assisted requirements work

## Building and running

The repository is one Swift package: the pad component (`VolumePad`) and the thin macOS menu
bar app that shows it (`VolumePadApp`).

```sh
swift test                 # the pad's tests and the app shell's; also builds the app
swift run VolumePadApp     # the menu bar app
```

The app puts an icon in the menu bar and no icon in the Dock. Clicking the icon drops the pad
down; clicking anywhere else closes it; Quit in the panel (or ⌘-Q) leaves the app. It needs a
logged-in GUI session — the menu bar is not there over SSH. The pad shows a fixed opening
volume until system volume arrives with requirement C2. `Scripts/build-app.sh` builds just the
app and says where its binary came out.
