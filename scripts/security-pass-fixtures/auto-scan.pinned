# The automatic security check

Read only when pointed at: `git-operations.md` (Before any save), or a pointer at a skill's save.

**Who does what.** The coordinator is the skill that made the save, in this session. The fixed
steps are one program. The coordinator runs its verbs in order, always from the person's project
folder, never from the side copy:

```
python3 -I "$HOME/.claude/make-it/scripts/security-pass.py" after-save <verb>
```
A verb's exit status and the upper-case words it prints decide what happens next: never the rest of
its text, and never a helper's retelling. The program keeps the run's state on disk, so the
coordinator types no commit, branch or path from memory, and runs no other command for this check.
The helpers below do the judgment work, each on its tier in `subagent-driven-development.md` (Model
selection). Each is launched as `parallel-dispatch.md` says (Agent prompt structure) with its
SAFEGUARDS and plain-report lines, without its running-list line or any sorting of other findings (a
helper here touches and reports on only what it is handed), and is stopped after its report. It gets
no say-it-back block (`restate.md`): a scan finding has no person's words to say back.

## After a save
### When
In a make-it project (`.make-it/app-context.json` exists), after any save a make-it skill makes
for the person: a commit that exited 0, or the save a skill's own pointer follows. /subagent-it
and /dispatch-it get one run, when the plan or the dispatch finishes (/subagent-it at its Finish
step, /dispatch-it once every lane's work is reviewed and integrated), covering everything saved
on the branch the person is on.

Not after: /wrap-it's save; a save /make-it or /retrofit-it makes before its own build-verify has
run; /retrofit-it's undo save; a save made by /fix-it or by this check's own fixer; /argo-it's save
of a hold. Nothing else is left out. A pointer fires only when a save went through in that step (its
commit command exited 0). A commit made outside the skills does not start the check; the next run
covers it, because a run covers everything saved since the last one.

### It finishes before anything else
The skill runs the check right after its save and stays with it to the end before it edits, saves or
reports anything else. Nothing here runs in the background. A fix goes into the person's work in
this run, or it is not used and the problem goes on the to-do list. The save itself is never held
back or undone. The person hears only S0, when a fix starts, until the end. No question is asked.

### The run
1. **`start`.** `NOT A MAKE-IT PROJECT` or `NOTHING NEW`: the run is over; say nothing. Exit 2: a
   check is already running in this project, or it could not make its clean copy of what was saved
   and has removed what it made; say S2 with its line as the reason, and stop. Exit 3 (`NOT RUN`):
   the same, but one for an app nested in a bigger repo or on Windows is said as printed, without
   S2's last sentence. Otherwise it prints `RUN`, `COPY` and `CHANGED`; a `LEFTOVER` line before
   them is an earlier run that stopped part-way, now cleaned up: say nothing of it. A `LEFT` line
   names something of it that could not be removed; pass it on in one line at the very end. A line
   saying an earlier run added its fix, and to which branch, is passed on there too.
2. **`scan`.** It scans a fresh copy of the save, never the person's folder. Exit 3 (`NOT RUN` and
   a reason): go to step 8. Exit 0: `NEW` with one numbered line per new item, `KNOWN` (already on
   the to-do list), `CLEARED` and, at a first check, `EXISTING`. With `NEW 0`, go to step 8.
3. **Sort** the new items (Sorting, below). For each item that will not be sent to be fixed, give
   its plain line now: `say <k> '<plain words>'`, in single quotes, with no quote mark, backtick
   or `$` in the words. The program adds the file and the scanner's rule itself: never paste a
   file name, code or a scanner's own text. With nothing to send, go to step 8.
4. **`fix <k> ...`**, one time, with every number to be fixed. It prints `FIX`, `COPY`, `BRANCH`,
   `LIST` and one `TESTS` line per test suite. When no `TESTS` line holds a command (`TESTS none`,
   `TESTS could not be listed`, or every suite marked `not at a save`), no fix can be checked at
   a save: launch no helper, say nothing, and go to step 5 with no numbers. Otherwise say S0,
   launch the fix helper (below) and stay until it reports.
5. **`check <k> ...`** with the numbers the helper reports as fixed (none, when it fixed nothing
   or was not launched). Exit 0 (`CLEAN`): launch the second reader (below), then pass on its
   verdict with `reader ok` or `reader no`. Exit 1 with `NOTHING FIXED`: go to step 7. Exit 1
   with `NOT CLEAN` and its reasons, or `reader no`: the one return trip (below) if it has not
   been used, then this step once more; otherwise go to step 7.
