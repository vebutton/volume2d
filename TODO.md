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
- [x] T-PROJ-02 Branch protection (as the infra project's sandbox repo), Issues off, add repo to the builder's PAT (resolved 2026-12-28: all three done; every change to `main` now needs a PR, admins included)

### REQS — Track 1: Repo and requirements in Plane
- [x] T-REQS-01 Get Plane conventions from the infra and Plane-host projects: ready signal, label set, item format the orchestrator reads (resolved 2026-12-28: `Todo` = approved, no labels, epics are parent items, current item format is enough; see `docs/pipeline.md`)
- [x] T-REQS-02 Draft the Plane project: 5 epics, 12 items + operator feel-check items; A1 (and maybe A2) at full TDD depth (resolved 2026-12-28: drafted and approved, A1 and A2 at full depth)
- [x] T-REQS-03 Operator approves the drafts; create them in Plane; mark only A1 (/A2) ready (resolved 2026-12-28: VOL-1 to VOL-19 created; A1 (VOL-6) approved and in `Todo`, the rest in `Backlog`)
- [ ] T-REQS-04 Infra project confirms the orchestrator can pick up A1 and code from it as written

## 2. Item detail

### PROJ
- No open items.

### REQS
- **T-REQS-04**: the done-test for Track 1. The infra project says the item content is enough to
  start from, and reports its preparation done (builder instructions for this repo, a referee that
  allows tests written during the task). A1 is built, reviewed and merged (PR #2). The orchestrator has set VOL-6 to `Done` in Plane. Left: it picks up an item from Plane by itself. If
  an item turns out not to be enough to code from, that's a lab-notebook entry and a format change, not a failure.

## 3. Open questions
Each names who answers it. "Ask, don't reinvent": sibling-project questions go to that project.

| Question | Owner | Resolves |
|---|---|---|
| If the first items show weakened tests, who writes tests the builder can't edit? The process advisor suggests the planner, but this project writes no code. | Operator + infra project | after first run |
| Where escalated items go when the builder can't finish (this project writes no code) | Operator + infra project | after first run |
| What counts as success for the experiment, beyond the app | Operator | after first run |
| Sensitivity curve shape, axis-lock threshold and dwell | Decide during build; tune at feel check | A3 |
| Trackpad momentum handling; arrow-key step sizes | Decide during build | D2, D3 |
| Does the sensitivity position persist between pad openings? | Operator, at D1 feel check | D1 |

## 4. Standing operations

| Operation | Cadence / trigger | Last run | Notes |
|---|---|---|---|
| Lab-notebook entry | Every snag, every escalation | — | `docs/lab-notebook.md` |
| Record per-item measures | Every finished builder item | — | List in `docs/pipeline.md` → What to record |
| Review builder PRs against the Plane item | When asked, per PR | — | Reviewer must not be the builder |
| Update `docs/pipeline.md` | When the process changes | — | Before harvesting changes elsewhere |

## 5. Unscheduled
- **New pickup rules**: correct `docs/pipeline.md` (states, approval, dependencies, and the builder's model, which A1's PR names as Qwen3.8-Flash-Next). Then write A3's (VOL-8) exact event lists for review: B2, C2, D1 to D3 and E1 all wait for A3.
- iPad / iPhone version and publishing the pad component (only if E2 says keep). Possible names if published: volpad, finevolume.
- Feed process notes (local-coder project profile, manual-check item type, "pure core?" and "can the builder build this target?" as standard setup questions, kill-switch question, separate learning vs product success criteria) back to the process advisor after a few items have run.
- A/B: Qwen4 vs the current builder model on the same task (raise-when from the process advisor).

## 6. Archive
