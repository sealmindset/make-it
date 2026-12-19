# Backlog Board Reference -- part 2 of 2

Continues `backlog-board.md` (same folder), which says how the two files fit together. This file holds the Subcommands from `combine` on (`combine`, `expire`, `reconcile`, `dispatch`, `plan`, `groom`, the high-stakes gate), and every section after them.

---

### `combine [filter]`

The owner's words: look at the cards "to see where we can combine if their synergy supports without
watering down what each card is meant to address". Three grounds, not only exact duplicates:

- **Same file** -- cards that change the same file or skill are done in one sitting.
- **Same root cause** -- symptoms of one fault become one piece of work for the cause.
- **Same goal** -- several cards become tasks under one measured goal.

`combine` runs on its own (`/backlog-it combine [filter]`), as a step of `groom`, and at capture when
a new card clearly belongs with an open one. **It proposes. Nothing combines without the owner's pick.**

1. **The facts come from a helper, not from an AI's mood.** `shrink.py combine [filter]` (read-only,
   no AI call) prints candidate groups with the facts they share: cards that name the **same files**,
   cards of the **same skill** (`category:`), and cards that already **wait on each other**. It only
   considers open cards nobody has started that are in no bundle, never groups a high-stakes card
   with one that is not, and says when a group is too big for one bundle. `<filter>` is `plan`'s; a
   single card's id shows only the groups that card is in.
2. **Where the files come from.** A card lists the files it would change in ONE place, the
   frontmatter field `files: [src/export.py, src/csv.py]` (repo-relative). Three writers fill it:
   `plan` writes it for each card it puts in a wave (the `files` its route call returns); a `groom`
   grounder writes it from the code it cites as evidence; A lane writes the files it really changed
   when it opens its pull request. Each uses `card.py set <id> files="[…]"`. A card with no `files:`
   yet is grouped by the file names its text mentions, and the helper says which it was ("from its
   `files:`" or "named in its text"). Release bookkeeping every change touches (the version file, the
   changelog, the manifest) never counts.
3. **The judgement is the AI's, and its reason is written down.** Same file is a fact. Whether a
   group has the **same root cause** or the **same goal** is a judgement: the AI reads the groups and
   the cards, proposes at most five bundles, and gives each one its ground and the evidence in one
   line (the files, the fault, or the goal). A proposal it cannot give evidence for is dropped.
4. **One click.** The proposals go to the owner as one multi-select ask (`approval-block.md`): one
   option per proposed bundle, each saying which cards (title with id), on which ground, and the
   evidence in a line; no "all of them"; a bundle not picked is not made, and a dismissed ask makes none.
5. **Make each picked bundle** with `shrink.py bundle <id> <id> …`, the text on stdin:
   ```
   title: <the bundle's title, plain words>
   ground: same file | same root cause | same goal
   why: <the evidence, in a line>
   <id>: <that card's own check: how we will know its point is met>     (one line per card)
   ```

**What a bundle is, so nothing is watered down.** One piece of work -- one lane, one pull request --
with one card of its own (`bundles: [ids]`, `ground:`). That card LISTS each original card with ITS
OWN check under `## Parts`. The original cards are not deleted and not merged: each stays whole and
readable, is only marked `bundledIn: <the bundle's id>`, and **closes only when its own check
passes** -- `shrink.py part-done <id>` with what showed it on stdin. A plain `status=done` on a part
is refused, and so is closing the bundle while a part is open; `reconcile --prs` leaves a released
bundle open, naming the parts, until every part has passed. A part whose check fails is taken out
(`unbundle <its id>`) and goes back in line, so the rest can still ship.

**A bundle's state is its parts' state, worked out from its parts every time the board is read and
never stored** on the bundle card (`regen-board.py`'s `lift` and `needs`, which every helper reads
through). So a part that changes after bundling carries the bundle with it: the bundle is
high-stakes if any part is (held, never in a wave); it waits on your answer if any part does (the
question is listed once, on the part); it waits on whatever any part waits on, and on a part
somebody started alone; it conflicts with whatever any part conflicts with; it takes its parts' highest
priority (and drops when they are lowered) and their pin; and it is one-at-a-time in every `serial` category a part is in.
A part's own `pr:` is not lifted: one pull request does the bundle, and it is the bundle's.

**A bundle counts as ONE thing to do**, and its parts are still shown by title with id: `BOARD.md`
lists the bundle with a `part:` line per card, and Next up never offers a part; `status` counts
"things to do" and lists every bundle with its parts; `scope.py` puts the bundle in a plan's or a
groom's scope and never its parts (they come under `bundles`); `plan` gives the bundle one place in
a wave and writes it as `<title> (<id>), a bundle of N`; the first screen names it once with its
parts beneath. A bundle waits on whatever its parts wait on, and a card that waits on a part waits
on the bundle.

**The limits** (named constants in `shrink.py`, each with its reason):
- `BUNDLE_MAX` = 5 cards, and `SITTING` = 8 points of size (XS 1, S 2, M 3, L 5, XL 8; no size
  counts as M): a bundle is at most five cards **and** one sitting. Past that the helper refuses and
  says to split.
- **A high-stakes card is never bundled with a card that is not**: the gate must not be lost. A bundle
  of high-stakes cards is held like any other, and so is a bundle one of whose parts becomes
  high-stakes later.
- Cards of different priority may bundle, and the bundle takes the highest. It is a bug if any of
  its parts is one, so it keeps its place in the bug line.

**`unbundle <id>`** -- one command, and it loses nothing. With a bundle's id, every open part goes
back in line and its file is byte for byte what it was before; the bundle card is kept, closed as
`unbundled`. With a part's id, only that card goes back (a bundle left with one card is un-bundled
whole).

### `reopen <id> <what was seen>`

For a fix that did not hold, or a closed card someone wants back. `shrink.py reopen <id>`, the
person's words on stdin, word for word. The card goes back in line: `status: backlog` (a bug at
`stage: Reported`), `closed_as:` removed, `reopened: <date>` set, and the words quoted under
`## Reopened (<date>)` with how it had been closed. Its old `pr:` moves into that note, so the
merged pull request that closed it never closes it again; every earlier note stays. A card that is
not closed is refused (add what was seen with `card.py append`). The first screen counts reopened
cards, and a card a person brought back never expires.

### `expire [--dry-run]`

