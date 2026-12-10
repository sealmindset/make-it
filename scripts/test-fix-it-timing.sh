#!/usr/bin/env bash
# E02-S123 task 1: /fix-it's run record keeps times, and its summary says where the time went.
# People report /fix-it runs that take hours, and the record kept almost no times. This pins:
#   - every start / scope / rescan / check row carries when it was written (FIXIT_NOW sets "now" for tests; the real
#     clock otherwise), and a check row carries how long its own command ran, measured for real;
#   - a ledger written before this change still loads, and no time is invented for it;
#   - the new commands `phase`, `begin`, `ask` and `answered` append one row and print one line, and refuse what
#     the brief says they refuse (exit 2, nothing written);
#   - `summary` prints, above the heading "WHERE THE TIME WENT", exactly the expected text for the test's run
#     (scripts/fix-it-fixtures/timing/summary-head.txt), whether or not the new commands were used; then the new
#     block, with the durations written as "38 s", "4 min 10 s", "1 h 12 min";
#   - fix-it.md starts each phase after Preflight with its `phase` command, says `begin` and `ask` / `answered`
#     once in Phase 2, and ends the report with "## Where the time went".
# summary-head.txt was first made from the script at c37e115 (v1.71.36), the last one with no times, for the run in
# scenario_t. Update it -- and only it -- when a change MEANS to alter what the summary prints above the heading (a
# new line, a reworded sentence); the failing check prints the difference. Never update it to make a change that
# was not meant to alter it pass. ledger-without-times.jsonl is a ledger as that script wrote it (no times): it
# stays as it is, because a ledger written before times were kept must always load.
# Needs git and python3. Usage: test-fix-it-timing.sh [ROOT]. With no ROOT it checks this repo, then proves the
# checks on fix-it.md fail on opposites.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"; SELF="$root/scripts/$(basename "$0")"
R="$(cd "${1:-$root}" && pwd)"; cd "$R"
unset FIXIT_NOW
fail=0
ok()  { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; [ -z "${FIRST_FAIL_STOPS:-}" ] || exit 1; }   # the controls stop at the first failure
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
# "grep -q" quits at its first match and SIGPIPEs the writer under pipefail; gq reads all of its input.
gq() { [ "$(grep -c "$@")" -gt 0 ]; }
# The whole run's stderr is caught; the last check fails on any of it.
ERRF="$(mktemp)"; TMPD="$(mktemp -d)"; exec 4>&2 2>"$ERRF"; trap 'cat "$ERRF" >&4; rm -rf "$ERRF" "$TMPD"' EXIT

F=.claude/commands/fix-it.md; PY=.claude/make-it/scripts/fix-it-results.py; FX=scripts/fix-it-fixtures; TF="$FX/timing"
GOLD="$TF/summary-head.txt"; OLDLEDGER="$TF/ledger-without-times.jsonl"

check "the tools this test needs are here: git and python3, and the two fixtures" \
  'command -v git >/dev/null && command -v python3 >/dev/null && [ -s "$GOLD" ] && [ -s "$OLDLEDGER" ]'

# ---- helpers ------------------------------------------------------------------------------------------------
# t NAME NOW ARGS...: run the record script in that project, with FIXIT_NOW=NOW ("-": the real clock).
# Its stdout goes to $TMPD/out, its stderr to $TMPD/err; its exit status is t's. With STUBPATH set, the script runs
# with that PATH (the script itself is still started by the real python3, found once here).
PY3="$(command -v python3)"
t() { local d="$1" now="$2"; shift 2
  ( cd "$TMPD/$d" && if [ "$now" = - ]; then unset FIXIT_NOW; else export FIXIT_NOW="$now"; fi; PATH="${STUBPATH:-$PATH}"; exec "$PY3" -I "$R/$PY" "$@" ) > "$TMPD/out" 2> "$TMPD/err"; }
