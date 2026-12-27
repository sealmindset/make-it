#!/usr/bin/env bash
# The security pass before a ship (E10-S22, Part B, first release). Design: .make-it/sdd/briefs/part-b-design.md.
# Contract these checks pin (Tasks 1 and 2: the reference, /resume-it, the after-save reference, the documents, check Q17):
#   - build-verify-security.md, "Before a Ship": every paragraph and bullet word for word, in order, and nothing else
#     (S-*); where the section stands (S-order); the two sentences elsewhere in the file that point at it (B-*).
#   - /resume-it: ship-handoff's step 0 (RS-step0) under the stop for a held build (RS-gate); the held-build paragraph's
#     two additions, each in its place (RS-first, RS-end), and its older sentences as they were (RS-kept).
#   - auto-scan.md: Sorting's last sentence, the last section, the to-do paragraph's words, 190 lines of 100 columns.
#   - README, CLAUDE.md, ship-it-guide.md; nothing still says the run before a ship is not built (STALE); a /nemo-it run
#     is still only run when typed (NEMO); the README's dated release note stays as it was (NOTE).
#   - /argo-it (Task 2: it looks, /resume-it fixes): the look before each ask, word for word and in its place (AG-redeploy,
#     AG-deploy); the text around it as it was (AG-re1 to AG-re4, AG-de1 to AG-de4, AG-seal by digest; AG-pointers, AG-rule,
#     AG-routes by their words). Its first step's message for a held build is in test-critical-holds-handoff.sh (R2-12c).
#   - build-standards Q17, word for word, after Q16, and the Q01-Q17 range in its four files.
# These pass before the change too, because their text must stay: RS-gate, RS-kept, A-todo, A-size, NEMO, NOTE,
# and every AG- check but AG-redeploy and AG-deploy.
# A text is compared with its line wrapping undone and nothing else. A tripwire for wording: it does not show a run works.
# To add a check: a function decorated @check("ID", "what it says") and, in CONTROLS, at least one real opposite for it.
# Usage: test-pass-before-ship.sh [ROOT]. With no ROOT it checks this repo, then plants every opposite in a copy held in
# memory: each must turn red the check its name starts with. A control whose check is already red proves nothing: it is
# reported as NOT RUN and fails the script.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
ERRF="$(mktemp)"; trap 'rm -f "$ERRF"' EXIT
rc=0
python3 -I - "${1:-$root}" "${1:+only}" <<'PY' 2>"$ERRF" || rc=$?
import glob, hashlib, os, re, sys
R, ONLY = sys.argv[1], sys.argv[2] == "only"
REF, CMD = ".claude/make-it/references", ".claude/commands"
FILES = {"B": f"{REF}/build-verify-security.md", "RS": f"{CMD}/resume-it.md", "A": f"{REF}/auto-scan.md", "RD": "README.md",
         "CL": "CLAUDE.md", "G": f"{REF}/ship-it-guide.md", "G2": f"{REF}/ship-it-guide-2.md",
         "BS1": f"{REF}/build-standards.md", "BS2": f"{REF}/build-standards-2.md", "MK": f"{CMD}/make-it.md",
         "RF": f"{CMD}/retrofit-it.md", "DV": "docs/DEVOPS-GUIDE.md", "AG": f"{CMD}/argo-it.md"}

# --- the texts, word for word -------------------------------------------------------------------------------
WHEN = r'''Its Phases 1 to 6 run again before the app goes out (Before a Ship, below).'''
HOLD_LAST = r'''A confirmed Critical that /resume-it's own audit leaves unfixed is told as 6d tells a High and stays at the top of TODO.md. It holds when the pass runs again before a ship (Before a Ship, below), unless the rule above names it as one that never does: that one is told and listed as 6d has it.'''
SECTION = r'''## Before a Ship: The Pass Runs Again

Phases 1 to 6 run again before the app goes out, when /resume-it hands it to /ship-it
(`resume-it.md`, ship-handoff). In a make-it project (`.make-it/app-context.json` exists) the
run also comes before each of /argo-it's asks to send (`argo-it.md`, redeploy and deploy), where
it only looks (In /argo-it, below). Either way the run is on the code as it is now; in
/resume-it, the way a build runs it. The run has no rules of its own here: what is
tried, in what order, what is undone and what is checked afterwards are the phases' own rules.
/make-it's and /retrofit-it's own hand-offs get no second run: each comes at the end of a build,
straight after its pass. A /ship-it typed later, without /resume-it, is not preceded by this
run; the after-save check looks at what the skills save, where it can run (`auto-scan.md`).

Before it starts, say one line: "First I'm running my safety checks on your app. This can take a
few minutes." After that the person hears only what 6d says, what the check after a save says,
that the app was started, what did not run, or a hold.

Six things a build never meets:

- **The person's unsaved work.** A fix never changes, and an undo never puts back, a file that
  holds changes the person has not saved. A fix that needs such a file is not made, and its
  finding stays open. A nested app is the exception (its folder is inside a bigger project's
  repo, which is not the app's: `retrofit-it.md`, Nested app): the pass makes no commit there,
  so what it or /retrofit-it changed stays unsaved. There a fix may change such a file
  (Strategy 13's stop for one does not apply), once a copy of the file as it was just before
  that fix is kept outside the bigger project's folder (in a folder made for this run, removed
  when the run ends). The fix is undone by putting that copy back and deleting any file it
  added; a
  later fix in the same file goes with it, and its finding is open again. Nothing is committed.
- **A fix that changes how the app behaves** is made only by 6c. The silent cycles never make
  one, and Phase 3's item 5 is not done here: a hardcoded secret is never moved without the
  person (`auto-scan.md`, Sorting).
- **An earlier audit's finding.** A confirmed Critical that an earlier audit left unfixed is
  still confirmed, unless 6c has fixed it since and that fix is still in the code, or an audit
  since then looked at it again and no longer confirms it.
  Still confirmed, it goes through 6c again, as a held one does (The Hold, Try again).
- **The app.** When a check a build runs on the running app is due (the rebuild after a fix,
  6c's live tests) and the app is not running, it is started the way /resume-it's live pass
  starts it, under that step's rules (`resume-it.md`, live-pass: only when it can start here),
  and left running. Where those rules start nothing (Docker is not running; a setting points at
  another machine), the check is NOT RUN, and the fix it was for is taken out again: a fix that
  was not checked does not go out. Its to-do line says that its check could not run and why,
  not that the fix failed. A project with nothing to start has no such check. When the
  run started the app and nothing holds, say: "I started your app to check a fix. I've left it
  running; /wrap-it stops it."
- **The person's own data in the app.** 2b's test messages are not sent here: by now the app may
  hold the person's own conversations and use an AI provider they pay for. In /resume-it, 2a's
  code checks still run.
- **What did not run.** A scanner, the deep audit or a fix's check that did not run is not
  passed over: before the hand-off or the ask, say in one plain line what did not run and why,
  and that what goes out has not been through it. When a scanner did not run and the to-do list
  still has problems an earlier check found with it (the lines under `## Security Improvements`
  that name it and no scanner that ran), say how many, as "at least [N]": they have not been looked at again. By
  itself it holds nothing; a finding it leaves open is judged by the rule at the top of The Hold.

**What the run changed** is saved by the skill that ran it, where that skill says; a 6c fix
already has its own commit (in a nested app it has none: the unsaved-work rule above). TODO.md and CHANGELOG.md get the lines a build writes, except that a
finding already listed under `## Security Improvements` (by an earlier run, or by the after-save
check, whose lines name the scanner and its rule) gets no second line; one that holds has its
line moved to the top of that section.

**In /argo-it the run only looks.** /argo-it changes the app's code on its own only for its own
safe fixes (`argo-it.md`), so there the scan (Phase 1) and the audit (6a, 6b) run and nothing
else does: no fix, no undo, no rebuild, no start of the app, and no save unless it holds. There
a CRITICAL scanner finding counts as still there after the three cycles, and a confirmed
Critical deep-audit finding as still not fixed: the rule at the top of The Hold
then says whether it holds, and a fix is tried when /resume-it picks the hold up (The Hold, Try
again). A finding that holds gets its TODO.md line at the top of `## Security Improvements`;
what the audit found below that gets its lines as 6d has them; each says "not tried here" where
a line has what was tried. A confirmed High is told as: "One safety problem I found is not fixed
yet: [what someone could do, in one line]. It is at the top of your to-do list." A confirmed Critical that does not count under
the rule at the top of The Hold is listed and told as 6d has it, and a scanner's CRITICAL in a
left-out item is told in the one line `resume-it.md` has for it (security-scanner-remediation,
step 1). Either kind on the go-live record is told in the words `resume-it.md` has for it there, and
nothing waits: "Run /resume-it: it says what to do." stands in place of "Before we go on: ..."
and what follows it. Apart from these, 6a's line when the audit did not run, and a hold's own files, nothing in the project is
written. Phase 1's other findings are not written here: the scanners' are left to the after-save
check that follows /argo-it's save, where it runs (`auto-scan.md`), and all of them to the next
pass /resume-it runs.

**When something holds.** The rule at the top of The Hold is applied to what this run leaves,
and a version that holds is not sent. A confirmed Critical that is still not fixed, whatever the
reason, counts as left unfixed: it holds, unless that rule names it as one that never does. The
Hold applies as written, with these differences, because the person has already seen this app:

- The `Build held:` line ends "This version has not been sent." where a build's ends "The app
  has not been shown as ready."
- The message opens "I've stopped before sending your app out." where a build's opens "I've
  stopped before showing you your app." Where a fix was not made, or was taken out because its
  check could not run, the message says why and what it needs in place of "I tried ...".
- Only an app this run started is shut down. One that was already running is the person's, and
  is left running. When the hold is lifted and the app is not running, it is not started again:
  only the send waited.
- In /resume-it the work is sealed and saved first (`resume-it.md`, ship-handoff, step 0), then
  the question follows, and Try again and Stop for now are as written. A Try again's run first saves
  what is not saved yet, as that step 0 does (a nested app gets no commit, there or here: the
  unsaved-work rule above lets its fix be made), so that no fix is kept from a file only because the
  person had not saved it; then it keeps to the six things above too, except that it may make the fix its pick allows (The Hold, Try again). When the hold is lifted in the same session, the hand-off carries on from its step 1.
- In /argo-it nothing was tried and nothing is asked. `.make-it-state.md` and TODO.md are saved
  alone, as one commit (`git-operations.md`, Before any save), and the person's unsaved changes
  in every other file are left as they are; when that save cannot be made, or the app is nested (it gets no commit), the hold stands all
  the same, in the files on this computer. The message there reads: "I've stopped before sending
  your app out. I found [a serious safety problem / N serious safety problems]:
  - [what someone could do, in one line].
  I don't try a fix here: /resume-it does that. Your files are on this computer, and this
  is at the top of your to-do list. Run /resume-it: it starts with this." When /resume-it picks
  this hold up, its message says "Nothing has been tried yet." in place of "I tried ..." for
  each problem whose to-do line does not say what was tried, until a Try again has run; while
  that is any problem it lists, it also leaves out "that I could not fix on my own".

**A send made any other way.** A held build that is sent by hand, or by /ship-it typed while it
is held, is stopped by the app's own checks (`build-standards-2.md`, Q17): while the saved
`.make-it-state.md` of the version being sent has a `Build held:` line, `git push` is refused,
with that line and "Run /resume-it: it starts with this." A version saved while the build was
held still has the line; it is sent all the same once the version checked out comes after it
and its own saved `.make-it-state.md` has no such line (not in a shallow copy too short for
git to see the order): the build has been fixed since, and the main copy a held first build
left behind goes out this way at the first ship. The check reads the saved copy, so a hold
that could not be saved is not stopped by it; neither is one in an app with no
`.pre-commit-config.yaml`, in an app whose check file or other git hooks make-it does not
recognise, in an app nested in a bigger repo, or when the branch checked out does not have the
check yet. When several branches are sent at once, only the first with something new is looked
at. It guards against a mistake, not against someone who switches the checks off.'''
STEP0 = r'''0. Save what is not saved yet (as step 2 does; in a nested app this step makes no commit:
   `build-verify-security.md`, Before a Ship, The person's unsaved work), then run the security
   pass again on the code as
   it is now (`build-verify-security.md`, Before a Ship): its scanners and their fixes, then the
   deep code audit, with 6c for what it confirms, so what ships has been through all of it. What
   it changed is saved at step 2. If it leaves a hold: write the `Build held:` line, seal and
   save (steps 1b and 2), then stop here with the hold's message and its question; steps 1 to 5
   run once it is lifted.'''
