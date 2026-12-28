#!/usr/bin/env bash
# A held build is not sent.
#
# When a build, or the safety pass before a ship, finds a serious safety problem it cannot fix,
# make-it writes a "Build held:" line into .make-it-state.md and saves it. This check runs at
# every send (git push): while the version being sent has that line, the send is refused.
# /resume-it starts with the held problem, and takes the line out once it is fixed.
# A version saved before the fix is sent again once the version checked out is a later one without
# the line: the first save a held build left on the main copy can then go out.
#
# It reads the saved copy of the version being sent (pre-commit names it in PRE_COMMIT_TO_REF,
# or its branch in PRE_COMMIT_LOCAL_BRANCH; without either, the version checked out) and of the
# version checked out: unsaved changes are hidden while this runs. A project with no such line
# is never stopped.
#
# Each read stops at its first match. With pipefail handed down by the shell that runs this, git
# cut off while still writing would count as "no such line", so it is switched off here.
set +o pipefail
sent=${PRE_COMMIT_TO_REF:-${PRE_COMMIT_LOCAL_BRANCH:-HEAD}}
held=$(git cat-file -p "$sent:.make-it-state.md" 2>/dev/null | grep -m1 '^Build held:') || exit 0
git merge-base --is-ancestor "$sent" HEAD 2>/dev/null &&
  ! git cat-file -p HEAD:.make-it-state.md 2>/dev/null | grep -q '^Build held:' && exit 0
printf '%s\n' "Not sent: this version of your app is held." "$held" "Run /resume-it: it starts with this." >&2
exit 1
