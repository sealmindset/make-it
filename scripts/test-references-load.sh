#!/usr/bin/env bash
# A skill loads a reference with a line "@~/.claude/make-it/...". Claude Code skips such a file without an error when
# it is over the Read limit (25,000 tokens by default), and reads only the first 2,000 lines of a longer one. Seen
# 2026-12-11: build-standards.md (152 KB) was "not read: too large" in /make-it and /resume-it, so every check in it
# was skipped; design-blueprint.md and prompt-templates.md lost everything after line 2,000; backlog-board.md (110 KB)
# was over too. Each is now split into parts. Contract these checks pin:
#   - Every file a skill loads this way exists, is at most MAX_BYTES and at most MAX_LINES.
#   - A reference split into parts is loaded whole: a skill that loads one part loads every part.
#   - A link inside a split reference names a heading in the part it points at.
#   - A build-standards check ID is defined once across its files.
#   - Every part of a split file has lines in scripts/references-section-map.txt, and each heading or check ID it lists
#     stays in the part it gives.
# Seen 2026-12-13: guardrails.md (69,540 bytes) was "not read: too large" in six skills, though this test's byte limit
# (75,000) passed it. Measured with Claude Code's own counter, it was 26,341 tokens: text runs from 1.96 to 2.79 bytes
# a token (the /nemo-it report template is the densest), so no single byte limit fits every file. The size check now
# estimates tokens as bytes / the bytes-per-token measured for the file's family (DENSITY below), and holds every
# loaded file to MAX_TOKENS, 80% of the 25,000 limit, so a file has room to grow before it stops loading.
# It is a tripwire, not a token count: a family whose text gets denser than measured can pass and still be over.
# The densities were measured on 2026-12-13 from the Read tool's note "(N tokens, cap 25000)" on the file joined to a
# file of known count; by 2026-12-19 (Claude Code 2.1.352) the Read tool returned such files whole, with no note. To
# check that a file still loads, ask a headless run with file reading turned off to quote its last line:
#   claude -p --model haiku --disallowedTools "Read,Bash,Grep,Glob" -- "@$PWD/<file> Quote the last non-empty line."
# A file too big comes back "too large to attach" (main's 69,540-byte guardrails.md did, on 2.1.352).
# Usage: test-references-load.sh [ROOT]. With no ROOT it checks this repo, then proves the checks fail on opposites.
#        test-references-load.sh --write-map rewrites the section map (MAP below) from this repo and exits.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"; SELF="$root/scripts/$(basename "$0")"
write_map=0; usage() { echo "usage: $(basename "$0") [ROOT] | --write-map" >&2; exit 2; }
case "$#:${1:-}" in  # any other argument list is refused, never half-obeyed
  0:) ;;
  1:--write-map) write_map=1; shift ;;
  1:*) [ -d "$1" ] || usage ;;
  *) usage ;;
esac
R="${1:-$root}"; cd "$R"
fail=0
ok()  { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }

MAX_TOKENS=20000; MAX_LINES=2000
# bytes per token by family: <name>.md and its <name>-2.md, -3.md ... parts share the lowest value measured among them.
# A file not listed is held to DENSEST, the lowest value measured anywhere.
DENSEST=1.96
DENSITY="guardrails 2.64
nemo-it-attestation 1.96
prompt-templates 2.49
design-blueprint 2.61
build-standards 2.49
build-standards-features 2.68
build-standards-ai 2.59
backlog-board 2.65
ship-it-guide 2.77"
REF=.claude/make-it/references
PARTS="build-standards.md build-standards-2.md build-standards-features.md build-standards-ai.md"
# each reference that is split into parts, one family a line: a skill loads all of a family or none of it.
# The numbered families are read from the folder (<name>.md with <name>-2.md, -3.md ...), so a part added later is
# covered without touching this test.
NUMBERED="$(for f in "$REF"/*-2.md; do [ -f "$f" ] || continue; b="$(basename "$f" -2.md)"
    echo "$b.md $(ls "$REF" | grep -E "^$b-[0-9]+\.md\$" | sort -t- -k2 -n | tr '\n' ' ')"; done)"
FAMILIES="$PARTS
$NUMBERED"

TPL=.claude/make-it/templates
TFAMILIES="$(for f in "$TPL"/*-2.md; do [ -f "$f" ] || continue; b="$(basename "$f" -2.md)"
    echo "$b.md $(ls "$TPL" | grep -E "^$b-[0-9]+\.md\$" | sort -t- -k2 -n | tr '\n' ' ')"; done)"

