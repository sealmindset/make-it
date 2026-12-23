#!/usr/bin/env bash
# E02-S126: a Critical finding the build was meant to fix, and could not, holds hand-off (owner, 2026-12-23).
# Contract these checks pin (C1 to C21):
#   - build-verify-security.md says it once and never the opposite: a Critical still open holds hand-off; a High one
#     does not, and is told in one plain line. "The Hold" section says what counts, what still runs (the work is sealed
#     and saved), what waits (the success message, the screens, /try-it, /ship-it), what is said, and its one ask with
#     two answers, Try again and Stop for now. No answer is not a pick: the hold stands.
#   - /make-it and /retrofit-it stop there; /resume-it picks a held build up first and never hands it to /ship-it;
#     /try-it says the problem first and never calls the app ready.
#   - Round 2 (R2-1 to R2-12): Try again scans first, counts a finding fixed only when a check that ran says so, and is
#     saved; /resume-it and /wrap-it keep the Build held: line when they rewrite the state file; /argo-it stops at its
#     first step on a held build; /try-it never says everything looks good on one.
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
BS=.claude/make-it/references/build-standards.md; BS2=.claude/make-it/references/build-standards-2.md   # two files, read as one
CL=CLAUDE.md
FILES="$B $PINNED $M $RF $RS $T $W $A $BS $BS2 $CL"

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
says "C5: 6d: a confirmed Critical left unfixed holds hand-off, with its to-do entry" "$D6C" \
  '**Confirmed Critical, not fixed:** TODO.md, top of "## Security Improvements", with what was tried.' 'It holds hand-off (The Hold'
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
  'a confirmed Critical deep-audit finding left unfixed after its two tries'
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
says "C10: Try again, with its sentence" "$HASK" \
  '- **Try again** -- "I make one more attempt, a different way. It may change how part of your app behaves; I'"'"'ll tell you exactly what."'
says "C10: Stop for now, with its sentence" "$HASK" \
  '- **Stop for now** -- "Everything stays saved. When you come back, type /resume-it: it starts with this."'
says "R2-1a: asking it again is meant, after a Try again and on each return" "$HASK" \
  'Asking this again is meant, after a Try again and each time the user comes back.'
says "R2-1b: the same-stop-twice line is not said for it" "$HASK" 'The line `approval-block.md` has for the same stop coming up twice is not said for it.'
says "C11: one more attempt, by a way not tried before" "$HTRY" 'by a way not tried before'
says "C11: a scanner finding by its strategy; the pick is the say-so for SEMI-AUTO" "$HTRY" \
  'a scanner finding' '`fix-strategies.md`' "The pick is the user's say-so for a" 'SEMI-AUTO'
says "C11: a deep-audit finding by Strategy 13" "$HTRY" 'a deep-audit finding' 'Strategy 13'
says "C11: the live tests run again" "$HTRY" 're-run the Part B live tests'
says "C11: the user is told what now behaves differently" "$HTRY" 'For each fix that changed how the app behaves,' \
  'one plain line: "[who] could [what]; now [what happens instead]."'
says "C11: all fixed: the hold is lifted, and what waited goes on" "$HTRY" 'Every held finding fixed: the hold is lifted.' 'carry on with everything that waited'
says "C11: one still open: the hold stands" "$HTRY" 'One still open: the hold stands'
# Try again, step by step: a phrase counts only in its own step
trystep() { hold '^[*][*]Try again[.]' '^[*][*]Stop for now' | part "$1" "$2" | flat; }
T1="$(trystep '^1[.] ' '^2[.] ')"; T2="$(trystep '^2[.] ' '^3[.] ')"; T3="$(trystep '^3[.] ' '^4[.] ')"
T4="$(trystep '^4[.] ' '^5[.] ')"; T5="$(trystep '^5[.] ' '^Only step 1')"; T6="$(trystep '^Only step 1' '^Then tell')"; T7="$(trystep '^Then tell' '^NOTHING$')"
check "R2-2r: Try again runs in five steps, in this order, and the user is told after them" \
  '[[ "$HTRY" == "**Try again.** In this order: 1. **Check each held finding again"*"2. **One more attempt"*"3. **No attempt**"*"4. **If any code changed"*"5. **Whatever the result"*"Only step 1"*"Then tell the user."* ]] && [ "$(hold "^[*][*]Try again[.]" "^[*][*]Stop for now" | grep -cE "^[0-9]+[.] ")" = 5 ]'
