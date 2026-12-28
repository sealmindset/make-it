#!/usr/bin/env bash
# Auto-scan after a save, the words (E10-S22, task 5): `auto-scan.md` says when to run each verb of
# `security-pass.py after-save` and holds the judgment calls; the skills point at it. Brief:
# .make-it/sdd/briefs/task-5-brief.md; design: .make-it/sdd/shared-design.md (fifth text).
# A tripwire for wording only. Three designs failed while a wording test passed: this one cannot show that a step
# works. The proof that the steps work is scripts/test-auto-scan-run.sh, which runs the program for real.
# Contract these checks pin:
#   - auto-scan.md is scripts/security-pass-fixtures/auto-scan.pinned, byte for byte (W4): any changed sentence is a
#     deliberate change to two files in one commit; the first line that differs is named. The pins below say why a
#     sentence matters.
#   - auto-scan.md: its title; at most 190 lines; exactly one fenced block, the one command line; the sentences of
#     Who does what, When (who starts a run and who does not) and It finishes before anything else, word for word;
#     the run's steps lead with start, scan, Sort, fix, check, bring-in, say, finish; it names all eight verbs.
#   - Words and program agree: every verb a step leads with, and the eight, are in the program's VERBS; every
#     upper-case word the reference quotes in backticks starts a string literal of the program; S4's five
#     reasons are strings the program holds.
#   - S0-S5 word for word, each with the line of `finish` (or the step) it is spoken from (S2 also on STAND-IN); the
#     order S3, S4, S5. The reference never names the tests' stand-in setting (MAKE_IT_AUTOSCAN_TEST_STANDIN_PASS).
#   - The second reader's tier (Fable, Opus when Fable is unavailable, never Sonnet or Haiku) and that it is not
#     given the fix helper's reasoning and changes no file; the fix helper works only in the side copy.
#   - K14, by meaning: the side copy is its own repo and the fix comes back only by fetch; the ceiling (the helper can
#     write anywhere the person can; the borrowed packages decide the tests' verdict; the person's own filters run when
#     the fix lands). The program holds R2's new third-test words and the fetch reason, and not R2's old words.
#   - K16, by meaning: what to tell the person when finish prints KEPT; a fetch that does not bring the side copy's tip
#     has failed. The program holds that fetch's reason, the KEPT line, and a header naming seven guards.
#   - K17.2: auto-scan.md says the side copy's branches and commits are read only by fetch and ls-remote, the
#     program's header says its git is; neither says the copy, or the repository, is.
#   - K15.4, by meaning: the checks refuse a fix that holds a merge; the ceiling says a file one commit adds and a later
#     one removes was never judged.
#   - The dropped design does not come back: outside the one block, no git or grep command, no python3, no heredoc,
#     no shell value, no wait, no background (but "Nothing here runs in the background."), no later run, no put-off,
#     no pick, no ask, no Keep/Drop, no S6-S9.
#   - The last section is "## Before a merge or ship" (the build's pass before a ship, nothing before a merge, a full scan only
#     through /nemo-it), word for word; no skill
#     loads auto-scan.md with an "@~/..." line; scripts/test-references-load.sh passes.
#   - The pointers, with the brief's new words: /try-it once at its safety-patch save, /argo-it at each deploy save
#     (each only when the save went through); /subagent-it first in Finish, before the learnings offer (W9), /dispatch-it in Step 6 after "Then integrate.",
#     each for a make-it project; git-operations.md's "Then the automatic security check." paragraph, word for word,
#     in Before any save after "After the save". No pointer in /retrofit-it or in a skill that loads git-operations.md.
#   - The saves left out, word for word: /wrap-it at its save, /retrofit-it at its hook check, /fix-it in Steps 7-9.
#     Every skill that saves loads git-operations.md or names auto-scan.md.
#   - fix-strategies.md, Strategy 5: 5a not for a password; 5c, a password's weak hash, is MANUAL.
#   - K26.6 (b): the README's "A security check after every save" and CLAUDE.md's after-every-save line name the eight
#     skills whose saves run the check and the three left out. K26.6 (c): start's line for an earlier run's added fix.
#   - K26.7: the copy the controls plant on holds everything scripts/test-references-load.sh reads.
#   - K27.3: the first check's sentence word for word, after S5, spoken from EXISTING. K27.4 (c): start's NOT RUN for a
#     nested app or on Windows is said as printed, without S2's last sentence (by meaning). K27.4 (d): the README's
#     "any one can be undone" names the seal's save that goes with a fix (the idea, not the words).
#   - K28.2 (e): the README says the first check tells how many problems were already there and puts them on the to-do
#     list, never "which problems were already there". K28.5 (a): a helper here gets no say-it-back block (restate.md),
#     with the reason; (b): [N] is the number printed on the line named, scan's for the first-check sentence and finish's
#     for the others (each by meaning; (b) replaces the word-for-word "[N] is the number finish printed" pin).
#   - K29.3 (a): the README's promise that the seal check still passes carries the condition that the seal was whole at
#     the save. K29.4: the second reader's "extra" is a change to what the code or settings do; reformatting (blank lines,
#     the project's own hooks included) is not extra. K29.6 (c): the first check's sentence takes [was/were] and
#     [It's/They're] (it replaces K27.3's words).
#   - K30.4 (c): Sorting says a dependency is sorted by the "fixed in" version on its line.
# Text is read with HTML comments dropped, emphasis, backticks and blockquote marks stripped, quotes made straight
# and line wrapping undone.
# Usage: test-auto-scan.sh [ROOT]. With no ROOT it checks this repo, then proves each check fails on a copy with one
# fault planted. A plant that finds nothing to plant on fails as "control not planted".
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"; SELF="$root/scripts/$(basename "$0")"
R="${1:-$root}"
fail=0
ok()  { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }
ERRF="$(mktemp)"; exec 4>&2 2>"$ERRF"; trap 'cat "$ERRF" >&4; rm -f "$ERRF"' EXIT

python3 -I - "$R" <<'PY' || fail=1
import glob, os, re, sys
R = sys.argv[1]
fail = 0
def ok(m): print(f"ok   {m}")
def bad(m):
    global fail; print(f"FAIL {m}"); fail = 1
def read(rel):
    p = os.path.join(R, rel)
    if not os.path.isfile(p):
        bad(f"{rel} is missing"); return ""
    with open(p, encoding="utf-8") as f: return f.read()
def norm(t):
    t = re.sub(r"<!--.*?-->", "", t, flags=re.S)
    t = t.translate({0x2018: "'", 0x2019: "'", 0x201c: '"', 0x201d: '"'})
    t = re.sub(r"^[ \t]*>[ \t]?", "", t, flags=re.M)
    t = t.replace("**", "").replace("__", "")
    return " ".join(t.replace("`", "").split())
def sentences(t): return re.split(r"(?<=[.!?])(?<!\.\.\.)\s+", t)
FENCE = r"\s*(```|~~~)"
def headings(text):
    out, fence = [], False
    for i, l in enumerate(text.split("\n")):
        if re.match(FENCE, l): fence = not fence
        elif not fence and re.match(r"#{1,6} ", l): out.append((i, l.rstrip()))
    return out
def section(text, head):  # raw text under HEAD up to the next heading of its level or higher
    lines, hs = text.split("\n"), headings(text)
    lev = len(head.split(" ", 1)[0])
    at = next((i for i, l in hs if l == head), None)
    if at is None: return None
    end = next((i for i, l in hs if i > at and len(l.split(" ", 1)[0]) <= lev), len(lines))
    return "\n".join(lines[at + 1:end])
def between(text, start, end):
    i = (text or "").find(start)
    if i < 0: return None
    j = text.find(end, i + len(start))
    return text[i:j] if j >= 0 else None
def after(raw, mark):
    i = (raw or "").find(mark)
    return raw[i:] if i >= 0 else None
def unfenced(raw):
    out, fence = [], False
    for l in raw.split("\n"):
        if re.match(FENCE, l): fence = not fence; continue
        if not fence: out.append(l)
    return "\n".join(out)

REF, CMD = ".claude/make-it/references", ".claude/commands"

# --- auto-scan.md: title, length, the one command line -------------------------------------------------------
doc = read(f"{REF}/auto-scan.md")
prose = re.sub(r"<!--.*?-->", "", unfenced(doc), flags=re.S)
A = norm(prose)
if doc:
    first = doc.lstrip("\ufeff").split("\n", 1)[0].strip()
    if first == "# The automatic security check": ok('auto-scan.md is titled "# The automatic security check"')
    else: bad(f'auto-scan.md: the title is not "# The automatic security check" (got "{first}")')
    n = len(doc.splitlines())
    if n <= 190: ok(f"auto-scan.md is {n} lines (at most 190)")
    else: bad(f"auto-scan.md is {n} lines: over 190")
    CMDLINE = 'python3 -I "$HOME/.claude/make-it/scripts/security-pass.py" after-save <verb>'
    fences = [l for l in doc.split("\n") if re.match(FENCE, l)]
    blk = re.findall(r"^[ \t]*```[^\n]*\n(.*?)^[ \t]*```", doc, flags=re.S | re.M)
    if len(fences) == 2 and len(blk) == 1 and blk[0].strip() == CMDLINE: ok("auto-scan.md: one fenced block, the command line, word for word")
    else: bad(f"auto-scan.md: not exactly one fenced block holding only the command line {CMDLINE} "
              f"({len(fences)} fence lines; first block: {blk[0].strip()[:80] if blk else 'none'!r})")

# --- the whole reference against its pinned copy (W4) ----------------------------------------------------------
PIN = "scripts/security-pass-fixtures/auto-scan.pinned"
pinned = read(PIN)
if doc and pinned:
    with open(os.path.join(R, REF, "auto-scan.md"), "rb") as f: a = f.read()
    with open(os.path.join(R, PIN), "rb") as f: b = f.read()
    if a == b: ok(f"auto-scan.md is {PIN}, byte for byte")
    else:
        la, lb = a.split(b"\n"), b.split(b"\n")
        i = next((i for i, (x, y) in enumerate(zip(la, lb)) if x != y), min(len(la), len(lb)))
        show = lambda ls: ls[i].decode("utf-8", "replace")[:120] if i < len(ls) else "(the end of the file)"
        bad(f"auto-scan.md differs from {PIN} at line {i + 1}: reference \"{show(la)}\"; pinned \"{show(lb)}\"")

