# Restate -- say it back in your own words before the work starts

The rules behind `/restate-it`. Every make-it skill that starts work from a person's words points
here; none repeats these rules.

**Where it comes from.** Lauren Tan's (@poteto) "in your own words" habit: before any work starts,
ask the agent to say what it thinks your goals are and what problem you are trying to solve. Her
reason: agents write decent code by default, so the bottleneck has become whether the agent
understood. A misread shows up in the restatement, before an hour of work goes the wrong way. Her
advice for a bug report: have it restated first, and only then give your own guess at the cause.

make-it adds to the habit: the limits, the assumptions, how you'll know it's done and what will
change; a checker that runs before anyone sees it; and a saved record that later work is held to.

## When it applies

Work that starts from a person's words: a request, an interview answer, a bug report, a card. A
failure make-it finds on its own (a red test in build-verify, a scan finding) has no person's words
to say back, so it gets no restatement.

## Three forms

| Form | When | What happens |
|------|------|--------------|
| **Skip** | A question that changes nothing; a change the person dictated exactly (the exact words, for a named place); the next step of work already restated and confirmed | Nothing is said |
| **One line** | Anything else, when no stop trigger fires | `In my words: ...` in one sentence, then carry on |
| **Full, and wait** | Any stop trigger fires | The eight parts, then the ask; nothing changes until "That's it" |

`/restate-it` typed by the person is always the full form: they asked for it.

## Stop triggers

Any one of these means the full form, and wait. Each can be checked; none is a feeling.

1. **New work.** The first restatement of a new app, feature or card: no saved restatement covers it.
2. **A guess that matters.** The restatement lists an assumption marked `(changes what gets built)`.
3. **High stakes.** A high-stakes signal from `approval-block.md`: destructive or hard to undo;
   sign-in, permissions or secrets; the database's structure; live data; money; anything sent
   outside the team; a breaking change.
4. **A conflict with the record.** The request asks for something under "What I won't do", breaks
   a limit, or changes the reason the saved restatement gives.

Feeling sure is not a reason to skip a trigger. When unsure whether one fired, it fired.

## The eight parts

Each part starts a line with its label in bold, exactly as written here (the checker reads them):

1. **Why you want this.** The goal: what the person gets when it works.
2. **What's wrong today.** The problem: what happens now that shouldn't, or what's missing.
3. **What you asked for.** The request itself.
4. **Limits.** Must-haves, limits and anything that cannot change.
5. **What I won't do.** What is left out, so nobody expects it.
6. **What I'm assuming.** Numbered. Everything filled in that the person didn't say. One that
   changes what gets built ends with `(changes what gets built)`: that is stop trigger 2. Nothing
   guessed: say "Nothing I had to guess."
7. **How you'll know it's done.** What the person will see or be able to do.
8. **What I'll change.** In the reader's terms: for someone who isn't technical, the screens,
   features and records; file names only for a technical reader.

**A bug report.** "What's wrong today" is what the person saw and what they expected instead. It
never names a cause: the cause comes from evidence (`/debug-it`). A guess the person gave goes under
"What I'm assuming" as a lead to check, never as a fact. "What I'll change" may be "Not known until
the cause is found."

## How it is written

- **In its own words.** No run of eight or more words copied from the person's request. Repeating
  their words proves it heard them, not that it understood.
- **Plain English for someone who isn't technical.** No shorthand (no arrows, "e.g.", "etc.", "&",
  "w/"). Short sentences. A technical word only when no plain wording carries the point, explained
  in place the first time; an abbreviation spelled out the first time. Same rule as
  `approval-block.md`, A message to the owner.
- **Short.** Each part one to three sentences, or a few short bullets.
- **Only what they asked.** It never adds a feature, a cause or a fix the person did not ask for
  under "What you asked for". An idea of its own goes under "What I'm assuming", marked.

## The check (before anyone sees it)

Put the person's words, exactly as they gave them, in one file and the restatement in another, then:

```bash
python3 -I "$HOME/.claude/make-it/scripts/restate-check.py" --request <their words> --restatement <yours> [--short] [--audience plain|technical]
```

