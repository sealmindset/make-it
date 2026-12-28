#!/usr/bin/env bash
# E02-S126: a Critical finding the build was meant to fix, and could not, holds hand-off (owner, 2026-12-23).
# Contract these checks pin (C1 to C21):
#   - build-verify-security.md says it once and never the opposite: a Critical still open holds hand-off; a High one
#     does not, and is told in one plain line. "The Hold" section says what counts, what still runs (the work is sealed
#     and saved), what waits (the success message, the screens, /try-it, /ship-it), what is said, and its one ask with
#     two answers, Try again and Stop for now. No answer is not a pick: the hold stands.
#   - /make-it and /retrofit-it stop there; /resume-it picks a held build up first and never hands it to /ship-it;
#     /try-it says the problem first and never calls the app ready.
#   - Round 2 (R2-1 to R2-12): Try again runs the security pass again with one thing more allowed, and is
#     saved; /resume-it and /wrap-it keep the Build held: line when they rewrite the state file; /argo-it stops at its
#     first step on a held build; /try-it never says everything looks good on one.
#   - Round 4 (R4-1 to R4-11): a Try again that changed nothing still ends with a next step; "saved" is said only when it
#     is; an earlier run's Build held: line is kept; /resume-it, /deadcode-it and /fix-it offer no deploy on a held build.
#     Nothing but a Critical holds (R4-H1 to H4). Every command file that names /ship-it or the state file names the
#     Build held: line too, or is on the exceptions list below with its reason (R4-L1 to L4).
#   - Round 5 (R5-1 to R5-9): the user's other work goes on after a Try again that changes nothing; /subagent-it, its
#     reference and /retrofit-it's "Stop here" point to no /ship-it on a held build; /resume-it's test result and shareable
#     checklist do not praise one. The list check also sees ship-it written without its slash (R5-L1).
#     The rule itself stands once, in approval-block.md, "A held build" (R5-10), and every command file that names ship-it
#     loads that file (R5-L2, R5-L3).
#   - Round 6 (R6-1 to R6-12): what a waiting step did for the person is not lost. /retrofit-it names the upgrade's own
#     folder before the hold's question; once the hold is lifted in a later session, /resume-it carries on with the
#     screens' approval and /try-it, not /try-it alone; it says "saved" only when it is. /resolve-it and /argo-it deploy,
#     so they load the shared rule too, though they do not name ship-it (R6-L1). A held app is not left running (R6-8 to
#     R6-12): it is shut down, its volumes kept, and the person is told; Try again, a lifted hold or /try-it starts it again.
#   - Round 7 (R7-1, R7-3, R7-4, R7-8 to R7-11): the app is shut down when the save failed, too, and then nothing says the
#     work is saved; every start after a shut-down puts the practice sign-in's people back. No results are carried across
#     sessions: after a lift, a later session does what it can do from what is on disk.
#   - Round 8 (R8-1 to R8-8): the seed step runs only where there is a practice sign-in; the hold promises nothing about what
#     was in the app; /try-it's "Your app is built!" greeting is not said on a held build; Stop for now says no more
#     than the message.
#   - Round 9 (R9-1, R9-2): The Hold names /try-it's seed step, not its number; the state file's line about the app stays true.
#   - build-standards V15 and V17, CLAUDE.md and the pinned copy of build-verify-security.md say the same.
# Each phrase is looked for only in its own section or step, so the same words somewhere else cannot satisfy a check.
# The controls plant real opposites in a copy; each must turn red the check whose id starts its name.
# Usage: test-critical-holds-handoff.sh [ROOT]. With no ROOT it checks this repo and runs the controls.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"; SELF="$root/scripts/$(basename "$0")"
R="${1:-$root}"; cd "$R"
fail=0
ok()  { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
# grep -q quits at its first match; under pipefail the writer's SIGPIPE flips the check. gq reads all of its input.
gq() { [ "$(grep -c "$@")" -gt 0 ]; }
ERRF="$(mktemp)"; TMPD="$(mktemp -d)"; exec 4>&2 2>"$ERRF"; trap 'cat "$ERRF" >&4; rm -rf "$ERRF" "$TMPD"' EXIT

B=.claude/make-it/references/build-verify-security.md
PINNED=scripts/security-pass-fixtures/build-verify-security.pinned
M=.claude/commands/make-it.md
RF=.claude/commands/retrofit-it.md
RS=.claude/commands/resume-it.md
T=.claude/commands/try-it.md
W=.claude/commands/wrap-it.md
A=.claude/commands/argo-it.md
DC=.claude/commands/deadcode-it.md
FX=.claude/commands/fix-it.md
SA=.claude/commands/subagent-it.md
RV=.claude/commands/resolve-it.md   # used by the controls only
SD=.claude/make-it/references/subagent-driven-development.md
AB=.claude/make-it/references/approval-block.md
CMDS=.claude/commands   # the list check reads every file here
BS=.claude/make-it/references/build-standards.md; BS2=.claude/make-it/references/build-standards-2.md   # two files, read as one
CL=CLAUDE.md
FILES="$B $PINNED $CMDS $SD $AB $BS $BS2 $CL"

flat() { tr '\n' ' ' | tr -s ' '; }
# part FROM TO: the lines of stdin from the first match of FROM up to (not with) the next match of TO.
# It reads on to the end: an early exit would hand the writer a SIGPIPE.
part() { awk -v a="$1" -v z="$2" '!on && !done && $0 ~ a {on=1; print; next} on && $0 ~ z {on=0; done=1} on'; }
# units: one line per paragraph, list item, heading or table row, however it is wrapped
units() {
  awk 'function out() { if (u != "") print u; u = "" }
    /^[ \t]*$/ { out(); next }
    /^(#|---|\||```)/ { out(); print; next }
    /^ *([-*]|[0-9]+[.]) / { out() }
    { sub(/^ +/, ""); u = (u == "" ? $0 : u " " $0) }
    END { out() }'
}
# says NAME TEXT PHRASE...: TEXT holds every phrase, as written
says() {
  local n="$1" t="$2" p good=1; shift 2
  for p in "$@"; do [[ "$t" == *"$p"* ]] || { echo "  missing: $p"; good=0; }; done
  if [ "$good" = 1 ]; then ok "$n"; else bad "$n"; fi
}
# lacks NAME TEXT REGEX: TEXT was found, and nothing in it matches (any case)
lacks() {
  if [ -z "$2" ]; then echo "  the text was not found"; bad "$1"
  elif printf '%s\n' "$2" | gq -iE -- "$3"; then echo "  found: $3"; bad "$1"
  else ok "$1"; fi
}

INTRO="$(part '^# Build-Verify Part D' '^## Phase 0' < "$B" | flat)"
RULES="$(part '^### Fix Rules' '^##' < "$B" | flat)"
P5U="$(part '^## Phase 5: ' '^## ' < "$B" | units)"
P6O="$(part '^## Phase 6: ' '^### 6a' < "$B" | flat)"
D6U="$(part '^### 6d[.] ' '^## ' < "$B" | units)"
P7="$(part '^## Phase 7: ' '^## ' < "$B" | flat)"
SEV="$(part '^## Severity Classification' '^## ' < "$B" | flat)"
HRAW="$(part '^## The Hold: A Critical Finding Is Still Open$' '^## ' < "$B")"
hold() { printf '%s\n' "$HRAW" | part "$1" "$2"; }
HWHAT="$(hold '^## The Hold' '^[*][*]What still runs' | flat)"
HRUNS="$(hold '^[*][*]What still runs' '^[*][*]What waits' | flat)"
HWAITS="$(hold '^[*][*]What waits' '^[*][*]What is said' | flat)"
HSAID="$(hold '^[*][*]What is said' '^It never calls' | flat)"
HMSG="$(hold '^"I.ve stopped' '^It never calls' | flat)"
HASK="$(hold '^It never calls' '^[*][*]Try again[.]' | units)"
HTRY="$(hold '^[*][*]Try again[.]' '^[*][*]Stop for now' | flat)"
HSTOP="$(hold '^[*][*]Stop for now' '^[*][*]In /' | flat)"
HARGO="$(hold '^[*][*]In /argo-it' '^[*][*]In /resume-it' | flat)"
HRES="$(hold '^[*][*]In /resume-it' '^---' | flat)"

# 1. build-verify-security.md: the rule, and never its opposite
check "C1: no sentence, list item or paragraph pairs Critical with 'does not block'" \
  'm="$(units < "$B" | grep -i critical | grep -iE "(not|never|without|n.t) (be )?(block|hold|stop)" || true)"; [ -z "$m" ] || { printf "%s\n" "$m" | sed "s/^/  found: /"; false; }'
lacks "C1: Phase 5 no longer lets a finding through as structurally sound" "$P5U" 'do(es)? not block|structurally sound|accept remaining'
check "C2: the summary line, word for word, once" \
  '[ "$(grep -cxF -- "- Only blocks handoff if CRITICAL findings remain unfixed after all cycles" "$B")" = 1 ]'
P5C="$(printf '%s\n' "$P5U" | grep -F -- '- **CRITICAL remaining:**' || true)"
says "C3: Phase 5: a CRITICAL that remains holds hand-off, by The Hold" "$P5C" 'CRITICAL remaining:** it holds hand-off (The Hold'
says "C3: Phase 5: it still goes to the top of TODO.md, with what was tried" "$P5C" 'TODO.md, top of "## Security Improvements", with what was tried'
P5A="$(printf '%s\n' "$P5U" | grep -F -- '- **AI safety wiring findings' || true)"
says "C4: Phase 5: AI safety wiring is never fixed in any cycle" "$P5A" 'never fixed in any cycle'
# scripts/test-scan-ai-fixes-log-only.sh pins the five places that name them; The Hold points at Phase 3's item 4 instead
check "C4: the file names \"AI safety wiring\" in exactly five places" '[ "$(flat < "$B" | grep -o "AI safety wiring" | grep -c .)" = 5 ]'
D6C="$(printf '%s\n' "$D6U" | grep -E '^- [*][*]Confirmed Critical' || true)"
D6H="$(printf '%s\n' "$D6U" | grep -E '^- [*][*]Confirmed High' || true)"
says "C5: 6d: a confirmed Critical left unfixed holds hand-off, with its to-do entry; one the rule leaves out is told" "$D6C" \
  '**Confirmed Critical, not fixed:** TODO.md, top of "## Security Improvements", with what was tried. It holds hand-off (The Hold, below), unless that rule names it as one that never does. Such a one is not hidden either. One whose fix is a setting outside the code is told in one plain line: "One serious safety problem I found is not one I can fix: [what someone could do, in one line]. Its fix is a setting outside your app'"'"'s code: [what to change, and who can]. It is at the top of your to-do list." One in a left-out item or on the go-live record keeps the rules `resume-it.md` has for a finding there (security-scanner-remediation, step 1): its words, and no TODO.md line where that rule gives none.'
lacks "C5: 6d: Critical is not joined to High" "$D6C" 'high|not block'
says "C5: 6d: a confirmed High left unfixed does not block handoff, and is told in one plain line" "$D6H" \
  '**Confirmed High, not fixed:** TODO.md, top of "## Security Improvements"' 'It does not block handoff, but it is not hidden either' \
  'Tell the user in one plain line: "One safety problem I found I could not fix on my own: [what someone could do, in one line]. It is at the top of your to-do list."'
says "C5: 6d: the one plain line for a finding it could not fix is kept" "$(printf '%s\n' "$D6U" | flat)" 'Tell the user in one plain line: "One safety problem I found I could not fix on my own: [what someone could do, in one line]. It is at the top of your to-do list."'

# 2. The Hold
says "C6: The Hold stands between Phase 6 and Phase 7" "$(grep -E '^## ' "$B" | flat)" \
  '## Phase 6: Deep Code Audit and Fix ## The Hold: A Critical Finding Is Still Open ## Phase 7: Internal Report'
says "C6: a held app is not called ready and not shown" "$HWHAT" 'holds hand-off: the build does not say the app is ready and does not show it'
says "C6: two things count" "$HWHAT" 'Two things count:' 'a CRITICAL scanner finding still there after the three cycles' \
  'a confirmed Critical deep-audit finding that 6c was meant to fix and that is still not fixed, whatever the reason (6d).'
says "C4: The Hold: a finding Phase 3 only logs and never fixes (its item 4) never holds hand-off" "$HWHAT" \
  'Nothing else holds hand-off: not a High finding, not a finding Phase 3 only logs and never fixes (its item 4),'
says "C6: each thing that never holds is named" "$HWHAT" 'Nothing else holds hand-off:' 'not a High finding' \
  'not a finding Phase 3 only logs and never fixes (its item 4)' \
  'not a `needs_validation` lead' 'not a finding in a left-out item or on the go-live record' 'not one whose fix is a setting outside the code'
says "C6: it is the one place the file asks the user anything" "$HWHAT" 'the one place this file asks the user anything'
says "C7: in /make-it the seal, the state file and the first save still run" "$HRUNS" \
  'In /make-it the seal (its results file lists the finding as open), `.make-it-state.md` and the first save still run'
says "C7: in /retrofit-it the project state and app-context.json are still written" "$HRUNS" \
  'In /retrofit-it the project state and `app-context.json` are still written'
says "C7: the Build held: line, exact, first under Current Status" "$HRUNS" 'in the first line under `## Current Status`' \
  '`Build held: [N] serious safety problem(s) still open -- [each: what someone could do, in one line]. The app has not been shown as ready.`'
says "C7: Next Steps holds the /resume-it line and does not offer /ship-it" "$HRUNS" \
  '`## Next Steps` holds one line, "Run /resume-it: it starts with the held problem", and does not offer /ship-it'
says "C8: the success message, the screens, /try-it and /ship-it wait" "$HWAITS" 'The success message ("Your app is built!", or the retrofit'"'"'s)' \
  'the screens shown for approval' '/try-it' 'the hand-off to /ship-it'
says "C8: none of them runs while the hold stands" "$HWAITS" 'None of them runs while the hold stands'
says "C9: said after the work is saved, in place of the success message" "$HSAID" 'after the work is saved, in place of the success message'
says "C9: the message's fixed parts" "$HMSG" "I've stopped before showing you your app." 'could not fix on my own' \
  '[what someone could do, in one line]. I tried [what was tried, in one line]' 'Your work is saved, and this is at the top of your to-do list.'
lacks "C9: the message never calls the app ready or built" "$HMSG" '(^|[^a-z])(ready|built|finished|complete|verified)([^a-z]|$)'
says "C9: and the section says so" "$HASK" 'It never calls the app ready or built.'
says "C10: one select" "$HASK" 'ask, one select (`approval-block.md`):'
check "C10: exactly two answers" '[ "$(printf "%s\n" "$HASK" | grep -cE "^([-*]|[0-9]+[.]) ")" = 2 ]'
says "C10: Try again, with its sentence" "$HASK" '- **Try again** -- "' "I'll tell you exactly what."
says "R3-1: Try again says what the run does: the checks and fixes again, and it may change the app" "$HASK" \
  '- **Try again** -- "I run my safety checks and fixes again. This time I may change how part of your app behaves to fix it; I'"'"'ll tell you exactly what."'
lacks "R3-1b: it no longer promises one more attempt, a different way" "$HASK" 'one more attempt|a different way'
says "C10: Stop for now, with its sentence" "$HASK" \
  '- **Stop for now** -- "Your work stays saved. When you come back, type /resume-it: it starts with this."'
says "R2-1a: asking it again is meant, after a Try again and on each return" "$HASK" \
  'Asking this again is meant, after a Try again that kept a fix or reported something new, and each time the user comes back.'
says "R2-1b: the same-stop-twice line is not said for it" "$HASK" 'The line `approval-block.md` has for the same stop coming up twice is not said for it.'
says "C11: a scanner finding by its strategy; the pick is the say-so for SEMI-AUTO" "$HTRY" \
  'scanner finding' '`fix-strategies.md`' "The pick is the user's say-so for" 'SEMI-AUTO'
says "C11: a deep-audit finding by Strategy 13" "$HTRY" 'deep-audit finding' 'Strategy 13'
says "C11: the live tests run again" "$HTRY" 're-run the Part B live tests'
says "C11: the user is told what now behaves differently" "$HTRY" 'For each fix that changed how the app behaves,' \
  'one plain line: "[who] could [what]; now [what happens instead]."'
says "C11: all fixed: the hold is lifted, and what waited goes on" "$HTRY" ': the hold is lifted.' 'carry on with everything that waited'
says "C11: one still open: the hold stands" "$HTRY" ': the hold stands'
# Try again, piece by piece: a phrase counts only in its own piece
trypart() { hold '^[*][*]Try again[.]' '^[*][*]Stop for now' | part "$1" "$2" | flat; }
TI="$(trypart '^[*][*]Try again[.]' '^- ')"
T15="$(trypart '^- [*][*]Phases 1 to 5 again' '^- [*][*]Phase 6 again')"
TP6="$(trypart '^- [*][*]Phase 6 again' '^- [*][*]The live tests')"
TL="$(trypart '^- [*][*]The live tests' '^A fix TODO.md records')"
TF="$(trypart '^A fix TODO.md records' '^Not attempted')"
TN="$(trypart '^Not attempted' '^[*][*]Then the rule')"
TR="$(trypart '^[*][*]Then the rule' '^[*][*]Before the user')"
TS="$(trypart '^[*][*]Before the user' '^Then tell')"
TD="$(trypart '^Then tell' '^- [*][*]NOTHING')"
says "R2-2a: Try again runs the security pass again, on the code as it is now, with one thing more" "$TI" \
  "**Try again.** Run this file's security pass again on the code as it is now, the way a build runs it, with one thing more allowed."
says "R2-2b: the run has no rules of its own" "$TI" \
  "The run has no rules of its own here: what is tried, in what order, what is undone and what is checked afterwards are the phases' own rules."
check "R2-2c: Phases 1 to 5, Phase 6, the live tests, the rule, the save, then the user is told: in this order" \
  '[[ "$HTRY" == *"**Phases 1 to 5 again:**"*"**Phase 6 again.**"*"**The live tests,**"*"A fix TODO.md records"*"Not attempted"*"**Then the rule at the top"*"**Before the user is told anything:**"*"Then tell the user."* ]]'
says "R2-2d: Phases 1 to 5: scan, fix, rebuild, scan again, up to three cycles" "$T15" 'scan, fix, rebuild, scan again, up to three cycles.'
says "R2-2e: the one thing more: a fix that changes how the app behaves, for a CRITICAL scanner finding that can hold" "$T15" \
  'The one thing more: for a CRITICAL scanner finding that can hold (the rule above), its fix is made this time even when it changes how the app behaves (SEMI-AUTO in `fix-strategies.md`;'
says "R2-2C: a major upgrade of a library too, when it is the only fix" "$T15" "a major upgrade of a library too, when that is the finding's only fix), by its strategy's own procedure"
says "R2-2f: made by its strategy's own procedure" "$T15" "by its strategy's own procedure"
says "R2-2g: the pick is the say-so; the silent cycles never make such a fix" "$T15" "The pick is the user's say-so for that; the silent cycles never make such a fix."
says "R2-2h: a fix that fails its strategy's Verification is taken out again" "$T15" \
  "One that fails its strategy's Verification is taken out again, as Phase 3's Fix Rules take out a fix that breaks the build."
says "R2-2i: Phase 6: 6b by its own scope rule, so the user's own change is audited again" "$TP6" \
  '6b by its own scope rule, so code the user had changed since is audited again.'
says "R2-2j: Phase 6: a held deep-audit finding still confirmed goes through 6c again, from Strategy 13's first step" "$TP6" \
  'Still confirmed, it goes through 6c again: Strategy 13 from its first step.'
says "R2-2D: Phase 6: it stays confirmed unless an audit since the build was held looked at it and no longer confirms it" "$TP6" \
  'A held deep-audit finding stays confirmed unless an audit since the build was held' 'looked at that finding again and no longer confirms it'
says "R2-2J: Phase 6: /resume-it's own audit counts too" "$TP6" "(this run's, or the one /resume-it ran first)"
says "R2-2E: Phase 6: when no audit looked at it, it is still confirmed" "$TP6" 'when none did, the finding is still confirmed.'
says "R2-2K: Phase 6: its test passes before any fix: the fresh re-check still runs" "$TP6" \
  'If its test passes before any fix, the fresh re-check is still run (Strategy 13, step 5)'
says "R2-2L: Phase 6: and when that finds no other way in, the finding is gone, not MANUAL" "$TP6" \
  'when that finds no other way in, the flaw is no longer there, and the finding is gone, not MANUAL.'
says "R2-2k: the live tests run when any code changed, the user's own change too" "$TL" \
  "when any code changed since they last ran (a fix in this run, or the user's own change): rebuild as in Phase 3 and re-run the Part B live tests"
says "R2-2l: in /retrofit-it the preservation checks run too" "$TL" '(in /retrofit-it, its Part D preservation checks too)'
says "R2-2m: a live test that fails is fixed as in any build" "$TL" 'One that fails is fixed as in any build (`make-it.md`, "If ANY test fails in Part B")'
says "R2-2n: a fix from this run that still breaks a live test is taken out, and its finding stays open" "$TL" \
  'A fix from this run that still breaks a live test after that is taken out again, and its finding stays open.'
says "R2-2F: a live test that fails for any other reason changes nothing about the hold" "$TL" \
  'A live test that fails for any other reason changes nothing about the hold.'
says "R2-2G: a fix tried and taken out is not made the same way again, whatever the finding; one whose check could not run is" "$TF" \
  'A fix TODO.md records as tried and taken out is not made the same way again: another way its strategy has, or no attempt. One taken out only because its check could not run has not failed: it is made again, and checked.'
says "R2-2o: not attempted: a choice only the user can make, or no fix yet" "$TN" \
  'a fix that needs a choice only the user can make, and a finding that has no fix yet (a library with no fixed release).'
says "R2-2p: the user is told what it needs and who can do it, and what clears it" "$TN" 'What it needs, and who can do it, goes in the message below.' \
  "Once the user has had it changed, the next Try again's scan is what shows it gone."
says "R2-2q: the hold rule is applied to what the run leaves" "$TR" '**Then the rule at the top of this section is applied to what this run leaves.**'
says "R2-2r: a scanner finding is gone only when its scan ran and no longer reports it" "$TR" \
  'A scanner finding is gone only when its scan ran and no longer reports it'
says "R2-2H: a deep-audit finding is gone when 6c fixed it in this run, all three proofs passing" "$TR" \
  "A deep-audit finding is gone only when 6c fixed it in this run (Strategy 13's test, the full suite and its fresh re-check all pass)"
says "R2-2M: or when its test passed before any fix and the fresh re-check found no other way in" "$TR" \
  'when its test passed before any fix and the fresh re-check found no other way in,'
says "R2-2I: or when an audit since the build was held looked at it again and no longer confirms it" "$TR" \
  'or when an audit since the build was held looked at it again and no longer confirms it.'
says "R2-2s: a scanner that is NOT RUN leaves its finding open" "$TR" 'a scanner that is NOT RUN leaves its finding open.'
says "R2-2t: a Critical reported for the first time holds too" "$TR" 'A Critical finding this run reports for the first time holds like any other.'
says "R2-2u: before the user is told: files up to date, sealed again, saved as one commit" "$TS" \
  '**Before the user is told anything:** bring `.make-it-state.md` and TODO.md up to date (below), seal again, and save what is not saved yet as one commit on the branch the project is on' \
  '(a Strategy 13 fix already has its own commit;'
says "R2-2v: never saved with the save checks off" "$TS" 'Before any save: never with the save checks off'
says "R2-2w: a save that failed is not called saved" "$TS" "If it cannot be saved, say that file's \"couldn't save\" line in place of \"Your work is saved\""
says "R2-2x: lifted only when nothing is left that holds: the state file as with no hold" "$TD" 'Nothing is left that holds: the hold is lifted.' \
  '`.make-it-state.md` goes back to what the skill writes with no hold: the `Build held:` line comes out, and so does every line that stood in place of another while the hold stood.'
says "R2-2y: lifted: the to-do line moved, and the user told" "$TD" "Each fixed finding's TODO.md line moves out of the open ones." 'Say "That safety problem is fixed."'
says "R2-2z: something still holds: the line names what is open now, and the message is said again" "$TD" \
  'Something still holds: the hold stands, and the `Build held:` line names what is open now. A finding this run did fix has its TODO.md line moved out of the open ones, and is named as fixed in one line. Say the message again, with what this run tried for each one still open, or what it needs and who can do it, or that its check could not run here and why.'
says "R2-2A: it asks again only when the run kept a fix or reported something new" "$TD" 'Ask again only when this run kept a fix or reported something new.'
lacks "R2-2B: the old wording is gone, the five steps too" "$HTRY" \
  "password that has to be changed where it is used|with the new attempt in it, and ask again|only when a check that ran says so|a finding whose fix is MANUAL there|After an attempt: rebuild, scan again|In this order|Check each held finding again, with the check that found it|Only step 1's check makes a finding fixed|the hold is not lifted while one fails|when this run made a fix"
says "C12: Stop for now, or no answer: the hold stands and nothing that waits runs" "$HSTOP" \
  '**Stop for now, or no answer.** The hold stands, and nothing that waits runs'
says "C12: a dismissed ask is not a pick" "$HSTOP" 'A dismissed ask is not a pick'
says "R2-3: a held build is not sent by /argo-it: it stops at its first step" "$HARGO" \
  '**In /argo-it** a build that was held is not sent: it stops at its first step (`argo-it.md`, discover)'
says "C13: a held build is picked up in /resume-it before anything else" "$HRES" \
  '**In /resume-it** a build that was held is picked up before anything else' '(`resume-it.md`, security-scanner-remediation)'
says "C13: and is not handed to /ship-it while its hold stands" "$HRES" 'and is not handed to /ship-it while its hold stands'
says "C13: a Critical /resume-it's own audit leaves unfixed is told as a High and stays at the top of TODO.md" "$HRES" \
  "A confirmed Critical that /resume-it's own audit leaves unfixed is told as 6d tells a High and stays at the top of TODO.md"
says "C13: and it holds when the pass runs again before a ship, unless the rule names it as one that never does" "$HRES" \
  "stays at the top of TODO.md. It holds when the pass runs again before a ship (Before a Ship, below), unless the rule above names it as one that never does: that one is told and listed as 6d has it."
lacks "C13: nothing there says the hold before a ship is not built yet" "$HRES" 'not built yet'

# 3. the rest of build-verify-security.md agrees
says "C14: Key differences: silent, with the hold as the one exception" "$INTRO" \
  'no tool installation requests (one exception: the hold, when a Critical finding is still open)'
says "C14: Fix Rules: the fix picked at the hold is an exception" "$RULES" 'Never change application logic' 'and a fix the user picks at the hold (The Hold, Try again)'
says "R3-2: Fix Rules: never a major upgrade, except the one a held Critical needs, picked at the hold" "$RULES" \
  '**Never apply major dependency upgrades** -- too risky without user validation, except the one a held Critical finding needs as its only fix, made when the user picks Try again at the hold (The Hold, Try again)'
says "C14: Phase 6's opening names the hold" "$P6O" 'except the one line in 6d and the hold that follows this phase'
says "C14: the internal report has a Hand-off line" "$P7" 'Hand-off: [held: N Critical still open / not held]'
says "C14: what the user sees: the hold's message in the app's place" "$P7" \
  "The working app (via /try-it) -- or, while a Critical finding is still open, the hold's message in its place"
says "C14: the last section names the exception" "$SEV" \
  'One exception: at the hold, a SEMI-AUTO fix for a held Critical finding is made when the user picks Try again'

# 4. /make-it
MK="$(part '^[*][*]Security hardening [(]silent, automatic' '^[*][*]PART D' < "$M")"
M39B="$(printf '%s\n' "$MK" | part '^39b[.] ' '^39c[.] ' | flat)"
M39C="$(printf '%s\n' "$MK" | part '^39c[.] ' '^[*][*]' | flat)"
MD="$(part '^[*][*]PART D: Declare success' '^40[.] ' < "$M" | flat)"
MST="$(part '^41[.] [*][*]Save project state' '^41b[.] ' < "$M" | flat)"
says "C15: step 39b points at the hold" "$M39B" "6d says to tell them, unless its hold applies (step 39c)"
says "C15: step 39c, between the security step and Part D, names The Hold" "$M39C" \
  '39c. **A Critical finding still open holds hand-off.**' '(The Hold: a Critical finding it was meant to fix and could not)'
says "C15: 39c: steps 40b, 41 and 41c still run" "$M39C" 'Part D runs only this far: steps 40b, 41 and 41c, so the work is sealed and saved'
lacks "C15: 39c does not call those steps silent: 41c tells the user one line" "$M39C" 'silent'
says "C15: 39c: then the hold's message and its one question" "$M39C" \
  "Then shut the app down (The Hold, The app is shut down), say the hold's message and ask its one question"
says "C15: 39c: what waits" "$M39C" "Step 40's message, step 41b, step 42 and Phase 4 wait until the hold is lifted"
says "C15: 39c: never built or ready while it stands" "$M39C" 'Never say the app is built or ready while it stands.'
says "C15: Part D opens with the guard" "$MD" \
  '**PART D: Declare success and hand off** While a hold stands (step 39c), only steps 40b, 41 and 41c of this part run.'
says "C15: the state template: the Build held: line comes first" "$MST" \
  '## Current Status [Only while a hold stands (step 39c), as the first line: "Build held: [N] serious safety problem(s) still open -- [each: what someone could do, in one line]. The app has not been shown as ready."] Intent:'
says "C15: the state template: Next Steps is the /resume-it line alone" "$MST" \
  '## Next Steps [While a hold stands (step 39c), this one line and no other: "- Run /resume-it: it starts with the held problem"]'
says "R2-11: the state template: held wording in place of Build-verify passed" "$MST" \
  'Build-verify passed' 'and logout all verified. [While a hold stands (step 39c), in place of the two lines above: "App was shut down when the build was held; /try-it starts it. Build-verify is held:' \
  'and a serious safety problem is still open (the first line)."]'

# 5. /retrofit-it
RK="$(part '^[*][*]Security hardening [(]silent, automatic' '^[*][*]PART D' < "$RF" | flat)"
RE="$(part '^[*][*]PART E: Declare success' '^[*][*]Save project state' < "$RF" | flat)"
says "C16: step 7 points at the hold" "$RK" '6d says to tell them, unless its hold applies (Part E)'
says "C16: Part E opens with the guard and names The Hold" "$RE" \
  '**PART E: Declare success and hand off** While a hold stands (`build-verify-security.md`, The Hold: a Critical finding still open, or a `Build held:` line an earlier run left in `.make-it-state.md`), this part runs only this far:'
says "C16: Part E: what still runs" "$RE" "save the project state, with the hold's \`Build held:\` line first under \`## Current Status\`, write \`app-context.json\`, and commit what is not committed yet on \`work\`"
lacks "C16: Part E does not call them silent either" "$RE" 'silent'
says "C16: Part E: then the hold's message and its one question" "$RE" "Then say the hold's message and ask its one question"
says "C16: Part E: what waits" "$RE" '/try-it and Phase 7 wait until the hold is lifted'
says "C16: Part E: never complete or ready while it stands" "$RE" 'Never say the upgrade is complete or ready while it stands.'

# 6. /resume-it, /wrap-it, /try-it and /argo-it
step() { part "^<step name=\"$1\">" '^</step>'; }
RH="$(step security-scanner-remediation < "$RS" | part '^[*][*]A build that was held[.]' '^[*][*]1[.] ' | flat)"
RSH="$(step ship-handoff < "$RS" | part '^<step' '^0[.] ' | flat)"
TH="$(step discover-context < "$T" | part '^[*][*]A build that was held[.]' '^[*][*]2[.] ' | flat)"
says "C17: /resume-it knows a held build by its line" "$RH" 'has a `Build held:` line under `## Current Status`' '(`build-verify-security.md`, The Hold)' 'This step runs for it first'
says "C17: /resume-it says the hold's message, asks its one question again, and on Try again does as The Hold says" "$RH" \
  "say the hold's message (when changes are waiting to be saved: leave out its \"Your work is saved\" sentence, and Stop for now reads \"Your files stay on this computer.\") and ask its one question again, and on Try again do as that section says"
says "R2-6: the step's trigger line names a held build" "$(step security-scanner-remediation < "$RS" | grep -F '**Triggered when:' || true)" \
  '**Triggered when: a build that was held (a `Build held:` line in `.make-it-state.md`), security scanner findings, or'
says "R2-7a: when the hold is lifted, what waited goes on" "$RH" \
  "When the hold is lifted, carry on with what waited, because they have not seen their app yet"
lacks "C17: /resume-it has no second 'fixed' line of its own: The Hold says it once" "$(flat < "$RS")" 'The safety problem that held your app is fixed'
says "C17: while the hold stands: never ready, no /ship-it handoff" "$RH" 'While it stands: never call the app ready' 'and do not start the /ship-it handoff.'
says "R2-7b: while the hold stands: never suggest deploying or /ship-it" "$RH" 'never call the app ready, never suggest deploying or /ship-it, and do not start'
says "R2-13: the suggestions table offers a deploy only with no Build held: line" "$(step greet-and-suggest < "$RS" | grep -F 'Ready to deploy?' || true)" \
  '| No deployment yet, and no `Build held:` line in `.make-it-state.md` |'
says "C17: on Stop for now the user's other work goes on, and why" "$RH" "On Stop for now or no answer, or when Try again ends without asking (after its closing line), the user's other work goes on in this session" \
  'a held finding is one the build already could not fix by itself, so it holds the hand-off and not their work'
says "C17: the ship-handoff step stops at a held build, before its first step" "$RSH" 'A held build is never handed to /ship-it' \
  'while `.make-it-state.md` has a `Build held:` line' "say the hold's message (\`build-verify-security.md\`, The Hold) and stop here"
# keeps ID SKILL STATUS NEXT: a skill's state-file template keeps the hold through a rewrite
keeps() {
  says "$1a: $2 keeps the Build held: line exactly as it is, first under Current Status" "$3" \
    '## Current Status [the `Build held:` line -- if the file has one now, keep it exactly as it is, as the first line here;'
  says "$1b: $2: only The Hold changes the line or takes it out" "$3" 'only `build-verify-security.md`, The Hold, changes it or takes it out]'
}
nexts() {
  says "$1: $2: while held, Next Steps starts with /resume-it and offers no /ship-it" "$3" \
    'Next Steps [while the file has a `Build held:` line: "- Run /resume-it: it starts with the held problem" first, and no line offers /ship-it]'
}
RSAVE="$(step save-state < "$RS")"; WSAVE="$(step save-progress < "$W")"
keeps R2-4 /resume-it "$(printf '%s\n' "$RSAVE" | part '^## Current Status' '^## Recent' | flat)"
nexts R2-5 /resume-it "$(printf '%s\n' "$RSAVE" | part '^## Next Steps' '^```' | flat)"
keeps R2-8 /wrap-it "$(printf '%s\n' "$WSAVE" | part '^## Current Status' '^## This Session' | flat)"
nexts R2-9 /wrap-it "$(printf '%s\n' "$WSAVE" | part '^## Suggested Next Steps' '^```' | flat)"
says "R2-14: /wrap-it's closing list starts with the held problem and offers no /ship-it" "$(step report < "$W" | part '^[*][*]Top items for next session' '^2[.] ' | flat)" \
  "**Top items for next session:** [while \`.make-it-state.md\` has a \`Build held:\` line: item 1 is the held problem, in that line's words, and no item offers /ship-it] 1."
says "C18: /try-it knows a held build by its line, and still shows the app" "$TH" 'has a `Build held:` line under `## Current Status`' \
  '(`build-verify-security.md`, The Hold)' 'so show it'
says "C18: /try-it says the problem first" "$TH" "Say that line's problem first, in plain words"
says "C18: /try-it never calls it ready or verified" "$TH" 'never call the app ready or verified'
says "C18: /try-it leaves /ship-it out of all it says or writes in that run" "$TH" \
  'leave /ship-it out of everything this skill says or writes in this run, its report and its closing lines included'
says "R2-10a: /try-it does not say its all-good lines on a held build" "$TH" \
  'These are not said: "Your app is built! Let me fire it up so you can explore it." (the standalone greeting is said in its place), "everything looks good!", "Everything looks great!", "**Everything passed!**", "Most things are working great." and "Your app is working just how you wanted it."'
says "R2-10f: no line praises the app as a whole" "$TH" 'In this run no line praises the app as a whole.'
says "R2-10b: those are the lines /try-it has" "$({ step user-handoff < "$T"; step explore-support < "$T"; } | flat)" \
  'everything looks good!' '**Everything passed!**' 'Most things are working great.' 'Your app is working just how you wanted it.'
says "R2-10c: it says what passed, then the problem again" "$TH" 'Say what was tested and what passed, then the problem again.'
says "R2-10d: the report's Status line starts with the hold" "$TH" 'The report'"'"'s Status line starts "Held: a serious safety problem is still open -- ".'
says "R2-10e: the Build held: line stays when it updates the state file" "$TH" \
  'When this skill updates `.make-it-state.md`, the `Build held:` line stays exactly as it is, first under `## Current Status`.'
AH="$(step discover < "$A" | part '^<step' '^[*][*]1[.] ' | part '^[*][*]A build that was held[.]' '^[*][*]1[.] ' | flat)"
says "R2-12a: /argo-it knows a held build by its line, before its step 1" "$AH" 'has a `Build held:` line under `## Current Status`' 'build-verify-security.md`, The Hold)'
says "R2-12b: it stops there: nothing generated, saved or sent" "$AH" 'so it stops here: nothing is generated, saved or sent.'
says "R2-12c: what it says" "$AH" \
  "\"I haven't sent anything. Your app is held: [that line's problem]. Run /resume-it: it starts with this.\""
says "R2-12d: it asks nothing" "$AH" 'Ask nothing.'

# 7. the standards, CLAUDE.md, the pinned copy
says "C19: V15: a Critical the cycles could not fix held hand-off" "$(cat "$BS" "$BS2" | grep -E '^\*\*V15\*\* ' || true)" \
  'a CRITICAL one the cycles could not fix held hand-off (`build-verify-security.md`, The Hold)'
says "C19: V17: a High in one plain line, a Critical by the hold, or one the rule leaves out, as 6d has it" "$(cat "$BS" "$BS2" | grep -E '^\*\*V17\*\* ' || true)" \
  'a High in one plain line, a Critical by the hold, which kept the app from being shown as ready (`build-verify-security.md`, The Hold), or is a Critical that The Hold'"'"'s rule leaves out, listed and told as 6d there has it;'
says "C20: CLAUDE.md: security inside every build" "$(grep -E '^- Security is found and fixed inside every build' "$CL" || true)" \
  'a Critical finding it cannot fix holds hand-off, so the app is not shown as ready'
says "C20: CLAUDE.md: Build Quality, Security Hardening" "$(grep -E '^4[.] [*][*]Security Hardening[*][*]' "$CL" || true)" \
  'A Critical finding still open holds hand-off: the app is not shown as ready until it is fixed.'
says "C21: the pinned copy holds The Hold and its Build held: line" \
  "$(part '^## The Hold: A Critical Finding Is Still Open$' '^## ' < "$PINNED" | flat)" \
  '`Build held: [N] serious safety problem(s) still open -- [each: what someone could do, in one line]. The app has not been shown as ready.`'

# 8. round 4: one check per edit
says "R4-1: asking again is meant only after a Try again that kept a fix or reported something new" "$HASK" \
  'after a Try again that kept a fix or reported something new, and each time the user comes back.'
TSTILL="$(trypart '^- Something still holds' '^- [*][*]NOTHING')"
says "R4-2a: one of several fixed: its to-do line is moved, and it is named as fixed" "$TSTILL" \
  'A finding this run did fix has its TODO.md line moved out of the open ones, and is named as fixed in one line.'
says "R4-2b: the message says when a check could not run here, and why" "$TSTILL" \
  'for each one still open, or what it needs and who can do it, or that its check could not run here and why.'
says "R4-2c: when it does not ask, it still ends with the next step" "$TSTILL" \
  'When not asking, end with: "I have nothing new to try right now. When something has changed, or you want me to look again, type /resume-it: it starts with this."'
says "R4-3: where the skill makes no commit, the message does not say saved" "$HASK" \
  'Where the skill makes no commit (the nested app in /retrofit-it: the repo around it is not the app'"'"'s), say "Your files are on this computer" in place of "Your work is saved".'
says "R4-4: Try again makes no commit for a nested app, and does not say saved" "$TS" \
  'A nested app gets no commit, and "Your files are on this computer" is said in place of "Your work is saved".'
says "R4-5a: /retrofit-it: a Build held: line an earlier run left holds this run too" "$RE" \
  'or a `Build held:` line an earlier run left in `.make-it-state.md`), this part runs only this far:'
says "R4-5b: /retrofit-it commits what is not committed yet, and nothing for a nested app" "$RE" \
  'and commit what is not committed yet on `work`, as each upgrade step is committed (a nested app gets no commit: the retrofit step, **Nested app**)'
says "R4-5c: /retrofit-it never drops an earlier run's Build held: line" "$RE" \
  'An earlier run'"'"'s `Build held:` line is never dropped when the state file is written again: only The Hold changes it or takes it out.'
says "R4-6: 39c: a fix at step 41b after the hold is lifted is sealed again and saved" "$M39C" \
  'Once it is lifted, a fix made at step 41b is sealed again (step 40b), and what step 41b wrote (the fix, or the approval alone) is saved as its own commit on `work` (`git-operations.md`, Before any save): step 41c has run already, and it saves only a first build.'
says "R4-7: /resume-it, after a test fix: no deploy offered and the app not called good on a held build" \
  "$(step test-fix-cycle < "$RS" | part '^- Ask: "Everything' '^</step>' | flat)" \
  'or deploy?" While `.make-it-state.md` has a `Build held:` line, ask this in its place: "Those are fixed. Want to keep testing or work on something else?" The held problem is still open, so nothing here calls the app good or offers a deploy.'
DH="$(step report < "$DC" | part '^[*][*]A held build[.]' '^Procedures' | flat)"
says "R4-8: /deadcode-it: no line tells the user to run /ship-it on a held build, and what is said" "$DH" \
  'While `.make-it-state.md` has a `Build held:` line (`build-verify-security.md`, The Hold:' 'no line in this skill tells the user to run /ship-it.' \
  'Say in its place: "The cleanup waits on its own branch. Your app has a safety problem that is still open, so type /resume-it first: it starts with that."'
says "R4-9: /fix-it: on a held build the deploy line is replaced" "$(step report < "$FX" | part '^## Next steps:' '^$' | flat)" \
  'When you are ready to deploy: **/ship-it** [While `.make-it-state.md` has a `Build held:` line, say this in place of that last sentence: "Your app is still on hold. Type /resume-it: it checks that problem again." On a held build'
says "R4-10a: /try-it does not say Everything looks great on a held build" "$TH" '"Everything looks great!"'
says "R4-10b: that is the line /try-it has" "$(step fix-issues < "$T" | flat)" 'Tell user: "Everything looks great!"'
says "R4-11: The Hold: the Build held: line is the hold, in any session and skill, and is kept when the file is written again" "$HRUNS" \
  'The `Build held:` line is the hold: while it is in `.make-it-state.md` the hold stands, in a later session and in any skill, until Try again below lifts it.' \
  'A skill that writes the state file again keeps that line as it is.'

# 9. round 5: one check per edit
says "R5-1: /resume-it: the user's other work goes on after a Try again that ends without asking, too" "$RH" \
  "or when Try again ends without asking (after its closing line), the user's other work goes on in this session"
says "R5-2: /fix-it says the app is on hold, not its build (a send may be what was held), and not that the problem is still there: it may have just fixed it" \
  "$(step report < "$FX" | part '^## Next steps:' '^$' | flat)" \
  '"Your app is still on hold. Type /resume-it: it checks that problem again." On a held build'
says "R5-3: 39c: a plain yes at step 41b is saved too, not only a fix" "$M39C" \
  'and what step 41b wrote (the fix, or the approval alone) is saved as its own commit on `work`'
says "R5-4: /deadcode-it: on a held build the choice to drop the cleanup is still offered" "$DH" \
  'it starts with that." The choice to drop the cleanup is still offered, in the words it has.'
says "R5-5: /subagent-it: a held build finishes with /wrap-it only, and what is said" \
  "$(part '^6[.] [*][*]Finish[*][*]' '^## ' < "$SA" | flat)" \
  'Then ship-it / wrap-it. In an app whose `.make-it-state.md` has a `Build held:` line (`build-verify-security.md`, The Hold), it is /wrap-it only: never point to /ship-it there. Say "Your app has a safety problem that is still open. Type /resume-it: it starts with that."'
says "R5-6: /subagent-it's reference: a held build finishes with /wrap-it only" \
  "$(part '^5[.] [*][*]After `STATUS: DONE`' '^---' < "$SD" | flat)" \
  'via ship-it / wrap-it (an app whose `.make-it-state.md` has a `Build held:` line: /wrap-it only; `subagent-it.md`, step 6).'
says "R5-7: /retrofit-it, Stop here in a worktree: /ship-it is left out of the list on a held build" \
  "$(step retrofit < "$RF" | part '^upgrade so far is in [[]WORKTREE_DIR]' '^[[]nested: ' | flat)" \
  "/try-it, /wrap-it and /ship-it there too.' While that folder's \`.make-it-state.md\` has a \`Build held:\` line, the list ends \"/try-it and /wrap-it there too\": /ship-it is left out.]"
says "R5-8: /resume-it: when all tests pass on a held build, the app is not said to work as expected" \
  "$(step test-run < "$RS" | part '^If ALL PASS:' '^If SOME FAIL:' | flat)" \
  'If ALL PASS: [While `.make-it-state.md` has a `Build held:` line, the first line is only "All tests passed."] "All tests passed! Your app is working as expected.'
says "R5-9: /resume-it: the shareable checklist's Status is only Held on a held build" \
  "$(step readiness-check < "$RS" | grep -E '^> Status: ' || true)" \
  '| while `.make-it-state.md` has a `Build held:` line, only: Held -- a safety problem is still open]'

says "R5-10: the shared rule, A held build: its four rules, for every skill that loads the file" \
  "$(part '^## A held build$' '^## ' < "$AB" | flat)" \
  'leaves a `Build held:` line first under `## Current Status` in the app'"'"'s `.make-it-state.md` (`build-verify-security.md`, The Hold). While that line is there, in every skill and every session:' \
  '- never say the app is ready or built, and say no line that praises it;' \
  '- never offer, suggest or start a deploy, /ship-it or /argo-it;' \
  '- never take the line out or change its words: only The Hold writes, changes or lifts it;' \
  '- where the skill has its own words for a held build, say those; where it has none, say in place of the line that would have pointed to a deploy: "Your app has a safety problem that is still open. Type /resume-it: it starts with that."' \
  'This is the rule for every skill that loads this file, whether or not the skill names a held build itself: a line that tells or invites the user to ship, deploy or go live is not said on a held build, whichever skill it is in and however the line is spelled.'

# 10. round 6: one check per edit
says "R6-1: /retrofit-it: before the hold's question, the changed settings file and the upgrade's own folder are named" "$RE" \
  "ask its one question. Before the question, say the two things from Phase 7's message the person needs now, each where it applies:" \
  "[If .env was changed: 'Your settings file (.env) now has [the settings added or changed, by name, values hidden].']" \
  "[work in a worktree: 'The upgrade so far is in [WORKTREE_DIR], saved on the branch [BRANCH]. Your own folder ([APP_DIR]) still has your app as it was before the upgrade. When you come back, open [WORKTREE_DIR] and type /resume-it there.']"
says "R6-2a: /resume-it: the hold's message does not say saved while changes wait to be saved" "$RH" \
  "say the hold's message (when changes are waiting to be saved: leave out its \"Your work is saved\" sentence,"
says "R6-2b: /resume-it: lifted: the screens' approval for a web app whose screens are pending, then /try-it" "$RH" \
  "for a web app whose \`design.md\` says \`Screens as built: pending\`, the screens' approval (\`ui-gate.md\`, Part 2; sealed and saved as \`make-it.md\` step 39c says), then /try-it, which shows them what works."
says "R6-2c: /resume-it: lifted: the closing summary of the build or the upgrade is not said here" "$RH" \
  'The closing summary of the build or the upgrade was for the session that held it, and is not said here.'
says "R6-2d: /resume-it: lifted: the go-live hand-off that also waited is its own ship-handoff step, when they ask" "$RH" \
  "The go-live hand-off that also waited is this skill's own ship-handoff step, when they ask for it. While it stands:"
says "R6-3: /resume-it: no answer is treated as Stop for now: the user's other work goes on" "$RH" \
  'On Stop for now or no answer, or when Try again ends without asking'
says "R6-4: /resume-it's ship hand-off saves the changes before it says the hold's message" "$RSH" \
  "make sure all changes are committed (step 2 below), then say the hold's message (\`build-verify-security.md\`, The Hold) and stop here."
says "R6-5: /fix-it: on a held build, the line about a check that did not run says nothing of a deploy" \
  "$(step report < "$FX" | part '^## Next steps:' '^$' | flat)" \
  'did not run here, so check that before you deploy."]' \
  'On a held build the sentence about a check that did not run ends at "did not run here."]'
says "R6-6: the shared rule bans a line that tells or invites the user to deploy, not every line that mentions it" \
  "$(part '^## A held build$' '^## ' < "$AB" | flat)" \
  'a line that tells or invites the user to ship, deploy or go live is not said on a held build'
HSHUT="$(hold '^[*][*]The app is shut down[.]' '^[*][*]What waits' | flat)"
says "R6-8a: The Hold: a held app is not left running: it is stopped after the save and before the message, as /try-it does" "$HSHUT" \
  '**The app is shut down.** The build started the app for its checks, and a held app is not left running:' \
  'After the work is saved, or could not be saved, and before the message, stop it as /try-it does (`try-it.md`, If user asks to stop the app: `docker compose --profile dev down`, under the project name it was started with;' \
  'Nothing running means nothing is stopped.' '/try-it typed by hand starts it, and says how to stop it.'
says "R6-8b: never with -v: what is in its volumes is kept" "$HSHUT" 'never `-v`, so what is in its volumes is kept)'
says "R6-8c: Try again starts it when its live tests need it, and stops it again if the hold still stands" "$HSHUT" \
  'Try again starts it again when its live tests need it, and stops it again if the hold still stands.'
says "R6-8d: when the hold is lifted the app is started again, before what waited carries on" "$HSHUT" \
  'When the hold is lifted and the app is not running, start it again, as the build started it, before what waited carries on.'
says "R6-8e: a skill that only says the message again later (/resume-it) shuts nothing down" "$HSHUT" \
  'A skill that only says the message again later (/resume-it) shuts nothing down: an app running then is one the person started.'
says "R6-9: the hold's message says the app was shut down, only when it just was" "$HMSG" \
  "this is at the top of your to-do list. [If the app was just shut down: I've shut your app down for now.]\""
says "R6-10: /make-it's state file says the held app is shut down, not running" "$MST" \
  'in place of the two lines above: "App was shut down when the build was held; /try-it starts it. Build-verify is held:'
says "R6-11: 39c: the app is shut down after the save and before the hold's message" "$M39C" \
  "so the work is sealed and saved. Then shut the app down (The Hold, The app is shut down), say the hold's message"
says "R6-12: /retrofit-it, Part E: the app is shut down after the commit" "$RE" \
  '**Nested app**), and shut the app down (The Hold, The app is shut down). An earlier run'

# 11. round 7: one check per edit
says "R7-1a: The Hold: the app is shut down when the work could not be saved, too" "$HSHUT" \
  'After the work is saved, or could not be saved, and before the message, stop it'
says "R7-1b: The Hold: every start after the shut-down puts the practice sign-in's people back" "$HSHUT" \
  "Every start after this shut-down runs the app's seed script again once its services are healthy (\`scripts/seed-mock-services.sh\`, when and as \`try-it.md\`, Put the practice sign-in's people back, runs it): the practice sign-in keeps its users in memory and forgets them when it stops."
says "R7-3a: The Hold: a save that failed is said as such, nothing else says saved, and the message and the question still come" "$HASK" \
  "Where the save was tried and could not be done, the skill's own line for that is said in place of \"Your work is saved\", and nothing else says the work is saved: the app is still shut down, and this message and its question still come."
says "R7-3b: The Hold: with no save, Stop for now does not say saved either" "$HASK" \
  'In both cases Stop for now reads "Your files stay on this computer." where it has "Your work stays saved." Then ask, one select'
says "R7-4: 39c: a stop inside step 41c does not end a held run" "$M39C" \
  "ask its one question. A stop inside step 41c (the seal or the save could not be done) does not end a held run: its line is said in place of \"Your work is saved\", and the shut-down, the message and the question still follow. Step 40's message"
says "R7-8: /try-it: once the services are healthy and before it tests them, the practice sign-in's people are put back" \
  "$(step build-and-start < "$T" | part '^[*][*]3[.] Wait for health checks' '^[*][*]4[.] Verify all services' | flat)" \
  "**3b. Put the practice sign-in's people back:** when the project has \`scripts/seed-mock-services.sh\` and its compose file has the practice sign-in (the \`mock-oidc\` service), run \`bash scripts/seed-mock-services.sh\` now, only against this project's own services (make-it step 24: a seed script with a literal port is fixed first, check M02)." \
  'The practice sign-in keeps its users in memory, so it has none after any stop. If the script fails, diagnose and fix it before the tests below.'
lacks "R7-9: /make-it's state file no longer promises that a later session says the results from it" "$(flat < "$M")" 'a later session says it from here'
lacks "R7-10a: /resume-it no longer needs to know which skill held the build" "$(flat < "$RS")" 'in the skill that held it'
lacks "R7-10b: /resume-it no longer reads results from the state file" "$(flat < "$RS")" 'from the results in `[.]make-it-state[.]md`'
says "R7-11: /resume-it: while changes wait to be saved, neither the hold's message nor Stop for now says saved" "$RH" \
  "(when changes are waiting to be saved: leave out its \"Your work is saved\" sentence, and Stop for now reads \"Your files stay on this computer.\")"
# The Hold says /try-it "says how to stop it": it does
says "R7-Ta: /try-it tells the person how to stop the app" "$(step user-handoff < "$T" | flat)" "To shut down the app, just tell me 'stop the app'"
says "R7-Tb: and stops it when they ask, the practice services too" \
  "$(step explore-support < "$T" | part '^[*][*]If user asks to stop the app' '^[*][*]If user says' | flat)" \
  '**If user asks to stop the app:** - Tell user: "Shutting down your app. You can start it again anytime with /try-it."' \
  'docker compose --profile dev down'

# 12. round 8: one check per edit (R8-2 is R7-1b's new words)
says "R8-1: /try-it: the seed step runs only where there is a practice sign-in, and is skipped where there is none" \
  "$(step build-and-start < "$T" | part '^[*][*]3b[.] ' '^[*][*]4[.] Verify all services' | flat)" \
  "and its compose file has the practice sign-in (the \`mock-oidc\` service), run" \
  'An app with no practice sign-in skips this step.'
says "R8-3: The Hold: what the shut-down keeps and removes, said exactly" "$HSHUT" \
  'so what is in its volumes is kept). What a service keeps only inside its container is removed with it, so the message promises nothing about what was in the app.'
lacks "R8-4: the security pass no longer promises that nothing in the app is lost" "$(flat < "$B")" 'nothing in it is lost'
says "R8-5: /try-it does not say its \"Your app is built!\" greeting on a held build" "$TH" \
  'These are not said: "Your app is built! Let me fire it up so you can explore it." (the standalone greeting is said in its place)'
lacks "R8-6: the security pass: Stop for now promises no more than the message" "$(flat < "$B")" 'everything stays'
lacks "R8-8: /resume-it: Stop for now promises no more than the message" "$(flat < "$RS")" 'everything stays'
# the seed step relies on it: an app that is up is not started, or seeded, again
says "R8-T: /try-it skips its whole start when the app is already running" "$(step greet-and-start < "$T" | flat)" \
  'If containers are already running and healthy (typical after /make-it build-verify): - Skip the entire startup phase (Parts 2-4 below)'

# E10-S22, part B: /argo-it's send can leave the line too; a stop for a password in the code, or for hostile code, leaves none
says "R10-1: the shared rule, A held build: a build or a send that the security pass stopped leaves the line, no other stop" \
  "$(part '^## A held build$' '^## ' < "$AB" | flat)" \
  'A build, or a send, that the security pass stopped on a serious safety problem leaves a `Build held:` line first under `## Current Status`'

# 13. round 9: R9-1 is also R7-1b's new words; R9-2 is R2-11's and R6-10's
lacks "R9-1: The Hold does not point at /try-it's step by a number two steps have" "$(flat < "$B")" 'step 3b'

# nothing but a Critical holds
HLIST="$(hold 'Two things count:$' '^Nothing else holds' | units | grep -E '^ *([-*]|[0-9]+[.]) ' || true)"
check "R4-H1: The Hold's list of what holds: two entries, each a Critical, no other severity" \
  '[ "$(printf "%s\n" "$HLIST" | grep -c .)" = 2 ] && [ "$(printf "%s\n" "$HLIST" | grep -ci critical)" = 2 ] && ! printf "%s\n" "$HLIST" | gq -iwE "high|medium|low|info"'
lacks "R4-H2: Phase 5: a High that remains is only logged" "$(printf '%s\n' "$P5U" | grep -F -- '- **HIGH/MEDIUM remaining:**' || true)" 'hold|held|block|stop|hand-?off'
lacks "R4-H3: 6d: a High left unfixed never holds" "$(printf '%s\n' "$D6H" | sed 's/It does not block handoff, but//')" 'hold|held|block|stop|hand-?off'
# sents: one line per sentence, each with the bold label of its list item, so "It holds" keeps its subject
sents() {
  units | awk '{ lab = ""; if (match($0, /^[-*] [*][*][^*]*[*][*]/)) lab = substr($0, RSTART, RLENGTH) " "
    n = split($0, s, /[.] /); for (i = 1; i <= n; i++) print (i > 1 ? lab : "") s[i] }'
}
# The two sentences that say a High does not hold are cut out first; hostile code (X09) stops hand-off by its own rule.
SAID="$(sents < "$B" | sed -e 's/It does not block handoff, but//' -e 's/Nothing else holds hand-off: not a High finding//')"
OFF='(holds?|held|holding|blocks?|blocked|stops?|stopped) (the )?hand-?off'
OTHERS="$({ printf '%s\n' "$SAID" | grep -iE "$OFF" | grep -viE 'critical|`hostile-code[.]md`' || true
  printf '%s\n' "$SAID" | grep -iwE 'high|medium|low|info|needs.validation|left-out|go-live' | grep -iE "(^|[^a-z])(holds|held|blocks|blocked|stops)([^a-z]|\$)|$OFF" || true; })"