GATE = r'''A held build is never handed to /ship-it: while `.make-it-state.md` has a `Build held:` line, make
sure all changes are committed (step 2 below), then say the hold's message
(`build-verify-security.md`, The Hold) and stop here.'''
HELD = r'''**A build that was held.** When `.make-it-state.md` has a `Build held:` line under
`## Current Status`, the build stopped before showing the app, because a Critical finding was still
open (`build-verify-security.md`, The Hold). This step runs for it first: say the hold's message
(when changes are waiting to be saved: leave out its "Your work is saved" sentence, and Stop
for now reads "Your files stay on this computer.")
and ask its one question again, and on Try again do as that section says. When the hold is lifted,
carry on with what waited, because they have not seen their app yet: for a web app whose
`design.md` says `Screens as built: pending`, the screens' approval (`ui-gate.md`, Part 2;
sealed and saved as `make-it.md` step 39c says), then /try-it, which shows them what works. The
closing summary of the build or the upgrade was for the session that held it, and is not said
here. The go-live hand-off that also waited is this skill's own ship-handoff step, when they ask
for it. While it stands:
never call the app ready, never suggest deploying or /ship-it, and do not start the /ship-it
handoff. On Stop for now or no answer, or when Try again ends without asking (after its closing
line), the user's other work goes on in this session: a held finding is one the build already
could not fix by itself, so it holds the hand-off and not their work, unlike a new Critical in
the table below.'''
HELD_FIRST = r'''The pass before a ship holds the same way, before a send (`build-verify-security.md`, Before a Ship).'''
HELD_END = r'''A hold from before a ship (its line ends "This version has not been sent.") had only the send waiting: when it is lifted, nothing of the build's is run: a hand-off this session was making carries on from its step 1; otherwise the hand-off or /argo-it goes ahead when they ask for it. While any hold stands nothing is pushed either, whether or not the project has the check that refuses it (Q17): a fix this skill makes meanwhile is saved on this computer and sent once the hold is lifted.'''
SORTING = r'''The pass before a ship makes no such fix either; a Critical one it finds goes to The Hold.'''
TODO = r'''`finish` writes one line under `## Security Improvements` in TODO.md for each new item not brought
in and each `EXISTING` one, and removes an earlier run's lines for problems now gone. The form is
`- [the problem, in plain words] -- [file] ([scanner] [rule id]) -- [what it waits for]`, with
` + [scanner] [rule id]` per other finding, where what it waits for is "needs a person" or "a fix
was tried and not used: '[branch]'". The plain words are the ones given with `say`:
never a secret's value; the program adds the file. An `EXISTING` line gets the scanner's own title
and line. Lines of another form are never changed. The check does not save TODO.md; the skill's next
save does.'''
README_LAST = r'''Before a ship, the build's own security pass runs again (next paragraph); the fuller `/nemo-it` scan still runs only when you type it.'''
README_NEXT = r'''**Before a ship.** In a make-it app, the security pass a build runs (the five scanners, their
simple fixes, and the deep code audit) runs again when `/resume-it` hands your app to `/ship-it`.
Before `/argo-it` asks to send your app, the same scanners and deep code audit look at it and fix
nothing: that is left to `/resume-it`. A lesser problem the deep audit finds goes on your to-do
list, and the scanners' lesser ones are left to the check after a save and to the next pass
`/resume-it` runs. Either way, a serious (Critical) safety problem it finds still open means your app is not sent:
you're told what it is, and `/resume-it` starts with it. One whose fix is outside your app's
code (a cloud or proxy setting) does not stop the send: you're told what it is, and it goes to
the top of your to-do list. Neither does one in something you chose to leave out, or in your
go-live record: you're told it is there. For a password or key in that record, `/resume-it` waits
until you take it out or say to go on. While a build is held, your project's own checks also refuse `git push`, so a `/ship-it`
typed by mistake stops with the reason, and so does a push of your own. That stop lives in the
project's `.pre-commit-config.yaml`: apps built before this release get it from `/resume-it` when
their check file is in the form make-it writes, and an app without that file, or one that sits
inside a bigger project's repo, has no such stop; when several branches are pushed at once, only the first is checked. A
`/ship-it` you type without going through `/resume-it` is not preceded by this pass; the check
after each save still runs, where it can (not on Windows, or in an app inside a bigger project's
repo). This is not a `/nemo-it` run: attack tests on the running app,
the AI-safety test cases and the attestation still run only when you type `/nemo-it`. What could
not run (a scanner with Docker stopped, anything on Windows) is said before the hand-off, never
passed over. The steps are in `build-verify-security.md`, Before a Ship.'''
CLAUDE_END = r'''and before a ship the build's security pass runs again (at /resume-it's hand-off to /ship-it; before each /argo-it ask to send it only looks, and fixes nothing) and a Critical finding it finds still open holds the send (one whose fix is outside the app's code, or in a left-out item or the go-live record, is told and does not hold; for a password or key in that record, /resume-it waits until it is taken out or the person says to go on); while a build is held, the app's own checks, where it has them, refuse `git push`.'''
GUIDE = r'''Build-verify's checks run at build, and its security pass again before a ship (`build-verify-security.md`, Before a Ship); a /nemo-it run happens only when someone runs /nemo-it:'''
Q17 = r'''**Q17** [Tier 0] [FIX] **A held build is not sent** -- When `.pre-commit-config.yaml` exists at the top of the project's repo: it has the `held-build` check, at the send only (`stages: [pre-push]`), running `scripts/held-build-check.sh`, which is there; it names `pre-push` in `default_install_hook_types`, so the one `pre-commit install` switches it on with the rest, and sets `default_stages: [pre-commit]`, with `stages: [pre-commit]` on the three checks whose makers mark them for a send too (`trailing-whitespace`, `end-of-file-fixer`, `check-added-large-files`), so every other check make-it wrote still runs only at a save; and the file git runs before each send (`git rev-parse --git-path hooks/pre-push`) is pre-commit's own: it holds `File generated by pre-commit`. While the saved `.make-it-state.md` of the version being sent has a `Build held:` line, `git push` is refused with that line (`build-verify-security.md`, Before a Ship). A version saved while the build was held is sent once the version checked out comes after it and has no such line (not in a shallow copy too short for git to see the order). The scaffolds carry it. An app built earlier gets it from `held-build-stop.py`, which /resume-it's catch-up and /retrofit-it's Verify run (routine, no ask, one plain line): it changes only `.pre-commit-config.yaml` and `scripts/held-build-check.sh`, saves them alone, and switches the check on; a check file it does not recognise is left as it is and named in TODO.md, and a project that has any git hook besides the ones make-it sets up is left as it is. Besides git's hook files, the one thing it writes outside those two files is `makeit.heldbuildstop` in the repo's own git config, which lets another branch of the same repo get the check too. Until a branch has this change, a send made from it runs that branch's save checks and is not stopped by a hold. Such a send is refused when one of those checks refuses it (the one against saving to `main` does, on `main`), or when that branch has no check file. In /make-it's first build-verify the last condition is met at step 41c, with Q12, not in Part A. An app with no `.pre-commit-config.yaml`, or nested in a bigger repo, has no such stop, and that is said, not hidden (README, Before a ship).'''
LAST = r'''Before a ship the build's security pass runs again (`build-verify-security.md`, Before a Ship);
nothing runs before a merge, and a full scan still runs only when someone runs /nemo-it.'''
LOOK_REDEPLOY = r'''**0. In a make-it project, the security pass first, looking only** (one with
`.make-it/app-context.json`; `build-verify-security.md`, Before a Ship, In /argo-it), before
anything is read or asked. It changes no code, and saves nothing unless it holds. The to-do
lines it may write are among the changes step 1 lists, and step 4 saves them on the pick. If it
leaves a hold, stop here: nothing is sent, and the hold is told as that section says for
/argo-it. Every send that comes here "from its step 1" (PHASE 5c) starts at this step.'''
LOOK_DEPLOY = r'''Then, in a make-it project, the security pass, looking only (`build-verify-security.md`, Before
a Ship, In /argo-it), before the seal. It changes no code, and saves nothing unless it holds;
with no hold, the to-do lines it may write stay in the project folder, not saved, and are not
in the save on 'Send it'. If it leaves a hold, stop here: don't run the seal and don't show the
step-3 ask; nothing is sent, and the hold is told as that section says for /argo-it. When
Option 1 sends you back to step 1, this runs again too, between the unsaved-code check and the
seal.'''
# /argo-it's own text around the two paragraphs, which must stay: a digest of each piece's words, line wrapping undone.
# A meant change to a piece gets its new digest here (the failure prints it), with the change named in the pull request.
# LOOK_DEPLOY stands inside AG-de1's piece: it is taken out there only, once, and only word for word (AG-deploy pins it).
KEPT = [
 ("AG-re1", "redeploy", '\n**1. ', '\n**2. ', "57915d5879ce237f",
  "step 1: the read of the online copy, what the ask counts, and its stops"),
 ("AG-re2", "redeploy", '\n**2. ', '\n**3. ', "624c62033af06c13",
  "step 2: the ask"),
 ("AG-re3", "redeploy", '\n**3. ', '\n**4. ', "48a1b4de56efa2be",
  "step 3: the review and the secret check"),
 ("AG-re4", "redeploy", '\n**4. ', '\n**5. ', "46c73e363369b644",
  "step 4: the save, the send, the after-save pointer and the stops"),
 ("AG-de1", "deploy", '\n**1. ', '\nThen run the seal step now', "614e661f57b4dd05",
  "step 1: the unsaved-code check and its stop"),
 ("AG-seal", "deploy", '\nThen run the seal step now', '\n**2. ', "ffe203b342c695da",
  "step 1: the seal and the list of its files"),
 ("AG-de2", "deploy", '\n**2. ', '\n**3. ', "e170d59bf4144db8",
  "steps 2 and 2b: the reads and the secret check"),
 ("AG-de3", "deploy", '\n**3. ', '\n**4. ', "7f562e9e91f2a1df",
  "step 3: the ask"),
 ("AG-de4", "deploy", '\n**4. ', '\n**5. ', "6771cada44a2d956",
  "step 4: the save, the send, the after-save pointer and what is said")]