- **Exit 0, `PASSED`.** Show it. Read its other lines first: a `check:` line names a word someone
  who isn't technical may not know (keep it only if the point needs it, and explain it in place);
  a `stop:` line is stop trigger 2.
- **Exit 1, `FAILED`.** Rewrite what it names and check again. A failing restatement is never
  shown.
- **Exit 2, `NOT CHECKED`.** Say so in one line, with its reason, then show it. Never call it
  checked.

`--short` checks the one-line form. `--audience technical` (a builder's restatement, read only by
the coordinator) skips the plain-English checks; the copy check and the eight parts still apply,
against the brief.

## The ask (full form)

One AskUserQuestion, right after the restatement:

- `That's it -- go`: confirmed. It is saved (The record) and the work starts.
- `Close -- one fix`: the person types the fix (free text: only they know it). Restate again,
  check again, ask again.
- `Not it -- start over`: back to questions. Nothing is saved.

It is a gate, not an offer: it is never put off, and a "Not it" is not a "no" to keep
(`approval-block.md`). It may share one AskUserQuestion with the same step's other questions, as a
backlog capture does. It is never folded into the approval of an action: a confirmed restatement
says what the work is, and approves no deploy, delete, send or payment. It covers the work it
describes and nothing else.

## The record

- **In a make-it project:** `.make-it/intent.md` (committed with the project; the seal does not
  count Markdown or `.make-it/`). At the top, the app's confirmed restatement under
  `Confirmed: YYYY-MM-DD`. Below it, `## Later changes`, one `### YYYY-MM-DD -- <title>` entry per
  confirmed feature or change, newest first. `.make-it-state.md` points to it in one line. It is
  never rewritten in silence: a change of plan is a new confirmed entry.
- **On a board card:** a `## In my words` section, and `restated: YYYY-MM-DD` in its frontmatter.
  A card written before anyone confirmed it holds `## In my words (not confirmed yet)` until the
  person answers.
- **Neither:** it stays in the conversation.

## Saying it again: drift

After the first confirm, it is said again at these points, and only these:

- **Phase boundaries.** End of the /make-it interview (full form). Before the build's go: the
  design summary opens with one line from the record, and every line of the plan traces back to a
  part of it; a line that doesn't is named as a standard choice or asked about.
- **A request that conflicts with the record:** stop trigger 4.
- **After `/clear`, at a resume or a handoff:** one line from the record before the first change
  ("Picking up: ..."). A conflict found then is stop trigger 4.
- **Before every builder subagent:** a builder's restatement, below.

## A builder's restatement

A builder is a subagent that changes files: the test writer, the implementer, a fix agent and a
dispatch lane. Reviewers and read-only investigators are not builders.

1. **Every builder brief carries it.** Each builder brief template holds these lines:

   > Say it back first (`restate.md`, A builder's restatement). Before you change any file, write in
   > your own words, under the eight labels from `restate.md`: why this task matters, what is wrong
   > now, what you were asked to do, its limits, what you will not do, what you are assuming, how you
   > will know it is done, and which files you will change. Reply with `STATUS: RESTATED` and that
   > text, and stop. Change nothing until the coordinator answers `Go`; a corrected brief means you
   > say it back again.

2. **The builder answers first** with `STATUS: RESTATED` and its restatement, having changed
   nothing.
3. **The coordinator checks it**, with `restate-check.py --audience technical` against the brief,
   then against the record: `.make-it/intent.md`, else the card's `## In my words`, else the
   plan's Goal and Global Constraints. It matches when it is the same task, inside the limits,
   with nothing from "What I won't do", only files inside the brief's scope, and no assumption
   marked `(changes what gets built)`.
4. **Match: `Go`.** Continue the same agent (SendMessage). Where an agent can't be continued, start
   a fresh one with the brief plus "Your restatement was checked: <it>. Go."
5. **Mismatch: the brief was unclear.** Correct the brief and send it back; the builder restates
   again. The person is not asked.
6. **Still a mismatch after two corrected briefs:** the record or the plan is the problem, not the
   builder. Stop that task. It is stop trigger 4: restate to the person.

The builder's `STATUS: RESTATED` is never written to the SDD ledger: the ledger's `STATUS:` lines
are the coordinator's own.