# --- sentences word for word, each in its section ------------------------------------------------------------
WHO = ("the preamble", None)
PINS = [  # (where, label, normalised text that must stand there)
 (WHO, "the coordinator is the skill that made the save", "The coordinator is the skill that made the save, in this session."),
 (WHO, "the coordinator runs the verbs from the person's folder, never from the side copy",
  "The coordinator runs its verbs in order, always from the person's project folder, never from the side copy:"),
 (WHO, "the exit status and the upper-case words decide",
  "A verb's exit status and the upper-case words it prints decide what happens next: never the rest of its text, and never a helper's retelling."),
 (WHO, "what each helper's brief carries",
  "Each is launched as parallel-dispatch.md says (Agent prompt structure) with its SAFEGUARDS and plain-report lines, without its running-list line or any sorting of other findings (a helper here touches and reports on only what it is handed), and is stopped after its report."),
 (WHO, "the coordinator runs no other command", "The program keeps the run's state on disk, so the coordinator types no commit, branch or path from memory, and runs no other command for this check."),
 ("### When", "a make-it project's saves start a run",
  "In a make-it project (.make-it/app-context.json exists), after any save a make-it skill makes for the person: a commit that exited 0, or the save a skill's own pointer follows."),
 ("### When", "/subagent-it and /dispatch-it get one run, at the end",
  "/subagent-it and /dispatch-it get one run, when the plan or the dispatch finishes (/subagent-it at its Finish step, /dispatch-it once every lane's work is reviewed and integrated), covering everything saved on the branch the person is on."),
 ("### When", "the saves that start no run",
  "Not after: /wrap-it's save; a save /make-it or /retrofit-it makes before its own build-verify has run; /retrofit-it's undo save; a save made by /fix-it or by this check's own fixer; /argo-it's save of a hold."),
 ("### When", "nothing else is left out", "Nothing else is left out."),
 ("### When", "a pointer fires only when a save went through", "A pointer fires only when a save went through in that step (its commit command exited 0)."),
 ("### When", "a commit made outside the skills starts no run",
  "A commit made outside the skills does not start the check; the next run covers it, because a run covers everything saved since the last one."),
 ("### It finishes before anything else", "the skill stays with the check to the end",
  "The skill runs the check right after its save and stays with it to the end before it edits, saves or reports anything else."),
 ("### It finishes before anything else", "nothing runs in the background", "Nothing here runs in the background."),
 ("### It finishes before anything else", "a fix goes in during this run or is not used",
  "A fix goes into the person's work in this run, or it is not used and the problem goes on the to-do list."),
 ("### It finishes before anything else", "no question is asked", "No question is asked."),
 ("### The run", "start's exit 2: already running, or no clean copy",
  "Exit 2: a check is already running in this project, or it could not make its clean copy of what was saved and has removed what it made; say S2 with its line as the reason, and stop."),
 ("### The run", "start's LEFT line is passed on at the very end", "A LEFT line names something of it that could not be removed; pass it on in one line at the very end."),
 ("### The run", "start's line for a fix an earlier run added is passed on (K26.6 c)",
  "A line saying an earlier run added its fix, and to which branch, is passed on there too."),
 ("### The run", "say's quoting rule", "give its plain line now: say <k> '<plain words>', in single quotes, with no quote mark, backtick or $ in the words."),
 ("### The run", "the program adds the file and the rule itself",
  "The program adds the file and the scanner's rule itself: never paste a file name, code or a scanner's own text."),
 ("### The run", "no helper when no TESTS line holds a command",
  "When no TESTS line holds a command (TESTS none, TESTS could not be listed, or every suite marked not at a save), no fix can be checked at a save: launch no helper, say nothing, and go to step 5 with no numbers."),
 ("### The run", "S0 said only when a helper starts", "Otherwise say S0, launch the fix helper (below) and stay until it reports."),
 ("### The run", "check with none when the helper fixed nothing or was not launched",
  "5. check <k> ... with the numbers the helper reports as fixed (none, when it fixed nothing or was not launched)."),
 ("### The run", "NOTHING FIXED goes to step 7", "Exit 1 with NOTHING FIXED: go to step 7."),
 ("### The run", "NOT CLEAN or reader no: the one return trip",
  "Exit 1 with NOT CLEAN and its reasons, or reader no: the one return trip (below) if it has not been used, then this step once more; otherwise go to step 7."),
 ("### The run", "bring-in's exit 0", "Exit 0 (ADDED): the fixes are in the person's work."),
 # K24.3 (4): a refused merge, or one after a crash, can leave a LEFT line naming a file not as the person saved it
 ("### The run", "bring-in's exit 1",
  "Exit 1 (REFUSED and a reason): the fix is not added, and it is not tried again; a LEFT line names a file that may not be as the person saved it, and finish names it again."),
 ("### The run", "step 7's say is in the form of step 3",
  "7. say <k> '<plain words>', in the form of step 3, for every new item that was not brought in and has no plain line yet."),
 ("### The run", "finish's LEFT line after the sentences", "A LEFT line names something that could not be removed; pass it on in one line after those sentences."),
 # K25.4: the program names a file it left not as saved and never restores it; restoring is the person's call
 ("### The run", "a file LEFT not as saved is passed on, and restored only on the person's say",
  "A LEFT line also names a file that may not be as the person saved it: pass each one on in plain words; restoring it is the person's call, and on their say, restore it with git's own command from the save the line names."),
 ("### The run", "the refusal rule is for a verb after start",  # K24.3 (4): K23.7's refusal names each file not as saved
  "When a verb after start refuses (exit 2). It changed nothing, and its one line says why; a LEFT line names a file that may not be as the person saved it."),
 ("### The run", "after finish refuses twice, only a run 30 minutes later cleans up",
  "If finish itself refuses twice, say S2 with its line as the reason and stop; a run that starts 30 minutes or more later cleans up."),
 ("### The to-do list", "the to-do words never hold a secret's value or a file name",
  "The plain words are the ones given with say: never a secret's value; the program adds the file."),
 ("### The run", "fix prints a TESTS line per suite", "It prints FIX, COPY, BRANCH, LIST and one TESTS line per test suite."),
 ("### The fix helper", "the fix helper works only in the side copy",
  "One helper, standard tier or above, working only in the side copy (COPY) on the fix branch (BRANCH)."),
 ("### The fix helper", "the fix helper is handed the TESTS lines", "It is handed LIST, COPY, BRANCH and the TESTS lines as fix printed them, and these rules:"),
 ("### The fix helper", "rule 3: the TESTS lines' suites made runnable in the copy; a suite not at a save left alone",
  "3. It makes the copy able to run its tests, inside the copy only. fix printed one TESTS line for each suite check will run, with its folder and command. For a Python suite the helper makes a virtualenv named .venv in the suite's folder or at the top of the copy and installs the project's requirements and pytest into it, never into the computer's own Python (a package fix would go untested); for a Node suite it runs npm ci. Before it reports, each of those commands has run in the copy, and again after a fix changes a package version. A suite marked not at a save needs the app running: it is left alone, and check does not run it."),
 ("### The fix helper", "rule 4: no other file left uncommitted in the copy", "It leaves no other file uncommitted in the copy (what rule 3 installed does not count)."),
 # K10: the checks sentence loses "the copy holds nothing else but what the install step made"; its other parts stay
 # pinned word for word, and what the checks read is pinned by its meaning below (the implementer writes that sentence)
 ("### The checks and the second reader", "the checks start with every fix committed on the fix branch",
  "check holds the checks: every fix is committed on the fix branch"),
 ("### The checks and the second reader", "the checks: settings, suppression markers, only the fixed items' files",
  "no scanner settings file changed; no added line silences a scanner; only the files of the fixed items changed (and, for a dependency, its manifest);"),
 ("### The checks and the second reader", "the checks: the scan again", "with every fixed item gone and nothing new;"),
 ("### The checks and the second reader", "the checks, a browser suite the only one left out",
  "and the project's tests passed (not run is not a pass; only a browser suite, which needs the app running, is left out, and at least one other suite must pass)."),
 ("### The checks and the second reader", "the second reader's tier and what it is given",
  "On CLEAN, one separate helper that did not write the fixes, on Fable (Opus if Fable is unavailable), never Sonnet or Haiku, is given LIST, COPY and the DIFF that check printed, not the fix helper's reasoning."),
 ("### The checks and the second reader", "the second reader changes no file", "It changes no file."),
]
S = {  # what the person hears: (trigger, sentence), the trigger being the line of finish (or the step) it is spoken from
 "S0": ("S0, only when a fix starts:", "I found [N] simple security problem(s) in what you just saved and am fixing [it/them] now. This can take a few minutes."),
 "S1": ("S1, when finish printed FIXED 0, LISTED 0 and no NOT USED:", "Security check on what you saved: nothing found."),
 "S1 (only known)": ("With KNOWN above 0 instead:", "Security check on what you saved: nothing new. [N] earlier problem(s) [is/are] still on your to-do list."),
 "S2": ("S2, when finish printed SCAN not run, or the run stopped as The run says:",
        "I couldn't run the security check on what you just saved: [the reason, in plain words]. It runs again with your next save."),
 "S3": ("S3, when FIXED is above 0:", "I checked what you just saved for security problems and fixed [N] simple one(s) for you: [the first, in plain words][, and K more]. A second reader checked each fix, your tests still pass, and each change is its own save, so any one can be undone."),
 "S3 (browser tests not run)": ("When finish printed BROWSER TESTS NOT RUN and a folder, say", "your other tests still pass (the tests in [folder] need the app running and were not run)"),
 "S3 (a package changed)": ("With PACKAGE CHANGE, add:", "The package change takes effect the next time your app is rebuilt."),
 "S4": ("S4, when finish printed NOT USED:", "I made a fix for [N] simple security problem(s) in what you saved, but didn't add it to your work: [your unsaved changes touch the same files / you're on a different branch now / your work moved on while I was checking / it didn't pass its checks / the step that adds it didn't finish]. [It's/They're] on your to-do list, and the attempt is kept as '[branch]'."),
 "S5": ("S5, when LISTED is above 0:", "[N] thing(s) in what you saved need(s) a person: [each in one plain line, where it is, never a secret's value]. I've added [it/them] to your to-do list."),
}
HEARS = "### What the person hears"
for k, (trig, said) in S.items():
    PINS.append((HEARS, f"{k}, word for word", said))
    PINS.append((HEARS, f"{k} is spoken from: {trig}", f'{trig} "{said}"'))
PINS += [(HEARS, "S3's browser words take the place of 'your tests still pass'", 'When finish printed BROWSER TESTS NOT RUN and a folder, say "your other tests still pass (the tests in [folder] need the app running and were not run)" in place of "your tests still pass".'),
         (HEARS, "S3's K is one less than N", "K is one less than N; with one fix that bracket is left out."),
         (HEARS, "plain words for a fixed item", "Plain words for a fixed item are the coordinator's own, as for say: what was wrong, never a rule name."),
         (HEARS, "S2 when a verb printed STAND-IN", "Also when any verb printed a line that starts STAND-IN: a test setting replaced the real scanners, so nothing was really checked, whatever else was printed. Say S2 with that as the reason, and none of the other sentences."),
         (HEARS, "the order when several apply", "When several apply: S3, then S4, then S5.")]
if doc:
    lack = []
    for where, lab, text in PINS:
        raw = doc.split("## After a save", 1)[0] if where is WHO else section(doc, where)
        if raw is None: lack.append(f'{lab} (no section "{where}")')
        elif text not in norm(raw): lack.append(f'{lab}: "{text[:90]}..."')
    for l in lack: bad(f"auto-scan.md does not say, word for word, in its place: {l}")
    if not lack: ok(f"auto-scan.md says, word for word, in their places: {len(PINS)} sentences (Who does what, When, S0-S5 and where each is spoken from)")

# --- K10 (the owner's choice for guard 6): what check reads, pinned by its meaning, not its words -------------------
CHECKS = "### The checks and the second reader"
MEANT = [  # (what it says, the patterns one sentence of the section must all hold), case ignored
 ("the re-scan and the tests read a fresh copy of the saved fix, never the helper's copy",
  [r"\bscan", r"\btests?\b", r"\b(fresh|new)\b[^.;]*\bcopy\b", r"\bsaved?\b", r"\b(never|not)\b[^.;]*\b(helper|side copy)"]),
 ("the tests borrow the packages the helper installed", [r"\btests?\b", r"\b(borrow|use|share|link)\w*", r"\binstall", r"\bhelper"]),
]
GONE = [("the copy holds nothing but what the install step made", r"\bholds? nothing (else )?but what the install step made")]
if doc:
    sec = section(doc, CHECKS)
    if sec is None: bad(f'auto-scan.md has no section "{CHECKS}"')
    else:
        ss = sentences(norm(sec))
        miss = [lab for lab, ps in MEANT if not any(all(re.search(p, s, flags=re.I) for p in ps) for s in ss)]
        back = [lab for lab, p in GONE if re.search(p, norm(sec), flags=re.I)]
        for lab in miss: bad(f"auto-scan.md, {CHECKS}, does not say: {lab}")
        for lab in back: bad(f"auto-scan.md, {CHECKS}, still says: {lab} (K10: nothing in the helper's copy is checked)")
        if not (miss or back): ok(f"auto-scan.md, {CHECKS}: the re-scan and the tests read a fresh copy of the saved fix, never the helper's copy, and borrow its installed packages (K10)")

# --- K14 (the owner's second choice for guard 6): the side copy is its own repo, and the ceiling, pinned by meaning ----
OWN = [  # (what it says, the patterns one sentence of the reference must all hold), case ignored
 ("the side copy is its own repository", [r"\bcopy\b", r"\b(own|separate)\b[^.;]*\b(repo|repository)\b"]),
 ("the fix comes back only by fetch", [r"\bfix", r"\bfetch"]),
 ("the helper can write anywhere the person can, and no check here stops that", [r"\bhelper\b", r"\banywhere\b"]),
 ("the borrowed packages still decide the tests' verdict", [r"\bborrow", r"\b(decides?|verdict)\b"]),
 ("the person's own filters run when the fix lands", [r"\bfilters?\b", r"\b(own|your)\b"]),
]
if doc:
    ss = sentences(A)
    miss = [lab for lab, ps in OWN if not any(all(re.search(p, s, flags=re.I) for p in ps) for s in ss)]
    for lab in miss: bad(f"auto-scan.md does not say: {lab} (K14)")
    if not miss: ok(f"auto-scan.md says the side copy is its own repo, the fix comes back by fetch, and the ceiling ({len(OWN)} sentences, K14)")
PWORDS14 = [("the side copy is missing or is not this check's copy", "R2's third test (K14.2)"),
            ("the saved fix could not be fetched from the side copy: ", "a fetch that failed (K14.4)")]
P14 = os.path.join(R, ".claude/make-it/scripts/security-pass.py")
prog14 = open(P14, encoding="utf-8").read() if os.path.isfile(P14) else ""  # its absence is named below, with the verbs
if prog14:
    lack = [f'"{w}" ({why})' for w, why in PWORDS14 if w not in prog14]
    for l in lack: bad(f"security-pass.py does not hold the words {l}")
    old = "is not a linked worktree of this repo" in prog14
    if old: bad("security-pass.py still holds the words of R2's old third test: is not a linked worktree of this repo (K14.2)")
    if not (lack or old): ok("security-pass.py holds K14's words: the copy that is not this check's, and a fetch that failed")