# --- helpers ------------------------------------------------------------------------------------------------
class Bad(Exception): pass
def flat(t): return " ".join(t.split())
def cut(t, start, end, what):
    """The text from START up to (not with) the next END; END None: to the end of the file."""
    n = t.count(start)
    if n != 1: raise Bad(f"{what}: its start is there {n} times (want once): {start.strip()[:70]}")
    i = t.index(start)
    if end is None: return t[i:]
    j = t.find(end, i + len(start))
    if j < 0: raise Bad(f"{what}: its end is not there: {end.strip()[:70]}")
    return t[i:j]
def para(t, start, what): return cut(t, start, "\n\n", what)
def step(t, name): return cut(t, f'<step name="{name}">', "</step>", f"step {name}")
def units(t):
    """One string per heading, paragraph and list item, however it is wrapped."""
    out, cur = [], []
    for l in t.split("\n"):
        if not l.strip() or re.match(r"#+ |---$|[-*] |\d+[.] ", l):
            if cur: out.append(flat("\n".join(cur)))
            cur = []
        if l.strip(): cur.append(l)
    if cur: out.append(flat("\n".join(cur)))
    return out
def same(got, want):
    g, w = flat(got), flat(want)
    if g != w:
        i = next((i for i, (x, y) in enumerate(zip(g, w)) if x != y), min(len(g), len(w)))
        raise Bad(f'differs at "...{g[max(0, i - 40):i + 60]}"; want "...{w[max(0, i - 40):i + 60]}"')
def ends(got, want):
    if not flat(got).endswith(flat(want)): raise Bad(f'ends "...{flat(got)[-90:]}"; want "...{flat(want)[-90:]}"')

CHECKS = {}  # id -> (what it says, function of the files' texts; raises Bad)
def check(cid, says):
    def add(f): CHECKS[cid] = (says, f); return f
    return add

# --- build-verify-security.md ---------------------------------------------------------------------------------
HEAD = "## Before a Ship: The Pass Runs Again"
def ship(T): return cut(T["B"], HEAD + "\n", "\n---\n", "the section Before a Ship")
SHIP = units(SECTION)
NAMES = [("S-head", "its heading"), ("S-where", "when it runs, on what code, with no rules of its own, and what gets no second run"),
 ("S-say", "the one line said before it starts, and all the person hears after it"), ("S-five", "six things a build never meets"),
 ("S-unsaved", "a fix or an undo never touches the person's unsaved work; a nested app is fixed in place, with a copy kept and no commit"),
 ("S-behaviour", "only 6c changes how the app behaves; a hardcoded secret is never moved without the person"),
 ("S-earlier", "a Critical an earlier audit left unfixed still counts, unless its fix is still in the code or a later audit clears it"),
 ("S-app", "how the app is started; an unchecked fix is taken out, and its to-do line says why, not that it failed"),
 ("S-data", "2b's test messages are not sent to the person's own app; in /resume-it, 2a's code checks still run"),
 ("S-notrun", "what did not run is said, with how many listed problems were not looked at again, and holds nothing by itself"),
 ("S-saved", "what it changed is saved by the skill; a 6c fix has its own commit, but none in a nested app; a finding that holds moves to the top"),
 ("S-look", "in /argo-it it only looks: what runs, what is written, what holds, how a High and a Critical that does not hold are told, what is left to others"),
 ("S-holds", "a version that holds is not sent; a Critical still not fixed holds, whatever the reason; The Hold, with differences"),
 ("S-line", "the Build held: line's ending"), ("S-opens", "the message's opening, and why and what is needed where no fix was made"),
 ("S-down", "only an app this run started is shut down, and none is started again after a lift"),
 ("S-resume", "in /resume-it: saved first, then the question; Try again saves first, then keeps to the six things; then on from step 1"),
 ("S-argo", "in /argo-it: nothing tried or asked, two files saved alone, the whole message, what /resume-it says for it"),
 ("S-other", "a send made any other way, and what the stop does not cover")]
assert len(NAMES) == len(SHIP), (len(NAMES), len(SHIP))
for k, (cid, says) in enumerate(NAMES):
    def unit(T, k=k):
        us = units(ship(T)); lead = " ".join(SHIP[k].split()[:4])
        near = next((u for u in us if u.startswith(lead)), us[k] if k < len(us) else "")
        if SHIP[k] not in us: same(near, SHIP[k])
    check(cid, f"build-verify-security.md, Before a Ship: {says}")(unit)
@check("S-only", "build-verify-security.md, Before a Ship: these paragraphs in this order, and nothing else")
def _(T):
    us = units(ship(T))
    if len(us) != len(SHIP): raise Bad(f"{len(us)} paragraphs and bullets; want {len(SHIP)}")
    for g, w in zip(us, SHIP):
        if g.split()[:4] != w.split()[:4]: raise Bad(f'"{g[:60]}" stands where "{w[:60]}" should')
@check("S-order", "The Hold, Phase 7, Before a Ship, What This Does NOT Replace, in this order, set off by --- lines")
def _(T):
    hs = re.findall(r"^## .*", T["B"], flags=re.M); want = ["## The Hold: A Critical Finding Is Still Open", "## Phase 7: Internal Report", HEAD, "## What This Does NOT Replace"]
    i = hs.index(want[0]) if want[0] in hs else 0
    if hs[i:i + 4] != want: raise Bad(f"the headings read {hs[i:i + 4]}")
    if not re.search(r"\n---\n\n" + re.escape(HEAD) + r"\n", T["B"]) or not re.search(r"\n---\n\n## What This Does NOT Replace\n", T["B"]): raise Bad("no --- line before one of them")
@check("S-words", 'Before a Ship never says "AI safety wiring" (another test counts those words in the file)')
def _(T):
    if "AI safety wiring" in flat(ship(T)): raise Bad("it does")
@check("B-when", "build-verify-security.md, When this runs, ends with the run before the app goes out")
def _(T): same(para(T["B"], "**When this runs:**", "When this runs"),
  "**When this runs:** After build-verify Part A (static checks) and Part B (live verification) pass, but BEFORE /try-it presents the app to the user. " + WHEN)
@check("B-hold", "The Hold, In /resume-it: a Critical its own audit leaves unfixed holds when the pass runs again before a ship, unless the rule names it as one that never does")
def _(T): same(para(T["B"], "**In /resume-it** a build", "The Hold, In /resume-it"),
  "**In /resume-it** a build that was held is picked up before anything else, and is not handed to /ship-it while its hold stands (`resume-it.md`, security-scanner-remediation). " + HOLD_LAST)

# --- /resume-it -----------------------------------------------------------------------------------------------
def held(T): return flat(para(step(T["RS"], "security-scanner-remediation"), "**A build that was held.**", "the held-build paragraph"))
@check("RS-step0", "/resume-it, ship-handoff, step 0: save, the whole pass, and at a hold write, seal, save and stop")
def _(T): same(cut(step(T["RS"], "ship-handoff"), "\n0. ", "\n1. ", "step 0"), STEP0)
@check("RS-gate", "/resume-it, ship-handoff: a held build still stops before step 0, as before")
def _(T): same(cut(step(T["RS"], "ship-handoff"), "A held build is never handed to /ship-it", "\n0. ", "the stop for a held build"), GATE)
@check("RS-first", "/resume-it's held-build paragraph: the pass before a ship holds the same way, right after its first sentence")
def _(T):
    if f"(`build-verify-security.md`, The Hold). {flat(HELD_FIRST)} This step runs for it first" not in held(T): raise Bad("the sentence is not there")
@check("RS-end", "/resume-it's held-build paragraph ends: only the send waited; a hand-off this session was making carries on, any other waits to be asked; nothing is pushed while any hold stands")
def _(T): ends(held(T), "unlike a new Critical in the table below. " + HELD_END)
@check("RS-kept", "/resume-it's held-build paragraph: its older sentences, not one word changed")
def _(T): same(held(T).replace(" " + flat(HELD_FIRST), "").replace(" " + flat(HELD_END), ""), HELD)

