# Backlog Board Reference

A file-based **Epic → Story → Task** board that lives next to the code: one markdown card per
item, frontmatter as the source of truth, and a rendered `BOARD.md`. It is the project's memory
of *what's next* and *what's broken*, readable by any session, any agent, and any human. Log
ideas, then recall them to run.

The `/backlog-it` command exposes it directly. Other skills read and update it when a board
exists (see [Wiring](backlog-board-2.md#wiring-into-the-other--it-skills)); with no board, they behave exactly as
before. Invisible to the vibe-coder unless they ask for it.

---

**The backlog board reference is split into two files, read as one.** A reference to `backlog-board.md` means all of them.

| File | Holds |
|------|-------|
| `backlog-board.md` (this file) | Settings to Parallel lanes, the Subcommands table, and the subcommands `start`, `info`, the first screen, `sitting`, one release a day, the sorting of open pull requests, the running list, `status` and `done` |
| `backlog-board-2.md` | the subcommands `combine`, `expire`, `reconcile`, `dispatch`, `plan` (with Plan format), `groom` and `groom strategy`, the High-stakes gate, then Design-doc template, Grounding, Writing a card, Sync, Slack, Sharing one board, and Wiring into the other -it skills |

Each file stays small enough for a skill to load whole (`scripts/test-references-load.sh`): a file
over the limit is skipped or cut short without an error.

## Settings

Every key is optional. The first file found wins **as a whole** (keys are not mixed across files).
This is the one rule for which board a folder uses. It lives in code, `find_board` in
`regen-board.py`; `regen-board.py --where` prints its answer as JSON (`board`, `settings`, `root`,
`new`, `note`), and every skill and helper finds the board through it:

1. **Project:** `.claude/backlog-it.json` in the project root (committed).
2. **Project board, no settings file:** `.claude/backlog/` exists → use it with defaults.

   The **project root** is the nearest folder at or above the current one that has either of
   these. The search never reaches the home folder (whose `.claude/` holds the user file below)
   and never goes above a git repository's top folder, so a repository cloned inside another
   project does not take that project's board. A project's board is used from its root and from
   any folder below it -- except that a board in a folder *above* the personal board's `repo`
   never takes over that repo: inside it the personal board wins, and one line names the other.
3. **User:** `~/.claude/backlog-it.json` -- one personal board, used only from its `repo` folder or
   a folder below it (e.g. a board in its own repo at `~/.claude/backlog`, `repo` = the code it
   tracks). From any other folder it is not used, and one plain line says so: `Not using the
   personal board in <board>: it belongs to <repo>, and this folder is outside it.` A user file with
   no `repo` (or a relative one, which would mean wherever you stand) is used nowhere until a full
   `repo` path is set, and the line says that instead -- a board tied to
   no folder would show up in every folder.
4. **Defaults** -- no board yet. `new` is where one may be set up: `.claude/backlog` in the git
   root of this folder (the nearest folder above with `.git`), else in this folder. Never in the
   home folder, inside `~/.claude`, on a board that already exists, or in a folder that holds the
   personal board's `repo` (a board there would take the repo over): then `new` is empty, one line
   says why, and nothing is set up. `/backlog-it` shows only `board`; `new` is used only to set up
   a new board.

`$BACKLOG_DIR`, when it is set, is an explicit choice and always wins. When it is not the board the
rule above picks, one line says so: `Using the board in $BACKLOG_DIR (<path>), set by hand: it is
not this folder's board (<board, or "this folder has none">).`

```json
{
  "board": ".claude/backlog",
  "project": "my-app",
  "repo": ".",
  "lane_cap": 3,
  "serial": ["payments", "outgoing-email"]
}
```

| Key | Default | Meaning |
|-----|---------|---------|
| `board` | `.claude/backlog` | Where the board lives. Relative to the project root, or an absolute / `~` path for a board shared across projects or kept in its own repo. `$BACKLOG_DIR` overrides it. |
| `project` | `<board>/.project`, else the project folder's name | The name in the `BOARD.md` title. |
| `repo` | the project root | The code that `reconcile`, `groom`, and `groom strategy` check cards against. In the user file it is also the only folder (and those below it) the personal board is used from. |
| `lane_cap` | `3` | The most bugs fixed at once (see [Parallel lanes](#parallel-lanes)). |
| `serial` | `[]` | Card `category:` values that always run **one at a time** -- work whose mistakes reach people or systems outside the team (payments, outgoing email, anything filed with an outside party). |
| `models` | `{"route": "opus", "ground": "opus", "judge": ["claude-fable-5-2", "claude-fable-5-1"]}` | Which model does which AI step (see [Which model does what](#which-model-does-what)). Each value is a model or a list tried in order. Any key left out keeps its default. |

### Which model does what

The board's AI work is split by what a mistake costs, not run on whatever the session uses.
Mechanical and gated steps take **`route`/`ground`** (default Opus): a checker or a script catches
their slips. Pure-judgment steps that nothing downstream can check take **`judge`** (default Fable
5.2, then Fable 5.1). Pass the name as `claude -p --model <name>` or as the agent's / Workflow
agent's `model`.

**Availability.** A list is tried in order: the first model the deployment serves wins (a
"not available on your deployment" error means try the next). Check once per run with a one-word
`claude -p --model <name>` call, not per agent. When no `judge` model is served, judge steps run on
`route` and the run says so in one line ("Fable isn't enabled on this deployment -- grooming on
Opus"); never a silent switch.

| Step | Model | Why |
|------|-------|-----|
| `plan` routing call | `route` | `check-plan.py` gates every hard rule; a slip costs one re-run |
| `plan --with-deps`, or 100+ candidates | `judge` | suggested links and long chains are judgment the gate only shape-checks |
| `groom` grounders (one per card, the reconcile ladder) | `ground` | evidence gathering against code and tests; many cards |
| `groom` steps 2-5 (clean, needed or not, sequence, tag, persist) | `judge` | one agent with every grounder's verdict decides what unblocks the most, what is no longer needed and what to cut |
| `groom strategy` analysts and the map | `judge` | inferred epic dependencies and foundation-vs-polish calls go wrong quietly |

Capture triage, `reconcile` and `info` keep the session's model.

**Slack (optional).** The webhook URL is a secret, so it is **never** in the settings file. It is
read from `$BACKLOG_SLACK_WEBHOOK`, else `<board>/.slack-webhook` (gitignored). With neither,
notifications are a silent no-op and the board works the same.

**Helpers** (installed with the framework, no hardcoded paths):
- `~/.claude/make-it/backlog/bin/regen-board.py <board> [--project NAME]` -- renders `BOARD.md`.
- `~/.claude/make-it/backlog/bin/status.py <board> [--project NAME] [--needs-you]` -- prints the `status`
  report (read-only; shares `regen-board.py`'s rules); `--needs-you` prints only its Needs you section.
- `~/.claude/make-it/backlog/bin/sync-prs.py <board> --repo <repo> [--dry-run]` -- `reconcile --prs`:
  closes cards whose fix is merged, released and passing its checks (needs `gh`; writes the cards, the caller syncs).
- `~/.claude/make-it/backlog/bin/shrink.py {combine [filter] | bundle <ids> | part-done <id> | unbundle <id> | reopen <id> | stamp <id> --by groom\|you | expire [--dry-run]}` --
  what makes the pile shrink: candidate groups to combine, bundles, reopening a fix that did not hold, and closing
  quiet cards (no AI call; see [`combine`](backlog-board-2.md#combine-filter), [`reopen`](backlog-board-2.md#reopen-id-what-was-seen), [`expire`](backlog-board-2.md#expire---dry-run)).
- `~/.claude/make-it/backlog/bin/card.py {append <id> <section> | set <id> k=v … | new <epic>}` -- the
  one way to write a card (see [Writing a card](backlog-board-2.md#writing-a-card)).
- `~/.claude/make-it/backlog/bin/scope.py <board> [<filter>] [--with-deps]` -- which cards a `plan` or
  `groom` covers: the filter's cards and, with `--with-deps`, the chain they wait on across epics
  (read-only JSON; shares `regen-board.py`'s waiting rule).
- `~/.claude/make-it/backlog/bin/check-plan.py <board> <plan.json> --scope <scope.json> …` -- the
  `plan` gate (see [`plan`](backlog-board-2.md#plan-filter---with-deps---apply---dry-run)).
- `~/.claude/make-it/backlog/bin/slack-notify.sh {started|done|raw} ...` -- reads `$BACKLOG_DIR`;
  needs `jq` and `curl`.

---

## Layout

```
<board>/
├── BOARD.md                     # rendered -- never hand-edit; regenerate after every change
├── README.md                    # optional
├── GROOM-PLAN.md                # written by `groom` (the burn-down lives here, not in cards)
├── PLAN.md                      # written by `plan` (waves + a mode per card)
├── STRATEGY.md                  # written by `groom strategy`
├── .project                     # optional: project name
├── .slack-webhook               # optional, gitignored
├── .last-seen.json              # when the first screen was last opened, and what the board held then; never committed
├── .gitignore                   # contains .slack-webhook and .last-seen.json
├── archive/                     # optional: retired cards, not rendered
└── items/
    └── EPIC-NN-slug/
        ├── epic.md              # the epic card
        ├── design.md            # optional design doc (for communicating, never a gate)
        ├── <other-docs>.md      # capture plans, ADRs, etc.
        ├── plans/<id>.md        # `## Task N` plans for /subagent-it (see the Plan format)
        └── stories/
            └── S<n>-slug.md     # story / task / breakfix / spike cards
```

## Card frontmatter

```yaml
---
id:        E04            # epics E01..; children <EPIC>-S<n> (E04-S2)
title:     Short plain title
type:      epic | story | task | breakfix | spike
status:    backlog | designing | ready | in-progress | blocked | done
stage:     Reported       # breakfix only -- see the bug queue
category:  free text      # e.g. billing, search, infra; matched against settings `serial`
priority:  P1 | P2 | P3
size:      XS | S | M | L | XL   # optional; absent shows as — in tables
parent:    E04            # children only
design:    design.md      # epics with a design doc
pin:       1              # optional rank override set by `groom move`; dropped on done
stakes:    critical       # optional -- never auto-started (see the High-stakes gate)
dependsOn: [E02]          # optional -- not started until these are done (see What a card waits on)
conflictsWith: [E07]      # optional -- not dispatched while these are in progress
decision:  3 import rows failed twice; the rest went in. Retry them, or refile by hand?   # optional -- plain context, then the one question this card waits on (see Waiting on you)
answers:   Retry -- runs it again tonight | Refile -- you re-enter the 3 rows   # with decision: -- 2-4 named answers, split by |
pr:        [1590]         # the fix PR(s), set by the fixing lane when it opens one; another repo's PR as its URL
signal:    worker log shows 'filed: 2/2' for a new filing   # optional, one line: what a real run would show if the fix holds; the lane writes it with the PR. Nothing waits on it
reviewed:  2026-11-24 ready 1a2b3c4   # optional: the pull request's last review -- `<date> ready <commit it read>` or `<date> not ready`; the lead writes it. The first screen says "reviewed" only from this
sat:       2026-11-25 answered 1a2b3c4d5e6f   # set by `sitting`: the day this held card was answered (or `not-now`) at a weekly sitting, and a print of the card as it then was; any change to the card brings it back
files:     [src/export.py, src/csv.py]   # optional: the files this card would change, repo-relative -- the ONE place a card lists them (see combine)
bundles:   [E07-S3, E07-S9]   # a bundle card only: the cards it does as one piece of work (see combine)
bundledIn: E07-S12        # a part of a bundle: the bundle card that carries it; the part closes only on its own check
ground:    same file | same root cause | same goal   # a bundle card only: why its parts go together
closed_as: shipped-tests-pass | not-needed | expired | unbundled   # with status: done -- how it closed; absent = plain done
expires:   ok             # a judge's mark that the card may close after 30 quiet days, with expires_why:, expires_by: and expires_of: (see expire). No mark, never
reopened:  2026-11-25     # set by `reopen`: a fix that did not hold, or a card someone brought back; it never expires
mode:      solo | spike | subagent-it | dispatch-it   # set by `plan` (see the mode rubric)
mode_by:   you            # set by `mode <id>` -- `plan` never overwrites a mode you chose
plan:      plans/E04-S2.md   # the card's `## Task N` plan, relative to the epic folder
reconciled: YYYY-MM-DD    # set by reconcile on its first auto-apply
restated:  YYYY-MM-DD     # the day the person confirmed the card's `## In my words` (restate.md); absent = not confirmed yet
created:   YYYY-MM-DD
updated:   YYYY-MM-DD
---
```

Status flow: `backlog → designing → ready → in-progress → blocked ⇄ in-progress → done`.
Unknown keys are kept; missing optional keys are fine.

**What a card waits on** -- one rule, the same for `BOARD.md`'s Next up, `status`, `plan`, `groom`
and `dispatch` (`regen-board.py`'s `needs`): the cards named in its own `dependsOn` **and in every
ancestor's** -- an epic's `dependsOn` holds for each card under it. An id with children stands for
its open cards: `dependsOn: [E02]` waits until every open card under E02 is done, and an epic whose
cards are all done waits on nothing. A card never waits on itself or its own ancestors; an id not
on this board doesn't block (it may live on another board). A story with no `parent:` belongs to
its folder's epic. Never delete a card on `done` -- the
history is the point.

**Types:**
- `epic` -- a large workstream that owns the cards under it. Typically L · XL.
- `story` -- a shippable slice of an epic. Typically XS · S · M.
- `task` -- a concrete atomic unit under an epic or story. Typically XS · S.
- `breakfix` -- a defect. Uses the child id scheme; renders with ⚡. Typically XS · S.
- `spike` -- a timeboxed investigation whose output is a finding or ADR, not shippable code. The
  body states its timebox; renders with 🔬. Typically S · M.

**Card body (the understanding):**
```
## Goal -- the outcome we want
## Who it's for / the pain -- who benefits and why it matters
## Constraints -- must-haves, limits, non-negotiables
## Definition of done -- how we'll know it's complete
## Open questions -- anything still unresolved
## In my words -- the work said back in our words, as the person confirmed it (`restate.md`)
```

---

## Adding work

There are two ways in, and the difference matters:

| You type | Flow | Why |
|----------|------|-----|
| `epic <idea>` · `story <epic> <idea>` · `task <parent> <idea>` · `add` | **Clarify first, then write the card** | Planned work: a shared understanding is worth a question or two |
| `capture <text>` · `bug <text>` · plain text | **Card first, then questions** | A report is never lost to a clarifying question |

### Clarify first (`epic` / `story` / `task` / `add`)

1. **Ask clarifying questions** in one AskUserQuestion, sized to the item and never zero: a
   **task** 1–2, a **story** 2–3, an **epic** up to 4. Frame them around the understanding
   template (goal, who/why, constraints, done).
2. **Say it back in your own words** (`restate.md`): a new card is stop trigger 1, so the full
   form -- the eight parts, written for someone who isn't technical -- checked, then the ask
   (`That's it -- go` | `Close -- one fix` | `Not it -- start over`). Their idea and answers are the
   request. A fix means say it back again; nothing is written until "That's it".
3. **Write the card**, filling the understanding template from the confirmed restatement and the
   answers; anything still open goes under *Open questions*. The confirmed restatement goes under
   `## In my words`, with `restated: <today>`. Infer title, slug, category, and priority.
4. One line showing what was made; regenerate and sync.

- `epic <idea>` -- next id `E<NN>`; scaffold `items/EPIC-NN-slug/{epic.md, stories/}`. A
  freshly-clarified epic usually lands `ready` (or `designing` if a design doc will follow). If
  it's substantial, offer a `design.md` in the [design-doc template](backlog-board-2.md#design-doc-template) --
  never block on it.
- `story <epic> <idea>` -- next id `<EPIC>-S<n>`, `parent:` the epic.
- `task <epic|story> <idea>` -- `type: task` under the given epic or story.
- `add` -- interactive fallback when no idea is given inline: ask only what can't be inferred.

Ids are case-insensitive (`e02` → `E02`); the next id is the highest existing + 1. New cards go
to the bottom of their status.

### Card first (`capture` / `bug` / plain text)

Plain text whose first word isn't a subcommand is `capture <text>`. The user just describes it.

1. **Snapshot the board:** one line per epic -- `id · title · [category] · status`, plus the first
   meaningful body line when cheap.
2. **Triage** with a headless `claude -p` (read-only tools `Read,Glob,Grep`, cwd = the board),
   passing the snapshot, the raw text, and today's date. It returns **strict JSON only**:
   ```json
   {
     "type": "epic|story|task|breakfix|spike",
     "size": "XS|S|M|L|XL",
     "title": "short imperative title",
     "category": "best-fit category",
     "priority": "P1|P2|P3",
     "placement": { "mode": "existing|new", "epic": "E09", "confidence": 0.82, "why": "one line" },
     "new_epic": { "slug": "kebab-slug", "title": "Title Case", "category": "..." },
     "acceptance": ["testable criterion"],
     "dedup": { "duplicate_of": "E09-S2", "confidence": 0.4 },
     "open_questions": ["..."]
   }
   ```
   - A **bug** always files under the **Bugs** epic (created on first use) as `type: breakfix`,
     `status: backlog`, `stage: Reported` -- never a new epic.
   - `existing` → file under `epic` as `<EPIC>-S<n>`. `new` → create `EPIC-NN-<slug>/` with its
     `epic.md` and file the item under it; if the item is itself epic-scale, the new epic IS the
     item. Below 0.6 confidence for every existing epic, choose `new` -- creating epics on its own
     is intended. `new_epic` only when `mode` is `new`.
   - `dedup` is advisory: never auto-close; surface it on the card and in the questions.
3. **Check the triage output -- the report is never lost.** Save exactly what the call gave back
   to a file (no file when it failed or timed out) and pipe the raw text, word for word, to
   `card.py capture <file>`. No AI takes part in this step.
   - **Bad output** (not JSON, empty, a refusal, missing or bad fields, an epic that is not on the
     board) → `card.py` files the report itself: under the Bugs epic (made on first use), a bug at
     Reported, the raw text quoted line for line under `## Captured`, marked `not sorted yet --
     triage failed: <reason>`. It prints the card by its title and id. Go on to step 5's notice,
     and say in the reply that the report is filed but not sorted yet, and why.
   - **Good output** → it prints `triage ok` and writes nothing: go on to step 4. If step 4's write
     then fails with nothing written, pipe the raw text to `card.py capture` with no file.
4. **Write the card -- no approval gate** (`undo` is the safety valve for a board in its own repo;
   in a project board the card rides on the branch), with `card.py new <epic>`: the understanding template,
   then:
   ```markdown
   ## Captured
   > <raw text, verbatim>
   _via /backlog-it capture · YYYY-MM-DD_

   ## Scrum Master triage
   - type: <t> · size: <s> · placement: <epic> (confidence <c>)
   - reasoning: <placement.why>

   ## In my words (not confirmed yet)
   <the report said back in your own words, the eight parts (`restate.md`); a bug never names a cause>
   ```
   The card is filed first, as above; the section is added after it: the raw text said back,
   checked first (`restate.md`, The check). A failing one is rewritten, never written; one the
   checker can't run is written, and step 6 says so. Filing never waits for it.
5. Regenerate and sync (commit `capture: <title>`); `slack-notify.sh raw ":inbox_tray: Captured
   <id> -- <title> · <category> · <priority>"`.
6. **In the same reply:** one line -- `✓ Filed E09-S3 (breakfix, S) under Bugs -- #3 in line,
   behind E09-S1 · /backlog-it undo to revert` -- then the card's `## In my words (not confirmed yet)`,
   then **every** open question batched in one
   AskUserQuestion, in plain words, only those whose answer changes the fix or its place in line.
   The first question is always the restatement's (`restate.md`, The ask): `That's it -- go` |
   `Close -- one fix` | `Not it -- start over`. "That's it" renames the section `## In my words` and
   sets `restated: <today>`; a fix rewrites it and asks again; "Not it" rewrites it from their
   answers to the other questions in this ask (here the card is already filed, so "start over"
   means a fresh reading, never a lost report). No answer leaves it not confirmed, and the card
   waits for nothing.
   Anything checkable (logs, data, the screen, the code) is checked, not asked. Answers go on the
   card under `## Answers` (the same write clears any `decision:` and `answers:`). Before a bug moves to Cause found, any remaining question that would
   change the fix is asked then.
7. **Offer a bundle when the new card clearly belongs with an open one.** Run `shrink.py combine <the
   new id>` (read-only). If it shows a same-file group, or triage named a likely duplicate, add one
   more one-click question to step 6's ask: "Do this together with <title> (<id>)?" with the
   ground and the evidence in a line -- `Together -- one piece of work, each card keeps its own
   check` | `Apart -- they stay two cards`. Only on "Together" make the bundle
   ([`combine`](backlog-board-2.md#combine-filter)). No group, no question.

---

## The bug queue

Bugs are `type: breakfix` cards under a **Bugs** epic, each with a `stage:`:

**Reported → Cause found → Fix ready → done**

| Stage | Means | Set by |
|-------|-------|--------|
| Reported | card exists, cause unknown | capture / `/debug-it` intake |
| Cause found | root cause confirmed with evidence | `/debug-it` Phase 3 |
| Fix ready | fix + test on a branch, PR open -- or merged and waiting for its release | the fixing lane, which records the PR in `pr:` |
| *(done)* | **released, tests pass**: the PR is merged, a release carries it, and every check on that release passed | `reconcile --prs`, from facts `gh` gives -- `status: done`, `closed_as: shipped-tests-pass` |

**Shipped means done** (the owner's rule, 2026-11-24): "Assume it's fixed unless any and all tests
prove otherwise. If during usage it was not, I'll file or you reopen the card." No card waits to be
confirmed by a real run: there is no "live, to check" pile. The closed card says what proved it, that
no real run confirmed it, and how to reopen it ([`reopen`](backlog-board-2.md#reopen-id-what-was-seen)). A card left at
the older `Live` or `Checked` stage shows under Shipping until `reconcile --prs` reads its release,
and then closes by the same rule. **Jump the line** only for harm happening now: damaged
data, a wrong outgoing message, anything in a `serial` category. Everything else takes its
place. Improvements are not bugs -- they wait until the bug list is empty. One message to the
reporter per finished card.

**The status line** at the top of any epic with bug cards in `BOARD.md`:
- **Now fixing** -- `in-progress` at Reported / Cause found, not waiting on you (one entry per lane)
- **Shipping** -- Fix ready: the fix is in review, or merged and waiting for its release's checks
- **Next up** -- the top `backlog` bug that can start (not high-stakes, nothing it waits on
  unfinished, not waiting on you, not a part of a bundle), by priority, then age

**Waiting on you** -- one block at the top of `BOARD.md`: every open card, of any type, that
waits on the human's answer, each readable cold (`approval-block.md`, A list of asks): `id · title
· days since the card last changed`, then its `decision:`, then its `answers:`.
- Whoever asks (a lane, `/debug-it`, capture, a ship gate) writes both in the same write that asks
  (`card.py set <id> decision="…" answers="…"`). The card keeps its stage.
  - `decision:` -- one or two plain sentences on what waits and why, then the question. No bare
    card or PR number, no internal term without a gloss.
  - `answers:` -- 2-4, split by `|`, each `Name -- what happens if picked`; a Recommended one
    carries `against:` its strongest counter-argument (`Go -- deploys today (Recommended; against:
    only rehearsed on a copy) | Wait -- does the rollback, E68-S4, first`).
- `BOARD.md` and `status --needs-you` flag a gap under the item: no context (only an id or a few
  words), answers not on card, not 2-4 answers each with ` -- `, or a Recommended with no `against:`.
  Fix the card before asking; to reword a decision, rewrite `decision=` and `answers=` in one write
  (a `decision=` alone drops the old answers).
- The write that records the answer under `## Answers` removes both (`card.py append <id>
  Answers`, then `card.py set <id> decision=`, which clears `answers:` too). A stale one keeps the
  card out of Next up, so never leave it behind.
- Now fixing and Next up skip a waiting card; `plan` and `dispatch` treat it as waiting on you.
- An older card with `stage: Needs decision` is listed too, flagged "question not on card" until
  its question moves into `decision:` and its answers into `answers:`.

## Parallel lanes

Up to **`lane_cap`** bugs (default 3) are fixed at once, each by its own agent in its own git
worktree (the `/dispatch-it` pattern), taken from the top of the line when they don't overlap:

- **No overlap.** Two lanes never touch the same source files, and never run data changes
  against the same data at the same time. Unsure → they overlap; run them one after another.
- **Serial categories stay one at a time.** A card whose `category:` is in settings `serial`
  never shares the floor with another lane of the same category.
- **The ship queue is serial.** One PR through CI and deploy at a time, whatever the lane count.
- **Questions are batched.** Collect every lane's open questions into one message, each item
  readable cold (`approval-block.md`, A list of asks). A question that blocks a card also goes on it as `decision:` + `answers:`.
- Each lane moves its own card through the stages, and records its PR as `pr:` when it opens one, with
  how the fix is proved live as `signal:` (`card.py set <id> stage="Fix ready" pr="[N]" signal="…"`) and the files it
  changed as `files:`; the status line lists every lane. A lane whose card is a bundle records each part's own
  check as it passes (`shrink.py part-done <part id>`, what showed it on stdin).
- **A lane that stops hands its card back** -- done, blocked, or out of turns: the next stage, a
  `decision:` with its `answers:`, or `status: backlog` with a note. Now fixing is read from the cards, so a card left
  behind looks like a running lane; `status` flags a Now fixing card idle 2+ days as "lane stopped?".

---

## Subcommands

| Command | What it does |
|---------|--------------|
| *(none)* / `board` | The first screen: the one thing to do next with its choices, only what needs you, what changed since last time, and the trend (see [The first screen](#the-first-screen)) |
| `list [<filter>]` | The board compactly: by status (in-progress → ready → blocked → designing → backlog → done), epics with children nested, `title (id) · [category] P#`; with a filter, only that status, category, priority, or epic id |
| `show <id>` | The card; for an epic, its children (id · status · title) and design docs |
| `info [<card>] [<focus>]` | The card in plain terms: the problem, the impact if it isn't fixed, and why it's fixed this way. Read-only |
| `epic` / `story <epic>` / `task <parent>` `<idea>` · `add` | Add planned work (clarify first) |
| `capture <text>` · `bug <text>` · plain text | Capture (card first, AI triage) |
| `start <id>` | Recall the card as an editable prompt, then run it |
| `status` (no id) | Where the board stands: in flight, up next, burn-down + forecast, needs you, drift, epics, cycle time (see [`status`](#status)) |
| `move <id> <status>` · `status <id> <status>` · `stage <id> <stage>` | Change status / bug stage (a stage change also posts `slack-notify.sh raw`) |
| `done <id>` | End summary, `status: done` |
| `combine [filter]` | Propose bundles: cards that go together as one piece of work, each keeping its own check. Nothing combines without your pick |
| `unbundle <id>` | Put a bundle's cards back in line as they were (a bundle's id), or take one card out (that card's id) |
| `reopen <id> <what was seen>` | Put a closed card back in line, with your words kept on it |
| `expire [--dry-run]` | Close the quiet cards a judge marked safe to close (30 quiet days; no mark, never; never a safety one); `--dry-run` only lists them |
| `reconcile [<id>\|all]` | Check cards against the code, tests, and live system; `--prs` closes cards whose fix is released with passing tests, then sorts every open pull request by what it needs |
| `sitting` | The weekly sitting: the three to five held high-stakes cards that free the most other work, one question each; the answer goes on the card (see [`sitting`](#sitting)) |
| `release` | One release a day: every pull request that is ready goes out as one numbered release (see [One release a day](#one-release-a-day)) |
| `dispatch [--dry-run]` | New bugs into free lanes, then `PLAN.md`'s next wave, else the bug line, else the next safe item; ends with what needs you |
| `plan [filter] [--with-deps] [--apply\|--dry-run]` | Route each card to solo, spike, `/subagent-it` or `/dispatch-it`, in waves → `PLAN.md`; `--with-deps` also plans the cards the filter waits on, across epics |
| `mode <id> <solo\|spike\|subagent-it\|dispatch-it\|auto>` | Choose a card's mode yourself (`auto` hands it back to `plan`) |
| `groom [filter] [--with-deps]` | Propose the order that finishes the most, soonest, and say which cards are no longer needed; `--with-deps` adds the chain behind the filter |
| `groom move <id> <pos>` · `groom pin` · `groom unpin <id>` | Pin / release an item's rank |
| `groom strategy` | Which work is foundation and which is polish, and why |
| `undo` | `git revert` the last board commit (board in its own repo) |
| `regen-board` | Rebuild `BOARD.md` from the cards |

Every mutation: bump `updated:`, **regenerate `BOARD.md`, sync**, then notify Slack (never block
on Slack). For a card, `card.py` does all three in one call.

### `start <id>` -- the recall feature

No risk scoring, no gating, no "too risky to start" -- ever. A high-stakes card is not an
exception: it still runs on the user's go; it only leads with the alignment brief (see the
[High-stakes gate](backlog-board-2.md#high-stakes-gate)).

1. **Say the card back first** (`restate.md`). A card with `restated:` and no change to its
   Goal, Constraints or Definition of done since that day → its `## In my words` leads the prompt
   as it is; no extra ask (the go in step 2 covers it). Otherwise -- never confirmed, or changed
   since -- it is stop trigger 1 or 4: say it back in full, check it, ask, and save it on the card
   before going on. A high-stakes card's alignment brief comes after it.
1b. **Build the prompt.** A raw card → its own text, as-is. A design-backed card → a **precap**: a
   prompt distilled from the design doc and card. (The design doc stays a communication artifact,
   never a gate.) **The prompt opens with the card's `## In my words`, then the standing preamble**
   below, for every type, then the
   card's **mode line** if it has a `mode:` (see [`plan`](backlog-board-2.md#plan-filter---with-deps---apply---dry-run)); for
   `solo` and `spike`, drop the preamble's opening **Launch subagents.**
2. **Show the assembled prompt and let the user edit it** -- anything, including the preamble.
   This is an edit step, not an approval gate. End with one line on what `go` starts -- the card,
   its mode, where it runs (a branch or worktree) -- and the answers `Go -- runs it as shown` or
   `Edit first -- say what to change`; no bare "OK to proceed?". A high-stakes card's go is the
   pick its alignment brief asks for ([High-stakes gate](backlog-board-2.md#high-stakes-gate)).
3. On the user's **go**, run the (possibly edited) prompt as the active instruction, start to
   finish. Ground facts when it's cheap (see [Grounding](backlog-board-2.md#grounding-verify-never-block)) -- never
   block on it.
4. `status: in-progress` (and the parent epic if a child starts), bump `updated:`.
5. Regenerate, sync, `slack-notify.sh started <id> "<title>" "<category>" "<priority>"`.

> **Standing preamble** (prepended verbatim on every `start`; editable before it runs)
>
> **Launch subagents.**
>
> Before you change any file: the card's confirmed restatement is above (`## In my words`,
> `restate.md`). Hold the work to it. If what you find in the code conflicts with it -- a limit
> it can't keep, something under "What I won't do" it would need, an assumption that turns out
> wrong and changes what gets built -- stop, say the work back again, and wait for the pick.
> Every helper you start says its task back first (`restate.md`, A builder's restatement). Ask
> only what would change what you do; otherwise proceed and note your assumptions.
>
> Work on a branch or worktree, never the default branch. Root cause before fixing.
>
> **Ship protocol -- when everything has been built and updated:** always run the necessary smoke
> tests. **100% green is the hard gate** -- never commit, merge, or deploy on anything less; if a
> test is red, stop, fix, and re-run until green (or, if genuinely blocked, surface the blocker
> rather than shipping). Once green, judge the blast radius and ship on the matching track:
> - **Safe / reversible** -- additive features, UI/cosmetic, docs, tests, internal refactors,
>   local tooling → commit → push → PR → merge → deploy on the project's normal path, **without a
>   human step where the project has granted standing approval for it**; otherwise stop at the
>   open PR with one ask: what the PR changes, the evidence (the green run), what it touches and
>   how to roll it back, anything unusual, and the one thing to check -- answered `Merge -- ships
>   on the normal path` or `Hold -- stays an open PR`.
> - **Potentially harmful or app-impacting** → everything up to the **open PR**, then **STOP for
>   explicit human approval before merge or deploy.** Ask once: what the PR changes, the evidence
>   (the green run), what it touches and how to roll it back, what is unusual (which trigger below
>   it hit), and the one thing to check. The human picks the specific -- `Merge only --
>   no deploy` or `Merge and deploy -- to <environment>`, naming the environment -- never a plain
>   yes; no answer, no merge. Triggers (non-exhaustive): anything
>   destructive or hard to reverse (data deletion, migrations, schema changes, rewriting
>   production data); auth, permissions, security, secrets, networking/infra; changes to a live
>   customer-facing product; externally visible side effects (customer emails or notifications,
>   filings with an outside party, billing); breaking changes or removed behavior. **When in doubt
>   whether a change can cause harm, gate it -- ask, don't ship.**

> **Mode line** (after the preamble; it governs how the work is run -- for `solo` and `spike`
> it replaces the preamble's opening **Launch subagents.**)
> - `solo` -- **Mode: solo.** Do this in this session; subagents only for read-only research or
>   an independent review.
> - `spike` -- **Mode: spike (timebox <T>).** Answer: <question>. Append the answer to the card as
>   `## Finding`; ship no code. Then run `/backlog-it plan` again.
> - `subagent-it` -- **Mode: subagent-it.** Run the card's approved plan (`plan:`) with
>   `/subagent-it`. No approved plan yet: draft it first, show it, and ask for the go
>   as [Plan format](backlog-board-2.md#plan-format) says; on the go, mark it `status: approved`, then run it.
> - `dispatch-it` -- **Mode: dispatch-it (one lane).** This card is one lane of a parallel wave:
>   its own worktree, the `/debug-it` method for a bug, no files outside its lane. `dispatch`
>   launches the whole wave; `start` runs just this lane.

**For whoever runs a started card:** "deploy" means the project's real production path, with the
project's own smoke tests; if a deploy goes wrong, prefer the project's rollback path. Two
conditions halt shipping: red tests, and potential harm.

### `info [<card>] [<focus>]` -- a card in plain terms

What problem a card solves, what happens if it isn't solved, and why it's being solved the way it
is -- in plain English, in the same shape every time. Read-only: it never writes a card, the
board, or a lane's worktree, so it's safe to ask while lanes run.

**Which card.**
- `info E02-S5` -- the card with that id, of any type.
- `info argo-it secret scan` -- the card whose title best matches the words. Several match → ask
  which in one AskUserQuestion (id · title · stage, up to 4); none → say so and name the 3 closest
  titles.
- Words after the card are a **focus** (`info E02-S5 why is Task 3 taking so long`): it decides
  what the three parts dwell on, never their headings.
- Bare `info` -- the card this session is working on (its lane, run or `start`). Several → ask
  which; none → explain this session's current work in the same shape yourself, and say it isn't
  on a card.

**Where it reads** (see [Grounding](backlog-board-2.md#grounding-verify-never-block)): the card (frontmatter, body,
`## Answers`, `## Finding`, reconciliations), its epic and design doc, its `plan:`, its PRs
(`gh pr view`: state, checks, body), and for a card in a run, the run's ledger
(`.make-it/sdd/progress.md` in the worktree on its PR's branch or named after the card, or
`.make-it/sdd-archive/<id>/` once merged) with the owner calls in its briefs. A claim about the
code is checked against the code when that's cheap; one that can't be confirmed is said as such.

**Out of the way.** Hand the reading and the writing to one read-only background subagent (Opus or
Fable: this is writing for a person). Give it the paths (card, board, repo), the focus, and what
this session knows that the files don't (a step still running); it returns only the finished
answer. Carry on with whatever was running. When it arrives, count its words (`wc -w`): over 550,
send it back once -- "Cut this to under 550 words: keep the three parts, drop the least important
bullets and sentences, add nothing" -- then print what you have.

**The answer** -- this shape, every time. It gives quick understanding, not analysis: about one
screen (roughly 400-550 words), answering the question asked and nothing more. Read deep, write
short: the run's record and the owner's calls are read to know why the work is shaped as it is
now, never retold. **No history of the card** -- not how it was found over time, review rounds,
dated calls or who decided what -- and no status or next steps unless the focus asks. Check
quietly: mention only what couldn't be confirmed, in a few words.

> Here's <id> in plain terms.
>
> **The problem**
> What is wrong or missing, and what found it and when, in a sentence or two. Then one bullet per
> main thing a person sees or can't do, a sentence or two each, up to about 7.
>
> **Impact if it's not fixed**
> - Who it hits: who is affected and who isn't, and whether data, money or security is at risk.
> - The wider risk: what it endangers beyond those people (legal, sales, trust, work it blocks).
> - How far it reaches: which users, pages, projects or environments.
>
> **Why it's being fixed this way**
> One bullet per main choice, up to about 7 (fold or drop the small ones), in the order the work
> runs: the choice in a few words, then why in a sentence or two -- the order of the tasks,
> deliberate trade-offs or widenings, what is reused instead of added, how it's proved (tests first,
> reviews, its PR), and what needs a person. No fix chosen yet: the first bullet says so, then what
> is known and what is still open (a `decision:` it waits on).

Plain bullets of one or two sentences: no sub-bullets, no bold inside them. No jargon without a
gloss, another card by its title rather than a bare id, dates as dates. For an epic, the problem is
its goal, and the last part is how it's split into cards and in what order.

### The first screen

Bare `/backlog-it` (and `board`) prints one screen of at most about 25 short lines, from
`status.py --first`: read-only facts and a written rule, no AI call, so the same board gives the same
answer. The skill prints it as-is and asks the choices as one select; it never picks for itself.

1. **DO NEXT** -- one plain sentence: what the board recommends now, and why, with the count in the
   sentence and each card or pull request it means on its own short line beneath, by title with id.
   Then the choices, 2-4, each `Name -- what happens`: the recommendation first, marked
   Recommended, with the strongest argument against it on the line under it (`against: …`); then
   the next steps of the rule that also hold; `Full status` last. No line is longer than about 110
   characters. Under the choices, one line counts the open pull requests by what each needs
   ("Pull requests: 2 ready · 1 out of date · 1 stalled"; see [After every merge](#after-every-merge-every-open-pull-request-is-sorted)).
2. **NEEDS YOU** -- each question waiting on you as one line (the card's title with its id, then its
   `decision:`: what waits, and the question), the first three, or "nothing waits on you". Held
   high-stakes cards are a count, then the three to five that free the most other cards (the ones
   for the weekly sitting), never the whole list. The same line says when a sitting is due (none
   on record in the last 7 days), or the day the next one is; while one is due, "Hold the sitting"
   is always one of the choices under DO NEXT. Then one line counting the running list: its
   open lines and how many areas they are in. Then, only when there are any: **Reopened** -- how many
   fixes did not hold, by title with id (the signal that matters most); and **Quiet cards** -- how many
   marked cards will close by themselves in the next 7 days, with the command that lists them (or,
   while the screen has room, that no card is marked yet). When the running list is shown too, the
   two counts share its line, so the fullest screen keeps to 25 lines without hiding a question or
   the held list.
3. **SINCE YOU LAST LOOKED** -- three lines: what shipped (cards closed as not needed are counted
   apart), what was found, what got stuck. "Last looked" is the last time the skill showed this
   screen: `--seen` writes `<board>/.last-seen.json` (the time, and the ids that were open, done and
   stuck). The file never reaches the board's git: a new board's `.gitignore` names it, and for an
   older board the helper adds the one line to the repo's own `.git/info/exclude`, which is local
   and never committed. With no such file, or one that cannot be read, the three lines cover the
   last 24 hours; when the look cannot be recorded (a read-only folder), the screen still prints and
   says so in one line. A card closed as done or as `shipped-tests-pass` counts as shipped; only
   `closed_as: not-needed` counts as not needed; `closed_as: expired` is counted apart ("2 expired": how
   many quiet cards closed by themselves since you last looked); any other `closed_as` value is
   named as it is. A bundle is named once, with each card it does on its own line beneath (`part: …`).
4. **TREND** -- one line: cards opened and closed this week, whether the pile grew or shrank, and the
   single biggest reason ("mostly new bugs (70 of 135)", "with 6 fixes shipped").

**The next-thing rule** -- the first step that holds is the recommendation:

| # | When | The board says |
|---|------|----------------|
| 1 | A card has a question for you (`decision:`) | answer it |
| 2 | An open pull request is ready as far as GitHub shows: no longer a draft, no conflict with main, every check finished and passed, and not behind main | release it: confirm its review, bring it up to date if needed, then release |
| 3 | Open pull requests are stuck or out of date: behind or in conflict with main, or a draft, a failing check or a running check with no change for 2 days | sort them |
| 4 | `PLAN.md`'s next wave can start (no card in it held, waiting, blocked or already running) and a lane is free | start that wave; if an open pull request changes a file one of its cards names, say so and offer to start the others |
| 5 | The plan is stale: every wave is done, or its next wave is stuck, or more than half the cards that can start are not in it | plan |
| 6 | More cards were opened than closed two weeks running (and the last groom is at least 7 days old), or the last groom is over 14 days old | groom |
| 7 | A card can start and a lane is free. While a plan is in force only a card it does not list: the plan keeps the order of the ones it does | start the next safe card |
| 8 | A weekly sitting is due: a held card can be brought, and none is on record in the last 7 days | hold the sitting (it needs your time, so it is the recommendation only when no earlier step holds; it is always offered as a choice) |
| 9 | None of the above | wait, and why (a wave is running, the lanes are busy, or nothing can start safely) |

The numbers are named constants at the top of `status.py`, each with its reason (`PR_STALL`,
`PLAN_STALE`, `GROW_WEEKS`, `GROOM_AGE`, `GROOM_REST`, `SIT`, `SIT_EVERY`, `SIT_REST`, `STALL_HOURS`). Pull requests come from `gh pr list`
in `repo`; a pull request named in a card's `pr:` is called by that card's title. With no `repo` or
no `gh`, steps 2 and 3 are skipped and the screen says so. A pull request that is simply moving (a
fresh draft, checks running) is not mentioned.

**What "ready" can and cannot know.** The screen says only what it can read. "Behind main" is worked
out by comparing the pull request's head with main (`gh api …/compare`), because a repo with no
branch rule never reports it; a pull request that is behind goes to step 3 with how far, and when
the comparison cannot be read the screen says "could not tell whether it is up to date". GitHub
holds no review in a repo where the owner's own agents review, so the screen never says a pull request is reviewed unless its card says so:
after each review the lead records it with `card.py set <id> reviewed="<date> ready <commit>"`
(the commit the review read) or `reviewed="<date> not ready"`. The screen reads "Review: recorded
on its card for this version" only when the value says ready and that commit is the pull request's head
now. A ready review of an older commit reads "recorded for an earlier version, so confirm it
again"; a not-ready one reads "its last review said not ready"; a value in any other shape counts
as no review. In all three the choice keeps "I confirm its review". Step 4 says what is running in plain
words: work that moved in the last 2 days is named, work marked in progress but quiet is only
counted, and a quiet card is never the example. It checks the files each
wave card names in `PLAN.md` against the files of every open pull request (`gh pr view --json
files`); when either cannot be read it says so. When some of the wave's cards share a file with
an open pull request, starting the others is the recommendation; when every card does, the
recommendation is to wait for that pull request, or release it, first.

### `sitting`

Held high-stakes cards never start by themselves, so they pile up unless someone brings them. The
owner's choice (2026-11-24): a short weekly sitting, the three to five that free the most other
work. `sitting.py` picks, says when one is due, and records the answers -- no AI call; the skill
writes each question (`/backlog-it`, Step 2c).

- **The pick** (`sitting.py pick`, read-only; the rule is `sitting` in `status.py`): the held cards
  -- high-stakes, open, with no question already waiting (those are under Waiting on you). The card
  that frees the most other cards comes first (every open card that waits on it, directly or through
  a card or epic it sits under), then the higher priority, then the older card. A bundle counts once:
  the bundle is brought, never its parts. At most five (`SIT`). The rest wait for a later sitting.
- **Due** (`sitting.py due`): a card can be brought, and no sitting is on record in the last 7 days
  (`SIT_EVERY`). The first screen says so in one line and offers one choice.
- **Each card is its own question**, never batched (`approval-block.md`): what it is by title with
  id, what waits and why in two plain sentences, 2-4 named answers that are the specifics, one
  Recommended with its strongest counter-argument, and always "Not now".
- **The record** (`sitting.py answer <id> "<answer>"`, what it does on stdin): only one of the
  card's own `answers:` names -- the skill writes the question and its answers on the card before
  asking -- so a plain yes is refused. One line under
  `## Answers` -- the date, the answer by name, what it does -- and `decision:` / `answers:` cleared.
  The card is then marked, for example `sat: 2026-11-25 answered 1a2b3c4d5e6f`: the day, and a print
  of the card as answered. An answered card is not brought again while it is unchanged.
- **Not now is kept** (`sitting.py not-now <id>`): written on the card the same way, and the card
  stays out for 14 days (`SIT_REST`), so it is not asked two weeks running. Any change to the card
  -- a new note, a new priority, new evidence -- brings it back at once.
- An answer starts nothing. Starting an answered card is `start <id>`, with the high-stakes gate
  as it is.

### One release a day

The owner's choice (2026-11-24): one release a day carrying that day's reviewed fixes, not one
release per fix. Each release used to move main, so every other branch had to rebase, and every
rebase clashed in `CONTENT_MANIFEST` because every branch had regenerated it.

`scripts/release-day.sh` (in the make-it repo; a project without it uses its own release steps):

1. takes only pull requests the sort calls READY -- into main itself (a stacked one, based on
   another branch, would bring that branch's unreviewed commits), reviewed for the exact commit
   that is the head now, at least one check ran on that commit and every one passed (none
   reported yet is not green), up to date with main; a pull request named by hand that is not
   READY is refused with the reason. Right before each merge it fetches the head again from GitHub
   and merges that exact commit only if it is still the one reviewed. A pull request from another
   repository is handled the same way: GitHub's own copy of its head (`refs/pull/N/head`), only as
   the commit reviewed;
2. builds one release branch from main in its own worktree and squash-merges each in turn. A
   clash in the manifest alone is not a conflict. Any other clash stops the run, names the pull
   request and removes the branch again;
3. writes the manifest: written once, at release time, from the merged files, then checked
   against them exactly;
4. runs the quick contract tests -- the ones that changed or that name a changed file; CI runs
   all of them on the release pull request;
5. prints the version commit, the commands, the note that closes each original pull request, and
   the cards to close.

It never picks the version number, and refuses one that is already a tag (here or on the origin)
or is not above `VERSION` on main. It sends the branch and opens the release pull request only
with `--version X.Y.Z --go`. It never merges and it never tags: the release pull request needs an
independent review and green checks on current main like any other, and those commands are
printed. `--dry-run` changes nothing. After the release, each original pull request is closed, not
merged: close it with a note that names the release, keep the branch, and add the release pull
request to the card's `pr:` so `reconcile --prs` closes the card from facts.

**Why every pull request still carries a matching manifest.** The installer and `/make-it update`
read `CONTENT_MANIFEST` from the tip of main, and main has no branch rule, so the CI check that
fails a pull request whose manifest does not match its files is the only thing that stops a stale
manifest reaching users. Letting fix pull requests skip the manifest would mean loosening that
check, so it stays as it is. The clash is removed where it cost time instead: the release writes
the manifest itself, and a branch that must rebase settles it with one command,
`content-manifest.sh generate . --write`.

### After every merge: every open pull request is sorted

The owner's rule (2026-11-24): on every merge, check every open pull request and sort it by what
it needs. `sync-prs.py --sort` does it from facts, no AI (`gh`: draft or not, GitHub's merge state,
how far behind main, each check, the last activity; the board: the card a pull request belongs to
-- one whose `pr:` lists it, else one its title names -- and that card's `reviewed:` line). Each
pull request lands in exactly one group, the first that holds:

| Group | When | The action |
|-------|------|------------|
| WILL NEVER MERGE | Its card is already closed, or main already holds everything in it | close it with a note, keep the branch |
| NEEDS YOU | Its card has a question only you can answer (`decision:`) | a one-click question |
| STALLED | Still being worked on (a draft, or checks not finished) with no activity for 48 hours (`STALL_HOURS`) | chase its lane, or take it over |
| OUT OF DATE | It is stacked on another branch, conflicts with main, or is behind it | rebase it onto main (a stacked one once its base is in main, pointed at main); its checks run again |
| CAN BE SETTLED | A check fails, or its last review said not ready; or every check passed and no ready review of this exact commit is on its card | `/resolve-it` for the failing check or the finding; an independent review for the missing one |
| READY | Into main, reviewed for this commit, at least one check ran on it and every one passed, up to date with main | release it with the day's release |

Each line names the pull request by its own title and number, the card it is for, why it is in
its group, and the action. A pull request that is being worked on and active is counted as "still
moving" and left alone. One whose facts cannot be read is listed as not sorted, never guessed;
when GitHub cannot be asked at all, the helper says so, sorts nothing and exits 2.

It runs without anyone remembering: `reconcile --prs` ends with the list (so a groom, a dispatch
and `/resume-it`'s catch-up all print it), the skill runs it after every merge and every release,
and the first screen counts each group.

### Plain words on the board

Every line the board prints or writes names a card by its **title with its id** --
"Export drops the last row (E07-S3)" -- never a bare id; a long title is shortened at a word
boundary. A pull request is named by its card when a card's `pr:` lists it, else by its own title
with its number. This holds for `status.py`, the first screen, `PLAN.md`, `GROOM-PLAN.md`, the
dispatch announcements and every "waiting on you" list. (`BOARD.md`'s status lines keep their short
form: other skills read them.) A message to the owner follows `approval-block.md`, A message to the
owner: a few plain lines, one update a day unless the owner is needed, every question one click.

### The running list

A review finds faults that were there before the change (`approval-block.md`, A review sorts its
findings). One that can lose data, leak a secret, send something wrong, or tell the person
something untrue becomes a card. Any other goes on the **running list**: one `## Running list: <skill or area>` section per skill or area, on the epic card the work's card sits under
(the area is the card's `category:`), one line each, written with
`card.py append <epic id> "Running list: <skill or area>"`:

`- <the fault, in plain words> (<file>) · found <date> in "<the work's title> (<its id>)"`

A lane starts by reading the running list for the area it is working in. It fixes the lines that
sit in files it is changing anyway, inside its own work, and clears each one by appending a line
under the same section: `- fixed <date>: "<the first words of the line>" · <the pull request or
commit>`. A line is open until a `fixed` line quotes it. The first screen counts the open lines
and their areas. The list is never turned into cards in bulk; `groom` reads
it as evidence. With no board, the line goes in the lane's report under "Already there" and stops
there.

### `status`

Bare `status` prints one report from `status.py`: read-only, no AI call, under a second on a
365-card board, and the same answer every run. It shares the card reader and the status-line,
waiting and can-start rules with `regen-board.py`, so the report and `BOARD.md` never disagree.

- **In flight** -- by stage, not status: the board's Now fixing and Shipping lines, then other
  in-progress work; each with its count and oldest idle card.
- **Bundles** -- only when there are any: each open bundle once, with its ground, how many of its
  parts are still open, and every part by its title with its id and whether its own check has
  passed. The first line of the report counts **things to do**: a bundle is one, however many cards
  it does.
- **Up next** -- the board's Next up bug, `PLAN.md`'s next unmerged wave ("covers N of M
  candidates; K new since (new bugs first, the rest after its waves)"), and the top stories / tasks / spikes that can
  start.
- **Burn-down** -- per week for 4 weeks: opened, closed, net, open at week's end; then a forecast
  ("clear in ~N wks", or "growing, no finish at this rate" plus how long the open cards would
  take with no new ones).
- Every card is named by its title with its id.
- **Needs you** -- Waiting on you (top 5), then **every** held P1, oldest first, with P2/P3 held
  as a count. A card already under Waiting on you isn't repeated. `dispatch` ends with this section.
- **Drift** -- Now fixing cards idle 2+ days (lanes work in hours: the lane probably stopped), other
  in-progress work (not bugs) idle 14+ days, Shipping cards idle 14+ days (merged? run `reconcile --prs`),
  reopened cards (a fix that did not hold), a `PLAN.md` whose waves are all merged or whose next wave is stuck on a held, waiting or blocked
  card (re-plan).
- **Epics** -- done / total per epic, most open first. **Cycle time** -- median days from Reported
  to shipped, by priority.

Dates come from the board's git history: the last commit that set a card `done`, and the last
that touched it; renames are followed, and the weeks start at
the board's first card. A card that entered git already done (a seed or an import) is left out of
the weekly opened / closed counts, and cycle time counts only transitions git saw. With no git,
it falls back to `created:` / `updated:` and says so. Lists show the top 5. Runs on Python 3.9+.

### `done <id>`

A brief, **non-blocking end summary** -- what actually changed (tests/build, where applied, the
commit) and the suggested next item. Then `status: done`, drop any `pin:`, bump `updated:`,
regenerate, sync, `slack-notify.sh done <id> "<title>"`.