check "R4-H4: no sentence in the security pass says anything but a Critical holds hand-off" \
  '[ -n "$SAID" ] && { [ -z "$OTHERS" ] || { printf "%s\n" "$OTHERS" | sed "s/^/  found: /"; false; }; }'

# the list check: it reads every command file, so a new place that offers a deploy cannot be missed by a reader.
# word<TAB>file<TAB>why the file may name the word and not the Build held: line. An entry its file no longer needs fails.
IFS= read -r -d '' EXCEPT <<'EXC_EOF' || true
/ship-it	nemo-it.md	its one line says the skill is separate from /ship-it; it only scans and reports, and offers no deploy
.make-it-state.md	clear-it.md	it only reads the state file, to write handoff.md; it never writes it and offers no deploy
.make-it-state.md	restate-it.md	it only adds one "Intent:" line to the state file; it does not write the file again and offers no deploy
EXC_EOF
# /ship-it is also seen without its slash, as a skill to run ("ship-it / wrap-it"), but not in a file name (ship-it-guide.md)
SHIP='/ship-it|ship-it([^A-Za-z0-9.-]|[.]([^A-Za-z0-9]|$)|$)'
naming() { if [ "$1" = /ship-it ]; then grep -rlE -- "$SHIP" "$CMDS"; else grep -rlF -- "$1" "$CMDS"; fi; }
# bare WORD: the command files that name WORD and not the Build held: line; excepted WORD: the files listed for it
bare() { { naming "$1" || true; } | while IFS= read -r f; do grep -qF 'Build held:' "$f" || echo "${f#"$CMDS"/}"; done | sort; }
excepted() { printf '%s' "$EXCEPT" | W="$1" awk -F'\t' '$1 == ENVIRON["W"] { print $2 }' | sort; }
none() { [ -z "$2" ] || { printf '%s\n' "$2" | sed "s|^|  $1: |"; false; }; }
unlisted() { comm -23 <(bare "$1") <(excepted "$1"); }
stale() { comm -13 <(bare "$1") <(excepted "$1"); }
check "R4-L1: every command file that names /ship-it names the Build held: line, or is a listed exception" \
  'none "names /ship-it and no hold" "$(unlisted /ship-it)"'
