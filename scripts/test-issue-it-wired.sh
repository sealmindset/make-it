#!/usr/bin/env bash
# /issue-it is turned on for the project's repo by make-it (owner's decision, Rob, 2026-12-11).
# Contract these checks pin:
#   - ONE reference section holds the rule: git-operations.md, "## Watch the repo's issues (/issue-it)".
#   - Each place that sends a make-it project's work to GitHub points to it, and none copies the rule.
#   - Three check points run it (/resume-it start, the /make-it and /retrofit-it hand-off, a make-it push);
#     /wrap-it stays local-only and does not.
#   - The eight rules are each stated (a stable phrase per rule).
#   - The state-file rewriters keep the "## Issue watch" record.
#   - make-it carries no copy of issue-it's files; both installers list it as installed on its own.
# A tripwire for the wording, not a proof of behavior.
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"; cd "$root"
fail=0
ok()  { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }
flat() { tr '\n' ' ' | tr -s ' '; }
GO=.claude/make-it/references/git-operations.md
HEAD="## Watch the repo's issues (/issue-it)"
NAME="Watch the repo's issues (/issue-it)"

[ "$(grep -cxF "$HEAD" "$GO")" = 1 ] && ok "git-operations.md has the one section" || bad "no single '$HEAD' in $GO"
SEC="$(awk -v h="$HEAD" '$0==h{on=1; next} on && /^## /{exit} on' "$GO" | flat)"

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
rule 3 'Already watched:** when `python3 $I repos` lists'
rule 4 'Listen to me only** (recommended) and **Listen to the owners too**'
rule 4 'these people will be able to set an agent to work on this computer by opening an issue'
rule 4 '`--no-trust-owner` or `--trust-owner`'
rule 4 'A dismissed ask watches nothing'
rule 5 'python3 $I schedule status'
rule 5 'python3 $I schedule on'
rule 6 'worked up to an open pull request. `/issue-it unwatch [owner/repo]` or `/issue-it off` stops it'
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
for f in .claude/commands/resume-it.md .claude/commands/wrap-it.md; do
  grep -qF '[## Issue watch -- if the file has this section now, keep it exactly as it is]' "$f" \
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
