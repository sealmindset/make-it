#!/usr/bin/env bash
# Auto-scan after a save (Part A, task 1): security-pass.py gains two read-only subcommands.
#   findings RESULT [--changed FILE]  one JSON object per finding (key, scanner, id, severity, file, line, title) from the
#                                     reports beside result.json; --changed keeps what the saved files touch; exit 3 when a
#                                     scanner that had something to audit is NOT RUN, its reason on stderr
#   recheck BEFORE RESULT [--first FIRST_RESULT]
#                                     GONE / STILL / NOT RE-CHECKED for each finding in an earlier findings output; exit 0
#                                     only when every line is GONE and the re-scan was complete
# Review round 1's amendments (brief, "Task 1, amendments"): A1 GONE only when the re-scan read the file (else NOT
# RE-CHECKED); A2 a title is the rule's own name, never text a tool built from the code; A3 NEW <key> for a new finding
# in a file of BEFORE's, with a non-zero exit; A4 an npm advisory with no id is "unknown". Section 1b and its pinned copy
# say A1-A3. Review round 2's (brief, "amendments after review round 2"): A5 INCOMPLETE <scanner> <reason> after the other
# lines, with a non-zero exit, when the re-scan was not complete (a scanner NOT RUN, a Semgrep or Bandit error on a file
# of BEFORE's, with --first a scanner that ran first and not now); A6 with --first, NEW is every finding the first scan
# did not have, in any file; A7 a missing Trivy target's reason says the re-scan does not list its file. Section 1b and
# its pinned copy say A5 and A6. Review round 3's (brief, "amendment after review round 3"): A8 with --first, NEW <key> once
# for each key the re-scan holds more times than the first scan (GONE still means not there at all); A9 a NEW line and an
# INCOMPLETE line are both printed. Section 1b and its pinned copy say A8.
# The behaviour is tested in scripts/test-security-pass-findings.py (fixtures in scripts/security-pass-fixtures/findings/,
# no Docker, no network). This script runs it, checks build-verify-security.md documents both subcommands in section 1b,
# then proves each test can fail: a wrapper runs the real script and plants ONE fault in what a caller sees (a line number
# in the key, --changed ignored, exit 3 turned to 0, a raw separator in the output, STILL turned to GONE...), and the
# test named for that fault must report FAIL (or ERROR) for itself. A pass-through wrapper must pass every test first, so a
# broken wrapper cannot make a control look caught.
# Usage: test-security-pass-findings.sh. SECURITY_PASS_SCRIPT in the environment tests another copy of the script.
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
fail=0
ok()  { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }
ERRF="$(mktemp)"; T="$(mktemp -d)"; exec 4>&2 2>"$ERRF"; trap 'cat "$ERRF" >&4; rm -rf "$ERRF" "$T"' EXIT
PYT="$root/scripts/test-security-pass-findings.py"
REAL="${SECURITY_PASS_SCRIPT:-$root/.claude/make-it/scripts/security-pass.py}"  # another copy, to try a candidate
B="$root/.claude/make-it/references/build-verify-security.md"

# 1. behaviour, on the real script
if out="$(env SECURITY_PASS_SCRIPT="$REAL" python3 -I "$PYT" 2>&1)"; then
  ok "findings and recheck behave as specified (scripts/test-security-pass-findings.py)"
else
  bad "scripts/test-security-pass-findings.py fails on the real script:"
  printf '%s\n' "$out" | grep -E '^(FAIL|ERROR):' | sed 's/^/  /'
fi

