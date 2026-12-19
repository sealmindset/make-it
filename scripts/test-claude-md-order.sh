#!/usr/bin/env bash
# E02-S19: catch-up (S10-S13) keeps a CLAUDE.md's intro text together with its title.
# E02-S129: the right-question section (S16) sits after keep-the-human and before `## Learnings`.
# Contract these checks pin (build-standards.md S10-S13 and S16, as an agent reads them):
#   - S13 puts the canary directly before the file's first `## ` heading (at the end of the file if it has none),
#     so a `/init`-style intro under the `#` title stays with the title.
#   - The end layout is the same in every order -- S13 first or last, S10-S12 and S16 in any order: title, intro
#     text, canary, muddy-water, keep-the-human, right-question, `## Learnings`, then the file's other sections in
#     their old order. Build step h's template, filled in, is that layout.
#   - A second run changes nothing.
#   - S16 fails on a CLAUDE.md whose right-question section is missing, reworded or after `## Learnings` (S11 on one
#     above the muddy-water section), and the fixes end in the layout above; right-question.md's block is the owner's
#     text (its SHA-256 is pinned here), and make-it's own CLAUDE.md holds that block once, byte for byte, between
#     its first `## Key Principles` list and `## /try-it`.
#   - No check deletes a line the person wrote (S13 says it once for S10-S16; modelled here for S11, S12 and S16):
#     their lines under a carried section stay, in order, directly after its block, whether the section is moved,
#     replaced or left in place. A `## ` heading that begins `An off-subject answer is "didn't run"` is the
#     right-question section, whatever follows on the line; S16's fix puts the reference's heading in its place.
#   - S13's, S14's and S16's lines are pinned whole, once, in Structure & Configuration; each skill and reference
#     that carries the right-question section (make-it step h and build-verify, resume-it's catch-up, retrofit-it's
#     verify, guardrails 16c, learnings.md) names it, each with a control; 16c and right-question.md's "The check
#     (S16)" are pinned whole too.
#   - Second review (E02-S129): S10 moves a `## Learnings` heading with the person's lines under it; S16's heading
#     rule needs `An off-subject answer is "didn't run"` (a person's own `## An off-subject answer is ...` section
#     is left alone); text added to the end of a block line is kept as its own line after the block; a line after
#     the block that repeats one of the block's lines is not the person's and fails S16's check.
# How the checks are modelled: the script reads each check's placement wording from build-standards.md and maps
# it to one insertion rule; wording it doesn't recognise fails, so a reworded check is re-modelled, never assumed.
# The S13-last orders model an agent that runs S10-S12 and S16 before S13 although S13 says to run it first: while the
# file has no canary yet, "the canary's heading" is read as the spot S13's wording gives the canary.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"; cd "$root"
# The whole run's stderr is caught; the last check fails on any of it (a Python error reads as a pass otherwise).
ERRF="$(mktemp)"; exec 4>&2 2>"$ERRF"; trap 'cat "$ERRF" >&4; rm -f "$ERRF"' EXIT
fail=0

python3 - .claude/make-it/references/build-standards.md .claude/commands/make-it.md \
  .claude/commands/resume-it.md .claude/commands/retrofit-it.md .claude/make-it/references/guardrails.md \
  .claude/make-it/references/guardrails-2.md .claude/make-it/references/learnings.md \
  .claude/make-it/references/muddy-water.md .claude/make-it/references/human-in-the-loop.md \
  .claude/make-it/references/build-standards-2.md .claude/make-it/references/right-question.md CLAUDE.md <<'PY' || fail=1
import hashlib, itertools, os, re, sys
bs_path, makeit_path, resume_path, retrofit_path, guard_path, guard2_path, learn_path = sys.argv[1:8]
muddy_path, human_path, bs2_path, right_path, root_md_path = sys.argv[8:13]
failed = False
def check(name, cond, why=""):
    global failed
    print(("ok   " if cond else "FAIL ") + name)
    if not cond:
        failed = True
        if why: print("  " + why)

# build-standards.md and its -2 part, read as one: a check is found, and counted once, in either part
bs = "".join(open(p, encoding="utf-8").read() for p in (bs_path, bs2_path)).splitlines()
def para(cid):
    hits = [l for l in bs if l.startswith(f"**{cid}** ")]
    return hits[0] if len(hits) == 1 else ""
S10, S11, S12, S13, S16 = (para(c) for c in ("S10", "S11", "S12", "S13", "S16"))
check("build-standards holds S16 once", S16 != "")