says "R2-2a: step 1 checks each held finding again, with the check that found it" "$T1" \
  '1. **Check each held finding again, with the check that found it.**' 'A scanner finding: the scan, as in Phase 4'
says "R2-2n: step 1: Phase 1a's pattern scan counts, and recheck is used when it can be" "$T1" \
  "(Phase 1a's pattern scan included; \`recheck\` prints \`GONE\` when the earlier findings are still there to compare)"
says "R2-2o: step 1: a deep-audit finding needs its regression test and the fresh re-check" "$T1" "A deep-audit finding: Strategy 13's regression test and its fresh re-check"
says "R2-2s: step 1: the test is written again if it was taken out" "$T1" '(the test is written again if it was taken out with a failed fix)'
says "R2-2m: step 1: one no longer reported is fixed" "$T1" 'One that is no longer reported is fixed: the user had it changed, or its library now has a fixed release.'
says "R2-2p: step 1: a deep-audit finding whose test already passes is fixed, not MANUAL" "$T1" \
  'A deep-audit finding whose test passes before any fix, with the re-check finding no other way in, is fixed here, not marked MANUAL.'
says "R2-2t: step 2: every finding still open gets one more attempt, a deep-audit one too" "$T2" \
  '2. **One more attempt at each one still open, by a way not tried before:** its strategy in `fix-strategies.md` for a scanner finding, Strategy 13 as in 6c for a deep-audit finding.'
says "R2-2u: step 2: the pick is the say-so for a fix that changes how the app behaves" "$T2" \
  "The pick is the user's say-so for a fix that changes how the app behaves (SEMI-AUTO), which the silent cycles never make."
says "R2-2b: step 3: no attempt, for its three reasons" "$T3" '3. **No attempt** where no way is left that was not tried,' \
  'where the fix needs a choice only the user can make,' 'or where there is no fix yet (a library with no fixed release).'
says "R2-2v: step 3: the user is told what it needs and who can do it" "$T3" 'What it needs, and who can do it, goes in the message below.'
lacks "R2-2w: step 3 does not name the MANUAL class as a reason" "$T3" 'MANUAL'
says "R2-2x: step 4 runs when any code changed, the user's own change too" "$T4" \
  "4. **If any code changed since the live tests last ran** (an attempt here, or the user's own change):"
says "R2-2y: step 4: rebuild, step 1's check again, the live tests" "$T4" \
  "rebuild as in Phase 3, run step 1's check again for each finding an attempt was made on, and re-run the Part B live tests"
says "R2-2c: step 4: in /retrofit-it the preservation checks run again too" "$T4" '(in /retrofit-it, its Part D preservation checks too)'
says "R2-2f: step 5: whatever the result, before the user is told: files up to date, sealed again, saved as one commit" "$T5" \
  '5. **Whatever the result, before the user is told anything:** bring `.make-it-state.md` and TODO.md up to date (below), seal again, and save what is not saved yet as one commit on the branch the project is on' \
  '(a Strategy 13 fix already has its own commit;'
says "R2-2g: step 5: never saved with the save checks off" "$T5" 'Before any save: never with the save checks off'
says "R2-2h: step 5: a save that failed is not called saved" "$T5" "If it cannot be saved, say that file's \"couldn't save\" line in place of \"Your work is saved\""
says "R2-2d: only step 1's check makes a finding fixed" "$T6" "Only step 1's check makes a finding fixed: it ran, and it no longer reports the finding."
says "R2-2e: a check that did not run, or a scanner that is NOT RUN, leaves it open" "$T6" 'A check that did not run, or a scanner that is NOT RUN, leaves its finding open.'
says "R2-2i: lifted: the state file as with no hold: the line out, and every line that stood in for another" "$T7" \
  '`.make-it-state.md` goes back to what the skill writes with no hold: the `Build held:` line comes out, and so does every line that stood in place of another while the hold stood.'
says "R2-2q: lifted: the to-do line moved, and the user told" "$T7" "Each finding's TODO.md line moves out of the open ones." 'Say "That safety problem is fixed."'
says "R2-2j: one still open: the line names what is open now, and the message is said again" "$T7" \
  'the `Build held:` line names what is open now. Say the message again, with the new attempt for each one, or what it needs and who can do it'