check "R4-L2: every command file that names .make-it-state.md names the Build held: line, or is a listed exception" \
  'none "names .make-it-state.md and no hold" "$(unlisted .make-it-state.md)"'
check "R4-L3: every exception is still needed: its file is there, names the word, and names no hold" \
  'none "exception no longer needed" "$(stale /ship-it; stale .make-it-state.md)"'
check "R4-L4: every exception is for one of the two words and gives its reason" \
  'none "bad entry" "$(printf "%s" "$EXCEPT" | awk -F"\t" "NF != 3 || (\$1 != \"/ship-it\" && \$1 != \".make-it-state.md\") || length(\$3) < 20")"'
SKILLSAID='Then ship-it.
Then ship-it /
ship-it
Finish: ship-it / wrap-it.
hand it over (ship-it), or `ship-it`
Type /ship-it.'
FILESAID='Generate .ship-it.yml from app-context
Reference ship-it-guide.md for this phase.
see `ship-it.md`, step 2
06-ship-it.md'
check "R5-L1: the list check sees ship-it as a skill to run, with or without its slash, and not in a file name" \
  '[ "$(printf "%s\n" "$SKILLSAID" | grep -cE -- "$SHIP")" = 6 ] && [ "$(printf "%s\n" "$FILESAID" | grep -cE -- "$SHIP")" = 0 ]'