def copy_block(path):  # the fenced block under "## Section -- copy exactly"
    L = open(path, encoding="utf-8").read().splitlines()
    i = L.index("## Section -- copy exactly")
    a = L.index("```markdown", i) + 1
    return L[a:L.index("```", a)]
MUDDY, HUMAN = copy_block(muddy_path), copy_block(human_path)
check("right-question.md exists", os.path.isfile(right_path))
if not os.path.isfile(right_path) or not S16:
    sys.exit(1)
RIGHT = copy_block(right_path)
# the owner's copy (2026-12-19), word for word: a reworded reference fails here
OWNER_SHA = "25f5bbe4cc0b5f6ea6a95bcd6bafe13adbc0b95db4c1729d7581c33b8bd2f91a"
check("right-question.md's block is the owner's text, word for word",
      hashlib.sha256("\n".join(RIGHT).encode("utf-8")).hexdigest() == OWNER_SHA)
# make-it's own CLAUDE.md carries the block itself, once, byte for byte, after the first ## Key Principles list
def holds_once(L):  # the block appears once as whole lines, and sits between ## Key Principles and ## /try-it
    at = [k for k in range(len(L) - len(RIGHT) + 1) if L[k:k + len(RIGHT)] == RIGHT]
    if len(at) != 1 or L.count(RIGHT[0]) != 1 or "## Key Principles" not in L or "## /try-it" not in L: return False
    return L.index("## Key Principles") < at[0] < L.index("## /try-it")
ROOT_MD = open(root_md_path, encoding="utf-8").read().splitlines()
check("make-it's own CLAUDE.md holds right-question.md's block once, byte for byte, before ## /try-it",
      holds_once(ROOT_MD))
check("control: a reworded copy in make-it's own CLAUDE.md fails",
      not holds_once([l.replace("never a verdict", "usually a verdict") for l in ROOT_MD]))

# S13, S14 and S16, each pinned whole, once, in Structure & Configuration (a changed sentence fails until this
# test is updated too)
WHOLE = {"S13": "**S13** [Tier 0] [FIX] **Instruction-drift canary in CLAUDE.md** -- A root `CLAUDE.md` exists and its first section is `## Canary — instruction-drift check (highest priority)`. Fix: no `CLAUDE.md` → create it with only the `# Project instructions` title and the canary section from `make-it.md` Build step h (S10-S12 and S16 add the rest); `CLAUDE.md` without the canary → insert that section directly before the file's first `## ` heading, so the `#` title and any text under it stay together on top (at the end of the file if it has no `## ` heading), or move it there if it sits lower down. Fill `[BUILDER_NAME]` from `builder_name` in app-context.json; empty or absent → step h's `🐤 canary ok` fallback. Leave every other line untouched. Run it before S10-S12 and S16: all five write `CLAUDE.md`, and so does S14 (S14 last), and S10-S12 and S16 place their sections after the canary. In any order, they end as a fresh build has them -- canary, muddy-water, keep-the-human, right-question, `## Learnings` -- with the file's other sections after, in their old order. A block that S10-S12 and S16 move takes the blank line before it along, so none is left behind. No check that writes `CLAUDE.md` deletes a line the person wrote: a line of theirs under a section S10-S16 carry stays in the file, in its order, directly after that section's own block, whether the section is moved, replaced or left in place.",
         "S14": '**S14** [Tier 0] [FIX] **Which make-it skill, when, in CLAUDE.md** -- In `CLAUDE.md`, the section `## Which make-it skill, when` appears once, directly after the `## Learnings` section that holds the `@LEARNINGS.md` import (it is the next `## ` heading after that one), and reads word for word as the "Section -- copy exactly" block of `skill-triggers.md`, with any lines of the person\'s own after the block. Fix, with S10-S13 and S16 as one change and S14 last: missing → insert the block directly before the next `## ` heading after that `## Learnings` section, with one blank line before it and one after it (at the end of the file if there is no such heading: one blank line before it, and the file ends with the block); an older or reworded copy → replace it with the block; a second copy → remove it; a copy anywhere else → move it there. Nothing else in the file changes: a line of the person\'s own after the block stays, as S13 says. In the catch-up list it is one plain line, "instructions that help me pick the right tool for each job", applied or left like any other [FIX] gap.',
         "S16": '**S16** [Tier 0] [FIX] **An off-subject answer is "didn\'t run", in CLAUDE.md** -- In `CLAUDE.md`, the next `## ` heading after the canary\'s heading, stepping past the muddy-water heading if it comes first and then past the keep-the-human heading if it comes next, is `## An off-subject answer is "didn\'t run" — the right-question principle`, that section appears once, and it reads word for word as the "Section -- copy exactly" block of `right-question.md`, with any lines of the person\'s own after the block. A `## ` heading that begins `An off-subject answer is "didn\'t run"` is this section, whatever follows on the line. Fix: put that block directly before that next heading (at the end of the file if there is none): insert it word for word if it is missing, replace a reworded copy with it (its heading too), or move it there unchanged if it sits anywhere else. A line that is the person\'s own (it is not a changed form of one of the block\'s lines) is kept after the block, as S13 says, and so is text the person added to the end of one of the block\'s own lines, as its own line after the block. Never leave two copies and never reword the block; leave every other line untouched.'}