# Where each section of a split file is. MAP holds one line each time a heading (outside code fences) or a check ID (a
# line starting "**X08**") is in a file of a family above, with the part that holds it. A re-cut that moves a mapped
# section to another part, or out of its family, fails the check below, which lists every line in the repo that names
# the part it left; a part with no line in MAP, and a part MAP names that is gone, fail too. Asked for 2026-12-19
# (E02-S128) after three review rounds each found pointers written a way the wording check below does not read: this
# check knows where each section was, however a pointer names it.
MAP=scripts/references-section-map.txt
SPLIT="$(echo "$FAMILIES" | sed "s#^#$REF #")
$(echo "$TFAMILIES" | sed "s#^#$TPL #")"
sections() {  # sections write|check: check exits 2 when MAP does not match the parts, 4 when a section moved, 6 for both
  python3 -I - "$1" "$MAP" "$SPLIT" <<'PY'
import collections, os, re, subprocess, sys
mode, mapf = sys.argv[1], sys.argv[2]
W = 'bash scripts/test-references-load.sh --write-map'
fams, dirs = {}, set()  # a family (its first file, less .md) -> [its folder, its parts]
for row in (l.split() for l in sys.argv[3].splitlines()):
    dirs.update(row[:1])
    if len(row) > 1: fams.setdefault(row[1][:-3], [row[0], set()])[1].update(row[1:])
have = {(fam, p) for fam, (d, parts) in fams.items() for p in parts if os.path.isfile(os.path.join(d, p))}
tree = collections.Counter()  # (family, heading or check, its text or ID, the part that holds it) -> times it is there
for fam, p in have:
    fence = False
    for line in open(os.path.join(fams[fam][0], p), encoding='utf-8'):
        if line.lstrip().startswith('```'): fence = not fence
        if fence: continue
        h = re.match(r'#{1,6} (.+)$', line)
        if h: tree[(fam, 'heading', h.group(1).strip(), p)] += 1
        c = re.match(r'\*\*([A-Z]+[0-9]+[a-z]?(?:-[a-z]+)?)\*\*', line)
        if c: tree[(fam, 'check', c.group(1), p)] += 1
problems, mapped = [], collections.Counter()
if os.path.isfile(mapf):
    said, lines = [], 0  # the count --write-map wrote, so a hand-cut or badly merged map fails
    for n, l in enumerate(open(mapf, encoding='utf-8'), 1):
        c = re.match(r'# sections: ([0-9]+)$', l.rstrip('\n'))
        if c: said.append(int(c.group(1)))
        if l.startswith('#') or not l.strip(): continue
        lines += 1
        f = l.rstrip('\n').split('\t')
        if len(f) < 4: problems.append(f'{mapf} line {n} is not family, kind, text and part, tab-separated: rewrite the map with {W}'); continue
        mapped[(f[0], f[1], '\t'.join(f[2:-1]), f[-1])] += 1
    if not said: problems.append(f'{mapf} has no "# sections: N" line, and has {lines} section lines: rewrite the map with {W}')
    elif len(said) > 1: problems.append(f'{mapf} has {len(said)} "# sections: N" lines ({", ".join(map(str, said))}), not one: rewrite the map with {W}')
    elif said[0] != lines: problems.append(f'{mapf} says it has {said[0]} sections but has {lines} section lines: rewrite the map with {W}')
    problems += [f'{p} has no line in {mapf}: rewrite the map with {W}'
                 for fam, p in sorted({(t[0], t[3]) for t in tree} - {(m[0], m[3]) for m in mapped})]
elif mode == 'check':
    problems.append(f'no {mapf}: write it with {W}')
# ponytail: ceilings left. A section the map does not hold passes (sections are added all the time), so one added after
# the last map rewrite and then moved is not caught; if that bites, have the pre-commit hook rewrite the map whenever this
# check passes. A heading inside a code fence is not a section. A heading reworded in place fails as "gone", by design:
# its pointers may quote it. A check written any way but a line starting "**ID**" is not recorded. When one of a repeated
# heading leaves a part and a new one with the same text arrives there, the counts match and the check passes.
now = collections.defaultdict(dict)  # (family, kind, text) -> {part: times}
for (fam, kind, name, p), k in tree.items(): now[(fam, kind, name)][p] = k
reads = collections.defaultdict(list)  # a part to read every line naming -> the sections that left it
for m, k in sorted(mapped.items()):
    fam, kind, name, p = m
    if (fam, p) in have and tree[m] < k:
        where = ', '.join(f'{x} ({n})' if n > 1 else x for x, n in sorted(now[m[:3]].items()))
        reads[p].append(f'{fam}: {kind} "{name}" left {p}' + (f' ({k - tree[m]} of {k})' if k > 1 else '') + (f', now in {where}' if where else ', gone'))
moved = bool(reads)
for fam, p in sorted({(m[0], m[3]) for m in mapped} - have):
    if any(os.path.isfile(os.path.join(d, p)) for d in dirs):
        problems.append(f'{p} is in {mapf} but is not a part of a split file now: rewrite the map with {W}')
    else:
        problems.append(f'{p} is in {mapf} but does not exist: read each line that names it (below), then rewrite the map with {W}')
        reads[p] += []
if mode == 'check' and problems: print('\n'.join(problems))
if reads:  # every file git tracks or would add here (not ignored), or every file when git lists none
    env = {k: v for k, v in os.environ.items() if not k.startswith('GIT_')}  # a stray GIT_DIR must not empty the listing
    here = os.path.realpath('.')
    git = lambda *a: subprocess.run(['git', '-C', here, *a], capture_output=True, text=True, env=env)
    top = git('rev-parse', '--show-toplevel')
    files = git('ls-files', '-z', '--cached', '--others', '--exclude-standard').stdout.split('\0') \
        if top.returncode == 0 and os.path.realpath(top.stdout.strip()) == here else []
    files = [f for f in files if os.path.isfile(f)]
    if not files:
        for a, ds, fs in os.walk('.'):
            ds[:] = [x for x in ds if x != '.git']
            files += [os.path.relpath(os.path.join(a, f)) for f in fs]
    texts = {}
    for f in sorted(x for x in set(files) - {'CONTENT_MANIFEST', mapf} if os.path.isfile(x)):  # the walk finds dangling links too
        raw = open(f, 'rb').read()
        if b'\0' not in raw: texts[f] = raw.decode('utf-8', 'replace').splitlines()
    for p in sorted(reads):
        if reads[p]: print('\n'.join(reads[p]))
        print(f'  read each line that names {p}:')
        named = re.compile(r'(?<![\w-])' + re.escape(p) + r'(?![\w-])')
        for f, lines in texts.items():
            for n, line in enumerate(lines, 1):
                if named.search(line): print(f'    {f}:{n}: {line.strip()}')
if mode == 'write':
    with open(mapf, 'w', encoding='utf-8') as out:
        out.write('# Where each section of the split references and templates is, read by scripts/test-references-load.sh:\n'
                  '# family, "heading" or "check", the heading\'s text or the check\'s ID, and the part that holds it; one line\n'
                  '# each time it is in a part; tab-separated, sorted. The test fails when a section listed here is in another\n'
                  '# part or gone, and lists every line that names the part it left. Read those, fix any that pointed at the\n'
                  '# moved section, then rewrite this file: bash scripts/test-references-load.sh --write-map\n'
                  f'# sections: {sum(tree.values())}\n')
        out.writelines('\t'.join(t) + '\n' for t in sorted(tree.elements()))
    print(f'wrote {mapf}: {sum(tree.values())} sections'); sys.exit(0)
sys.exit((2 if problems else 0) | (4 if moved else 0))
PY
}
if [ "$write_map" = 1 ]; then sections write; exit 0; fi