The owner's choice (2026-11-24): "Yes, after 30 days, never a safety one". A card that nobody asks
for closes itself after **30 quiet days**, with a note saying why, who judged it safe, and how to
bring it back (`status: done`, `closed_as: expired`; never deleted; `reopen` brings it back).

**No mark, never.** Whether a card is safe to close, and whether anyone asked for it, cannot be read
from its fields or headings: a security matter may use no security word, and "the owner asked" may
sit in any sentence. So the rule is turned round, which is what "when it cannot be told, it does NOT
expire" means. A card can expire ONLY if a judge who read the whole card marked it:

```yaml
expires: ok
expires_why: a tidy-up of names; it cannot hurt anyone, and nobody asked for it   # one plain line
expires_by: groom        # who judged: groom (its judge) or you (the owner's pick)
expires_of: 3f9a1c0b7d2e # set by the helper: a print of the whole card that was judged
```

Two judges give the mark, and nobody else:
- **`groom`'s judge** (step 2, Safe to close when quiet) reads the whole card and answers four
  questions, each `yes`, `no` or `unsure`: can it lose data, leak a secret, send something wrong, or
  tell the person something untrue (`"can_hurt"`)? Did a person ask for it, in any wording, anywhere
  in the card (`"person_asked"`)? Is it a rule the product must meet, such as `maturity: mandate`
  (`"must_meet"`)? Does anything else on the card say to keep it (`"keep"`)? On any `yes` or `unsure`
  there is no mark. Only four `no`s give one, written with `shrink.py stamp <id> --by groom` (the
  reason on stdin).
- **The owner**, picking cards in a one-click list (a multi-select, one option per card with its
  title and the reason in a line, no "all of them"): `shrink.py stamp <id> --by you`.

**The helper stays no-AI.** `shrink.py expire` closes only marked cards, and **every hard rule still
applies on top of the mark**, so a wrong mark alone cannot close a protected card. `shrink.py stamp`
refuses a card a hard rule protects. **An edit clears the mark**: the print covers the whole card, every field and every section, so any
change after the judgement -- a new note, a new section, a changed title or field -- means the mark
does not count (the judgement was about the old card) until a judge marks it again. Only bookkeeping a
helper itself writes is left out of the print, and so leaves the mark standing: `updated:`, the
`expires…` fields, `mode:`, `plan:`, `files:` and `reconciled:` (the named constant `STAMP_SKIP`).

**Never expires**, marked or not:
- a bug (`type: breakfix`), or a card whose type is not recorded;
- anything high-stakes (`stakes: critical`, or a `## High-stakes` section), and `maturity: mandate`;
- a card the owner captured himself (`## Captured`): his own reports never expire;
- a card with a question, an answer or an owner decision on it, or one that was reopened;
- a pinned card; a card with a pull request; a card another open card waits on; a part of a bundle
  that is still open, and the bundle itself; a card somebody has started;
- a card whose title or category holds a safety word (the named constant `SAFETY`): a guard on top of
  the judge, never the judgement;
- a card with no date that can be read.

**Quiet** means no change to the card and no change to any card that mentions its id; a date in the
future counts as today. `expire --dry-run` lists what would close, what will close within 7 days,
what could close later, and why every other card is kept, and writes nothing; `--dry-run --as-of
YYYY-MM-DD` works the same out for a later day (dry run only: a real expire always uses today).
`groom` runs it. The first screen counts the marked cards that will close in the next 7 days and
says how many closed since the last look; with none marked, it and the dry run say "no card is
marked as safe to close yet: groom marks them" (on the first screen only while it has room). The 30
and the 7 are the named constants `EXPIRE_DAYS` and `EXPIRE_WARN`.

### `reconcile [<id> | all]`

Code-grounded reconciliation. For each open card (or the one given), run a three-rung
**verification ladder** through a headless `claude -p` (tools `Read,Glob,Grep,Bash`, cwd =
settings `repo`), auto-apply high-confidence reversible verdicts, and flag the rest. **`built`
needs all three rungs -- a false "done" hides real work. Never trust the card over the code.**

1. **CODE** -- find the implementation (routes, models and migrations, components, agents --
   whatever the stack has) and cite `file:line`.
2. **TESTS** -- find the covering tests; report green/red if runnable headlessly, else their
   presence and the last CI signal.
3. **LIVE** -- check the live system the project names (its `CLAUDE.md` / `app-context.json`):
   HTTP probe, UI, or data. If it needs auth that can't safely be probed, say `unknown` -- never
   guess.

The engine returns **strict JSON per card**:
```json
{
  "item": "E20",
  "verdict": "built|partial|not-built|unknown",
  "confidence": 0.85,
  "evidence": {
    "code": ["src/lib/export.ts:1 -- ExportService"],
    "tests": ["tests/unit/export.test.ts -- 12 passing"],
    "live": ["GET /api/export 200"]
  },
  "gaps": ["multi-page export errors live"],
  "proposed_action": { "kind": "mark_done|close_dup|restatus|split|none", "to_status": "done", "dup_of": "", "why": "one line" }
}
```

`built` = code ✓ + tests ✓ + live ✓ · `partial` = code ✓ but tests missing/red or live failing ·
`not-built` = no meaningful code · `unknown` = not enough signal.

**Auto-apply** when `confidence ≥ 0.8` AND the action is reversible and non-harmful (`mark_done`,
`close_dup`, `restatus` -- never `split`); otherwise flag for the human. Each auto-apply sets `reconciled:` on
first use, bumps `updated:`, and appends:
```markdown
## Reconciliation (YYYY-MM-DD)
- verdict: built · confidence: 0.85 · via: code+tests+live
- evidence: src/lib/export.ts:1, tests/unit/export.test.ts (12 passing), GET /api/export 200
- action: mark_done -- undo available (`/backlog-it undo`)
```

Then regenerate, sync (commit `reconcile: <summary>`), notify, and print:
```
Reconcile run -- YYYY-MM-DD -- N items checked
  built: N  (auto-applied mark_done: ...)
  partial: N  (flagged: ...)
  not-built: N  (no action)
  unknown: N  (flagged: ...)
Auto-applied: N actions  |  Flagged for human: N items
```

