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
rule 4 '"This repo'"'"'s own files (its CLAUDE.md and settings on the main branch) steer the agent. Watch only a repo whose main branch you trust."), word for word, before the one plain line of 6.'
rule 'not-a-start' 'Turning the watch on here is make-it'"'"'s own step, not starting /issue-it: working an issue, or any other /issue-it command, still waits for the person to ask'
rule 'edge' 'ran `/issue-it unwatch` before make-it ever wrote its record here is watched once more at the next check point'
rule 5 'python3 $I schedule status'
rule 5 'python3 $I schedule on'
rule 6 '"From now on, on [owner/repo], a new issue from you (or anyone you add), or a new comment from one of you on an issue or pull request one of you opened, is picked up and worked up to an open pull request; it merges nothing unless you give the repo full permission. `/issue-it unwatch [owner/repo]` or `/issue-it off` stops it."'
rule 'merge' 'It merges nothing unless the owner gives that repo full permission (`/issue-it set [owner/repo] permission full`); then its background check merges low-risk pull requests without asking'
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
exit $fail
