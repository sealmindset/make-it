#!/usr/bin/env bash
# /issue-it is turned on for the project's repo by make-it (owner's decision, Rob, 2026-12-11).
# Contract these checks pin:
#   - ONE reference section holds the rule: git-operations.md, "## Watch the repo's issues (/issue-it)".
#   - Each place that sends a make-it project's work to GitHub points to it, and none copies the rule:
#     the exact number of live pointers (outside <!-- -->) per file is pinned, so a deleted or commented-out
#     one fails. Where a pointer sits (after the send, in the hand-off step) is only partly checked: a tripwire.
#   - Three check points run it (/resume-it start, the /make-it and /retrofit-it hand-off, a make-it push);
#     /wrap-it stays local-only and does not.
#   - The eight rules are each stated (a stable phrase per rule), in live text: among them /issue-it's own
#     warning passed on, the three answers of step 4's ask (a "no" is kept, a dismissed ask decides nothing).
#   - The state-file rewriters keep the "## Issue watch" record.
#   - make-it carries no copy of issue-it's files; both installers list it as installed on its own.
#   - /issue-it 0.14.0 (owner's decision, 2026-12-13, "Start full, and say so"): a new watch starts in full permission
#     and make-it says so and never changes a permission. Checked by b_checks, with a planted-fault control each:
#     no "merges nothing unless" in the section, CLAUDE.md or the README row; rule 6 holds /issue-it's full-permission
#     words and the restricted command; the section says make-it never changes a permission and runs no
#     `$I set`; rule 1 names `/make-it update`; CLAUDE.md and the README row name 0.14.0 (commit 16f460b),
#     `/make-it update`, full permission and the restricted command; CI runs the drift test once more against
#     /issue-it's main with ISSUE_IT_LATEST=1, beside the pinned fetch.
# A tripwire for the wording, not a proof of behavior.
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"; cd "$root"
fail=0
ok()  { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }
flat() { tr '\n' ' ' | tr -s ' '; }
live() { perl -0pe 's/<!--.*?-->//gs'; }   # drop HTML comments: text in them is never followed
GO=.claude/make-it/references/git-operations.md
HEAD="## Watch the repo's issues (/issue-it)"
NAME="Watch the repo's issues (/issue-it)"

[ "$(grep -cxF "$HEAD" "$GO")" = 1 ] && ok "git-operations.md has the one section" || bad "no single '$HEAD' in $GO"
SEC="$(live < "$GO" | awk -v h="$HEAD" '$0==h{on=1; next} on && /^## /{exit} on' | flat)"

