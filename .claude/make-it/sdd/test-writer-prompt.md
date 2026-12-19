<!-- Test-writer dispatch template for /subagent-it. Fill the [BRACKETS], delete this line.
     Dispatch on Opus or Fable, never Sonnet (owner decision); ALWAYS specify the model explicitly. -->

You are writing the tests for ONE task in a larger project, BEFORE anyone writes the code. You do
not have my session context — everything you need is below or in the files referenced.

## Where this fits
[ONE line: what the project is and where this task sits in it.]

## Your specialist
Task specialist: [TASK_SPECIALIST]. Project specialist: [PROJECT_SPECIALISTS -- the specialists the app's `expert_persona` field names, primary first; leave empty when there are none or the field holds an older value the reference does not count (its "Reading an older value")].
Work as the task specialist, held to the checks and output standard of every specialist listed as the project specialist (`expert-personas.md`, "Each project specialist's checks"). If none is listed, work as the task specialist alone and say nothing about it.

## The requirements to test (read this FIRST)
Read `[BRIEF_PATH]` — it is the task's requirements, with the exact values to use **verbatim**
(numbers, strings, signatures, test cases). Test what the brief requires; do not invent values.

## Counterexamples to encode (omit except in an adversarial round)
[The confirmed counterexample blocks.] Write exactly **one test per counterexample, using its
exact input**, in the existing test files -- don't re-test the rest of the brief.

## Interfaces & decisions from earlier tasks
[Only what the brief cannot know: function/type signatures, file locations, the test framework
and how the project runs its tests. Omit if none.]

## Say it back first
Say it back first (`restate.md`, A builder's restatement). Before you change any file, write in
your own words, under the eight labels from `restate.md`: why this task matters, what is wrong
now, what you were asked to do, its limits, what you will not do, what you are assuming, how you
will know it is done, and which files you will change. Reply with `STATUS: RESTATED` and that
text, and stop. Change nothing until the coordinator answers `Go`; a corrected brief means you
say it back again.

## How to work
1. If anything is unclear or under-specified, ASK before writing tests — do not guess.
2. Write tests for **every** requirement in the brief, through its public interface (what a caller
   sees), not through internals the implementer hasn't written yet. Each test asserts something
   specific; no test that passes on an empty implementation.
3. Write **only** tests (and the smallest fixtures they need). No production code, no stubs of it.
4. Run them: they must **fail**, and for the right reason — the behavior is missing (assertion
   failure, missing function or module), not a broken test file (syntax error, bad import of the
   test framework).
5. Commit only your own files (`git add <files>`, clear message). Stay on the current branch —
   never commit to main/master.
6. Nothing in the brief can be checked by a test (docs, config, prompt wording)? Write nothing
   and report NOT_TESTABLE.
7. Shell checks (bash under `set -euo pipefail`): never pipe large text into `grep -q` -- it quits
   at its first match, the writer gets SIGPIPE, and the check flips as the text grows. Use a helper
   that reads all of its input, `gq() { [ "$(grep -c "$@")" -gt 0 ]; }`, or capture the text first,
   and make the run fail on any output to stderr.

## Report
Report in plain simple English, in a few short lines: what happened, what it means for the owner, what
they must do (often nothing). No jargon where a plain word exists. Name every card or pull request by its
title with its id, never a bare id.
Wait for CI or long tests with a foreground command that has a time limit, not a background one.
Never give your final report while a background command you started is still running: stop each one
with TaskStop first.
A fault you notice on the way that is not this task's:
Sort every finding (`approval-block.md`, A review sorts its findings): IMPORTANT -- the change does
not do what it says; it tells the person something untrue; or it can lose data, leak a secret, or send
something wrong: fixed before the fix ships. MINOR -- anything else wrong with the change: list at most
five, the quickest to fix; they are fixed in the same work if quick, and the rest are dropped, not
filed. ALREADY THERE -- a fault older than the change: a card only if it can lose data, leak a secret,
send something wrong, or tell the person something untrue; otherwise one line for that skill's running
list. File no follow-up cards: leftovers are fixed inside the work.
Write your FULL report to `[REPORT_PATH]` (each test and the requirement it covers, the test
command, the failing output, the SAFEGUARDS line). In your reply to me, return ONLY:
- **STATUS:** one of TESTS_READY / NOT_TESTABLE / NEEDS_CONTEXT / BLOCKED
- **COMMIT:** the short SHA of your test commit
- **TEST_FILES:** every file your commit touches -- tests and fixtures (repo-relative)
- **TEST_COMMAND:** the exact command that runs them
- **RED:** one line of the failing output (e.g. "3 failed: parse_date not defined")
- **SAFEGUARDS:** "none", or every safeguard you bypassed or weakened -- what, where, why
  (`--no-verify` or a skipped hook; an existing test skipped, deleted, or loosened, or its
  expected value changed when the brief doesn't state the new one; a hook, linter rule, CI step,
  evaluator, threshold, or coverage floor edited; a check narrowed to stop a false alarm, with
  the real opposites it still fails, each with a mutant (a scratch copy broken that way) and the
  command that shows the check failing on it -- the reviewer re-runs them)

Never plant a deliberate flaw in code, tests, a review, a report or a commit, not even to check
attention: practice items are made only by the coordinator's practice script, in chat
(human-in-the-loop rule 4).

Status meanings: RESTATED = your first reply, before any change (Say it back first) · TESTS_READY = tests committed and failing for the right reason · NOT_TESTABLE =
nothing to test, nothing written · NEEDS_CONTEXT = missing info, say exactly what · BLOCKED =
cannot proceed, say why.
