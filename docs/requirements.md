# volume2d — Requirements

The spec that Plane items and task files are written against. Requirement IDs (A1…E2)
are stable. Plane items reference them. Open questions live in
[TODO.md §3](../TODO.md#3-open-questions), not here.

## Track 1 — Repo and requirements in Plane (REQS)

The app requirements below become Plane epics and items (format: `docs/pipeline.md`).
Once in Plane, the items are the live requirements; this doc stays the concept baseline.
All code, including tests, comes from the builder.

---

## The app

### Behavior (settled)

| Decision | Reason |
|---|---|
| **2D pad: vertical = volume, horizontal = sensitivity** (right = coarse, left = fine). | Fast travel and fine tuning in one gesture. |
| **Relative volume.** Vertical movement nudges the volume from its current level, scaled by sensitivity. Finger position never maps to a volume level. | With absolute mapping, moving left at the top of the pad would make the volume jump. |
| **Axis lock.** Horizontal movement never changes volume. Vertical changes apply only once left/right movement settles. | Sliding from top-right to far-left-middle to fine-tune must not lower the volume on the way. |
| **Mac first, real system volume, menu bar icon that drops down the pad.** | The real use case, and the natural home for a volume control on a Mac. |
| **The pad is a standalone reusable component** (Swift package), separate from the thin Mac app that connects it to system volume. | iOS apps can't set system volume, so a portable version would control in-app audio. This split makes later publishing easy. |
| **On-pad feedback:** volume level, plus sensitivity grid lines that get closer together toward the left. | Shows what's happening. Helps feel checks. |
| **Math in pure functions, unit-tested. A human checks the feel.** | The local model can test math. It can't judge feel. |
| **Fixed tuning in v1:** right edge covers the full range in about one pad-height swipe; left edge about 1/5 of that. Adjustable settings are a separate optional item (E1). | Something usable fast, with a natural follow-on. |
| **Each input is its own item:** drag, trackpad, arrow keys. All feed the same functions. | Small, testable items. Trackpad is expected to be the main input. |

### Work items

Size: **S** small, well specified · **M** fits Qwen with a tight spec · **⚠** may be
beyond Qwen. Owner is Qwen unless noted.

#### Epic A — Core math (pure, no UI)

**A1. Sensitivity mapping** (S)
- Map horizontal position (0 = left, 1 = right) to a gain factor.
- *Acceptance:* 1.0 → coarse gain (full range in one pad-height swipe). 0.0 → about 1/5
  of that. Monotonic in between. Out-of-range input clamps. Constants live in one place.
- *Tests:* both endpoints, monotonic sweep, clamping.

**A2. Volume delta function** (S)
- `newVolume = f(currentVolume, verticalDelta, sensitivityPosition)`, clamped to 0…1.
- *Acceptance:* up raises, down lowers. The same delta at the left edge changes volume
  about 1/5 as much as at the right. Zero delta → unchanged. Never outside 0…1.
- *Tests:* table-driven cases, clamping at both ends, a full right-edge swipe covers about
  0→1, up/down symmetry.

**A3. Axis-lock gesture classifier** (M)
- A pure state machine over `(dx, dy, timestamp)` events that classifies each event as
  sensitivity adjustment or volume adjustment.
- *Acceptance:* no volume change while horizontal movement dominates. Vertical changes
  start only after horizontal movement settles (fixed threshold + dwell constants). A
  pure vertical drag acts immediately. Diagonal jitter during a horizontal move produces
  no volume change.
- *Tests:* scripted sequences: top-right → far-left-middle then down; pure vertical;
  noisy diagonal; quick reversals.
- *Note:* the item most likely to need tuning at the feel check.

#### Epic B — Reusable pad control

**B1. Pad view (rendering)** (S)
- A square view drawing volume level, sensitivity grid (denser toward the left) and a
  position marker, all from a state model.
- *Acceptance:* no system dependencies. Lives in the package.
- *Tests:* state-to-layout tests (grid spacing decreases right→left). A preview harness for a human visual check.

**B2. Control state and output API** (S)
- Holds volume and sensitivity state, consumes events, emits clamped volume via a
  callback or binding. Knows nothing about system audio.
- *Acceptance:* packaged separately from the app. Accepts an initial volume. Drivable without UI.
- *Tests:* synthetic events in, expected volume sequence out.

#### Epic C — Mac app shell

**C1. Menu bar item and drop-down pad** (S)
- Status item that shows the pad in a popover. No Dock icon. Clicking outside dismisses.
- *Tests:* manual check (operator). Optional UI smoke test.

**C2. System volume adapter** (M ⚠)
- Read and set the default output device's volume. Show the current level when the pad opens.
- *Acceptance:* moving the pad changes the real volume. Changes made elsewhere (media
  keys, Control Center) show when the pad opens. Devices with no software volume get a
  clear message, not a silent failure.
- *Tests:* unit tests against a mock behind a protocol. Manual integration test on two output devices.
- *Flag:* CoreAudio's C APIs are fiddly. Try Qwen first. A stall is a planned
  escalation candidate. Log the outcome either way.

#### Epic D — Inputs (separate items, all feeding A2 + A3)

**D1. Click-and-drag** (S): drag drives sensitivity and volume with axis lock.
*Tests:* synthetic events, then a **feel check (operator)**.

**D2. Trackpad two-finger scroll** (M): same behavior as drag. Momentum handling is
decided at build time and documented. *Tests:* scroll-delta sequences including momentum
phases, then a **feel check (operator)**, weighted heavily since this is the main input.

**D3. Arrow keys** (S): left/right step sensitivity; up/down step volume by an amount
scaled by sensitivity. *Tests:* the left-edge step is smaller than the right-edge step.

#### Epic E — Follow-ons

**E1. Adjustable tuning settings** (S, optional): coarse gain, fine gain, maybe dwell
time, persisted, with defaults equal to the v1 constants. *Tests:* persistence
round-trip; A2 tests rerun with non-default gains.

**E2. Keep-or-junk evaluation** (operator, manual): use the pad for a few days after
D1–D3, then decide. **A hard stop for the orchestrator.**

**Count:** 5 epics, 12 items (11 coding, 1 optional; 1 manual evaluation), plus 2–3
manual feel-check items (after D1, D2, and A3 tuning) owned by the operator.

### Technical constraints
- macOS 27, Apple Silicon. Swift. CoreAudio on the default output device.
- The builder must build and test natively on macOS. In a Linux container only Epic A compiles.
- The local model can't see the UI. Visual items rely on state-based tests plus human checks.
- No security-sensitive code, no network, no user data beyond optional settings.
- Distribution: personal use. No App Store, no notarization in v1.

### Out of scope for v1
- iPad / iPhone versions; publishing the component
- Per-app volume, output switching, mute
- Global hotkey, launch at login
- Self-hosted Git (stays on GitHub)
- Mirroring Plane items into the repo