# newp NAME NOW: a fresh git project with this run's record started at NOW
newp() { rm -rf "${TMPD:?}/$1"; mkdir -p "$TMPD/$1" && (cd "$TMPD/$1" && git init -q .) && t "$1" "$2" start "$R/$FX/report-before.md"; }
ledger() { echo "$TMPD/$1/.git/fix-it-run/ledger.jsonl"; }
nrows() { grep -c . "$(ledger "$1")" || true; }
# nw: a command that only exists after this card (left out when NEW=0, so the same run can be made without them)
nw() { [ "${NEW:-1}" = 1 ] || return 0; t "$@"; }
# The run whose summary is compared with summary-head.txt. Five findings; asks, phases
# and begins at set times; two real checks (sleep 1, twice; true, three times); a re-scan; the summary at 5320.
scenario_t() {
  local p="$1"; NEW="$2"
  newp "$p" 1000 \
  && t "$p" 1005 scope DEP-NPM-001 CRITICAL "npm audit" "Remote code execution in the web framework (next)" \
  && t "$p" 1006 scope DEP-PIP-001 HIGH pip-audit "Known flaw in the HTTP library (requests)" \
  && t "$p" 1007 scope DEP-TRIVY-001 HIGH Trivy "Known flaw in the base image (openssl)" \
  && t "$p" 1008 scope SAST-SEMGREP-002 HIGH Semgrep "Shell command built from user input" \
  && t "$p" 1009 scope OTG-AUTHZ-001 HIGH Playwright "A business rule only a person can judge" \
  && nw "$p" 1012 phase triage \
  && nw "$p" 1020 ask "git strategy" && nw "$p" 1065 answered \
  && nw "$p" 1083 phase fix \
  && nw "$p" 1090 begin DEP-NPM-001 && t "$p" 1340 record DEP-NPM-001 changed "upgraded next" \
  && nw "$p" 1340.2 begin SAST-SEMGREP-002 && t "$p" 1378.4 record SAST-SEMGREP-002 failed "it broke the tests and was reverted" \
  && t "$p" 1380 record OTG-AUTHZ-001 person "a business rule" \
  && nw "$p" 1385 begin DEP-PIP-001 && nw "$p" 1390 begin DEP-PIP-001 && t "$p" 1398.6 record DEP-PIP-001 changed "upgraded requests" \
  && nw "$p" 1400 begin DEP-TRIVY-001 && t "$p" 1430 record DEP-TRIVY-001 changed "newer base image" \
  && nw "$p" 1500 ask "keep or drop" && nw "$p" 1507 answered \
  && nw "$p" 1600 phase verify \
  && t "$p" 1610 check slow -- sleep 1 && t "$p" 1620 check slow -- sleep 1 \
  && t "$p" 1630 check fast -- true && t "$p" 1631 check fast -- true && t "$p" 1632 check fast -- true \
  && nw "$p" 1650 phase rescan \
  && cp "$R/$FX/report-after.md" "$TMPD/$p.rescan.md" && t "$p" 1660 rescan "$TMPD/$p.rescan.md" \
  && t "$p" 1670 record DEP-NPM-001 gone && t "$p" 1671 record DEP-PIP-001 gone && t "$p" 1672 record DEP-TRIVY-001 gone \
  && nw "$p" 1700 ask "rollback" \
  && nw "$p" 1800 phase report \
  && t "$p" 5320 summary
}
# ---- end helpers ----------------------------------------------------------------------------------------------

H='WHERE THE TIME WENT'
show() { echo "  stdout:"; sed 's/^/    | /' "$TMPD/out" | tail -n 30; echo "  stderr:"; sed 's/^/    | /' "$TMPD/err" | tail -n 5; }
# pre: what the summary printed before the heading line, its ledger path written as (LEDGER), trailing blank lines left out
pre() { awk -v h="$H" '$0 == h {exit} {print}' "$TMPD/out" | sed -E '1s#\(.*\)$#(LEDGER)#' | awk '{a[NR] = $0} NF {last = NR} END {for (i = 1; i <= last; i++) print a[i]}'; }
# same_as_before: the heading is printed once, and everything before it is summary-head.txt
same_as_before() {
  [ "$(grep -cxF -- "$H" "$TMPD/out")" = 1 ] || { echo "  the heading \"$H\" is not printed exactly once"; show; return 1; }
  pre > "$TMPD/pre"; cmp -s "$TMPD/pre" "$GOLD" || { echo "  the summary above the heading differs from $GOLD:"; diff "$GOLD" "$TMPD/pre" | sed 's/^/    /' | head -n 20; return 1; }
}
# block WANT: the block from the heading to the end of the output (blank lines left out) is WANT, line for line.
# A WANT line starting with ~ is a regular expression for that line (for a check's real duration).
block() {
  awk -v h="$H" '$0 == h {on = 1} on && NF' "$TMPD/out" > "$TMPD/blk"
  awk 'NR == FNR {w[++n] = $0; next} {g[++m] = $0}
       END {for (i = 1; i <= (n > m ? n : m); i++) {p = w[i]; l = g[i]
              good = (i <= n && i <= m) && (substr(p, 1, 1) == "~" ? l ~ ("^" substr(p, 2) "$") : l == p)
              if (!good) {printf "  line %d: got \"%s\", wanted \"%s\"\n", i, l, p; bad = 1}}
            exit bad}' "$1" "$TMPD/blk" || { show; return 1; }
}
want() { printf '%s\n' "$@" > "$TMPD/want"; }
# step NAME FILE: that <step> of fix-it.md, from its opening line to its </step>
step() { awk -v s="$1" '$0 == "<step name=\"" s "\">" {on = 1} on {print} on && /^<\/step>/ {exit}' "$2"; }
flat() { tr '\n' ' ' | tr -s ' '; }
L_PHASE='python3 -I "$HOME/.claude/make-it/scripts/fix-it-results.py" phase'