# every pointer, counted per file in live text (resume-it: session start + after a scanner push; argo-it: both sends)
for fc in .claude/commands/resume-it.md:2 .claude/commands/argo-it.md:2 .claude/make-it/references/ship-it-guide.md:1 \
          .claude/commands/make-it.md:1 .claude/commands/retrofit-it.md:1 .claude/commands/wrap-it.md:0; do
  f="${fc%:*}"; want="${fc##*:}"
  got="$(live < "$f" | flat | grep -oF "\`git-operations.md\`, $NAME" | wc -l | tr -d ' ')"
  [ "$got" = "$want" ] && ok "$f has $want live pointer(s)" || bad "$f has $got live pointer(s), want $want"
done
live < .claude/commands/resume-it.md | flat | grep -qF "**After a push in this step reaches GitHub** (either way above), follow \`git-operations.md\`, $NAME, once." \
  && ok "resume-it runs it after a scanner fix is pushed" || bad "resume-it has no live pointer after the scanner push"

# where work is sent to GitHub, each points to the section
for f in .claude/commands/resume-it.md .claude/commands/argo-it.md .claude/make-it/references/ship-it-guide.md \
         .claude/commands/make-it.md .claude/commands/retrofit-it.md; do
  flat < "$f" | grep -qF "\`git-operations.md\`, $NAME" && ok "$f points to the section" || bad "$f does not point to the section"
done
[ "$(flat < .claude/commands/argo-it.md | grep -oF "\`git-operations.md\`, $NAME" | wc -l | tr -d ' ')" = 2 ] \
  && ok "argo-it points to it after both of its sends" || bad "argo-it should point to it after each of its two sends"
# the check points inside make-it, where /ship-it's saves are caught
grep -qF "**Then, unless it stopped,** follow \`git-operations.md\`, $NAME" .claude/commands/resume-it.md \
  && awk '/Check for hostile code first/{h=NR} /Then, unless it stopped/{p=NR} END{exit !(h && p>h)}' .claude/commands/resume-it.md \
  && ok "resume-it runs it at session start, after the hostile-code check" || bad "resume-it session-start pointer missing or before the hostile-code check"
# /wrap-it stays local-only (owner's decision, 2026-12-11): it is not a check point
[ "$(grep -ciE "issue-it|Watch the repo's issues" .claude/commands/wrap-it.md)" = 0 ] \
  && ok "wrap-it does not run the watch" || bad "wrap-it names the watch; it stays local-only"
for f in .claude/commands/make-it.md .claude/commands/retrofit-it.md; do
  awk '/<step name="ship-handoff">/{on=1} on && /<\/step>/{exit} on' "$f" | grep -qF "$NAME" \
    && ok "$f runs it at its final hand-off" || bad "$f has no pointer in its hand-off step"
done
# no copy of the rule anywhere else
copies="$(git grep -lF 'issue-it-support/scripts/issue.py' -- .claude | grep -vxF "$GO")"
[ -z "$copies" ] && ok "only the section names the script" || bad "the rule is copied into: $copies"

# the eight rules
rule() { printf '%s' "$SEC" | grep -qF -- "$2" && ok "rule $1 is stated" || bad "rule $1 is missing: $2"; }
rule 0 'the project has a GitHub remote and that repo exists on GitHub (`gh repo view [owner/repo]` answers) and at least one commit of this project is there'
rule 0 'do nothing and record nothing, so the next check tries again'
rule 1 'Only when `$I` exists'
rule 1 'never say it again for this project. Never install it for them.'
rule 2 'Once per project.'
rule 2 'is not added back on the next save'
rule 0 '(at least one branch is on the remote: `git ls-remote --exit-code --heads origin` lists one)'
rule 2 'a `turned on by make-it` line, a `could not turn on` line or a `not turned on: you said no` line, do nothing'
rule 3 'Already watched:** when `python3 $I repos` lists'
rule 3 'write the line and say nothing'
rule 4 'answers: **Listen to me only** (recommended), **Listen to the owners too** and **Don'"'"'t watch this repo**.'
rule 4 'in the sentence it prints: "These people will be able to set an agent to work on this computer by opening an issue."'
rule 4 '`--no-trust-owner` or `--trust-owner`'
rule 4 'A dismissed ask watches nothing'
rule 4 'A dismissed ask watches nothing and writes nothing, so it is asked again next time.'
rule 4 '**Don'"'"'t watch this repo** watches nothing, writes `- /issue-it not turned on: you said no -- [YYYY-MM-DD]` under `## Issue watch`, says in one line that `/issue-it watch [owner/repo]` by hand still works'
rule 4 'Whenever `watch` runs, pass on the line it prints about the repo'"'"'s own files steering the agent'
rule 4 '"This repo'"'"'s own files (its CLAUDE.md and settings on the main branch) steer the agent. Watch only a repo whose main branch you trust."), word for word, before the words of 6.'
rule 4 'opening an issue." A new watch starts in full permission, so an agent they set to work has no limits on this computer.'
rule 4 '`watch` ends with a line that names the permission (`permission: full` for a new watch). make-it never changes it: no `set ... permission` is ever run from here.'
rule 'not-a-start' 'Turning the watch on here is make-it'"'"'s own step, not starting /issue-it: working an issue, or any other /issue-it command, still waits for the person to ask'
rule 'edge' 'ran `/issue-it unwatch` before make-it ever wrote its record here is watched once more at the next check point'
rule 5 'python3 $I schedule status'
rule 5 'python3 $I schedule on'
rule 6 '6. **Say this, plainly:** "From now on, on [owner/repo], a new issue from you (or anyone you add), or a new comment from one of you on an issue or pull request one of you opened, is picked up and worked by a session on this computer, up to an open pull request. The repo starts in full permission: every trusted person, and anyone whose words they paste, can run anything on this computer with your GitHub sign-in, and a document change someone asked for can merge with no person reading it, from the first issue. `/issue-it set [owner/repo] permission restricted` makes every change wait for you at an open pull request. `/issue-it unwatch [owner/repo]` or `/issue-it off` stops it."'
rule 'merge' 'A newly watched repo starts in full permission, and make-it leaves it there and never changes a repo'"'"'s permission (the owner'"'"'s decision, 2026-12-13). /issue-it'"'"'s own words for full (`permissions.md`): "A session there has no walls: every trusted person, and anyone whose words they paste, can run anything on this computer with your GitHub sign-in." and "With `merge_low_risk` on, the background check also merges low-risk pull requests on this repo with no person reading them." (the rules: /issue-it'"'"'s `low-risk.md`; it is on for a new watch). `/issue-it set [owner/repo] permission restricted` leaves full: then nothing merges and every change waits for a person at an open pull request.'
rule 1 '"/issue-it can watch this repo'"'"'s issues and work each one up to a pull request (a newly watched repo starts in full permission, with no limits on what a session can do on this computer); `/make-it update` installs it and keeps it up to date (by hand: `curl -fsSL https://raw.githubusercontent.com/sealmindset/issue-it/main/install.sh | bash`; Windows: its `install.ps1`), then restart Claude Code."'
rule 1 'never say it again for this project. Never install it for them. A save never installs it; `/make-it update` and make-it'"'"'s installers do (`make-it.md`, update-interceptor).'
rule 7 'A failure never blocks the save,'
rule 7 'The third failed try replaces that line with'
rule 7 '`- /issue-it could not turn on: [the reason, in plain words] -- [YYYY-MM-DD]`'
rule 7 '`/issue-it watch [owner/repo]` by hand still works, and it is not tried again'
rule 'no-state' 'A project with no `.make-it-state.md` is skipped'
rule 8 'Never during a hostile-code stop'
rule 8 'never for a repo the project does not own a remote for'
rule 'moments' 'right after the project'"'"'s repo is first created on GitHub'
rule 'moments' 'right after a save reaches GitHub'
rule 'points' '/resume-it at session start and the final hand-off of /make-it and /retrofit-it, as well as right after any push make-it itself makes'
printf '%s' "$SEC" | grep -qi 'wrap-it' && bad "the section names /wrap-it as a check point" || ok "the section does not name /wrap-it"