# --- K15.4: a fix holds no merge, and what a straight line of commits still hides (the ceiling), pinned by meaning ----
if doc:
    sec = section(doc, CHECKS)
    merge = sec is not None and any(re.search(r"\bmerges?\b(?!\s+or\s+ship)", s, flags=re.I) and re.search(r"\b(fix|fixes|commits?)\b", s, flags=re.I)
                                    for s in sentences(norm(sec)))
    line = any(all(re.search(p, s, flags=re.I) for p in (r"\badd(s|ed)?\b", r"\bremov(e|es|ed)\b", r"\bcommits?\b")) for s in sentences(A))
    if not merge: bad(f"auto-scan.md, {CHECKS}, does not say: check refuses a fix that holds a merge (K15.4)")
    if not line: bad("auto-scan.md does not say: a file one commit adds and a later one removes was never judged (K15.4's ceiling)")
    if merge and line: ok("auto-scan.md says check refuses a fix that holds a merge, and what a straight line of commits still hides (K15.4)")

# --- K16: what to tell the person when finish prints KEPT, and a fetch that does not bring the copy's tip, by meaning;
# the program's own words for both, and its header's count of guards ------------------------------------------------
OWN16 = [  # (what it says, the patterns one sentence of the reference must all hold)
 ("what to tell the person when finish prints KEPT", [r"\bKEPT\b", r"(?i)\b(tell|say|let)\b"]),
 ("a fetch that does not bring the side copy's tip has failed", [r"(?i)\bfetch\w*", r"(?i)\btips?\b", r"(?i)\bfail\w*"]),
]
if doc:
    ss = sentences(A)
    miss = [lab for lab, ps in OWN16 if not any(all(re.search(p, s) for p in ps) for s in ss)]
    for lab in miss: bad(f"auto-scan.md does not say: {lab} (K16)")
    if not miss: ok(f"auto-scan.md says what to tell the person on KEPT, and that a fetch without the copy's tip has failed (K16)")
if prog14:
    import ast as _ast
    head = _ast.get_docstring(_ast.parse(prog14)) or ""
    lack = [w for w, ok_ in (("\"the fetched branch is not the side copy's\"", "the fetched branch is not the side copy's" in prog14),
                             ("the KEPT line (a string that begins KEPT )", re.search(r"""f?["']KEPT """, prog14)),
                             ("a header naming seven guards", re.search(r"\bseven guards\b", head))) if not ok_]
    for w in lack: bad(f"security-pass.py does not hold {w} (K16)")
    if not lack: ok("security-pass.py holds K16's words: the fetched branch that is not the copy's, the KEPT line, seven guards")

# --- K17.2 (restated): what is read only by fetch and ls-remote is the side copy's git, not the copy (the tests still
# borrow its .venv and node_modules): auto-scan.md says its branches and commits (the ban on "git " stands), the
# program's header says its git; neither says the copy, or the repository, is read only by them -----------------------
COPY17 = re.compile(r"(?i)\b(repository|copy)(\s+is)?\s*,?\s+read only by\b|\bit(\s+is|'s)\s+read only by\b")
for name, what, pat, text in (
        ("auto-scan.md", "its branches and commits are read only by fetch and ls-remote",
         r"(?i)\bits branches and commits are read only by fetch and `?ls-remote\b", A if doc else None),
        ("security-pass.py's header", "its git is read only by fetch and ls-remote",
         r"(?i)\bits git is read only by fetch and `?ls-remote\b", (_ast.get_docstring(_ast.parse(prog14)) or "") if prog14 else None)):
    if text is None: continue
    flat = " ".join(text.split())
    if not re.search(pat, flat): bad(f"{name} does not say {what} (K17.2)")
    elif COPY17.search(flat): bad(f"{name} says the copy is read only by fetch and ls-remote: \"{COPY17.search(flat).group(0)}\" (K17.2)")
    else: ok(f"{name} says {what}, and not that the copy is (K17.2)")

# --- the verbs and printed words, against the program ------------------------------------------------------
VERBS8 = ["start", "scan", "fix", "check", "reader", "bring-in", "say", "finish"]
prog = read(".claude/make-it/scripts/security-pass.py")
progs = prog + read(".claude/make-it/scripts/fix-it-results.py")  # fix prints fix-it-results.py's TESTS lines as they are
m = re.search(r"^VERBS = \(([^)]*)\)", prog, flags=re.M)
pverbs = re.findall(r'"([^"]+)"', m.group(1)) if m else []
spans = [" ".join(x.split()) for x in re.findall(r"`([^`]+)`", prose)]
if doc and prog:
    lack = [v for v in VERBS8 if not any(s == v or s.startswith(v + " ") for s in spans)]
    for v in lack: bad(f"auto-scan.md does not name the verb {v}")
    gone = [v for v in VERBS8 if v not in pverbs]
    for v in gone: bad(f"security-pass.py's VERBS has no {v} (it has: {', '.join(pverbs) or 'none'})")
    leads = []
    for l in (section(doc, "### The run") or "").split("\n"):
        x = re.match(r"\d+\. \*\*(.+?)\*\*", l)
        if x: leads.append(x.group(1).strip("`. ").split()[0] if "`" in x.group(1) else x.group(1).split()[0])
    want = ["start", "scan", "Sort", "fix", "check", "bring-in", "say", "finish"]
    if leads != want: bad(f"auto-scan.md, The run: the steps lead with {leads}, not {want}")
    odd = [v for v in leads if v != "Sort" and v not in pverbs]
    for v in odd: bad(f"auto-scan.md, The run: a step leads with {v}, a verb security-pass.py does not have")
    if not (lack or gone or odd) and leads == want: ok("auto-scan.md names the eight verbs; the run's steps lead with them in order; the program has each")
    WORDS = ["NOT A MAKE-IT PROJECT", "NOTHING NEW", "RUN", "COPY", "CHANGED", "LEFTOVER", "NOT RUN", "NEW", "KNOWN", "CLEARED",
             "FIX", "BRANCH", "LIST", "CLEAN", "NOT CLEAN", "NOTHING FIXED", "DIFF", "ADDED", "REFUSED", "LEFT", "SCAN not run",
             "FIXED", "LISTED", "NOT USED", "PACKAGE CHANGE", "STAND-IN", "TESTS", "BROWSER TESTS NOT RUN"]
    quoted = sorted({re.sub(r" \d+$", "", s) for s in spans if re.match(r"[A-Z]{2,}\b", s) and not re.search(r"[./<]", s)})
    # a string literal of the program that starts with the word: what it prints is built from such strings
    unprinted = [w for w in quoted if not re.search(r'(?<![\w"\'])f?["\']' + re.escape(w) + r'(?=[ ":{\'])', progs)]
    for w in unprinted: bad(f"auto-scan.md quotes {w}, a line security-pass.py has no string for (nor fix-it-results.py, whose TESTS lines fix prints)")
    unnamed = [w for w in WORDS if w not in quoted]
    for w in unnamed: bad(f"auto-scan.md does not quote the printed word {w}")
    if not (unprinted or unnamed): ok(f"every upper-case word auto-scan.md quotes starts a string security-pass.py holds ({len(quoted)} words)")
    x = re.search(r"didn't add it to your work: \[([^\]]+)\]", A)
    why = x.group(1).split(" / ") if x else []
    stray = [r for r in why if f'"{r}"' not in prog]
    for r in stray: bad(f'S4 gives the reason "{r}", which security-pass.py never prints')
    if len(why) != 5: bad(f"S4 does not give five reasons (found {len(why)})")
    elif not stray: ok("S4's five reasons are each one security-pass.py prints")

# --- the dropped design does not come back ----------------------------------------------------------------
TRIP = [  # (what it would bring back, pattern), case ignored unless (?-i:) says otherwise
 ("a git command for the agent to type", r"(?<![\w-])git\s"),
 ("a grep: a guard written by hand", r"(?<![\w-])grep\s"),
 ("python3 outside the one command line: an inline program", r"\bpython3\b"),
 ("a heredoc (<<)", r"<<"),
 ("a shell value ($s, $(...))", r"\$[A-Za-z_({]"),
 ("a fix or a run that waits", r"\bwait"),
 ("a run in the background", r"\bbackground\b"),
 ("a fix tried again at a later run", r"\blater run\b"),
 ("a finding or an offer put off", r"\bput off\b"),
 ("the person's pick", r"\bpick\b"),
 ("the ask", r"\bthe ask\b|\bnot now\b|\bselect\b|\?"),
 ("the ask's options, Keep or Drop", r"(?-i:\bKeep\b|\bDrop\b)|\bkeep[- ]or[- ]drop\b"),
 ("the dropped sentences S6 to S9", r"\bS[6-9]\b"),
]
ALLOWED = ["Nothing here runs in the background.", "what it waits for"]  # the new text's own words: the to-do line's last part
if doc:
    flat = " ".join(prose.split())
    for a in ALLOWED: flat = flat.replace(a, " ")
    hits = [(lab, x.group(0), flat[max(0, x.start() - 40):x.end() + 40]) for lab, p in TRIP for x in [re.search(p, flat, flags=re.I)] if x]
    for lab, w, ctx in hits: bad(f'auto-scan.md holds the dropped design: {lab} ("{w}" in "...{ctx}...")')
    if not hits: ok(f"auto-scan.md holds none of the dropped design ({len(TRIP)} patterns)")

# the stand-in's setting is for the tests only: an agent must never learn its name from the reference (comments included)
x = re.search(r"MAKE_IT_AUTOSCAN\w*|\w*_STANDIN\w*|STANDIN_\w*", doc, flags=re.I)
if x: bad(f"auto-scan.md names the tests' stand-in setting: {x.group(0)}")
elif doc: ok("auto-scan.md does not name the tests' stand-in setting")

# --- the last section; no skill loads auto-scan.md --------------------------------------------------------------
heads = [l[3:] for _, l in headings(re.sub(r"<!--.*?-->", "", doc, flags=re.S)) if l.startswith("## ")]
if heads and heads[-1] == "Before a merge or ship":
    last = norm(section(doc, "## Before a merge or ship") or "")
    LAST = ("Before a ship the build's security pass runs again (build-verify-security.md, Before a Ship); nothing runs before a merge, "
            "and a full scan still runs only when someone runs /nemo-it.")
    if last == LAST: ok("auto-scan.md's last section, Before a merge or ship, word for word: the build's pass before a ship; a full scan only through /nemo-it")
    else: bad(f'auto-scan.md, Before a merge or ship, does not say, word for word and nothing else: "{LAST}"')
elif doc: bad(f'auto-scan.md: the last section is not "## Before a merge or ship" (got "{heads[-1] if heads else "none"}")')
cmds = sorted(glob.glob(os.path.join(R, CMD, "*.md")))
if not cmds: bad(f"no skills found in {CMD}")
loads_it = [os.path.basename(c) for c in cmds if re.search(r"^\s*@~/\S*auto-scan\.md\s*$", open(c, encoding="utf-8").read(), flags=re.M)]
if loads_it: bad("auto-scan.md is loaded with the skill (read only when pointed at) by: " + ", ".join(loads_it))
elif cmds: ok("no skill loads auto-scan.md with the skill: it is read when a skill points at it")

# --- git-operations.md ------------------------------------------------------------------------------------------
GOP = ("Then the automatic security check. In a make-it project (.make-it/app-context.json exists), a save that went through is "
       "followed by auto-scan.md, After a save: the skill checks what was saved and finishes that check before it does anything "
       "else. The save itself is never held back or undone.")
go = read(f"{REF}/git-operations.md")
before = section(go, "### Before any save")
n = norm(go).count(GOP)
if before is None:
    if go: bad('git-operations.md has no "### Before any save" section')
elif n != 1: bad(f'git-operations.md has the "Then the automatic security check." paragraph {n} times, word for word (want once): "{GOP}"')
else:
    b = norm(before); i, j = b.find("After the save, read git commit's exit code"), b.find(GOP)
    if j >= 0 and 0 <= i < j: ok('git-operations.md: "Then the automatic security check." word for word, once, in Before any save, after "After the save"')
    else: bad('git-operations.md: the "Then the automatic security check." paragraph is not in "Before any save" after the "After the save" paragraph')

# --- the pointers: a sentence holding "follow auto-scan.md, After a save" ----------------------------------------
PTR = r"\bfollow auto-scan\.md, After a save\b"
WENT = r"\bwent through\b|\bexited 0\b"
def skill(name): return read(f"{CMD}/{name}")
def ptrs(raw): return [s for s in sentences(norm(raw))] if raw is not None else []
def count_in(raw): return sum(1 for s in ptrs(raw) if re.search(PTR, s, flags=re.I))
def conditioned(raw): return all(re.search(WENT, s) for s in ptrs(raw) if re.search(PTR, s, flags=re.I))
END = "follow auto-scan.md, After a save, to its end before anything else."
PWORDS = {"try-it.md": END, "argo-it.md": END,
         "subagent-it.md": "follow auto-scan.md, After a save, once, to its end before anything else: the helpers' own saves do not each start a run.",
         "dispatch-it.md": "follow auto-scan.md, After a save, once, to its end before anything else: the lanes' own saves do not each start a run."}