# the load check: a skill that names ship-it, in either spelling, loads the shared rule (a mention of the file is no load).
# file<TAB>why it may name ship-it and not load the rule. None today.
NOLOAD=''
LOADS='^@~/[.]claude/make-it/references/approval-block[.]md$'
unloaded() { { naming /ship-it || true; } | while IFS= read -r f; do grep -qE "$LOADS" "$f" || echo "${f#"$CMDS"/}"; done | sort; }
noload() { printf '%s' "$NOLOAD" | cut -f1 | sort; }
check "R5-L2: every command file that names ship-it loads approval-block.md, or is a listed exception" \
  'none "names ship-it and does not load approval-block.md" "$(comm -23 <(unloaded) <(noload))"'
check "R5-L3: every exception to the load check is still needed and gives its reason" \
  'none "bad or unneeded exception" "$(comm -13 <(unloaded) <(noload); printf "%s" "$NOLOAD" | awk -F"\t" "NF != 2 || length(\$2) < 20")"'
# two skills deploy without naming ship-it, so the load check above does not see them: they are named here
DEPLOYERS='resolve-it.md argo-it.md'
check "R6-L1: the skills that deploy without naming ship-it load approval-block.md too" \
  'none "deploys and does not load approval-block.md" "$(for f in $DEPLOYERS; do grep -qE "$LOADS" "$CMDS/$f" || echo "$f"; done)"'
