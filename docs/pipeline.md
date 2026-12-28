# The pipeline, as actually run

How work moves from requirement to merged code for volume2d. **This is an experiment.**
When the process changes, update this file first.

Builder infra, coding conventions and Plane hosting each belong to a sibling project.
Where something below is marked *(ask: infra project)* or similar, the answer comes from
there. Don't invent it here.

## Roles

| Actor | Does | Doesn't |
|---|---|---|
| **Claude** (this repo) | Writes Plane epics and items with testable acceptance criteria and test cases; sizes and splits items for a ~27B model; reviews PRs against acceptance criteria when asked; monitors progress; keeps the lab notebook; proposes process changes | Write any code: app, starter, tests or coding guidelines |
| **Orchestrator** | Picks up ready Plane items, hands them to the builder, watches progress, notifies the operator on finish / failure / stall / checkpoint | Merge PRs, change requirements |
| **Builder** (OpenCode + Qwen, build host) | All code, including the starter project and tests (TDD from the item's test cases); branch, commits, PR linked to the Plane item | Change requirements; take items not marked ready |
| **Operator** | Approves Plane items, merges every PR, does feel checks, makes the keep-or-junk call | n/a |

## Where things live

- **Plane**: requirements *and* status. One project (Volume2D), epics A–E. Each item
  carries its description, acceptance criteria and test cases, and names its requirement
  ID from `docs/requirements.md`.
- **GitHub repo**: code (from the builder), these docs, the lab notebook.
- **Coding conventions, `AGENTS.md`, locked/golden tests, referee**: the infra project's.

## Plane item format (proposed; confirm against what the orchestrator reads)

- One-line description
- Context: epic, requirement ID, items it depends on
- Acceptance criteria (each one testable)
- Test cases (named, with inputs and expected results)
- Size: S / M / ⚠
- Owner: builder / operator (manual)
- Definition of done: tests pass, PR open and linked, reviewed by someone who didn't build it, no unrelated changes

## Sizing for the local model

- Prefer **single pure functions** with table-driven test cases. Pull logic out of UI and system code.
- Earlier runs showed the model does poorly from interface-and-rules alone, and well
  with concrete examples and failing tests. So test cases in items should be concrete
  (inputs → expected outputs), not prose.
- Split anything that touches more than ~2 files or couples UI with system APIs.

## Human checkpoints (hard stops)

- Every PR merge (operator).
- Feel checks after D1, D2 and A3 tuning (operator-owned Plane items).
- E2 keep-or-junk evaluation: the orchestrator does not continue past it.

## Escalation

When the builder can't finish an item, where it goes is **not decided yet**, because this
Claude project doesn't write code. Every case gets a lab-notebook entry either way.