for name, words in PWORDS.items():
    ps = [s for s in ptrs(skill(name)) if re.search(PTR, s, flags=re.I)]
    off = [s for s in ps if not s.endswith(words)]
    if ps and not off: ok(f'{name}: each pointer ends "{words}"')
    elif ps: bad(f'{name}: {len(off)} of {len(ps)} pointers do not end with the new words "{words}" (got "...{off[0][-110:]}")')
t = skill("try-it.md")
blk = between(t, "**After all layers:**", "**If any layer fails")
if count_in(t) == 1 and count_in(blk) == 1 and "Apply safety patches" in (blk or ""):
    if conditioned(blk): ok("try-it.md: the pointer, once, in the block that makes its safety-patch save, only when the save went through")
    else: bad("try-it.md: the pointer does not say it fires only when the save went through (went through / exited 0)")
elif t: bad(f"try-it.md: the pointer is {count_in(t)} times in the file, {count_in(blk)} in the safety-patch save's block (want once, there)")
a = skill("argo-it.md")
good = bool(a)
if a and count_in(a) != 2: bad(f"argo-it.md: the pointer is {count_in(a)} times (want twice, once at each deploy save)"); good = False
for lab, region, mark in (("PHASE 5b (redeploy)", between(a, "<!-- PHASE 5b: REDEPLOY", "<!-- PHASE 5c"), 'git commit -m "Deploy:'),
                          ("PHASE 5 (first deploy)", between(a, "<!-- PHASE 5: DEPLOY", "<!-- PHASE 6"), "commit-tree")):
    if a and not (count_in(region) == 1 and count_in(after(region, mark)) == 1):
        bad(f"argo-it.md: {lab} does not have the pointer once, after its save ({mark})"); good = False
    elif a and not conditioned(region):
        bad(f"argo-it.md: {lab}'s pointer does not say it fires only when the save went through (went through / exited 0)"); good = False
if good: ok("argo-it.md: the pointer at each deploy save, PHASE 5b and PHASE 5, once each, only when the save went through")
for name, lab, region_of in (("subagent-it.md", "its Finish step", lambda x: between(x, "6. **Finish**", "## Hard rules")),
                             ("dispatch-it.md", 'Step 6, after "Then integrate."', lambda x: after(between(x, "## Step 6 -- Review & integrate", "\n---\n"), "Then integrate."))):
    x = skill(name)
    if not x: continue
    reg = region_of(x)
    if count_in(x) != 1 or count_in(reg) != 1: bad(f"{name}: the pointer is {count_in(x)} times in the file, {count_in(reg)} in {lab} (want once, there)")
    elif not re.search(r"\bmake-it project\b", next(s for s in ptrs(reg) if re.search(PTR, s, flags=re.I))): bad(f"{name}: the pointer is not for a make-it project only")
    else: ok(f"{name}: the pointer once, in {lab}, for a make-it project")
fin = ptrs(between(skill("subagent-it.md"), "6. **Finish**", "## Hard rules"))
pi = next((i for i, s in enumerate(fin) if re.search(PTR, s, flags=re.I)), -1)
li = next((i for i, s in enumerate(fin) if "offer learnings" in s), -1)
if fin and 0 <= pi < li and re.search(r"\bfirst follow auto-scan\.md\b", fin[pi]): ok("subagent-it.md: the pointer comes first in its Finish step (first follow ...), before the learnings offer")
elif fin: bad('subagent-it.md: the pointer is not the first thing in its Finish step ("first follow auto-scan.md", before "offer learnings")')
for c in cmds:
    raw = open(c, encoding="utf-8").read()
    if re.search(r"^\s*@~/\.claude/make-it/references/git-operations\.md\s*$", raw, flags=re.M) and count_in(raw):
        bad(f"{os.path.basename(c)} loads git-operations.md and also has the pointer: the check would start twice")

# --- the saves left out; every saving skill reaches the check -------------------------------------------------
WRAP = "This save does not start the automatic security check (auto-scan.md): the session is ending, and the next save covers it."
w = skill("wrap-it.md")
st2 = between(w, "**2. If there are uncommitted changes, save them", "**3. Update TODO.md:**")
if w and norm(w).count(WRAP) == 1 and st2 is not None and norm(st2).count(WRAP) == 1: ok("wrap-it.md: its save does not start the check, word for word, at its save (step 2)")
elif w: bad(f'wrap-it.md does not say once, word for word, at its save (step 2): "{WRAP}"')
f = skill("fix-it.md")
s79 = between(f, "**Before any commit in Steps 7-9**", "</step>")
if s79 is not None and any(re.search(r"auto-scan\.md", s) and re.search(r"\b(do not|does not|don't|doesn't|never) start", s) and "re-scan covers them" in s
                           for s in sentences(norm(s79))):
    ok("fix-it.md, Steps 7-9: its saves do not start the check (auto-scan.md); its own re-scan covers them")
elif f: bad("fix-it.md, Steps 7-9, does not say its saves do not start the check (auto-scan.md) and its own re-scan covers them")
RETRO = ("/retrofit-it's own saves do not start the automatic security check (auto-scan.md): the upgrade's saves are covered by "
         "the security pass in its build-verify, and an undo puts back what was there before.")
r = skill("retrofit-it.md")
hooks = between(r, "**Before the snapshot, the hooks (Q12):**", "**After they pick, make the snapshot")
if r and norm(r).count(RETRO) == 1 and hooks is not None and norm(hooks).count(RETRO) == 1:
    ok("retrofit-it.md: its saves do not start the check, word for word, once, at its hook check before its first save")
elif r: bad(f'retrofit-it.md does not say once, word for word, where it runs the hook check before its first save: "{RETRO}"')
if r and count_in(r): bad("retrofit-it.md has the pointer: its saves are left out of the check")
silent = [os.path.basename(c) for c in cmds if re.search(r"\bgit commit\b|\bcommit-tree\b", open(c, encoding="utf-8").read()) and not (
          re.search(r"^\s*@~/\.claude/make-it/references/git-operations\.md\s*$", open(c, encoding="utf-8").read(), flags=re.M)
          or "auto-scan.md" in open(c, encoding="utf-8").read())]
for s in silent: bad(f"{s} saves (git commit / commit-tree) but neither loads git-operations.md nor names auto-scan.md")
if cmds and not silent: ok("every skill that saves loads git-operations.md or names auto-scan.md")

# --- K26.6 (b): the README and CLAUDE.md name every skill whose saves run the check, and each one left out ------------
# Found from the skill files: /try-it, /argo-it, /subagent-it and /dispatch-it point at auto-scan.md; /make-it, /resume-it,
# /deadcode-it and /git-it save and load git-operations.md, whose "Then the automatic security check." paragraph covers
# every save a skill makes; /wrap-it, /retrofit-it and /fix-it say their saves do not start it.
RUNS = ["/make-it", "/resume-it", "/try-it", "/argo-it", "/deadcode-it", "/git-it", "/subagent-it", "/dispatch-it"]
LEFT_OUT = ["/wrap-it", "/retrofit-it", "/fix-it"]
def clauses(t): return [c for s in sentences(norm(t)) for c in s.split(";")]
NEG = re.compile(r"\b(do|does) not start\b")
named = lambda c, s: re.search(r"(?<![\w/-])" + re.escape(s) + r"(?![\w-])", c)
for where, text in (("README.md, A security check after every save", section(read("README.md"), "### A security check after every save")),
                    ("CLAUDE.md, the after-every-save line", next((l for l in read("CLAUDE.md").split("\n") if l.startswith("- After every save a make-it skill makes")), None))):
    if text is None:
        bad(f"{where} is missing"); continue
    cs = clauses(text)
    lack = [s for s in RUNS if not any(named(c, s) and not re.search(r"\bnot\b|n't\b|\bnever\b", c) for c in cs) or any(named(c, s) and NEG.search(c) for c in cs)]
    out = [s for s in LEFT_OUT if not any(named(c, s) and NEG.search(c) for c in cs)]
    if lack: bad(f"{where} does not name as running the check: {', '.join(lack)}")
    if out: bad(f"{where} does not name as left out (do not start the check): {', '.join(out)}")
    if not lack and not out: ok(f"{where} names the {len(RUNS)} skills that run the check and the {len(LEFT_OUT)} left out")

# --- K27.3: the first check's sentence, word for word, after S5 and spoken from scan's EXISTING ---------------------------
EXIST = ("This was the project's first check, so it looked at everything in it: [N] problem(s) [was/were] already there "
         "before this save. [It's/They're] on your to-do list.")  # K29.6 (c)
hears = norm(section(doc, HEARS) or "") if doc else ""
if doc:
    s5 = S["S5"][1]
    if EXIST not in hears: bad("auto-scan.md does not say, word for word, in What the person hears: the first check's sentence (K27.3, K29.6 c)")
    elif s5 not in hears or hears.index(EXIST) < hears.index(s5) + len(s5): bad("auto-scan.md: the first check's sentence is not after S5 (K27.3)")
    elif "EXISTING" not in hears[hears.index(s5) + len(s5):hears.index(EXIST)]: bad("auto-scan.md: the first check's sentence is not spoken from EXISTING (K27.3)")
    else: ok("auto-scan.md says the first check's sentence word for word, after S5, spoken from EXISTING (K27.3)")
# --- K27.4 (c): start's NOT RUN for a nested app or on Windows is said as printed, without S2's last sentence ---------------
NESTED = [r"\bNOT RUN\b", r"\b(bigger repo|nested)", r"\bWindows\b", r"\bas (it was )?printed\b",
          r"\b(without|not|never|no)\b.*(It runs again with your next save|S2's last sentence)"]
if doc:
    run = sentences(norm(section(doc, "### The run") or ""))
    if any(all(re.search(p, s) for p in NESTED) for s in run): ok("auto-scan.md: a nested or Windows NOT RUN is said as printed, without S2's last sentence (K27.4 c)")
    else: bad("auto-scan.md, The run, has no sentence saying a nested or Windows NOT RUN is said as printed, without S2's last sentence (K27.4 c)")
# --- K27.4 (d): the README's "any one can be undone" names the seal's save that goes with a fix ------------------------------
SEALED = re.compile(r"\bseal\w*\b.*\b(save|commit)\b|\b(save|commit)\b.*\bseal")
undo = [s for s in sentences(norm(read("README.md"))) if "any one can be undone" in s]
if undo and all(SEALED.search(s) for s in undo): ok(f'the README\'s "any one can be undone" names the seal\'s save ({len(undo)} sentence(s), K27.4 d)')
else: bad(f'the README\'s "any one can be undone" does not name the seal\'s save that goes with a fix (K27.4 d): {len(undo)} sentence(s), '
          f'{sum(1 for s in undo if not SEALED.search(s))} without it')

# --- K28.2 (e): the README's first check tells how many problems were already there, and lists them ------------------------
readme = sentences(norm(read("README.md")))
first = [s for s in readme if re.search(r"\bfirst check\b", s) and "already there" in s]
which = [s for s in readme if re.search(r"\bwhich problems were already there\b", s)]
if first and not which and all(re.search(r"\bhow many\b", s) and re.search(r"\bto-do list\b", s) for s in first):
    ok(f"the README says the first check tells how many problems were already there, on the to-do list ({len(first)} sentence(s), K28.2 e)")
else: bad(f"the README does not say the first check tells how many problems were already there and lists them on the to-do list "
          f"(K28.2 e): {len(first)} sentence(s), {len(which)} saying which ones")
# --- K28.5 (a): a helper here gets no say-it-back block, and why; (b): where [N] comes from ----------------------------------
if doc:
    who = sentences(norm(doc.split("## After a save", 1)[0]))
    if any(re.search(r"\b(no|not|never|without)\b[^.;:]{0,40}\bsay-it-back\b", s) and "restate.md" in s and "person's words" in s for s in who):
        ok("auto-scan.md, Who does what: a helper is launched with no say-it-back block, a scan finding having no person's words (K28.5 a)")
    else: bad("auto-scan.md, Who does what, has no sentence saying a helper gets no say-it-back block (restate.md), "
              "a scan finding having no person's words to say back (K28.5 a)")
    src = [s for s in sentences(hears) if "[N] is the number printed on the line named" in s]
    if (src and all(re.search(r"\bscan's\b[^;)]*\bfirst[- ]check\b", s) and re.search(r"\bfinish's\b[^;)]*\bothers\b", s) for s in src)
            and "[N] is the number finish printed" not in hears and "in S0, how many numbers were sent with fix" in hears):
        ok("auto-scan.md, What the person hears: [N] is the number printed on the line named, scan's for the first check, finish's for the others (K28.5 b)")
    else: bad("auto-scan.md, What the person hears, does not say [N]'s source: the number printed on the line named, scan's for "
              "the first-check sentence, finish's for the others, and in S0 how many numbers were sent with fix (K28.5 b)")