# 2. the reference documents both subcommands where it documents the script (section 1b)
doc_says() {
  python3 -I - "$1" <<'PY'
import re, sys
text = open(sys.argv[1], encoding="utf-8").read()
m = re.search(r"^### 1b\. The Scanners: One Script\n(.*?)(?=^## )", text, flags=re.S | re.M)
sec = m.group(1) if m else ""
missing = [what for what, pat in (("the findings call", r'security-pass\.py"? findings\b'), ("the recheck call", r'security-pass\.py"? recheck\b'),
                                  ("--changed", r"--changed\b")) if not re.search(pat, sec)]
if missing:
    print("  section 1b does not show: " + ", ".join(missing)); sys.exit(1)
PY
}
if doc_says "$B"; then ok "build-verify-security.md section 1b shows the findings and recheck calls and --changed"
else bad "build-verify-security.md section 1b does not document findings, recheck and --changed"; fi

# 2b. review round 1's amendments A1-A3 are said in section 1b, of the reference and of its pinned copy (one sentence each)
PINNED="$root/scripts/security-pass-fixtures/build-verify-security.pinned"
doc_amended() {
  python3 -I - "$1" <<'PY'
import re, sys
text = open(sys.argv[1], encoding="utf-8").read()
m = re.search(r"^### 1b\. The Scanners: One Script\n(.*?)(?=^## )", text, flags=re.S | re.M)
sents = re.split(r"(?<=[.;:])\s+", " ".join((m.group(1) if m else "").split()))
says = lambda *pats: any(all(re.search(p, s) for p in pats) for s in sents)
missing = [what for what, pats in (
    ("A1 (GONE only when the re-scan read the file)", (r"\bGONE\b", r"\bonly when\b", r"\b(read|reads|scanned|parsed)\b")),
    ("A2 (the title is the rule's own name, never the tool's text)", (r"\btitle\b", r"\brule\b", r"\bnever\b")),
    ("A3 (NEW <key>)", (r"\bNEW\b",))) if not says(*pats)]
if missing:
    print("  section 1b does not say: " + ", ".join(missing)); sys.exit(1)
PY
}
for d in "$B" "$PINNED"; do
  if out="$(doc_amended "$d")"; then ok "${d#$root/} section 1b says A1-A3 (GONE only when read, the rule's name as title, NEW)"
  else bad "${d#$root/} section 1b does not say A1-A3:"; printf '%s\n' "$out"; fi
done

# 2c. review round 2's amendments A5 and A6 are said in section 1b, of the reference and of its pinned copy
doc_amended2() {
  python3 -I - "$1" <<'PY2'
import re, sys
text = open(sys.argv[1], encoding="utf-8").read()
m = re.search(r"^### 1b\. The Scanners: One Script\n(.*?)(?=^## )", text, flags=re.S | re.M)
sents = re.split(r"(?<=[.;:])\s+", " ".join((m.group(1) if m else "").split()))
says = lambda *pats: any(all(re.search(p, s) for p in pats) for s in sents)
missing = [what for what, pats in (
    ("A5 (INCOMPLETE <scanner> when the re-scan was not complete)", (r"\bINCOMPLETE\b",)),
    ("A6 (--first: NEW for every finding the first scan did not have)", (r"--first\b", r"\bNEW\b"))) if not says(*pats)]
if missing:
    print("  section 1b does not say: " + ", ".join(missing)); sys.exit(1)
PY2
}
for d in "$B" "$PINNED"; do
  if out="$(doc_amended2 "$d")"; then ok "${d#$root/} section 1b says A5 and A6 (INCOMPLETE, --first and NEW)"
  else bad "${d#$root/} section 1b does not say A5 and A6:"; printf '%s\n' "$out"; fi
done

# 2d. review round 3's amendment A8 (findings are counted) is said in section 1b, of the reference and of its pinned copy
A8_WORDS='\b(more times|more often|times|count|counts|counted)\b'
doc_amended3() {
  A8_WORDS="$A8_WORDS" python3 -I - "$1" <<'PY3'
import os, re, sys
text = open(sys.argv[1], encoding="utf-8").read()
m = re.search(r"^### 1b\. The Scanners: One Script\n(.*?)(?=^## )", text, flags=re.S | re.M)
sents = re.split(r"(?<=[.;:])\s+", " ".join((m.group(1) if m else "").split()))
if not any(re.search(r"\bNEW\b", s) and re.search(os.environ["A8_WORDS"], s) for s in sents):
    print("  section 1b does not say: A8 (NEW for a key the re-scan holds more times than the first scan)"); sys.exit(1)
PY3
}
for d in "$B" "$PINNED"; do
  if out="$(doc_amended3 "$d")"; then ok "${d#$root/} section 1b says A8 (findings are counted)"
  else bad "${d#$root/} section 1b does not say A8:"; printf '%s\n' "$out"; fi