# the record survives a rewrite of the state file
for f in .claude/commands/resume-it.md .claude/commands/wrap-it.md .claude/commands/retrofit-it.md; do
  live < "$f" | grep -qF '[## Issue watch -- if the file has this section now, keep it exactly as it is]' \
    && ok "$f keeps the Issue watch record" || bad "$f would drop the Issue watch record"
done

# make-it carries no copy of issue-it
shipped="$(git ls-files | grep -E '(^|/)issue-it(\.md|-support/|/)|(^|/)issue\.py$|(^|/)lessons\.py$|low-risk\.md$')"
[ -z "$shipped" ] && ok "make-it ships none of issue-it's files" || bad "issue-it files shipped: $shipped"
[ "$(grep -c 'issue-it' CONTENT_MANIFEST)" = 0 ] && ok "the content manifest lists none of them" || bad "CONTENT_MANIFEST lists issue-it"

# the installers list it as installed on its own, with its repo address
grep -qF 'issue-it)    desc="Installed on its own (github.com/sealmindset/issue-it)"' install.sh \
  && ok "install.sh lists /issue-it" || bad "install.sh does not list /issue-it"
grep -qF '"issue-it"    { "Installed on its own (github.com/sealmindset/issue-it)" }' install.ps1 \
  && ok "install.ps1 lists /issue-it" || bad "install.ps1 does not list /issue-it"

# README row and CLAUDE.md section
grep -qE '^\| `/issue-it` \|.*github\.com/sealmindset/issue-it' README.md && ok "README has a /issue-it row" || bad "no README row"
grep -qxF '## /issue-it' CLAUDE.md && ok "CLAUDE.md has a /issue-it section" || bad "no CLAUDE.md section"