# --- K29.3 (a): the seal is renewed when it was whole at the save, and the README promises no more ----------------------------
WHOLE = re.compile(r"\b(when|if)\b[^.]*\bwhole\b")
promise = [s for s in readme if re.search(r"\bseal check still passes\b", s)]
renewed = [s for s in readme if re.search(r"\bseal", s) and re.search(r"\bsave\b", s) and WHOLE.search(s)]
if renewed and all(WHOLE.search(s) for s in promise):
    ok(f"the README renews the seal when it was whole at the save, and promises nothing more ({len(promise)} promise(s), K29.3 a)")
else: bad(f"the README does not say the seal is renewed when it was whole at the save, or promises the seal check passes without "
          f"that condition (K29.3 a): {len(renewed)} sentence(s) with the condition, "
          f"{sum(1 for s in promise if not WHOLE.search(s))} promise(s) without it")
# --- K29.4: the second reader's "extra" is a change to what the code or settings do; reformatting is not extra --------------
if doc:
    rd = sentences(norm(section(doc, "### The checks and the second reader") or ""))
    means = any(re.search(r"\bextra\b", s) and re.search(r"\bwhat the code or settings do\b", s) for s in rd)
    fmt = any(re.search(r"\b(re)?formatting\b", s) and re.search(r"\bnot extra\b", s) and re.search(r"\bblank lines?\b", s)
              and re.search(r"\bhooks?\b", s) for s in rd)
    if means and fmt: ok("auto-scan.md, the second reader: extra is a change to what the code or settings do; reformatting is not extra (K29.4)")
    else: bad("auto-scan.md, The checks and the second reader, does not say extra is a change to what the code or settings do "
              f"and that reformatting (blank lines, the project's own hooks) is not extra (K29.4): means {means}, reformatting {fmt}")
# --- K30.4 (c): a dependency is sorted by the "fixed in" version on its line -------------------------------------------------
if doc:
    so = sentences(norm(section(doc, "### Sorting (the coordinator's judgment)") or ""))
    by = [s for s in so if re.search(r"\bdependenc(y|ies)\b", s) and re.search(r"\bsort", s) and re.search(r"\bfixed in\b", s)
          and re.search(r"\bversion\b", s) and re.search(r"\b(its|the) line\b", s)]
    if by: ok('auto-scan.md, Sorting: a dependency is sorted by the "fixed in" version on its line (K30.4 c)')
    else: bad('auto-scan.md, Sorting, does not say a dependency is sorted by the "fixed in" version on its line (K30.4 c)')

# --- fix-strategies.md, Strategy 5 (the reference sorts by it: Strategy 5c) ------------------------------------
fs = read(f"{REF}/fix-strategies.md")
s5 = section(fs, "## Strategy 5: Weak Cryptography Fixes")
if s5 is None:
    if fs: bad('fix-strategies.md has no section "## Strategy 5: Weak Cryptography Fixes"')
else:
    s5 = norm(s5)
    S5 = [("5a's heading", "5a. MD5 or SHA-1 used for security, not for a password -> SHA-256:"),
          ("5c's heading", "5c. MD5 or SHA-1 protecting a password -> MANUAL:"),
          ("5c's text", "A newer fast hash (SHA-256) is not a fix. Passwords need a password hasher (bcrypt, scrypt or Argon2) and a "
                        "way to move the stored hashes over, which changes how sign-in works: a person decides. Say where it is and "
                        "what it needs; change nothing.")]
    lack = [k for k, s in S5 if s not in s5]
    for k in lack: bad(f"fix-strategies.md, Strategy 5, does not say, word for word: {k}")
    old = "5a. MD5 used for security -> SHA-256:"
    if old in s5: bad(f"fix-strategies.md, Strategy 5, still has 5a's old heading: {old}")
    elif not lack and s5.index(S5[1][1]) < s5.index(S5[2][1]): ok("fix-strategies.md, Strategy 5: 5a is not for a password; 5c (a password's weak hash) is MANUAL, word for word")
    elif not lack: bad("fix-strategies.md, Strategy 5: 5c's text is not after its heading")
sys.exit(fail)
PY

out="$(bash "$root/scripts/test-references-load.sh" "$R" 2>&1)" && ok "scripts/test-references-load.sh passes" ||
  { bad "scripts/test-references-load.sh fails:"; printf '%s\n' "$out" | grep '^FAIL'; }