def whole_once(lines, cid, want):
    if lines.count(want) != 1 or "## Structure & Configuration" not in lines: return False
    n, a = lines.index(want), lines.index("## Structure & Configuration")
    e = next((k for k in range(a + 1, len(lines)) if lines[k].startswith("## ")), len(lines))
    return a < n < e
for cid, want in WHOLE.items():
    check(f"build-standards holds {cid} exactly, once, in Structure & Configuration", whole_once(bs, cid, want))
for cid, old, new in (("S16", "[Tier 0] [FIX]", "[Tier 0] [WARN]"), ("S16", "that section appears once, ", ""),
                      ("S13", "right-question, ", ""), ("S14", "S10-S13 and S16 as one change", "S10-S13 as one change")):
    check(f"control: {cid} with {old!r} made {new!r} fails",
          not whole_once([l.replace(old, new, 1) if l == WHOLE[cid] else l for l in bs], cid, WHOLE[cid]))

# every carrier of the right-question section names it (and its place), each with a control
def flat(*paths): return " ".join(l.strip() for p in paths for l in open(p, encoding="utf-8").read().splitlines())
CARRY = {
    "make-it step h names the section and its place": (makeit_path, [
        "Replace `[RIGHT_QUESTION_SECTION]` with the \"Section -- copy exactly\" block from "
        "`~/.claude/make-it/references/right-question.md`, word for word (Tier 0 guardrail \"An off-subject answer "
        "is 'didn't run'\"; build-standards check S16). It sits after the keep-the-human section and before the "
        "Learnings import."], ("after the keep-the-human section and before the Learnings import", "after the Learnings import")),
    "make-it build-verify names it in S01-S16": (makeit_path, [
        "- **S01-S16**: Structure & configuration (project files, .env, stubs, secrets, README, learnings, the "
        "settle-filter-verify, keep-the-human-able-to-notice, right-question and which-skill-when sections)"],
        ("right-question and ", "")),
    "resume-it's catch-up names the section": (resume_path, [
        "+ the `## An off-subject answer is \"didn't run\"` section after it (S16; copy it from `right-question.md`, "
        "and replace a reworded copy with it)"], ("(S16; copy it from `right-question.md`", "(copy it from `right-question.md`")),
    "resume-it's catch-up lists S16 in the single CLAUDE.md change": (resume_path, [
        "S13, S10, S11, S12, S16 and S14 all write the same file, `CLAUDE.md`"], ("S12, S16 and S14", "S12 and S14")),
    "retrofit-it's verify names it in S01-S16": (retrofit_path, [
        "- **S01-S16**: Structure & configuration (incl. the settle-filter-verify, keep-the-human-able-to-notice, "
        "right-question and which-skill-when sections in CLAUDE.md, and the project specialist record)"],
        ("right-question and ", "")),
    "guardrails item 16c exists and names it": ((guard_path, guard2_path), [
        "16c. **An off-subject answer is \"didn't run\", in `CLAUDE.md`** -- Every project's `CLAUDE.md` carries the "
        "right-question principle, word for word from `right-question.md`, right after the keep-the-human section:",
        "build-standards check S16 adds it to existing ones through /resume-it and /retrofit-it."],
        ("16c. **An off-subject answer is", "16c. **An unchecked answer is")),
    "guardrails item 16c reads whole as pinned": ((guard_path, guard2_path), ['16c. **An off-subject answer is "didn\'t run", in `CLAUDE.md`** -- Every project\'s `CLAUDE.md` carries the right-question principle, word for word from `right-question.md`, right after the keep-the-human section: a check that works by asking (a model, a helper, a tool, a search, a script) has three results, passed, failed and didn\'t run; ask a question with a known right answer through the same path first; read the answer against the question before reading it for the result; an answer about something else is "didn\'t run", never a pass, a fail or a sign of either; then get a real answer, or report the thing as unchecked. Written at Build (step h) for new projects; build-standards check S16 adds it to existing ones through /resume-it and /retrofit-it.'],
        ("never a pass, a fail", "usually a fail")),
    "right-question.md's \"The check (S16)\" reads whole as pinned": (right_path, ['## The check (S16)  In `CLAUDE.md`, the next `## ` heading after the canary\'s heading, stepping past the muddy-water heading if it comes first and then past the keep-the-human heading if it comes next, is `## An off-subject answer is "didn\'t run" — the right-question principle`, that section appears once, and it reads word for word as the block above, with any lines of the person\'s own after the block. A `## ` heading that begins `An off-subject answer is "didn\'t run"` is this section, whatever follows on the line. Otherwise → put the block above directly before that next heading (at the end of the file if there is none): insert it if it is missing, replace a reworded copy with it (its heading too), or move it there unchanged if it sits anywhere else. A line that is the person\'s own (it is not a changed form of one of the block\'s lines) is kept after the block, and so is text the person added to the end of one of the block\'s own lines, as its own line after the block. Never leave two copies. Leave every other line of `CLAUDE.md` untouched.'],
        ('begins `An off-subject answer is "didn\'t run"`', "begins `An off-subject answer is`")),
    "learnings.md puts the Learnings import after it": (learn_path, [
        "heading, right after the right-question section)"], ("right after the right-question section", "right after the keep-the-human section")),
}
for name, (path, phrases, (old, new)) in CARRY.items():  # guardrails.md and its -2 part, read as one
    text = flat(*path) if isinstance(path, tuple) else flat(path)
    check(name, all(ph in text for ph in phrases))
    bent = text.replace(old, new, 1)
    check(f"control: {name} -- fails with {old!r} made {new!r}", bent != text and not all(ph in bent for ph in phrases))