done

# 3. controls: each planted fault must fail the test named for it
cat > "$T/mutant.py" <<'PY'
"""Runs the real security-pass.py and plants one fault ($FINDINGS_MUTANT) in what a caller sees."""
import collections, json, os, re, subprocess, sys, tempfile
REAL, M = os.environ["REAL_SECURITY_PASS"], os.environ.get("FINDINGS_MUTANT", "none")
argv = sys.argv[1:]
VERBS = ("GONE ", "STILL ", "NOT RE-CHECKED ")
FIRST = argv[argv.index("--first") + 1] if argv[:1] == ["recheck"] and "--first" in argv[:-1] else None

def tool_texts(result):
    """(scanner, file, id) -> the text a tool built from the code: Bandit's issue_text, Semgrep's message, Trivy's Match."""
    rd, out = os.path.dirname(os.path.abspath(result)), {}
    def rep(n):
        p = os.path.join(rd, n + ".json")
        return json.load(open(p)) if os.path.exists(p) else {}
    for x in rep("bandit").get("results", []):
        out[("bandit", re.sub(r"^(\./)+", "", x["filename"]), x["test_id"])] = x.get("issue_text")
    for x in rep("semgrep").get("results", []):
        out[("semgrep", x["path"], x["check_id"])] = x["extra"].get("message")
    for r in rep("trivy").get("Results") or []:
        for x in r.get("Secrets") or []:
            out[("trivy", r["Target"], x.get("RuleID"))] = x.get("Match")
    return out

def rewrite_changed(keep):
    if "--changed" in argv:
        i = argv.index("--changed") + 1
        with open(argv[i], "rb") as f:
            names = f.read().split(b"\0")
        fd, p = tempfile.mkstemp(); os.write(fd, b"\0".join(n for n in names if keep(n))); os.close(fd)
        argv[i] = p

if argv[:1] == ["findings"]:
    if M == "changed-ignored" and "--changed" in argv:
        i = argv.index("--changed"); del argv[i:i + 2]
    if M == "dot-slash-names-unmatched":
        rewrite_changed(lambda n: not n.startswith(b"./"))
    if M == "manifest-ignored":
        rewrite_changed(lambda n: n != b"package.json" and not n.endswith(b"/package.json"))
if M == "first-ignored" and FIRST:
    i = argv.index("--first"); del argv[i:i + 2]
p = subprocess.run([sys.executable, "-I", REAL] + argv, capture_output=True)
o, e, rc = p.stdout, p.stderr, p.returncode
if M != "none" and argv[:1] == ["findings"] and rc in (0, 3):
    objs = [json.loads(l) for l in o.decode().split("\n") if l]
    if M == "key-has-line":
        for x in objs: x["key"] += ":%d" % x["line"]
    if M == "severity-unknown":
        for x in objs: x["severity"] = "UNKNOWN"
    if M == "order-reversed":
        objs.reverse()
    if M == "bandit-dot-slash-kept":
        for x in objs:
            if x["scanner"] == "bandit": x["file"] = "./" + x["file"]
    if M == "parts-dropped":
        with open(argv[1]) as f:
            states = {k: v["state"] for k, v in json.load(f)["scanners"].items()}
        objs = [x for x in objs if states.get(x["scanner"]) != "NOT RUN"]
    if M == "not-run-exit-0" and rc == 3:
        rc = 0
    if M == "not-run-silent":
        e = b""
    if M == "title-from-tool-text":
        texts = tool_texts(argv[1])
        for x in objs: x["title"] = texts.get((x["scanner"], x["file"], x["id"])) or x["title"]
    if M == "unknown-is-none":
        for x in objs:
            if x["id"] == "unknown": x["id"], x["key"] = "None", x["key"].replace('"unknown"', '"None"')
    o = "".join(json.dumps(x, ensure_ascii=(M != "ensure-ascii-off")) + "\n" for x in objs).encode()
