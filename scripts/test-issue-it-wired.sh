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
#     `$I set`; rule 1 names `/make-it update`; CLAUDE.md and the README row name 0.15.0 (commit ebfe80f; 0.14.0 before fix round 1),
#     `/make-it update`, full permission and the restricted command; CI runs the drift test once more against
#     /issue-it's main with ISSUE_IT_LATEST=1, beside the pinned fetch.
#   - Fix round 1 (E12-S17): the warning is whole and said on every path. Also in b_checks, a control each: rule 6 in
#     three parts, the full-permission words (each part) said when watch's `watching` line says `permission: full`, the
#     closing words (secrets in the repo's own checks, the stop commands) said whatever the permission; rule 3 says
#     both when `repos` shows full and nothing otherwise; rule 4's ask says both sentences itself, and the person
#     types the restricted command themselves; rule 1's new words and "neither do you"; make-it.md's update step
#     says /issue-it is turned on by itself, only when it says `installed`; CLAUDE.md and the README row as the fix
#     brief words them, both keeping "no limits on this computer"; CI's latest step comes after "Run every
#     scripts/test-*.sh". 0.15.0 (fix brief section 7): the permission line is the one that starts with `watching`, not the
#     last; rule 4 passes on a failed subscribe; the closing words end with the email subscription and how to stop it;
#     make-it.md also says what is new, only on `updated`. A planted fault that changes none of the copies says
#     "control not planted" and fails.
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
rule 1 'never say it again for this project. A save never installs it, and neither do you'
rule 2 'Once per project.'
rule 2 'is not added back on the next save'
rule 0 '(at least one branch is on the remote: `git ls-remote --exit-code --heads origin` lists one)'
rule 2 'a `turned on by make-it` line, a `could not turn on` line or a `not turned on: you said no` line, do nothing'
rule 3 'Already watched:** when `python3 $I repos` lists'
rule 4 'answers: **Listen to me only** (recommended), **Listen to the owners too** and **Don'"'"'t watch this repo**.'
rule 4 'the sentence `watch` prints, "These people will be able to set an agent to work on this computer by opening an issue."'
rule 4 '`--no-trust-owner` or `--trust-owner`'
rule 4 'A dismissed ask watches nothing'
rule 4 'A dismissed ask watches nothing and writes nothing, so it is asked again next time.'
rule 4 '**Don'"'"'t watch this repo** watches nothing, writes `- /issue-it not turned on: you said no -- [YYYY-MM-DD]` under `## Issue watch`, says in one line that `/issue-it watch [owner/repo]` by hand still works'
rule 4 'Whenever `watch` runs, pass on the line it prints about the repo'"'"'s own files steering the agent'
rule 4 '"This repo'"'"'s own files (its CLAUDE.md and settings on the main branch) steer the agent. Watch only a repo whose main branch you trust."), word for word, before the words of 6.'
rule 4 '"A new watch on [owner/repo] starts in full permission, so an agent they set to work has no limits on this computer."'
rule 4 '`watch` prints a line that starts with `watching` and names the permission (`permission: full` for a new watch). make-it never changes it: no `set ... permission` is ever run from here.'
rule 'not-a-start' 'Turning the watch on here is make-it'"'"'s own step, not starting /issue-it: working an issue, or any other /issue-it command, still waits for the person to ask'
rule 'edge' 'ran `/issue-it unwatch` before make-it ever wrote its record here is watched once more at the next check point'
rule 5 'python3 $I schedule status'
rule 5 'python3 $I schedule on'
rule 6 '6. **Say this, plainly, in three parts.** First: "From now on, on [owner/repo], a new issue from you (or anyone you add), or a new comment from one of you on an issue or pull request one of you opened, is picked up and worked by a session on this computer, up to an open pull request."'
rule 'merge' 'A newly watched repo starts in full permission, and make-it leaves it there and never changes a repo'"'"'s permission (the owner'"'"'s decision, 2026-12-13).'
rule 'merge' '/issue-it'"'"'s own words for full (`permissions.md`): "A newly watched repo starts in full permission.", "A session there has no walls:'
rule 'merge' '/issue-it'"'"'s own words on the repo'"'"'s checks (`README.md`): "But a branch it publishes does run the workflows'
rule 'merge' '`/issue-it set [owner/repo] permission restricted` leaves full: then nothing merges and every change waits for a person at an open pull request.'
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
before() { A="$2" B="$3" perl -0ne 'my $a = index($_, $ENV{A}); exit !($a >= 0 && index($_, $ENV{B}, $a + length $ENV{A}) >= 0)' <<< "$1"; }   # before TEXT A B: B after A
MK=.claude/commands/make-it.md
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
           'can also merge with no person reading it, from the first issue' \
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
    for w in 'matched to /issue-it 0.15.0 (commit `ebfe80f`' '`/make-it update`' 'full permission' 'permission restricted`'; do
      has "${p#*:}" "$w" && ok "${p%%:*} says: $w" || bad "${p%%:*} does not say: $w"
    done
  done
  has "$cl" 'Not installed: it says once per project how to get it, and that once it is installed make-it turns it on by itself; a save never installs it.' && ! has "$cl" 'make-it never installs it' \
    && ok "CLAUDE.md: a save never installs it" || bad "CLAUDE.md does not say 'Not installed: it says once per project how to get it, and that once it is installed make-it turns it on by itself; a save never installs it.' (or still says make-it never installs it)"
  # fix round 1: the warning is whole and said on every path
  r3="$(printf '%s' "$sec" | perl -ne 'print $1 if /(3\. \*\*Already watched.*?) 4\. \*\*/')"
  r4="$(printf '%s' "$sec" | perl -ne 'print $1 if /(4\. \*\*Watch it.*?) 5\. \*\*/')"
  ask="$(printf '%s' "$r4" | perl -ne 'print $1 if /(ask ONE select.*?)answers: \*\*Listen to me only\*\*/')"
  mk="$(live < "$d/$MK" | flat)"
  for w in 'say once: "/issue-it isn'"'"'t installed.' 'Once it is installed, make-it turns it on for this repo by itself, at the next session start or save' \
           'in full permission, with no limits on what that session can do here."' \
           'A save never installs it, and neither do you: a person who wants it runs `/make-it update`'; do
    has "$r1" "$w" && ok "rule 1 says: $w" || bad "rule 1 does not say: $w"
  done
  for w in 'your settings, hooks, installed skills and connectors' 'nothing locks such a session in' 'push or merge on GitHub as you' \
           'only its written rules tell it not to' 'with any secrets those checks use, before you read it' \
           'keep them behind a GitHub environment that needs your approval' 'subscribes your GitHub account' \
           'to stop the emails, unwatch the repo on GitHub too' '`/issue-it unwatch [owner/repo]` or `/issue-it off` stops the watch'; do
    has "$r6" "$w" && ok "rule 6 says: $w" || bad "rule 6 does not say: $w"
  done
  local cond='Then, when the line `watch` printed that starts with `watching` says `permission: full` (it does for a new watch), **the full-permission words**, all of them:'
  local other='When that line names another permission, say instead, in one line, which permission [owner/repo] is in.'
  local last='Last, always, **the closing words**: "In either permission,'
  has "$r6" "$cond" && before "$r6" "$cond" 'nothing locks such a session in' && before "$r6" 'nothing locks such a session in' "$other" \
    && ok "rule 6 says the full-permission words when watch's last line says permission: full" \
    || bad "rule 6 does not say the full-permission words under: $cond"
  has "$r6" "$last" && before "$r6" "$other" "$last" && before "$r6" "$last" 'with any secrets those checks use' \
    && before "$r6" "$last" 'subscribes your GitHub account' && before "$r6" "$last" 'to stop the emails, unwatch the repo on GitHub too' \
    && ok "rule 6 says the closing words whatever the permission, last" \
    || bad "rule 6 does not say the closing words last, whatever the permission: $last"
  for w in 'write the line. Read that repo'"'"'s `permission` in what `repos` printed.' \
           'When it is `full`, say "/issue-it is already watching [owner/repo]." and then the full-permission words and the closing words of 6, all of them.' \
           'When it is not, say nothing.'; do
    has "$r3" "$w" && ok "rule 3 says: $w" || bad "rule 3 does not say: $w"
  done
  ! has "$r3" 'write the line and say nothing' && ok "rule 3 is no longer always silent" || bad "rule 3 still says: write the line and say nothing"
  for w in 'The ask itself names the owners it printed and says both of these' \
           '"These people will be able to set an agent to work on this computer by opening an issue."' \
           '"A new watch on [owner/repo] starts in full permission, so an agent they set to work has no limits on this computer."'; do
    has "$ask" "$w" && ok "rule 4's ask says: $w" || bad "rule 4's ask does not say: $w"
  done
  has "$r4" 'When `watch` also prints a line that says it could not subscribe this GitHub sign-in, pass that on in one plain line: news from the repo is then picked up more slowly, and /issue-it tries again in a day.' \
    && ok "rule 4 passes on a failed subscribe" || bad "rule 4 does not say: When \`watch\` also prints a line that says it could not subscribe this GitHub sign-in, pass that on"
  has "$r4" 'A person who wants a repo restricted types `/issue-it set [owner/repo] permission restricted` themselves.' \
    && ok "rule 4: the person types the restricted command themselves" || bad "rule 4 does not say the person types \`/issue-it set [owner/repo] permission restricted\` themselves"
  local mk1='When it says `installed`, also say: "In a make-it project whose repo is on GitHub, make-it turns /issue-it on for that repo by itself at the next session start or save, in full permission'
  has "$mk" "$mk1" && [ "$(printf '%s' "$mk" | grep -oF 'make-it turns /issue-it on for that repo by itself' | wc -l | tr -d ' ')" = 1 ] \
    && ok "make-it.md says /issue-it is turned on by itself, only when it says installed" || bad "make-it.md does not say, only when it says installed: $mk1"
  local mk2='When it says `updated`, also say what is new: read `~/.claude/issue-it-support/CHANGELOG.md` and give, in two or three plain lines, what the entries above the version it had change on this computer and on GitHub.'
  has "$mk" "$mk2" && [ "$(printf '%s' "$mk" | grep -oF 'also say what is new: read `~/.claude/issue-it-support/CHANGELOG.md`' | wc -l | tr -d ' ')" = 1 ] \
    && ok "make-it.md says what is new, only when it says updated" || bad "make-it.md does not say, only when it says updated: $mk2"
  has "$mk" "$mk2 If that file is not there, say so in one line." && ok "make-it.md says what to do when the changelog is not there" \
    || bad "make-it.md does not say: If that file is not there, say so in one line."
  has "$mk" '`/issue-it unwatch <owner/repo>` turns it off again, and it stays off."' \
    && ok "make-it.md says how to turn it off again" || bad "make-it.md does not say: \`/issue-it unwatch <owner/repo>\` turns it off again, and it stays off."
  for w in 'and gives /issue-it'"'"'s full-permission warning with the one command that restricts the repo, and its warning that the repo'"'"'s own checks run a session'"'"'s code with their secrets' \
           'or when what a new watch starts with has changed there, and CI also checks both against /issue-it'"'"'s main' \
           'It cannot see a new side effect of a command make-it runs: that still takes a person reading /issue-it'"'"'s changelog.'; do
    has "$cl" "$w" && ok "CLAUDE.md's section says: $w" || bad "CLAUDE.md's section does not say: $w"
  done
  has "$rd" 'and tells you so, with /issue-it'"'"'s full-permission warning;' && ok "the README row says: and tells you so, with the full-permission warning" \
    || bad "the README row does not say: and tells you so, with /issue-it's full-permission warning;"
  for p in "CLAUDE.md's section:$cl" "the README row:$rd"; do
    ! has "${p#*:}" 'in one line' && ok "${p%%:*} no longer says it tells the person in one line" || bad "${p%%:*} still says it tells the person in one line"
    has "${p#*:}" 'no limits on this computer' && ok "${p%%:*} says: no limits on this computer" || bad "${p%%:*} does not say: no limits on this computer"
  done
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
li = [i for i, s in enumerate(steps) if "test-issue-it-drift.sh" in code(s) and re.search(r"ISSUE_IT_LATEST(=|:\s*[\"']?)1\b", code(s))]
ri = [i for i, s in enumerate(steps) if name(s) == "Run every scripts/test-*.sh"]
if li and ri and min(li) > max(ri): ok("CI's latest step comes after the step that runs every scripts/test-*.sh")
else: bad("CI's latest step does not come after the step 'Run every scripts/test-*.sh'")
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
b_copy() { rm -rf "$T/m"; mkdir -p "$T/m/${GO%/*}" "$T/m/${CI%/*}" "$T/m/${MK%/*}"; cp "$GO" "$T/m/$GO"; cp "$CI" "$T/m/$CI"; cp "$MK" "$T/m/$MK"; cp CLAUDE.md README.md "$T/m/"; }
# wsub OLD NEW FILE: replace every OLD (its spaces match any line break) with NEW; an OLD not found says "control not planted"
wsub() { local b; b="$(cksum < "$3")"; OLD="$1" NEW="$2" perl -0pi -e 'my $p = join("\\s+", map { quotemeta } split(/ /, $ENV{OLD})); s/$p/$ENV{NEW}/g' "$3"
         [ "$(cksum < "$3")" != "$b" ] || bad "control not planted: '$1' is not in ${3#"$T"/m/}"; }