mk = open(makeit_path, encoding="utf-8").read().splitlines()
a = mk.index("      ## Canary — instruction-drift check (highest priority)")
b = mk.index("      [MUDDY_WATER_SECTION]", a)
CANARY = [l[6:] for l in mk[a:b]]
while CANARY and not CANARY[-1]: CANARY.pop()
CANARY = [l.replace("[BUILDER_NAME]", "Sam") for l in CANARY]
LEARN = ["## Learnings", "", "@LEARNINGS.md"]
CH, MH, HH, RH = CANARY[0], MUDDY[0], HUMAN[0], RIGHT[0]

# --- read the placement wording ---
m = re.search(r"`CLAUDE\.md` without the canary → (.*?), or move it there if it sits lower down", S13)
clause = m.group(1) if m else ""
if clause == "insert that section right after the file's `#` title (at the very top if it has none)":
    S13_RULE = "after-title"
elif ("directly before the file's first `## ` heading" in clause
      and "(at the end of the file if it has no `## ` heading)" in clause):
    S13_RULE = "before-first-h2"
else:
    S13_RULE = None
check("S13's placement wording is one the model knows", S13_RULE is not None, f"S13 clause: {clause!r}")
NEXT = "the next `## ` heading after the canary's heading"
known = (NEXT in S11 and "(at the end of the file if there is none)" in S11
         and NEXT + ", stepping past the muddy-water heading if it comes first," in S12
         and NEXT + ", stepping past the muddy-water heading if it comes first and then past the keep-the-human "
             "heading if it comes next," in S16
         and "(at the end of the file if there is none)" in S16
         and "That heading is the next `## ` heading after the canary's heading, stepping past the muddy-water "
             "heading if it comes first, then past the keep-the-human heading if it comes next, and then past the "
             "right-question heading if it comes next." in S10
         and "A block that S10-S12 and S16 move takes the blank line before it along" in S13)
check("S10-S12's and S16's placement wording (next heading after the canary's) is the one the model knows", known)
WORD = "reads word for word as the \"Section -- copy exactly\" block of `right-question.md`"
check("S16 says the section reads word for word as right-question.md's block, and a reworded copy is replaced",
      WORD in S16 and "replace a reworded copy with it" in S16, f"S16: {S16[:200]!r}")
if S13_RULE is None or not known:
    sys.exit(1)
# the rules item 1 and 2 of the review added, each modelled only while its wording is there (else the old rule)
KEEP_OWN = ("No check that writes `CLAUDE.md` deletes a line the person wrote: a line of theirs under a section "
            "S10-S16 carry stays in the file, in its order, directly after that section's own block, whether the "
            "section is moved, replaced or left in place." in S13
            and "A line that is the person's own (it is not a changed form of one of the block's lines) is kept "
                "after the block, as S13 says" in S16)