says "R2-2k: it asks again only when an attempt was made" "$T7" 'Ask again only when this Try again made an attempt'
lacks "R2-2l: the old wording is gone" "$HTRY" 'password that has to be changed where it is used|with the new attempt in it, and ask again|only when a check that ran says so|go back to what the skill writes with no hold|a finding whose fix is MANUAL there|After an attempt: rebuild, scan again'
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
says "C13: holding /resume-it's own hand-off for it is said to be not built yet" "$HRES" \
  "holding /resume-it's hand-off to /ship-it for it is not built yet (\`auto-scan.md\`, Before a merge or ship)"

# 3. the rest of build-verify-security.md agrees
says "C14: Key differences: silent, with the hold as the one exception" "$INTRO" \
  'no tool installation requests (one exception: the hold, when a Critical finding is still open)'
says "C14: Fix Rules: the fix picked at the hold is an exception" "$RULES" 'Never change application logic' 'and a fix the user picks at the hold (The Hold, Try again)'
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
says "C15: 39c: then the hold's message and its one question" "$M39C" "Then say the hold's message and ask its one question"
says "C15: 39c: what waits" "$M39C" "Step 40's message, step 41b, step 42 and Phase 4 wait until the hold is lifted"
says "C15: 39c: never built or ready while it stands" "$M39C" 'Never say the app is built or ready while it stands.'
says "C15: Part D opens with the guard" "$MD" \
  '**PART D: Declare success and hand off** While a hold stands (step 39c), only steps 40b, 41 and 41c of this part run.'
says "C15: the state template: the Build held: line comes first" "$MST" \
  '## Current Status [Only while a hold stands (step 39c), as the first line: "Build held: [N] serious safety problem(s) still open -- [each: what someone could do, in one line]. The app has not been shown as ready."] Intent:'
says "C15: the state template: Next Steps is the /resume-it line alone" "$MST" \
  '## Next Steps [While a hold stands (step 39c), this one line and no other: "- Run /resume-it: it starts with the held problem"]'
says "R2-11: the state template: held wording in place of Build-verify passed" "$MST" \
  'Build-verify passed' 'and logout all verified. [While a hold stands (step 39c), in place of the two lines above: "App is running locally with all services healthy. Build-verify is held:' \
  'and a serious safety problem is still open (the first line)."]'

# 5. /retrofit-it
RK="$(part '^[*][*]Security hardening [(]silent, automatic' '^[*][*]PART D' < "$RF" | flat)"
RE="$(part '^[*][*]PART E: Declare success' '^[*][*]Save project state' < "$RF" | flat)"
says "C16: step 7 points at the hold" "$RK" '6d says to tell them, unless its hold applies (Part E)'
says "C16: Part E opens with the guard and names The Hold" "$RE" \
  '**PART E: Declare success and hand off** While a hold stands (`build-verify-security.md`, The Hold: a Critical finding still open), this part runs only this far:'
says "C16: Part E: what still runs" "$RE" "save the project state, with the hold's \`Build held:\` line first under \`## Current Status\`, and write \`app-context.json\`."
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
  "say the hold's message and ask its one question again, and on Try again do as that section says"
says "R2-6: the step's trigger line names a held build" "$(step security-scanner-remediation < "$RS" | grep -F '**Triggered when:' || true)" \
  '**Triggered when: a build that was held (a `Build held:` line in `.make-it-state.md`), security scanner findings, or'
says "R2-7a: when the hold is lifted, what waited here is /try-it, and it starts" "$RH" 'When the hold is lifted, what waited here is /try-it: start it'
lacks "C17: /resume-it has no second 'fixed' line of its own: The Hold says it once" "$(flat < "$RS")" 'The safety problem that held your app is fixed'
says "C17: while the hold stands: never ready, no /ship-it handoff" "$RH" 'While it stands: never call the app ready' 'and do not start the /ship-it handoff.'
says "R2-7b: while the hold stands: never suggest deploying or /ship-it" "$RH" 'never call the app ready, never suggest deploying or /ship-it, and do not start'
says "R2-13: the suggestions table offers a deploy only with no Build held: line" "$(step greet-and-suggest < "$RS" | grep -F 'Ready to deploy?' || true)" \
  '| No deployment yet, and no `Build held:` line in `.make-it-state.md` |'