if M != "none" and argv[:1] == ["recheck"] and rc != 2:
    with open(argv[1]) as f:
        olds = [json.loads(l) for l in f.read().split("\n") if l]
    keys = [x["key"] for x in olds]
    if M in ("count-ignored", "new-when-equal", "new-when-lower", "gone-when-fewer", "count-without-first"):  # A8: each key's count
        def counts(res):
            fo = subprocess.run([sys.executable, "-I", REAL, "findings", res], capture_output=True).stdout.decode()
            return collections.Counter(json.loads(l)["key"] for l in fo.split("\n") if l)
        CR = counts(argv[2]); CF = counts(FIRST) if FIRST else collections.Counter()
    lines, printed = [], o.decode().split("\n")[:-1]
    for line, key, old in zip(printed, keys, olds):
        verb = next(v for v in VERBS if line.startswith(v)); rest = line[len(verb):]
        if rest.startswith('"'):
            _, end = json.JSONDecoder().raw_decode(rest); tail = rest[end:]
        else:
            tail = rest[len(key):]
        if (M == "still-is-gone" and verb == "STILL ") or (M == "not-rechecked-is-gone" and verb == "NOT RE-CHECKED "):
            verb, tail = "GONE ", ""
        if M == "gone-when-fewer" and FIRST and verb == "STILL " and CR[key] < CF[key]:  # still there, fewer times
            verb, tail = "GONE ", ""
        if M == "trivy-reason-says-not-read" and verb == "NOT RE-CHECKED " and old["scanner"] == "trivy":
            tail = " " + json.dumps("the re-scan did not read its file")
        line = verb + rest[:len(rest) - len(tail)] + tail
        if M == "recheck-escapes-undone":  # at any depth: \\n or \n becomes a real new line, and so on
            line = re.sub(r"\\+(n|u2028|u0085|u001b)", lambda m: {"n": "\n", "u2028": "\u2028", "u0085": "\x85", "u001b": "\x1b"}[m.group(1)], line)
        lines.append(line)
    news = [l for l in printed[len(keys):] if not l.startswith("INCOMPLETE ")]  # A3 / A6, as printed
    incs = [l for l in printed[len(keys):] if l.startswith("INCOMPLETE ")]  # A5, as printed
    if M == "new-dropped":
        news = []
    if M == "first-new-all" and FIRST:  # NEW against BEFORE's keys, not the first scan's: every other finding of RESULT
        fo = subprocess.run([sys.executable, "-I", REAL, "findings", argv[2]], capture_output=True).stdout.decode()
        news += ["NEW " + json.dumps(k) for k in (json.loads(l)["key"] for l in fo.split("\n") if l)
                 if k not in keys and not any(json.dumps(k) in n for n in news)]
    nk = lambda l: json.loads(l[len("NEW "):])  # the key of a NEW line, JSON-quoted
    if M == "count-ignored" and FIRST:  # A8 undone: NEW only for a key the first scan did not have at all
        news = [l for l in news if CF[nk(l)] == 0]
    if M == "before-keys-never-new" and FIRST:
        news = [l for l in news if nk(l) not in keys]
    if M in ("new-when-equal", "new-when-lower", "count-without-first"):
        cb = collections.Counter(keys)
        add = {"new-when-equal": lambda k: FIRST and CR[k] == CF[k],
               "new-when-lower": lambda k: FIRST and 0 < CR[k] < CF[k],
               "count-without-first": lambda k: not FIRST and CR[k] > cb[k]}[M]
        news += ["NEW " + json.dumps(k) for k in CR if add(k) and k not in {nk(l) for l in news}]
    if M == "new-hidden-by-incomplete" and incs:
        news = []
    if M == "incomplete-hidden-by-new" and news:
        incs = []
    if M == "incomplete-dropped":
        incs = []
    if M == "incomplete-name-raw":  # the file names a code scanner reported an error for, printed raw
        rd = os.path.dirname(os.path.abspath(argv[2]))
        raw = [e.get("filename") or e.get("path") or "" for n in ("semgrep", "bandit") if os.path.exists(os.path.join(rd, n + ".json"))
               for e in json.load(open(os.path.join(rd, n + ".json"))).get("errors", [])]
        incs = [l + " " + " ".join(raw) for l in incs]
    lines += news + incs
    o = "".join(l + "\n" for l in lines).encode()
    rc = 0 if all(l.startswith("GONE ") for l in lines) else rc
    if M == "new-exit-0" and all(l.startswith(("GONE ", "NEW ")) for l in lines):
        rc = 0
    if M == "incomplete-exit-0" and all(l.startswith(("GONE ", "INCOMPLETE ")) for l in lines):
        rc = 0
