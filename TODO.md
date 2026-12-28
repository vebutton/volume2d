# volume2d — ToDo (planner register)

> The planner's durable task register. **App work items live in Plane, not here**. This
> file holds Claude's planning, repo and pipeline work. Committed, so every line stays
> generic: hosts, sibling-project names and credentials live in `CLAUDE.local.md`.

## Rules
- **ID:** `T-<SLUG>-<nn>`. Permanent, never reused, never renumbered. Numbered per track.
- **Slugs** come from CLAUDE.md → Tracks, plus `PROJ` for project/repo plumbing that
  belongs to no track. A new track is added to CLAUDE.md first, by agreement, never
  invented here.
- **An item is work that finishes.** Anything that recurs, or would never close, is a
  Standing operation (section 4): no ID, no checkbox.
- **Track and deliverable are fixed at creation.** If the deliverable changes, close the
  item with a pointer and open a new one that references the old ID. Don't retitle.
- **New items** append at the end of their track. Propose each one with a proposed ID
  and wait for agreement.
- **Closed items** stay in place, ticked: `(resolved YYYY-MM-DD: outcome)`. Move them to
  Archive only when the resolution no longer informs current work.
- **Item detail is current state only:** what's left, what it waits on, priority,
  dependencies, pointers. What happened and when goes in `docs/session-state.md`.
- **Open questions live only here** (section 3). Requirements and design docs point to
  this section instead of keeping their own lists.
- **This is the only durable planner task list.** The in-session todo tool is scratch.
  At end of session, reconcile it into this file, and give every open or next-step line
  written to `docs/session-state.md` an ID or an Unscheduled line, or drop it deliberately.
- **Refer to items by ID everywhere** (CLAUDE.md, docs, commit messages), never by
  position. A commit that does an item's work names its ID.

## 1. Items

### PROJ — Project and repo plumbing
- [x] T-PROJ-01 Create the public GitHub repo, push the first commit (resolved 2026-12-28: github.com/vebutton/volume2d, initial commit bd2e254)
- [ ] T-PROJ-02 Branch protection (as the infra project's sandbox repo), Issues off, add repo to the builder's PAT

### REQS — Track 1: Repo and requirements in Plane
- [ ] T-REQS-01 Get Plane conventions from the infra and Plane-host projects: ready signal, label set, item format the orchestrator reads
- [ ] T-REQS-02 Draft the Plane project: 5 epics, 12 items + operator feel-check items; A1 (and maybe A2) at full TDD depth
- [ ] T-REQS-03 Operator approves the drafts; create them in Plane; mark only A1 (/A2) ready
- [ ] T-REQS-04 Infra project confirms the orchestrator can pick up A1 and code from it as written

## 2. Item detail

### PROJ
- **T-PROJ-02**: repo/protection specifics in `CLAUDE.local.md` → GitHub.

### REQS
- **T-REQS-02**: source is `docs/requirements.md`, in the item format in `docs/pipeline.md`.
  Items other than A1/A2 can stay at handoff depth until A1's run shows what's needed.
- **T-REQS-04**: the done-test for Track 1. If the infra project says an item isn't
  enough to code from, that's a lab-notebook entry and a format change, not a failure.

## 3. Open questions
Each names who answers it. "Ask, don't reinvent": sibling-project questions go to that project.

| Question | Owner | Resolves |
|---|---|---|
| How the orchestrator knows an item is ready: Plane state, label, or both | Infra project | T-REQS-01 |
| Plane label set (e.g. `ready`, `manual-check`, `blocked-spec`, `escalated`) | Infra + Plane-host projects | T-REQS-01 |
| Does the orchestrator read requirements straight from the Plane item, or expect a repo task file? (Current direction: from Plane. This departs from the process advisor's "Plane holds status only" note.) | Infra project + process advisor | T-REQS-01 |
| Who writes the starter project, and does it need its own Plane item (e.g. "A0: compiling package + one passing test")? | Infra project | T-REQS-02 |
| Locked/golden tests: are they used here, and who writes them if this project writes no code? | Infra project + process advisor | T-REQS-02 |
| Can the builder build and test macOS targets (`xcodebuild` / `swift test`) for this repo, as it did in the sandbox? | Infra project | T-REQS-04 |
| Does Claude create Plane items directly over MCP, or draft for approval first? (Default until decided: draft first) | Operator | T-REQS-03 |
| Where escalated items go when the builder can't finish (this project writes no code) | Operator + infra project | after first run |
| What counts as success for the experiment, beyond the app | Operator | after first run |
| Does the design predate later decisions (attribution, referee, golden tests)? | Process advisor | T-REQS-02 |
| Sensitivity curve shape, axis-lock threshold and dwell | Decide during build; tune at feel check | A3 |
| Trackpad momentum handling; arrow-key step sizes | Decide during build | D2, D3 |
| Does the sensitivity position persist between pad openings? | Operator, at D1 feel check | D1 |

## 4. Standing operations

| Operation | Cadence / trigger | Last run | Notes |
|---|---|---|---|
| Lab-notebook entry | Every snag, every escalation | — | `docs/lab-notebook.md` |
| Review builder PRs against the Plane item | When asked, per PR | — | Reviewer must not be the builder |
| Update `docs/pipeline.md` | When the process changes | — | Before harvesting changes elsewhere |

## 5. Unscheduled
- iPad / iPhone version and publishing the pad component (only if E2 says keep). Possible names if published: volpad, finevolume.
- Feed process notes (local-coder project profile, manual-check item type, "pure core?" and "can the builder build this target?" as standard setup questions, kill-switch question, separate learning vs product success criteria) back to the process advisor after a few items have run.
- A/B: Qwen4 vs the current builder model on the same task (raise-when from the process advisor).

## 6. Archive