says "C17: on Stop for now the user's other work goes on, and why" "$RH" "On Stop for now the user's other work goes on in this session" \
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
  'These are not said: "everything looks good!", "**Everything passed!**", "Most things are working great." and "Your app is working just how you wanted it."'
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
  "\"I haven't sent anything. Your app's build was held: [that line's problem]. Run /resume-it: it starts with this.\""
says "R2-12d: it asks nothing" "$AH" 'Ask nothing.'

# 7. the standards, CLAUDE.md, the pinned copy
says "C19: V15: a Critical the cycles could not fix held hand-off" "$(cat "$BS" "$BS2" | grep -E '^\*\*V15\*\* ' || true)" \
  'a CRITICAL one the cycles could not fix held hand-off (`build-verify-security.md`, The Hold)'
says "C19: V17: a High in one plain line, a Critical by the hold" "$(cat "$BS" "$BS2" | grep -E '^\*\*V17\*\* ' || true)" \
  'a High in one plain line, a Critical by the hold, which kept the app from being shown as ready (`build-verify-security.md`, The Hold)'
says "C20: CLAUDE.md: security inside every build" "$(grep -E '^- Security is found and fixed inside every build' "$CL" || true)" \
  'a Critical finding it cannot fix holds hand-off, so the app is not shown as ready'
says "C20: CLAUDE.md: Build Quality, Security Hardening" "$(grep -E '^4[.] [*][*]Security Hardening[*][*]' "$CL" || true)" \
  'A Critical finding still open holds hand-off: the app is not shown as ready until it is fixed.'
says "C21: the pinned copy holds The Hold and its Build held: line" \
  "$(part '^## The Hold: A Critical Finding Is Still Open$' '^## ' < "$PINNED" | flat)" \
  '`Build held: [N] serious safety problem(s) still open -- [each: what someone could do, in one line]. The app has not been shown as ready.`'