# --- auto-scan.md ---------------------------------------------------------------------------------------------
@check("A-sorting", "auto-scan.md, Sorting ends: the pass before a ship makes no such fix either; a Critical it finds goes to The Hold")
def _(T): ends(cut(T["A"], "### Sorting (the coordinator's judgment)\n", "\n\n", "Sorting"), "by the change to the `fixed in` version on its line. " + SORTING)
@check("A-last", "auto-scan.md's last section: the pass before a ship, nothing before a merge, a full scan only when typed")
def _(T): same(cut(T["A"], "\n## Before a merge or ship\n", None, "the last section"), "## Before a merge or ship " + LAST)
@check("A-todo", "auto-scan.md, The to-do list: the same words in the same order, however it is wrapped")
def _(T): same(cut(T["A"], "### The to-do list\n", "\n\n", "The to-do list"), "### The to-do list " + TODO)
@check("A-size", "auto-scan.md: at most 190 lines, none over 100 columns")
def _(T):
    ls = T["A"].splitlines(); wide = [i + 1 for i, l in enumerate(ls) if len(l) > 100]
    if len(ls) > 190 or wide: raise Bad(f"{len(ls)} lines; over 100 columns: {wide}")

# --- the documents ----------------------------------------------------------------------------------------------
def after_save(T): return cut(T["RD"], "\n### A security check after every save\n", "\n---\n", "README, A security check after every save") + "\n\n"
@check("R-last", "README: the pass runs again before a ship; the fuller /nemo-it scan runs only when typed")
def _(T): ends(para(after_save(T), "What it is not:", "README, What it is not"), "It doesn't run on Windows yet. " + README_LAST + " The steps are in `auto-scan.md`.")
@check("R-next", "README: the paragraph Before a ship, right after it, word for word")
def _(T): same(cut(after_save(T), "The steps are in `auto-scan.md`.\n\n", None, "README, after The steps are in auto-scan.md")[34:].split("\n\n")[0], README_NEXT)
@check("CL-end", "CLAUDE.md, Security Hardening ends: the build's security pass before a ship, and git push refused while held")
def _(T): ends(cut(T["CL"], "\n4. **Security Hardening** -- ", "\n5. ", "CLAUDE.md, Security Hardening"), "anything else goes to TODO.md, " + CLAUDE_END)
@check("G-runs", "ship-it-guide.md, What make-it runs before /ship-it: the pass again before a ship; /nemo-it only when run")
def _(T): same(cut(T["G"], "None of these is a /ship-it step", "\n- ", "What make-it runs before /ship-it"),
  "None of these is a /ship-it step, so /ship-it doesn't repeat them. " + GUIDE)
@check("NEMO", "ship-it-guide.md: a /nemo-it run is recommended before each production deploy, and nothing enforces it")
def _(T):
    if "A /nemo-it run is recommended before each production deploy, and nothing in make-it enforces it." not in flat(T["G"] + "\n" + T["G2"]): raise Bad("the sentence is gone")
@check("NOTE", "README, Version History: the dated entry that said it was not built yet is left as it was")
def _(T):
    if "- **Not built yet: the run before a merge or ship.** That is where the listed problems will be fixed, with a full scan. Until it lands, run `/nemo-it` and `/fix-it` yourself before you ship." not in flat(cut(T["RD"], "\n## Version History\n", None, "Version History")): raise Bad("the entry changed")
@check("STALE", "no skill, reference or document (the README's Version History aside) says the run before a ship is not built")
def _(T):
    hits = []
    for name, t in T.items():
        if name == "RD": t = t.split("\n## Version History\n")[0]
        for s in (s for u in units(t) for s in re.split(r"(?<=[.;]) ", u)):
            if re.search(r"\b(not|isn't) (yet )?built\b", s, re.I) and re.search(r"merge or ship|before (a|you|the) (ship|send)|hand-off to /ship-it", s, re.I): hits.append(f'{FILES.get(name, name)}: "{s[-120:]}"')
    if hits: raise Bad("; ".join(hits))

# --- build-standards Q17 and the range ----------------------------------------------------------------------------
@check("Q-17", "build-standards-2.md: Q17, one line, word for word, once")
def _(T):
    ls = [l for l in T["BS2"].split("\n") if l.startswith("**Q17**")]
    if len(ls) != 1 or "\n**Q17**" in T["BS1"]: raise Bad(f"Q17 is there {len(ls)} times, and must not be in the first part, build-standards.md")
    same(ls[0], Q17)
@check("Q-after", "build-standards-2.md: Q17 is the next check after Q16")
def _(T):
    ids = re.findall(r"^\*\*([A-Z]+\d+)\*\* ", T["BS2"], flags=re.M)
    if "Q16" not in ids or ids[ids.index("Q16") + 1:][:1] != ["Q17"]: raise Bad("it is not")
@check("Q-range", "make-it.md, resume-it.md, retrofit-it.md and DEVOPS-GUIDE.md read Q01-Q17, and none reads Q01-Q16")
def _(T):
    for k, w in (("MK", "- **Q01-Q17**: Code quality"), ("RS", "**Code Quality (Q01-Q17):**"), ("RF", "- **Q01-Q17**: Code quality"), ("DV", "code quality (Q01-Q17)")):
        if w not in T[k] or "Q01-Q16" in T[k]: raise Bad(FILES[k])
@check("Q-retrofit", "/retrofit-it's Verify line says how Q17 is added")
def _(T): ends(next((l for l in T["RF"].split("\n") if re.match(r"- \*\*Q01-Q\d+\*\*: Code quality", l)), ""),
  "with its one plain line; Q17 is added by `held-build-stop.py`, as /resume-it's catch-up does)")

# --- /argo-it ---------------------------------------------------------------------------------------------------
@check("AG-redeploy", "/argo-it, redeploy: the look is its first step, before step 1, word for word; troubleshooting's sends start there")
def _(T): same(cut(step(T["AG"], "redeploy"), "Keep it simple and non-technical.\n", "\n**1. ", "redeploy, before step 1"), "Keep it simple and non-technical. " + LOOK_REDEPLOY)
@check("AG-deploy", "/argo-it, first deploy: the look, word for word, right after the unsaved-code stop and right before the seal")
def _(T): same(cut(step(T["AG"], "deploy"), "files]], or run /wrap-it, then run /argo-it again.\"\n", "\nThen run the seal step now, before step 2", "deploy, between the unsaved-code stop and the seal"),
  "files]], or run /wrap-it, then run /argo-it again.\" " + LOOK_DEPLOY)
for cid, name, a, b, want, says in KEPT:
    def piece(T, cid=cid, name=name, a=a, b=b, want=want):
        words = flat(cut(step(T["AG"], name), a, b, name))
        if cid == "AG-de1": words = words.replace(" " + flat(LOOK_DEPLOY), "", 1)
        got = hashlib.sha256(words.encode()).hexdigest()[:16]
        if got != want: raise Bad(f"its words changed (digest {got}; want {want})")
    check(cid, f"/argo-it, {name}, {says}: as it was")(piece)
@check("AG-pointers", "/argo-it: its two after-save pointers, one after each send's save, word for word")
def _(T):
    for name, cmd in (("redeploy", "git commit"), ("deploy", "git commit-tree")):
        w = f"**After this save,** if one went through in this step (its `{cmd}` ran and exited 0), follow `auto-scan.md`, After a save, to its end before anything else."
        if flat(step(T["AG"], name)).count(w) != 1: raise Bad(f"{name}: the pointer is not there once")
@check("AG-rule", "/argo-it changes the app's code on its own only for 3a's safe fixes: said in troubleshooting and in the safety rules")
def _(T):
    for w in ("argo-it changes the app's code on its own only for 3a's safe fixes, so any other fix is active confirmation",
              "- NEVER change how the app behaves -- on its own, argo-it touches application source code only for step 3a's safe automatic fixes (formatting, imports), and lists each file it changed; any other change to the code waits for the user's pick"):
        if flat(T["AG"]).count(w) != 1: raise Bad(f'not there once: "{w[:70]}"')
@check("AG-routes", "/argo-it, troubleshooting: its five rows that lead to a send, and its rule, go to PHASE 5b from its step 1")
def _(T):
    n = flat(step(T["AG"], "post-deploy-troubleshoot")).lower().count("go to phase 5b (redeploy) from its step 1")
    if n != 5 or "every send from it goes through PHASE 5b from its step 1" not in flat(T["AG"]): raise Bad(f"{n} rows (want 5), or the rule is gone")