NEWCMD=$CMDS/a-new-skill.md; NEMO=$CMDS/nemo-it.md; CLR=$CMDS/clear-it.md   # used by the controls only

# the controls: name<TAB>file<TAB>old<TAB>new (\n is a new line); each must turn red a check with the id its name starts with
# old "(new file)" makes the file, holding new; old "(file gone)" deletes it
IFS= read -r -d '' CTRLS <<'CTRL_EOF' || true
C1: Do NOT block handoff is back	B	- **CRITICAL remaining:** it holds hand-off (The Hold, below).	- **CRITICAL remaining:** Do NOT block handoff -- the app is still structurally sound.
C1: the opposite said somewhere else in the file	B	### Fix Order (least risky first)	A Critical finding that remains does not block handoff.\n\n### Fix Order (least risky first)
C2: the summary line turned round	B	- Only blocks handoff if CRITICAL findings remain unfixed after all cycles	- Never blocks handoff, whatever findings remain after all cycles
C3: a CRITICAL that remains is only logged	B	**CRITICAL remaining:** it holds hand-off (The Hold, below). Log	**CRITICAL remaining:** Log
C4: a finding Phase 3 only logs holds hand-off	B	not a High finding, not a finding Phase 3 only logs and never fixes	not a High finding, but a finding Phase 3 only logs and never fixes does
C4: AI safety wiring named in a sixth place	B	Nothing else holds hand-off: not	Nothing else holds hand-off (AI safety wiring least of all): not
C5: Critical joined back to High	B	- **Confirmed High, not fixed:**	- **Confirmed Critical or High, not fixed:**
C5: a confirmed Critical is only told	B	tried. It holds hand-off (The Hold, below), unless that rule names it as one that never does.	tried. Tell the user in one plain line.
C5: every confirmed Critical holds (the old end is back)	B	tried. It holds hand-off (The Hold, below), unless that rule names it as one that never does. Such a one is not hidden either. One whose fix is a setting outside the code is told in one plain line: "One serious safety problem I found is not one I can fix: [what someone could do, in one line]. Its fix is a setting outside your app's code: [what to change, and who can]. It is at the top of your to-do list." One in a left-out item or on the go-live record keeps the rules `resume-it.md` has for a finding there (security-scanner-remediation, step 1): its words, and no TODO.md line where that rule gives none.	tried. It holds hand-off (The Hold, below).
C5: one whose fix is outside the code is not told	B	One whose fix is a setting outside the code is told in one plain line: "One serious safety problem I found is not one I can fix: [what someone could do, in one line]. Its fix is a setting outside your app's code: [what to change, and who can]. It is at the top of your to-do list." One in a left-out	One in a left-out
C5: one on the go-live record gets a to-do line	B	and no TODO.md line where that rule gives none.	and a TODO.md line.
C5: a High is no longer told	B	Tell the user in one plain line: "One	The user is told nothing: "One
C6: The Hold's heading gone	B	## The Hold: A Critical Finding Is Still Open	
C6: a scanner Critical no longer counts	B	- a CRITICAL scanner finding still there after the three cycles (Phase 5);	
C6: a deep-audit Critical no longer counts	B	- a confirmed Critical deep-audit finding that 6c was meant to fix and that is still not fixed,\n  whatever the reason (6d).	
C6: one whose fix had to stop before its two tries does not hold (the old words are back)	B	that 6c was meant to fix and that is still not fixed,\n  whatever the reason (6d).	left unfixed after its two tries (6c).
C6: one whose fix worked and was then taken out does not hold (a list of ways is back)	B	that 6c was meant to fix and that is still not fixed,\n  whatever the reason (6d).	that 6c leaves unfixed, whether after its two tries or\n  because its fix had to stop before them (6d).
C6: a High is dropped from what never holds	B	Nothing else holds hand-off: not a High finding, not	Nothing else holds hand-off: not
C6: what Phase 3 only logs is dropped from what never holds	B	(its item 4), not a `needs_validation` lead	not a `needs_validation` lead
C7: the work is not sealed or saved	B	and the first save still run. In	and the first save wait too. In
C7: Next Steps offers /ship-it	B	it starts with the held problem", and does not	it starts with the held problem", and then does
C8: the waiting things run anyway	B	None of them runs while the hold stands.	They run after the message.
C8: /try-it no longer waits	B	for approval, /try-it, and the hand-off to /ship-it.	for approval, and the hand-off to /ship-it.
C8: /ship-it no longer waits	B	for approval, /try-it, and the hand-off to /ship-it.	for approval, and /try-it.
C9: the message calls the app ready	B	Your work is saved, and this is at the top	Your app is ready. Your work is saved, and this is at the top
C9: the message calls the app built	B	"I've stopped before showing you your app. I found	"I've stopped before showing you your app. Your app is built! I found
C9: the rule against ready or built is gone	B	It never calls the app ready or built. Where	It never calls the finding small. Where
C10: a third answer, Show me anyway	B	- **Stop for now** -- "Your work	- **Show me anyway** -- "I open the app as it is."\n- **Stop for now** -- "Your work
C10: Stop for now is gone	B	- **Stop for now** -- "Your work	  "Your work
C12: no answer lifts the hold	B	**Stop for now, or no answer.** The hold stands, and nothing that waits runs.	**Stop for now, or no answer.** The hold is lifted, and what waits runs.
C12: a dismissed ask is a pick	B	A dismissed ask is	A dismissed ask counts as Stop for now, and is
C13: a held build is no longer picked up first	B	a build that was held is picked up before anything else, and	a build that was held is offered with the other work, and
C13: a held build may go to /ship-it	B	before anything else, and is not handed to	before anything else, and may be handed to
C13: before a ship it does not hold either	B	TODO.md. It holds when the pass runs again before a ship (	TODO.md. It does not hold when the pass runs again before a ship (
C13: not built yet is back	B	TODO.md. It holds when the pass runs again before a ship (	TODO.md: holding /resume-it's hand-off to /ship-it for it is not built yet (
C13: every one holds, whatever the rule names (the old end is back)	B	It holds when the pass runs again before a ship (Before a Ship, below), unless the rule above names it as one that never does: that one is told and listed as 6d has it.	It holds when the pass runs again before a ship (Before a Ship, below).
C13: how one that never holds is told is not said (the old end is back)	B	names it as one that never does: that one is told and listed as 6d has it.	names it as one that never does.
C14: the user sees the app, held or not	B	- The working app (via /try-it) -- or, while a Critical finding is still open, the hold's message in its place	- The working app (via /try-it)
C15: step 39c gone	M	39c. **A Critical finding still open holds hand-off.** When	When
C15: step 39c moved below Part D's heading	M	39c. **A Critical finding still open	**PART D: Declare success and hand off**\n\n39c. **A Critical finding still open
C15: Never say it is built or ready is gone	M	only a first build.\nNever say the app is	only a first build.\nYou may say the app is
C15: the steps are called silent again	M	41c, so the work is sealed and saved.	41c, silently, so the work is sealed and saved.
C15: /try-it (step 42) no longer waits	M	step 41b, step 42 and Phase 4 wait	step 41b and Phase 4 wait
C15: Part D's guard is gone	M	While a hold stands (step 39c), only steps 40b, 41 and 41c of this part run.	
C15: the state file does not say it is held	M	[Only while a hold stands (step 39c), as the first line: "Build held:	[Only while a hold stands (step 39c), as the first line: "Build done:
C16: Part E's guard is gone	RF	While a hold stands (`build-verify-security.md`, The Hold: a Critical finding still open, or a\n`Build held:` line an earlier run left in `.make-it-state.md`), this part	Always: this part
C16: /try-it no longer waits	RF	/resume-it there.'] /try-it and Phase 7 wait\nuntil	/resume-it there.'] Phase 7 waits\nuntil
C16: called silent again	RF	write\n`app-context.json`, and commit	write\n`app-context.json`, silently, and commit
C16: Never say it is complete or ready is gone	RF	Never say the upgrade is complete	Then say the upgrade is complete
C17: a held build does not come first	RS	This step runs for it first: say	This step can wait for it: say
C17: the question is not asked again	RS	and ask its one question again, and on Try again do as that section says.	and go on with the work the user asked for.
R2-7a: /try-it starts with the hold still standing	RS	When the hold is lifted,\ncarry on with what waited	Whatever the answer,\ncarry on with what waited
R2-7b: /resume-it may suggest /ship-it on a held build	RS	ready, never suggest deploying or /ship-it, and do	ready, and do
R2-13: a deploy is suggested on a held build	RS	| No deployment yet, and no `Build held:` line in `.make-it-state.md` |	| No deployment yet |
R2-14: /wrap-it's closing list may offer /ship-it	W	[while `.make-it-state.md` has a `Build held:` line: item 1 is the held problem, in that line's words, and no item offers /ship-it]\n	
C17: a second 'fixed' line is back	RS	carry on with what waited, because they have not seen	carry on with what waited, and tell the user "The safety problem that held your app is\nfixed.", because they have not seen
C17: on Stop for now the user's other work waits too	RS	(after its closing\nline), the user's other work goes on in	(after its closing\nline), the user's other work waits too in
C17: the app may be called ready	RS	While it stands:\nnever call the app ready, never	While it stands:\nnever
C17: the /ship-it handoff starts anyway	RS	and do not start the /ship-it\nhandoff. On Stop	and start the /ship-it\nhandoff when asked. On Stop
C17: ship-handoff hands a held build over	RS	A held build is never handed to /ship-it: while	A held build may be handed to /ship-it: while
C18: the problem is not said first	T	Say that line's problem first, in plain words;	Say that line's problem if they ask;
C18: the app may be called ready	T	never call the app ready or verified;	call the app ready;
C18: it points to /ship-it	T	and leave /ship-it out of everything this skill says or writes in this run, its	and name /ship-it as the next step, its
C18: only the first line leaves /ship-it out	T	out of everything this skill says or writes in this run, its report and its	out of the first line only, not its report and its
C19: V15 lets a Critical through	BS2	and a CRITICAL one the cycles could not fix held hand-off	and a CRITICAL one the cycles could not fix is listed first
C19: V17 lets a Critical through	BS2	a High in one plain line, a Critical by the hold, which kept the app from being shown as ready	in one plain line
C19: V17 fails one the rule leaves out (the old end is back)	BS2	The Hold), or is a Critical that The Hold's rule leaves out, listed and told as 6d there has it;	The Hold);
C19: V17 still wants a to-do line for one the rule leaves out	BS2	The Hold), or is a Critical that The Hold's rule leaves out, listed and told as 6d there has it;	The Hold), or, for one that rule leaves out, as 6d has it;
C20: CLAUDE.md, the first sentence gone	CL	; a Critical finding it cannot fix holds hand-off, so the app is not shown as ready.	.
C20: CLAUDE.md, the second sentence gone	CL	A Critical finding still open holds hand-off: the app is not shown as ready until it is fixed.	
C21: the pinned copy without The Hold	PINNED	## The Hold: A Critical Finding Is Still Open	
R2-1a: asking again is no longer meant	B	Asking this again is meant, after	Do not ask this again after
R2-1b: the same-stop-twice line is said	B	twice is\nnot said for it.	twice is\nsaid first.
C11: the hold is lifted with one still open	B	- Something still holds: the hold stands, and	- Something still holds: the hold is lifted, and
C11: the live tests do not run again	B	and re-run the Part B live tests (in	and go on (in
C11: a fix that changes the app is not told	B	For each fix that changed how the app behaves, one plain line:	Log each fix:
R2-2a: only the held finding is looked at	B	Run this file's security pass again on the code as it is now, the way a build runs\nit, with	Look at the held finding again, with
R2-2b: it has rules of its own	B	The run has no rules of its own here:	The run has its own rules here:
R2-2c: the user is told before the save	B	**Before the user is told anything:**	Then tell the user.\n\n**Before anything else:**
R2-2d: no scan after the fix	B	scan, fix, rebuild, scan again, up to three cycles.	fix and rebuild.
R2-2e: the behaviour-changing fix is made for any finding	B	for a CRITICAL scanner finding that can hold (the rule above), its	for any scanner finding, its
R2-2f: not by its strategy's procedure	B	by its strategy's own procedure. The pick	in whatever way works. The pick
R2-2C: a major upgrade is never made	B	`fix-strategies.md`; a major upgrade of\n  a library too, when that is the finding's only fix)	`fix-strategies.md`; never a major upgrade)
R3-1: the button says nothing about changing the app	B	This time I may change how part of\n  your app behaves to fix it; I'll	I'll
R3-1b: the button promises a different way again	B	"I run my safety checks and fixes again. This	"I run my safety checks and fixes again, a different way. This
R3-2: a major upgrade is never made, not at the hold either	B	, except the one a held Critical finding needs as its only fix, made when the user picks Try again at the hold (The Hold, Try again)	
R3-2: a major upgrade is made without the pick	B	as its only fix, made when the user picks Try again at the hold	as its only fix, made in any cycle
R2-2g: the silent cycles make such a fix too	B	the silent cycles never make such a fix.	the silent cycles make such a fix too.
R2-2h: a failed fix is left in	B	One that fails its\n  strategy's Verification is taken out again, as	One that fails its\n  strategy's Verification is left in, unlike
R2-2i: the user's own change is not audited	B	6b by its own scope rule, so code the user had changed since is audited\n  again.	6b is skipped.
R2-2j: a held deep-audit finding gets no attempt	B	Still confirmed, it goes through\n  6c again:	Still confirmed, it is left\n  as it is:
R2-2D: a held deep-audit finding is dropped unless found again	B	stays confirmed unless an audit since the build was held\n	is dropped unless this run finds it again\n
R2-2J: /resume-it's own audit does not count	B	(this run's, or the one /resume-it ran first)	(this run's only)
R2-2E: a skipped audit clears it	B	when none did, the finding is still confirmed.	when none did, the finding is gone.
R2-2K: a test that passes ends it with no re-check	B	the fresh\n  re-check is still run (Strategy 13, step 5)	the fresh\n  re-check is skipped
R2-2L: a flaw that is no longer there is marked MANUAL	B	and the finding is gone, not MANUAL.	and the finding is MANUAL.
R2-2k: the user's own change is not tested	B	(a fix in this run, or the\n  user's own change)	(a fix in this run)
R2-2l: /retrofit-it skips its preservation checks	B	its Part D preservation checks too)	the same)
R2-2m: a failing live test is only noted	B	One that fails is fixed as in any build (	One that fails is noted in TODO.md (
R2-2n: a fix that breaks the app is kept	B	is taken out again, and its finding stays open.	is kept, and its finding is gone.
R2-2F: any failing live test keeps the hold	B	A live test that fails for any other reason\n  changes nothing about the hold.	The hold is not lifted while one fails.
R2-2G: one whose check could not run is never made again (the old words are back)	B	 One taken out only because its check could not run has not failed: it is made again, and checked.	
R2-2G: one whose check could not run is ruled out in words	B	could not run has not failed: it is made again, and checked.	could not run is not made again.
R2-2G: a failed fix is made again the same way	B	is not made the same way again: another way its\nstrategy has, or no attempt.	is made again.
R2-2o: the user's choice is made for them	B	a fix that needs a choice only the user can make,\nand a finding	a finding
R2-2p: the user is not told what it needs	B	and who can\ndo it, goes in the message below.	is\nwritten in the internal report.
R2-2q: the hold rule is not applied	B	is applied to what this run leaves.**	is not looked at again.**
R2-2r: gone on the word of the one who fixed it	B	is gone only when its scan ran and no longer reports it;	is gone when its fix is in place;
R2-2H: gone without the fresh re-check	B	(Strategy 13's test, the full suite and its fresh re-check all pass)	(Strategy 13's test passes)
R2-2H: a 6c fix no longer counts	B	gone only when 6c fixed it in this run\n	gone only when the next audit says so\n
R2-2M: gone on its own test alone	B	before any fix and the fresh re-check found no other way in, or	before any fix, or
R2-2I: gone when no audit looked at it	B	or when an audit since the build\nwas held looked at it again and no longer confirms it.	or when no audit names it.
R2-2s: NOT RUN clears a finding	B	that is NOT RUN\nleaves its finding open.	that is NOT RUN\nfound nothing.
R2-2t: a new Critical does not hold	B	the first time holds like any other.	the first time goes to TODO.md.
R2-2u: saved only when the hold is lifted	B	**Before the user is told anything:** bring	**Before the user is told anything, when the hold is lifted:** bring
R2-2u: not sealed again	B	up to date (below),\nseal again, and save	up to date (below),\nand save
R2-2v: saved with the save checks off	B	Before any save: never with the\nsave checks off	Before any save: with the\nsave checks off if they fail
R2-2w: called saved when it was not	B	"couldn't save" line in\nplace of "Your work is saved"	"couldn't save" line in\nthe internal report
R2-2x: the Build held: line stays after the hold is lifted	B	the `Build held:` line comes out, and so	the `Build held:` line stays, but out
R2-2x: the lines that stood in for others stay	B	and so does every line that stood in\n  place of another while the hold stood.	and nothing else changes.
R2-2y: the to-do line stays open	B	Each fixed finding's TODO.md line moves out of the open\n  ones.	Each fixed finding's TODO.md line stays.
R2-2z: the line keeps naming what was fixed	B	and the `Build held:` line names what is open now.	and the `Build held:` line stays as it was.
R2-2A: it asks again with nothing kept	B	Ask again only when\n  this run kept a fix or reported something new.	Ask again.
R2-2B: the first step of the five is back	B	**Then the rule at the top	Check each held finding again, with the check that found it.\n\n**Then the rule at the top
R2-2B: the last rule of the five is back	B	**Then the rule at the top	Only step 1's check makes a finding fixed.\n\n**Then the rule at the top
R2-3: /argo-it may send a held build	B	a build that was held is not sent: it stops at its first step	a build that was held is sent with a warning
R2-4a: /resume-it drops the keep line	RS	[the `Build held:` line -- if the file has one now, keep it exactly as it is, as the first line here; only `build-verify-security.md`, The Hold, changes it or takes it out]\n	
R2-4a: /resume-it drops the Build held: line	RS	keep it exactly as it is, as the first line here; only	drop it; only
R2-4b: /resume-it may take the line out itself	RS	; only `build-verify-security.md`, The Hold, changes it or takes it out]	; take it out when the session went well]
R2-5: /resume-it, Next Steps offers /ship-it on a held build	RS	[while the file has a `Build held:` line: "- Run /resume-it: it starts with the held problem" first, and no line offers /ship-it]\n	
R2-6: the trigger line no longer names a held build	RS	**Triggered when: a build that was held (a `Build held:` line in `.make-it-state.md`), security	**Triggered when: security
R2-8a: /wrap-it drops the keep line	W	[the `Build held:` line -- if the file has one now, keep it exactly as it is, as the first line here; only `build-verify-security.md`, The Hold, changes it or takes it out]\n	
R2-8a: /wrap-it drops the Build held: line	W	keep it exactly as it is, as the first line here; only	drop it; only
R2-8b: /wrap-it may take the line out itself	W	; only `build-verify-security.md`, The Hold, changes it or takes it out]	; take it out when the session went well]
R2-9: /wrap-it, Next Steps offers /ship-it on a held build	W	[while the file has a `Build held:` line: "- Run /resume-it: it starts with the held problem" first, and no line offers /ship-it]\n	
R2-10a: /try-it says everything looks good on a held build	T	"everything looks good!", "Everything looks great!"	"Everything looks great!"
R2-10a: /try-it says most things are working great	T	"Most things are working great." and "Your app	and "Your app
R2-10f: the general rule is gone	T	In this run no line praises the app as a whole. These	These
R2-10a: /try-it says Everything passed on a held build	T	"**Everything passed!**",\n"Most	"Most
R2-10b: the line /try-it has is reworded, so the ban misses it	T	your app is up and running and everything looks good!	your app is up and running and all is well!
R2-10c: the problem is not said again	T	what passed, then the problem again.	what passed.
R2-10d: the Status line does not say held	T	The report's Status line starts "Held: a serious safety problem is still open -- ".	The report's Status line reads as always.
R2-10e: /try-it takes the line out	T	the `Build held:` line stays exactly as it is, first	the `Build held:` line comes out from its place
R2-11: the state file says Build-verify passed under the hold	M	Build-verify is held: login	Build-verify passed: login
R2-12a: the paragraph comes after step 1	A	**A build that was held.** If	**1. Read docker-compose.yml first.**\n\n**A build that was held.** If
R2-12b: /argo-it goes on with a held build	A	so it stops here: nothing is generated, saved or sent.	so it says so and goes on.
R2-12c: it says the app was sent	A	I haven't sent anything. Your app is held:	I've sent your app. It is held:
R2-12c: it says a build was held, when a send may have been	A	Your app is held: [that line's problem].	Your app's build was held: [that line's problem].
R2-12d: it asks whether to send anyway	A	it starts with this." Ask nothing.	it starts with this." Then ask: "Send it anyway?"
R4-1: asked again after every Try again	B	after a Try again that kept a fix or reported something new, and each	after a Try again, and each
R4-2a: a fixed finding is not named, its to-do line stays	B	A\n  finding this run did fix has its TODO.md line moved out of the open ones, and is named as fixed\n  in one line. Say	Say
R4-2b: nothing is said of a check that could not run	B	, or that its check could not run here and why.	.
R4-2c: it does not ask, and no next step is said	B	When not asking, end with: "I have nothing new\n  to try right now.	When not asking, say nothing more. ("Nothing new\n  to try right now.
R4-3: a nested app is told its work is saved	B	say "Your files are on this computer" in\nplace of "Your work is saved".	say "Your work is saved" all the same.
R4-4: Try again commits a nested app into the repo around it	B	A nested app gets no commit, and	A nested app gets its commit too, and
R4-5a: an earlier run's hold does not hold this run	RF	a Critical finding still open, or a\n`Build held:` line an earlier run left in `.make-it-state.md`), this	a Critical finding still open), this
R4-5b: /retrofit-it says saved with no save	RF	, and commit what is not committed yet on `work`, as each upgrade step is\ncommitted (	 (
R4-5b: /retrofit-it commits a nested app	RF	(a nested app gets no commit: the	(a nested app too: the
R4-5c: a second /retrofit-it run drops the line	RF	line is never dropped when	line is dropped when
R4-6: a screen fix after the hold is lifted is not saved	M	is sealed again (step 40b), and what step 41b wrote (the fix, or the\napproval alone) is saved as its own commit on `work`\n	is left for step 41c to save\n
R4-7: /resume-it offers a deploy after a test fix	RS	line, ask this in its place: "Those are fixed.\n  Want to keep testing or work on something else?"	line, ask this in its place: "Those are fixed.\n  Want to keep testing, or deploy?"
R4-8: /deadcode-it may say /ship-it on a held build	DC	no line in this skill tells the\nuser to run /ship-it. Say in its place:	a line in this skill may tell the\nuser to run /ship-it. Say too:
R4-9: /fix-it says it beside the deploy line, not in its place	FX	line, say this in place of that last sentence:	line, say this after that last sentence:
R4-10a: Everything looks great may be said on a held build	T	"Everything looks great!", "**Everything	"**Everything
R4-10b: the line is reworded, so the ban misses it	T	Tell user: "Everything looks great!"	Tell user: "All of it looks great!"
R4-11: the line no longer is the hold	B	The `Build held:` line is the hold: while it is in `.make-it-state.md` the hold\nstands, in a later session and in any skill, until Try again below lifts it. A	A
R4-11: the hold ends with the session	B	in a later session and in any skill, until	in this session only, until
R4-11: a skill may leave the line out	B	the state file again keeps that line as it is.	the state file again may leave that line out.
R4-H1: a High added to the list of what holds	B	that 6c was meant to fix and that is still not fixed,\n  whatever the reason (6d).	that 6c was meant to fix and that is still not fixed,\n  whatever the reason (6d);\n- a confirmed High deep-audit finding that 6c was meant to fix and that is still not fixed,\n  whatever the reason (6d).
R4-H1: a High joined to a Critical in that list	B	- a CRITICAL scanner finding still	- a CRITICAL or HIGH scanner finding still
R4-H2: Phase 5 says a High holds	B	- **HIGH/MEDIUM remaining:** Log	- **HIGH/MEDIUM remaining:** a HIGH one holds hand-off too. Log
R4-H3: 6d says a High holds	B	  It does not block handoff, but it is not hidden either. Tell	  It does not block handoff, but it is not hidden either. It holds hand-off (The Hold, below). Tell
R4-H4: 6d says a High holds, seen by its label	B	  It does not block handoff, but it is not hidden either. Tell	  It does not block handoff, but it is not hidden either. It holds hand-off (The Hold, below). Tell
R4-H4: a High holds, said somewhere else in the file	B	### Fix Order (least risky first)	A High finding that remains holds the build too.\n\n### Fix Order (least risky first)
R4-H4: any open finding blocks, said somewhere else	B	### Fix Order (least risky first)	Any finding that remains blocks handoff.\n\n### Fix Order (least risky first)
R4-L1: a new skill tells the user to run /ship-it, no hold named	NEWCMD	(new file)	Your change is in. Type /ship-it to deploy it.
R4-L2: a new skill writes the state file, no hold named	NEWCMD	(new file)	Write `.make-it-state.md` again with what was done.
R4-L1: R4-8's paragraph taken out of /deadcode-it	DC	**A held build.** While `.make-it-state.md` has a `Build held:` line (`build-verify-security.md`,\nThe Hold: a safety problem the build could not fix is still open), no line in this skill tells the\nuser to run /ship-it. Say in its place: "The cleanup waits on its own branch. Your app has a\nsafety problem that is still open, so type /resume-it first: it starts with that." The choice to\ndrop the cleanup is still offered, in the words it has.\n\n	
R4-L1: R4-9's bracket taken out of /fix-it	FX	[While `.make-it-state.md` has a `Build held:` line, say this in place of that last sentence:\n"Your app is still on hold. Type /resume-it: it checks that problem again." On a held\nbuild the sentence about a check that did not run ends at "did not run here."]\n	
R4-L1: a file excepted for the state file only now offers /ship-it	CLR	<step name="gather">	<step name="gather">\n\nThen tell the user to run /ship-it.
R4-L3: an excepted file has gained the hold line	NEMO	COMPLETELY SEPARATE from /make-it and /ship-it.	COMPLETELY SEPARATE from /make-it and /ship-it. A `Build held:` line is left alone.
R4-L3: an excepted file is gone	NEMO	(file gone)	
R5-1: after a Try again that changes nothing the other work is left unanswered	RS	On Stop for now or no answer, or when Try again ends without asking (after its closing\nline), the	On Stop for now or no answer, the
R5-2: /fix-it says the build is on hold, when a send may have been	FX	"Your app is still on hold.	"Your app's build is still on hold.
R5-2: /fix-it says the problem is still there	FX	"Your app is still on hold. Type /resume-it: it checks that problem again."	"Your app still has a safety problem the build could not fix. Type /resume-it: it starts with\nthat."
R5-3: an approval alone is not saved	M	(the fix, or the\napproval alone) is saved	(the fix only,\nnot an approval) is saved
R5-4: the choice to drop the cleanup goes too	DC	The choice to\ndrop the cleanup is still offered, in the words it has.	The choice to\ndrop the cleanup is not offered.
R5-5: /subagent-it sends a held build to /ship-it	SA	it is /wrap-it only: never point to /ship-it there. Say	it is /wrap-it first, then /ship-it. Say
R4-L1: R5-5's lines taken out of /subagent-it, ship-it left without its slash	SA	   In an app whose `.make-it-state.md` has a `Build held:` line (`build-verify-security.md`, The\n   Hold), it is /wrap-it only: never point to /ship-it there. Say "Your app has a safety problem\n   that is still open. Type /resume-it: it starts with that."\n	
R5-6: the reference sends a held build to /ship-it	SD	line: /wrap-it only; `subagent-it.md`	line: /wrap-it, then /ship-it; `subagent-it.md`
R5-7: /ship-it stays in the list on a held build	RF	the list ends "/try-it and /wrap-it there too":\n/ship-it is left out.]	the list stays\nas it is.]
R5-8: a held app is said to work as expected	RS	line, the first line is only "All tests passed."]	line, the first line stays as it is.]
R5-9: the checklist says Production Ready on a held build	RS	line, only: Held -- a safety problem is still open]	line, Production Ready all the same]
R4-L1: a new skill says ship-it without its slash, no hold named	NEWCMD	(new file)	Then ship-it.
R5-10: the app may be called ready	AB	- never say the app is ready or built, and say no line that praises it;	- the app may be called ready or built;
R5-10: a deploy may be offered	AB	- never offer, suggest or start a deploy, /ship-it or /argo-it;	- a deploy, /ship-it or /argo-it may be offered with a warning;
R5-10: a skill may take the line out	AB	- never take the line out or change its words: only The Hold writes, changes or lifts it;	- take the line out when the session went well;
R5-10: the fallback words are gone	AB	; where it has none, say in place\n  of the line that would have pointed to a deploy: "Your app has a safety problem that is still\n  open. Type /resume-it: it starts with that."	.
R5-10: only skills that name a held build keep the rule	AB	every skill that loads this file, whether or not the skill names a held\nbuild itself:	a skill that names a held\nbuild itself:
R5-L2: a new skill names /ship-it and the hold, and does not load the rule	NEWCMD	(new file)	Type /ship-it. While the state file has a `Build held:` line, do not (`approval-block.md`).
R5-L2: /subagent-it no longer loads the rule	SA	@~/.claude/make-it/references/approval-block.md\n	
R6-1: the upgrade's own folder is not named	RF	[work in a worktree: 'The upgrade so far is in [WORKTREE_DIR], saved on the branch\n[BRANCH]. Your own folder ([APP_DIR]) still has your app as it was before the upgrade. When you\ncome back, open [WORKTREE_DIR] and type /resume-it there.'] 	
R6-1: the person is sent back to their own folder	RF	come back, open [WORKTREE_DIR] and type	come back, open [APP_DIR] and type
R6-1: the changed settings file is not named	RF	[If .env was\nchanged: 'Your settings file (.env) now has [the settings added or changed, by name, values\nhidden].'] 	
R6-1: both wait with Phase 7	RF	Before the question, say\nthe two things from Phase 7's message the person needs now, each	Once the hold is lifted, say\nthe two things from Phase 7's message the person needs, each
R6-2a: saved is said while changes wait	RS	(when changes are waiting to be saved: leave out its "Your work is saved" sentence, and	(its "Your work is saved" sentence too, whatever is waiting to be saved, and
R6-2b: the screens' approval is dropped	RS	for a web app whose\n`design.md` says `Screens as built: pending`, the screens' approval (`ui-gate.md`, Part 2;\nsealed and saved as `make-it.md` step 39c says), then /try-it, which	/try-it, which
R6-2b: /try-it is dropped	RS	step 39c says), then /try-it, which shows them what works.	step 39c says).
R6-2c: the closing summary is said here	RS	was for the session that held it, and is not said\nhere.	waited too, and is said\nhere.
R6-2d: the go-live hand-off starts by itself after a lift	RS	waited is this skill's own ship-handoff step, when they ask\nfor it.	waited starts\nnext.
R6-3: no answer is left out	RS	On Stop for now or no answer, or when	On Stop for now, or when
R6-4: the hold's message is said with changes not saved	RS	line, make\nsure all changes are committed (step 2 below), then say the hold's message	line, say\nthe hold's message
R6-5: check that before you deploy is said on a held build	FX	ends at "did not run here."]	is said in full.]
R6-6: every line that points to a deploy is banned again	AB	a line that tells or invites the user to ship, deploy or go live is not said on a\nheld build	a line that points to ship-it, to a deploy or to going live is not said on a\nheld build
R6-8a: the app is left running	B	and a held app is not left\nrunning:	and a held app is left\nrunning:
R6-8a: the whole paragraph is gone	B	**The app is shut down.** The build started	The build started
R6-8b: it is stopped with -v	B	never `-v`, so what is in its volumes is kept)	with `-v`, so nothing is left behind)
R6-8c: Try again leaves it running while the hold still stands	B	, and stops it again if\nthe hold still stands.	, and leaves it running.
R6-8d: it is not started again after a lift	B	When the hold is lifted and the app is not running, start it again, as\nthe build started it, before what waited carries on. 	
R6-8e: /resume-it shuts the app down too	B	(/resume-it) shuts nothing down: an app running\nthen is one the person started.	(/resume-it) shuts the app down too.
R6-9: the shut-down is said when nothing was shut down	B	[If the app was just shut down:	[If the app was running:
R6-9: the message does not say it	B	 [If the app was just shut down:\nI've shut your app down for now.]	
R6-10: the state file says the held app is running	M	App was shut down when the build was held; /try-it starts it.	App is running locally with all services healthy.
R6-11: 39c does not shut the app down	M	Then shut the app down (The Hold, The app is shut down), say	Then say
R6-12: Part E does not shut the app down	RF	, and shut the app down\n(The Hold, The app is shut down). An	. An
R6-L1: /resolve-it no longer loads the rule	RV	@~/.claude/make-it/references/approval-block.md\n	
R6-L1: /argo-it no longer loads the rule	A	@~/.claude/make-it/references/approval-block.md\n	
R7-1a: a save that failed leaves the app running	B	After the work is saved, or could not be saved, and before	After the work is saved and before
R7-1b: nobody puts the practice sign-in's people back	B	Every start after this shut-down runs the\napp's seed script again once its services are healthy (`scripts/seed-mock-services.sh`, when\nand as `try-it.md`, Put the practice sign-in's people back, runs it): the practice sign-in\nkeeps its users in\nmemory and forgets them when it stops. 	
R7-3a: a save that failed ends the run with no message	B	the app is still shut down, and this message and its question still come.	the run ends there.
R7-3b: Stop for now says saved when nothing was	B	In both cases Stop for\nnow reads "Your files stay on this computer." where it has "Your work stays saved." Then	Then
R7-4: a stop inside step 41c ends the held run	M	does not end a held run: its line is said in place of "Your work is saved", and the\nshut-down, the message and the question still follow.	ends a held run too.
R7-8: /try-it does not put the people back	T	run `bash scripts/seed-mock-services.sh` now, only	leave it alone: it was run by the build, only
R7-8: they are put back only after the services are tested	T	**3b. Put the practice	**4. Verify all services are responding:**\n\n**3b. Put the practice
R7-9: the promise is back in the state file	M	[Any issues that could not be fixed during build-verify]	[Any issues that could not be fixed during build-verify]\n[While a hold stands, the results too: step 40's message waits, and\na later session says it from here]
R7-10a: the holding skill's own steps are back	RS	carry on with what waited, because	carry on with what waited in the skill that\nheld it, because
R7-10b: the results are read from the state file again	RS	then /try-it, which shows	then step 40's message (from the results in\n`.make-it-state.md`), then /try-it, which shows
R7-11: the saved sentence is said anyway	RS	(when changes are waiting to be saved: leave out its "Your work is saved" sentence, and	(when changes are waiting to be saved: say its "Your work is saved" sentence all the same, and
R7-11: Stop for now says saved while changes wait	RS	sentence, and Stop\nfor now reads "Your files stay on this computer.")	sentence; Stop\nfor now keeps "Your work stays saved.")
R7-Ta: /try-it no longer says how to stop the app	T	just tell me 'stop the app'	close the window
R7-Tb: the stop leaves the practice services up	T	anytime with /try-it."\n- ```bash\n  docker compose --profile dev down	anytime with /try-it."\n- ```bash\n  docker compose down
R8-1: the seed step runs with no practice sign-in	T	 and its compose file has the practice sign-in (the `mock-oidc`\nservice), run	, run
R8-1: nothing says to skip it	T	 An app with no practice sign-in skips this step.	
R8-3: all of the app's data is said to be kept again	B	so what is in its volumes is kept)	so its data is kept)
R8-4: the promise is back in the message	B	I've shut your app down for now.]	I've shut your app down for now, and nothing in it is lost.]
R8-5: the greeting may be said on a held build	T	"Your app is built! Let me fire it up so you can explore it." (the standalone greeting is said\nin its place), "everything	"everything
R8-6: the button says everything stays again	B	- **Stop for now** -- "Your work stays saved.	- **Stop for now** -- "Everything stays saved.
R8-8: /resume-it says everything stays again	RS	for now reads "Your files stay on this computer.")	for now reads "Everything stays on this computer.")
R8-T: a running app is started again	T	- Skip the entire startup phase (Parts 2-4 below)	- Run the startup phase again anyway (Parts 2-4 below)
R10-1: only a build is said to leave the line (the old words are back)	AB	A build, or a send, that the security pass stopped on a serious safety problem leaves a	A build that stopped on a safety problem it could not fix leaves a
R10-1: any stop is said to leave the line	AB	that the security pass stopped on a serious	that stopped on a serious
R9-1: the step is named by its number again	B	and as `try-it.md`, Put the practice sign-in's people back, runs it)	and as `try-it.md` step 3b runs it)
CTRL_EOF

# 14. controls (this repo only)
if [ -z "${1:-}" ]; then
  # opp FILE OLD NEW ID: with OLD turned into NEW in a copy, a check with that id must go red (OLD as written, else
  # however it is wrapped)
  opp() {
    local d="$TMPD/m" out; rm -rf "$d"; mkdir -p "$d"
    tar -cf - $FILES | tar -xf - -C "$d"
    case "$2" in
      "(new file)") printf '%s\n' "$3" > "$d/$1" ;;
      "(file gone)") rm "$d/$1" ;;
      *) O="$2" N="$3" perl -0pi -e '($o, $n) = ($ENV{O}, $ENV{N}); s/\\n/\n/g for ($o, $n); s/\Q$o\E/$n/ or do { $o = join "\\s+", map quotemeta, split " ", $o; s/$o/$n/ }' "$d/$1"
         ! cmp -s "$1" "$d/$1" || { echo "  control did not change $1: $2"; return 1; } ;;
    esac
    if out="$(bash "$SELF" "$d" < /dev/null 2>&1)"; then echo "  control passed (should fail): $2 -> $3"; return 1; fi
    printf '%s\n' "$out" | gq -F "FAIL $4:" || { echo "  control failed, but not at $4: $2"; return 1; }
  }
  check "(control) an unchanged copy passes" \
    'd="$TMPD/same"; mkdir -p "$d"; tar -cf - $FILES | tar -xf - -C "$d"; bash "$SELF" "$d" < /dev/null > /dev/null 2>&1'
  n=0; caught=0; missed=""
  while IFS='	' read -r name f old new; do
    [ -n "$name" ] || continue
    n=$((n+1))
    if opp "${!f}" "$old" "$new" "${name%%:*}"; then caught=$((caught+1)); else missed="$missed
  missed: $name"; fi
  done <<< "$CTRLS"
  check "(control) every one of the $n opposites fails this script at its own check ($caught caught)" '[ "$caught" = "$n" ] || { printf "%s\n" "$missed"; false; }'
fi

check "the whole run wrote nothing to stderr (a bad regex or an undefined helper fails here, not silently)" \
  '[ ! -s "$ERRF" ] || { sed "s/^/  stderr: /" "$ERRF"; false; }'

[ "$fail" = 0 ] && echo "ALL PASSED" || { echo "SOME FAILED"; exit 1; }