WIDE = "A `## ` heading that begins `An off-subject answer is` is this section, whatever follows on the line." in S16
NARROW = ("A `## ` heading that begins `An off-subject answer is \"didn't run\"` is this section, whatever follows on "
          "the line." in S16)
ANY_TAIL = (WIDE or NARROW) and "replace a reworded copy with it (its heading too)" in S16
SPLIT = ("and so is text the person added to the end of one of the block's own lines, as its own line after the "
         "block." in S16)
KEEP_LEARN = ("An `@LEARNINGS.md` line anywhere else is moved there, never copied, and a `## Learnings` heading it "
              "sits under goes with it, with any lines of the person's own under that heading, as S13 says." in S10)
check("S13 and S16 say the person's own lines are kept after the block", KEEP_OWN)
check("S16 says a heading that begins `An off-subject answer is \"didn't run\"` is this section, and the fix puts "
      "its heading back", NARROW and ANY_TAIL)
check("S16 says text added to the end of one of the block's lines is kept, as its own line after the block", SPLIT)
check("S10 moves a `## Learnings` heading with the person's lines under it, as S13 says", KEEP_LEARN)

# --- the five checks, as modelled ---
# a heading that begins this way is the right-question section (the wording in S16 decides how much must match)
RPFX = "## An off-subject answer is \"didn't run\"" if NARROW else "## An off-subject answer is"
def same(l, head): return l == head or (ANY_TAIL and head == RH and l.startswith(RPFX))
def heads(L): return [i for i, l in enumerate(L) if l.startswith("## ")]
def remove(L, head):  # every copy of the section, and the blank line before it
    while head in L:
        i = L.index(head)
        j = next((k for k in heads(L) if k > i), len(L))
        while j > i + 1 and not L[j - 1]: j -= 1
        if i > 0 and not L[i - 1]: i -= 1
        L = L[:i] + L[j:]
    return L
def insert_before(L, i, block):
    if i is None:  # the end of the file
        while L and not L[-1]: L = L[:-1]
        return L + ([""] if L else []) + block
    return L[:i] + block + [""] + L[i:]
def s13_spot(L):
    if S13_RULE == "after-title":
        t = next((k for k, l in enumerate(L) if l.startswith("# ")), None)
        return 0 if t is None else t + 1
    h = heads(L)
    return h[0] if h else None
def anchor(L, skip):  # the next ## heading after the canary's, stepping past `skip` in order
    if CH in L: start = L.index(CH) + 1
    else:
        sp = s13_spot(L); start = len(L) if sp is None else sp
    i = next((k for k in heads(L) if k >= start), None)
    for s in skip:
        if i is not None and same(L[i], s): i = next((k for k in heads(L) if k > i), None)
    return i
def tidy(lines):  # no blank line at either end, none doubled
    out = []
    for l in lines:
        if l or (out and out[-1]): out.append(l)
    while out and not out[-1]: out.pop()
    return out
def take(L, head, block):  # every copy of the section out (and the blank line before it); returns the person's lines
    n, theirs_not = len(block), {l for l in block if l}  # a repeat of a block line is not the person's own
    own = []  # their lines: text added to the end of a block line, then everything past the block's n lines
    while any(same(l, head) for l in L):
        i = next(k for k, l in enumerate(L) if same(l, head))
        j = next((k for k in heads(L) if k > i), len(L))
        while j > i + 1 and not L[j - 1]: j -= 1
        added = [c[len(b):].strip() for c, b in zip(L[i + 1:i + n], block[1:]) if b and c != b and c.startswith(b)]
        mine = tidy((added if SPLIT else []) + [""] + [l for l in L[i + n:j] if l not in theirs_not])
        if mine and KEEP_OWN: own += ([""] if own else []) + mine
        if i > 0 and not L[i - 1]: i -= 1
        L = L[:i] + L[j:]
    return L, own
def with_own(block, own): return block + ([""] + own if own else [])
def s13(L):
    h = heads(L)
    if h and L[h[0]] == CH and L.count(CH) == 1: return L
    L = remove(L, CH)
    sp = s13_spot(L)
    if S13_RULE == "after-title" and sp:  # right after the title line
        return L[:sp] + [""] + CANARY + L[sp:]
    if S13_RULE == "after-title":
        return CANARY + [""] + L
    return insert_before(L, sp, CANARY)