sys.stdout.buffer.write(o); sys.stderr.buffer.write(e)
sys.exit(rc)
PY
# control NAME MUTANT TEST: the planted fault must make TEST (Class.test_name) report FAIL or ERROR, and the run exit non-zero
control() {
  local name="$1" mutant="$2" test="$3" out rc
  out="$(env SECURITY_PASS_SCRIPT="$T/mutant.py" REAL_SECURITY_PASS="$REAL" FINDINGS_MUTANT="$mutant" python3 -I "$PYT" "$test" 2>&1)"; rc=$?
  if [ "$rc" != 0 ] && [ "$(printf '%s\n' "$out" | grep -cE "^(FAIL|ERROR): ${test#*.} \(")" -gt 0 ]; then ok "caught: $name"
  else bad "not caught: $name (exit $rc; wanted FAIL or ERROR for $test)"; fi
}
if env SECURITY_PASS_SCRIPT="$T/mutant.py" REAL_SECURITY_PASS="$REAL" FINDINGS_MUTANT=none python3 -I "$PYT" > /dev/null 2>&1; then
  ok "the pass-through wrapper passes every test (so each control fails only on its own fault)"
else bad "the pass-through wrapper fails the tests: the controls below prove nothing until it passes"; fi
control "a line number in the key"                         key-has-line              Findings.test_key_never_holds_a_line_number_and_survives_a_move
control "--changed ignored"                                changed-ignored           Findings.test_changed_keeps_code_findings_of_listed_files_only
control "a ./ name in --changed matches nothing"           dot-slash-names-unmatched Findings.test_changed_dot_slash_on_either_side
control "a changed package.json does not keep npm findings" manifest-ignored         Findings.test_changed_dependency_kept_by_lock_or_manifest
control "every severity UNKNOWN"                           severity-unknown          Findings.test_severity_from_each_tool
control "the scanners out of their fixed order"            order-reversed            Findings.test_scanner_order
control "bandit's ./ kept in the file name"                bandit-dot-slash-kept     Findings.test_bandit_dot_slash_never_makes_two_names_differ
control "a NOT RUN scanner exits 0"                        not-run-exit-0            Findings.test_a_not_run_scanner_exits_3_with_its_reason_on_stderr
control "a NOT RUN scanner says nothing on stderr"         not-run-silent            Findings.test_a_not_run_scanner_exits_3_with_its_reason_on_stderr
control "the parts that ran dropped with the part that did not" parts-dropped        Findings.test_the_parts_that_ran_are_still_read
control "U+2028, U+0085 and \\x1c printed raw"              ensure-ascii-off          Findings.test_a_hostile_file_name_and_title_stay_data
control "STILL reported as GONE"                           still-is-gone             Recheck.test_still_when_found_again_even_at_another_line
control "NOT RE-CHECKED reported as GONE"                  not-rechecked-is-gone     Recheck.test_not_rechecked_when_its_scanner_did_not_run
control "a finding from a part that did not run reported as GONE" not-rechecked-is-gone Recheck.test_a_finding_from_a_part_that_did_not_run_is_not_rechecked
control "a recheck line with its escapes undone"          recheck-escapes-undone          Recheck.test_a_hostile_key_stays_one_line_in_recheck
control "a title from Bandit's issue_text, Semgrep's message or Trivy's Match" title-from-tool-text Findings.test_a_secret_s_value_never_reaches_the_output
control "an advisory with no id printed as None"           unknown-is-none           Findings.test_an_npm_advisory_with_no_ghsa_link_and_no_source_is_unknown
control "counterexample 1: an unparsed file reported as GONE" not-rechecked-is-gone  Recheck.test_counterexample_1_a_file_the_rescan_could_not_parse_is_not_rechecked
control "counterexample 2: a missing dependency file reported as GONE" not-rechecked-is-gone Recheck.test_counterexample_2_a_dependency_file_missing_from_the_rescan_is_not_rechecked
control "a Trivy target missing from the re-scan reported as GONE" not-rechecked-is-gone Recheck.test_a_trivy_target_missing_from_the_rescan_is_not_rechecked
control "a code file the re-scan did not read reported as GONE" not-rechecked-is-gone Recheck.test_a_code_file_the_rescan_did_not_read_is_not_rechecked
control "a NEW finding not printed"                        new-dropped               Recheck.test_new_finding_in_a_file_of_before_is_listed_after_and_fails
control "a NEW finding printed but the exit 0"             new-exit-0                Recheck.test_new_finding_in_a_file_of_before_is_listed_after_and_fails
control "round 2's counterexample: Semgrep NOT RUN, no INCOMPLETE line" incomplete-dropped Recheck.test_counterexample_r2_a_scanner_not_run_in_the_rescan_is_incomplete
control "round 2's counterexample: INCOMPLETE printed but the exit 0" incomplete-exit-0 Recheck.test_counterexample_r2_a_scanner_not_run_in_the_rescan_is_incomplete
control "a NOT RUN scanner that found nothing first: no INCOMPLETE line" incomplete-dropped Recheck.test_a_not_run_scanner_that_found_nothing_the_first_time_is_incomplete
control "a NOT RUN scanner that found nothing first: exit 0" incomplete-exit-0      Recheck.test_a_not_run_scanner_that_found_nothing_the_first_time_is_incomplete
control "a code scanner's error on a file of BEFORE: no INCOMPLETE line" incomplete-dropped Recheck.test_a_code_scanner_s_error_on_a_file_of_another_scanner_s_finding_is_incomplete
control "a code scanner's error on a file of BEFORE: exit 0" incomplete-exit-0     Recheck.test_a_code_scanner_s_error_on_a_file_of_another_scanner_s_finding_is_incomplete
control "counterexample 1: no INCOMPLETE line for the two errors" incomplete-dropped Recheck.test_counterexample_1_a_file_the_rescan_could_not_parse_is_not_rechecked
control "a file name in an INCOMPLETE reason printed raw"  incomplete-name-raw       Recheck.test_an_incomplete_reason_stays_data
control "--first: a scanner that ran first and not now, no INCOMPLETE line" incomplete-dropped Recheck.test_with_first_a_scanner_that_ran_first_and_not_in_the_rescan_is_incomplete
control "--first ignored: a scanner that ran first and not now" first-ignored      Recheck.test_with_first_a_scanner_that_ran_first_and_not_in_the_rescan_is_incomplete
control "--first ignored: a finding the first scan did not have, in another file" first-ignored Recheck.test_with_first_a_finding_the_first_scan_did_not_have_is_new_in_any_file
control "--first: NEW against BEFORE, not the first scan"  first-new-all             Recheck.test_with_first_a_finding_the_first_scan_had_is_not_new
control "without --first: the NEW lines of A3 dropped"     new-dropped               Recheck.test_without_first_new_stays_in_the_files_of_before
control "a missing Trivy target's reason says it was not read" trivy-reason-says-not-read Recheck.test_a_trivy_target_missing_from_the_rescan_says_it_is_not_listed
control "round 3's counterexample: a key held more times than first is not NEW" count-ignored Recheck.test_counterexample_r3_a_weakness_moved_into_a_file_with_the_same_key_is_new
control "--first: counts ignored, a key of BEFORE held more times is not NEW" count-ignored Recheck.test_with_first_a_key_held_more_times_is_new_once_even_when_before_has_it
control "--first: a key of BEFORE is never NEW"            before-keys-never-new     Recheck.test_with_first_a_key_held_more_times_is_new_once_even_when_before_has_it
control "--first: a key held as often as the first scan is NEW" new-when-equal       Recheck.test_with_first_a_key_held_as_often_or_less_often_is_not_new_and_fewer_is_still
control "--first: a key held less often than the first scan is NEW" new-when-lower   Recheck.test_with_first_a_key_held_as_often_or_less_often_is_not_new_and_fewer_is_still
control "--first: a key still there, fewer times, reported as GONE" gone-when-fewer  Recheck.test_with_first_a_key_held_as_often_or_less_often_is_not_new_and_fewer_is_still
control "without --first: a count rise reported as NEW"    count-without-first       Recheck.test_without_first_a_count_rise_is_not_new
control "A9: a NEW line hidden by an INCOMPLETE one"       new-hidden-by-incomplete  Recheck.test_a_new_finding_and_an_incomplete_scanner_are_both_printed
control "A9: an INCOMPLETE line hidden by a NEW one"       incomplete-hidden-by-new  Recheck.test_a_new_finding_and_an_incomplete_scanner_are_both_printed
cp "$B" "$T/doc.md"; perl -ni -e 'print unless /recheck/' "$T/doc.md"
if doc_says "$T/doc.md" > /dev/null; then bad "not caught: the reference with its recheck lines removed"; else ok "caught: the reference with its recheck lines removed"; fi
for cut in 'INCOMPLETE' '--first'; do  # each amendment's lines taken out of a copy must fail the A5-A6 check
  cp "$B" "$T/doc.md"; CUT="$cut" perl -ni -e 'print unless /\Q$ENV{CUT}\E/' "$T/doc.md"
  if doc_amended2 "$T/doc.md" > /dev/null; then bad "not caught: the reference with its lines matching $cut removed"
  else ok "caught: the reference with its lines matching $cut removed"; fi
done
for cut in 'only when' '\btitle\b' '\bNEW\b'; do  # each amendment's lines taken out of a copy must fail the A1-A3 check
  cp "$B" "$T/doc.md"; CUT="$cut" perl -ni -e 'print unless /$ENV{CUT}/' "$T/doc.md"
  if doc_amended "$T/doc.md" > /dev/null; then bad "not caught: the reference with its lines matching $cut removed"
  else ok "caught: the reference with its lines matching $cut removed"; fi
done
cp "$B" "$T/doc.md"; CUT="$A8_WORDS" perl -ni -e 'print unless /$ENV{CUT}/' "$T/doc.md"  # A8's lines taken out
if doc_amended3 "$T/doc.md" > /dev/null; then bad "not caught: the reference with its A8 lines removed"
else ok "caught: the reference with its A8 lines removed"; fi

[ ! -s "$ERRF" ] && ok "the whole run wrote nothing to stderr" || bad "the run wrote to stderr (a bad regex or an undefined helper fails here, not silently)"
[ "$fail" = 0 ] && echo "ALL PASSED" || { echo "SOME FAILED"; exit 1; }
