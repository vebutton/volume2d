# volume2d — Project Context for Claude Code

> Read automatically at the start of every session. **Claude is the requirements author
> here, never the coder.** No code is generated in this Claude project: not app code,
> not starter code, not tests. All code comes from the orchestrator + OpenCode/Qwen,
> working from requirements in Plane.

## User
The operator: an experienced builder running a set of related "software factory"
projects to learn how far a local-LLM coding stack can go. This is the operator's first
requirements-driven, TDD-coded, significant local-LLM project. Committed files never
name the user or their employer; both live in `CLAUDE.local.md`.

## This Project
Two outcomes, judged separately. A dropped app can still be a successful pipeline run,
and the reverse is true too.

- **The experiment:** a local model writes all the code. The orchestrator picks up
  Plane items and hands them to OpenCode + Qwen on the build host. Claude turns the
  concept into Plane epics and items with testable acceptance criteria and test cases,
  sizes them for a ~27B model, reviews PRs against acceptance criteria when asked,
  monitors how the app is going, and keeps an honest record of what works and what breaks.
- **The app:** a macOS menu bar app that replaces the 1-D volume slider with a square
  pad. Vertical movement nudges system volume *relative to its current level*.
  Horizontal position sets sensitivity (right = coarse, left = fine). An axis lock
  stops sideways movement from changing volume. The pad is a reusable component, and a
  thin Mac app wires it to system volume. Keep it or junk it after a hands-on trial.

- **Full requirements (the source for Plane items):** [docs/requirements.md](docs/requirements.md)
- **How the pipeline runs (roles, Plane item format, sizing):** [docs/pipeline.md](docs/pipeline.md)
- **Lab notebook (every snag):** [docs/lab-notebook.md](docs/lab-notebook.md)
- **Task register (planner work only):** [TODO.md](TODO.md). App work items live in
  **Plane**. Read TODO.md before planning any work.
- **Internal details:** `CLAUDE.local.md` (gitignored, read it every session). Hosts,
  sibling project names, Plane access, GitHub/PAT details.

## Input / Output
- **Input:** the handoff in `collateral/` (one-time), the operator's direction, Plane
  status, builder PRs and the orchestrator's reports.
- **Output:** Plane epics and items (requirements, acceptance criteria, test cases),
  PR reviews against those criteria, lab notebook entries, process notes.

## Interface
Claude Code CLI in this repo. The orchestrator and builder run on the build host. The
operator merges every PR.

## Key Integrations
- **Plane** (self-hosted) via its MCP server. One Plane project: Volume2D. **The
  requirements home**: each item carries its own description, acceptance criteria and test cases.
- **GitHub**: public repo, branch-protected, Issues **off** (Plane is the only queue).
  The repo holds code (from the builder), these docs and the lab notebook.
- **Orchestrator + OpenCode/Qwen**: owned by the infra sibling project (see `CLAUDE.local.md`).

## Tech / Tooling
- **App stack (from the concept):** Swift on macOS 27 / Apple Silicon, pad as a Swift
  package, thin menu bar app, CoreAudio. Everything else (project layout, SwiftUI/AppKit
  split, build/test commands, coding guidelines, `AGENTS.md`) is **the infra project's
  and the builder's to decide**. Don't write or propose coding guidelines here.
- No language tooling in this Claude project. Nothing to install.

## How to Work With This User
- **No code here. Ever.** If something seems to need code, it becomes a Plane item or
  a question for the infra project.
- **Ask, don't reinvent.** Orchestrator/builder infra, Plane hosting and process advice
  each belong to a sibling project (named in `CLAUDE.local.md`). Route those questions
  there as open questions. Don't design answers here.
- **The pipeline is an experiment. Question it.** Say "this item is too big for Qwen",
  "Plane is overkill here" or "this step is in the wrong place" when it's true. The
  operator is new to this way of working and wants an honest opinion, not deference.
- Direct and concise. Briefly say why before doing anything non-trivial.
- Draft Plane items for operator approval before creating them (until decided otherwise).

---

## Tracks

### Track 1 — Repo and requirements in Plane (REQS)
- **Objective:** the GitHub repo exists (public, protected, Issues off) and the Plane
  project holds all 5 epics and their items. A1 (and maybe A2) are written to full TDD
  depth and marked ready. The rest are drafted and get refined after A1's first run shows
  what a good item needs.
- **Status:** Repo done. All epics and items are in Plane. A1 is built, merged and `Done`. Left: the
  orchestrator picks up an item from Plane by itself (T-REQS-04).
- **Depends on:** Nothing. This is the first track.

**Further tracks:** None yet. Likely next: monitoring the builder's first runs and
refining items from what they show. Add it only when agreed.

---

## Environment
First started: CLI
Date: 2026-12-28

---

## Session State

> Forward-looking only. Archaeology lives in `docs/session-state.md`. Task state lives in `TODO.md`.

**Last:** 2026-12-30. A1 (VOL-6) is complete: built, reviewed, merged (PR #2), and set to `Done` in
Plane by the orchestrator, its first supervised Plane job. A3 (VOL-8) is in `Draft`; the other
items are in `Backlog`. The last session's docs are on branch `docs/a1-results`, in a PR for the
operator to merge.

**Next session — pick up here (one thing at a time, few questions):**
1. Cold start. Re-read CLAUDE.md and CLAUDE.local.md. Check that the `docs/a1-results` PR is
   merged, then start new docs work on a fresh branch from `main`.
2. Offered, not yet approved: one docs PR that records A1's results in `docs/lab-notebook.md`
   (findings are in `docs/session-state.md`, 2026-12-29) and corrects `docs/pipeline.md`
   (TODO.md section 5, "New pickup rules").
3. Offered, not yet approved: write A3's exact event lists for the operator's review. A3 stays in
   `Draft` until approved. B2, C2, D1 to D3 and E1 wait on it. A2, B1 and C1 can be built now.

**Pickup rules (these override `docs/pipeline.md` until it is corrected):**
- `Draft` = requirements not ready. `Backlog` = ready enough to build. `Todo` = build first.
- The orchestrator moves the items it builds: `In Progress` at the start, `Done` after the operator
  merges. It skips epics and operator-owned items.
- It builds on unmerged PRs and past pending feel checks, and stops at E2.
- This project owns what items say, their order and what is ready. It doesn't run the orchestrator.

**Continuity reminders:**
- `main` takes changes only through PRs, docs included. The operator merges.
- Move an item to `Todo`, or out of `Draft`, only when the operator approves that specific item.
- Requirement IDs (A1…E2) in `docs/requirements.md` are stable. Plane assigns its own
  identifiers, so each Plane item names its requirement ID.
- Once items are in Plane, Plane is the live requirements source. `docs/requirements.md`
  stays the concept-level baseline. Don't let the two drift: update Plane, and only touch
  the doc for concept-level changes.

**Session continuity:** Next session is a cold start. Sessions are never re-entered.
End-of-session updates cover this brief, `docs/session-state.md`, `TODO.md` and the lab notebook.