# ---- the controls are started now, run beside the checks below, and are read at the end ----------------------
if [ -z "${1:-}" ]; then
  # Each control is a copy of fix-it.md, the results script and the fixtures with ONE edit, and the whole script must
  # fail on it. They run side by side (each stops at its first failure); the untouched copy must pass in full.
  NP="$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 2)"; [ "$NP" -ge 2 ] || NP=2; [ "$NP" -le 8 ] || NP=8
  NJ=0; LABELS=(); IDS=(); JOBF=(""); JOBP=(""); mkdir -p "$TMPD/ctl"
  launch() {   # launch N [FILE PERL]
    while [ "$(jobs -rp | grep -c .)" -ge "$NP" ]; do sleep 0.3; done
    ( d="$TMPD/ctl/$1"; mkdir -p "$d"; tar -cf - "$F" "$PY" "$FX" | tar -xf - -C "$d"
      if [ -z "${2:-}" ]; then if bash "$SELF" "$d" > "$d.log" 2>&1; then echo passed; else echo failed; fi
      else perl -0pi -e "$3" "$d/$2"
        if cmp -s "$2" "$d/$2"; then echo "the edit changed nothing"; elif FIRST_FAIL_STOPS=1 bash "$SELF" "$d" > "$d.log" 2>&1; then echo "the checks still passed"; else echo failed; fi
      fi > "$TMPD/ctl/$1.res" ) &
  }
  # ctl LABEL FILE PERL [FILE PERL ...]: one check, one or more edits
  ctl() { local ids=""; LABELS+=("$1"); shift; while [ $# -gt 0 ]; do NJ=$((NJ + 1)); ids="$ids $NJ"; JOBF+=("$1"); JOBP+=("$2"); shift 2; done; IDS+=("$ids"); }
  ctl "(control, 9) fails when a phase command sits in the wrong step (verify's and rescan's swapped)" \
    "$F" 's/(fix-it-results\.py" phase )(verify|rescan)$/$1 . ($2 eq "verify" ? "rescan" : "verify")/gme'
  ctl "(control, 9) fails when a phase command is in its step but not at its start (fix's moved down to the SEMI-AUTO rule)" \
    "$F" 's/(```bash\n[^\n]*" phase fix\n```\n)(.*?)(\*\*SEMI-AUTO fixes: one ask per step)/$2$1\n$3/s'
  ctl "(control, 12) fails when the report's '## Where the time went' section is missing" \
    "$F" 's/^## Where the time went\n//m'
  # one background shell starts them all, a few at a time, so the checks below do not wait for them
  ( launch 0; n=1; while [ "$n" -le "$NJ" ]; do launch "$n" "${JOBF[$n]}" "${JOBP[$n]}"; n=$((n + 1)); done; wait ) &
fi

# ---- fix-it.md (requirements 9-13) ----------------------------------------------------------------------------
# (9) each phase after Preflight starts with its command: once in fix-it.md, inside its own step, as the first line of
# the step's first bash block, and that block opens within the step's first three lines (a short lead-in is allowed)
phase_first() {
  local p="$1" L="$L_PHASE $1"
  [ "$(grep -cxF -- "$L" "$F" || true)" = 1 ] || { echo "  not exactly once in fix-it.md, as a line of its own: $L"; return 1; }
  step "$p" "$F" | awk -v L="$L" 'NR == 1 {next} NF {n++} /^```bash/ && !b {b = 1; start = n; next}
      b == 1 && NF {got = $0; b = 2} END {exit !(got == L && start <= 3)}' \
    || { echo "  <step name=\"$p\"> does not start with a bash block whose first line is: $L"; return 1; }
}
check "(9) fix-it.md: Phase 1 (triage) starts with: $L_PHASE triage" 'phase_first triage'
check "(9) fix-it.md: Phase 2 (fix) starts with: $L_PHASE fix" 'phase_first fix'
check "(9) fix-it.md: Phase 3 (verify) starts with: $L_PHASE verify" 'phase_first verify'
check "(9) fix-it.md: Phase 4 (rescan) starts with: $L_PHASE rescan" 'phase_first rescan'
check "(9) fix-it.md: Phase 5 (report) starts with: $L_PHASE report" 'phase_first report'
check "(9) fix-it.md: Preflight has no phase command (preflight begins at start), and no other phase name is used" \
  '! step preflight "$F" | gq -F -- "fix-it-results.py\" phase" && [ "$(grep -cF -- "fix-it-results.py\" phase" "$F" || true)" = 5 ]'

# (10, 11) Phase 2's two new rules, each said once, next to the rule it belongs with
region() { step fix "$F" | awk -v a="$1" -v b="$2" 'index($0, a) == 1 {on = 1} on && index($0, b) == 1 {exit} on'; }
once() {   # once COUNT-IN-FILE COUNT-IN-REGION WHAT
  [ "$1" = 1 ] && [ "$2" = 1 ] || { echo "  $3: $1 in fix-it.md, $2 where it belongs (want 1 and 1)"; false; }; }
check "(10) fix-it.md: Phase 2 says once, by the 'Record what happens to each finding' rule, to run begin \"[ID]\" before anything is changed for a finding" \
  'once "$(grep -oF -- "begin \"[ID]\"" "$F" | grep -c . || true)" "$(region "**Order matters.**" "**SEMI-AUTO fixes: one ask per step" | grep -oF -- "begin \"[ID]\"" | grep -c . || true)" "begin \"[ID]\""'
check "(11) fix-it.md: Phase 2 says once, by the 'SEMI-AUTO fixes: one ask per step' rule, to run ask \"[what is asked]\" before an ask" \
  'once "$(grep -oF -- "ask \"[what is asked]\"" "$F" | grep -c . || true)" "$(region "**Record what happens to each finding" "**A fix that moves a secret is asked on its own" | grep -oF -- "ask \"[what is asked]\"" | grep -c . || true)" "ask \"[what is asked]\""'
check "(11) fix-it.md: ... and answered as soon as the answer is in, once, in the same place" \
  'once "$(grep -oE -- "(\`|fix-it-results[.]py\" )answered" "$F" | grep -c . || true)" "$(region "**Record what happens to each finding" "**A fix that moves a secret is asked on its own" | grep -oE -- "(\`|fix-it-results[.]py\" )answered" | grep -c . || true)" "answered"'

# (12) the report ends with "## Where the time went", and its rule
REP="$(step report "$F")"
check "(12) fix-it.md: the report (Phase 5) ends with a '## Where the time went' section" \
  '[ "$(grep -cxF "## Where the time went" "$F" || true)" = 1 ] && [ "$(printf "%s\n" "$REP" | grep "^## " | tail -n 1)" = "## Where the time went" ] || { echo "  the last section of the report is: $(printf "%s\n" "$REP" | grep "^## " | tail -n 1)"; false; }'
check "(12) fix-it.md: its rule: the times are the record's, never estimated, and the section is never left out" \
  'printf "%s\n" "$REP" | flat | gq -iF "never estimate" && printf "%s\n" "$REP" | flat | gq -iF "never leave the section out"'

# (13) "nothing else in fix-it.md changes" is about this change only: it is checked once, at review, from the diff.

# ---- the record (requirements 1-8) -----------------------------------------------------------------------------
check "(7) the timed run, with the new commands, records through the script" 'scenario_t tw 1 || { show; false; }'
cp "$TMPD/out" "$TMPD/sum-tw"
check "(7) above the heading, the summary prints summary-head.txt byte for byte (what it printed before times were kept)" 'same_as_before'
want "$H" \
  "Whole run: 1 h 12 min" \
  "Waiting for an answer: 52 s (3 asks)" \
  "- git strategy: 45 s" \
  "- keep or drop: 7 s" \
  "- rollback: no answer recorded" \
  "~Running checks: [23] s \\(5 runs\\)" \
  "~- slow: [23] s in 2 runs" \
  "- fast: 0 s in 3 runs" \
  "Everything else: 1 h 11 min" \
  "By phase:" \
  "- preflight: 12 s" \
  "- triage: 1 min 11 s" \
  "- fix: 8 min 37 s" \
  "- verify: 50 s" \
  "- rescan: 2 min 30 s" \
  "- report: 58 min 40 s" \
  "Slowest findings:" \
  "- DEP-NPM-001: 4 min 10 s" \
  "- SAST-SEMGREP-002: 38 s" \
  "- DEP-TRIVY-001: 30 s" \
  "- DEP-PIP-001: 9 s"
check "(7, 4, 5, 6, 8) the new block, at the very end: the whole run, each ask, each check (slowest first, every run counted), the rest, each phase in order, the slowest findings" \
  'block "$TMPD/want"'
check "(5) a finding with no begin (OTG-AUTHZ-001) has no time and is not listed with one" \
  'cp "$TMPD/sum-tw" "$TMPD/out" && gq -xF -- "$H" "$TMPD/out" && ! awk -v h="$H" "\$0 == h {on = 1} on" "$TMPD/out" | gq -F "OTG-AUTHZ-001"'
check "(7) the same run without any of the new commands: the summary before the new block is the same, byte for byte" \
  'scenario_t tw0 0 && same_as_before || { show; false; }'

# (1) every row carries when it was written, and a check row how long its command ran
# rowtimes LEDGER: each start / scope / rescan / check row holds its FIXIT_NOW from scenario_t as a number, and each
# `sleep 1` check row also holds a duration between 0.9 and 2.5 seconds
rowtimes() { python3 -I -c '
import json, sys
want = {"start": [1000], "scope": [1005, 1006, 1007, 1008, 1009], "rescan": [1660], "check": [1610, 1620, 1630, 1631, 1632]}
got = {k: [] for k in want}
for line in open(sys.argv[1], encoding="utf-8"):
    r = json.loads(line) if line.strip() else None
    if isinstance(r, list) and r and r[0] in want:
        got[r[0]].append([v for v in r[1:] if isinstance(v, (int, float)) and not isinstance(v, bool)])
bad = 0
for k in want:
    if len(got[k]) != len(want[k]):
        print("  %d %s rows, want %d" % (len(got[k]), k, len(want[k]))); bad = 1; continue
    for i, (nums, now) in enumerate(zip(got[k], want[k])):
        if now not in nums:
            print("  %s row %d has no time %s (its numbers: %s)" % (k, i + 1, now, nums)); bad = 1
        if k == "check" and i < 2 and not any(0.9 <= v <= 2.5 for v in nums if v != now):
            print("  check row %d (sleep 1) has no duration between 0.9 and 2.5 seconds (its numbers: %s)" % (i + 1, nums)); bad = 1
sys.exit(bad)' "$1"; }
check "(1) start, scope, rescan and check rows carry the time they were written (FIXIT_NOW), and a check row its command's own duration" \
  'rowtimes "$(ledger tw)"'

# (3) the clock: FIXIT_NOW is "now" when set, the real clock otherwise; a check's duration is always real
check "(3) without FIXIT_NOW the real clock is used: a run started now, summed up at now + 630 s, took 10 min 30 s (give or take 2 s)" \
  'T0="$(date +%s)" && newp rc - && t rc "$((T0 + 630))" summary && gq -xE "Whole run: 10 min (2[89]|30) s" "$TMPD/out" || { show; false; }'
check "(3) ... and the start row holds the real time it was written" \
  'python3 -I -c "import json, sys; r = json.loads(open(sys.argv[1]).readline()); sys.exit(not any(isinstance(v, (int, float)) and not isinstance(v, bool) and $T0 - 1 <= v <= $T0 + 10 for v in r))" "$(ledger rc)"'
check "(3) a summary without FIXIT_NOW uses the real clock for now (a run started at FIXIT_NOW=1000 is decades long)" \
  'newp rc2 1000 && t rc2 - summary && HRS="$(( ($(date +%s) - 1000) / 3600 ))" && gq -xE "Whole run: ($HRS|$((HRS + 1))) h [0-9]+ min" "$TMPD/out" || { show; false; }'
check "(3) FIXIT_NOW does not change how a check's own duration is measured (sleep 1 under a fixed FIXIT_NOW is about 1 s)" \
  'newp rc3 2000 && t rc3 2000 check nap -- sleep 1 && t rc3 2000 check nap -- sleep 1 && t rc3 2000 summary && gq -xE "Running checks: [23] s \(2 runs\)" "$TMPD/out" || { show; false; }'

# (2) a ledger written before times were kept still loads; no time is invented for it
oldp() { rm -rf "${TMPD:?}/$1"; mkdir -p "$TMPD/$1" && (cd "$TMPD/$1" && git init -q .) && mkdir -p "$TMPD/$1/.git/fix-it-run" && cp "$OLDLEDGER" "$(ledger "$1")"; }
check "(2) the summary of a ledger with no times prints summary-head.txt, byte for byte, then the heading and one sentence" \
  'oldp old && t old 9999 summary && same_as_before && want "$H" "This run was started before times were kept, so I can'"'"'t say where the time went." && block "$TMPD/want" || { show; false; }'
check "(2) the new commands work on an old ledger, and it is still 'started before times were kept': no time is invented" \
  't old 9000 phase fix && t old 9001 begin DEP-NPM-001 && t old 9002 ask "git strategy" && t old 9003 answered && t old 9999 summary && same_as_before && block "$TMPD/want" || { show; false; }'
check "(2) every other command works on an old ledger, and its old rows are left as they were" \
  't old 9100 scope NEW-001 LOW Semgrep "a new one" && t old 9101 record NEW-001 changed "x" && t old 9102 check fast -- true && t old 9999 summary && block "$TMPD/want" && head -n "$(grep -c . "$OLDLEDGER")" "$(ledger old)" | cmp -s - "$OLDLEDGER" || { show; false; }'

# (4, 5, 6) the new commands: one row and one line each; what they refuse is refused with exit 2 and nothing written
took() {   # took NAME NOW ARGS...: accepted, one line printed, one row added
  local n0 rc=0; n0="$(nrows "$1")"; t "$@" || rc=$?
  [ "$rc" = 0 ] && [ "$(grep -c '' "$TMPD/out" || true)" = 1 ] && [ "$(nrows "$1")" = "$((n0 + 1))" ] || { echo "  $*: exit $rc, $(grep -c '' "$TMPD/out" || true) line(s) printed, $(( $(nrows "$1") - n0 )) row(s) added (want 0, 1, 1)"; show; false; }; }
refused() {   # refused NAME NOW ARGS...: exit 2, nothing written
  local n0 rc=0; n0="$(nrows "$1")"; t "$@" || rc=$?
  [ "$rc" = 2 ] && [ "$(nrows "$1")" = "$n0" ] || { echo "  $*: exit $rc, $(( $(nrows "$1") - n0 )) row(s) added (want 2, 0)"; false; }; }
check "(4) phase takes triage, fix, verify, rescan and report (one row, one line each), and refuses preflight, any other name, and none" \
  'newp ph 1000 && took ph 1001 phase triage && took ph 1002 phase fix && took ph 1003 phase verify && took ph 1004 phase rescan && took ph 1005 phase report && refused ph 1006 phase preflight && refused ph 1006 phase deploy && refused ph 1006 phase Triage && refused ph 1006 phase'
check "(5) begin takes an in-scope finding (one row, one line), and refuses one that is not in scope" \
  'newp bg 1000 && t bg 1001 scope X-001 LOW Semgrep "x" && took bg 1002 begin X-001 && took bg 1003 begin X-001 && refused bg 1004 begin Y-001 && refused bg 1004 begin'
check "(6) ask and answered each add one row and print one line; answered with no open ask is refused, before any ask and after the last one is answered" \
  'newp ak 1000 && refused ak 1001 answered && took ak 1002 ask "git strategy" && took ak 1003 answered && refused ak 1004 answered'
check "(4, 5, 6) none of the new commands changes a finding's outcome or a count (the summary before the block is unchanged)" \
  'oldp old2 && t old2 9000 phase triage && t old2 9001 begin DEP-NPM-001 && t old2 9002 begin OTG-AUTHZ-001 && t old2 9003 ask "x" && t old2 9004 answered && t old2 9005 phase report && t old2 9999 summary && same_as_before'

# (7) the parts with nothing recorded say so in words; the slowest findings are five at most
check "(7) with nothing recorded, waiting and checks say 'none recorded' (never 0 s), and there is no 'Slowest findings' line" \
  'newp n0 2000 && t n0 2045 summary && want "$H" "Whole run: 45 s" "Waiting for an answer: none recorded" "Running checks: none recorded" "Everything else: 45 s" "By phase:" "- preflight: 45 s" && block "$TMPD/want"'
five() {
  local now=3000 i; newp f5 3000 || return 1
  for i in 1 2 3 4 5 6; do t f5 "$now" scope "F-00$i" LOW Semgrep "finding $i" || return 1; done
  for i in 1 2 3 4 5 6; do t f5 "$now" begin "F-00$i" && now=$((now + 10 + i)) && t f5 "$now" record "F-00$i" changed "x" || return 1; done
  t f5 3200 summary
}
check "(7) 'Slowest findings' lists five at most, slowest first: six findings with times, the quickest is left out" \
  'five && awk -v h="$H" "\$0 == h {on = 1} on && NF" "$TMPD/out" | awk "/^Slowest findings:\$/ {on = 1; next} on" > "$TMPD/slow" && printf "%s\n" "- F-006: 16 s" "- F-005: 15 s" "- F-004: 14 s" "- F-003: 13 s" "- F-002: 12 s" | cmp -s - "$TMPD/slow" || { show; false; }'

# (review round) asks recorded, none answered: the count is kept, and the line does not say "none recorded" alone
check "(6, 7) two asks and no answer: 'Waiting for an answer: none recorded (2 asks)', then each ask as 'no answer recorded'" \
  'newp na 4000 && t na 4010 ask "git strategy" && t na 4020 ask "rollback" && t na 4100 summary && want "$H" "Whole run: 1 min 40 s" "Waiting for an answer: none recorded (2 asks)" "- git strategy: no answer recorded" "- rollback: no answer recorded" "Running checks: none recorded" "Everything else: 1 min 40 s" "By phase:" "- preflight: 1 min 40 s" && block "$TMPD/want"'

# (review round) a check that did not run is not a run: its row carries no duration, and "Running checks" leaves it out.
# notrun_rows LEDGER: every "not run" check row holds no number but its own time (no duration, not even 0); and there is one
notrun_rows() { python3 -I -c '
import json, sys
rows = [json.loads(l) for l in open(sys.argv[1], encoding="utf-8") if l.strip()]
nr = [r for r in rows if r[0] == "check" and r[4] == "not run"]
bad = [r for r in nr if [v for v in r[1:] if isinstance(v, (int, float)) and not isinstance(v, bool) and v != float(sys.argv[2])]]
for r in bad: print("  a check that did not run carries a duration:", r)
sys.exit(1 if bad or not nr else 0)' "$1" "$2"; }
# pytest not found: the probe `python3 -m pytest --version` is a stand-in that takes a second and fails (python and
# python3 both), so the probes take about 2 s that are not a check's run. Then two real one-second runs of another check.
pytest_missing() {
  mkdir -p "$TMPD/stub-py" && printf '%s\n' '#!/bin/sh' 'sleep 1' 'echo "No module named pytest" >&2' 'exit 1' > "$TMPD/stub-py/python3" \
    && cp "$TMPD/stub-py/python3" "$TMPD/stub-py/python" && chmod +x "$TMPD/stub-py/python3" "$TMPD/stub-py/python" \
    && newp pm 6000 && mkdir -p "$TMPD/pm/tests" && printf 'def test_x():\n    assert True\n' > "$TMPD/pm/tests/test_x.py" \
    && { STUBPATH="$TMPD/stub-py:$PATH" t pm 6010 check tests || true; } && gq -F "CHECK tests | (project folder) | python3 -m pytest -q -p no:cacheprovider | NOT RUN |" "$TMPD/out" \
    && notrun_rows "$(ledger pm)" 6010 && t pm 6020 summary
}
check "(review, 1) pytest not found after a slow, failing probe: the NOT RUN check carries no duration, and 'Running checks: none recorded'" \
  'pytest_missing && gq -xF "Running checks: none recorded" "$TMPD/out" && ! gq -E "^- tests: " "$TMPD/out" || { show; false; }'
check "(review, 1) ... and with two real runs of another check after it, only those two are counted, and 'tests' has no line" \
  't pm 6030 check nap -- sleep 1 && t pm 6040 check nap -- sleep 1 && t pm 6050 summary && gq -xE "Running checks: [23] s \(2 runs\)" "$TMPD/out" && gq -xE -- "- nap: [23] s in 2 runs" "$TMPD/out" && ! gq -E "^- tests: " "$TMPD/out" || { show; false; }'
# npm not installed: PATH holds git and nothing else, and the project has a package.json with a test and a build script
npm_missing() {
  mkdir -p "$TMPD/only-git" && ln -sf "$(command -v git)" "$TMPD/only-git/git" \
    && newp nm 7000 && printf '{"scripts":{"test":"node --test","build":"node build.js"}}\n' > "$TMPD/nm/package.json" \
    && { STUBPATH="$TMPD/only-git" t nm 7010 check tests || true; } && gq -F "CHECK tests | (project folder) | npm test | NOT RUN |" "$TMPD/out" \
    && { STUBPATH="$TMPD/only-git" t nm 7010 check build || true; } && gq -F "CHECK build | (project folder) | npm run build | NOT RUN |" "$TMPD/out" \
    && notrun_rows "$(ledger nm)" 7010 && t nm 7020 summary
}
check "(review, 1) npm not installed: the NOT RUN test and build checks carry no duration, and 'Running checks: none recorded'" \
  'npm_missing && gq -xF "Running checks: none recorded" "$TMPD/out" && ! gq -E "^- (tests|build): " "$TMPD/out" || { show; false; }'

# ---- adversarial round ----------------------------------------------------------------------------------------------
# (a1) A check has no duration only when its command could not be started at all. A command that started keeps its real
# time whatever it printed or returned -- even one that prints nothing and exits 127 (NOT RUN by its exit status).
# rowdur LEDGER NAME NOW KIND: every check row of that name holds no number but NOW (KIND none), or also one in 0.9-2.5 (KIND about1)
rowdur() { python3 -I -c '
import json, sys
led, name, at, kind = sys.argv[1], sys.argv[2], float(sys.argv[3]), sys.argv[4]
rows = [r for r in (json.loads(l) for l in open(led, encoding="utf-8") if l.strip()) if r[0] == "check" and r[1] == name]
bad = not rows
for r in rows:
    nums = [v for v in r[1:] if isinstance(v, (int, float)) and not isinstance(v, bool) and v != at]
    if (kind == "none" and nums) or (kind == "about1" and not any(0.9 <= v <= 2.5 for v in nums)):
        print("  check row %s: want %s duration, has %s" % (name, "no" if kind == "none" else "a 1 s", nums)); bad = True
sys.exit(bad)' "$@"; }
silent127() {
  newp q7 8000 && { t q7 8010 check lint -- sh -c "sleep 1; exit 127" || true; } && gq -F "CHECK lint | (project folder) | sh -c sleep 1; exit 127 | NOT RUN |" "$TMPD/out" \
    && { t q7 8010 check lint -- sh -c "sleep 1; exit 127" || true; } \
    && { t q7 8010 check ghost -- /no/such/program || true; } && gq -F "CHECK ghost | (project folder) | /no/such/program | NOT RUN |" "$TMPD/out" \
    && { t q7 8010 check ghost -- /no/such/program || true; } \
    && rowdur "$(ledger q7)" lint 8010 about1 && rowdur "$(ledger q7)" ghost 8010 none && t q7 8020 summary
}
check "(adversarial, 1) a command that started, printed nothing and exited 127 keeps its time and is counted; one that does not exist is not" \
  'silent127 && gq -xE "Running checks: [23] s \(2 runs\)" "$TMPD/out" && gq -xE -- "- lint: [23] s in 2 runs" "$TMPD/out" && ! gq -E "^- ghost: " "$TMPD/out" || { show; false; }'

# (a2) FIXIT_NOW is used only when it is a finite number; anything else is ignored and the real clock is used
badnow() {
  local v
  for v in "" abc nan inf -inf 1e400; do
    newp bn "$v" && t bn "$v" summary && gq -xF "$H" "$TMPD/out" && gq -xE "Whole run: [012] s" "$TMPD/out" \
      && ! gq -iE "infinity|nan" "$(ledger bn)" || { echo "  FIXIT_NOW='$v'"; show; return 1; }
  done
}
check "(adversarial, 2) FIXIT_NOW that is not a finite number ('', abc, nan, inf, -inf, 1e400) is ignored: summary exits 0 with its block, no Infinity or NaN in the record" \
  'badnow'

# (a3) FIXIT_NOW never changes an outcome: the re-scan guard compares the report file's date with the REAL time each fix
# was recorded, as the script did before times were kept (c37e115 refuses the first case and accepts the second).
guard_old_report() {
  newp g1 1000 && t g1 1000 scope DEP-NPM-001 CRITICAL "npm audit" "x" && t g1 1000 record DEP-NPM-001 changed "y" \
    && cp "$R/$FX/report-after.md" "$TMPD/g1.rescan.md" && touch -t 202001010000 "$TMPD/g1.rescan.md" \
    && local n0 rc=0 && n0="$(nrows g1)" && { t g1 1000 rescan "$TMPD/g1.rescan.md" || rc=$?; } \
    && [ "$rc" = 2 ] && [ "$(nrows g1)" = "$n0" ] \
    && gq -xF "fix-it-results: $TMPD/g1.rescan.md was written before the first fix of this run, so it cannot have checked any fix. Nothing is recorded, so every changed finding stays \"changed, not re-checked\"." "$TMPD/err" \
    || { echo "  exit $rc (want 2)"; show; false; }
}
check "(adversarial, 3) a re-scan report dated 2020 is refused after a fix recorded at FIXIT_NOW=1000, exactly as before" 'guard_old_report'
guard_new_report() {
  newp g2 1000 && t g2 4000000000 scope DEP-NPM-001 CRITICAL "npm audit" "x" && t g2 4000000000 record DEP-NPM-001 changed "y" \
    && cp "$R/$FX/report-after.md" "$TMPD/g2.rescan.md" && t g2 4000000000 rescan "$TMPD/g2.rescan.md" \
    && t g2 4000000001 record DEP-NPM-001 gone && t g2 4000000002 summary && gq -xF -- "- DEP-NPM-001 (CRITICAL) x -- FIXED: y" "$TMPD/out" \
    || { show; false; }
}
check "(adversarial, 3) a fresh re-scan report is accepted after a fix recorded at FIXIT_NOW=4000000000 (2096), exactly as before" 'guard_new_report'

# (a4) a finding's time runs from its latest begin to the next record after it; a latest begin with no record after it
# means no time, even when an earlier begin had one
reopened() {
  newp ro 1000 && t ro 1000 scope A-1 LOW Semgrep "a" && t ro 1000 scope B-1 LOW Semgrep "b" \
    && t ro 1010 begin A-1 && t ro 1020 begin A-1 && t ro 1050 record A-1 changed "x" \
    && t ro 1100 begin B-1 && t ro 1112 record B-1 changed "y" && t ro 1700 begin A-1 && t ro 1800 summary
}
check "(adversarial, 4) A-1 begun again at the end with no record after it has no time: 'Slowest findings' lists B-1 only" \
  'reopened && awk -v h="$H" "\$0 == h {on = 1} on && NF" "$TMPD/out" | awk "/^Slowest findings:\$/ {on = 1; next} on" > "$TMPD/slow" && printf "%s\n" "- B-1: 12 s" | cmp -s - "$TMPD/slow" || { show; false; }'

# ---- controls (this repo only): a copy with one of fix-it.md's new lines wrong must fail the checks above ----------
if [ -z "${1:-}" ]; then
  wait
  check "(control) passes on an untouched copy" '[ "$(cat "$TMPD/ctl/0.res")" = passed ] || { tail -n 20 "$TMPD/ctl/0.log"; false; }'
  for i in "${!LABELS[@]}"; do
    check "${LABELS[$i]}" '( for n in ${IDS[$i]}; do [ "$(cat "$TMPD/ctl/$n.res")" = failed ] || { echo "  edit $n (${JOBP[$n]}): $(cat "$TMPD/ctl/$n.res")"; exit 1; }; done )'
  done
fi

check "the whole run wrote nothing to stderr (a bad regex or an undefined helper fails here, not silently)" \
  '[ ! -s "$ERRF" ] || { sed "s/^/  stderr: /" "$ERRF"; false; }'

[ "$fail" = 0 ] && echo "ALL PASSED" || { echo "SOME FAILED"; exit 1; }
