# Right-Question Reference (an off-subject answer is "didn't run")

Every generated project's `CLAUDE.md` carries this section, right after the keep-the-human section
and before `@LEARNINGS.md`. A check that works by asking (a model, a helper, a tool, a search, a
script) can come back with an answer to some other question. Read as a result, that answer becomes
a false pass or a false fail. Writing it into the project means every assistant and subagent
working there reads it on every turn.

- **New projects:** /make-it writes it during Build (step h, after the keep-the-human section).
- **Existing projects:** build-standards check **S16** -- /resume-it's catch-up scan and
  /retrofit-it's verify add it when it is missing, replace a reworded copy, or move it into place.

Copy the block below **exactly**. Never reword it, never shorten it, never merge it into another
section. It sits after the keep-the-human section and before the Learnings import.

## Section -- copy exactly

```markdown
## An off-subject answer is "didn't run" — the right-question principle

**Core principle:** an answer that isn't about the question, or doesn't match the known right
answer, is "didn't run", never a verdict.

A check that works by asking (a model, a helper, a tool, a search, a script) has three results,
not two: passed, failed, didn't run. Only an answer to the question that was asked can be a pass
or a fail.

1. **Ask what you already know first.** Before the real question, send one with a known right
   answer through the same path, in the same form. A wrong or off-subject answer there means the
   check can't run yet: fix the path, and don't send the real question through it.
2. **Read the answer against the question before reading it for the result.** It didn't run when
   the answer is about something else, names a file or a thing that wasn't asked about, quotes
   text that isn't in what it was given, or is empty, cut off, refused, an error or a timeout.
3. **Say "didn't run", and stop there.** Report what was asked, the first line of what came back,
   and why it doesn't count. Never count it as a pass, a fail, or a sign of either. Never guess
   what the answer would have been.
4. **Then get a real answer.** Fix the path and ask again, or use a different kind of check. If
   neither works, the thing stays unchecked and the report says so.

Example: a real check came back with an off-subject answer (Juvenal). That says nothing about
the thing being checked. The result is "didn't run".

A confident answer to a different question is no answer to yours.
```

## The check (S16)

In `CLAUDE.md`, the next `## ` heading after the canary's heading, stepping past the muddy-water
heading if it comes first and then past the keep-the-human heading if it comes next, is `## An
off-subject answer is "didn't run" — the right-question principle`, that section appears once, and
it reads word for word as the block above, with any lines of the person's own after the block. A
`## ` heading that begins `An off-subject answer is "didn't run"` is this section, whatever follows
on the line. Otherwise → put the block above directly before that next heading (at the end of the
file if there is none): insert it if it is missing, replace a reworded copy with it (its heading
too), or move it there unchanged if it sits anywhere else. A line that is the person's own (it is
not a changed form of one of the block's lines) is kept after the block, and so is text the person
added to the end of one of the block's own lines, as its own line after the block. Never leave two
copies. Leave every other line of `CLAUDE.md` untouched.
