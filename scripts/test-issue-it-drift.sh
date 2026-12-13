#!/usr/bin/env bash
# E12-S16: make-it holds only wiring for /issue-it (git-operations.md, "## Watch the repo's issues (/issue-it)",
# the CLAUDE.md section "## /issue-it" and the README row), never a copy. This checks every /issue-it name that
# wiring uses against a copy of /issue-it, so a command, flag or warning renamed or dropped there fails here.
# Contract these checks pin:
#   - Read from the wiring text (a name added to it later is checked too):
#       each issue.py command written after `$I` in backticks (watch, repos, schedule status|on) -> a line of
#         issue.py's usage text, and main()'s dispatch for it: an `if cmd == "<name>"` whose first `return` is
#         `return cmd_<name>...(` (one rule for every subcommand; a second word must be on that dispatch);
#       each flag written alone in backticks or after `$I` (--trust-owner, --no-trust-owner) -> a usage line, and
#         main()'s `allowed` set for that usage line's command;
#       each `/issue-it <command> ...` the user is told to type (unwatch, off, on, watch, set ... permission restricted) -> a
#         row of the command file's help table with the same words (placeholders aside); when it has words after the
#         command, also issue.py's usage line for it, main()'s dispatch (same rule) taking its first word, and a line of
#         cmd_<command>() that tests that word with == and names the rest ("permission" ... "full");
#       each output string the wiring keys on (`prints "..."` / prints `...`: "is not yours", `off`) -> a print() line
#         in issue.py (a one-word string must be a whole literal there, "off" and not "... is off");
#       each double-quoted sentence with no [placeholder] or backtick (the steer line, "These people will be able...")
#         -> issue.py, word for word (comments stripped, so only text it can print counts; adjacent string literals
#         joined first);
#       each sentence quoted after "/issue-it's own words ... (`<name>.md`):", a list written "..." and "..." or
#         "...", "..." and "..." (backticks allowed) -> that reference of /issue-it, word for word (line breaks aside);
#         (`README.md`) is the README at the checkout's top, which an installed copy has not (noted; CI checks it);
#       the script path (`I=...`) -> the command file names its folder, and the copy has the script;
#       each /issue-it's `<name>.md` -> /issue-it has that reference (in its references folder);
#       each **<name>** row of `docs/<file>.md` (where the wiring points for /issue-it's own full list) -> that file
#         of the checkout has a table row by that name (an installed copy has no docs/: noted, CI checks it);
#       the curl install line -> the installer it names holds it word for word; each install.sh / install.ps1 named
#         -> the file is there; each github.com/<owner>/<repo> -> install.sh names that repo.
#   - Hard-coded: what make-it's own update step (install.sh / install.ps1, the /issue-it action) leans on in
#     /issue-it's two installers, outside comments: each still knows --check, still refuses with "changed or added
#     after it was installed" (the step tells a hand-changed file by it), and still copies VERSION into
#     issue-it-support (the step reads issue-it-support/VERSION for display), and CHANGELOG.md beside it (make-it.md's
#     update step reads it to say what is new).
#   - Hard-coded: what make-it tells people a watch does, read from issue.py by parsing it (never imported or run):
#     a new watch (cmd_watch()'s settings for a repo not yet watched) starts with permission full, merge_low_risk on,
#     merge_code_fixes off and members off; the line watch prints that starts with "watching " names the permission
#     ("permission: "; since 0.15.0 it is not always the last line);
#     cmd_set()'s permission branch never reads the --i-understand argument, so set <repo> permission restricted is
#     taken without it; cmd_repos() prints json.dumps of the repos it read and names no "permission" (it drops none).
#   - Hard-coded: a floor of names the extraction must find (FLOOR_* below), so a wiring rewrite the extractor no
#     longer reads fails instead of checking nothing. Exit codes are not checked: the test only reads text.
#   - scripts/issue-it-matched.txt records the version and commit the wiring was matched to; CLAUDE.md and the
#     README row name that version and that commit (a prefix of the recorded SHA). The copy must have a VERSION.
#     ISSUE_IT_SRC that is a git checkout must be at the recorded commit, and its VERSION must be the recorded one.
#     Any other copy with another VERSION is still checked, with one notice line; it fails only on a missing name.
#     ISSUE_IT_LATEST=1 ("latest", what CI runs against /issue-it's main, which every user gets at their next update):
#     a checkout at any commit; every check above runs except those two (commit and VERSION against the record), and
#     one notice line names both versions. Any other value of ISSUE_IT_LATEST is refused. Controls run only without it.
#     A failing latest run ends with one line that says what to do (HINT below).
# No check here can see a new side effect of a command make-it runs (/issue-it 0.15.0 made `watch` subscribe the person's
# GitHub account to the repo, so GitHub emails them about it, and nothing here saw it): that still takes a person
# reading /issue-it's changelog.
# Where the copy comes from: ISSUE_IT_SRC (a checkout of sealmindset/issue-it) if set; else the installed skill
# (~/.claude/commands/issue-it.md + ~/.claude/issue-it-support/); else "skipped", exit 0 -- but FAIL when CI is
# set (CI fetches the recorded commit and sets ISSUE_IT_SRC). It never runs /issue-it's code.
# Usage: [ISSUE_IT_LATEST=1] test-issue-it-drift.sh [ROOT]. With no ROOT (and not latest) it checks this repo, then
# proves each check fails on a planted fault. A tripwire for names and wording, not a proof of behavior.
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"; SELF="$root/scripts/$(basename "$0")"
R="${1:-$root}"
fail=0
ok()  { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }
GO="$R/.claude/make-it/references/git-operations.md"
MATCHED="$R/scripts/issue-it-matched.txt"
latest="${ISSUE_IT_LATEST:-}"
HINT="what to do: /issue-it's main no longer matches what make-it names or tells people; re-read the wiring against it, fix what changed, and move the record (scripts/issue-it-matched.txt, \"To bump it\")."
finish() { [ "$latest" = 1 ] && [ "$1" != 0 ] && echo "$HINT"; exit "$1"; }   # a failing latest run ends with HINT
case "$latest" in ""|1) ;; *) bad "ISSUE_IT_LATEST must be 1 or unset (got '$latest'): nothing was checked"; exit 1 ;; esac

# --- the copy of /issue-it to compare against ----------------------------------------------------------
if [ -n "${ISSUE_IT_SRC:-}" ]; then
  mode=checkout; SRC="$ISSUE_IT_SRC"
  CMD="$SRC/commands/issue-it.md"; PY="$SRC/support/scripts/issue.py"; VERF="$SRC/VERSION"
  INST="$SRC"; REFS="$SRC/support/references"
  for f in "$CMD" "$PY"; do [ -f "$f" ] || { bad "ISSUE_IT_SRC=$SRC holds no ${f#"$SRC"/}: not a checkout of /issue-it"; finish 1; }; done
  echo "ok   comparing with the checkout at $SRC"