loaded="$(grep -hE '^[[:space:]]*@~/\.claude/' .claude/commands/*.md | sed -E 's#^[[:space:]]*@~/##' | sort -u)"
[ -n "$loaded" ] || bad "no load lines found in .claude/commands"
for f in $loaded; do
  if [ ! -f "$f" ]; then bad "$f is loaded by a skill but does not exist"; continue; fi
  bytes="$(wc -c < "$f" | tr -d ' ')"; lines="$(wc -l < "$f" | tr -d ' ')"
  family="$(basename "$f" .md | sed -E 's/-[0-9]+$//')"
  density="$(echo "$DENSITY" | awk -v n="$family" '$1 == n { print $2 }')"
  tokens="$(awk -v b="$bytes" -v d="${density:-$DENSEST}" 'BEGIN { printf "%d", b / d }')"
  if [ "$tokens" -gt "$MAX_TOKENS" ] || [ "$lines" -gt "$MAX_LINES" ]; then
    bad "$(basename "$f") is about $tokens tokens ($bytes bytes at ${density:-$DENSEST} a token), $lines lines: over $MAX_TOKENS tokens or $MAX_LINES lines, a skill would skip or cut it as it grows"
  fi
done
[ "$fail" = 0 ] && ok "every loaded reference fits (about $MAX_TOKENS tokens, $MAX_LINES lines)"

# the parts that exist today must stay: deleting one (and its load line) would otherwise look like a family that never was
for p in design-blueprint-2.md design-blueprint-3.md prompt-templates-2.md prompt-templates-3.md backlog-board-2.md guardrails-2.md ../templates/nemo-it-attestation-2.md design-blueprint-4.md design-blueprint-5.md prompt-templates-4.md build-standards-2.md backlog-board-3.md ship-it-guide-2.md; do
  [ -f "$REF/$p" ] || bad "$p is a part of a split reference but does not exist"
