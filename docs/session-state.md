# Session State — Archaeology

> Backward-looking detail: thread-by-thread work, decisions and reasoning, ruled-out
> paths, commits. The forward-looking brief lives in CLAUDE.md -> Session State.
> Consult this file on demand when depth is needed.

## 2026-12-28 — Project setup

**Done**
- Wrote CLAUDE.md, docs/requirements.md (5 epics, 12 items: A1–E2), docs/pipeline.md,
  docs/lab-notebook.md, TODO.md.
- Created public repo github.com/vebutton/volume2d. Initial commit bd2e254 (T-PROJ-01).

**Decisions**
- **No code is generated in this Claude project**, including starter code and tests.
  All code comes from the orchestrator + builder, working from Plane. Reason: avoid two
  sources of coding guidelines fighting each other. Builder infra is the infra project's remit.
- **Requirements live in Plane items** (description, acceptance criteria, test cases),
  not in repo task files. This departs from the process advisor's "Plane holds status only"
  advice; flagged in TODO.md §3.
- **TODO.md is the planner's register only.** App work items live in Plane.
- **Track 1 (REQS):** repo + all epics/items in Plane, with only A1 (/A2) at full TDD
  depth and marked ready. The rest get refined after A1's first run. The done-test is the
  infra project confirming the orchestrator can code from A1 (T-REQS-04).
- Public repo; infra specifics made generic in committed files, real names in CLAUDE.local.md.

**Ruled out**
- An `AGENTS.md`, a task-file template (`tasks/`) and a Claude-written skeleton/golden tests
  were drafted, then removed: they belong to the infra project.

## 2026-12-28 — Repo protection and Plane setup

**Done**
- `main` protected with the same rules as the infra project's sandbox, Issues off, repo added to
  the builder's PAT (T-PROJ-02). `temp/` gitignored.
- Created the Plane project Volume2D (VOL): epics VOL-1 to VOL-5, items VOL-6 (A1) to VOL-19 (E2).
  Operator approved the drafts (T-REQS-02).
- Got answers from the infra project, the Plane host project and the process advisor (T-REQS-01).

**Decisions**
- **Requirements stay in Plane.** The operator wants them in a Jira-style tracker, not the repo.
- **No skeleton and no pre-written tests.** Earlier evidence for a skeleton came from small models.
  Assume the current model can manage until it shows it can't. A1 sets up the Swift package.
- **Ask siblings few, open questions**, so that asking doesn't force a design on them. Proceed
  until blocked.
- **`Todo` = approved by the operator.** The Plane host project suggested it also mean
  "dependencies merged". Not adopted: the orchestrator is meant to work out the order.
- **Fine gain is exactly 0.2**, so it can be tested.
- **Two feel checks, not three.** Axis lock is judged in the drag check.
- **Added requirements:** a way to quit the app (C1); fingers up always raises the volume (D2).
- **E1 depends on E2.** A manual item only stops work that depends on it, so without this the
  keep-or-junk stop had no effect.
- **A1 (VOL-6) approved for building** and moved to `Todo`.

## 2026-12-28 — A1 started, pickup rules changed

- Docs PR #1 opened. The infra project reported its preparation done, and A1's PR #2
  was open by the end of the day, not yet reviewed.
- The infra project replaced two earlier answers, citing an operator decision that the orchestrator
  keeps going and reports rather than waiting: `Backlog` items are now buildable, and a dependency
  no longer has to be merged first. It asked for A3 to leave `Backlog`, since A3 isn't ready.
- After three failed runs the orchestrator opens a draft PR and moves on. It comments on items but
  never edits them, and adds missing work to `Backlog`.
- Claude proposed the `Draft` state, finishing A3 and correcting the docs. The operator stopped for
  the day before deciding. Nothing was changed in Plane.

## 2026-12-29 — A1 merged, roles in Plane settled

**Done**
- Added the `Draft` state (in Plane's "backlog" group, so match it by name) and moved A3 into it.
  It is the only item marked not ready.
- Reviewed A1's PR #2 and recommended merging. The operator merged PR #1 and PR #2.

**A1 review findings (for the lab notebook)**
- One builder run, no follow-ups. Package setup caused no failed builds. Elapsed time not recorded.
- All six test cases present with the item's exact values: none weakened or missing. The test file
  was edited once before the first test run. There is one commit, so git shows no test history.
- Independent check: five deliberate faults, all caught. The planner machine has no Xcode, so the
  test code ran through a stand-in for XCTest. The real `swift test` pass comes from the referee.
- Builder's choice: a geometric curve, with a gain of about 0.45 at the middle of the pad.
- Model named in the PR: Qwen3.8-Flash-Next.
- This was the easiest item, so it doesn't settle the skeleton or locked-test questions.

**Decisions**
- Roles in Plane, agreed by the operator: this project owns its backlog, the infra project owns how
  the orchestrator works, and the Plane host project runs Plane as a service.

## 2026-12-30 — A1 closed in Plane

- The operator reported that the orchestrator finished its A1 update. Checked in Plane: VOL-6 is
  `Done` (2026-12-29) and assigned to an account other than the operator's. Its comments and PR
  link were not checked.
- T-REQS-04 stays open until the orchestrator picks up an item from Plane by itself.
- Offered but not started: the lab notebook and pipeline corrections, and A3's event lists.