def section_check(head, block, skip):
    def run(L):
        i = anchor(L, skip)
        if i is not None and L[i] == head and L.count(head) == 1: return L
        L, own = take(L, head, block)
        return insert_before(L, anchor(L, skip), with_own(block, own))
    return run
s11 = section_check(MH, MUDDY, [])
s12 = section_check(HH, HUMAN, [MH])
def body(L, head):  # the section from its heading to the next ## heading, trailing blank lines left out
    i = L.index(head)
    j = next((k for k in heads(L) if k > i), len(L))
    while j > i + 1 and not L[j - 1]: j -= 1
    return L[i:j]
def s16_ok(L):  # S16's check: in place, once, word for word (the person's own lines may follow the block)
    i = anchor(L, [MH, HH])
    if i is None or L[i] != RH or sum(same(l, RH) for l in L) != 1: return False
    b = body(L, RH)
    if not KEEP_OWN: return b == RIGHT
    return b[:len(RIGHT)] == RIGHT and not any(l and l in RIGHT for l in b[len(RIGHT):])  # a repeat is not theirs
def s16(L):
    if s16_ok(L): return L
    L, own = take(L, RH, RIGHT)
    return insert_before(L, anchor(L, [MH, HH]), with_own(RIGHT, own))
def s10(L):
    i = anchor(L, [MH, HH, RH])
    if i is not None and L[i:i + 3] == LEARN and L.count("@LEARNINGS.md") == 1 and L.count("## Learnings") == 1: return L
    own = []  # the person's lines under a `## Learnings` heading go with it (while S10 says so)
    for k in [k for k, l in enumerate(L) if l == "## Learnings" and KEEP_LEARN]:
        j = next((h for h in heads(L) if h > k), len(L))
        mine = tidy([l for l in L[k + 1:j] if l != "@LEARNINGS.md"])
        if mine: own += ([""] if own else []) + mine
    L = [l for l in remove(L, "## Learnings") if l != "@LEARNINGS.md"]
    return insert_before(L, anchor(L, [MH, HH, RH]), with_own(LEARN, own))
CHECKS = {"S10": s10, "S11": s11, "S12": s12, "S13": s13, "S16": s16}
ORDERS = [("S13",) + p for p in itertools.permutations(("S10", "S11", "S12", "S16"))] + \
         [p + ("S13",) for p in itertools.permutations(("S10", "S11", "S12", "S16"))]
def run(L, order):
    for c in order: L = CHECKS[c](L)
    return L
def first_diff(got, want):
    for k, (g, w) in enumerate(zip(got, want)):
        if g != w: return f"line {k + 1}: got {g[:70]!r}, want {w[:70]!r}"
    return f"length: got {len(got)} lines, want {len(want)}"

# --- fixtures: start file, and the layout every order must end in ---
TITLE = ["# CLAUDE.md", ""]
INTRO = ["This file provides guidance to Claude Code (claude.ai/code) when working with code in this",
         "repository.", ""]
OLD = ["## Commands", "", "- `npm test` runs the tests.", "", "## Architecture", "",
       "A Next.js frontend over a FastAPI backend."]
NEW = CANARY + [""] + MUDDY + [""] + HUMAN + [""] + RIGHT + [""] + LEARN
OLD_CANARY = OLD[:4] + CANARY + [""] + OLD[4:]  # an older catch-up left the canary between two old sections
LAYOUT = ("title, intro, canary, muddy-water, keep-the-human, right-question, Learnings, then ## Commands and "
          "## Architecture")