# the controls: name<TAB>file<TAB>old<TAB>new (\n is a new line); each must turn red a check with the id its name starts with
IFS= read -r -d '' CTRLS <<'CTRL_EOF' || true
C1: Do NOT block handoff is back	B	- **CRITICAL remaining:** it holds hand-off (The Hold, below).	- **CRITICAL remaining:** Do NOT block handoff -- the app is still structurally sound.
C1: the opposite said somewhere else in the file	B	### Fix Order (least risky first)	A Critical finding that remains does not block handoff.\n\n### Fix Order (least risky first)
C2: the summary line turned round	B	- Only blocks handoff if CRITICAL findings remain unfixed after all cycles	- Never blocks handoff, whatever findings remain after all cycles
C3: a CRITICAL that remains is only logged	B	**CRITICAL remaining:** it holds hand-off (The Hold, below). Log	**CRITICAL remaining:** Log
C4: a finding Phase 3 only logs holds hand-off	B	not a High finding, not a finding Phase 3 only logs and never fixes	not a High finding, but a finding Phase 3 only logs and never fixes does
C4: AI safety wiring named in a sixth place	B	Nothing else holds hand-off: not	Nothing else holds hand-off (AI safety wiring least of all): not
C5: Critical joined back to High	B	- **Confirmed High, not fixed:**	- **Confirmed Critical or High, not fixed:**
C5: a confirmed Critical is only told	B	  tried. It holds hand-off (The Hold, below).	  tried. Tell the user in one plain line.
C5: a High is no longer told	B	Tell the user in one plain line: "One	The user is told nothing: "One
C6: The Hold's heading gone	B	## The Hold: A Critical Finding Is Still Open	
C6: a scanner Critical no longer counts	B	- a CRITICAL scanner finding still there after the three cycles (Phase 5);	
C6: a deep-audit Critical no longer counts	B	- a confirmed Critical deep-audit finding left unfixed after its two tries (6c).	
C6: a High is dropped from what never holds	B	Nothing else holds hand-off: not a High finding, not	Nothing else holds hand-off: not
C6: what Phase 3 only logs is dropped from what never holds	B	(its item 4), not a `needs_validation` lead	not a `needs_validation` lead
C7: the work is not sealed or saved	B	and the first save still run. In	and the first save wait too. In
C7: Next Steps offers /ship-it	B	it starts with the held problem", and does not	it starts with the held problem", and then does
C8: the waiting things run anyway	B	None of them runs while the hold stands.	They run after the message.
C8: /try-it no longer waits	B	for approval, /try-it, and the hand-off to /ship-it.	for approval, and the hand-off to /ship-it.
C8: /ship-it no longer waits	B	for approval, /try-it, and the hand-off to /ship-it.	for approval, and /try-it.
C9: the message calls the app ready	B	Your work is saved, and this is at the top	Your app is ready. Your work is saved, and this is at the top
C9: the message calls the app built	B	"I've stopped before showing you your app. I found	"I've stopped before showing you your app. Your app is built! I found
C9: the rule against ready or built is gone	B	It never calls the app ready or built. Then ask	It never calls the finding small. Then ask
C10: a third answer, Show me anyway	B	- **Stop for now** -- "Everything	- **Show me anyway** -- "I open the app as it is."\n- **Stop for now** -- "Everything
C10: Stop for now is gone	B	- **Stop for now** -- "Everything	  "Everything
C11: the hold is lifted with one still open	B	- One still open: the hold stands, and	- One still open: the hold is lifted, and
C12: no answer lifts the hold	B	**Stop for now, or no answer.** The hold stands, and nothing that waits runs.	**Stop for now, or no answer.** The hold is lifted, and what waits runs.
C12: a dismissed ask is a pick	B	A dismissed ask is	A dismissed ask counts as Stop for now, and is
C13: a held build is no longer picked up first	B	a build that was held is picked up before anything else, and	a build that was held is offered with the other work, and
C13: a held build may go to /ship-it	B	before anything else, and is not handed to	before anything else, and may be handed to
C13: /resume-it's own hand-off is said to be held already	B	for it is not built yet (	for it is done there (
C14: the user sees the app, held or not	B	- The working app (via /try-it) -- or, while a Critical finding is still open, the hold's message in its place	- The working app (via /try-it)
C15: step 39c gone	M	39c. **A Critical finding still open holds hand-off.** When	When
C15: step 39c moved below Part D's heading	M	39c. **A Critical finding still open	**PART D: Declare success and hand off**\n\n39c. **A Critical finding still open
C15: Never say it is built or ready is gone	M	wait until the hold is lifted. Never say the app is	wait until the hold is lifted. You may say the app is
C15: the steps are called silent again	M	41c, so the work is sealed and saved.	41c, silently, so the work is sealed and saved.
C15: /try-it (step 42) no longer waits	M	step 41b, step 42 and Phase 4 wait	step 41b and Phase 4 wait
C15: Part D's guard is gone	M	While a hold stands (step 39c), only steps 40b, 41 and 41c of this part run.	
C15: the state file does not say it is held	M	[Only while a hold stands (step 39c), as the first line: "Build held:	[Only while a hold stands (step 39c), as the first line: "Build done:
C16: Part E's guard is gone	RF	While a hold stands (`build-verify-security.md`, The Hold: a Critical finding still open), this part	Always: this part
C16: /try-it no longer waits	RF	question. /try-it and Phase 7 wait until	question. Phase 7 waits until
C16: called silent again	RF	and write `app-context.json`. Then say	and write `app-context.json`, silently. Then say
C16: Never say it is complete or ready is gone	RF	Never say the upgrade is complete	Then say the upgrade is complete
C17: a held build does not come first	RS	This step runs for it first: say	This step can wait for it: say
C17: the question is not asked again	RS	and ask its one question again, and on Try again do as that section says.	and go on with the work the user asked for.
R2-7a: /try-it starts with the hold still standing	RS	When the hold is lifted,\nwhat waited here is /try-it	Whatever the answer,\nwhat waited here is /try-it
R2-7b: /resume-it may suggest /ship-it on a held build	RS	ready, never suggest deploying or /ship-it, and do	ready, and do
R2-13: a deploy is suggested on a held build	RS	| No deployment yet, and no `Build held:` line in `.make-it-state.md` |	| No deployment yet |
R2-14: /wrap-it's closing list may offer /ship-it	W	[while `.make-it-state.md` has a `Build held:` line: item 1 is the held problem, in that line's words, and no item offers /ship-it]\n	
C17: a second 'fixed' line is back	RS	start it, because they have not seen	tell the user "The safety problem that held your app is\nfixed.", and start it, because they have not seen
C17: on Stop for now the user's other work waits too	RS	On Stop for now the user's other work goes on in	On Stop for now the user's other work waits too in
C17: the app may be called ready	RS	While it stands:\nnever call the app ready, never	While it stands:\nnever
C17: the /ship-it handoff starts anyway	RS	and do not start the /ship-it\nhandoff. On Stop	and start the /ship-it\nhandoff when asked. On Stop
C17: ship-handoff hands a held build over	RS	A held build is never handed to /ship-it: while	A held build may be handed to /ship-it: while
C18: the problem is not said first	T	Say that line's problem first, in plain words;	Say that line's problem if they ask;
C18: the app may be called ready	T	never call the app ready or verified;	call the app ready;
C18: it points to /ship-it	T	and leave /ship-it out of everything this skill says or writes in this run, its	and name /ship-it as the next step, its
C18: only the first line leaves /ship-it out	T	out of everything this skill says or writes in this run, its report and its	out of the first line only, not its report and its
C19: V15 lets a Critical through	BS2	and a CRITICAL one the cycles could not fix held hand-off	and a CRITICAL one the cycles could not fix is listed first
C19: V17 lets a Critical through	BS2	a High in one plain line, a Critical by the hold, which kept the app from being shown as ready	in one plain line
C20: CLAUDE.md, the first sentence gone	CL	; a Critical finding it cannot fix holds hand-off, so the app is not shown as ready.	.
C20: CLAUDE.md, the second sentence gone	CL	A Critical finding still open holds hand-off: the app is not shown as ready until it is fixed.	
C21: the pinned copy without The Hold	PINNED	## The Hold: A Critical Finding Is Still Open	
R2-1a: asking again is no longer meant	B	Asking this again is meant, after	Do not ask this again after
R2-1b: the same-stop-twice line is said	B	twice is not said for it.	twice is said first.
C11: the live tests do not run again	B	and re-run the Part B live tests (in	and go on (in
C11: a fix that changes the app is not told	B	For each fix that changed how the app behaves, one plain line:	Log each fix:
R2-2r: the attempt comes before the check	B	1. **Check each held finding again	1. **Try each held finding again
R2-2r: a sixth step	B	Only step 1's check makes	6. **Show the app.**\n\nOnly step 1's check makes
R2-2a: step 1 goes by what was found last time	B	with the check that found it.**	from the notes of last time.**
R2-2n: a pattern scan finding has no check that can clear it	B	(Phase 1a's pattern scan included; `recheck` prints	(`recheck` alone: it prints
R2-2o: no fresh re-check for a deep-audit finding	B	Strategy 13's regression test and\n   its fresh re-check	Strategy 13's regression test
R2-2s: a test that was taken out is not written again	B	(the test is written again if it was taken out with a failed fix)	(skipped if the test was taken out with a failed fix)
R2-2m: one no longer reported is tried again anyway	B	is no longer reported is fixed: the user	is no longer reported is tried again too: the user
R2-2p: a test that already passes makes it MANUAL	B	is fixed here, not marked MANUAL.	is marked MANUAL.
R2-2t: a deep-audit finding gets no attempt	B	for a scanner finding, Strategy 13 as in 6c for a deep-audit finding.	for a scanner finding, none for a deep-audit finding.
R2-2u: a fix that changes the app is made without the user's say-so	B	The\n   pick is the user's say-so for a fix that changes how the app behaves (SEMI-AUTO), which the\n   silent cycles never make.	A SEMI-AUTO fix needs no say-so.
R2-2b: a fix with no way left is tried again	B	3. **No attempt** where no way is left that was not tried, where	3. **No attempt** where
R2-2b: a finding with no fix yet is tried	B	where there is no fix yet (a library with no fixed release).	where it is late.
R2-2v: the user is not told what it needs	B	and who can do it, goes in the message below.	is written in the internal report.
R2-2w: the MANUAL class is a reason again	B	3. **No attempt** where no way	3. **No attempt** where the fix is MANUAL, where no way
R2-2x: the user's own change is not tested	B	(an attempt here, or the user's own\n   change)	(an attempt here)
R2-2y: the finding is not checked again after its attempt	B	run step 1's check again for each finding an attempt was made\n   on, and	and
R2-2c: /retrofit-it skips its preservation checks	B	(in /retrofit-it, its Part D preservation checks too)	(in /retrofit-it too)
R2-2f: saved only when the hold is lifted	B	5. **Whatever the result, before	5. **Whatever the result, when every one is fixed and before
R2-2f: not sealed again	B	up to date (below), seal again, and save	up to date (below), and save
R2-2g: saved with the save checks off	B	Before any save: never with the save checks off	Before any save: with the save checks off if they fail
R2-2h: called saved when it was not	B	"couldn't save" line in place of "Your work is saved"	"couldn't save" line in the internal report
R2-2d: fixed on the word of the one who fixed it	B	Only step 1's check makes a finding fixed: it ran, and it no longer reports the finding.	Only step 1's check or a fix that looks right makes a finding fixed.
R2-2e: a check that did not run counts as fixed	B	A check\nthat did not run, or a scanner that is NOT RUN, leaves its finding open.	A check\nthat did not run counts as passed.
R2-2e: a scanner that is NOT RUN clears it	B	or a scanner that is NOT RUN, leaves its finding open.	leaves its finding open; a scanner that is NOT RUN found nothing.
R2-2i: the Build held: line stays after the hold is lifted	B	the `Build held:` line comes out, and so	the `Build held:` line stays, but out
R2-2i: the lines that stood in for others stay	B	and so does every line that stood in\n  place of another while the hold stood.	and nothing else changes.
R2-2q: the to-do line stays open	B	Each finding's TODO.md line moves out of the open ones.	Each finding's TODO.md line stays.
R2-2j: the line keeps naming what was fixed	B	and the `Build held:` line names what is open now.	and the `Build held:` line stays as it was.
R2-2k: it asks again with nothing tried	B	Ask again\n  only when this Try again made an attempt.	Ask again.
R2-2l: MANUAL there is back as a reason	B	Only step 1's check makes	A finding whose fix is MANUAL there gets no attempt.\n\nOnly step 1's check makes
R2-2l: the first wording of fixed is back	B	Only step 1's check makes	A finding is fixed only when a check that ran says so.\n\nOnly step 1's check makes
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
R2-10a: /try-it says everything looks good on a held build	T	"everything looks good!", "**Everything passed!**", "Most	"**Everything passed!**", "Most
R2-10a: /try-it says most things are working great	T	"Most things are working great." and "Your app	and "Your app
R2-10f: the general rule is gone	T	In this run no line praises the app as a whole. These	These
R2-10a: /try-it says Everything passed on a held build	T	"**Everything passed!**", "Most	"Most
R2-10b: the line /try-it has is reworded, so the ban misses it	T	your app is up and running and everything looks good!	your app is up and running and all is well!
R2-10c: the problem is not said again	T	what passed, then the problem again.	what passed.
R2-10d: the Status line does not say held	T	The report's Status line starts "Held: a serious safety problem is still open -- ".	The report's Status line reads as always.
R2-10e: /try-it takes the line out	T	the `Build held:` line stays exactly as it is, first	the `Build held:` line comes out from its place
R2-11: the state file says Build-verify passed under the hold	M	Build-verify is held: login	Build-verify passed: login
R2-12a: the paragraph comes after step 1	A	**A build that was held.** If	**1. Read docker-compose.yml first.**\n\n**A build that was held.** If
R2-12b: /argo-it goes on with a held build	A	so it stops here: nothing is generated, saved or sent.	so it says so and goes on.
R2-12c: it says the app was sent	A	I haven't sent anything. Your app's build was held:	I've sent your app. Its build was held:
R2-12d: it asks whether to send anyway	A	it starts with this." Ask nothing.	it starts with this." Then ask: "Send it anyway?"
CTRL_EOF

# 8. controls (this repo only)
if [ -z "${1:-}" ]; then
  # opp FILE OLD NEW ID: with OLD turned into NEW in a copy, a check with that id must go red
  opp() {
    local d="$TMPD/m" out; rm -rf "$d"; mkdir -p "$d"
    tar -cf - $FILES | tar -xf - -C "$d"
    O="$2" N="$3" perl -0pi -e '($o, $n) = ($ENV{O}, $ENV{N}); s/\\n/\n/g for ($o, $n); s/\Q$o\E/$n/' "$d/$1"
    ! cmp -s "$1" "$d/$1" || { echo "  control did not change $1: $2"; return 1; }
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