# --- the opposites: (check id: what is planted, file, old, new). OLD is found however it is wrapped, once in the file --------
CONTROLS = [
 ("S-head: the heading renamed", "B", HEAD, "## Before a Ship: The Pass May Run Again"),
 ("S-where: only when the code changed", "B", "Phases 1 to 6 run again before the app goes out, when", "Phase 6 runs again before the app goes out, if the code changed, when"),
 ("S-where: /argo-it left out", "B", "the run also comes before each of /argo-it's asks to send", "the run never comes before /argo-it's asks to send"),
 ("S-where: it does more than look in /argo-it", "B", "redeploy and deploy), where it only looks (In /argo-it, below).", "redeploy and deploy)."),
 ("S-where: it runs on the last save", "B", "Either way the run is on the code as it is now;", "Either way the run is on the code as last saved;"),
 ("S-where: it has rules of its own", "B", "the way a build runs it. The run has no rules of its own here:", "the way a build runs it. The run has its own rules here:"),
 ("S-where: a typed /ship-it is said to get the run", "B", "without /resume-it, is not preceded by this run", "without /resume-it, is preceded by this run too"),
 ("S-where: the after-save check is said to have looked everywhere", "B", "looks at what the skills save, where it can run", "has looked at everything since"),
 ("S-say: nothing is said first", "B", "Before it starts, say one line:", "Before it starts, say nothing, not even:"),
 ("S-say: that the app was started is not among what they hear", "B", "what the check after a save says, that the app was started, what did not run, or a hold.", "what the check after a save says, what did not run, or a hold."),
 ("S-say: what the check after a save says is not among what they hear (the old words are back)", "B", "only what 6d says, what the check after a save says, that the app", "only what 6d says, that the app"),
 ("S-five: four things", "B", "Six things a build never meets:", "Four things a build never meets:"),
 ("S-unsaved: an undo may put such a file back", "B", "and an undo never puts back, a file", "but an undo may put back, a file"),
 ("S-unsaved: the finding is closed", "B", "is not made, and its finding stays open.", "is not made, and its finding is closed."),
 ("S-unsaved: a nested app is no exception (the old end is back)", "B", "and its finding stays open. A nested app is the exception (its folder is inside a bigger project's repo, which is not the app's: `retrofit-it.md`, Nested app): the pass makes no commit there, so what it or /retrofit-it changed stays unsaved. There a fix may change such a file (Strategy 13's stop for one does not apply), once a copy of the file as it was just before that fix is kept outside the bigger project's folder (in a folder made for this run, removed when the run ends). The fix is undone by putting that copy back and deleting any file it added; a later fix in the same file goes with it, and its finding is open again. Nothing is committed.", "and its finding stays open."),
 ("S-unsaved: a nested app's fix is committed", "B", "its finding is open again. Nothing is committed.", "its finding is open again. The fix is committed."),
 ("S-unsaved: no copy of the file is kept in a nested app", "B", ", once a copy of the file as it was just before that fix is kept outside the bigger project's folder (in a folder made for this run, removed when the run ends). The fix is undone by putting that copy back and deleting any file it added;", ". The fix is undone by hand;"),
 ("S-unsaved: the copy is of the file as the run found it, not as it was before that fix", "B", "a copy of the file as it was just before that fix is kept", "a copy of the file as it was when the run began is kept"),
 ("S-unsaved: the copy may be kept inside the bigger project (the old words are back)", "B", "is kept outside the bigger project's folder", "is kept outside the app's folder"),
 ("S-unsaved: a later fix in the same file is not said to go with an undo", "B", "deleting any file it added; a later fix in the same file goes with it, and its finding is open again.", "deleting any file it added."),
 ("S-behaviour: the silent cycles change behaviour too", "B", "is made only by 6c. The silent cycles never make one", "is made by 6c. The silent cycles make one too"),
 ("S-behaviour: a secret is moved without the person", "B", "a hardcoded secret is never moved without the person", "a hardcoded secret is moved without the person"),
 ("S-earlier: an old Critical is dropped", "B", "left unfixed is still confirmed, unless 6c has fixed it since and that fix is still in the code, or an audit since then looked at it again and no longer confirms it", "left unfixed is dropped, unless an audit since then confirms it again"),
 ("S-earlier: one 6c has fixed still counts (the old words are back)", "B", "unless 6c has fixed it since and that fix is still in the code, or an audit since", "unless an audit since"),
 ("S-earlier: one whose fix was undone or taken out no longer counts", "B", "6c has fixed it since and that fix is still in the code, or", "6c has fixed it since, or"),
 ("S-app: a fix that was not checked stays", "B", "and the fix it was for is taken out again: a fix that was not checked does not go out", "and the fix it was for stays in: it goes out unchecked"),
 ("S-app: its to-do line does not say the check could not run (the sentence is gone)", "B", "Its to-do line says that its check could not run and why, not that the fix failed. A project", "A project"),
 ("S-app: its to-do line says the fix failed", "B", "says that its check could not run and why, not that the fix failed.", "says that the fix failed."),
 ("S-app: started wherever its settings point", "B", "only when it can start here), and left running", "wherever its settings point), and left running"),
 ("S-app: left running is said at a hold too", "B", "When the run started the app and nothing holds, say:", "When the run started the app, hold or no hold, say:"),
 ("S-data: 2b's messages are sent", "B", "2b's test messages are not sent here: by now", "2b's test messages are sent here too: by now"),
 ("S-data: 2a's code checks are left out too", "B", "In /resume-it, 2a's code checks still run.", "In /resume-it, 2a's code checks do not run either."),
 ("S-data: 2a is said to run in /argo-it too (the old words are back)", "B", "In /resume-it, 2a's code checks still run.", "2a's code checks still run."),
 ("S-notrun: passed over", "B", "did not run is not passed over: before", "did not run is passed over: nothing before"),
 ("S-notrun: listed problems its scanner could not look at again are not said", "B", "that name it and no scanner that ran), say how many, as \"at least [N]\": they have not been looked at again. By", "that name it and no scanner that ran), say nothing of them. By"),
 ("S-notrun: the listed problems are said to have been looked at", "B", 'say how many, as "at least [N]": they have not been looked at again.', 'say how many, as "at least [N]": they have been looked at again.'),
 ("S-notrun: a count that may be short is said as exact (the old words are back)", "B", 'say how many, as "at least [N]": they', "say how many: they"),
 ("S-notrun: a problem another scanner did look at is counted", "B", "that name it and no scanner that ran), say", "that name it), say"),
 ("S-notrun: the whole sentence is gone", "B", "When a scanner did not run and the to-do list still has problems an earlier check found with it (the lines under `## Security Improvements` that name it and no scanner that ran), say how many, as \"at least [N]\": they have not been looked at again. By", "By"),
 ("S-notrun: it holds by itself", "B", "By itself it holds nothing;", "By itself it holds the send;"),
 ("S-saved: a held finding stays where it is on the list", "B", "one that holds has its line moved to the top of that section", "one that holds keeps its line where it is"),
 ("S-saved: a nested app's 6c fix is said to have its commit (the old words are back)", "B", "already has its own commit (in a nested app it has none: the unsaved-work rule above).", "already has its own commit."),
 ("S-holds: a held version is sent with a warning", "B", "and a version that holds is not sent.", "and a version that holds is sent with a warning."),
 ("S-holds: a Critical whose fix was not made does not hold", "B", "whatever the reason, counts as left unfixed: it holds, unless", "whatever the reason, does not count as left unfixed: it does not hold, unless"),
 ("S-holds: one whose fix was taken out is not counted", "B", "that is still not fixed, whatever the reason, counts", "whose fix was not made for one of the reasons above counts"),
 ("S-holds: one whose fix had to stop early is not counted (the old words are back)", "B", "that is still not fixed, whatever the reason, counts", "whose fix was not made, or was taken out, for one of the reasons above counts"),
 ("S-holds: only one that had its two tries is counted", "B", "that is still not fixed, whatever the reason, counts", "that is still not fixed after its two tries counts"),
 ("S-holds: what never holds now holds", "B", "it holds, unless that rule names it as one that never does.", "it holds."),
 ("S-line: a build's ending", "B", 'line ends "This version has not been sent." where', 'line ends "The app has not been shown as ready." where'),
 ("S-opens: a build's opening", "B", "\"I've stopped before sending your app out.\"", "\"Your app is ready to send.\""),
 ("S-opens: a try is claimed where no fix was made", "B", "the message says why and what it needs in place of \"I tried ...\".", "the message still says \"I tried ...\"."),
 ("S-opens: what it needs is left out", "B", "the message says why and what it needs in place of", "the message says why in place of"),
 ("S-down: the person's own app is shut down", "B", "is the person's, and is left running. When", "is shut down too. When"),
 ("S-down: the app is started again after a lift", "B", "When the hold is lifted and the app is not running, it is not started again: only the send waited.", "When the hold is lifted and the app is not running, it is started again."),
 ("S-resume: the question comes before the save", "B", "the work is sealed and saved first (`resume-it.md`, ship-handoff, step 0), then the question follows", "the question comes first (`resume-it.md`, ship-handoff, step 0), then the work is saved"),
 ("S-resume: on from step 1 in any later session", "B", "When the hold is lifted in the same session, the hand-off", "When the hold is lifted, the hand-off"),
 ("S-resume: a Try again's run is free of the six things", "B", "then it keeps to the six things above too, except that it may make the fix its pick allows (The Hold, Try again).", "then it is a build's run: the six things above do not bind it."),
 ("S-resume: a Try again's run does not save first (the old words are back)", "B", "A Try again's run first saves what is not saved yet, as that step 0 does (a nested app gets no commit, there or here: the unsaved-work rule above lets its fix be made), so that no fix is kept from a file only because the person had not saved it; then it keeps", "A Try again's run keeps"),
 ("S-resume: a Try again saves only after its run", "B", "A Try again's run first saves what is not saved yet, as that step 0 does (a nested app gets no commit, there or here: the unsaved-work rule above lets its fix be made), so that no fix is kept from a file only because the person had not saved it; then it keeps to the six things above too, except that it may make the fix its pick allows (The Hold, Try again).", "A Try again's run keeps to the six things above too, except that it may make the fix its pick allows (The Hold, Try again). After it, it saves what is not saved yet, as that step 0 does."),
 ("S-resume: a Try again may not make the fix its pick allows", "B", "keeps to the six things above too, except that it may make the fix its pick allows (The Hold, Try again).", "keeps to the six things above too."),
 ("S-resume: a nested app's save is not set apart (the old words are back)", "B", "as that step 0 does (a nested app gets no commit, there or here: the unsaved-work rule above lets its fix be made), so that no fix", "as that step 0 does, so that no fix"),
 ("S-look: it fixes too", "B", "run and nothing else does: no fix, no undo, no rebuild, no start of the app, and no save unless it holds.", "run, and so do their fixes."),
 ("S-look: it saves each time", "B", "no start of the app, and no save unless it holds.", "no start of the app, and one save at its end."),
 ("S-look: the audit is left out", "B", "so there the scan (Phase 1) and the audit (6a, 6b) run and nothing else does", "so there the scan (Phase 1) runs and nothing else does"),
 ("S-look: a scanner's Critical does not count", "B", "There a CRITICAL scanner finding counts as still there after the three cycles, and a confirmed", "There a CRITICAL scanner finding counts for nothing, and a confirmed"),
 ("S-look: an untried Critical from the audit does not count", "B", "deep-audit finding as still not fixed: the rule", "deep-audit finding does not, having had no try: the rule"),
 ("S-look: two tries are claimed where none is made (the old words are back)", "B", "deep-audit finding as still not fixed: the rule", "deep-audit finding as left unfixed after its two tries: the rule"),
 ("S-look: a try is claimed on the to-do list", "B", 'each says "not tried here" where a line has what was tried', 'each says "tried twice" where a line has what was tried'),
 ("S-look: a High is told as one it could not fix", "B", "One safety problem I found is not fixed yet:", "One safety problem I found I could not fix on my own:"),
 ("S-look: a Critical that does not count is told to nobody (the sentence is gone)", "B", "A confirmed Critical that does not count under the rule at the top of The Hold is listed and told as 6d has it, and a scanner's CRITICAL in a left-out item is told in the one line `resume-it.md` has for it (security-scanner-remediation, step 1). Either kind on the go-live record is told in the words `resume-it.md` has for it there, and nothing waits: \"Run /resume-it: it says what to do.\" stands in place of \"Before we go on: ...\" and what follows it. Apart from", "Apart from"),
 ("S-look: a scanner's Critical in a left-out item is told to nobody", "B", "is listed and told as 6d has it, and a scanner's CRITICAL in a left-out item is told in the one line `resume-it.md` has for it (security-scanner-remediation, step 1).", "is listed and told as 6d has it."),
 ("S-look: one on the go-live record waits for the person (the words that wait are back)", "B", "there, and nothing waits: \"Run /resume-it: it says what to do.\" stands in place of \"Before we go on: ...\" and what follows it.", "there, \"Before we go on: ...\" and what follows it included."),
 ("S-look: one on the go-live record is told to nobody (the sentence is gone)", "B", "Either kind on the go-live record is told in the words `resume-it.md` has for it there, and nothing waits: \"Run /resume-it: it says what to do.\" stands in place of \"Before we go on: ...\" and what follows it. Apart from", "Apart from"),
 ("S-look: only one kind on the go-live record is said to be told so (the old words are back)", "B", "Either kind on the go-live record is told", "One on the go-live record is told"),
 ("S-look: other files may be written", "B", "and a hold's own files, nothing in the project is written.", "and a hold's own files, other files may be written."),
 ("S-look: the scanners' lesser findings are dropped unsaid", "B", "Phase 1's other findings are not written here: the scanners' are left to the after-save check that follows /argo-it's save, where it runs (`auto-scan.md`), and all of them to the next pass /resume-it runs.", "Phase 1's other findings are dropped."),
 ("S-only: another paragraph on /argo-it before it", "B", "**In /argo-it the run only looks.**", "**In /argo-it too** a fix is made.\n\n**In /argo-it the run only looks.**"),
 ("S-argo: it asks", "B", "In /argo-it nothing was tried and nothing is asked.", "In /argo-it nothing was tried and the question is asked too."),
 ("S-argo: the person's unsaved changes are saved with it", "B", "and the person's unsaved changes in every other file are left as they are; when", "with the person's unsaved changes; when"),
 ("S-argo: the two files it saves are not set apart", "B", "the person's unsaved changes in every other file are left", "the person's unsaved changes are left"),
 ("S-argo: with no save there is no hold", "B", "when that save cannot be made, or the app is nested (it gets no commit), the hold stands all the same, in the files on this computer.", "when that save cannot be made, or the app is nested (it gets no commit), there is no hold."),
 ("S-argo: a nested app is not named (the old words are back)", "B", "when that save cannot be made, or the app is nested (it gets no commit), the hold", "when that save cannot be made, the hold"),
 ("S-argo: a try is claimed", "B", "I don't try a fix here: /resume-it does that.", "I tried to fix this and could not."),
 ("S-argo: an earlier try is denied (the old words are back)", "B", "I don't try a fix here: /resume-it does that.", "I haven't tried to fix this: /resume-it does that."),
 ("S-argo: it says /argo-it never changes code", "B", "I don't try a fix here: /resume-it does that.", "I don't change your app's code here; /resume-it can try to fix this."),
 ("S-argo: saved is said", "B", "/resume-it does that. Your files are on this computer, and this", "/resume-it does that. Your work is saved, and this"),
 ("S-argo: where to go next is left out", "B", 'your to-do list. Run /resume-it: it starts with this." When', 'your to-do list." When'),
 ("S-argo: /resume-it claims a try", "B", 'its message says "Nothing has been tried yet." in place of "I tried ..." for', 'its message says "I tried ..." for'),
 ("S-argo: an earlier try is hidden", "B", 'in place of "I tried ..." for each problem whose to-do line does not say what was tried, until', 'in place of "I tried ..." until'),
 ("S-argo: could not fix is said beside nothing tried (the old end is back)", "B", 'until a Try again has run; while that is any problem it lists, it also leaves out "that I could not fix on my own".', "until a Try again has run."),
 ("S-argo: could not fix is said when only some were tried", "B", "while that is any problem it lists,", "while that is every problem it lists,"),
 ("S-other: git push goes through", "B", "has a `Build held:` line, `git push` is refused, with", "has a `Build held:` line, `git push` goes through, with"),
 ("S-other: every app is said to have the stop", "B", "neither is one in an app with no `.pre-commit-config.yaml`, in an app whose check file or other git hooks make-it does not recognise, in an app nested in a bigger repo, or when the branch checked out does not have the check yet.", "every app has it."),
 ("S-only: a paragraph added", "B", "Six things a build never meets:", "A person in a hurry may skip the run.\n\nSix things a build never meets:"),
 ("S-only: the bullets' order changed", "B", "- **What did not run.** A scanner", "- **Something else.** Nothing.\n- **What did not run.** A scanner"),
 ("S-only: another bullet stands in the first one's place", "B", "- **The person's unsaved work.**", "- **The person's own data in the app.**"),
 ("S-order: the section after What This Does NOT Replace", "B", HEAD, "## What This Does NOT Replace\n\n" + HEAD),
 ("S-order: no line above it", "B", "---\n\n" + HEAD, HEAD),
 ("S-words: the counted words are in it", "B", "Six things a build never meets:", "Six things (AI safety wiring aside) a build never meets:"),
 ("B-when: only once, at the build", "B", "Its Phases 1 to 6 run again before the app goes out (Before a Ship, below).", "They never run again."),
 ("B-hold: not built is back", "B", "stays at the top of TODO.md. It holds when the pass runs again before a ship (Before a Ship, below), unless the rule above names it as one that never does: that one is told and listed as 6d has it.", "stays at the top of TODO.md: holding /resume-it's hand-off to /ship-it for it is not built yet."),
 ("B-hold: it never holds", "B", "It holds when the pass runs again before a ship", "It never holds, not when the pass runs again before a ship either"),
 ("B-hold: every one holds, whatever the rule names (the old end is back)", "B", "when the pass runs again before a ship (Before a Ship, below), unless the rule above names it as one that never does: that one is told and listed as 6d has it.", "when the pass runs again before a ship (Before a Ship, below)."),
 ("B-hold: how one that never holds is told and listed is not said (the old end is back)", "B", "names it as one that never does: that one is told and listed as 6d has it.", "names it as one that never does."),
 ("RS-step0: only the audit, and only when the code changed", "RS", "Save what is not saved yet (as step 2 does; in a nested app this step makes no commit: `build-verify-security.md`, Before a Ship, The person's unsaved work), then run the security pass again on the code as it is now", "If the code changed, run step 6c again"),
 ("RS-step0: the person's work is not saved first", "RS", "0. Save what is not saved yet (as step 2 does; in a nested app this step makes no commit: `build-verify-security.md`, Before a Ship, The person's unsaved work), then run", "0. Run"),
 ("RS-step0: a nested app's work is committed (the old words are back)", "RS", "0. Save what is not saved yet (as step 2 does; in a nested app this step makes no commit: `build-verify-security.md`, Before a Ship, The person's unsaved work), then run", "0. Save what is not saved yet (as step 2 does), then run"),
 ("RS-step0: the scanners are left out", "RS", "its scanners and their fixes, then the deep code audit", "the deep code audit"),
 ("RS-step0: a hold is not saved", "RS", "write the `Build held:` line, seal and save (steps 1b and 2), then stop here", "stop here"),
 ("RS-step0: a hold does not stop it", "RS", "then stop here with the hold's message and its question; steps 1 to 5 run once it is lifted.", "then say the hold's message and go on with steps 1 to 5."),
 ("RS-gate: a held build goes on to step 0", "RS", "A held build is never handed to /ship-it: while", "A held build may be handed to /ship-it: while"),
 ("RS-gate: it does not stop there", "RS", "(`build-verify-security.md`, The Hold) and stop here.", "(`build-verify-security.md`, The Hold) and go on."),
 ("RS-first: the sentence gone", "RS", HELD_FIRST, ""),
 ("RS-first: the pass before a ship never holds", "RS", "The pass before a ship holds the same way, before a send", "The pass before a ship never holds a send"),
 ("RS-end: the build's own steps run too", "RS", "nothing of the build's is run: a hand-off", "everything of the build's is run: a hand-off"),
 ("RS-end: a hand-off this session was making waits to be asked again (the old words are back)", "RS", "is run: a hand-off this session was making carries on from its step 1; otherwise the hand-off or", "is run, and the hand-off or"),
 ("RS-end: a hand-off from an earlier session carries on too", "RS", "a hand-off this session was making carries on", "a hand-off any session was making carries on"),
 ("RS-end: the hand-off starts by itself", "RS", "or /argo-it goes ahead when they ask for it.", "or /argo-it goes ahead at once."),
 ("RS-end: a fix is pushed while a hold stands", "RS", "While any hold stands nothing is pushed either, whether or not the project has the check that refuses it (Q17):", "While a hold stands a fix is pushed as usual, unless the project's check refuses it (Q17):"),
 ("RS-end: every project is said to have the check", "RS", "whether or not the project has the check that refuses it (Q17)", "the project's own check refuses it (Q17)"),
 ("RS-kept: an older sentence changed", "RS", "so it holds the hand-off and not their work", "so it holds the hand-off and their work"),
 ("A-sorting: the pass does make such a fix", "A", "The pass before a ship makes no such fix either;", "The pass before a ship makes such a fix;"),
 ("A-sorting: a Critical still open goes out", "A", "a Critical one it finds goes to The Hold.", "a Critical one it finds is only listed."),
 ("A-sorting: one it could not look for is said to hold (the old words are back)", "A", "a Critical one it finds goes to The Hold.", "a Critical one still open holds the ship."),
 ("A-last: not built is back", "A", "Before a ship the build's security pass runs again (`build-verify-security.md`, Before a Ship);", "This part is not built yet;"),
 ("A-last: it runs before a merge too", "A", "nothing runs before a merge, and", "it runs before a merge too, and"),
 ("A-last: a full scan runs by itself", "A", "a full scan still runs only when someone runs /nemo-it", "a full scan runs by itself too"),
 ("A-todo: a word changed", "A", "Lines of another form are never changed.", "Lines of another form are changed too."),
 ("A-size: a line over 100 columns", "A", "### The to-do list", "### The to-do list" + " x" * 50),
 ("A-size: over 190 lines", "A", "### The to-do list", "x\n" * 30 + "\n### The to-do list"),
 ("R-last: not built is back", "RD", "Before a ship, the build's own security pass runs again (next paragraph);", "The run before a merge or ship is not built yet;"),
 ("R-last: the fuller scan runs by itself", "RD", "the fuller `/nemo-it` scan still runs only when you type it", "the fuller `/nemo-it` scan runs then too"),
 ("R-next: the app is sent with a Critical open", "RD", "it finds still open means your app is not sent: you're told", "it finds still open means your app is sent and you're told"),
 ("R-next: one it could not look for is said to stop the send (the old words are back)", "RD", "safety problem it finds still open means", "safety problem that is still open means"),
 ("R-next: every Critical is said to stop the send (the new sentences are gone)", "RD", "`/resume-it` starts with it. One whose fix is outside your app's code (a cloud or proxy setting) does not stop the send: you're told what it is, and it goes to the top of your to-do list. Neither does one in something you chose to leave out, or in your go-live record: you're told it is there. For a password or key in that record, `/resume-it` waits until you take it out or say to go on.", "`/resume-it` starts with it."),
 ("R-next: one in a left-out item or the go-live record is not said to go out", "RD", "to the top of your to-do list. Neither does one in something you chose to leave out, or in your go-live record: you're told it is there. For a password or key in that record, `/resume-it` waits until you take it out or say to go on.", "to the top of your to-do list."),
 ("R-next: the go-live record is not named (the old words are back)", "RD", "you chose to leave out, or in your go-live record: you're", "you chose to leave out: you're"),
 ("R-next: that a password or key in that record makes /resume-it wait is not said", "RD", "you're told it is there. For a password or key in that record, `/resume-it` waits until you take it out or say to go on.", "you're told it is there."),
 ("R-next: /argo-it is said to fix", "RD", "look at it and fix nothing: that is left to `/resume-it`.", "look at it and fix what they can."),
 ("R-next: every lesser problem is said to go on the list", "RD", "A lesser problem the deep audit finds goes on your to-do list, and the scanners' lesser ones are left to the check after a save and to the next pass `/resume-it` runs.", "A lesser problem goes on your to-do list."),
 ("R-next: the check after a save is said to see every lesser one (the old end is back)", "RD", "are left to the check after a save and to the next pass `/resume-it` runs.", "are left to the check after a save."),
 ("R-next: a nested app is said to have the stop", "RD", "or one that sits inside a bigger project's repo, has no such stop", "has no such stop"),
 ("R-next: every earlier app is said to get it", "RD", "get it from `/resume-it` when their check file is in the form make-it writes", "get it from `/resume-it`"),
 ("R-next: a typed /ship-it is said to get the pass", "RD", "without going through `/resume-it` is not preceded by this pass", "without going through `/resume-it` is preceded by this pass too"),
 ("R-next: the after-save check is said to run everywhere", "RD", "still runs, where it can (not on Windows, or in an app inside a bigger project's repo).", "has still run."),
 ("R-next: it is called a /nemo-it run", "RD", "This is not a `/nemo-it` run: attack tests", "This is a `/nemo-it` run: attack tests"),
 ("R-next: what did not run is passed over", "RD", "is said before the hand-off, never passed over.", "is passed over."),
 ("CL-end: not built is back", "CL", CLAUDE_END, "and the run before a merge or ship is not built yet."),
 ("CL-end: a Critical does not hold the send", "CL", "and a Critical finding it finds still open holds the send (one whose fix is outside the app's code, or in a left-out item or the go-live record, is told and does not hold; for a password or key in that record, /resume-it waits until it is taken out or the person says to go on);", "and a Critical finding it finds still open is listed;"),
 ("CL-end: one it could not look for is said to hold the send (the old words are back)", "CL", "and a Critical finding it finds still open holds the send (", "and a Critical finding still open holds the send ("),
 ("CL-end: every Critical is said to hold the send (the new words are gone)", "CL", "still open holds the send (one whose fix is outside the app's code, or in a left-out item or the go-live record, is told and does not hold; for a password or key in that record, /resume-it waits until it is taken out or the person says to go on);", "still open holds the send;"),
 ("CL-end: the go-live record is not named (the old words are back)", "CL", "or in a left-out item or the go-live record, is told", "or in a left-out item, is told"),
 ("CL-end: that a password or key in that record makes /resume-it wait is not said", "CL", "is told and does not hold; for a password or key in that record, /resume-it waits until it is taken out or the person says to go on);", "is told and does not hold);"),
 ("CL-end: every app is said to have the check", "CL", "the app's own checks, where it has them, refuse", "the app's own checks refuse"),
 ("CL-end: which pass is not said", "CL", "the build's security pass runs again (at", "the same pass runs again (at"),
 ("CL-end: /argo-it is said to fix", "CL", "before each /argo-it ask to send it only looks, and fixes nothing)", "before each /argo-it ask to send)"),
 ("G-runs: only at build", "G", "run at build, and its security pass again before a ship (`build-verify-security.md`, Before a Ship);", "run at build;"),
 ("G-runs: a /nemo-it run happens by itself", "G", "a /nemo-it run happens only when someone runs /nemo-it:", "a /nemo-it run happens before each ship:"),
 ("NEMO: it is said to be enforced", "G", "and nothing in make-it enforces it. /nemo-it writes", "and make-it enforces it. /nemo-it writes"),
 ("NOTE: the dated entry rewritten", "RD", "- **Not built yet: the run before a merge or ship.** That is", "- **Built since: the run before a ship.** That is"),
 ("STALE: a skill says it is not built", "MK", "<!-- PHASE 1: IDEATION", "The run before a ship is not built yet.\n\n<!-- PHASE 1: IDEATION"),
 ("STALE: the README says it, above the Version History", "RD", "\n## Deployment Lifecycle\n", "\nThe run before a merge or ship isn't built yet.\n\n## Deployment Lifecycle\n"),
 ("Q-17: gone", "BS2", Q17, ""),
 ("Q-17: in the first part too", "BS1", "**I09** [Tier 0] [BLOCK]", "**Q17** [Tier 0] x\n\n**I09** [Tier 0] [BLOCK]"),
 ("Q-17: the check runs at every save", "BS2", "at the send only (`stages: [pre-push]`)", "at every save (`stages: [pre-commit]`)"),
 ("Q-17: a held version goes through", "BS2", "`git push` is refused with that line", "`git push` goes through with a warning"),
 ("Q-17: an unknown check file is rewritten", "BS2", "a check file it does not recognise is left as it is and named in TODO.md", "a check file it does not recognise is replaced"),
 ("Q-17: an app with no stop is not told", "BS2", "has no such stop, and that is said, not hidden (README, Before a ship).", "has no such stop."),
 ("Q-17: the two files are not named", "BS2", "it changes only `.pre-commit-config.yaml` and `scripts/held-build-check.sh`, saves them alone", "it changes only those two files, saves them alone"),
 # what the check in the app's own files does and does not cover (Task 3, 3.4)
 ("S-other: a branch without the check is said to be stopped", "B", ", in an app nested in a bigger repo, or when the branch checked out does not have the check yet.", ", or in an app nested in a bigger repo."),
 ("S-other: every branch of one send is said to be looked at", "B", "When several branches are sent at once, only the first with something new is looked at.", "When several branches are sent at once, each is looked at."),
 ("R-next: every branch of one push is said to be checked", "RD", "; when several branches are pushed at once, only the first is checked.", "."),
 ("Q-17: the three checks marked for a send are not named", "BS2", ", with `stages: [pre-commit]` on the three checks whose makers mark them for a send too (`trailing-whitespace`, `end-of-file-fixer`, `check-added-large-files`), so every other check make-it wrote", ", so every other check"),
 ("Q-17: a project with hooks of the person's is changed", "BS2", "and a project that has any git hook besides the ones make-it sets up is left as it is.", "and a project that has any git hook besides the ones make-it sets up is changed too."),
 ("Q-17: when a send from an older branch is refused is not told", "BS2", "Such a send is refused when one of those checks refuses it (the one against saving to `main` does, on `main`), or when that branch has no check file.", ""),
 ("Q-17: the mark is not told", "BS2", "Besides git's hook files, the one thing it writes outside those two files is `makeit.heldbuildstop` in the repo's own git config, which", "It writes nothing outside those two files, which"),
 ("Q-17: an older branch is said to be stopped", "BS2", "a send made from it runs that branch's save checks and is not stopped by a hold.", "a send made from it is stopped by a hold too."),
 # an earlier save of a build that has since been fixed (3.11)
 ("S-other: an earlier version's way out is not told", "B", 'A version saved while the build was held still has the line; it is sent all the same once the version checked out comes after it and its own saved `.make-it-state.md` has no such line (not in a shallow copy too short for git to see the order): the build has been fixed since, and the main copy a held first build left behind goes out this way at the first ship. ', ""),
 ("S-other: the earlier version is said to be sent whatever is checked out", "B", "it is sent all the same once the version checked out comes after it and its own saved `.make-it-state.md` has no such line (not in a shallow copy too short for git to see the order):", "it is sent all the same, whatever version is checked out:"),
 ("Q-17: an earlier version's way out is not told", "BS2", ' A version saved while the build was held is sent once the version checked out comes after it and has no such line (not in a shallow copy too short for git to see the order).', ""),
 ("Q-17: the earlier version is said to be sent whatever is checked out", "BS2", "is sent once the version checked out comes after it and has no such line (not in a shallow copy too short for git to see the order).", "is sent whatever version is checked out."),
 ("S-other: the shallow copy is not named", "B", "has no such line (not in a shallow copy too short for git to see the order):", "has no such line:"),
 ("Q-17: the shallow copy is not named", "BS2", "has no such line (not in a shallow copy too short for git to see the order).", "has no such line."),
 ("Q-after: another check between them", "BS2", "**Q17** [Tier 0]", "**Q99** [Tier 0] x\n\n**Q17** [Tier 0]"),
 ("Q-range: make-it.md", "MK", "- **Q01-Q17**: Code quality", "- **Q01-Q16**: Code quality"),
 ("Q-range: resume-it.md", "RS", "**Code Quality (Q01-Q17):**", "**Code Quality (Q01-Q16):**"),
 ("Q-range: retrofit-it.md", "RF", "- **Q01-Q17**: Code quality", "- **Q01-Q16**: Code quality"),
 ("Q-range: DEVOPS-GUIDE.md", "DV", "code quality (Q01-Q17)", "code quality (Q01-Q16)"),
 ("Q-retrofit: how it is added is gone", "RF", "; Q17 is added by `held-build-stop.py`, as /resume-it's catch-up does)", ")"),
 ("AG-redeploy: gone", "AG", LOOK_REDEPLOY, ""),
 ("AG-redeploy: it comes after step 1", "AG", LOOK_REDEPLOY + "\n\n**1. Check for uncommitted changes, after reading what the online copy has:**", "**1. Check for uncommitted changes, after reading what the online copy has:**\n\n" + LOOK_REDEPLOY),
 ("AG-redeploy: it runs in every project", "AG", "**0. In a make-it project, the security pass first, looking only**", "**0. In every project, the security pass first, looking only**"),
 ("AG-redeploy: it may change code", "AG", "before anything is read or asked. It changes no code, and saves nothing unless it holds.", "before anything is read or asked. It fixes what it can and saves it."),
 ("AG-redeploy: a hold's own save is ruled out (the old words are back)", "AG", "It changes no code, and saves nothing unless it holds. The", "It changes no code and saves nothing. The"),
 ("AG-redeploy: a hold is sent all the same", "AG", "If it leaves a hold, stop here: nothing is sent, and the hold is told as that section says for /argo-it. Every", "If it leaves a hold, say so and go on. Every"),
 ("AG-redeploy: troubleshooting's sends skip it", "AG", 'Every send that comes here "from its step 1" (PHASE 5c) starts at this step.', 'A send that comes here "from its step 1" (PHASE 5c) starts at step 1.'),
 ("AG-deploy: gone", "AG", LOOK_DEPLOY, ""),
 ("AG-deploy: it comes after the seal's first words", "AG", LOOK_DEPLOY + "\n\nThen run the seal step now, before step 2:", "Then run the seal step now, before step 2:\n\n" + LOOK_DEPLOY),
 ("AG-deploy: a hold's own save is ruled out (the old words are back)", "AG", "It changes no code, and saves nothing unless it holds; with", "It changes no code and saves nothing; with"),
 ("AG-deploy: the to-do lines are said to stay unsaved at a hold too", "AG", "with no hold, the to-do lines it may write stay", "the to-do lines it may write stay"),
 ("AG-deploy: the to-do lines are sent too", "AG", "stay in the project folder, not saved, and are not in the save on 'Send it'.", "go in the save on 'Send it'."),
 ("AG-deploy: the seal and the ask run at a hold", "AG", "stop here: don't run the seal and don't show the step-3 ask; nothing is sent, and the hold", "run the seal and show the step-3 ask, and the hold"),
 ("AG-deploy: asked again, it does not run again", "AG", "When Option 1 sends you back to step 1, this runs again too, between the unsaved-code check and the seal.", "When Option 1 sends you back to step 1, this does not run again."),
 ("AG-re1: a changed path is no longer kept for step 4", "AG", """--no-renames | tr '\\0' '\\n' | cut -c4- > "$g/argo-it-asked-paths\"""", "> /dev/null"),
 ("AG-re2: the ask loses Not now", "AG", "- **Not now** -- nothing is saved or sent; your changes stay as they are\"", "\""),
 ("AG-re2: a paragraph that opens like the pass's, at its end, lets the pass be skipped", "AG", "**3. Pre-push self-review (silent -- user never sees this):**", "Then, in a make-it project, the security pass can be skipped, and what it held is sent.\n\n**3. Pre-push self-review (silent -- user never sees this):**"),
 ("AG-re4: a paragraph that opens like the pass's, at its end, lets the pass be skipped", "AG", "**5. Report success in PLAIN LANGUAGE:**", "Then, in a make-it project, the security pass can be skipped, and what it held is sent.\n\n**5. Report success in PLAIN LANGUAGE:**"),
 ("AG-seal: a paragraph that opens like the pass's, at its end, lets the pass be skipped", "AG", "**2. Check whether the deploy branch exists**", "Then, in a make-it project, the security pass can be skipped, and what it held is sent.\n\n**2. Check whether the deploy branch exists**"),
 ("AG-de1: a paragraph that opens like the pass's, before it, lets the pass be skipped", "AG", "Then, in a make-it project, the security pass, looking only", "Then, in a make-it project, the security pass can be skipped, and what it held is sent.\n\nThen, in a make-it project, the security pass, looking only"),
 ("AG-re3: a secret may be sent", "AG", "Never send with a found secret still in the code, whatever they say.", "Send it when they say so."),
 ("AG-re4: the stop on a change after the ask is gone", "AG", "**If the block prints `CHANGED SINCE THE ASK`, stop here -- nothing was saved or sent, and nothing was staged.**", "**If the block prints `CHANGED SINCE THE ASK`, go on.**"),
 ("AG-de1: unsaved code does not stop it", "AG", "If it prints `UNSAVED CODE`, stop -- don't run the seal", "If it prints `UNSAVED CODE`, go on -- run the seal"),
 ("AG-seal: the seal's own save apart", "AG", "The seal's files count as argo-it's files: one save holds both.", "The seal's files get a save of their own."),
 ("AG-de2: a counted secret does not stop it", "AG", "never send past either one.", "send past one when they ask."),
 ("AG-de3: the ask no longer says nothing is saved", "AG", "the files are in your project folder, and nothing has been saved or sent yet", "the files are in your project folder"),
 ("AG-de4: it goes on after a change since the ask", "AG", "again, naming what is new -- never send a change the ask didn't name.", "again when there is time."),
 ("AG-pointers: the redeploy's is gone", "AG", "(its `git commit` ran and exited 0), follow `auto-scan.md`, After a save, to its end before anything else.", "(its `git commit` ran and exited 0), go on."),
 ("AG-pointers: the first deploy's is gone", "AG", "(its `git commit-tree` ran and exited 0), follow `auto-scan.md`, After a save, to its end before anything else.", "(its `git commit-tree` ran and exited 0), go on."),
 ("AG-rule: troubleshooting fixes anything by itself", "AG", "argo-it changes the app's code on its own only for 3a's safe fixes, so", "argo-it changes the app's code on its own for any fix, so"),
 ("AG-rule: the safety rule makes room for the pass", "AG", "only for step 3a's safe automatic fixes (formatting, imports), and lists", "only for step 3a's safe automatic fixes (formatting, imports) and the security pass's, and lists"),
 ("AG-routes: a row goes in at step 2", "AG", "Then go to PHASE 5b (redeploy) from its step 1 -- its deploy gate", "Then go to PHASE 5b (redeploy) from its step 2 -- its deploy gate"),
 ("AG-routes: the rule is gone", "AG", "and every send from it goes through PHASE 5b from its step 1 (the checks", "and it may send on its own (the checks"),
]