# --- /issue-it 0.14.0: a new watch starts in full permission, and make-it says so (E12-S17) -----------------------
# b_checks DIR: the facts below, read from DIR's git-operations.md, CLAUDE.md, README.md and contract-tests.yml
CI=.github/workflows/contract-tests.yml
has() { printf '%s' "$1" | grep -cF -- "$2" > /dev/null; }   # reads all of its input (no -q)
b_checks() {
  local d="$1" sec cl rd r1 r6
  sec="$(live < "$d/$GO" | awk -v h="$HEAD" '$0==h{on=1; next} on && /^## /{exit} on' | flat)"
  cl="$(awk '$0=="## /issue-it"{on=1; next} on && /^## /{exit} on' "$d/CLAUDE.md" | flat)"
  rd="$(grep -E '^\| `/issue-it` \|' "$d/README.md")"
  r1="$(printf '%s' "$sec" | perl -ne 'print $1 if /(1\. \*\*Only when .*?) 2\. \*\*/')"
  r6="$(printf '%s' "$sec" | perl -ne 'print $1 if /(6\. \*\*.*?) 7\. \*\*/')"
  for p in "git-operations.md's section:$sec" "CLAUDE.md's section:$cl" "the README row:$rd"; do
    [ "$(printf '%s' "${p#*:}" | grep -ciF 'merges nothing unless')" = 0 ] \
      && ok "${p%%:*} no longer says it merges nothing unless" || bad "${p%%:*} still says it merges nothing unless"
  done
  for w in 'every trusted person, and anyone whose words they paste, can run anything on this computer with your GitHub sign-in' \
           'a document change someone asked for can merge with no person reading it, from the first issue' \
           '`/issue-it set [owner/repo] permission restricted`'; do
    has "$r6" "$w" && ok "rule 6 says: $w" || bad "rule 6 does not say: $w"
  done
  for w in "make-it leaves it there and never changes a repo's permission" 'make-it never changes it: no `set ... permission` is ever run from here.'; do
    has "$sec" "$w" && ok "the section says: $w" || bad "the section does not say: $w"
  done
  [ "$(printf '%s' "$sec" | grep -cE '(\$I|issue\.py) set\b')" = 0 ] \
    && ok "no step runs \`\$I set\`" || bad "a step runs \`\$I set\`: make-it never changes a permission"
  has "$r1" '`/make-it update` installs it and keeps it up to date' && ok "rule 1 names /make-it update" || bad "rule 1 does not name /make-it update"
  for p in "CLAUDE.md's section:$cl" "the README row:$rd"; do
    for w in 'matched to /issue-it 0.14.0 (commit `16f460b`' '`/make-it update`' 'full permission' 'permission restricted`'; do
      has "${p#*:}" "$w" && ok "${p%%:*} says: $w" || bad "${p%%:*} does not say: $w"
    done
  done
  has "$cl" 'Not installed: one line says how to get it, once per project; a save never installs it.' && ! has "$cl" 'make-it never installs it' \
    && ok "CLAUDE.md: a save never installs it" || bad "CLAUDE.md does not say 'Not installed: one line says how to get it, once per project; a save never installs it.' (or still says make-it never installs it)"
  python3 -I - "$d/$CI" <<'PYCI'
import re, sys
text = open(sys.argv[1], encoding="utf-8").read()
def ok(m): print(f"ok   {m}")
def bad(m): print(f"FAIL {m}")
steps = re.split(r"\n(?=\s*- (?:name|uses):)", text)
name = lambda s: (re.match(r"\s*- name:\s*(.*)", s) or [None, ""])[1]
pinned = [s for s in steps if name(s) == "Fetch /issue-it at the commit make-it's wiring was matched to"]
if pinned and 'fetch -q --depth 1 https://github.com/sealmindset/issue-it.git "$sha"' in pinned[0] and 'ISSUE_IT_SRC=$dir" >> "$GITHUB_ENV"' in pinned[0]:
    ok("CI still fetches /issue-it at the recorded commit for every test")
else: bad("CI no longer fetches /issue-it at the recorded commit (the step 'Fetch /issue-it at the commit make-it's wiring was matched to')")
code = lambda s: "\n".join(l for l in s.splitlines() if not l.lstrip().startswith("#"))   # a comment runs nothing
latest = [code(s) for s in steps if "test-issue-it-drift.sh" in code(s) and re.search(r"ISSUE_IT_LATEST(=|:\s*[\"']?)1\b", code(s))]
if not latest: bad("CI has no step that runs test-issue-it-drift.sh with ISSUE_IT_LATEST=1 (against /issue-it's main)")
else:
    s = latest[0]
    checks = {"fetches /issue-it's main": re.search(r"sealmindset/issue-it(\.git)?\S*\s+main\b|--branch[ =]main\b", s),
              "points ISSUE_IT_SRC at it for this run only": re.search(r"ISSUE_IT_SRC[=:]", s) and "GITHUB_ENV" not in s,
              "into a folder of its own": not re.search(r"(\$RUNNER_TEMP|runner\.temp \}\})/issue-it(?![\w.-])", s),
              "is named for /issue-it's main": re.search(r"issue-it", name(s)) and re.search(r"\bmain\b", name(s))}
    for k, v in checks.items():
        if v: ok(f"CI's latest step {k}")
        else: bad(f"CI's latest step does not: {k}")
coms = " ".join(re.sub(r"^\s*#\s?", "", l) for l in text.splitlines() if l.lstrip().startswith("#"))
coms = re.sub(r"\s+", " ", coms)
if "nothing in it is run, only read" in coms: bad("CI's comment still says nothing fetched from /issue-it is run")
else: ok("CI's comment no longer says nothing fetched from /issue-it is run")
if "throwaway home" in coms: ok("CI's comment says its installer runs against a throwaway home")
else: bad("CI's comment does not say /issue-it's installer runs against a throwaway home folder")
PYCI
}
out="$(b_checks .)"; printf '%s\n' "$out"
[ "$(printf '%s\n' "$out" | grep -c '^FAIL')" = 0 ] || fail=1

# --- each fact above fails on a planted fault, in a copy of the four files -----------------------------------------
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
b_copy() { rm -rf "$T/m"; mkdir -p "$T/m/${GO%/*}" "$T/m/${CI%/*}"; cp "$GO" "$T/m/$GO"; cp "$CI" "$T/m/$CI"; cp CLAUDE.md README.md "$T/m/"; }
# wsub OLD NEW FILE: replace every OLD (its spaces match any line break) with NEW
wsub() { OLD="$1" NEW="$2" perl -0pi -e 'my $p = join("\\s+", map { quotemeta } split(/ /, $ENV{OLD})); s/$p/$ENV{NEW}/g' "$3"; }
b_control() {  # b_control NAME WANT: b_checks on the planted copy prints "FAIL WANT..."
  local o; o="$(b_checks "$T/m")"
  [ "$(printf '%s\n' "$o" | grep -cF -- "FAIL $2")" -gt 0 ] && ok "caught: $1" || bad "not caught: $1 (wanted a line: FAIL $2)"
}
b_copy; o="$(b_checks "$T/m")"
if [ "$(printf '%s\n' "$o" | grep -c '^FAIL')" != 0 ]; then
  bad "the unplanted copies fail the checks above, so the planted-fault controls can't be run"
else
  ok "the unplanted copies pass"
  G="$T/m/$GO"
  b_copy; HEAD="$HEAD" perl -0pi -e 's/^(\Q$ENV{HEAD}\E\n)/$1It merges nothing unless you say so.\n/m' "$G"
  b_control "the section says it merges nothing unless" "git-operations.md's section still says it merges nothing unless"
  b_copy; perl -0pi -e 's/^(## \/issue-it\n)/$1It merges nothing unless you say so.\n/m' "$T/m/CLAUDE.md"
  b_control "CLAUDE.md says it merges nothing unless" "CLAUDE.md's section still says it merges nothing unless"
  b_copy; perl -0pi -e 's/^(\| `\/issue-it` \| )/$1It merges nothing unless you say so. /m' "$T/m/README.md"
  b_control "the README row says it merges nothing unless" "the README row still says it merges nothing unless"
  b_copy; wsub 'anyone whose words they paste, can run anything on this computer with your GitHub sign-in, and a document' 'anyone they trust, and a document' "$G"
  b_control "rule 6 drops /issue-it's full-permission words" "rule 6 does not say: every trusted person"
  b_copy; wsub 'can merge with no person reading it, from the first issue' 'can merge once it is reviewed' "$G"
  b_control "rule 6 drops that a document change merges unread" "rule 6 does not say: a document change"
  b_copy; wsub '`/issue-it set [owner/repo] permission restricted` makes every change wait' 'Asking makes every change wait' "$G"
  b_control "rule 6 drops the restricted command" 'rule 6 does not say: `/issue-it set [owner/repo] permission restricted`'
  b_copy; wsub "make-it leaves it there and never changes a repo's permission" 'make-it leaves it there' "$G"
  b_control "the opening drops that make-it never changes a permission" "the section does not say: make-it leaves it there and never"
  b_copy; wsub 'make-it never changes it: no `set ... permission` is ever run from here.' 'make-it may change it.' "$G"
  b_control "rule 4 drops that no set ... permission is run" 'the section does not say: make-it never changes it'
  b_copy; wsub 'if it prints `off`, run' 'run `python3 $I set [owner/repo] permission restricted`; if it prints `off`, run' "$G"
  b_control "a step runs \$I set ... permission" 'a step runs `$I set`'
  b_copy; wsub 'if it prints `off`, run' 'run `python3 ~/.claude/issue-it-support/scripts/issue.py set [owner/repo] permission restricted`; if it prints `off`, run' "$G"
  b_control "a step runs issue.py set ... permission by its path" 'a step runs `$I set`'
  b_copy; wsub '`/make-it update` installs it and keeps it up to date' 'its installer installs it' "$G"
  b_control "rule 1 drops /make-it update" "rule 1 does not name /make-it update"
  for f in CLAUDE.md README.md; do
    [ "$f" = CLAUDE.md ] && who="CLAUDE.md's section" || who="the README row"
    b_copy; wsub 'matched to /issue-it 0.14.0 (commit `16f460b`' 'matched to /issue-it 0.7.0 (commit `15cafc8`' "$T/m/$f"
    b_control "$f names 0.7.0 (commit 15cafc8)" "$who does not say: matched to /issue-it 0.14.0"
    b_copy; wsub '`/make-it update`' '`make-it`' "$T/m/$f"
    b_control "$f drops /make-it update" "$who does not say: \`/make-it update\`"
    b_copy; wsub 'full permission' 'full access' "$T/m/$f"
    b_control "$f drops full permission" "$who does not say: full permission"
    b_copy; wsub 'permission restricted`' 'permission locked`' "$T/m/$f"
    b_control "$f drops the restricted command" "$who does not say: permission restricted"
  done
  b_copy; wsub 'Not installed: one line says how to get it, once per project; a save never installs it.' 'Not installed: one line says how to install it, once per project, and make-it never installs it.' "$T/m/CLAUDE.md"
  b_control "CLAUDE.md keeps the old not-installed sentence" "CLAUDE.md does not say 'Not installed"
  C="$T/m/$CI"
  b_copy; perl -0pi -e 's/ISSUE_IT_LATEST/ISSUE_IT_NEWEST/g' "$C"
  b_control "CI runs no latest step" "CI has no step that runs test-issue-it-drift.sh with ISSUE_IT_LATEST=1"
  b_copy; perl -0pi -e 's/(sealmindset\/issue-it(?:\.git)?\S*\s+)main\b/$1"\$sha"/g; s/--branch([ =])main\b/--branch$1"\$sha"/g' "$C"
  b_control "CI's latest step fetches the recorded commit, not main" "CI's latest step does not: fetches /issue-it's main"
  b_copy; perl -0pi -e 's/^([ \t]*)([^\n]*ISSUE_IT_LATEST[^\n]*\n)/$1$2$1echo "ISSUE_IT_SRC=\$dir" >> "\$GITHUB_ENV"\n/m' "$C"
  b_control "CI's latest step points every later test at main" "CI's latest step does not: points ISSUE_IT_SRC at it for this run only"
  # in the latest step only: its folder made the pinned step's, or its name made one without "main"
  ci_plant() { python3 -I - "$1" "$C" <<'PLANT'
import re, sys
what, p = sys.argv[1:3]; t = open(p, encoding="utf-8").read()
steps = re.split(r"(\n(?=\s*- (?:name|uses):))", t)
i = next(i for i, s in enumerate(steps) if "ISSUE_IT_LATEST" in s and "test-issue-it-drift.sh" in s)
if what == "folder": steps[i] = re.sub(r"(\$RUNNER_TEMP|runner\.temp \}\})/[\w.-]+", r"\1/issue-it", steps[i])
else: steps[i] = re.sub(r"(- name:)[^\n]*", r"\1 Check the names again", steps[i], count=1)
open(p, "w", encoding="utf-8").write("".join(steps))
PLANT
  }
  b_copy; ci_plant folder
  b_control "CI's latest step fetches into the pinned step's folder" "CI's latest step does not: into a folder of its own"
  b_copy; ci_plant name
  b_control "CI's latest step is not named for /issue-it's main" "CI's latest step does not: is named for /issue-it's main"
  b_copy; perl -0pi -e 's/^(\s*- name: )Fetch \/issue-it at the commit make-it\x27s wiring was matched to$/$1Fetch it/m' "$C"
  b_control "CI drops the pinned fetch" "CI no longer fetches /issue-it at the recorded commit"
  b_copy; perl -0pi -e 's/\A/# nothing in it is\n# run, only read.\n/' "$C"
  b_control "CI's comment still says nothing fetched is run" "CI's comment still says nothing fetched from /issue-it is run"
  b_copy; perl -0pi -e 's/throwaway home/temporary home/g' "$C"
  b_control "CI's comment drops the throwaway home" "CI's comment does not say /issue-it's installer runs against a throwaway home"
fi
exit $fail