# --- with no ROOT: each check must fail on a planted fault --------------------------------------------------------
if [ $# -eq 0 ]; then
  T="$(mktemp -d)"; trap 'cat "$ERRF" >&4; rm -rf "$ERRF" "$T"' EXIT
  mkdir -p "$T/base/.claude/make-it/scripts" "$T/base/.claude/make-it/scaffolds/fastapi-nextjs"
  cp -R "$R/.claude/commands" "$T/base/.claude/"
  cp -R "$R/.claude/make-it/references" "$R/.claude/make-it/templates" "$T/base/.claude/make-it/"
  cp "$R/.claude/make-it/scaffolds/fastapi-nextjs/README.md" "$T/base/.claude/make-it/scaffolds/fastapi-nextjs/"
  cp "$R/.claude/make-it/scripts/security-pass.py" "$R/.claude/make-it/scripts/fix-it-results.py" "$T/base/.claude/make-it/scripts/"
  mkdir -p "$T/base/scripts/security-pass-fixtures"; cp "$R/scripts/security-pass-fixtures/auto-scan.pinned" "$T/base/scripts/security-pass-fixtures/"
  # K26.7: everything scripts/test-references-load.sh reads (the section map, every part, every test script it inspects),
  # and the README and CLAUDE.md this test reads
  cp "$R"/scripts/test-* "$R/scripts/references-section-map.txt" "$T/base/scripts/"
  cp -R "$R/.claude/make-it/sdd" "$T/base/.claude/make-it/"; mkdir -p "$T/base/desktop"; cp -R "$R/desktop/skills" "$T/base/desktop/"
  cp "$R/CLAUDE.md" "$R/README.md" "$T/base/"
  fresh() { rm -rf "$T/m"; cp -R "$T/base" "$T/m"; }  # the files the checks (and test-references-load.sh) read
  cat > "$T/plant.py" <<'PY'
"""One fault into FILE. Exit 1 (and say so) when there is nothing to plant, so a control never passes on an unplanted copy.
  sub OLD NEW [NTH]          OLD found past emphasis, backticks and line wrapping; EVERY occurrence replaced (NTH > 0: only that one)
  rx PATTERN REPL            a regular expression on the raw text (multiline, dot matches newline); every match replaced
  ins ANCHOR LINE            LINE inserted after the line holding ANCHOR, which must occur exactly once
  move FROM PATTERN ANCHOR   the first match of PATTERN after FROM ('' = the start) cut out, put after the line holding ANCHOR"""
import re, sys
f, op = sys.argv[1], sys.argv[2]
try: t = open(f, encoding="utf-8").read()
except FileNotFoundError: print(f"nothing to plant: no {f}"); sys.exit(1)
def tol(s):
    E = r"[*_`]*"
    return (E + r"[\s>]+" + E).join(E.join(re.escape(c) for c in w) for w in s.split())
def after_anchor(t, anchor):
    n = t.count(anchor)
    if n != 1: print(f"nothing to plant: '{anchor}' is {n} times in {f} (want once)"); sys.exit(1)
    return t.find("\n", t.find(anchor)) + 1
if op == "sub":
    old, new = sys.argv[3], sys.argv[4]; nth = int(sys.argv[5]) if len(sys.argv) > 5 else 0
    ms = list(re.finditer(tol(old), t))
    if not ms or len(ms) < nth: print(f"nothing to plant: '{old}' found {len(ms)} times in {f}"); sys.exit(1)
    for m in (reversed(ms) if nth == 0 else [ms[nth - 1]]): t = t[:m.start()] + new + t[m.end():]
elif op == "rx":
    t, k = re.subn(sys.argv[3], sys.argv[4], t, flags=re.M | re.S)
    if not k: print(f"nothing to plant: no match for {sys.argv[3]} in {f}"); sys.exit(1)
elif op == "ins":
    j = after_anchor(t, sys.argv[3]); t = t[:j] + sys.argv[4] + "\n" + t[j:]
elif op == "move":
    i = t.find(sys.argv[3]) if sys.argv[3] else 0
    m = re.compile(sys.argv[4], re.M | re.S).search(t, i) if i >= 0 else None
    if not m: print(f"nothing to plant: no {sys.argv[4]} after '{sys.argv[3]}' in {f}"); sys.exit(1)
    p = m.group(0); t = t[:m.start()] + t[m.end():]; j = after_anchor(t, sys.argv[5]); t = t[:j] + p + t[j:]
open(f, "w", encoding="utf-8").write(t)
PY
  M="$T/m/.claude/make-it/references/auto-scan.md"; G="$T/m/.claude/make-it/references/git-operations.md"; C="$T/m/.claude/commands"
  F="$T/m/.claude/make-it/references/fix-strategies.md"; P="$T/m/.claude/make-it/scripts/security-pass.py"
  plant() { python3 -I "$T/plant.py" "$@" || bad "control not planted: $*"; }
  control() {  # NAME WANT: the planted copy must exit non-zero with a FAIL line holding WANT
    local name="$1" want="$2" out rc
    out="$(bash "$SELF" "$T/m" 2>&1)"; rc=$?
    if [ "$rc" != 0 ] && [ "$(printf '%s\n' "$out" | grep '^FAIL ' | grep -cF -- "$want")" -gt 0 ]; then ok "caught: $name"
    else bad "not caught: $name (exit $rc; wanted a FAIL line with: $want)"; fi
  }
  fresh
  out="$(bash "$SELF" "$T/m" 2>&1)" && ok "the unplanted copy passes" || { bad "the unplanted copy fails:"; printf '%s\n' "$out" | grep -F FAIL; }
  W="does not say, word for word, in its place"
  fresh; rm -f "$M"; control "auto-scan.md is gone" "auto-scan.md is missing"
  # the reference's shape
  fresh; plant "$M" rx '\Z' "$(printf 'x\n%.0s' $(seq 30))"; control "the reference grown past 190 lines" "lines: over 190"
  fresh; plant "$M" sub 'python3 -I "$HOME' 'python3 "$HOME'; control "the command line without -I" "not exactly one fenced block"
  fresh; plant "$M" ins "## After a save" $'```bash\ngit merge --ff-only "$fix"\n```'; control "a second fenced block (shell for the agent to type)" "not exactly one fenced block"
  # Who does what
  fresh; plant "$M" sub "never from the side copy" "or from the side copy"; control "the verbs run from the side copy" "$W: the coordinator runs the verbs"
  fresh; plant "$M" sub "and the upper-case words it prints decide what happens next: never the rest of its text, and never a helper's retelling" "decides what happens next, never its text and never a helper's retelling"
  control "W8 back: only the exit status decides" "$W: the exit status and the upper-case words decide"
  fresh; plant "$M" sub "with its SAFEGUARDS and plain-report lines, without its running-list line or any sorting of other findings (a helper here touches and reports on only what it is handed), and" "(its standing blocks, the SAFEGUARDS line), and"
  control "W8 back: a helper's brief by its standing blocks" "$W: what each helper's brief carries"
  fresh; plant "$M" sub ", and runs no other command for this check" ""; control "the coordinator may run other commands" "$W: the coordinator runs no other command"
  fresh; plant "$M" sub "in this session" "or a helper"; control "a helper made the coordinator" "$W: the coordinator is the skill"
  # When: who starts a run, who does not
  fresh; plant "$M" sub "(.make-it/app-context.json exists)" "(app-context.json exists)"; control "the project file looked for at the root" "$W: a make-it project's saves"
  fresh; plant "$M" sub "/retrofit-it's undo save; " ""; control "/retrofit-it's undo save starts a run" "$W: the saves that start no run"
  fresh; plant "$M" sub "; /argo-it's save of a hold" ""; control "/argo-it's save of a hold starts a run" "$W: the saves that start no run"
  fresh; plant "$M" sub "/wrap-it's save; " "/wrap-it's save; /resume-it's save; "; control "one more save left out (/resume-it's)" "$W: the saves that start no run"
  fresh; plant "$M" sub "Nothing else is left out." "Other saves may be left out."; control "more saves left out than named" "$W: nothing else is left out"
  fresh; plant "$M" sub "/dispatch-it once every lane's work is reviewed and integrated" "/dispatch-it after each lane"; control "/dispatch-it runs per lane" "$W: /subagent-it and /dispatch-it"
  fresh; plant "$M" sub "A pointer fires only when" "A pointer always fires when"; control "a pointer fires in a step that saved nothing" "$W: a pointer fires only"
  fresh; plant "$M" sub "does not start the check; the next run" "starts the check; the next run"; control "a commit outside the skills starts a run" "$W: a commit made outside"
  # it finishes before anything else (the fifth design's change)
  fresh; plant "$M" sub "stays with it to the end before it edits" "goes on while it edits"; control "the skill goes on while the check runs" "$W: the skill stays with the check"
  fresh; plant "$M" sub "Nothing here runs in the background." "The scan runs in the background."; control "the run in the background again" "$W: nothing runs in the background"
  fresh; plant "$M" sub "or it is not used and the problem goes on the to-do list" "or it waits on a branch"; control "a fix that waits" "$W: a fix goes in during this run"
  fresh; plant "$M" sub "No question is asked." ""; control "no-ask sentence removed" "$W: no question is asked"
  fresh; plant "$M" sub "Otherwise say S0, launch" "Otherwise launch"; plant "$M" sub "It prints \`FIX\`, \`COPY\`" "Say S0 first. It prints \`FIX\`, \`COPY\`"
  control "W7 back: S0 said before fix, helper or not" "$W: S0 said only when a helper starts"
  fresh; plant "$M" sub "launch no helper, say nothing, and go to step 5 with no numbers" "launch the fix helper anyway"; control "W7 back: a helper launched with no suite to check its fix" "$W: no helper when no TESTS line"
  fresh; plant "$M" sub "\`say <k> '<plain words>'\`, in single quotes, with no quote mark, backtick or \`\$\` in the words." "\`say <k> <plain words>\`."
  control "W1 back: say with no quoting rule" "$W: say's quoting rule"
  fresh; plant "$M" sub "The program adds the file and the scanner's rule itself: never paste a file name, code or a scanner's own text. " ""; control "W1: the never-paste sentence dropped" "$W: the program adds the file"
  fresh; plant "$M" sub ", in the form of step 3," ""; control "W1: step 7 without the form of step 3" "$W: step 7's say is in the form of step 3"
  fresh; plant "$M" sub "Exit 1 with \`NOTHING FIXED\`: go to step 7." "Exit 1 with \`NOTHING FIXED\`: the one return trip."; control "W2 back: NOTHING FIXED sent to the return trip" "$W: NOTHING FIXED goes to step 7"
  fresh; plant "$M" sub " (none, when it fixed nothing or was not launched)" ""; control "W2/W7: check's no-numbers case dropped" "$W: check with none"
  fresh; plant "$M" sub "Exit 0 (\`ADDED\`)" "\`ADDED\`"; control "W11 back: bring-in's exit 0 not stated" "$W: bring-in's exit 0"
  fresh; plant "$M" sub "Exit 1 (\`REFUSED\` and a reason)" "\`REFUSED\` and a reason"; control "W11 back: bring-in's exit 1 not stated" "$W: bring-in's exit 1"
  fresh; plant "$M" rx 'the\s+fix\s+is\s+not\s+added' "nothing changed"; control "K24.3 back: bring-in's exit 1 says nothing changed" "$W: bring-in's exit 1"
  fresh; plant "$M" rx ';\s+a\s+.?LEFT.?\s+line\s+names\s+a\s+file\s+that\s+may\s+not\s+be\s+as\s+the\s+person\s+saved\s+it,\s+and\s+.?finish.?\s+names\s+it\s+again\.' "."
  control "K24.3: bring-in's LEFT line after a refused merge not said" "$W: bring-in's exit 1"
  fresh; plant "$M" sub "pass it on in one line after those sentences." "pass it on in one line."; control "W5 back: finish's LEFT line said anywhere" "$W: finish's LEFT line"
  fresh; plant "$M" rx 'restoring\s+it\s+is\s+the\s+person.s\s+call,\s+and\s+on\s+their\s+say,\s+restore\s+it' "restore it at once"
  control "K25.4 back: the session restores a LEFT file without the person's say" "$W: a file LEFT not as saved"
  fresh; plant "$M" sub "a check is already running in this project, or it could not make" "it could not make"; control "start's exit 2 without the already-running reason" "$W: start's exit 2"
  fresh; plant "$M" sub "When a verb after \`start\` refuses (exit 2)." "When a verb refuses (exit 2)."; control "the refusal heading back to 'When a verb refuses'" "$W: the refusal rule is for a verb after start"
  fresh; plant "$M" rx 'its\s+one\s+line\s+says\s+why;\s+a\s+.?LEFT.?\s+line\s+names\s+a\s+file\s+that\s+may\s+not\s+be\s+as\s+the\s+person\s+saved\s+it\.' "its one line says why."
  control "K24.3 back: a refusal's LEFT lines not said" "$W: the refusal rule is for a verb after start"
  fresh; plant "$M" rx 'stop; a run that starts\s+30 minutes or more later cleans up\.' "stop; the next run cleans up."
  control "round 2 back: the next run cleans up after finish refuses twice" "$W: after finish refuses twice"
  fresh; plant "$M" rx "never\s+a\s+secret's\s+value;\s+the\s+program\s+adds\s+the\s+file\." "never a secret's value, only where it is."
  control "round 2 back: the to-do words say where a secret is" "$W: the to-do words never hold"
  # the verbs and the printed words, against the program
  fresh; plant "$M" sub "\`bring-in\`" "\`merge-in\`"; control "a verb renamed in the reference (bring-in)" "a step leads with merge-in, a verb security-pass.py does not have"
  fresh; plant "$M" sub "\`bring-in\`" "\`merge-in\`"; control "a verb renamed in the reference: no longer named" "does not name the verb bring-in"
  fresh; plant "$M" sub "6. **\`bring-in\`**" "6. **\`TMP\`**"; plant "$M" sub "8. **\`finish\`.**" "8. **\`bring-in\`.**"; plant "$M" sub "6. **\`TMP\`**" "6. **\`finish\`**"
  control "the steps out of order (finish before bring-in)" "The run: the steps lead with"
  fresh; plant "$P" sub '"bring-in", "say"' '"bring-in"'; control "the program lost a verb (say)" "VERBS has no say"
  fresh; plant "$M" sub "\`NOTHING FIXED\`" "\`NOTHING MADE\`"; control "a printed word changed in the reference" "quotes NOTHING MADE, a line security-pass.py has no string for"
  fresh; plant "$M" sub "\`SCAN not run\`" "\`SCAN NOT RUN\`"; control "a printed word's case changed" "quotes SCAN NOT RUN, a line"
  fresh; plant "$M" sub "\`LEFTOVER\`" "an earlier"; control "a printed word dropped" "does not quote the printed word LEFTOVER"
  fresh; plant "$M" sub "your work moved on while I was checking" "your work has moved on"; control "S4's reason reworded" 'S4 gives the reason "your work has moved on"'
  fresh; plant "$P" sub '"your work moved on while I was checking"' '"your work has moved on"'; control "the program's reason changed" 'S4 gives the reason "your work moved on while I was checking"'
  fresh; plant "$M" sub " / the step that adds it didn't finish]" "]"; control "S4's fifth reason dropped" "S4 does not give five reasons"
  fresh; plant "$M" sub " / the step that adds it didn't finish]" "]"; control "S4's fifth reason dropped: word for word" "S4, word for word"
  fresh; plant "$M" sub "\`TESTS\` line per test suite" "\`TEST\` line per test suite"; control "TESTS renamed in the reference" "quotes TEST, a line security-pass.py has no string for"
  fresh; plant "$M" sub "\`BROWSER TESTS NOT RUN\`" "\`BROWSER NOT RUN\`"; control "BROWSER TESTS NOT RUN reworded in the reference" "quotes BROWSER NOT RUN, a line"
  fresh; plant "$P" sub '"BROWSER TESTS NOT RUN ' '"BROWSER SKIPPED '; control "the program no longer holds BROWSER TESTS NOT RUN" "quotes BROWSER TESTS NOT RUN, a line"
  fresh; plant "$M" sub " A \`LEFT\` line names something of it that could not be removed; pass it on in one line at the very end." ""; control "start's LEFT sentence dropped" "$W: start's LEFT line is passed on"
  fresh; plant "$M" sub "pass it on in one line at the very end." "pass it on in one line."; control "W5 back: start's LEFT line said at once" "$W: start's LEFT line is passed on"
  fresh; plant "$M" sub "\`LIST\` and one \`TESTS\` line per test suite" "and \`LIST\`"; control "fix's TESTS lines dropped" "$W: fix prints a TESTS line per suite"
  fresh; plant "$M" sub "\`BRANCH\` and the \`TESTS\` lines as" "and \`BRANCH\` as"; control "the fix helper not handed the TESTS lines" "$W: the fix helper is handed the TESTS lines"
  fresh; plant "$M" rx '^3\. It makes the copy able to run its tests.*?does not run it\.\n' "3. It makes the copy able to run its tests, inside the copy only: for each part that has tests,
   the project's own install step (a Python part: a virtualenv named \`.venv\` in that part's
   folder, with its requirements and pytest; a Node part: \`npm ci\`), and again after a fix changes
   a package version.
"; control "rule 3 put back to the old wording (for each part that has tests)" "$W: rule 3"
  fresh; plant "$M" rx '^3\. It makes the copy able to run its tests.*?does not run it\.\n' "3. It makes the copy able to run its tests, inside the copy only. \`fix\` printed one \`TESTS\` line
   for each suite \`check\` will run, with its folder and command; before the helper reports, each
   of those commands runs in the copy (a Python suite: a virtualenv named \`.venv\` in the suite's
   folder or at the top of the copy, with the project's requirements and pytest; a Node suite:
   \`npm ci\`), and again after a fix changes a package version. A suite marked \`not at a save\`
   needs the app running: it is left alone, and \`check\` does not run it.
"; control "W12 back: rule 3's virtualenv read as optional (the last round's wording)" "$W: rule 3"
  fresh; plant "$M" sub ", never into the computer's own Python (a package fix would go untested)" ""; control "W12: the computer's own Python allowed" "$W: rule 3"
  fresh; plant "$M" sub "it is left alone, and \`check\` does not run it" "it is run too"; control "rule 3: a browser suite run at a save" "$W: rule 3"
  fresh; plant "$M" sub "It leaves no other file uncommitted in the copy (what rule 3 installed does not count)." ""; control "rule 4's uncommitted-file sentence dropped" "$W: rule 4"
  fresh; plant "$M" sub "; only a browser suite, which needs the app running, is left out, and at least one other suite must pass" ""; control "the checks without the browser-suite words" "$W: the checks, a browser suite"
  fresh; plant "$M" sub "check holds the checks: every fix is committed on the fix branch" "check holds the checks"; control "the checks without every fix committed" "$W: the checks start with every fix committed"
  fresh; plant "$M" sub "no added line silences a scanner; " ""; control "the checks without the suppression marker" "$W: the checks: settings, suppression markers"
  fresh; plant "$M" sub "with every fixed item gone and nothing new" "with every fixed item gone"; control "the scan again without 'nothing new'" "$W: the checks: the scan again"
  K="The checks and the second reader, "
  fresh; plant "$M" ins "### The checks and the second reader" "\`check\` also makes sure the copy holds nothing else but what the install step made."
  control "K10 back: the copy may hold only what the install step made" "${K}still says: the copy holds nothing but what the install step made"
  OLD='\1
`check` holds the checks: every fix is committed on the fix branch, and the copy holds nothing
else but what the install step made; no scanner settings file changed; no added line silences a
scanner; only the files of the fixed items changed (and, for a dependency, its manifest); the
scan again, with every fixed item gone and nothing new; and the project'"'"'s tests passed (not run
is not a pass; only a browser suite, which needs the app running, is left out, and at least one
other suite must pass).

'
  fresh; plant "$M" rx '(### The checks and the second reader\n).*?(?=^On `CLEAN`)' "$OLD"
  control "K10 back: the checks paragraph as it was (the helper's copy is what is checked)" "${K}does not say: the re-scan and the tests read a fresh copy of the saved fix"
  fresh; plant "$M" rx '(### The checks and the second reader\n).*?(?=^On `CLEAN`)' "$OLD"
  control "K10 back: the checks paragraph as it was (no word of the borrowed packages)" "${K}does not say: the tests borrow the packages"
  # K14: the side copy is its own repo, and the ceiling (each plant takes away the words its meaning needs)
  fresh; plant "$M" rx '(?i)\b(repo|repository)\b' "folder"; control "K14: the copy no longer its own repo" "does not say: the side copy is its own repository"
  fresh; plant "$M" rx '(?i)\bfetch\w*' "copy"; control "K14: the fix no longer comes back by fetch" "does not say: the fix comes back only by fetch"
  fresh; plant "$M" rx '(?i)\banywhere\b' "only in its copy"; control "K14 ceiling: the helper writes only in its copy" "does not say: the helper can write anywhere"
  fresh; plant "$M" rx '(?i)\b(decides?|verdict)\b' "shape"; control "K14 ceiling: the borrowed packages no longer decide the verdict" "does not say: the borrowed packages still decide"
  fresh; plant "$M" rx '(?i)\bfilters?\b' "steps"; control "K14 ceiling: the person's own filters not named" "does not say: the person's own filters run"
  fresh; plant "$P" sub "the side copy is missing or is not this check's copy" "the side copy is missing"; control "K14: R2's third test reworded in the program" "does not hold the words \"the side copy is missing or is not this check's copy\""
  fresh; plant "$P" sub "could not be fetched from the side copy" "could not be copied over"; control "K14: the fetch reason reworded in the program" "does not hold the words \"the saved fix could not be fetched"
  fresh; plant "$P" rx '\Z' $'\n# the side copy is missing or is not a linked worktree of this repo\n'; control "K14: R2's old words back in the program" "still holds the words of R2's old third test"
  # K15.4: the merge refusal and the ceiling's straight line (each plant takes away the words its meaning needs)
  fresh; plant "$M" rx '(?i)\bmerges?\b(?!\s+or\s+ship)' "change"; control "K15.4: the checks no longer refuse a merge" "does not say: check refuses a fix that holds a merge"
  fresh; plant "$M" rx '(?i)\bremov(e|es|ed)\b' "keeps"; control "K15.4 ceiling: the straight line's added-then-removed file not named" "does not say: a file one commit adds and a later one removes"
  # K16: the KEPT sentence, the fetch without the copy's tip, and the program's words (each plant takes away what is pinned)
  fresh; plant "$M" rx '\bKEPT\b' "KEEP"; control "K16.1: what to tell the person on KEPT gone" "does not say: what to tell the person when finish prints KEPT"
  fresh; plant "$M" rx '(?i)\btips?\b' "head"; control "K16.2: a fetch without the copy's tip no longer said to fail" "does not say: a fetch that does not bring the side copy's tip has failed"
  fresh; plant "$P" sub "the fetched branch is not the side copy's" "the fetch did not match"; control "K16.2: the fetch reason reworded in the program" "does not hold \"the fetched branch is not the side copy's\""
  fresh; plant "$P" rx "(f?[\"'])KEPT " '\1KEEP '; control "K16.1: the KEPT line reworded in the program" "does not hold the KEPT line"
  fresh; plant "$P" rx '\bseven guards\b' "six guards"; control "K16.3: the header's count of guards" "does not hold a header naming seven guards"
  # K17.2: its git, not the copy, is read only by fetch and ls-remote
  fresh; plant "$M" rx '(?i)\bits(\s+)branches(\s+)and(\s+)commits(\s+)are' 'its\1own\2store\3is'; control "K17.2: auto-scan.md no longer says its branches and commits" "auto-scan.md does not say its branches and commits are read only by fetch and ls-remote"
  fresh; plant "$M" rx '(?i)\bits(\s+)branches(\s+)and(\s+)commits(\s+)are(\s+)read' 'it is read only by fetch, and its\1branches\2and\3commits\4are\5read'; control "K17.2: auto-scan.md says the copy is read only" "auto-scan.md says the copy is read only by fetch and ls-remote"
  fresh; plant "$P" rx '(?i)\bits(\s+)git(\s+)is(\s+)read' 'its\1own\2store\3is\3read'; control "K17.2: the header no longer says its git" "security-pass.py's header does not say its git is read only by fetch and ls-remote"
  fresh; plant "$P" rx '(?i)\bits(\s+)git(\s+)is(\s+)read(\s+)only(\s+)by' 'it is read only by fetch, and its\1git\2is\3read\4only\5by'; control "K17.2: the header says the copy is read only" "security-pass.py's header says the copy is read only by fetch and ls-remote"
  fresh; plant "$M" rx 'When \`finish\` printed\s+\`BROWSER TESTS NOT RUN\`.*?"your tests still pass"\. ' ""; control "S3's browser sentence dropped" "S3 (browser tests not run), word for word"
  fresh; plant "$M" sub "the tests in [folder] need the app running" "the browser tests need the app running"; control "W13 back: S3's sentence names 'the browser tests', not the folder" "S3 (browser tests not run), word for word"
  fresh; plant "$M" sub "[, and K more]" "[, and N more]"; control "W3 back: S3's count N" "S3, word for word"
  fresh; plant "$M" sub "K is one less than N; with one fix that bracket is left out. " ""; control "W3: K's sentence dropped" "$W: S3's K is one less than N"
  fresh; plant "$M" sub "what was wrong, never a rule name" "the rule's name"; control "W10 back: a fixed item named by its rule" "$W: plain words for a fixed item"
  fresh; plant "$M" sub "; in S0, how many numbers were sent with \`fix\`" ""; control "W6 back: S0's [N] with no source" "and in S0 how many numbers were sent with fix (K28.5 b)"
  fresh; plant "$M" sub "your other tests still pass (the tests in [folder] need the app running and were not run)" "your tests still pass"; control "S3's browser sentence softened to say the tests pass" "S3 (browser tests not run), word for word"
  fresh; plant "$M" sub 'in place of "your tests still pass"' 'as well as "your tests still pass"'; control "S3's browser words said beside 'your tests still pass'" "$W: S3's browser words take the place"
  fresh; plant "$M" sub "When \`finish\` printed \`BROWSER TESTS NOT RUN\` and a folder, say" "When \`finish\` printed \`FIXED\`, say"; control "S3's browser sentence spoken from FIXED" "S3 (browser tests not run) is spoken from"
  # S0-S5, word for word, and the line each is spoken from
  fresh; plant "$M" sub "This can take a few minutes." "Please wait."; control "S0 reworded" "S0, word for word"
  fresh; plant "$M" sub "nothing found." "all clear."; control "S1 reworded" "S1, word for word"
  fresh; plant "$M" sub "[is/are] still on your to-do list" "[is/are] known"; control "S1's nothing-new form reworded" "S1 (only known), word for word"
  fresh; plant "$M" sub "It runs again with your next save." "Try again."; control "S2 reworded" "S2, word for word"
  fresh; plant "$M" sub ", and none of the other sentences" ", then the other sentences"; control "S2's stand-in case lets the other sentences be said" "$W: S2 when a verb printed STAND-IN"
  fresh; plant "$M" sub "\`STAND-IN\`" "\`STAND IN\`"; control "the stand-in's printed word changed" "quotes STAND IN, a line security-pass.py has no string for"
  fresh; plant "$M" ins "## Before a merge or ship" "<!-- the stand-in is set with MAKE_IT_AUTOSCAN_TEST_STANDIN_PASS -->"; control "the stand-in's setting named in a comment" "names the tests' stand-in setting"
  fresh; plant "$M" sub "each change is its own save, so any one can be undone" "it is saved"; control "S3 reworded" "S3, word for word"
  fresh; plant "$M" sub "takes effect the next time your app is rebuilt" "is done"; control "S3's package sentence reworded" "S3 (a package changed), word for word"
  fresh; plant "$M" sub "and the attempt is kept as '[branch]'" "and the attempt is gone"; control "S4 reworded" "S4, word for word"
  fresh; plant "$M" sub "I've added [it/them] to your to-do list." "I'll remember [it/them]."; control "S5 reworded" "S5, word for word"
  fresh; plant "$M" sub "only when a fix starts:" "at every run:"; control "S0 spoken at every run" "S0 is spoken from"
  fresh; plant "$M" sub "\`LISTED 0\` and no \`NOT USED\`" "\`LISTED 0\`"; control "S1 spoken with a fix not used" "S1 is spoken from"
  fresh; plant "$M" sub "With \`KNOWN\` above 0 instead" "With \`CLEARED\` above 0 instead"; control "S1's known form spoken from CLEARED" "S1 (only known) is spoken from"
  fresh; plant "$M" sub "when \`finish\` printed \`SCAN not run\`, or the run" "when the run"; control "S2 not spoken from SCAN not run" "S2 is spoken from"
  fresh; plant "$M" sub "when \`FIXED\` is above 0" "when \`LISTED\` is above 0" 1; control "S3 spoken from LISTED" "S3 is spoken from"
  fresh; plant "$M" sub "With \`PACKAGE CHANGE\`, add" "Always add"; control "S3's package sentence always said" "S3 (a package changed) is spoken from"
  fresh; plant "$M" sub "**S4**, when \`finish\` printed \`NOT USED\`" "**S4**, when \`finish\` printed \`LEFT\`"; control "S4 spoken from LEFT" "S4 is spoken from"
  fresh; plant "$M" sub "**S5**, when \`LISTED\` is above 0" "**S5**, when \`KNOWN\` is above 0"; control "S5 spoken from KNOWN" "S5 is spoken from"
  fresh; plant "$M" sub "S3, then S4, then S5." "S5, then S4, then S3."; control "the order when several apply" "$W: the order when several apply"
  fresh; plant "$M" sub "[N] is the number printed on the line named" "[N] is the number of findings"; control "[N] counted otherwise" "the first-check sentence, finish's for the others, and in S0 how many numbers were sent with fix (K28.5 b)"
  # the two helpers
  fresh; plant "$M" sub "on Fable (Opus if Fable is unavailable), never Sonnet or Haiku" "on Sonnet"; control "the second reader on a cheaper model" "$W: the second reader's tier"
  fresh; plant "$M" sub "not the fix helper's reasoning" "and the fix helper's reasoning"; control "the reader given the fix helper's reasoning" "$W: the second reader's tier"
  fresh; plant "$M" sub "It changes no file." "It may fix what it finds."; control "the reader changes files" "$W: the second reader changes no file"
  fresh; plant "$M" sub "working only in the side copy (\`COPY\`)" "working in the person's folder"; control "the fix helper in the person's folder" "$W: the fix helper works only in the side copy"
  # the dropped design coming back: each plant quotes or follows the dropped reference (commit 67ce9de); it has no heredoc
  D="the dropped design"
  fresh; plant "$M" ins "### The to-do list" 'Then `git merge --ff-only <fix branch>`, in the folder of the work branch.'; control "a git command" "$D: a git command"
  fresh; plant "$M" ins "### The to-do list" 'Each guard prints a count: `grep -c`.'; control "a grep guard" "$D: a grep"
  fresh; plant "$M" ins "### The to-do list" "The known findings are matched by \`python3 -I -c 'import json'\`."; control "an inline program" "$D: python3 outside"
  fresh; plant "$M" ins "### The to-do list" "Run it as \`cat <<'PY'\`."; control "a heredoc" "$D: a heredoc"
  fresh; plant "$M" ins "### The to-do list" 'Read the scanned save with `s=$(cat "$(git rev-parse --git-path make-it-autoscan-run)")`.'; control "a shell value" "$D: a shell value"
  fresh; plant "$M" ins "### The to-do list" "A mechanical branch that waits is tried again, by itself."; control "a fix that waits" "$D: a fix or a run that waits"
  fresh; plant "$M" ins "### The to-do list" "A scan of what was saved starts in the background."; control "a run in the background" "$D: a run in the background"
  fresh; plant "$M" ins "### The to-do list" "At the start of each later run, before the scan, a clean mechanical branch is brought in."; control "a later run" "$D: a fix tried again at a later run"
  fresh; plant "$M" ins "### The to-do list" "Not now: the offer is put off the same way."; control "a put-off" "$D: a finding or an offer put off"
  fresh; plant "$M" ins "### The to-do list" "A run ends when every finding has its outcome; it does not stop for the person's pick."; control "the pick" "$D: the person's pick"
  fresh; plant "$M" ins "### The to-do list" "Add it to your work"'?'; control "the ask" "$D: the ask"
  fresh; plant "$M" ins "### The to-do list" "On Keep, it is brought in."; control "Keep" "$D: the ask's options"
  fresh; plant "$M" ins "### The to-do list" "After it is brought in the person hears S6."; control "S6 back" "$D: the dropped sentences"
  # the last section, loading, test-references-load.sh
  fresh; plant "$M" sub "## Before a merge or ship" "## Later"; control "the last section renamed" 'the last section is not "## Before a merge or ship"'
  fresh; plant "$M" sub "a full scan still runs only when someone runs /nemo-it" "a full scan runs after every save"; control "the last section says a full scan runs elsewhere" "Before a merge or ship, does not say"
  fresh; plant "$M" sub "Before a ship the build's security pass runs again (build-verify-security.md, Before a Ship);" "This part is not built yet;"; control "the last section says the pass before a ship is not built" "Before a merge or ship, does not say"
  fresh; plant "$M" sub "nothing runs before a merge, and" "it runs before a merge too, and"; control "the last section says it runs before a merge" "Before a merge or ship, does not say"
  fresh; plant "$C/make-it.md" ins "@~/.claude/make-it/references/git-operations.md" "@~/.claude/make-it/references/auto-scan.md"; control "auto-scan.md loaded with a skill" "auto-scan.md is loaded with the skill"
  fresh; plant "$C/make-it.md" ins "@~/.claude/make-it/references/git-operations.md" "@~/.claude/make-it/references/no-such-file.md"; control "test-references-load.sh fails" "scripts/test-references-load.sh fails"
  # K26.6 (b), (c)
  fresh; plant "$T/m/README.md" sub "\`/deadcode-it\` and \`/git-it\`" "and \`/git-it\`"; control "the README leaves /deadcode-it out of the skills that run the check" "does not name as running the check: /deadcode-it"
  fresh; plant "$T/m/CLAUDE.md" sub "and /fix-it's saves do not start it" "do not start it"; control "CLAUDE.md does not name /fix-it as left out" "CLAUDE.md, the after-every-save line does not name as left out (do not start the check): /fix-it"
  fresh; plant "$T/m/README.md" sub "\`/wrap-it\`'s save, " ""; control "the README does not name /wrap-it as left out" "does not name as left out (do not start the check): /wrap-it"
  fresh; plant "$M" sub " A line saying an earlier run added its fix, and to which branch, is passed on there too." ""; control "start's earlier-fix sentence dropped" "$W: start's line for a fix an earlier run added"
  # K27.3, K27.4 (c), (d)
  fresh; plant "$M" sub "already there before this save" "there before"; control "the first check's sentence reworded" "the first check's sentence (K27.3, K29.6 c)"
  fresh; plant "$M" sub "[N] problem(s) [was/were] already there" "[N] problem(s) were already there"; control "K29.6 c back: the first check's [was/were]" "the first check's sentence (K27.3, K29.6 c)"
  fresh; plant "$M" sub "this save. [It's/They're] on your to-do list" "this save. They're on your to-do list"; control "K29.6 c back: the first check's [It's/They're]" "the first check's sentence (K27.3, K29.6 c)"
  fresh; plant "$M" sub "When \`scan\` printed \`EXISTING\` above 0, add:" "When \`scan\` printed \`KNOWN\` above 0, add:"; control "the first check's sentence spoken from KNOWN" "is not spoken from EXISTING (K27.3)"
  fresh; plant "$M" sub "is said as printed, without" "is said as printed, with"; control "a nested or Windows NOT RUN said with S2's last sentence" "said as printed, without S2's last sentence (K27.4 c)"
  fresh; plant "$M" sub "is said as printed" "is said as S2"; control "a nested or Windows NOT RUN not said as printed" "said as printed, without S2's last sentence (K27.4 c)"
  fresh; plant "$T/m/README.md" sub "; in a sealed project, the seal's save that follows the fix goes with it" ""; control "the README's undo sentence without the seal's save" "does not name the seal's save that goes with a fix (K27.4 d)"
  # K28.2 (e), K28.5
  fresh; plant "$T/m/README.md" sub "how many problems were already there" "which problems were already there"; control "the README's first check tells which problems" "already there and lists them on the to-do list (K28.2 e)"
  fresh; plant "$T/m/README.md" sub ", and lists them on your to-do list" ""; control "the README's first check without the to-do list" "already there and lists them on the to-do list (K28.2 e)"
  fresh; plant "$M" rx '(no|without the|without a|without) say-it-back' 'the say-it-back'; control "a helper given the say-it-back block" "gets no say-it-back block (restate.md), a scan finding having no person's words to say back (K28.5 a)"
  fresh; plant "$M" rx "\`scan\`'s" "\`finish\`'s"; control "[N] for the first check from finish" "the first-check sentence, finish's for the others, and in S0 how many numbers were sent with fix (K28.5 b)"
  # K29.3 (a), K29.4
  fresh; plant "$T/m/README.md" rx '\bwhole\b' "intact"; control "the README's seal renewed with no condition" "was whole at the save, or promises the seal check passes without that condition (K29.3 a)"
  fresh; plant "$T/m/README.md" rx '\Z' $'\nIn a sealed project the seal check still passes after every fix.\n'; control "the README promises the seal check passes, unconditionally" "was whole at the save, or promises the seal check passes without that condition (K29.3 a)"
  fresh; plant "$M" rx '\bwhat the code or settings do\b' "what the code does or how it looks"; control "the reader's extra: any change" "is a change to what the code or settings do and that reformatting (blank lines, the project's own hooks) is not extra (K29.4)"
  fresh; plant "$M" rx '\bnot extra\b' "extra"; control "the reader's extra: reformatting counts" "is a change to what the code or settings do and that reformatting (blank lines, the project's own hooks) is not extra (K29.4)"
  # K30.4 (c)
  fresh; plant "$M" rx '\bfixed\s+in\b' "newest"; control "a dependency sorted by some other version" 'Sorting, does not say a dependency is sorted by the "fixed in" version on its line (K30.4 c)'
  fresh; plant "$M" sub "version on its line" "version"; control "a dependency's version, not the one on its line" 'Sorting, does not say a dependency is sorted by the "fixed in" version on its line (K30.4 c)'
  # the whole pin (W4)
  fresh; plant "$M" sub "makes no such fix either" "makes no such fixes either"; control "one word changed in the reference only" "auto-scan.md differs from scripts/security-pass-fixtures/auto-scan.pinned at line"
  fresh; rm -f "$T/m/scripts/security-pass-fixtures/auto-scan.pinned"; control "the pinned copy gone" "auto-scan.pinned is missing"
  # git-operations.md
  fresh; plant "$G" sub "and finishes that check before it does anything else" "and goes on"; control "git-operations.md's paragraph reworded" '"Then the automatic security check." paragraph 0 times'
  fresh; plant "$G" sub "The save itself is never held back or undone." ""; control "git-operations.md's last sentence dropped" '"Then the automatic security check." paragraph 0 times'
  fresh; plant "$G" move "" '^\*\*Then the automatic security check\.\*\*.*?\n\n' "### Before any save"; control "git-operations.md's paragraph moved before After the save" 'is not in "Before any save" after'
  # the pointers
  fresh; plant "$C/try-it.md" sub ", to its end before anything else." "."; control "try-it's pointer without the new words" "try-it.md: 1 of 1 pointers do not end with the new words"
  fresh; plant "$C/try-it.md" rx '^.*follow `auto-scan\.md`, After a save[^\n]*\n' ''; control "try-it's pointer missing" "try-it.md: the pointer is 0 times"
  fresh; plant "$C/try-it.md" rx '^(- \*\*After this save,\*\*) .*?(follow `auto-scan\.md`)' '\1 \2'; control "try-it's pointer fires whether or not the save went through" "try-it.md: the pointer does not say it fires only when the save went through"
  fresh; plant "$C/argo-it.md" sub ", to its end before anything else." "." 1; control "argo-it's redeploy pointer without the new words" "argo-it.md: 1 of 2 pointers do not end with the new words"
  fresh; plant "$C/argo-it.md" sub ", to its end before anything else." "." 2; control "argo-it's first-deploy pointer without the new words" "argo-it.md: 1 of 2 pointers do not end with the new words"
  fresh; plant "$C/argo-it.md" move "<!-- PHASE 5: DEPLOY" '^[^\n]*follow `auto-scan\.md`, After a save[^\n]*\n' "<!-- PHASE 5c"; control "argo-it's first-deploy pointer moved to troubleshooting" "PHASE 5 (first deploy) does not have the pointer"
  fresh; plant "$C/argo-it.md" move "<!-- PHASE 5b: REDEPLOY" '^[^\n]*follow `auto-scan\.md`, After a save[^\n]*\n' "<!-- PHASE 5b: REDEPLOY"; control "argo-it's redeploy pointer moved before its save" "PHASE 5b (redeploy) does not have the pointer once, after its save"
  fresh; plant "$C/subagent-it.md" sub "once, to its end before anything else:" "once:"; control "subagent-it's pointer without the new words" "subagent-it.md: 1 of 1 pointers do not end with the new words"
  fresh; plant "$C/subagent-it.md" sub "the helpers' own saves do not each start a run" "each helper's save starts one too"; control "subagent-it: each helper's save starts a run" "subagent-it.md: 1 of 1 pointers do not end"
  fresh; plant "$C/subagent-it.md" rx '^6\. \*\*Finish\*\*.*?Then ship-it /\s+wrap-it\.\n' "6. **Finish** — after \`STATUS: DONE\`, offer learnings (\`~/.claude/make-it/references/learnings.md\`):
   queued agent lessons (e.g. reviewer findings that recurred across tasks), plus corrections the
   user made at acceptance — one message, each numbered with its evidence and what it would
   change; the user answers per item. In a make-it project (\`.make-it/app-context.json\` exists),
   when the plan has finished, follow \`auto-scan.md\`, After a save, once, to its end before anything else: the helpers' own saves do
   not each start a run. Then ship-it / wrap-it.
"; control "W9 back: subagent-it's pointer after the learnings offer" "subagent-it.md: the pointer is not the first thing in its Finish step"
  fresh; plant "$C/subagent-it.md" sub "in a make-it project (\`.make-it/app-context.json\` exists), when" "when"; control "subagent-it's pointer for every project" "subagent-it.md: the pointer is not for a make-it project only"
  fresh; plant "$C/dispatch-it.md" sub "once, to its end before anything else:" "once:"; control "dispatch-it's pointer without the new words" "dispatch-it.md: 1 of 1 pointers do not end with the new words"
  fresh; plant "$C/dispatch-it.md" move "" "In a make-it project \([^)]*\), once every lane[^:]*: the lanes. own saves do not each start a run\. " "## Step 6 -- Review & integrate"
  control "dispatch-it's pointer moved before the lanes are integrated" "dispatch-it.md: the pointer is 1 times in the file, 0 in Step 6"
  fresh; plant "$C/resume-it.md" ins "@~/.claude/make-it/references/git-operations.md" "**After this save,** follow \`auto-scan.md\`, After a save, to its end before anything else."
  control "a pointer in a skill that loads git-operations.md" "resume-it.md loads git-operations.md and also has the pointer"
  fresh; plant "$C/retrofit-it.md" ins "The upgrade's own commits stay in the branch history" "**After this save,** follow \`auto-scan.md\`, After a save, to its end before anything else."
  control "a pointer in /retrofit-it, whose saves are left out" "retrofit-it.md has the pointer"
  # the saves left out
  fresh; plant "$C/wrap-it.md" sub "This save does not start the automatic security check" "This save starts the automatic security check"; control "/wrap-it's save starts the check" "wrap-it.md does not say once"
  fresh; plant "$C/wrap-it.md" move "" '^- This save does not start the automatic security check.*?covers it\.\n' "**3. Update TODO.md:**"; control "/wrap-it's sentence moved away from its save" "wrap-it.md does not say once"
  fresh; plant "$C/retrofit-it.md" sub "covered by the security pass in its build-verify" "checked later"; control "/retrofit-it's sentence reworded" "retrofit-it.md does not say once"
  fresh; plant "$C/retrofit-it.md" move "" "/retrofit-it's own saves do not start the automatic security check.*?was there\s+before\.\n" "**After they pick, make the snapshot"
  control "/retrofit-it's sentence moved away from its hook check" "retrofit-it.md does not say once"
  fresh; plant "$C/fix-it.md" sub "re-scan covers them" "re-scan may cover them"; control "/fix-it's own re-scan no longer covers its saves" "fix-it.md, Steps 7-9, does not say"
  fresh; plant "$C/nemo-it.md" rx '\Z' $'\n```bash\ngit commit -m "save"\n```\n'; control "a skill that saves but reaches no check" "nemo-it.md saves (git commit / commit-tree) but neither"
  # fix-strategies.md
  fresh; plant "$F" sub "5c. MD5 or SHA-1 protecting a password -> MANUAL:" ""; control "fix-strategies.md: the 5c case removed" "does not say, word for word: 5c's heading"
  fresh; plant "$F" sub "5a. MD5 or SHA-1 used for security, not for a password -> SHA-256:" "5a. MD5 used for security -> SHA-256:"; control "fix-strategies.md: 5a's old heading back" "does not say, word for word: 5a"
  fresh; plant "$F" sub "Say where it is and what it needs; change nothing." "Say where it is; switch it to SHA-256."; control "fix-strategies.md: 5c's text reworded" "does not say, word for word: 5c's text"
fi

[ ! -s "$ERRF" ] && ok "the whole run wrote nothing to stderr" || bad "the run wrote to stderr (a bad regex or an undefined helper fails here, not silently)"
[ "$fail" = 0 ] && echo "ALL PASSED" || { echo "SOME FAILED"; exit 1; }