done
before="$fail"
whole() {  # whole DIR FAMILIES: every skill that loads one part of a family loads all of it
  while IFS= read -r family; do
    [ -n "$family" ] || continue
    want="$(echo $family | wc -w | tr -d ' ')"
    for p in $family; do [ -f "$1/$p" ] || bad "$p is a part of a split file but does not exist"; done
    for c in .claude/commands/*.md; do
      n=0; for p in $family; do grep -qE "^[[:space:]]*@~/$1/$p\$" "$c" && n=$((n + 1)); done
      if [ "$n" != 0 ] && [ "$n" != "$want" ]; then
        bad "$(basename "$c") loads $n of the $want files of ${family%% *}: all of them or none"
      fi
    done
  done <<EOF
$2
EOF
}
whole "$REF" "$FAMILIES"
whole "$TPL" "$TFAMILIES"
[ "$fail" = "$before" ] && ok "a skill that loads a split reference loads every part of it"

# a link inside a split reference names a heading that exists: (#x) in its own file, (other-part.md#x) in that part
if python3 -I - "$REF" $FAMILIES <<'PY'
import os, re, sys
ref, miss = sys.argv[1], []
slug = lambda h: re.sub(r'[^\w\- ]', '', h.strip().lower()).replace(' ', '-')
heads = {}
for n in sys.argv[2:]:
    out, fence = set(), False
    for line in open(os.path.join(ref, n), encoding='utf-8'):
        if line.lstrip().startswith('```'): fence = not fence
        m = re.match(r'#{1,6} (.+)$', line)
        if m and not fence: out.add(slug(m.group(1)))
    heads[n] = out
for n in heads:
    for f, a in re.findall(r'\]\(([\w.-]+\.md)?#([^)]+)\)', open(os.path.join(ref, n), encoding='utf-8').read()):
        if (f or n) in heads and a not in heads[f or n]: miss.append(f'{n}: ({f}#{a})')
if miss: print('\n'.join(miss))
sys.exit(1 if miss else 0)
PY
then ok "every link inside a split reference names a heading in the part it points at"
else bad "a link inside a split reference points at a heading that is not in that part (listed above)"; fi

# a written pointer to a later part of a split file names the part that holds the section: a re-cut that moves a
# section leaves such a pointer wrong, and no link check sees it. These forms are read, wherever they are written
# (every file under .claude/ and the desktop skills), with or without backticks and a comma after the part's name:
#   a section by name: "(`backlog-board-3.md`, `dispatch`)", `ship-it-guide-2.md`, "Phase Ownership", and the arrow
#     form "`backlog-board-3.md` -> `dispatch`" (with the arrow character): it counts only when it is a heading in
#     another part of the same family, so a phrase that is not a section is not flagged;
#   a section or prompt by number, alone or in a list: "design-blueprint-4.md Section 12c" (a heading that starts
#     "12c."), "design-blueprint-2.md (sections 10, 10a, 11 and 11b", "section 11b + 10a" (each number checked; for
#     "1 to 9", both ends), "prompt-templates-2.md Prompt #9c" (a heading holding "Prompt #9c"): each must be a
#     heading in the part named;
#   a check by ID, alone or in a list or range: "build-standards-2.md X08", "N01-N08": each must be defined
#     ("**X08**") in the part named.
# The first file's name stands for the whole family, so a pointer to it is never flagged. A pointer written any other
# way is not read.
if python3 -I - "$REF" "$TPL" <<'PY'
import glob, os, re, sys
dirs, miss = sys.argv[1:], []
def heads(p):
    out, fence = [], False
    for line in open(p, encoding='utf-8'):
        if line.lstrip().startswith('```'): fence = not fence
        m = re.match(r'#{1,6} (.+)$', line)
        if m and not fence: out.append(m.group(1).strip())
    return out
part = {}  # a later part's file name -> the headings of each part of its family
for d in dirs:
    for f in glob.glob(os.path.join(d, '*-[0-9].md')):
        stem = re.sub(r'-[0-9]+\.md$', '', os.path.basename(f))
        fam = [os.path.join(d, stem + '.md')] + sorted(glob.glob(os.path.join(d, stem + '-[0-9].md')))
        part[os.path.basename(f)] = {os.path.basename(x): heads(x) for x in fam if os.path.exists(x)}
def checks(p):
    return set(re.findall(r'^\*\*([A-Z]{1,3}[0-9]{2}[a-z]?)\*\*', open(p, encoding='utf-8').read(), re.M))
ids = {}  # a later part's file name -> the check IDs each part of its family defines
for name, fam in part.items():
    d = next(x for x in dirs if os.path.exists(os.path.join(x, name)))
    ids[name] = {x: checks(os.path.join(d, x)) for x in fam}
N = r'(?:\b[\w-]+-[0-9]\.md)'
SEP = r'(?:\s*,\s*(?:and\s+)?|\s+and\s+|\s*\+\s*|\s*&\s*|\s+to\s+|-)'
SID = r'#?[0-9]+[a-z]?(?:-[0-9]+)?'
CID = r'[A-Z]{1,3}[0-9]{2}[a-z]?'
quoted = [re.compile(r'`([\w-]+-[0-9]\.md)`,\s+(`[^`]+`|[A-Z][^.;:)(`]{2,60})'),
          re.compile(r'(' + N + r')`?,?\s+"([^"]{3,80})"'),
          re.compile(r'`([\w-]+-[0-9]\.md)`\s*\u2192\s*`([^`]+)`')]
byid = re.compile(r'(' + N + r')`?,?\s+\(?(Sections?|sections?|Prompts?)\s+(' + SID + r'(?:' + SEP + SID + r')*)(?![\w-])')
bycheck = re.compile(r'(' + N + r')`?,?\s+\(?(' + CID + r'(?:' + SEP + CID + r')*)\b')
def holds(hs, kind, i):
    if kind == 'Prompt':
        return any(re.search(r'Prompt ' + re.escape(i if i.startswith('#') else '#' + i) + r'(?![0-9a-z])', h) for h in hs)
    return any(re.match(re.escape(i) + r'[.: ]', h) for h in hs)
def each(listed, one):
    return re.findall(one, re.sub(r'\bto\b', ',', listed))
files = glob.glob('.claude/**/*.md', recursive=True) + glob.glob('desktop/skills/**/*.md', recursive=True)
for f in sorted(set(files)):
    text = re.sub(r'\s+', ' ', open(f, encoding='utf-8', errors='replace').read())
    for m in (x for q in quoted for x in q.finditer(text)):
        name, sec = m.group(1), m.group(2).strip('`').strip()
        if name not in part or re.match(r'(Section|section|Prompt) ', sec): continue
        fam = part[name]
        if any(sec in h for h in fam[name]): continue
        where = [x for x, hs in fam.items() if any(sec in h for h in hs)]
        if where: miss.append(f'{f}: `{name}`, {sec} -- that section is in {", ".join(where)}')
    for m in byid.finditer(text):
        name, kind = m.group(1), m.group(2).capitalize().rstrip('s')
        if name not in part: continue
        fam = part[name]
        for i in each(m.group(3), SID):
            if holds(fam[name], kind, i): continue
            where = [x for x, hs in fam.items() if holds(hs, kind, i)]
            miss.append(f'{f}: {name} {kind} {i} -- ' + (f'that is in {", ".join(where)}' if where else 'no part has that heading'))
    for m in bycheck.finditer(text):
        name = m.group(1)
        if name not in ids or not any(ids[name].values()): continue
        for i in each(m.group(2), CID):
            if i in ids[name][name]: continue
            where = [x for x, s in ids[name].items() if i in s]
            miss.append(f'{f}: {name} {i} -- ' + (f'that check is in {", ".join(where)}' if where else 'no part defines that check'))
if miss: print('\n'.join(miss))
sys.exit(1 if miss else 0)
PY
then ok "every written pointer to a later part names the part that holds the section"
else bad "a written pointer names a part that does not hold the section (listed above)"; fi

rc=0; sections check || rc=$?
[ "$rc" != 0 ] || ok "every part of a split file has lines in $MAP, and every section it lists is in the part it gives"
[ $((rc & 2)) = 0 ] || bad "$MAP does not match the parts of the split files (listed above)"
[ $((rc & 4)) = 0 ] || bad "a section moved to another part or out of its family (listed above): read those lines, fix any that pointed at the moved section, then rewrite the map with bash scripts/test-references-load.sh --write-map"
[ $((rc & ~6)) = 0 ] || bad "the section check stopped with an error (above)"

dups="$(for p in $PARTS; do grep -oE '^\*\*[A-Z]+[0-9]+[a-z]?(-[a-z]+)?\*\* \[' "$REF/$p" 2>/dev/null || true; done | sort | uniq -d)"
if [ -n "$dups" ]; then bad "check IDs defined more than once across the build-standards files: $(echo $dups)"
else ok "every check ID is defined once across the build-standards files"; fi

# A test that reads a split reference reads every part. Seen 2026-12-19: tests that read build-standards.md alone,
# ship-it-guide.md alone or two of the three backlog-board parts still passed with the text they rule out planted in
# a part they did not read. A test script (scripts/test-*) that names one part of a numbered family above, as a path
# or a quoted file name, names every part, or names the family by a pattern (<name>*, <name>-*, <name>-[...],
# <name>{...}) or by its stem as a path that a loop builds the parts from. A tripwire, not proof: a test that names
# every part can still read only one of them in a given check, and a pattern is not checked against the parts.
# Tests about files as files may name one part on its own; each is listed with its reason, tab-separated.
ONE_PART_OK="test-references-load.sh	each part's size, load lines and links are checks about the file as a file"
if python3 -I - "$ONE_PART_OK" "$NUMBERED
$TFAMILIES" <<'PY'
import os, re, sys
ok_list = dict(l.split('\t', 1) for l in sys.argv[1].splitlines() if l.strip())
fams = [l.split() for l in sys.argv[2].splitlines() if l.strip()]
tests = sorted(t for t in os.listdir('scripts') if t.startswith('test-')) if os.path.isdir('scripts') else []
bad = [] if tests else ['no test scripts found in scripts/']
bad += [f'{t} is listed as an exception but is not a test here' for t in ok_list if t not in tests]
for t in tests:
    if t in ok_list: continue
    src = open(os.path.join('scripts', t), encoding='utf-8').read()
    for parts in fams:
        stem = re.escape(parts[0][:-3])
        named = [p for p in parts if re.search(r'''[/'"]''' + re.escape(p) + r'(?![\w.-])', src)]
        if not named or len(named) == len(parts): continue
        if re.search(r'''[/'"]''' + stem + r'''(\*|-\*|-\[|\{)|/''' + stem + r'''(?=["'\s;)]|$)''', src, re.M): continue
        bad.append(f'{t} reads {", ".join(named)} but not {", ".join(p for p in parts if p not in named)}')
if bad: print('\n'.join(bad))
sys.exit(1 if bad else 0)
PY
then ok "every test that reads a split reference reads every part of it"
else bad "a test reads only some parts of a split reference (listed above): read them all, in order"; fi

# With no ROOT: the same checks must fail on a copy with each fault planted.
if [ $# -eq 0 ]; then
  T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
  copy() {
    rm -rf "$T/r"; mkdir -p "$T/r/.claude/make-it" "$T/r/scripts"; cp -R .claude/commands "$T/r/.claude/"; cp -R "$REF" "$T/r/.claude/make-it/"
    mkdir -p "$T/r/.claude/make-it/templates" "$T/r/.claude/make-it/scaffolds/fastapi-nextjs"
    cp .claude/make-it/templates/*.md "$T/r/.claude/make-it/templates/"; cp .claude/make-it/scaffolds/fastapi-nextjs/README.md "$T/r/.claude/make-it/scaffolds/fastapi-nextjs/"
    cp scripts/test-* "$MAP" "$T/r/scripts/"; cp -R .claude/make-it/sdd "$T/r/.claude/make-it/"
    mkdir -p "$T/r/desktop"; cp -R desktop/skills "$T/r/desktop/"; cp CLAUDE.md "$T/r/"
  }
  copy; if bash "$SELF" "$T/r" > /dev/null 2>&1; then ok "an unchanged copy passes, so each fault below is caught by itself"; else bad "an unchanged copy fails"; fi
  opposite() {  # opposite NAME COMMAND-run-in-the-copy [PATTERN...]: the run must print each PATTERN (grep -E), so the check
    copy        # meant to is the one that caught it; a PATTERN starting with ! must not be printed
    ( cd "$T/r" && eval "$2" )
    if bash "$SELF" "$T/r" > "$T/out" 2>&1; then bad "not caught: $1"; return; fi
    for p in "${@:3}"; do  # grep -c exits 1 for no match, 2 for a pattern it cannot read: that proves nothing, so it fails
      n="$(grep -cE -- "${p#!}" "$T/out" 2>/dev/null)" || [ $? = 1 ] || { bad "a pattern grep cannot read, so nothing is proved: $1 ($p)"; return; }
      case "$p" in '!'*) [ "$n" = 0 ] ;; *) [ "$n" -gt 0 ] 2>/dev/null ;; esac || { bad "not caught by the check meant to: $1 ($p)"; return; }
    done
    ok "caught: $1"
  }
  opposite "a reference over the token budget" 'head -c 90000 /dev/zero | tr "\0" "x" >> '"$REF"'/guardrails.md'
  opposite "guardrails.md joined back into one file: 69,540 bytes, under the old byte limit, did not load" 'cat '"$REF"'/guardrails-2.md >> '"$REF"'/guardrails.md'
  opposite "a dense file the old byte limit passed: the report template at 47,753 bytes" 'cat .claude/make-it/templates/nemo-it-attestation-2.md >> .claude/make-it/templates/nemo-it-attestation.md'
  opposite "a new loaded file the density table does not list, held to the densest (45,000 bytes)" 'head -c 45000 /dev/zero | tr "\0" "y" > '"$REF"'/zz-new.md; echo "@~/'"$REF"'/zz-new.md" >> .claude/commands/make-it.md'
  opposite "a skill that loads the report template without its second part" 'grep -v "nemo-it-attestation-2.md" .claude/commands/nemo-it.md > w && mv w .claude/commands/nemo-it.md'
  opposite "a reference over 2,000 lines" 'awk "BEGIN{for(i=0;i<2001;i++)print \"\"}" >> '"$REF"'/learnings.md'
  opposite "build-standards-features.md and build-standards-ai.md joined onto build-standards.md" 'cat '"$REF"'/build-standards-features.md '"$REF"'/build-standards-ai.md >> '"$REF"'/build-standards.md'
  opposite "the design blueprint's parts 2 and 3 joined onto its first part" 'cat '"$REF"'/design-blueprint-2.md '"$REF"'/design-blueprint-3.md >> '"$REF"'/design-blueprint.md'
  opposite "the prompt templates' parts 2 and 3 joined onto their first part" 'cat '"$REF"'/prompt-templates-2.md '"$REF"'/prompt-templates-3.md >> '"$REF"'/prompt-templates.md'
  opposite "the backlog board's part 2 joined onto its first part" 'cat '"$REF"'/backlog-board-2.md >> '"$REF"'/backlog-board.md'
  opposite "a skill that loads the build standard without build-standards-ai.md" 'grep -v "build-standards-ai.md" .claude/commands/wrap-it.md > w && mv w .claude/commands/wrap-it.md'
  opposite "a skill that loads the design blueprint without its third part" 'grep -v "design-blueprint-3.md" .claude/commands/fix-it.md > w && mv w .claude/commands/fix-it.md'
  opposite "a skill that loads the prompt templates without their second part (Prompts #9b to #10-provider)" 'grep -v "prompt-templates-2.md" .claude/commands/try-it.md > w && mv w .claude/commands/try-it.md'
  opposite "/backlog-it loading its reference without part 2" 'grep -v "backlog-board-2.md" .claude/commands/backlog-it.md > w && mv w .claude/commands/backlog-it.md'
  opposite "a loaded file that is missing" 'rm '"$REF"'/build-standards-features.md' 'build-standards-features\.md is loaded by a skill but does not exist'
  opposite "a part that is missing and no longer loaded" 'rm '"$REF"'/backlog-board-2.md; grep -v "backlog-board-2.md" .claude/commands/backlog-it.md > w && mv w .claude/commands/backlog-it.md' 'backlog-board-2\.md is a part of a split reference but does not exist'
  opposite "an extra part that only one skill loads" 'tail -n 40 '"$REF"'/design-blueprint-3.md > '"$REF"'/design-blueprint-6.md; echo "@~/'"$REF"'/design-blueprint-6.md" >> .claude/commands/make-it.md' 'loads 5 of the 6 files of design-blueprint\.md'
  opposite "a link left pointing at a heading in the other part" 'sed "s|(backlog-board-3.md#plan-format)|(#plan-format)|" '"$REF"'/backlog-board.md > w && mv w '"$REF"'/backlog-board.md'
  opposite "a written pointer naming the part a section left" 'sed "s|(\`backlog-board-3.md\`, \`dispatch\`)|(\`backlog-board-2.md\`, \`dispatch\`)|" '"$REF"'/parallel-dispatch.md > w && mv w '"$REF"'/parallel-dispatch.md'
  opposite "a written pointer by section number naming the wrong part" 'sed "s|Reference: design-blueprint-4.md Section 12c|Reference: design-blueprint-3.md Section 12c|" '"$REF"'/prompt-templates-2.md > w && mv w '"$REF"'/prompt-templates-2.md'
  opposite "a written pointer by prompt number naming the wrong part" 'sed "s|prompt-templates-2.md Prompt #9c|prompt-templates-3.md Prompt #9c|" .claude/commands/make-it.md > w && mv w .claude/commands/make-it.md'
  opposite "a written pointer by check ID naming the wrong part" 'sed "s|See build-standards-2.md X08.|See build-standards-2.md S01.|" '"$REF"'/guardrails.md > w && mv w '"$REF"'/guardrails.md'
  opposite "the second section of a written list naming the wrong part" 'sed "s|design-blueprint-2.md section 11b + 10a|design-blueprint-2.md section 11b + 12c|" .claude/commands/retrofit-it.md > w && mv w .claude/commands/retrofit-it.md'
  opposite "a written pointer to the wrong part in a helper's prompt" 'echo "(\`backlog-board-2.md\`, \`dispatch\`)" >> .claude/make-it/sdd/implementer-prompt.md'
  opposite "a link to a heading that does not exist" 'sed "s|(backlog-board-3.md#plan-format)|(backlog-board-3.md#plan-formatt)|" '"$REF"'/backlog-board.md > w && mv w '"$REF"'/backlog-board.md'
  opposite "a check ID defined in two parts" 'grep -m1 "^\*\*L01\*\* " '"$REF"'/build-standards-features.md >> '"$REF"'/build-standards.md'
  opposite "a new test that reads only the first part of guardrails.md" 'echo "grep -c x .claude/make-it/references/guardrails.md" > scripts/test-zz-one-part.sh'
  opposite "the billing-ask test reading only the first part of the ship-it guide again" 'sed "s|; GUIDE2=.REF/ship-it-guide-2.md||" scripts/test-billing-ask.sh > w && mv w scripts/test-billing-ask.sh'
  # the section map: a move fails, and the listing prints a skill's load line, a reference's written pointer and what to read
  MOVE='grep -vxF "### \`dispatch [--dry-run]\`" '"$REF"'/backlog-board-3.md > w && mv w '"$REF"'/backlog-board-3.md; echo "### \`dispatch [--dry-run]\`" >> '"$REF"'/backlog-board-2.md'
  LEFT='left backlog-board-3\.md, now in backlog-board-2\.md'
  SKILL_LINE='^    \.claude/commands/backlog-it\.md:[0-9]+: @~/\.claude/make-it/references/backlog-board-3\.md$'
  opposite "a section moved to another part: the dispatch heading from backlog-board-3.md to backlog-board-2.md" "$MOVE" "$LEFT" \
    'read each line that names backlog-board-3\.md' "$SKILL_LINE" '^    \.claude/make-it/references/parallel-dispatch\.md:[0-9]+: .*\(`backlog-board-3\.md`, `dispatch`\)'
  opposite "the same move in a git copy: tracked and untracked files listed, ignored ones not" 'unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE; git -c init.defaultBranch=main init -q . && git add -A && '"$MOVE"'; echo "see backlog-board-3.md" > .claude/zz-untracked.md; echo .claude/zz-ignored.md > .gitignore; echo "see backlog-board-3.md" > .claude/zz-ignored.md' \
    "$SKILL_LINE" '^    \.claude/zz-untracked\.md:1: see backlog-board-3\.md$' '!^    \.claude/zz-ignored\.md:'
  ( unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE; git -c init.defaultBranch=main init -q "$T/empty" )
  GIT_DIR="$T/empty/.git" opposite "the same move with GIT_DIR pointing at an empty repository" "$MOVE" "$SKILL_LINE"
  ( opposite "a control whose pattern grep cannot read" "$MOVE" '(' ) > "$T/ctl"
  if grep -c '^ok   caught' "$T/ctl" > /dev/null || ! grep -c '^FAIL a pattern grep cannot read' "$T/ctl" > /dev/null
  then bad "not caught: a control whose pattern grep cannot read passed"; else ok "caught: a control whose pattern grep cannot read fails"; fi
  opposite "the same move in a copy with a dangling symlink: the listing reads the rest" 'mkdir -p docs && ln -s /nonexistent-target docs/zz-dangling; '"$MOVE" "$SKILL_LINE" '!^Traceback'
  opposite "the info heading moved from backlog-board-2.md to backlog-board-3.md: the root CLAUDE.md and a test that name the part are listed" 'H="### \`info [<card>] [<focus>]\` -- a card in plain terms"; grep -vxF "$H" '"$REF"'/backlog-board-2.md > w && mv w '"$REF"'/backlog-board-2.md; echo "$H" >> '"$REF"'/backlog-board-3.md' \
    '^    CLAUDE\.md:[0-9]+: .*The full shape is `info` in `backlog-board-2\.md`' '^    scripts/test-backlog-info\.sh:[0-9]+: '
  opposite "a check ID moved to another part: X08 from build-standards-2.md to build-standards.md" 'grep "^\*\*X08\*\* " '"$REF"'/build-standards-2.md >> '"$REF"'/build-standards.md; grep -v "^\*\*X08\*\* " '"$REF"'/build-standards-2.md > w && mv w '"$REF"'/build-standards-2.md' 'check "X08" left build-standards-2\.md, now in build-standards\.md'
  opposite "a mapped heading removed" 'grep -vxF "### Supported Scanners" '"$REF"'/ship-it-guide-2.md > w && mv w '"$REF"'/ship-it-guide-2.md' 'heading "Supported Scanners" left ship-it-guide-2\.md, gone'
  opposite "the third of three Project Structure headings in guardrails-2.md moved to guardrails.md" 'awk "\$0 == \"### Project Structure\" && ++n == 3 { next } 1" '"$REF"'/guardrails-2.md > w && mv w '"$REF"'/guardrails-2.md; echo "### Project Structure" >> '"$REF"'/guardrails.md' \
    'heading "Project Structure" left guardrails-2\.md \(1 of 3\), now in guardrails-2\.md \(2\), guardrails\.md'
  opposite "a section map of comments only" 'grep "^#" '"$MAP"' > w && mv w '"$MAP" \
    'backlog-board-3\.md has no line in scripts/references-section-map\.txt: rewrite the map with bash scripts/test-references-load\.sh --write-map' '!^FAIL a section moved'
  opposite "the guardrails lines cut from the section map" 'grep -v "^guardrails[[:space:]]" '"$MAP"' > w && mv w '"$MAP" 'guardrails-2\.md has no line in scripts/references-section-map\.txt' '!^FAIL a section moved'
  opposite "a new split family the section map does not hold (zz.md and zz-2.md)" 'printf "# Zz\n\n## Alpha\n" > '"$REF"'/zz.md; printf "# Zz part 2\n\n## Beta\n" > '"$REF"'/zz-2.md' 'zz-2\.md has no line in scripts/references-section-map\.txt'
  opposite "one section line cut from the map by hand, no heading moved" 'grep -vx "ship-it-guide[[:space:]]heading[[:space:]]Supported Scanners[[:space:]]ship-it-guide-2.md" '"$MAP"' > w && mv w '"$MAP" \
    'scripts/references-section-map\.txt says it has [0-9]+ sections but has [0-9]+ section lines: rewrite the map with bash scripts/test-references-load\.sh --write-map'
  opposite "a section map with no count line" 'grep -v "^# sections: " '"$MAP"' > w && mv w '"$MAP" 'scripts/references-section-map\.txt has no "# sections: N" line'
  opposite "a second count line that matches a hand-cut map, then a move" 'grep -v "[[:space:]]\`dispatch \[--dry-run\]\`[[:space:]]" '"$MAP"' > w && mv w '"$MAP"'; echo "# sections: 617" >> '"$MAP"'; '"$MOVE" \
    'scripts/references-section-map\.txt has 2 "# sections: N" lines'
  opposite "a missing section map" 'rm '"$MAP" 'no scripts/references-section-map\.txt: write it with bash scripts/test-references-load\.sh --write-map' '!^FAIL a section moved' '!^Traceback'
  opposite "a part the section map names that is gone" 'rm '"$REF"'/ship-it-guide-2.md' 'ship-it-guide-2\.md is in scripts/references-section-map\.txt but does not exist' '!^FAIL a section moved' '!^Traceback'
  copy; ( cd "$T/r" && eval "$MOVE" )
  if bash "$T/r/scripts/$(basename "$SELF")" --write-map > "$T/out" 2>&1 && grep -cE "$LEFT" "$T/out" > /dev/null && grep -cE "$SKILL_LINE" "$T/out" > /dev/null && bash "$SELF" "$T/r" > /dev/null 2>&1
  then ok "--write-map after a move prints what to read, then rewrites the map, and the copy passes"
  else bad "not caught: --write-map after a move printed nothing to read, failed, or left the map unwritten"; fi
  copy
  if ( cd "$T/r" && bash "$SELF" . --write-map ) > "$T/out" 2>&1 || ! grep -c '^usage: ' "$T/out" > /dev/null
  then bad "not caught: an argument list the test does not know (. --write-map)"; else ok "caught: an argument list the test does not know (. --write-map) is refused"; fi
  copy; echo "## A section added after the map was written" >> "$T/r/$REF/backlog-board-3.md"
  if bash "$SELF" "$T/r" > /dev/null 2>&1; then ok "a heading added to a part passes until the map is rewritten"; else bad "a heading added to a part fails"; fi
fi
exit "$fail"
