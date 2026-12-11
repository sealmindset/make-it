#!/usr/bin/env bash
# A skill loads a reference with a line "@~/.claude/make-it/...". Claude Code skips such a file without an error when
# it is over the Read limit (25,000 tokens by default), and reads only the first 2,000 lines of a longer one. Seen
# 2026-12-11: build-standards.md (152 KB) was "not read: too large" in /make-it and /resume-it, so every check in it
# was skipped. Contract these checks pin:
#   - Every file a skill loads this way exists, is at most MAX_BYTES and at most MAX_LINES.
#   - The build standard is three files, and every skill that loads one loads all three.
#   - A check ID is defined once across the three.
# MAX_BYTES is a byte stand-in for the token limit: a 98 KB file has loaded and a 149 KB one has not, so 75,000 leaves
# room (about 21,000 tokens at 3.5 bytes a token).
# It is a tripwire, not a token count: a file of unusually dense text could fit the bytes and still be over.
# KNOWN_OVER lists the files that were already over when this test was written. They still lose content and are to be
# split next; a listed file that now fits fails the test, so the list only shrinks.
# Usage: test-references-load.sh [ROOT]. With no ROOT it checks this repo, then proves the checks fail on opposites.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"; SELF="$root/scripts/$(basename "$0")"
R="${1:-$root}"; cd "$R"
fail=0
ok()  { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }

MAX_BYTES=75000; MAX_LINES=2000
KNOWN_OVER="design-blueprint.md prompt-templates.md backlog-board.md"
REF=.claude/make-it/references
PARTS="build-standards.md build-standards-features.md build-standards-ai.md"

loaded="$(grep -hE '^[[:space:]]*@~/\.claude/' .claude/commands/*.md | sed -E 's#^[[:space:]]*@~/##' | sort -u)"
[ -n "$loaded" ] || bad "no load lines found in .claude/commands"
for f in $loaded; do
  b="$(basename "$f")"
  if [ ! -f "$f" ]; then bad "$f is loaded by a skill but does not exist"; continue; fi
  bytes="$(wc -c < "$f" | tr -d ' ')"; lines="$(wc -l < "$f" | tr -d ' ')"
  over=0; { [ "$bytes" -gt "$MAX_BYTES" ] || [ "$lines" -gt "$MAX_LINES" ]; } && over=1
  case " $KNOWN_OVER " in
    *" $b "*) if [ "$over" = 1 ]; then echo "note $b is still over the limit ($bytes bytes, $lines lines): known, to be split"
              else bad "$b now fits: take it off KNOWN_OVER"; fi ;;
    *)        if [ "$over" = 1 ]; then bad "$b is $bytes bytes, $lines lines: over $MAX_BYTES bytes or $MAX_LINES lines, a skill would skip or cut it"
              fi ;;
  esac
done
[ "$fail" = 0 ] && ok "every loaded reference fits ($MAX_BYTES bytes, $MAX_LINES lines), apart from the known ones"

for c in .claude/commands/*.md; do
  n=0; for p in $PARTS; do grep -qE "^[[:space:]]*@~/$REF/$p\$" "$c" && n=$((n + 1)); done
  case "$n" in 0|3) ;; *) bad "$(basename "$c") loads $n of the 3 build-standards files: all three or none" ;; esac
done
[ "$fail" = 0 ] && ok "a skill that loads the build standard loads all three files"

dups="$(for p in $PARTS; do grep -oE '^\*\*[A-Z]+[0-9]+[a-z]?(-[a-z]+)?\*\* \[' "$REF/$p" 2>/dev/null || true; done | sort | uniq -d)"
if [ -n "$dups" ]; then bad "check IDs defined more than once across the three files: $(echo $dups)"
else ok "every check ID is defined once across the three files"; fi

# With no ROOT: the same checks must fail on a copy with each fault planted.
if [ $# -eq 0 ]; then
  T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
  opposite() {  # opposite NAME COMMAND-run-in-the-copy
    rm -rf "$T/r"; mkdir -p "$T/r/.claude/make-it"; cp -R .claude/commands "$T/r/.claude/"; cp -R "$REF" "$T/r/.claude/make-it/"
    mkdir -p "$T/r/.claude/make-it/templates" "$T/r/.claude/make-it/scaffolds/fastapi-nextjs"
    cp .claude/make-it/templates/*.md "$T/r/.claude/make-it/templates/"; cp .claude/make-it/scaffolds/fastapi-nextjs/README.md "$T/r/.claude/make-it/scaffolds/fastapi-nextjs/"
    ( cd "$T/r" && eval "$2" )
    if bash "$SELF" "$T/r" > /dev/null 2>&1; then bad "not caught: $1"; else ok "caught: $1"; fi
  }
  opposite "a reference over the byte limit" 'head -c 90000 /dev/zero | tr "\0" "x" >> '"$REF"'/guardrails.md'
  opposite "a reference over 2,000 lines" 'awk "BEGIN{for(i=0;i<2001;i++)print \"\"}" >> '"$REF"'/learnings.md'
  opposite "the three parts joined back into one file" 'cat '"$REF"'/build-standards-features.md '"$REF"'/build-standards-ai.md >> '"$REF"'/build-standards.md'
  opposite "a skill that loads only the first part" 'grep -v "build-standards-ai.md" .claude/commands/wrap-it.md > w && mv w .claude/commands/wrap-it.md'
  opposite "a loaded file that is missing" 'rm '"$REF"'/build-standards-features.md'
  opposite "a check ID defined in two parts" 'grep -m1 "^\*\*L01\*\* " '"$REF"'/build-standards-features.md >> '"$REF"'/build-standards.md'
  opposite "a known-over file that now fits but is still listed" 'head -100 '"$REF"'/backlog-board.md > b && mv b '"$REF"'/backlog-board.md'
fi
exit "$fail"