elif [ -f "$HOME/.claude/commands/issue-it.md" ] && [ -f "$HOME/.claude/issue-it-support/scripts/issue.py" ]; then
  mode=installed; SUP="$HOME/.claude/issue-it-support"
  CMD="$HOME/.claude/commands/issue-it.md"; PY="$SUP/scripts/issue.py"; VERF="$SUP/VERSION"
  INST="$SUP"; REFS="$SUP/references"
  echo "ok   comparing with the installed /issue-it (~/.claude/commands/issue-it.md, ~/.claude/issue-it-support/)"
else
  if [ -n "${CI:-}" ]; then
    bad "no /issue-it to compare against, and CI is set: the workflow must fetch the recorded commit and set ISSUE_IT_SRC"
    exit 1
  fi
  echo "skipped: no /issue-it to compare against (set ISSUE_IT_SRC to a checkout of sealmindset/issue-it, or install it)"
  exit 0
fi

# --- what the wiring was matched to ----------------------------------------------------------------------
rec_ver="$(sed -n 's/^version: *//p' "$MATCHED" 2>/dev/null)"
rec_sha="$(sed -n 's/^commit: *//p' "$MATCHED" 2>/dev/null)"
if [[ "$rec_ver" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] && [[ "$rec_sha" =~ ^[0-9a-f]{40}$ ]]; then
  ok "scripts/issue-it-matched.txt records /issue-it $rec_ver at ${rec_sha:0:7}"
else
  bad "scripts/issue-it-matched.txt must hold 'version: X.Y.Z' and 'commit: <40 hex>' (got '$rec_ver', '$rec_sha')"
fi
have_ver="$(tr -d '[:space:]' < "$VERF" 2>/dev/null)"
[ -n "$have_ver" ] || bad "the copy has no VERSION ($VERF): it can't be told which /issue-it it is"
gitco=0
if [ "$mode" = checkout ] && top="$(git -C "$SRC" rev-parse --show-toplevel 2>/dev/null)" \
   && [ "$(cd "$top" && pwd -P)" = "$(cd "$SRC" && pwd -P)" ]; then
  gitco=1
  head_sha="$(git -C "$SRC" rev-parse HEAD 2>/dev/null)"
  if [ "$latest" = 1 ]; then
    echo "notice: latest: this /issue-it is ${have_ver:-unknown} (commit ${head_sha:0:7}), the wiring was matched to $rec_ver (commit ${rec_sha:0:7}); every name is checked, the recorded commit and version are not"
  else
  [ "$head_sha" = "$rec_sha" ] && ok "the checkout is at the recorded commit ${rec_sha:0:7}" \
    || bad "the checkout is at ${head_sha:-nothing}, not the recorded commit $rec_sha"
  fi
  if [ -n "$have_ver" ] && [ "$latest" != 1 ]; then
    [ "$have_ver" = "$rec_ver" ] && ok "the checkout's VERSION is $rec_ver, the recorded version" \
      || bad "the checkout's VERSION is $have_ver, not the recorded $rec_ver: the record's version and commit disagree"
  fi
fi
if [ "$gitco" = 0 ] && [ -n "$have_ver" ] && [ -n "$rec_ver" ] && [ "$have_ver" != "$rec_ver" ]; then
  older="$(printf '%s\n%s\n' "$have_ver" "$rec_ver" | sort -t. -k1,1n -k2,2n -k3,3n | head -n1)"
  [ "$older" = "$rec_ver" ] && how=newer || how=older
  echo "notice: this /issue-it is $have_ver, $how than the $rec_ver the wiring was matched to; the names are checked all the same"
fi

# --- every name the wiring uses, against the copy ----------------------------------------------------------
python3 -I - "$GO" "$R/CLAUDE.md" "$R/README.md" "$CMD" "$PY" "$INST" "$REFS" "$mode" "$rec_ver" "$rec_sha" <<'PY' || fail=1
import ast, io, os, re, sys, tokenize
go, claude, readme, cmdf, pyf, inst, refs, mode, rec_ver, rec_sha = sys.argv[1:11]
fail = 0
def ok(m): print(f"ok   {m}")
def bad(m):
    global fail; print(f"FAIL {m}"); fail = 1
def read(p):
    with open(p, encoding="utf-8") as f: return f.read()
def section(text, head):
    text = re.sub(r"<!--.*?-->", "", text, flags=re.S)        # text in a comment is never followed
    m = re.search(r"^" + re.escape(head) + r"\n(.*?)(?=^## |\Z)", text, flags=re.S | re.M)
    return m.group(1) if m else None

parts = {"git-operations.md": section(read(go), "## Watch the repo's issues (/issue-it)"),
         "CLAUDE.md": section(read(claude), "## /issue-it"),
         "the README row": next((l for l in read(readme).splitlines() if l.startswith("| `/issue-it` |")), None)}
for k, v in parts.items():
    if v is None: bad(f"no /issue-it wiring found in {k}")
W = re.sub(r"\s+", " ", " ".join(v for v in parts.values() if v))
spans = [s.replace("\\|", "|") for s in re.findall(r"`([^`]+)`", W)]

src = read(pyf)
def strip_comments(text):   # a sentence that is only in a # comment is never printed
    lines = text.splitlines(keepends=True)
    try:
        coms = [t for t in tokenize.generate_tokens(io.StringIO(text).readline) if t.type == tokenize.COMMENT]
    except (tokenize.TokenError, SyntaxError) as e:
        bad(f"issue.py could not be read as Python ({e})"); return text
    for t in reversed(coms):
        (r, a), (_, b) = t.start, t.end
        lines[r - 1] = lines[r - 1][:a] + lines[r - 1][b:]
    return "".join(lines)
code = strip_comments(src)
joined = re.sub(r"[\"']\s*\\?\n\s*[frbuFRBU]*[\"']", "", code)   # "a " \ <newline> "b"  ->  "a b"
usage = [l.strip()[len("issue.py "):] for l in src.split('"""', 2)[1].splitlines() if l.strip().startswith("issue.py ")]
main = code[code.find("\ndef main("):]
m = re.search(r"allowed = (\{.*?\})\.get\(", main, flags=re.S)
try: allowed = ast.literal_eval(m.group(1)) if m else None
except (ValueError, SyntaxError): allowed = None
if not isinstance(allowed, dict): bad("main()'s `allowed` flags could not be read"); allowed = {}
ml = main.splitlines()
def dispatch(name):   # each `if cmd == "<name>"` block whose first return calls cmd_<name>...(
    out = []
    for i, l in enumerate(ml):
        if re.search(r'\bif cmd == "' + re.escape(name) + '"', l):
            block = []
            for x in ml[i:]:
                block.append(x)
                if re.match(r"\s*return\b", x): break
            if re.search(r"return cmd_" + re.escape(name.replace("-", "_")) + r"\w*\(", block[-1]): out.append("\n".join(block))
    return out
def lit(toks): return [t for t in toks if not t.startswith(("<", "[", '"', "..."))]   # words, not placeholders
def fits(words, rows): return any(len(words) <= len(r) and all(w in r[i].split("|") for i, w in enumerate(words)) for r in rows)
cmdtext = read(cmdf)
help_rows = {}
for l in cmdtext.split("\n## help", 1)[-1].split("\n## ", 1)[0].splitlines():
    if l.startswith("| `/issue-it"):
        cell = re.split(r"(?<!\\)\|", l)[1]
        for i, s in enumerate(re.findall(r"`([^`]+)`", cell)):
            t = s.replace("\\|", "|").split()
            if i == 0: t = t[1:]
            if t: help_rows.setdefault(t[0], []).append(lit(t[1:]))

# issue.py commands and flags
pycmds, flags = [], []
for s in spans:
    m = re.search(r"\$I ([a-z][a-z_-]*(?: [a-z][a-z_-]*)*)", s)
    if m: pycmds.append(m.group(1).split()[:2])
    if m or re.fullmatch(r"--[a-z][a-z-]*", s): flags += re.findall(r"(?<![\w-])--[a-z][a-z-]*", s)
for c in sorted(set(map(tuple, pycmds))):
    name = " ".join(c)
    lines = [u for u in usage if u.split()[:1] == [c[0]]]
    in_usage = bool(lines) and (len(c) == 1 or any(re.search(r"(^|[\s|])" + re.escape(c[1]) + r"([\s|]|$)", " ".join(u.split()[1:2])) for u in lines))
    handled = dispatch(c[0])
    in_main = bool(handled) and (len(c) == 1 or any(f'"{c[1]}"' in b for b in handled))
    if in_usage and in_main: ok(f"issue.py {name}: in its usage text and dispatched to cmd_{c[0].replace('-', '_')}()")
    else: bad(f'issue.py has no command "{name}" (usage text: {"yes" if in_usage else "no"}, dispatched: {"yes" if in_main else "no"})')
for f in sorted(set(flags)):
    owners = sorted({u.split()[0] for u in usage if re.search(r"(?<![\w-])" + re.escape(f) + r"(?![\w-])", u)})
    missing = [c for c in owners if f not in allowed.get(c, ())]
    if owners and not missing: ok(f"issue.py flag {f}: in the usage text of {', '.join(owners)} and allowed for it")
    else: bad(f"issue.py has no flag {f} (usage text: {', '.join(owners) or 'no'}; not in main()'s allowed set for: {', '.join(missing) or ('-' if owners else 'any')})")

# /issue-it commands the user is told to type, with every word after the command
said = sorted({(m.group(1),) + tuple(lit(m.group(2).split())) for s in spans for m in [re.match(r"/issue-it ([a-z][a-z_-]*)(.*)$", s)] if m})
user = sorted({c[0] for c in said})
def body(name):
    i = code.find(f"\ndef cmd_{name}(")
    return code[i:code.find("\ndef ", i + 1)] if i >= 0 else ""
for c in said:
    name, words = " ".join(c), list(c[1:])
    in_help = fits(words, help_rows.get(c[0], []))
    checks = [f"help table: {'yes' if in_help else 'no'}"]
    good = in_help
    if words:
        in_usage = fits(words, [lit(u.split()[1:]) for u in usage if u.split()[:1] == [c[0]]])
        disp = "\n".join(dispatch(c[0]))
        in_disp = f'"{words[0]}"' in disp
        in_body = any(f'== "{words[0]}"' in l and all(f'"{w}"' in l for w in words[1:]) for l in body(c[0]).splitlines())
        checks += [f"usage text: {'yes' if in_usage else 'no'}", f"main() takes {words[0]}: {'yes' if in_disp else 'no'}",
                   f"cmd_{c[0]}() handles it: {'yes' if in_body else 'no'}"]
        good = good and in_usage and in_disp and in_body
    if good: ok(f"/issue-it {name}: " + ", ".join(checks))
    else: bad(f'/issue-it has no command "{name}" (' + ", ".join(checks) + ")")

# output strings the wiring keys on
printed = [l for l in joined.splitlines() if "print(" in l]
outs = sorted({m.group(2) for m in re.finditer(r'prints ([`"])([^`"]+)\1', W)})
for o in outs:
    pat = (r"[\"']" + re.escape(o) + r"[\"']") if " " not in o else re.escape(o)
    if any(re.search(pat, l) for l in printed): ok(f'issue.py prints "{o}"')
    else: bad(f'issue.py no longer prints "{o}" (printed output the wiring keys on)')

# sentences quoted from one of /issue-it's references, word for word (line breaks aside)
refq = sorted({(m.group(1), q) for m in re.finditer(r"/issue-it's own words[^\"]*?\(`([\w.-]+\.md)`\): ((?:\"[^\"]+\"(?:, | and )?)+)", W)
               for q in re.findall(r'"([^"]+)"', m.group(2))})
for r, q in refq:
    f = os.path.join(inst if r == "README.md" else refs, r)   # README.md: the checkout's own, at its top
    if r == "README.md" and mode == "installed" and not os.path.isfile(f):
        print(f"note README.md is not part of an installed copy; CI checks it in the recorded commit's checkout"); continue
    if os.path.isfile(f) and q in re.sub(r"\s+", " ", read(f)): ok(f"/issue-it's {r} has, word for word: \"{q[:60]}...\"")
    else: bad(f'/issue-it\'s {r} does not have, word for word: "{q}"')

# quoted sentences /issue-it prints, word for word
quotes = sorted({q for q in re.findall(r'"([^"]+)"', W) if "[" not in q and "`" not in q} - set(outs) - {q for _, q in refq})
for q in quotes:
    if q in joined: ok(f'issue.py has, word for word: "{q[:60]}..."' if len(q) > 60 else f'issue.py has, word for word: "{q}"')
    else: bad(f'issue.py does not print, word for word: "{q}"')

# script path, references, installers, repo address
path = re.search(r"`I=([^`]+)`", W)
paths = [path.group(1)] if path else []
for p in paths:
    folder, base = p.rsplit("/", 1)
    if folder in cmdtext and os.path.basename(pyf) == base and (mode != "installed" or os.path.isfile(os.path.expanduser(p))):
        ok(f"the script path {p}: the command file names {folder}, and the copy has {base}")
    else: bad(f"the script path {p} does not match /issue-it (command file names {folder}: {'yes' if folder in cmdtext else 'no'})")
refnames = sorted(set(re.findall(r"/issue-it's `([\w.-]+\.md)`", W)))
for r in refnames:
    if os.path.isfile(os.path.join(refs, r)): ok(f"/issue-it has the reference {r}")
    else: bad(f"/issue-it has no reference {r}")
rows = sorted(set(re.findall(r"\*\*([^*]+)\*\* row of `(docs/[\w./-]+\.md)`", W)))   # /issue-it's own full list
for row, doc in rows:
    f = os.path.join(inst, doc)
    if os.path.isfile(f):
        if re.search(r"^\| *" + re.escape(row) + r" *\|", read(f), flags=re.M): ok(f'/issue-it\'s {doc} has the row "{row}"')
        else: bad(f'/issue-it\'s {doc} has no row "{row}"')
    elif mode == "installed": print(f"note {doc} is not part of an installed copy; CI checks it in the recorded commit's checkout")
    else: bad(f"/issue-it has no {doc}")
curls =sorted({s for s in spans if s.startswith("curl ")})
for c in curls:
    m = re.search(r"/([\w.-]+)\s*\|", c)
    f = os.path.join(inst, m.group(1)) if m else ""
    if f and os.path.isfile(f) and c in read(f): ok(f"the install line is word for word in /issue-it's {m.group(1)}")
    else: bad(f"the install line is not in /issue-it's installer: {c}")
installers = sorted(set(re.findall(r"(?<![\w.-])(install\.(?:sh|ps1))(?![\w-])", W)))
for i in installers:
    if os.path.isfile(os.path.join(inst, i)): ok(f"/issue-it has {i}")
    elif mode == "installed": print(f"note {i} is not part of an installed copy; CI checks it in the recorded commit's checkout")
    else: bad(f"/issue-it has no {i}")
repos = sorted(set(re.findall(r"(?<![\w.])github\.com/([\w-]+/[\w.-]*[\w-])", W)))
sh = os.path.join(inst, "install.sh")
for r in repos:
    if os.path.isfile(sh) and r in read(sh): ok(f"/issue-it's install.sh installs from {r}")
    else: bad(f"/issue-it's install.sh does not name {r}")

# what make-it's own update step leans on in /issue-it's two installers, outside comments
for name, verline, logline in (("install.sh", r'^\s*cp\b.*"\$src/VERSION"', r'^\s*cp\b.*"\$src/CHANGELOG\.md"'),
                               ("install.ps1", r'Copy-Item\b.*"VERSION"|"VERSION".*Copy-Item', r'Copy-Item\b.*"CHANGELOG\.md"|"CHANGELOG\.md".*Copy-Item')):
    f = os.path.join(inst, name)
    if not os.path.isfile(f):
        if mode == "installed": print(f"note {name} is not part of an installed copy; CI checks it in the recorded commit's checkout")
        else: bad(f"/issue-it has no {name}")
        continue
    lines = [l for l in read(f).splitlines() if not l.lstrip().startswith("#")]
    c = "\n".join(lines)
    for what, good in (("knows --check", re.search(r"(?<![\w-])--check(?![\w-])", c)),
                       ('refuses with "changed or added after it was installed"', "changed or added after it was installed" in c),
                       ("writes issue-it-support/VERSION", "issue-it-support" in c and any(re.search(verline, l) for l in lines)),
                       ("writes issue-it-support/CHANGELOG.md", "issue-it-support" in c and any(re.search(logline, l) for l in lines))):
        if good: ok(f"/issue-it's {name} {what}")
        else: bad(f"/issue-it's {name} no longer {what}: make-it's update step leans on it")

# what make-it tells people a watch does, read from issue.py: parsed, never imported or run
try: tree = ast.parse(src)
except SyntaxError as e: tree = None; bad(f"issue.py could not be parsed ({e})")
fns = {n.name: n for n in ast.walk(tree) if isinstance(n, ast.FunctionDef)} if tree else {}
def strs(node): return " ".join(x.value for x in ast.walk(node) if isinstance(x, ast.Constant) and isinstance(x.value, str))
def calls(node, name): return [x for x in ast.walk(node) if isinstance(x, ast.Call) and getattr(x.func, "id", getattr(x.func, "attr", None)) == name]
onoff = lambda v: {True: "on", False: "off"}.get(v, v) if isinstance(v, bool) else v
w = fns.get("cmd_watch")
new = next((x for x in ast.walk(w) if isinstance(x, ast.Dict) and any(isinstance(k, ast.Constant) and k.value == "permission" for k in x.keys)), None) if w else None
if new is None: bad("issue.py's cmd_watch() has no settings for a new watch that name its permission: make-it tells people what a new watch starts with")
else:
    got = {}
    for k, v in zip(new.keys, new.values):
        try: got[k.value] = ast.literal_eval(v)
        except (ValueError, AttributeError): pass
    for k, v in (("permission", "full"), ("merge_low_risk", True), ("merge_code_fixes", False), ("members", False)):
        g = got.get(k, "not set")
        if g == v and type(g) is type(v): ok(f"a new watch starts with {k} {onoff(v)}")
        else: bad(f"a new watch starts with {k} {onoff(g)}, not {onoff(v)}: make-it tells people it starts with {k} {onoff(v)}")
def text(c):   # a print()'s first argument as written, each {...} kept as {}
    a = c.args[0] if c.args else None
    if isinstance(a, ast.Constant) and isinstance(a.value, str): return a.value
    if isinstance(a, ast.JoinedStr): return "".join(v.value if isinstance(v, ast.Constant) else "{}" for v in a.values)
    return ""
wl = [x for x in (text(c) for c in calls(w, "print")) if x.startswith("watching ")] if w else []
if wl and all("permission: " in x for x in wl): ok('the line watch prints that starts with "watching " names the permission ("permission: ")')
else: bad('the line watch prints that starts with "watching " no longer names the permission ("permission: "): rules 4 and 6 read it')
s = fns.get("cmd_set")
branch = next((x for x in ast.walk(s) if isinstance(x, ast.If) and any(isinstance(c, ast.Constant) and c.value == "permission" for c in ast.walk(x.test))), None) if s else None
extra = {a.arg for a in s.args.args[3:]} if s else set()   # cmd_set(repo, key, values, understood): the --i-understand flag
reads = {x.id for b in ([branch.test] + branch.body if branch else []) for x in ast.walk(b) if isinstance(x, ast.Name)} & extra
if branch is not None and not reads and "--i-understand" not in " ".join(strs(b) for b in branch.body):
    ok("set <repo> permission restricted is taken with no --i-understand")
else: bad(f"set <repo> permission restricted now needs --i-understand (cmd_set()'s permission branch: {'none' if branch is None else 'reads ' + (', '.join(sorted(reads)) or 'its warning')}): make-it tells people to type it as it is")
rp = fns.get("cmd_repos")
bound = {t.id for x in ast.walk(rp) if isinstance(x, ast.Assign) and isinstance(x.value, ast.Subscript)
         and isinstance(x.value.slice, ast.Constant) and x.value.slice.value == "repos" for t in x.targets if isinstance(t, ast.Name)} if rp else set()
def of_repos(n): return any(isinstance(x, ast.Name) and x.id in bound or isinstance(x, ast.Subscript) and isinstance(x.slice, ast.Constant)
                            and x.slice.value == "repos" for x in ast.walk(n))
dumps = [d for p in (calls(rp, "print") if rp else []) for d in calls(p, "dumps") if d.args and of_repos(d.args[0])]
if dumps and "permission" not in strs(rp): ok("repos prints each repo's settings, its permission among them")
else: bad("repos no longer prints each repo's settings with its permission (cmd_repos(): " + ("it names \"permission\"" if dumps else "no print of json.dumps of the repos") + "): rule 3 reads it")

# the matched version and commit are named where people read about /issue-it
for k in ("CLAUDE.md", "the README row"):
    if parts[k] and rec_ver and f"/issue-it {rec_ver}" in parts[k]: ok(f"{k} names /issue-it {rec_ver}, the version recorded")
    else: bad(f"{k} does not name /issue-it {rec_ver}, the version in scripts/issue-it-matched.txt")
    shas = re.findall(r"`([0-9a-f]{7,40})`", parts[k] or "")
    wrong = [x for x in shas if not (rec_sha and rec_sha.startswith(x))]
    if shas and not wrong: ok(f"{k} names commit {shas[0]}, the commit recorded")
    else: bad(f"{k} names commit {', '.join(wrong) or 'none'}, not the recorded {rec_sha[:7]}")

# hard-coded floor: the extraction must still find these, or it is reading nothing
FLOOR_PY = {"watch", "repos", "schedule status", "schedule on"}
FLOOR_FLAGS = {"--trust-owner", "--no-trust-owner"}
FLOOR_USER = {"unwatch", "off", "on", "watch", "set"}
FLOOR_OUT = {"is not yours", "off"}
FLOOR_QUOTES = ("This repo's own files", "These people will be able")
FLOOR_REFQ = (("permissions.md", "A newly watched repo starts in full permission"), ("permissions.md", "A session there has no walls"),
              ("permissions.md", "It also loads your own Claude setup"), ("permissions.md", "With `merge_low_risk` on"),
              ("permissions.md", "With `merge_low_risk`, on for a new watch"),
              ("README.md", "But a branch it publishes does run the workflows"), ("README.md", "If your pull request workflows hold secrets"),
              ("README.md", "Watching a repo subscribes your GitHub account"), ("README.md", "`unwatch` does not unsubscribe the account"))
missed = (FLOOR_PY - {" ".join(c) for c in pycmds}) | (FLOOR_FLAGS - set(flags)) | (FLOOR_USER - set(user)) \
    | (FLOOR_OUT - set(outs)) | {q for q in FLOOR_QUOTES if not any(x.startswith(q) for x in quotes)} \
    | ({"script path"} if not paths else set()) | ({"install.sh", "install.ps1"} - set(installers)) | ({"curl line"} if not curls else set()) \
    | ({"the row of /issue-it's own full list"} if not rows else set()) \
    | {f"the words quoted from {r}: {q}" for r, q in FLOOR_REFQ if not any(y == r and x.startswith(q) for y, x in refq)}
if missed: bad(f"the extraction no longer finds in the wiring: {', '.join(sorted(missed))}")
else: ok("the extraction finds every name in the floor")
sys.exit(fail)
PY

# --- with no ROOT: each check must fail on a planted fault --------------------------------------------------
if [ $# -eq 0 ] && [ "$latest" != 1 ]; then
  T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
  skill_copy() {  # a copy of the /issue-it compared above, in a checkout's layout, with no .git
    rm -rf "$T/s"; mkdir -p "$T/s/commands" "$T/s/support/scripts" "$T/s/support/references"
    cp "$CMD" "$T/s/commands/issue-it.md"; cp "$PY" "$T/s/support/scripts/issue.py"
    cp "$REFS"/*.md "$T/s/support/references/" 2>/dev/null
    [ -f "$VERF" ] && cp "$VERF" "$T/s/VERSION"
    cp "$INST/install.sh" "$T/s/"
    # nor a README: a stand-in with the two sentences the wiring quotes from it
    if [ -f "$INST/README.md" ]; then cp "$INST/README.md" "$T/s/"
    else printf '%s\n' "But a branch it publishes does run the workflows you already have, on code it wrote, with the secrets those workflows use." \
      "If your pull request workflows hold secrets that matter, keep them behind a GitHub environment that needs your approval, or don't watch that repo." \
      "Watching a repo subscribes your GitHub account to it, so GitHub emails that account for every issue, comment and pull request there unless email is turned off in its notification settings (on GitHub: Settings, Notifications, Watching)." \
      "\`unwatch\` does not unsubscribe the account on GitHub: to stop the emails for that repo, unwatch it on GitHub too." > "$T/s/README.md"; fi
    # an installed copy has no install.ps1: a stand-in, so each control fails only on its own fault
    if [ -f "$INST/install.ps1" ]; then cp "$INST/install.ps1" "$T/s/"
    else printf '# stand-in\n"--check"\n"changed or added after it was installed"\n"issue-it-support"\nforeach ($x in "VERSION", "CHANGELOG.md") { Copy-Item $x }\n' > "$T/s/install.ps1"; fi
    # nor a docs/ folder: the same, for the row the wiring points to
    mkdir -p "$T/s/docs"
    if [ -f "$INST/docs/DESIGN.md" ]; then cp "$INST/docs/DESIGN.md" "$T/s/docs/"; else echo "| What wakes it | stand-in |" > "$T/s/docs/DESIGN.md"; fi
  }
  wiring_copy() {
    rm -rf "$T/m"; mkdir -p "$T/m/.claude/make-it/references" "$T/m/scripts"
    cp "$GO" "$T/m/.claude/make-it/references/"; cp "$R/CLAUDE.md" "$R/README.md" "$T/m/"; cp "$MATCHED" "$T/m/scripts/"
  }
  # sub 's/old/new/' FILE; a plant that changes nothing says "control not planted" and fails, never passes
  sub() { local b; b="$(cksum < "$2")"; perl -0pi -e "$1" "$2"; [ "$(cksum < "$2")" != "$b" ] || bad "control not planted: $1 changed nothing in ${2#"$T"/}"; }
  # psub OLD NEW FILE: replace every OLD (its spaces match any line break) with NEW, else "control not planted"
  psub() { local b; b="$(cksum < "$3")"; OLD="$1" NEW="$2" perl -0pi -e 'my $p = join("\\s+", map { quotemeta } split(/ /, $ENV{OLD})); s/$p/$ENV{NEW}/g' "$3"
           [ "$(cksum < "$3")" != "$b" ] || bad "control not planted: '$1' is not in ${3#"$T"/}"; }
  # control NAME WANT ENV...: run the planted copies (prepared before it), expect exit 1 and the line WANT
  control() {
    local name="$1" want="$2"; shift 2
    out="$(env -u ISSUE_IT_LATEST "$@" bash "$SELF" "$T/m" 2>&1)"; rc=$?
    if [ "$rc" != 0 ] && printf '%s\n' "$out" | grep -cF -- "$want" > /dev/null; then ok "caught: $name"
    else bad "not caught: $name (exit $rc; wanted a line with: $want)"; fi
  }
  S=(ISSUE_IT_SRC="$T/s")
  skill_copy; wiring_copy
  out="$(env -u ISSUE_IT_LATEST "${S[@]}" bash "$SELF" "$T/m" 2>&1)" && ok "the unplanted copies pass" || { bad "the unplanted copies fail:"; printf '%s\n' "$out" | grep -F FAIL; }

  wiring_copy; sub 's/`python3 \$I repos`/`python3 \$I listrepos`/' "$T/m/.claude/make-it/references/git-operations.md"
  control "the wiring names an issue.py command it doesn't have" 'FAIL issue.py has no command "listrepos"' "${S[@]}"
  wiring_copy; sub 's/`\/issue-it off`/`\/issue-it stop`/' "$T/m/.claude/make-it/references/git-operations.md"
  control "the wiring tells the user a /issue-it command it doesn't have" 'FAIL /issue-it has no command "stop"' "${S[@]}"
  wiring_copy; sub 's/`--trust-owner`/`--trust-owners`/' "$T/m/.claude/make-it/references/git-operations.md"
  control "the wiring names a flag issue.py doesn't have" 'FAIL issue.py has no flag --trust-owners' "${S[@]}"
  wiring_copy; skill_copy; sub 's/\|--no-trust-owner//; s/, "--no-trust-owner"//' "$T/s/support/scripts/issue.py"
  control "issue.py removed a flag the wiring names" 'FAIL issue.py has no flag --no-trust-owner' "${S[@]}"
  skill_copy; sub 's/main branch you trust/default branch you trust/' "$T/s/support/scripts/issue.py"
  control "the steer line reworded in /issue-it" 'FAIL issue.py does not print, word for word: "This repo' "${S[@]}"
  skill_copy; sub 's/These people will be able/These users will be able/' "$T/s/support/scripts/issue.py"
  control "the owners sentence reworded in /issue-it" 'FAIL issue.py does not print, word for word: "These people' "${S[@]}"
  skill_copy; wiring_copy; sub 's/"These people will be able/"these people will be able/' "$T/m/.claude/make-it/references/git-operations.md"
  control "the wiring quotes the owners sentence with a small letter" 'FAIL issue.py does not print, word for word: "these people' "${S[@]}"
  skill_copy; wiring_copy; sub 's/else "off"\)/else "stopped")/' "$T/s/support/scripts/issue.py"
  control "schedule status no longer prints off" 'FAIL issue.py no longer prints "off"' "${S[@]}"
  skill_copy; sub 's/\| `\/issue-it unwatch <owner\/repo>` \|/| `\/issue-it drop <owner\/repo>` |/' "$T/s/commands/issue-it.md"
  control "the help table dropped a command the wiring names" 'FAIL /issue-it has no command "unwatch"' "${S[@]}"
  skill_copy; sub 's/^\| `\/issue-it on` \/ `off` \|/| `\/issue-it start` \/ `off` |/m' "$T/s/commands/issue-it.md"
  control "the help table dropped /issue-it on (rule 3 names it)" 'FAIL /issue-it has no command "on"' "${S[@]}"
  skill_copy; mv "$T/s/support/references/low-risk.md" "$T/s/support/references/low-risk-rules.md"
  control "a /issue-it reference the wiring names is gone" 'FAIL /issue-it has no reference low-risk.md' "${S[@]}"
  skill_copy; sub 's/^\| What wakes it \|/| What starts it |/m' "$T/s/docs/DESIGN.md"
  control "the row of /issue-it's own full list is renamed" "FAIL /issue-it's docs/DESIGN.md has no row \"What wakes it\"" "${S[@]}"
  skill_copy; rm "$T/s/docs/DESIGN.md"
  control "the file the wiring points to for the full list is gone" 'FAIL /issue-it has no docs/DESIGN.md' "${S[@]}"
  skill_copy; wiring_copy; sub 's/\*\*What wakes it\*\* row of/What wakes it row of/' "$T/m/.claude/make-it/references/git-operations.md"
  control "the wiring's pointer to the full list is no longer read" "FAIL the extraction no longer finds in the wiring: the row of /issue-it's own full list" "${S[@]}"
  skill_copy; wiring_copy; sub 's/\/issue-it [0-9]+\.[0-9]+\.[0-9]+ \(commit/\/issue-it 0.0.1 (commit/' "$T/m/README.md"
  control "the README row names another version than the one recorded" 'FAIL the README row does not name /issue-it' "${S[@]}"
  wiring_copy; ( cd "$T/s" && git init -q && git add -A && git -c user.name=t -c user.email=t@t.invalid commit -qm planted )
  control "a checkout at another commit than the one recorded" 'FAIL the checkout is at' "${S[@]}"
  # the record names this checkout's commit, but an older version line: version and commit disagree
  new_sha="$(git -C "$T/s" rev-parse HEAD)"; old_ver=0.5.0; [ "$(tr -d '[:space:]' < "$T/s/VERSION")" = 0.5.0 ] && old_ver=0.4.0
  printf 'version: %s\ncommit: %s\n' "$old_ver" "$new_sha" > "$T/m/scripts/issue-it-matched.txt"
  sub "s/${rec_sha:0:7}/${new_sha:0:7}/g" "$T/m/CLAUDE.md"; sub "s/${rec_sha:0:7}/${new_sha:0:7}/g" "$T/m/README.md"
  control "the record pairs a commit with another release's version" "FAIL the checkout's VERSION is" "${S[@]}"

  # the whole command the user is told, not only its first word
  skill_copy; wiring_copy; sub 's/"test_checks", "permission",/"test_checks", "access",/' "$T/s/support/scripts/issue.py"
  control "issue.py's set takes another key than permission" 'FAIL /issue-it has no command "set permission restricted"' "${S[@]}"
  skill_copy; sub 's/\["restricted"\], \["full"\]\)/["locked"], ["full"])/' "$T/s/support/scripts/issue.py"
  control "issue.py's set permission takes another value than restricted" 'FAIL /issue-it has no command "set permission restricted"' "${S[@]}"
  skill_copy; sub 's/^\| `\/issue-it set <owner\/repo> permission [^\n]*\n//m' "$T/s/commands/issue-it.md"
  control "the help table lost the set ... permission row" 'FAIL /issue-it has no command "set permission restricted"' "${S[@]}"
  skill_copy; sub 's/`\/issue-it set \[owner\/repo\] permission restricted`/`\/issue-it set [owner\/repo] mode restricted`/' "$T/m/.claude/make-it/references/git-operations.md"
  control "the wiring tells the user set ... mode restricted" 'FAIL /issue-it has no command "set mode restricted"' "${S[@]}"
  # the dispatch itself, not any line that names the command (0.6.0 has a second `cmd == "watch"` line for --remote)
  skill_copy; wiring_copy; sub 's/^[ \t]*if cmd == "watch" and len\(rest\)[^\n]*\n(?:[^\n]*\n)*?[ \t]*return cmd_watch\([^\n]*\n//m' "$T/s/support/scripts/issue.py"
  grep -c 'return cmd_watch(' "$T/s/support/scripts/issue.py" > /dev/null && bad "control not planted: the watch dispatch is still there"
  control "the watch dispatch removed, the --remote line kept" 'FAIL issue.py has no command "watch"' "${S[@]}"
  # a flag must be allowed for its command, not only written somewhere
  wiring_copy; sub 's/"watch": \{"--trust-owner", "--no-trust-owner"\}/"watch": {"--trust-owner"}/' "$T/s/support/scripts/issue.py"
  control "--no-trust-owner dropped from main()'s allowed set, usage text kept" 'FAIL issue.py has no flag --no-trust-owner' "${S[@]}"
  # a sentence kept only in a comment is not printed
  skill_copy; sub 's/"These people will be able to set an agent to work on this computer by opening an issue\.\\n"/"Trusted people can start an agent here.\\n"  # These people will be able to set an agent to work on this computer by opening an issue./' "$T/s/support/scripts/issue.py"
  control "the owners sentence kept only in a comment" 'FAIL issue.py does not print, word for word: "These people' "${S[@]}"
  # the commit named where people read about it, and the copy's VERSION
  skill_copy; sub "s/${rec_sha:0:7}/deadbee/g" "$T/m/CLAUDE.md"
  control "CLAUDE.md names another commit than the one recorded" 'FAIL CLAUDE.md names commit deadbee' "${S[@]}"
  wiring_copy; rm "$T/s/VERSION"
  control "the copy has no VERSION" 'FAIL the copy has no VERSION' "${S[@]}"

  # sentences quoted from /issue-it's permissions.md
  skill_copy; wiring_copy; sub 's/A session there has no walls/A session there has no limits/' "$T/s/support/references/permissions.md"
  control "permissions.md reworded the no-walls sentence" "FAIL /issue-it's permissions.md does not have, word for word: \"A session there" "${S[@]}"
  skill_copy; sub 's/on this repo with no person\s+reading them/on this repo with nobody reading them/' "$T/s/support/references/permissions.md"
  control "permissions.md reworded the merge_low_risk sentence" "FAIL /issue-it's permissions.md does not have, word for word: \"With \`merge_low_risk\`" "${S[@]}"
  skill_copy; sub "s/\/issue-it's own words for full/\/issue-it says, for full/" "$T/m/.claude/make-it/references/git-operations.md"
  control "the wiring's quotes from permissions.md are no longer read" 'the words quoted from permissions.md: A session there has no walls' "${S[@]}"
  # /issue-it's other sentences make-it quotes, from permissions.md and its README
  P="$T/s/support/references/permissions.md"
  skill_copy; wiring_copy; psub 'A newly watched repo starts in full permission.' 'A newly watched repo starts with full permission.' "$P"
  control "permissions.md reworded the new-watch sentence" "FAIL /issue-it's permissions.md does not have, word for word: \"A newly watched" "${S[@]}"
  skill_copy; psub 'It also loads your own Claude setup' 'It also reads your own Claude setup' "$P"
  control "permissions.md reworded the Claude-setup sentence" "FAIL /issue-it's permissions.md does not have, word for word: \"It also loads" "${S[@]}"
  skill_copy; psub 'on for a new watch, a document change someone asked for' 'on for a new watch, a document change anyone asked for' "$P"
  control "permissions.md reworded the unread-merge sentence" "FAIL /issue-it's permissions.md does not have, word for word: \"With \`merge_low_risk\`, on" "${S[@]}"
  skill_copy; psub 'does run the workflows you already have' 'does run the workflows you have' "$T/s/README.md"
  control "README.md reworded the workflows sentence" "FAIL /issue-it's README.md does not have, word for word: \"But a branch" "${S[@]}"
  skill_copy; psub 'keep them behind a GitHub environment that needs your approval' 'keep them behind an environment that needs your approval' "$T/s/README.md"
  control "README.md reworded the secrets advice" "FAIL /issue-it's README.md does not have, word for word: \"If your pull request" "${S[@]}"
  skill_copy; psub 'GitHub emails that account for every issue, comment and pull request' 'GitHub emails that account for every issue' "$T/s/README.md"
  control "README.md reworded the email sentence" "FAIL /issue-it's README.md does not have, word for word: \"Watching a repo" "${S[@]}"
  skill_copy; psub 'to stop the emails for that repo, unwatch it on GitHub too.' 'to stop the emails, unwatch it on GitHub too.' "$T/s/README.md"
  control "README.md reworded the unwatch-emails sentence" "FAIL /issue-it's README.md does not have, word for word: \"\`unwatch\` does not" "${S[@]}"
  skill_copy; rm "$T/s/README.md"
  control "the README make-it quotes is gone" "FAIL /issue-it's README.md does not have, word for word: \"But a branch" "${S[@]}"
  skill_copy; wiring_copy; psub "/issue-it's own words on the repo's checks" "/issue-it says, on the repo's checks" "$T/m/.claude/make-it/references/git-operations.md"
  control "the wiring's quotes from the README are no longer read" 'FAIL the extraction no longer finds in the wiring: the words quoted from README.md: But a branch' "${S[@]}"
  # what make-it tells people a watch does, in issue.py
  PYC="$T/s/support/scripts/issue.py"
  skill_copy; wiring_copy; sub 's/"permission": "full", "test_commands"/"permission": "restricted", "test_commands"/' "$PYC"
  control "a new watch starts restricted" 'FAIL a new watch starts with permission restricted, not full' "${S[@]}"
  skill_copy; sub 's/"merge_code_fixes": False, "members": False, "test_checks"/"merge_code_fixes": True, "members": False, "test_checks"/' "$PYC"
  control "a new watch starts with merge_code_fixes on" 'FAIL a new watch starts with merge_code_fixes on, not off' "${S[@]}"
  skill_copy; sub 's/"members": False, "test_checks"/"members": True, "test_checks"/' "$PYC"
  control "a new watch starts with members on" 'FAIL a new watch starts with members on, not off' "${S[@]}"
  skill_copy; sub 's/"alert_labels": \[\], "merge_low_risk": True,/"alert_labels": [], "merge_low_risk": False,/' "$PYC"
  control "a new watch starts with merge_low_risk off" 'FAIL a new watch starts with merge_low_risk off, not on' "${S[@]}"
  skill_copy; sub 's/"\n\s*f"permission: \{rc\.get\(\x27permission\x27, \x27restricted\x27\)\}"\)/")/' "$PYC"
  control "the watching line no longer names the permission" 'FAIL the line watch prints that starts with "watching " no longer names the permission' "${S[@]}"
  skill_copy; sub 's/print\(f"watching \{repo\} at/print(f"now watching {repo} at/' "$PYC"
  control "watch prints no line that starts with watching" 'FAIL the line watch prints that starts with "watching " no longer names the permission' "${S[@]}"
  skill_copy; sub 's/^(\s*)(elif key == "permission" and values in [^\n]*\n)/$1$2$1    if values == ["restricted"] and not understood:\n$1        raise Refused("restricting a repo needs --i-understand")\n/m' "$PYC"
  control "set permission restricted needs --i-understand" 'FAIL set <repo> permission restricted now needs --i-understand' "${S[@]}"
  skill_copy; sub 's/^(\s*)(rc\.setdefault\("members", False\)[^\n]*\n)/$1$2$1rc.pop("permission", None)\n/m' "$PYC"
  control "repos no longer prints the permission" "FAIL repos no longer prints each repo's settings with its permission" "${S[@]}"
  # what make-it's update step leans on in each installer
  for i in install.sh install.ps1; do
    skill_copy; wiring_copy; sub 's/--check/--verify/g' "$T/s/$i"
    control "$i no longer knows --check" "FAIL /issue-it's $i no longer knows --check" "${S[@]}"
    skill_copy; sub 's/changed or added after it was installed/edited by hand since installing/g' "$T/s/$i"
    control "$i rewords its refusal" "FAIL /issue-it's $i no longer refuses with \"changed or added after it was installed\"" "${S[@]}"
  done
  skill_copy; sub 's/cp "\$src\/VERSION" "\$src\/install\.sh"/cp "\$src\/install.sh"/' "$T/s/install.sh"
  control "install.sh no longer copies VERSION" "FAIL /issue-it's install.sh no longer writes issue-it-support/VERSION" "${S[@]}"
  skill_copy; sub 's/foreach \(\$x in "VERSION", ("install\.ps1", "CHANGELOG\.md"\) \{ Copy-Item)/foreach (\$x in $1/' "$T/s/install.ps1"
  control "install.ps1 no longer copies VERSION" "FAIL /issue-it's install.ps1 no longer writes issue-it-support/VERSION" "${S[@]}"
  skill_copy; sub 's/issue-it-support/issue-it-files/g' "$T/s/install.sh"
  control "install.sh writes another folder than issue-it-support" "FAIL /issue-it's install.sh no longer writes issue-it-support/VERSION" "${S[@]}"
  skill_copy; sub 's/ "\$src\/CHANGELOG\.md" "\$new\/"/ "\$new\/"/' "$T/s/install.sh"
  control "install.sh no longer copies CHANGELOG.md" "FAIL /issue-it's install.sh no longer writes issue-it-support/CHANGELOG.md" "${S[@]}"
  skill_copy; sub 's/(foreach \(\$x in "VERSION", "install\.ps1"), "CHANGELOG\.md"(\) \{ Copy-Item)/$1$2/' "$T/s/install.ps1"
  control "install.ps1 no longer copies CHANGELOG.md" "FAIL /issue-it's install.ps1 no longer writes issue-it-support/CHANGELOG.md" "${S[@]}"
  # a comment is not code: a sentence kept only in a comment of the installer
  skill_copy; sub 's/^(\s*)echo "issue-it: not installed, because these files were changed or added after it was installed:"/$1# changed or added after it was installed\n$1echo "issue-it: not installed:"/m' "$T/s/install.sh"
  control "install.sh keeps the refusal sentence only in a comment" "FAIL /issue-it's install.sh no longer refuses with" "${S[@]}"

  # latest: a checkout of main at any commit; names still checked, record not
  skill_copy; wiring_copy; echo 9.9.9 > "$T/s/VERSION"
  ( cd "$T/s" && git init -q && git add -A && git -c user.name=t -c user.email=t@t.invalid commit -qm newer )
  out="$(env "${S[@]}" ISSUE_IT_LATEST=1 bash "$SELF" "$T/m" 2>&1)"; rc=$?
  [ "$rc" = 0 ] && [ "$(printf '%s\n' "$out" | grep -cF "notice: latest: this /issue-it is 9.9.9 (commit ")" = 1 ] \
    && [ "$(printf '%s\n' "$out" | grep -cF "the wiring was matched to $rec_ver (commit ${rec_sha:0:7})")" = 1 ] \
    && [ "$(printf '%s\n' "$out" | grep -c '^notice')" = 1 ] \
    && [ "$(printf '%s\n' "$out" | grep -cF "$HINT")" = 0 ] \
    && ok "latest: a newer checkout at another commit with every name passes, with one notice naming both versions" \
    || bad "latest: a newer checkout at another commit: exit $rc, or not one notice naming both versions"
  control "pinned: the same checkout at another commit than the one recorded" 'FAIL the checkout is at' "${S[@]}"
  sub 's/\| `\/issue-it unwatch <owner\/repo>` \|/| `\/issue-it drop <owner\/repo>` |/' "$T/s/commands/issue-it.md"
  ( cd "$T/s" && git -c user.name=t -c user.email=t@t.invalid commit -qam dropped )
  control "latest: main dropped a command the wiring names" 'FAIL /issue-it has no command "unwatch"' "${S[@]}" ISSUE_IT_LATEST=1
  [ "$(printf '%s\n' "$out" | tail -n 1)" = "$HINT" ] && ok "latest: a failing run ends with the line that says what to do" \
    || bad "latest: a failing run does not end with: $HINT"
  out="$(env "${S[@]}" bash "$SELF" "$T/m" 2>&1)"
  [ "$(printf '%s\n' "$out" | grep -cF "$HINT")" = 0 ] && ok "pinned: a failing run does not say the latest line" \
    || bad "pinned: a failing run says the line meant for latest"
  skill_copy; ( cd "$T/s" && sub 's/changed or added after it was installed/edited by hand since installing/g' install.ps1 && git init -q && git add -A && git -c user.name=t -c user.email=t@t.invalid commit -qm reworded )
  control "latest: main's install.ps1 rewords its refusal" "FAIL /issue-it's install.ps1 no longer refuses with" "${S[@]}" ISSUE_IT_LATEST=1
  skill_copy; control "ISSUE_IT_LATEST set to something other than 1" "FAIL ISSUE_IT_LATEST must be 1 or unset (got 'yes')" "${S[@]}" ISSUE_IT_LATEST=yes

  skill_copy; wiring_copy; echo 9.9.9 > "$T/s/VERSION"
  out="$(env "${S[@]}" bash "$SELF" "$T/m" 2>&1)"; rc=$?
  [ "$rc" = 0 ] && printf '%s\n' "$out" | grep -cF "notice: this /issue-it is 9.9.9, newer than" > /dev/null \
    && ok "a newer /issue-it with every name still there passes, with one notice line" || bad "a newer /issue-it: exit $rc, or no notice line"
  mkdir -p "$T/empty"
  out="$(env -u ISSUE_IT_SRC -u CI HOME="$T/empty" bash "$SELF" "$T/m" 2>&1)"; rc=$?
  [ "$rc" = 0 ] && printf '%s\n' "$out" | grep -cF "skipped: no /issue-it to compare against" > /dev/null \
    && ok "with no /issue-it here it says skipped and passes" || bad "with no /issue-it here: exit $rc, or no skipped line"
  control "no /issue-it to compare against in CI" 'FAIL no /issue-it to compare against, and CI is set' -u ISSUE_IT_SRC CI=true HOME="$T/empty"
fi
finish "$fail"
