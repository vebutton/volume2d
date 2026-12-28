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
