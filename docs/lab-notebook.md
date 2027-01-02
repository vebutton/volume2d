# Lab notebook

The learning is a main deliverable. Log every snag: a spec too vague, the model choking
on an item, the orchestrator dropping a task, Plane friction, a human slip. Also log
every escalation to Claude. Newest entries at the bottom.

**Categories:** spec · model limit · tooling · orchestrator · Plane · human

| Date | Plane item / task | What happened | Category | Fix | Suggested process change |
|---|---|---|---|---|---|
| 2027-01-02 | VOL-12 (C2) system volume connection | The item flagged as likeliest to stall did not stall: built in one sitting, all 4 automated test cases pass against a fake device (`swift test`, 50 tests). Friction was all CoreAudio detail — the first build failed twice (`kAudioDevicePropertyNumberOfChannels` is not a device property in this SDK, so channel elements are probed instead; a `CFString` out-parameter would not bridge inside a `?.` chain) — and the write path was then checked on this host's real default output device by writing back the level it had just read, so nothing audible moved; the operator's two-device check is still open. Two decisions the item left to the builder that are correctness, not style: a device needs a third state besides "can be set"/"cannot" (no default output device at all, or the pad blames a missing device for having no volume control), and which CoreAudio element/scope to use (master scalar, else the average of the channels, because one pad drives the whole device). | spec | Added `SystemVolumeCapability` with the third state and documented the scope choice in code comments; `Package.swift` untouched — `#if os(macOS)` around the CoreAudio file keeps the package buildable off-Apple. | For ⚠ items that touch an OS API, say which states the interface must distinguish and which API scope to use, so the builder invents less and a reviewer has something to check against. |
