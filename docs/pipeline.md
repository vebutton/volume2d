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

## Plane setup

- **Epics** are parent work items named "Epic X: ...". This Plane edition has no Epic type.
- **States:**

| State | Meaning |
|---|---|
| Backlog | Draft, or approval withdrawn |
| Todo | Approved by the operator for building |
| In Progress | Picked up; the orchestrator links the PR |
| Done | PR merged. For manual items, the item's "Done when" is met |
| Cancelled | Dropped, with the reason in a comment |

- **Approval:** Claude moves an item to `Todo` only when the operator says so for that item.
  Claude writes to Plane through the operator's account, so Plane itself can't enforce this.
  If an approved item's requirements change, it goes back to `Backlog` until approved again.
- **"Depends on X" means X's PR is merged.** It is written in the item's text, because dependency
  links aren't available over MCP on this Plane. The orchestrator works out the order from it.
- **Manual items** are assigned to the operator, say so in the text, and never move to `Todo`.
  They hold up later work only where a builder item lists them as a dependency.
- **Labels:** none until one is needed.
- **Not built yet (2026-12-28):** the orchestrator can't read Plane. Moving an item to `Todo`
  starts nothing until the infra project adds that, after a first volume2d task.

## Plane item format

- Size (S / M), owner (builder / operator) and dependencies, on the first line
- Description
- Acceptance criteria (each one testable)
- Test cases (named, with inputs and expected results)
- Notes: builder's choices, out of scope
- Done when: criteria met, tests pass, PR open and linked, reviewed by someone who didn't build
  it, no unrelated changes

## Tests on the build host

The builder can run Swift package tests and build a menu bar app. It can't run tests hosted
inside the app. So logic belongs in the package, and anything that needs the running app is a
manual check by the operator.

## What to record for each item

No skeleton and no locked tests are deliberate choices. For at least the first three items, these
measures in the lab notebook show whether the choices hold:

1. Time or turns to the first green build, and how much of that was project setup.
2. Whether setup trouble fades after the first item or keeps coming back.
3. Whether the builder received the whole Plane item, with nothing cut off.
4. Acceptance criteria the PR misses, and whether the hand-off or the model caused it.
5. For each test case in the item: tested, weakened or missing.
6. Tests loosened or deleted on the way to passing.
7. Tests that pass while the operator's feel check fails.

**Triggers:** setup trouble that keeps coming back means adding a skeleton. One weakened test means
adding tests the builder can't edit.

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