6. **`bring-in`**, only after `reader ok`. Exit 0 (`ADDED`): the fixes are in the person's work.
   Exit 1 (`REFUSED` and a reason): the fix is not added, and it is not tried again; a `LEFT` line
   names a file that may not be as the person saved it, and `finish` names it again.
7. **`say <k> '<plain words>'`**, in the form of step 3, for every new item that was not brought
   in and has no plain line yet.
8. **`finish`.** It writes the to-do list, records how far the check got, removes the clean copy,
   and prints the lines to speak from (What the person hears). A `LEFT` line names something that
   could not be removed; pass it on in one line after those sentences. A `LEFT` line also names a
   file that may not be as the person saved it: pass each one on in plain words; restoring it is the
   person's call, and on their say, restore it with git's own command from the save the line names.

**When a verb after `start` refuses (exit 2).** It changed nothing, and its one line says why; a
`LEFT` line names a file that may not be as the person saved it. Put that right (a number that is
not on the list, a missing plain line) and run it once more. If it refuses again, give every new
item a plain line, run `finish`, and speak from what it prints. If `finish` itself refuses twice,
say S2 with its line as the reason and stop; a run that starts 30 minutes or more later cleans up.
Never work round a refusal with a command of your own.

### Sorting (the coordinator's judgment)
Each new item is placed by the classes in `fix-strategies.md`. Only class AUTO is sent with `fix`.
Everything else is "needs a person": class SEMI-AUTO (it changes how the app works), class MANUAL,
an item that cannot be placed, and always these two: a hardcoded secret, and a weak hash that
protects a password (Strategy 5c). A dependency is sorted by the change to the `fixed in` version on
its line. The pass before a ship makes no such fix either; a Critical one it finds goes to The Hold.

### The fix helper
One helper, standard tier or above, working only in the side copy (`COPY`) on the fix branch
(`BRANCH`). The side copy is a separate repository; its branches and commits are read only by fetch
and `ls-remote`: the fix comes back by fetch, and a fetch that does not bring its tip has failed. It
is handed `LIST`, `COPY`, `BRANCH` and the `TESTS` lines as `fix` printed them, and these rules:

1. It fixes only the items on its list. It may leave one and say why. It touches no other finding.
2. A fix removes the cause. It never silences the scanner (no suppression comment, no change to a
   scanner's settings file), never deletes the file a finding is in or the lock file it was
   audited from, never makes a file into a link, never moves the weakness somewhere else or trades
   it for another, and never changes, skips or deletes an existing test.
3. It makes the copy able to run its tests, inside the copy only. `fix` printed one `TESTS` line
   for each suite `check` will run, with its folder and command. For a Python suite the helper
   makes a virtualenv named `.venv` in the suite's folder or at the top of the copy and installs
   the project's requirements and pytest into it, never into the computer's own Python (a package
   fix would go untested); for a Node suite it runs `npm ci`. Before it reports, each of those
   commands has run in the copy, and again after a fix changes a package version. A suite marked
   `not at a save` needs the app running: it is left alone, and `check` does not run it.
4. Each change is its own commit: one package update or one code change, which may close several
   items. It leaves no other file uncommitted in the copy (what rule 3 installed does not count).
   It reports the numbers it fixed and the numbers it left, each with one plain reason.

### The checks and the second reader
`check` holds the checks: every fix is committed on the fix branch, with no merge; no scanner
settings file changed; no added line silences a scanner; only the files of the fixed items changed
(and, for a dependency, its manifest); the scan again, with every fixed item gone and nothing new;
and the project's tests passed (not run is not a pass; only a browser suite, which needs the app
running, is left out, and at least one other suite must pass). The scan and the tests read a fresh
copy of the saved fix, never the side copy; the tests borrow the helper's installed packages, which
decide their verdict. The helper can write anywhere the person can; the person's own filters run at
bring-in; a file one commit adds and a later one removes was never judged.