Flags: `--prs` (no AI: `sync-prs.py` closes cards by the shipped-means-done rule, on facts `gh` gives
and nothing else. A card is done, `closed_as: shipped-tests-pass`, when every PR in its `pr:` is
closed and one is merged, a release carries that merge (the repo's newest tag holds the merge
commit; a repo with no tag at all releases by merging), and every check that ran on that release
passed. The card gets a `## Shipped means done` block: the evidence, that no real run confirmed it,
and how to reopen it. **When a fact cannot be read it says so and leaves the card**: checks that
could not be read, are still running, did not run at all, or failed ("a test says otherwise"); a
merge no release carries yet; a PR still open or closed without merging. A fix whose own PR was
closed and carried by a release PR lists both in `pr:`. A bundle is left open, its parts named,
until each has passed its own check. A card with no `pr:` is never guessed
from its text: a Shipping card without one is listed to set by hand, as is a `repo#N` short form
(use the PR's URL). Each card is re-read at write time, so another session's move wins. Never
backward. No `gh` → the PR step is skipped and said so) · `--fast` (code rung only) · `--deep <id>` (run the project's unit and end-to-end tests
headlessly for one card) · `--dry-run` (print what would apply, write nothing) · `--dispatch`
(run `dispatch` afterwards).

### `dispatch [--dry-run]`

Autonomous "do the next thing" -- a hands-free way to call `start`. **It never bypasses the
green gate or the harm gate** in the standing preamble.

0. **Stages first, then the plan.** Run `reconcile --prs` (`--dry-run` under `dispatch
   --dry-run`) so Shipping is true and released fixes are closed. **New bugs first:** fill free lanes with bugs the
   plan doesn't list, by step 1's rules -- bugs before improvements holds even mid-plan. **Then the
   plan, which stays in force for the cards it lists**: cards changed since it was written keep
   their place, and other new cards go after its waves. **Re-plan** when every wave is merged, when
   its next wave can't start (a card in it is held, waiting on you, or blocked -- `status` flags
   "PLAN.md stuck"), after a spike's finding lands, or when asked (`plan`); no `PLAN.md` → the
   steps below. (A stricter "any change makes it stale" rule went stale within hours on a busy
   board, and the re-plan it demanded was skipped every time.) Take the first wave whose cards
   aren't all merged, and start it only when every card
   in the waves before it is done and none of its own cards is in
   progress. Each card must still pass step 2's excludes; one that fails waits. A `dispatch-it`
   wave → its cards as `/dispatch-it` lanes, once they fit the free lanes (`lane_cap` minus the
   lanes running); a `solo`, `spike`, or `subagent-it` card → `start`
   it (a `subagent-it` card still waits for its plan's go; a proposed spike waits for
   `plan --apply`). Held cards are never taken.