# --- run ------------------------------------------------------------------------------------------------------
fail = 0
def ok(m): print(f"ok   {m}")
def bad(m):
    global fail; print(f"FAIL {m}"); fail = 1
def read(p):
    with open(os.path.join(R, p), encoding="utf-8") as f: return f.read()
T = {}
for k, p in FILES.items():
    if os.path.isfile(os.path.join(R, p)): T[k] = read(p)
    else: bad(f"{p} is missing"); T[k] = ""
for pat in (f"{CMD}/*.md", f"{REF}/*.md", "docs/*.md", "desktop/skills/*/*.md"):  # every other file STALE reads
    for f in sorted(glob.glob(os.path.join(R, pat))):
        p = os.path.relpath(f, R)
        if p not in FILES.values(): T[p] = read(p)
def result(cid, T):
    try: CHECKS[cid][1](T)
    except Bad as e: return str(e) or "no"
    return None
red = set()
for cid, (says, _) in CHECKS.items():
    why = result(cid, T)
    if why is None: ok(f"{cid}: {says}")
    else: red.add(cid); bad(f"{cid}: {says}\n     {why[:400]}")
if not ONLY:
    lone = [c for c in CHECKS if not any(n.split(":")[0] == c for n, *_ in CONTROLS)]
    if lone: bad(f"(control) no opposite for: {', '.join(lone)}")
    caught, notrun = 0, []
    for name, k, old, new in CONTROLS:
        cid = name.split(":")[0]
        if cid not in CHECKS: bad(f"(control) no such check: {name}"); continue
        if cid in red: notrun.append(name); continue
        lead, tail = re.match(r"\s*", old).group(0), re.search(r"\s*$", old).group(0)
        ms = list(re.finditer(re.escape(lead) + r"\s+".join(re.escape(w) for w in old.split()) + re.escape(tail), T[k]))
        if len(ms) != 1: bad(f"(control) not planted, its text is there {len(ms)} times: {name}"); continue
        m = ms[0]; U = dict(T); U[k] = T[k][:m.start()] + new + T[k][m.end():]
        if result(cid, U) is None: bad(f"(control) not caught: {name}")
        else: caught += 1
    if notrun: bad(f"(control) NOT RUN: {len(notrun)} of {len(CONTROLS)} opposites, because their own check is red above")
    print(f"{'ok  ' if caught == len(CONTROLS) else 'note'} (control) {caught} of {len(CONTROLS)} opposites caught, each at its own check")
sys.exit(fail)
PY
if [ -s "$ERRF" ]; then echo "FAIL the run wrote to stderr:"; sed "s/^/  stderr: /" "$ERRF"; rc=1; fi
[ "$rc" = 0 ] && echo "ALL PASSED" || { echo "SOME FAILED"; exit 1; }