On `CLEAN`, one separate helper that did not write the fixes, on Fable (Opus if Fable is
unavailable), never Sonnet or Haiku, is given `LIST`, `COPY` and the `DIFF` that `check` printed,
not the fix helper's reasoning. For each fix it gives one verdict, REMOVED (the cause is gone from
the app) or NOT REMOVED (moved, traded for another weakness, silenced, or still there), with one
plain line, and says if anything is extra: a change to what the code or settings do that no fix
needed (formatting, such as blank lines or import order, even a project hook's, is not extra). It
changes no file. Every fix REMOVED and nothing extra: `reader ok`. Anything else: `reader no`.

**One return trip.** After the first `NOT CLEAN`, or the first `reader no`, the fix helper is sent
back one time with the exact words of what failed, to put it right or take that fix out (a revert
of its commit). Then `check` and the second reader once more. Not clean again, `reader no` again,
or `NOTHING FIXED`: nothing from the run is brought in.

### The to-do list
`finish` writes one line under `## Security Improvements` in TODO.md for each new item not brought
in and each `EXISTING` one, and removes an earlier run's lines for problems now gone. The form is
`- [the problem, in plain words] -- [file] ([scanner] [rule id]) -- [what it waits for]`, with
` + [scanner] [rule id]` per other finding, where what it waits for is "needs a person" or "a fix
was tried and not used: '[branch]'". The plain words are the ones given with `say`: never a secret's
value; the program adds the file. An `EXISTING` line gets the scanner's own title and line. Lines of
another form are never changed. The check does not save TODO.md; the skill's next save does.

### What this check is not
No attestation is written, the app is not started and no request is sent to it: those belong to
the full scan (Before a merge or ship). The scanners and the second reader can both miss a problem
written in a way neither recognises. A fix that changes how the app works is never made here.

### What the person hears
Word for word; a [bracketed] part is filled in. [N] is the number printed on the line named
(`scan`'s for the first-check sentence, `finish`'s for the others; problems as the scan listed
them); in S0, how many numbers were sent with `fix`. Plain words for a fixed item are the
coordinator's own, as for `say`: what was wrong, never a rule name.

- **S0**, only when a fix starts: "I found [N] simple security problem(s) in what you just saved
  and am fixing [it/them] now. This can take a few minutes."
- **S1**, when `finish` printed `FIXED 0`, `LISTED 0` and no `NOT USED`: "Security check on what
  you saved: nothing found." With `KNOWN` above 0 instead: "Security check on what you saved:
  nothing new. [N] earlier problem(s) [is/are] still on your to-do list."
- **S2**, when `finish` printed `SCAN not run`, or the run stopped as The run says: "I couldn't
  run the security check on what you just saved: [the reason, in plain words]. It runs again with
  your next save." Also when any verb printed a line that starts `STAND-IN`: a test setting
  replaced the real scanners, so nothing was really checked, whatever else was printed. Say S2
  with that as the reason, and none of the other sentences.
- **S3**, when `FIXED` is above 0: "I checked what you just saved for security problems and fixed
  [N] simple one(s) for you: [the first, in plain words][, and K more]. A second reader checked
  each fix, your tests still pass, and each change is its own save, so any one can be undone."
  K is one less than N; with one fix that bracket is left out. When `finish` printed
  `BROWSER TESTS NOT RUN` and a folder, say "your other tests still pass (the tests in [folder]
  need the app running and were not run)" in place of "your tests still pass". With
  `PACKAGE CHANGE`, add: "The package change takes effect the next time your app is rebuilt."
- **S4**, when `finish` printed `NOT USED`: "I made a fix for [N] simple security problem(s) in
  what you saved, but didn't add it to your work: [your unsaved changes touch the same files /
  you're on a different branch now / your work moved on while I was checking / it didn't pass its
  checks / the step that adds it didn't finish]. [It's/They're] on your to-do list, and the attempt
  is kept as '[branch]'."
- **S5**, when `LISTED` is above 0: "[N] thing(s) in what you saved need(s) a person: [each in one
  plain line, where it is, never a secret's value]. I've added [it/them] to your to-do list."
- When `scan` printed `EXISTING` above 0, add: "This was the project's first check, so it looked at
  everything in it: [N] problem(s) [was/were] already there before this save. [It's/They're] on your
  to-do list."

When several apply: S3, then S4, then S5. When `finish` printed `KEPT`, tell the person the branch
it names holds work made after the check and is on their to-do list.

## Before a merge or ship
Before a ship the build's security pass runs again (`build-verify-security.md`, Before a Ship);
nothing runs before a merge, and a full scan still runs only when someone runs /nemo-it.