# an older project's CLAUDE.md with every section but right-question, and the ways a check must catch it
BEFORE_S16 = CANARY + [""] + MUDDY + [""] + HUMAN + [""] + LEARN
REWORDED = [l.replace("never a verdict", "usually a verdict") for l in RIGHT]
CONTROLS = [  # (name, start, the check that must fail on it)
    ("control: the right-question section missing", TITLE + INTRO + BEFORE_S16 + [""] + OLD, "S16"),
    ("control: the right-question section reworded", TITLE + INTRO + CANARY + [""] + MUDDY + [""] + HUMAN + [""]
     + REWORDED + [""] + LEARN + [""] + OLD, "S16"),
    ("control: the right-question section after ## Learnings", TITLE + INTRO + BEFORE_S16 + [""] + RIGHT + [""]
     + OLD, "S16"),
    # here S16's own spot is right (the next heading after the canary); S11 finds muddy-water out of place
    ("control: the right-question section before the muddy-water section", TITLE + INTRO + CANARY + [""] + RIGHT
     + [""] + MUDDY + [""] + HUMAN + [""] + LEARN + [""] + OLD, "S11"),
    ("control: the right-question heading typed with a plain hyphen", TITLE + INTRO + CANARY + [""] + MUDDY + [""]
     + HUMAN + [""] + [RH.replace(" — ", " - ")] + RIGHT[1:] + [""] + LEARN + [""] + OLD, "S16"),
    ("control: the right-question heading with a date on the end", TITLE + INTRO + CANARY + [""] + MUDDY + [""]
     + HUMAN + [""] + [RH + " (Rob, 2026-12-19)"] + RIGHT[1:] + [""] + LEARN + [""] + OLD, "S16"),
    ("control: the block followed by its own last line again", TITLE + INTRO + CANARY + [""] + MUDDY + [""] + HUMAN
     + [""] + RIGHT + ["", RIGHT[-1]] + [""] + LEARN + [""] + OLD, "S16"),
    ("control: the block followed by its whole body again, without the heading", TITLE + INTRO + CANARY + [""]
     + MUDDY + [""] + HUMAN + [""] + RIGHT + [""] + RIGHT[2:] + [""] + LEARN + [""] + OLD, "S16"),
]
# the person's own lines under a carried section (the review's input first): kept, in order, after the block
NOTE = ["Our own note: the nightly triage job is the one that went off-subject in March."]
MNOTE, HNOTE = ["Our muddy note: CI flakes on Mondays."], ["Our human note: Dana signs off on billing."]
def fresh_with(m=(), h=(), r=(), l=()):
    return (TITLE + INTRO + CANARY + [""] + with_own(MUDDY, list(m)) + [""] + with_own(HUMAN, list(h)) + [""]
            + with_own(RIGHT, list(r)) + [""] + with_own(LEARN, list(l)) + [""] + OLD)
PL = ["Learnings are reviewed with Dana on the first Monday of the month."]
OWNSEC = ["## An off-subject answer is common in our nightly job", "", "- The triage job answered about another repo on 3 March.",
          "- Check the repo name in its first line."]
R4 = RIGHT.index("   neither works, the thing stays unchecked and the report says so.")
CLAUSED = RIGHT[:R4] + [RIGHT[R4] + " Here that means the staging replay."] + RIGHT[R4 + 1:]
FRESH_RQ = TITLE + INTRO + CANARY + [""] + MUDDY + [""] + HUMAN + [""] + RIGHT + [""]
OWN = [
    ("the person's line under the right-question section (the review's input)", fresh_with(r=NOTE), fresh_with(r=NOTE)),
    ("the person's line under a right-question section after ## Learnings",
     TITLE + INTRO + BEFORE_S16 + [""] + with_own(RIGHT, NOTE) + [""] + OLD, fresh_with(r=NOTE)),
    ("the person's line under a reworded right-question section",
     TITLE + INTRO + CANARY + [""] + MUDDY + [""] + HUMAN + [""] + with_own(REWORDED, NOTE) + [""] + LEARN + [""]
     + OLD, fresh_with(r=NOTE)),
    ("the person's line under a muddy-water section after ## Learnings",
     TITLE + INTRO + CANARY + [""] + HUMAN + [""] + RIGHT + [""] + LEARN + [""] + with_own(MUDDY, MNOTE) + [""] + OLD,
     fresh_with(m=MNOTE)),
    ("the person's line under a keep-the-human section above muddy-water",
     TITLE + INTRO + CANARY + [""] + with_own(HUMAN, HNOTE) + [""] + MUDDY + [""] + RIGHT + [""] + LEARN + [""] + OLD,
     fresh_with(h=HNOTE)),
    ("the person's line under a keep-the-human section after ## Learnings",
     TITLE + INTRO + CANARY + [""] + MUDDY + [""] + RIGHT + [""] + LEARN + [""] + with_own(HUMAN, HNOTE) + [""] + OLD,
     fresh_with(h=HNOTE)),
    ("the person's line under a `## Learnings` moved after ## Commands (the review's input)",
     FRESH_RQ + OLD[:4] + with_own(LEARN, PL) + [""] + OLD[4:], fresh_with(l=PL)),
    ("a person's own section headed `## An off-subject answer is common in our nightly job` is left alone",
     FRESH_RQ + LEARN + [""] + OWNSEC + [""] + OLD, FRESH_RQ + LEARN + [""] + OWNSEC + [""] + OLD),
    ("text added to the end of rule 4's last line, kept as its own line after the block",
     TITLE + INTRO + CANARY + [""] + MUDDY + [""] + HUMAN + [""] + CLAUSED + [""] + LEARN + [""] + OLD,
     fresh_with(r=["Here that means the staging replay."])),
    ("the person's text after a right-question section that ends the file",
     TITLE + INTRO + CANARY + [""] + MUDDY + [""] + HUMAN + [""] + LEARN + [""] + OLD + [""] + RIGHT + ["", "Deploys go out on Thursdays."],
     TITLE + INTRO + CANARY + [""] + MUDDY + [""] + HUMAN + [""] + with_own(RIGHT, ["Deploys go out on Thursdays."])
     + [""] + LEARN + [""] + OLD),
]
FIXTURES = [
    ("a /init-style file (title, 2-line intro, ## Commands, ## Architecture)", TITLE + INTRO + OLD,
     TITLE + INTRO + NEW + [""] + OLD, LAYOUT, ORDERS),
    ("a file with no intro under its title", TITLE + OLD, TITLE + NEW + [""] + OLD,
     "title, canary, muddy-water, keep-the-human, right-question, Learnings, then ## Commands and ## Architecture",
     ORDERS),
    ("a title and intro with no ## heading", TITLE + INTRO[:2], TITLE + INTRO + NEW,
     "title, intro, canary, muddy-water, keep-the-human, right-question, Learnings", ORDERS),
    ("a /init-style file whose canary sits lower down", TITLE + INTRO + OLD_CANARY,
     TITLE + INTRO + NEW + [""] + OLD, LAYOUT, ORDERS[:24]),  # a canary already there anchors S10-S16: S13 runs first
] + [(name, start, TITLE + INTRO + NEW + [""] + OLD, LAYOUT, ORDERS) for name, start, _ in CONTROLS] + \
    [(name, start, want, "the fresh layout, the person's lines kept after their block", ORDERS) for name, start, want in OWN]