b_control() {  # b_control NAME WANT: b_checks on the planted copy prints "FAIL WANT..."
  local o f same=1
  for f in "$GO" "$CI" "$MK" CLAUDE.md README.md; do cmp -s "$f" "$T/m/$f" || same=0; done
  [ "$same" = 1 ] && { bad "control not planted: $1 (the copies are unchanged)"; return; }
  o="$(b_checks "$T/m")"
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
  b_copy; wsub 'anyone whose words they paste, can run anything on this computer with your GitHub sign-in, and the session' 'anyone they trust, and the session' "$G"
  b_control "rule 6 drops /issue-it's full-permission words" "rule 6 does not say: every trusted person"
  b_copy; wsub 'can also merge with no person reading it, from the first issue' 'can merge once it is reviewed' "$G"
  b_control "rule 6 drops that a document change merges unread" "rule 6 does not say: can also merge"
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
    b_copy; wsub 'matched to /issue-it 0.15.0 (commit `ebfe80f`' 'matched to /issue-it 0.14.0 (commit `16f460b`' "$T/m/$f"
    b_control "$f names 0.14.0 (commit 16f460b)" "$who does not say: matched to /issue-it 0.15.0"
    b_copy; wsub '`/make-it update`' '`make-it`' "$T/m/$f"
    b_control "$f drops /make-it update" "$who does not say: \`/make-it update\`"
    b_copy; wsub 'full permission' 'full access' "$T/m/$f"
    b_control "$f drops full permission" "$who does not say: full permission"
    b_copy; wsub 'permission restricted`' 'permission locked`' "$T/m/$f"
    b_control "$f drops the restricted command" "$who does not say: permission restricted"
  done
  b_copy; wsub 'Not installed: it says once per project how to get it, and that once it is installed make-it turns it on by itself; a save never installs it.' 'Not installed: one line says how to install it, once per project, and make-it never installs it.' "$T/m/CLAUDE.md"
  b_control "CLAUDE.md keeps the old not-installed sentence" "CLAUDE.md does not say 'Not installed"
  # fix round 1: the warning is whole and said on every path
  b_copy; wsub 'say once: "/issue-it isn'"'"'t installed.' 'say once, in one line: "/issue-it can watch this repo.' "$G"
  b_control "rule 1 keeps the old words" "rule 1 does not say: say once: \"/issue-it isn't installed."
  b_copy; wsub 'Once it is installed, make-it turns it on for this repo by itself, at the next session start or save: ' 'Once it is installed, ' "$G"
  b_control "rule 1 drops that make-it turns it on by itself" 'rule 1 does not say: Once it is installed, make-it turns it on'
  b_copy; wsub 'in full permission, with no limits on what that session can do here."' 'with some limits."' "$G"
  b_control "rule 1 drops the no-limits words" 'rule 1 does not say: in full permission, with no limits'
  b_copy; wsub 'A save never installs it, and neither do you:' 'A save never installs it:' "$G"
  b_control "rule 1 drops 'neither do you'" 'rule 1 does not say: A save never installs it, and neither do you'
  for w in 'your settings, hooks, installed skills and connectors' 'nothing locks such a session in' 'push or merge on GitHub as you' \
           'only its written rules tell it not to' 'with any secrets those checks use, before you read it' \
           'keep them behind a GitHub environment that needs your approval' 'subscribes your GitHub account' \
           'to stop the emails, unwatch the repo on GitHub too' '`/issue-it unwatch [owner/repo]` or `/issue-it off` stops the watch'; do
    b_copy; wsub "$w" 'something else' "$G"
    b_control "rule 6 drops: $w" "rule 6 does not say: $w"
  done
  b_copy; wsub 'Then, when the line `watch` printed that starts with `watching` says `permission: full` (it does for a new watch), **the full-permission words**' 'Then **the full-permission words**' "$G"
  b_control "rule 6 no longer ties the full-permission words to the watching line" "rule 6 does not say the full-permission words under"
  b_copy; wsub 'when the line `watch` printed that starts with `watching` says' 'when the last line `watch` printed says' "$G"
  b_control "rule 6 reads the last line of watch again" "rule 6 does not say the full-permission words under"
  # the closing words said only in full permission: moved before the words for another permission
  b_copy; wsub ' When that line names another permission, say instead, in one line, which permission [owner/repo] is in.' '' "$G"
  wsub 'unwatch the repo on GitHub too."' 'unwatch the repo on GitHub too." When that line names another permission, say instead, in one line, which permission [owner/repo] is in.' "$G"
  b_control "rule 6 says the closing words only in full permission" "rule 6 does not say the closing words last, whatever the permission"
  b_copy; perl -0pi -e 's/ Last, always, \*\*the closing words\*\*:.*?unwatch the repo on GitHub too\."//s' "$G"
  b_control "rule 6 drops the closing words" "rule 6 does not say the closing words last"
  # the email sentences moved out of the closing words, into the full-permission words
  b_copy; wsub ' Watching it also subscribes your GitHub account to [owner/repo], so GitHub emails you about every issue, comment and pull request there unless email for watched repos is turned off in your GitHub notification settings.' '' "$G"
  wsub ' When that line names another permission' ' Watching it also subscribes your GitHub account to [owner/repo], so GitHub emails you about every issue, comment and pull request there unless email for watched repos is turned off in your GitHub notification settings. When that line names another permission' "$G"
  b_control "rule 6 says the emails only in full permission" "rule 6 does not say the closing words last, whatever the permission"
  b_copy; wsub 'When `watch` also prints a line that says it could not subscribe this GitHub sign-in' 'When it could not subscribe' "$G"
  b_control "rule 4 drops the failed subscribe line" "rule 4 does not say: When \`watch\` also prints"
  b_copy; wsub 'write the line. Read that repo'"'"'s `permission` in what `repos` printed. When it is `full`, say "/issue-it is already watching [owner/repo]." and then the full-permission words and the closing words of 6, all of them. When it is not, say nothing.' 'write the line and say nothing.' "$G"
  b_control "rule 3 back to say nothing" "rule 3 does not say: write the line. Read that repo"
  b_copy; wsub ', and "A new watch on [owner/repo] starts in full permission, so an agent they set to work has no limits on this computer." The' '. The' "$G"
  wsub 'to match.' 'to match. Then say "A new watch on [owner/repo] starts in full permission, so an agent they set to work has no limits on this computer."' "$G"
  b_control "rule 4's second sentence moved after the answers" "rule 4's ask does not say: \"A new watch on [owner/repo]"
  b_copy; wsub 'types `/issue-it set [owner/repo] permission restricted` themselves.' 'asks make-it to restrict it.' "$G"
  b_control "rule 4 drops that the person types the restricted command" "rule 4 does not say the person types"
  M="$T/m/$MK"
  b_copy; wsub 'When it says `installed`, also say:' 'Also say:' "$M"
  b_control "make-it.md says it on every update, not only on installed" "make-it.md does not say, only when it says installed"
  b_copy; wsub 'When it says `installed`, also say:' 'When it says `installed` or `updated`, also say:' "$M"
  b_control "make-it.md says it on updated too" "make-it.md does not say, only when it says installed"
  b_copy; wsub '`/issue-it unwatch <owner/repo>` turns it off again, and it stays off."' 'It stays on."' "$M"
  b_control "make-it.md drops how to turn it off again" "make-it.md does not say: \`/issue-it unwatch <owner/repo>\`"
  b_copy; wsub 'When it says `updated`, also say what is new:' 'Also say what is new:' "$M"
  b_control "make-it.md says what is new on every update, not only on updated" "make-it.md does not say, only when it says updated"
  b_copy; wsub 'When it says `updated`, also say what is new:' 'When it says `installed` or `updated`, also say what is new:' "$M"
  b_control "make-it.md says what is new on installed too" "make-it.md does not say, only when it says updated"
  b_copy; wsub 'If that file is not there, say so in one line.' '' "$M"
  b_control "make-it.md drops what to say when the changelog is not there" "make-it.md does not say: If that file is not there"
  for w in 'and gives /issue-it'"'"'s full-permission warning with the one command that restricts the repo' \
           'or when what a new watch starts with has changed there, and CI also checks both against /issue-it'"'"'s main' \
           'It cannot see a new side effect of a command make-it runs'; do
    b_copy; wsub "$w" 'something else' "$T/m/CLAUDE.md"
    b_control "CLAUDE.md drops: $w" "CLAUDE.md's section does not say: ${w:0:40}"
  done
  b_copy; wsub 'It tells the person that, from now on,' 'It tells the person in one line that, from now on,' "$T/m/CLAUDE.md"
  b_control "CLAUDE.md says it tells the person in one line" "CLAUDE.md's section still says it tells the person in one line"
  b_copy; wsub 'and tells you so, with /issue-it'"'"'s full-permission warning;' 'and tells you in one line;' "$T/m/README.md"
  b_control "the README row goes back to one line" "the README row does not say: and tells you so"
  for f in CLAUDE.md README.md; do
    [ "$f" = CLAUDE.md ] && who="CLAUDE.md's section" || who="the README row"
    b_copy; wsub 'no limits on this computer' 'few limits on this computer' "$T/m/$f"
    b_control "$f drops no limits on this computer" "$who does not say: no limits on this computer"
  done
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
elif what == "early":   # the latest step (with the comment above it) put back before the step that runs every test
    s = steps.pop(i); sep = steps.pop(i - 1)
    j = next(j for j, x in enumerate(steps) if "- name: Run every scripts/test-*.sh" in x)
    steps[j - 1:j - 1] = [sep, s]
else: steps[i] = re.sub(r"(- name:)[^\n]*", r"\1 Check the names again", steps[i], count=1)
open(p, "w", encoding="utf-8").write("".join(steps))
PLANT
  }
  b_copy; ci_plant folder
  b_control "CI's latest step fetches into the pinned step's folder" "CI's latest step does not: into a folder of its own"
  b_copy; ci_plant early
  b_control "CI's latest step runs before every scripts/test-*.sh" "CI's latest step does not come after the step 'Run every scripts/test-*.sh'"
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
