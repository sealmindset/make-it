# Backlog Board Reference -- part 2 of 3

Continues `backlog-board.md` (same folder), which says how the three files fit together. This file holds the subcommands from `info` to `reconcile` (`info`, the first screen, `sitting`, one release a day, the sorting of open pull requests, plain words on the board, the running list, `status`, `done`, `combine`, `reopen`, `expire` and `reconcile`).

---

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

**Where it reads** (see [Grounding](backlog-board-3.md#grounding-verify-never-block)): the card (frontmatter, body,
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