# Build step h's template, filled in, is the layout every fix ends in
a = mk.index("      # Project instructions")
b = mk.index("      ```", a)
TPL = [l[6:] for l in mk[a:b]]
FILL = {"[MUDDY_WATER_SECTION]": MUDDY, "[HUMAN_LOOP_SECTION]": HUMAN, "[RIGHT_QUESTION_SECTION]": RIGHT}
FILLED = [x for l in TPL for x in FILL.get(l, [l.replace("[BUILDER_NAME]", "Sam")])]
WANT_TPL = ["# Project instructions", ""] + NEW + ["", "[SKILLS_SECTION]"]
check("Build step h writes canary, muddy-water, keep-the-human, right-question, then ## Learnings",
      FILLED == WANT_TPL, first_diff(FILLED, WANT_TPL))
MKFLAT = " ".join(l.strip() for l in mk)
check("Build step h fills [RIGHT_QUESTION_SECTION] from right-question.md, word for word, and names check S16",
      "Replace `[RIGHT_QUESTION_SECTION]` with the \"Section -- copy exactly\" block from "
      "`~/.claude/make-it/references/right-question.md`, word for word" in MKFLAT
      and "build-standards check S16" in MKFLAT)
check("S16 passes on a fresh layout", s16_ok(TITLE + INTRO + NEW + [""] + OLD))
for name, start, c in CONTROLS:  # a check fails when its fix would change the file
    check(f"{name}: {c}'s check fails on it", CHECKS[c](start) != start and (c != "S16" or not s16_ok(start)))

L = s13(TITLE + INTRO + OLD)
check("S13 alone on a /init-style file: title, intro, then the canary before ## Commands",
      L == TITLE + INTRO + CANARY + [""] + OLD, first_diff(L, TITLE + INTRO + CANARY + [""] + OLD))
for name, start, want, layout, orders in FIXTURES:
    for order in orders:
        got = run(start, order)
        check(f"{name}, order {'-'.join(order)}: {layout}", got == want, first_diff(got, want))
        again = run(got, order)
        check(f"{name}, order {'-'.join(order)}: a second run changes nothing", again == got, first_diff(again, got))
sys.exit(1 if failed else 0)
PY

if [ -s "$ERRF" ]; then echo "FAIL the whole run wrote nothing to stderr"; sed "s/^/  stderr: /" "$ERRF"; fail=1
else echo "ok   the whole run wrote nothing to stderr"; fi
[ "$fail" = 0 ] && echo "ALL PASSED" || { echo "SOME FAILED"; exit 1; }