1. **Bugs first -- fill free lanes.** Take bugs from the top of the line and fill free lanes up to
   `lane_cap` under the [Parallel lanes](backlog-board.md#parallel-lanes) rules, each started in its own worktree
   via `/dispatch-it` (one agent per card, running the `/debug-it` method).
1b. **Every lane says its card back first** (`restate.md`, A builder's restatement) -- here, under
   `groom --dispatch`, and for each wave of a `plan`, which all start through `dispatch`. Its first
   reply is `STATUS: RESTATED`, before it changes a file. Check it against the card's `## In my
   words` (a card never confirmed: its Goal, Constraints and Definition of done). A match gets `Go`.
   **A mismatch holds the lane** instead of running it: stop the agent, change nothing on the code,
   and set the card's `decision:` to one plain line -- what the lane read, how the card reads
   differently, and the question -- with `answers:`
   `Card's reading -- run it as the card says | Lane's reading -- the card is updated to it, then it
   runs | Neither -- say it back to me again`. Log the hold and why on the card; the next card takes
   the free lane.
2. **No bugs waiting -- start one item.** Improvements wait behind bugs, and run one at a time:
   - Filter to reconcile verdict `not-built` or `partial` (if reconcile hasn't run: `status:
     ready` or `backlog`).
   - Exclude: high-stakes cards (never auto-selected -- log the skip and why); anything it
     waits on unfinished (its own `dependsOn` or an ancestor's -- see What a card waits on); an
     open `decision:` (waiting on you); a `conflictsWith` card in progress; file
     overlap with any in-progress card's reconcile evidence.
   - Sort: P1 → P3, then never-reconciled first, then oldest `updated:` first. Pick the top.
3. **Announce** each pick -- `Dispatching <title> (<id>) [category] P# · <verdict> · confidence
   <c>` -- so the human can interrupt, then run `start <id>` with every gate in place.
4. Append to each card, then sync (commit `dispatch: started <id>`):
   ```markdown
   ## Dispatch (YYYY-MM-DD)
   - auto-dispatched by /backlog-it dispatch
   - verdict at dispatch: not-built · confidence: 0.82
   ```

5. **End with what needs you** -- `status.py <board> --needs-you`, every time (also under
   `--dry-run`): the decisions waiting on you, and every held P1, oldest first, so a high-stakes
   card that dispatch rightly never takes still comes back to you. Anything else the reply lists for
   the human is readable cold: its title, what waits and why, 2-4 named answers, a batch as one grouped line, a high-stakes item never batched (`approval-block.md`, A list of asks).

Armed by default; `--dry-run` prints the picks without starting anything; everything is logged
and reversible.

### `plan [filter] [--with-deps] [--apply] [--dry-run]`

**How and in what order.** One AI pass reads the project's `handoff.md` and the board, routes
each card that could start to an execution mode, and orders them into **waves** -- the path that
**finishes soonest with every gate held**. `groom` decides *what next*; `plan` decides *how to
run it*. It does no per-card code check of its own (it reuses recorded evidence; run `groom` to
re-ground). One headless call: about a minute on a small board, ~10 on a 100-card board. The plan
then leads `dispatch` for the cards it names until its waves are merged (see `dispatch` step 0).

**Scope -- the filter, and `--with-deps`.** `filter` = a card id (an epic, or one story -- a card
with children means its open cards), a status, a priority, or a category; none = every open card.
`scope.py` resolves it, so the gate knows exactly which cards the plan owes. Without `--with-deps`,
a filter card that waits on an open card outside the filter is skipped ("waits on E02-S3, outside
the filter -- `--with-deps` pulls it in"). **`--with-deps`** pulls that chain in instead: every
open card the filter's cards wait on ([What a card waits on](backlog-board.md#card-frontmatter)), across epics,
then what those wait on, all the way down. Only upstream -- never the cards that wait on the
filter -- and `conflictsWith` is not followed. Pulled-in cards are planned like any other, under
the same order (finish soonest, so a chain on the critical path usually lands early), and the plan
holds the filter plus its chain and nothing else from the board. The use: put one epic first --
`plan E04 --with-deps` -- without its cross-epic prerequisites falling out of the plan. A chain
card that can't run (held, waiting on you, in progress, blocked, or in a loop) skips the cards that
need it, and the reason names the chain. Written `dependsOn` is often missing, so a `--with-deps`
call also **suggests links** (step 2); `--apply` writes them and plans what they pull in.

**The mode rubric:**
- **spike** -- unknowns dominate: open questions that change the approach, no code evidence, an
  unfamiliar outside system. Timeboxed; the output is a finding, then plan again.
- **solo** -- one coherent change; small; or tightly coupled / needs whole-system context.
- **subagent-it** -- splits into **3+ ordered tasks** (size is a hint, not a gate); needs a
  `## Task N` plan (Plan format below).
- **dispatch-it** -- **3+ independent cards** (up to `lane_cap`): disjoint files and written
  data, no shared root cause, no two of one `serial` category. Bugs that share a cause → one
  `solo` `/debug-it`, never parallel lanes.
- **held** (not a mode) -- high-stakes: `stakes: critical` or a [High-stakes gate](#high-stakes-gate)
  signal. Never in a wave; it needs the alignment brief and an explicit go.
- **skipped** (not a mode) -- a candidate that must wait: an open card it waits on that isn't
  planned in an earlier wave (in progress, blocked, held, waiting on you, in a loop, or outside the
  filter without `--with-deps`), files an in-progress card is changing, or an open `decision:`
  (waits on you). Its reason names what it waits on, down the chain: `waits on E02-S3 → E05-S1
  (held)`.
- **Order** -- bugs before improvements (the bug queue rule), then most-unblocking first, a spike
  before the work it de-risks, near-done wins, then the parallel waves. Shipping stays one PR at
  a time. A **wave** is one step: a `dispatch-it` wave runs its cards side by side; any other
  wave is one card. Waves run in list order.

1. **Gather.** **Scope first:** `python3 ~/.claude/make-it/backlog/bin/scope.py <board> [filter]
   [--with-deps] > <tmp>/scope.json` (read-only; exit 2 = the filter names a card that isn't on the
   board -- say so and stop; a `notes` entry that nothing matches -- say so and stop). **Candidates**
   are its `scope` list: open leaf cards (no card names them as `parent` -- an epic whose children
   are all done is a container, not work) with status `backlog`, `ready`, or `designing`. Pass each
   one's frontmatter and full text except the Captured and triage blocks, plus the repo files it
   cites, and the scope JSON itself (`pulled_in` with what each is for, `outside`, `waits`, `loops`,
   `notes`). **Context:** the
   in-progress cards (id, stage, and the files they change -- their `files:`, their branch diff when there is
   one, else the files they cite), `<repo>/handoff.md` if present (Next Steps, Failed Approaches -- the
   board wins where they disagree), `GROOM-PLAN.md` and `STRATEGY.md` if present, settings
   `lane_cap` and `serial`, and the High-stakes gate's signal list. A card with `mode_by: you`
   keeps its mode. **Release bookkeeping** that every change touches (version file, changelog,
   generated manifest) never counts as shared files -- the serial ship queue reconciles it.
2. **Route** with `claude -p --model <route> --allowedTools "Read,Glob,Grep"` (cwd = settings `repo`;
   `<judge>` instead with `--with-deps` or 100+ candidates -- [Which model does what](backlog-board.md#which-model-does-what)), passing
   all of the above, the rubric, and today's date. Look up files only for cards that could share
   a dispatch wave; give them as repo-relative paths, and `data` as the exact tables, buckets, or
   queues the change *writes*. It returns **strict JSON only**:
   ```json
   {
     "waves": [
       { "why": "one line",
         "items": [ { "id": "E04-S2", "mode": "solo|spike|subagent-it|dispatch-it",
                      "reason": "one line", "files": ["src/a.ts"], "data": ["table:orders"],
                      "spike": { "question": "...", "timebox": "2h" }, "proposed": false,
                      "plan_tasks": ["Task 1 title", "Task 2 title", "Task 3 title"] } ] }
     ],
     "held":    [ { "id": "E09-S1", "why": "high-stakes: <signal>" } ],
     "skipped": [ { "id": "E04-S5", "why": "waits on E04-S1" } ],
     "links":   [ { "id": "E04-S2", "needs": "E07-S1", "why": "one line",
                    "evidence": "src/orders.py: E07-S1 creates table:orders, which E04-S2 reads" } ]
   }
   ```
   A spike that isn't a card yet has `"proposed": true` and a new id (next free under the epic).
   **`links`** -- `--with-deps` only: a scope card that plainly needs an open card **outside** the
   scope that no `dependsOn` names (a table it reads that the other creates, an API the other
   builds), each with the evidence. A card already in the plan isn't a link -- the waves order it.
3. **Gate.** `python3 ~/.claude/make-it/backlog/bin/check-plan.py <board> <plan.json> --lane-cap
   N --scope <tmp>/scope.json` (add `--serial a,b` when settings has any). It enforces the hard
   rules: waves in list order; a dispatch wave is 3..`lane_cap` cards that share no files, data,
   or serial category and each name repo-relative files; `stakes: critical` cards are never in a
   wave; every open card a card waits on (an ancestor's `dependsOn` included) comes in an earlier
   wave; only scope candidates sit in waves, and every one is accounted for; each link goes from a
   scope card to an open card outside the scope that it doesn't already wait on, wouldn't make a
   loop, and gives its evidence. Violations → re-run the call once with them appended; still
   failing → stop, print them, write nothing.
4. **Write.** `PLAN.md` at the board root; `mode:` on each planned card (never over
   `mode_by: you`), and `files:` with the files the route call gave for it (`combine` reads them); for each `subagent-it` card with no plan, a **draft** plan at
   `items/<epic>/plans/<id>.md` (Plan format, `status: draft`) linked as `plan:`. Proposed spikes
   are filed only under `--apply` (a `type: spike` card, plus the target card's `dependsOn:` on
   it). **Suggested links**, too, are written only under `--apply` and before `PLAN.md`: for
   each, `card.py set <id> dependsOn=[<what it had>, <new id>]` and an `append <id> Links` line
   (`<new id> -- <why> · <evidence> · via plan --with-deps`), then re-run `scope.py`; if the
   scope grew, route and gate **once more** so the newly pulled-in cards get their waves. Links
   that second pass finds are listed, not written -- one round, no chase. A written link stays
   even if that second gate fails (it's true either way; only the plan isn't written). Without
   `--apply` they're listed under Proposed links and the card that would wait keeps its place.
   Drafts never run without the user's go. Bump `updated:` on touched cards, regenerate,
   sync (commit `plan: <summary>`). `--dry-run` prints and writes nothing.
5. **Report.** The waves, one line each, then the held block, what's skipped and why (the chain,
   for a pulled-in wait), what was pulled in and for which filter cards, and the proposals --
   spikes and links, with the `--apply` command that files them.

**`PLAN.md`:**
```markdown
# Run Plan -- YYYY-MM-DD  (scope: <filter>[ + N pulled in])
> /backlog-it plan · handoff.md + N open cards · finish soonest, every gate held · start/dispatch run it

## Waves
1. **solo** · <title> (E02-S1) -- <reason>
   (a pulled-in card: `1. **solo** · <title> (E07-S4) -- pulled in for <title> (E04-S2) -- <reason>`)
2. **dispatch-it** ×3 · <title> (E05-S1) · <title> (E05-S2) · <title> (E05-S3) -- <why they're independent>
   - <title> (E05-S1) -- <reason> · files: src/a.ts
3. **spike** (2h) · <title> (E04-S9) (proposed) → de-risks <title> (E04-S3) -- <question>
4. **subagent-it** · <title> (E04-S3) -- plan: items/EPIC-04-…/plans/E04-S3.md (draft) -- <reason>

## ⚠️ Held -- needs the alignment brief and an explicit go
## Skipped -- waits on
- <title> (E04-S6) -- waits on <title> (E02-S3) → <title> (E05-S1), which is held
## Pulled in -- the chain behind the filter   (--with-deps)
- <title> (E07-S4) -- needed by <title> (E04-S2)
## Proposed (filed with `plan --apply`)
- spike: <title> (E04-S9) -- <question> (2h)
- link: <title> (E04-S2) waits on <title> (E07-S1) -- <why> · <evidence>
```

A bundle (`scope.json`'s `bundles`) is one card to plan: it takes one place in a wave, written
`<title> (<id>), a bundle of N`, and its parts are never planned on their own.
Every card in `PLAN.md` is its title with its id, the id in brackets right after the title; a
wave's cards come before its first ` -- `, and the reason after it may name other cards the same
way. `status.py` reads both this form and the older one that led with bare ids.

**`mode <id> <mode|auto>`** -- the human override: sets `mode:` and `mode_by: you`; `auto` removes
both so the next `plan` decides. Regenerate, sync.

### Plan format

The `## Task N` plan that `/subagent-it` runs (and `/resume-it` writes for 3+ ordered tasks).
With a board it sits next to its card, `items/<epic>/plans/<id>.md`, linked as `plan:` -- so a
plan is as private and as backed up as the board. With no board: `.make-it/plans/<slug>.md` in
the project, committed with the work.

```markdown
# Plan -- <title>
_Card: <id> · drafted YYYY-MM-DD · status: draft_

## Goal
## Global Constraints
## Task 1: <title>
- Files: <paths>
- Do: <the change>
- Test: <the check that proves it>
- Done when: <observable result>
## Task 2: <title>
```

`/subagent-it` runs only an approved plan: `status: draft` → the user's go → `status: approved`.
The go is one ask: what the plan changes (its tasks and the files they touch), the evidence (what
the card and the code show), what it touches and how to undo it, anything unusual (a migration, a
sign-in or permission change), and the one thing to check -- answered `Approve -- runs it` |
`Change first -- say what` | `Not now -- stays a draft`. A draft with no go stays a draft.
`task-brief PLAN_FILE N` reads the `## Task N` headings.

### `groom [filter] [--with-deps] [--apply] [--dry-run] [--dispatch]`

**Throughput grooming:** reorder and reshape the board so more finishes sooner -- sequenced by
what **unblocks the most**, not by the priority field. **groom proposes; it changes the board
only under `--apply`** (and even then never splits or kills on its own). `filter` = a card id (an
epic, or one story), a status, category, or priority, resolved by `scope.py` as for
[`plan`](#plan-filter---with-deps---apply---dry-run) (default: all open cards). **`--with-deps`**
adds the chain behind the filter (`scope.py --with-deps`): the pulled-in cards are grounded and
ranked too -- one grounder each, so a long chain costs more -- and marked `pulled in for <id>` in
the burn-down. A missing link a grounder finds is a 📋 proposed Board delta, written as `dependsOn:`
only under `--apply` and not re-grounded this run (the next `plan --with-deps` pulls it in).

**AI-powered by default.** Running `groom` (or `groom strategy`) is itself the opt-in to
multi-agent, high-effort reasoning: fan out one grounder per card with the **Workflow** tool (model
`ground`; each grounder's brief ends: "Report plainly (`approval-block.md`, A message to the owner): a few short lines in plain words, each card or pull request by its title with its id."), then hand every verdict to one agent on model `judge` for steps 2-5, at high effort
([Which model does what](backlog-board.md#which-model-does-what)). Don't ask permission for it; the user doesn't need any extra keyword.

0. **Close what is already settled, with no AI.** `reconcile --prs` (fixes released with passing
   tests are done), then `shrink.py expire` (marked quiet cards close; `--dry-run` under
   `groom --dry-run`). Say both counts in the report.
1. **Ground in code (reuse `reconcile`).** Run the reconcile ladder for every card in scope --
   `--dry-run` by default; `--apply` lets reconcile auto-apply as usual. For `partial`, name why:
   **unbuilt**, **untested**, or **unverified**. Each grounder also writes the files the card would
   change as `files:` (from the code it cites), so the next `combine` has facts.
2. **Clean the board.** From the verdicts: **close** finished cards, **merge** duplicates,
   **restatus** drift, **split** epics too big for one pass into the smallest shippable slices
   (the "minimum lovable loop"), **carve out** deferred work into its own card (never hold a
   delivered feature open), **flag** mis-scoped cards. Close / merge / restatus apply under
   `--apply`; **splits, deferrals, and kills are always proposals**.
   **Needed or not.** Before anything is ranked, ask of every card in scope, and of every epic
   that owns one: does this still need doing? The answer is `needed`, `not needed` or `can't tell`,
   and `not needed` takes evidence of one of these, cited:
   - **Already covered** -- the code does it today, or another card does (name it).
   - **Overtaken** -- what it fixes or extends is gone or was replaced, or the owner has since
     decided against it (the card, `handoff.md`, a later card's notes).
   - **Nobody is asking** -- no report, no person and no card waits on it, and it names no one it
     is for.
   - **An epic with nothing left** -- every card under it is done or not needed.

   The default is `needed`: `can't tell` stays in the burn-down with the one fact that would settle
   it. Age, a low priority and "it's hard" are never evidence. A security finding, a failed check
   or a gate is `not needed` only when the code shows it fixed or gone, never because it is
   unwelcome. "Not worth doing now" is a deferral, not `not needed`.
   Each grounder adds two facts for this, evidence only: whether what the card targets still
   exists (`file:line`, or "gone"), and who or what asks for it (a report, a person, a card that
   waits on it). The judge decides.
   **A `not needed` verdict is a proposal, under `--apply` too.** It is listed under
   `## Needed or not` in `GROOM-PLAN.md`, and after the report the strongest cases go to the human
   in one multi-select ask (`approval-block.md`): one option per card, each with its title and the
   reason in a line, no "all of them"; a card not picked stays as it was. A picked card is closed
   the board's way: `status: done`, `closed_as: not-needed`, and a `## Not needed (YYYY-MM-DD)`
   block with the reason and the evidence. It is never deleted, and `undo` brings it back. A
   not-needed card leaves the burn-down only once picked; until then it ranks last, marked.
   **Safe to close when quiet.** For each card that `shrink.py expire --dry-run` keeps only because
   it is "not marked", the judge reads the whole card and returns strict JSON:
   ```json
   { "id": "E09-S2", "can_hurt": "yes|no|unsure", "person_asked": "yes|no|unsure",
     "must_meet": "yes|no|unsure", "keep": "yes|no|unsure", "why": "one plain line" }
   ```
   On any `yes` or `unsure` the card gets no mark. Only when all four are `no`, and under `--apply`,
   the card is marked: `shrink.py stamp <id> --by groom`, the `why` on stdin (without `--apply` the
   cards are listed under `## Safe to close when quiet` in `GROOM-PLAN.md`). The mark closes nothing
   by itself: the card must then stay quiet for 30 days, and every hard rule of
   [`expire`](#expire---dry-run) still applies. After the report the owner may mark more himself in
   one multi-select ask (`--by you`).
   **Combine.** Run [`combine`](#combine-filter) over the scope: the helper's groups, the judge's
   proposals (at most five, each with its ground and evidence), listed under `## Combine` in
   `GROOM-PLAN.md`, then the one multi-select ask after the report. A bundle is made only on the
   owner's pick, under `--apply` too. A bundle already on the board is one line in the burn-down.
3. **Sequence.** Pins first: a card with `pin: N` sits at rank N and everything else re-flows
   around it (two pins on one rank: smaller id first, flagged). Then the unpinned cards by:
   (a) **unblock value** -- what unblocks the most downstream work jumps the queue;
   (b) **near-done wins** -- `partial` cards a story or a few hours from done go early;
   (c) **parallel-safe batches** -- group cards whose evidence touches disjoint files, and call
   out overlaps; (d) **smaller `size`** breaks ties -- priority is only a weak signal;
   (e) **cut ruthlessly** -- name what's not worth doing now. `STRATEGY.md`, if present, makes
   foundational work outrank polish in (a) unless a card is pinned.
4. **Tag the ship track** from the standing preamble: **safe** (ships on the normal path) or
   **gated** (stops at the PR), and the **mode** from the [`plan`](#plan-filter---with-deps---apply---dry-run)
   rubric (a card's own `mode:` wins). Keep in-progress small.
5. **Persist.** Write `GROOM-PLAN.md` at the board root; regenerate only if `--apply` changed
   something; sync (commit `groom: <summary>`); post a one-line digest with `slack-notify.sh
   raw`. **`--dry-run` prints everything and writes nothing.**
6. **Report.** A one-line state digest -- **Started N · Finished N · Not-started N · Stalled N**
   (stalled = `in-progress` with no commit or `updated:` movement in 14 days; list them) -- then
   the board deltas, the burn-down, the high-stakes block, **top 3 to start now** (never
   high-stakes), **what is no longer needed** (count, then each card with its reason), and **3 to
   drop or defer**. `--dispatch` then runs `dispatch` for the #1
   parallel-safe card (off by default).

**`GROOM-PLAN.md`:**
```markdown
# Groom Plan -- YYYY-MM-DD  (scope: <filter>[ + N pulled in])
> /backlog-it groom · grounded via reconcile (code+tests+live) · advisory (start/dispatch are the only ways work starts)

## Board deltas   (✅ applied · 📋 proposed)
- ✅ <title> (E14-S18) → done                       -- built: code+tests+live
- 📋 split <title> (E04) → three cards (E04-S19..S21)  -- too big to finish in one pass
- 📋 defer <title> (E05-S5)                         -- blocked until <condition>

## Burn-down   (top-down = most throughput · 📌 = pinned · ⚠️ = high-stakes, out of auto-run)
1. 📌 <title> (<id>) · [safe|gated] · <mode> · pinned · frees: <titles (ids)> / waits on: <titles (ids)> · est <size>
2. <title> (<id>) · [safe|gated] · <mode> · <one-line reason> · frees: <titles (ids)> / waits on: <titles (ids)> · est <size>

## ⚠️ Requires alignment before touching   (high-stakes -- not auto-runnable)
- ⚠️ <title> (<id>) · why high-stakes · needs the alignment brief + an explicit go before `start`

## Needed or not   (proposals -- nothing closes without your pick)
- ✂️ <title> (<id>) · not needed: <already covered | overtaken | nobody is asking | nothing left> -- <evidence>
- ❓ <title> (<id>) · can't tell: <the one fact that would settle it>

## Combine   (proposals -- nothing combines without your pick)
- 🧺 <title> (<id>) + <title> (<id>) · same file | same root cause | same goal -- <the evidence, in a line>

## Start now (top 3 -- never ⚠️)   ·   ## Drop / defer (3)
```

Applied deltas are reversible and stamped on the card (the reconciliation block, `via: groom`).

**`groom move <id> <pos>`** (alias **`groom pin`**) -- the human's override. Sets `pin: <pos>`,
re-sequences honoring every pin (the card lands at `<pos>`; everything at or below shifts down --
the user never specifies the cascade), rewrites `GROOM-PLAN.md`, regenerates, syncs. `<pos>` is
`1`/`top`, any `N`, `bottom`, or `+1`/`-1`. Natural language maps here ("move E57 to the top" →
`groom move E57 1`). It applies immediately and re-sequences from the last verdicts without
re-grounding (run a full `groom` to re-ground). The pin sticks until `groom unpin <id>` (removes
`pin:`, re-sequences, regenerates, syncs) or `done`.

### `groom strategy [--apply] [--dry-run]`

The strategic pass over **all epics**: which work is **foundational leverage** and which is
**polish**, and the order that lets later epics build on the right foundations. Tactical `groom`
answers *what next and how*; `groom strategy` answers *what to build and why*. Always the deep
multi-agent pass (one analyst per epic via Workflow, high effort, model `judge`). Run it weekly or when choosing
direction, not on every check.

1. **State digest** -- Started · Finished · Not-started · Stalled, across every epic.
2. **North star** -- read the project's `CLAUDE.md` (its product vision) and the epics; state in
   2–3 lines the goal the analysis optimizes for. The user can override it.
3. **Leverage graph** -- per epic: what it **enables** and what it **depends on**, inferred from
   its goal and design doc (most `dependsOn` fields are empty) with the enabling edges cited.
   Leverage = how many epics it unblocks, direct and transitive.
4. **Tier + why** -- 🏛️ **Foundational** (high leverage, do first) · 💰 **Product-value**
   (directly advances the north star) · ✨ **Polish** (real but no downstream, defer unless
   cheap). Each with a one-line rationale tied to the graph and the north star.
5. **Strategic map** -- the foundational spine first ("build X before Y and Z because they build
   on it"), then product-value, then polish: `id · tier · leverage (unblocks: …) · north-star fit
   · rationale`. End with **3 highest-leverage to invest in next** and **3 to defer or kill**.
6. **Persist** -- write a dated `STRATEGY.md` (north star + graph + map) at the board root; sync.
   Read-only by default; `--dry-run` writes nothing. `--apply` also stamps the inferred
   `dependsOn:` and a `tier:` note onto cards and restatuses drift (reversible, `via: groom
   strategy`); splits and
   kills stay proposals.

### High-stakes gate

Governs `groom`, `groom --dispatch`, `plan`, and `dispatch`. A card is **high-stakes** if `stakes:
critical` is set, or it touches -- by signal, not guesswork -- any of:
- anything sent to or filed with an outside party (a `serial` category)
- auth, permissions, secrets, or session handling
- schema, migrations, or row-level / tenant isolation
- money: billing, payments, metering
- deletion or bulk moves of live data

**The rule:**
1. Never auto-started or dispatched. `dispatch` skips it, takes the next safe card, and logs the
   skip and why.
2. A high-stakes verdict needs the **CODE rung actually read** -- the card's status is a claim to
   verify, never a fact.
3. `start` leads with an **alignment brief**, grounded in code, ahead of the standing preamble:
   what exists now, what already works (and the proof), what would change (touch the working
   path vs. add alongside it), the blast radius, and a safe place to rehearse (never live data).
   Then wait for an explicit go, asked as active confirmation: the brief adds what is unusual
   (the signal that made it high-stakes) and the one thing to check, and the user picks
   the specific -- `Add alongside -- rehearse on <place>`, `Change the working path -- rehearse on
   <place>`, or `Not now -- stays on the board`, naming the place -- never a plain yes. Not
   batched with any other ask; no pick, no start.

It renders with ⚠️ on the board and in its own block of the groom plan, outside the runnable
lane. It only removes cards from auto-run paths -- it never starts or changes anything itself.

### `undo`

Revert the last board commit with `git -C <board> revert --no-edit HEAD` (never a history
rewrite), regenerate, sync, and print `✓ Reverted the last board change: <its commit message>.`
No ask: the user typed `undo`, and it is undone the same way; the message names what was
reverted, so a change from another session is noticed. It reverts whatever
the last commit was; running it twice reverts the revert. Board in its own repo only.

### `regen-board`

`regen-board.py` rebuilds `BOARD.md` from frontmatter, so nothing transient is lost when any
session rebuilds it: the Waiting on you block, ⚠️ for high-stakes, ⚡ breakfix, 🔬 spike, the stage, a size chip (`[M]`),
a pin marker (`📌2`), and the mode (`→solo`). One compact line per card. An epic of more than 30
cards shows its done cards as a count (`show <epic>` lists them) and groups its open cards by
`category:`, so a long-lived Bugs epic stays readable.

---

## Design-doc template

Every `design.md` follows this where it applies (skip what doesn't fit, keep the spine). Design
docs are for detail and for communicating with stakeholders -- never a gate.

**Design toward:**
- **Tame complexity -- surface it, don't hide it.**
- **A complexity ladder.** A low-effort path for the common case (Tier 0); the genuinely hard
  parts in an opt-in advanced layer (Tier 1/2) -- present and honest, never forced.
- **Augment, don't replace.** Extend what exists; take no current ability away.
- **Value from the first use.** No "configure everything first" wall.
- **Human-gated where it matters; provenance everywhere.** An approval gate for consequential
  actions; every output shows its source and confidence.
- **Beautiful, smart, elegant; low operational and management load;** scale through reuse.

**Sections:** 1. Problem & context · 2. Goals / non-goals · 3. Design principles for this item ·
4. Architecture · 5. The complexity ladder · 6. First-use path · 7. Core flows, data and quality,
accuracy gate · 8. Provenance & audit · 9. Scale and operations · 10. Security / legal risk ·
11. Phasing → stories (name the minimum lovable loop) · 12. `[reconcile]` markers for
integration points to confirm against real code (never invent APIs) · 13. Open questions and
risks.

## Grounding (verify, never block)

Verify before you assert -- but never gate, pause, or block a run; the user edits the prompt
and runs it regardless.

- **Ground factual claims when it's cheap** -- read the code, grep call sites, look at the
  screen, query the data. Design docs and memory go stale; live code, UI, and data are ground
  truth.
- **Flag, don't block.** If you can't confirm something, say so and proceed. Never present a
  guess as fact.
- **What, why, where.** What it does, why, and where it's used (call sites, blast radius).
- **Depth in proportion to consequence** -- more for live, destructive, or customer-facing work.

---

## Writing a card

Write cards only through `card.py`, never `printf`, `sed`, or a shell glob:
- `card.py append <id> <section>` -- text on **stdin** (so `%`, `*`, `$` and quotes arrive intact)
  goes under `## <section>`; an existing section grows, else a new one is added at the end.
- `card.py set <id> key=value …` -- sets frontmatter fields; `key=` removes one (`decision=`). Writing or clearing
  `decision` also clears `answers:` unless the same write sets `answers=`. `id` is never settable.
- `card.py new <epic>` -- a whole card on stdin with `id: NEW`; it gets the next id **after a pull**,
  a slugged file name, and `parent:` / `created:` if missing. Prints the new id.
- `card.py capture [<triage-file>]` -- a report on stdin, word for word, and what the triage call
  gave back in the file (no file = it gave nothing). Bad triage output → the report becomes a bug
  under the Bugs epic at Reported, marked `not sorted yet -- triage failed: <reason>`; it is written
  even when the pull fails. Good output → `triage ok`, nothing written.

Call it as `card.py --board "$BOARD" --project "$PROJECT" <verb> …`. Every verb reads its stdin
first (never from a terminal; empty text is refused), then takes the board's writer lock (one card
writer per board at a time, so parallel lanes never lose a write or share an id), pulls (a board in
its own repo; a failed pull, a detached HEAD or a half-done rebase writes nothing), finds the card
by its `id:` (exactly one match), writes the whole file then swaps it in, bumps `updated:`,
regenerates `BOARD.md`, and syncs as below (`--no-sync` leaves the commit to you). If another session
pushed first, it rebases onto theirs, regenerating `BOARD.md` when that is the only conflict, and
never leaves the board mid-rebase; if both clones gave a new card the same id (or file name)
meanwhile, ours takes the next free one before it is sent, and that is never silent: it prints
`Your card "<title>" is now <new id>: <old id> was taken by "<their title>" on the shared board` --
relay it -- and the card keeps a line under `## Renumbered` saying what it was. Our own new cards
not sent yet that depend on it follow; the line names any card that still mentions the old id
("these cards still mention <old id>: …: check them").

**The line it prints is true, and so is its exit.** It ends `committed + pushed` only when the shared
board has the write. Otherwise it ends `… NOT sent to …: <reason>`, and you **relay that line** to
the person:
- **exit 0**, `NOT sent to a shared board` -- the board has no shared copy to send to: no remote
  ("not shared yet"), inside a project (staged; it goes with the project's next commit), not in git,
  or `--no-sync`.
- **exit 3**, `NOT sent to the shared board` -- written here, but the shared board did not get it:
  the send was refused, the board could not catch up, the branch follows nothing, or the commit
  failed. The card is saved here: do NOT run the write again. It is sent with the next card write,
  which also commits any card file an earlier write saved but could not commit.
- **any other non-zero exit** -- nothing was written; the message says why.

`sync-prs.py` and `shrink.py` write through the same function, under the same lock; `shrink.py`'s
lines end the same way, with the same exit codes. `card.py set <id> status=done` is refused for a
part of an open bundle (it closes on its own check) and for a bundle whose parts are still open.

## Sync

- **Board in its own git repo** (e.g. `~/.claude/backlog`, or shared by several projects):
  `git -C <board> add -A && git commit -m "<what changed>" && git push` after every mutation, so
  nothing is lost if the machine dies.
- **Board inside the project** (the default): stage only the board's paths; the changes ride
  with the current branch's commits. Never commit to the default branch for a card update.

## Slack

Optional, see [Settings](backlog-board.md#settings). Post **after** sync and never block on it:
- `start` → `slack-notify.sh started <id> "<title>" "<category>" "<priority>"`
- `done` → `slack-notify.sh done <id> "<title>"`
- capture, stage changes, and groom/reconcile digests → `slack-notify.sh raw "<text>"`

## Sharing one board

Point several projects at the same `board` path, each in its own `.claude/backlog-it.json`. The
personal board in the user settings is not a way to share: it is used only inside its own `repo`
(see [Settings](backlog-board.md#settings)), so a project that shares it sets that `board` in its own settings file.
The format is the only contract: the same folders, the same frontmatter, the same `BOARD.md`
renderer. Whoever writes last regenerates `BOARD.md` from the cards, so nothing is lost. A
project that wants its own board instead sets its own `board`.

---

## Wiring into the other -it skills

When the **project** has `.claude/backlog-it.json` or `.claude/backlog/BOARD.md`, found by the one
rule in [Settings](backlog-board.md#settings) from its root or any folder below it (the user-level settings file
alone does not switch these on):

| Skill | Hook |
|-------|------|
| `/resume-it` | Starts from the board: **Now fixing** lanes first, then **Next up**; catches up first with `reconcile --prs` |
| `/dispatch-it` | Takes its lanes from the board -- non-overlapping, up to `lane_cap` |
| ship (`ship-it-guide.md`) | Records the card's PR in `pr:`. Once the fix is released and its checks pass the card is done (shipped means done): `/resume-it` and `/wrap-it` catch up with `reconcile --prs` (the card's `pr:`, never a guess) |
| `/wrap-it` | Updates each touched card and regenerates the status line alongside the handoff |
| `/debug-it` / `/fix-it` | A new bug gets a card (`stage: Reported`) before any fix work |
| `/restate-it` | `card <id>` says a card back in its own words and, on "That's it", saves its `## In my words` and `restated:` (`restate.md`) |

**The handoff is the exception: the project's own board counts, settings file or not, and so
does the personal board inside its own `repo` folder.** A board that belongs to another project
never feeds a handoff, so each project's `handoff.md` stays its own. `/clear-it` writes
`handoff.md`'s Next Steps as card ids under a copy of the status line, and files a card
(capture, no questions) for any next step that has none.
`/resume-it` re-reads those cards when it reads the handoff. Where the two disagree, the board
wins -- so what to work on next lives in one place.
