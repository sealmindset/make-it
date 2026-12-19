---
name: restate-it
description: Say the work back in my own words before anything is changed -- why you want it, what's wrong today, what you asked for, the limits, what I won't do, what I'm assuming, how you'll know it's done and what I'll change -- checked for copied wording and plain English, then one pick to confirm, correct or start over. The confirmed version is saved (.make-it/intent.md, or the card's "In my words") and later work is held to it. Built on Lauren Tan's "in your own words" habit. Use when the user runs /restate-it, or asks "say it back", "what do you think I want", "do you understand what I'm asking", or "restate this card".
allowed-tools:
  - Read
  - Write
  - Edit
  - Bash
  - Glob
  - Grep
  - AskUserQuestion
---

<!-- User invoked: /restate-it $ARGUMENTS -->

<objective>

Before any file is touched, show the person that their request was understood -- in my own words,
not theirs repeated -- and let them confirm it, fix one thing, or start over. The rules (the three
forms, the stop triggers, the eight parts, the check, the ask, the record, drift, and builder
subagents) live in `~/.claude/make-it/references/restate.md`; this command runs them by hand.

</objective>

<execution_context>

@~/.claude/make-it/references/restate.md
@~/.claude/make-it/references/approval-block.md

</execution_context>

## Step 0 -- Say which version is running

Read the version: `cat ~/.claude/make-it/VERSION`. The run's first line is `/restate-it <version>`.
When the file can't be read, the first line is `/restate-it (version unknown: ~/.claude/make-it/VERSION could not be read)` -- never a guessed number.

## Step 1 -- What was asked

| `$ARGUMENTS` | Do |
|--------------|----|
| `help`, `--help`, `-h` | Show the help below and stop |
| `show` | Show the saved restatement: the top of `.make-it/intent.md` and its newest `## Later changes` entry, or say there is none. Change nothing; stop |
| `card <id>` | Say back a board card: its text from the board (`/backlog-it` finds it) is the person's words |
| any other text | Say back that text |
| nothing | Say back the work in hand: the person's latest request in this conversation, with what they said before it that shapes it |

**Help** (the version line first, the number read in Step 0):

```
**/restate-it <version>.** Update with `/make-it update`. What changed in each release: the Version History in make-it's README (github.com/sealmindset/make-it).

/restate-it             say back the work in hand, in my own words, and wait for your pick
/restate-it <text>      say back <text>
/restate-it card <id>   say back a board card; a confirmed one is saved on the card
/restate-it show        show the saved restatement for this app
/restate-it help        this help

The other make-it skills do this on their own at the points restate.md names.
```

## Step 2 -- Write it

Typed by the person, it is always the full form: the eight parts, in order, each starting a line
with its label in bold (`restate.md`, The eight parts). Write it for someone who isn't technical,
in your own words; mark any assumption that changes what gets built with `(changes what gets built)`.
A bug report never names a cause.

## Step 3 -- Check it

Write the person's words, exactly as given, to a temporary file, and the restatement to another, then:

```bash
python3 -I "$HOME/.claude/make-it/scripts/restate-check.py" --request "$REQ" --restatement "$RES"
```

`FAILED`: rewrite what it names and check again; never show a failing one. `NOT CHECKED`: say so in
one line with its reason, then go on. `check:` lines: keep such a word only if the point needs it,
explained in place.

## Step 4 -- Show it and ask

Show the restatement, then one AskUserQuestion (`restate.md`, The ask):
`That's it -- go` | `Close -- one fix` | `Not it -- start over`. On `Close`, take the person's fix,
then Steps 2-4 again.

## Step 5 -- Save it

On `That's it`:
- **A card:** write its `## In my words` section (replacing a `## In my words (not confirmed yet)`)
  and `restated: <today>` in its frontmatter, then regenerate the board as `/backlog-it` does.
- **A make-it project** (it has `.make-it/`): no `.make-it/intent.md` yet → write it with this
  restatement under `Confirmed: <today>`, and add the line `Intent: .make-it/intent.md (confirmed <today>)`
  to `.make-it-state.md`. Already there → add `### <today> -- <short title>` at the top of its
  `## Later changes`. Never rewrite an earlier entry.
- **Neither:** nothing is written; it stays in the conversation.

Then say in one line what was saved and where, and carry on with the work it describes, if any is
waiting. A confirmed restatement approves no action: every ask the work needs is still asked.
