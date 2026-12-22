#!/usr/bin/env bash
# Auto-scan after a save, task 4: the after-save steps are a program, `security-pass.py after-save` (the fifth design's
# F3 to F5 and F9), and this is the proof that its eight verbs work: scripts/test-auto-scan-run.py runs every verb for
# real against throwaway git repos (each with its own HOME, cache and global git config; the pass and the project's
# tests are stand-ins, see that file's header and scripts/auto-scan-run-standin.py) and checks what is on disk after.
# Then it proves the facts can fail: each control plants ONE opposite of the design and the fact named for it must
# report FAIL or ERROR. A control is planted one of three ways:
#   wrap  a wrapper runs the program and changes one outcome (the marker moved, a folder removed, a TODO line dropped)
#   git   the logging stand-in for git changes one command the program runs (the program runs `git` from PATH)
#   src   a copy of the program with one change in its source; when what it changes is not found: control not planted
# The controls run only when every fact passes: on a program that fails them, a control proves nothing.
# Needs bash, git and python3 only. No Docker, no network. Usage: test-auto-scan-run.sh. AUTOSCAN_PROGRAM in the
# environment tests another copy of security-pass.py (fix-it-results.py beside it is used when it is there).
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
fail=0
ok()  { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }
ERRF="$(mktemp)"; T="$(mktemp -d)"; exec 4>&2 2>"$ERRF"; trap 'cat "$ERRF" >&4; rm -rf "$ERRF" "$T"' EXIT
PYT="$root/scripts/test-auto-scan-run.py"
REAL="${AUTOSCAN_PROGRAM:-$root/.claude/make-it/scripts/security-pass.py}"

# 1. the facts, on the program
facts=0
notrun=0
if out="$(env AUTOSCAN_PROGRAM="$REAL" python3 -I "$PYT" 2>&1)"; then
  ok "every fact of F3-F5 and F9 holds (scripts/test-auto-scan-run.py)"; facts=1
else
  bad "scripts/test-auto-scan-run.py fails on the program:"
  printf '%s\n' "$out" | grep -E '^(FAIL|ERROR):' | sed 's/^/  /'
  echo "  why (each distinct message once):"
  printf '%s\n' "$out" | grep -E '^[A-Za-z]*Error: ' | sort -u | head -n 8 | sed 's/^/    /'
fi

# 2. the controls
cat > "$T/wrap.py" <<'PY'
"""Runs the program (argv[1]) with the rest of argv, and plants one wrong outcome ($AUTOSCAN_WRAP_MUTANT)."""
import json, os, shutil, subprocess, sys
M, prog, rest = os.environ.get("AUTOSCAN_WRAP_MUTANT", ""), sys.argv[1], sys.argv[2:]
verb = rest[1] if len(rest) > 1 else ""
def git(*a):
    return subprocess.run([os.environ["AUTOSCAN_REAL_GIT"]] + list(a), capture_output=True, text=True).stdout.strip()
def planted(what):
    with open(os.environ["AUTOSCAN_MUTANT_LOG"], "a") as f:
        f.write(f"{M}: {what}\n")
env, top = dict(os.environ), git("rev-parse", "--show-toplevel")
todo = os.path.join(top, "TODO.md")
if M == "standin-always" and "MAKE_IT_AUTOSCAN_TEST_STANDIN_PASS" not in env:  # the stand-in runs with the variable unset
    env["MAKE_IT_AUTOSCAN_TEST_STANDIN_PASS"] = env["AUTOSCAN_STANDIN"]; planted("the stand-in, the variable unset")
marker = git("config", "--local", "--get", "make-it.autoscan")
old = open(todo).read().split("\n") if os.path.exists(todo) else []
if M == "count-commits" and verb in ("bring-in", "finish"):  # finish counts fix commits (ADDED's number), not items
    p = subprocess.run([sys.executable, "-I", prog] + rest, env=env, stdout=subprocess.PIPE, text=True)
    rc, out, added = p.returncode, p.stdout, os.environ["AUTOSCAN_MUTANT_LOG"] + ".added"
    for l in out.split("\n") if verb == "bring-in" else []:
        if l.startswith("ADDED "):
            open(added, "w").write(l.split()[1])
    if verb == "finish" and os.path.exists(added) and "\nFIXED " in "\n" + out:
        lines = out.split("\n")
        lines = ["FIXED " + open(added).read() if l.startswith("FIXED ") else l for l in lines]
        out = "\n".join(lines); planted("FIXED counted as commits")
    sys.stdout.write(out)
else:
    rc = subprocess.run([sys.executable, "-I", prog] + rest, env=env).returncode
if rc == 0 and M == "marker-early" and verb != "finish":  # a verb other than finish moves the marker
    git("config", "--local", "make-it.autoscan", git("rev-parse", "HEAD")); planted("the marker moved by " + verb)
if rc == 0 and verb == "finish":
    if M == "marker-not-run" and git("config", "--local", "--get", "make-it.autoscan") == marker:  # moved though the scan did not run
        git("config", "--local", "make-it.autoscan", git("rev-parse", "HEAD")); planted("the marker moved")
    if M == "cache-unchecked":  # every report folder removed, wherever its path leads
        log = os.path.expanduser("~/standin-calls.log")
        for call in (json.loads(l) for l in open(log)) if os.path.exists(log) else []:
            d = os.path.realpath(os.path.dirname(call["result"] or "/nonexistent/x"))
            if os.path.isdir(d):
                shutil.rmtree(d); planted("removed " + d)
    if M == "drop-item" and os.path.exists(todo):  # one item that had no other outcome dropped
        new = open(todo).read().split("\n")
        added = [l for l in new if l not in old and l.startswith("- ")]
        if added:
            new.remove(added[0]); open(todo, "w").write("\n".join(new)); planted("dropped " + added[0])
sys.exit(rc)
PY
cat > "$T/plant.py" <<'PY'
"""plant.py KIND SRC DST: a copy of the program with one change; exit 1 (and why) when what it changes is not there."""
import ast, os, re, shutil, sys
kind, src, dst = sys.argv[1:4]
text = open(src, encoding="utf-8").read()
here = os.path.join(os.path.dirname(src), "fix-it-results.py")
fixit_src = here if os.path.isfile(here) else os.path.join(sys.argv[4], ".claude", "make-it", "scripts", "fix-it-results.py")
fixit = open(fixit_src, encoding="utf-8").read()
def no(why):
    print(f"nothing to plant: {why}"); sys.exit(1)
def guard_off(literal, first=False):
    """The one innermost `if` whose body holds a string with LITERAL (FIRST: the first of them in the file): its test
    becomes False (the check is gone)."""
    tree = ast.parse(text)
    holds = lambda node: any(isinstance(n, ast.Constant) and isinstance(n.value, str) and literal in n.value for b in node.body for n in ast.walk(b))
    hits = [n for n in ast.walk(tree) if isinstance(n, ast.If) and holds(n)]
    inner = [h for h in hits if not any(o is not h and any(o is n for b in h.body for n in ast.walk(b)) for o in hits)]
    if first and inner:
        inner = [min(inner, key=lambda n: n.lineno)]
    if len(inner) != 1:
        no(f"want one `if` whose body holds {literal!r}, found {len(inner)}")
    inner[0].test = ast.Constant(False)
    return ast.unparse(tree)
def names(node):
    return {n.id for n in ast.walk(node) if isinstance(n, ast.Name)} | {n.value for n in ast.walk(node) if isinstance(n, ast.Constant)}
def pass_runner(tree):
    """The one function that reads the stand-in variable and runs a program (R2's guard, K10's re-scan: `_pass`)."""
    runs = [f for f in ast.walk(tree) if isinstance(f, ast.FunctionDef) and {"STANDIN", "MAKE_IT_AUTOSCAN_TEST_STANDIN_PASS"} & names(f)
            and any(isinstance(n, ast.Attribute) and n.attr in ("run", "Popen") for n in ast.walk(f))]
    if len(runs) != 1:
        no(f"want one function that reads the stand-in variable and runs a program, found {len(runs)}")
    return runs[0]
def consts(seq):
    return [e.value for e in seq if isinstance(e, ast.Constant)]
SIDE_COPY = '''
def _planted_side_copy():
    """planted: the side copy, found by its path beside the person's folder (<top>-worktrees/auto-fix-<12 of HEAD>)"""
    import os, subprocess
    git = lambda *a: subprocess.run(["git", *a], stdin=subprocess.DEVNULL, capture_output=True).stdout.decode("utf-8", "surrogateescape").strip()
    top, head = git("rev-parse", "--show-toplevel"), git("rev-parse", "HEAD")
    found = os.path.join(os.path.dirname(top), os.path.basename(top) + "-worktrees", "auto-fix-" + head[:12])
    if not os.path.isdir(found):
        raise RuntimeError(f"planted: no side copy at {found}")
    return found
'''
LINKED = '''
def as_start(*a, **k):
    """planted (K14.1 undone): start's copy made again as a linked worktree of the person's repo, sharing their store,
    settings, hooks and refs; its mark (the files of its git folder that name the save, none of git's own) carried over"""
    import os, shutil, subprocess
    rc = _planted_as_start(*a, **k)
    top = a[0]
    git = lambda *x, cwd=top: subprocess.run(["git", *x], cwd=cwd, stdin=subprocess.DEVNULL, capture_output=True)
    save = git("rev-parse", "HEAD").stdout.decode().strip()
    copy = os.path.join(os.path.dirname(top), os.path.basename(top) + "-worktrees", "auto-fix-" + save[:12])
    gd = os.path.join(copy, ".git")
    if rc != 0 or os.path.islink(copy) or not os.path.isdir(gd):
        return rc
    own = {"HEAD", "ORIG_HEAD", "FETCH_HEAD", "MERGE_HEAD", "packed-refs", "config", "index", "description", "COMMIT_EDITMSG", "shallow"}
    keep = {}
    for d, dirs, files in os.walk(gd):
        if d == gd:
            dirs[:] = [x for x in dirs if x not in ("objects", "refs", "logs", "hooks")]
        for n in files:
            p = os.path.join(d, n)
            if not (d == gd and n in own) and save.encode() in open(p, "rb").read():
                keep[os.path.relpath(p, gd)] = open(p, "rb").read()
    shutil.rmtree(copy)
    p = git("worktree", "add", copy, "auto-fix/" + save[:12])
    if p.returncode:
        raise RuntimeError("planted: git worktree add failed: " + p.stderr.decode(errors="replace"))
    wd = git("rev-parse", "--absolute-git-dir", cwd=copy).stdout.decode().strip()
    for rel, data in keep.items():
        os.makedirs(os.path.dirname(os.path.join(wd, rel)), exist_ok=True)
        open(os.path.join(wd, rel), "wb").write(data)
    return rc
'''
PLANTED_CAT = '''"""planted: answers as `git cat-file --batch` does, but gives each blob as a checkout would write it: with git's filters,
line-ending and attribute rules for its path (`git cat-file --filters`), in the repo git ran this alias in."""
import subprocess, sys
def git(*a):
    return subprocess.run(["git", *a], stdin=subprocess.DEVNULL, capture_output=True).stdout
where = {}
for ref in git("for-each-ref", "--format=%(objectname)", "refs/heads/").split() + [b"HEAD"]:
    for e in git("ls-tree", "-r", "-z", ref).split(b"\\0"):
        if b"\\t" in e:
            meta, path = e.split(b"\\t", 1)
            if meta.split()[1] == b"blob":
                where.setdefault(meta.split()[2], ref + b":" + path)
out = sys.stdout.buffer
for line in sys.stdin.buffer:
    name = line.strip()
    if not name:
        continue
    oid = git("rev-parse", "--verify", "-q", name).strip()
    kind = git("cat-file", "-t", oid).strip() if oid else b""
    if not kind:
        out.write(name + b" missing\\n")
        continue
    data = git("cat-file", "--filters", where[oid]) if kind == b"blob" and oid in where else git("cat-file", kind, oid)
    out.write(oid + b" " + kind + b" " + str(len(data)).encode() + b"\\n" + data + b"\\n")
    out.flush()
'''
if kind == "head-moved":
    text = guard_off("your work moved on while I was checking")
elif kind == "reader-unchecked":
    text = guard_off("reader ok")
elif kind == "case-sensitive":
    out, n = [], 0
    for line in text.split("\n"):
        if "nosec" in line:
            for pat, rep in ((r"re\.IGNORECASE\b", "0"), (r"re\.I\b", "0"), (r"\(\?i\)", ""), (r"\.lower\(\)", ""), (r"\.casefold\(\)", "")):
                line, k = re.subn(pat, rep, line); n += k
        out.append(line)
    if not n:
        no("no re.I, re.IGNORECASE, (?i), .lower() or .casefold() on a line that holds 'nosec'")
    text = "\n".join(out)
elif kind == "tried-without-commit":  # W7: an item sent with no commit on the fix branch counted as a fix tried
    old = "not tip or tip == save else"
    if text.count(old) != 1:
        no(f"finish's {old!r} is not there once")
    text = text.replace(old, "not tip else")
elif kind in ("no-lower-bound", "lower-bound-back"):  # F7 undone (abs dropped: any future time is in flight); F8 undone (0 <= back)
    old = "abs(time.time() - os.lstat(f).st_mtime) < 30 * 60"
    if text.count(old) != 1: no(f"start's age check {old!r} found {text.count(old)} times")
    text = text.replace(old, "time.time() - os.lstat(f).st_mtime < 30 * 60" if kind == "no-lower-bound"
                        else "0 <= time.time() - os.lstat(f).st_mtime < 30 * 60")
elif kind == "status-first-letter":  # K1 undone: only the first status letter says a rename's old path follows
    m = re.search(r"(?ms)^def _status\(.*?(?=^\S)", text)
    if not m: no("no `def _status`")
    body = m.group(0)
    pops = re.findall(r"(\w+) = (\w+)\.pop\(0\)", body)
    if len(pops) != 1: no(f"_status: want one `X = Y.pop(0)` (the entry read), found {len(pops)}")
    e, f = pops[0]
    lines = body.split("\n")
    at = [i for i, l in enumerate(lines) if f + ".pop(0)" in l]
    if len(at) != 2: no(f"_status: want two `{f}.pop(0)` (the entry, then a rename's old path), found {len(at)}")
    ind_pop = len(lines[at[1]]) - len(lines[at[1]].lstrip())
    k = next((i for i in range(at[1] - 1, at[0], -1) if lines[i].lstrip().startswith("if ")
              and len(lines[i]) - len(lines[i].lstrip()) < ind_pop), None)
    if k is None: no("_status: no `if` over the old path's pop")
    lines[k] = lines[k][:len(lines[k]) - len(lines[k].lstrip())] + f'if {e}[0] in "RC" and {f}:'
    text = text.replace(body, "\n".join(lines), 1)
elif kind == "secret-name-dropped":  # K5 undone: the rule name's secret words no longer make an item a secret
    import io, tokenize
    hits = []
    for tok in tokenize.generate_tokens(io.StringIO(text).readline):
        if tok.type != tokenize.STRING: continue
        try: v = ast.literal_eval(tok.string)
        except Exception: continue
        if isinstance(v, str) and all(w in v for w in ("secret", "hard", "passw", "credential")): hits.append(tok)
    if len(hits) != 1: no(f"want one string naming secret, hard(coded), passw(or)d and credential, found {len(hits)}")
    (sr, sc), (er, ec) = hits[0].start, hits[0].end
    if sr != er: no("the pattern string spans lines")
    lines = text.split("\n")
    lines[sr - 1] = lines[sr - 1][:sc] + '"(?!)"' + lines[sr - 1][ec:]  # a pattern that never matches
    text = "\n".join(lines)
elif kind == "git-env-left-in":  # K6 undone: the variables that point git elsewhere are left in the environment
    import io, tokenize
    names = ("GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE", "GIT_COMMON_DIR", "GIT_OBJECT_DIRECTORY",
             "GIT_ALTERNATE_OBJECT_DIRECTORIES", "GIT_NAMESPACE", "GIT_PREFIX")
    toks = []
    for tok in tokenize.generate_tokens(io.StringIO(text).readline):
        if tok.type == tokenize.STRING:
            try: v = ast.literal_eval(tok.string)
            except Exception: continue
            if v in names: toks.append((tok, v))
    if sum(v == "GIT_DIR" for _, v in toks) != 1: no(f"want the string 'GIT_DIR' once, found {sum(v == 'GIT_DIR' for _, v in toks)}")
    lines = text.split("\n")
    for tok, v in reversed(toks):  # each name becomes one git never reads, so nothing is removed
        (sr, sc), (er, ec) = tok.start, tok.end
        lines[sr - 1] = lines[sr - 1][:sc] + repr(v + "_LEFT_IN") + lines[sr - 1][ec:]
    text = "\n".join(lines)
elif kind == "outcome-recomputed":  # F1: finish run again works its outcome out anew instead of reading the recorded one
    old = 'if "outcome" not in run:'
    if text.count(old) != 1: no(f"{old!r} found {text.count(old)} times")
    text = text.replace(old, 'if True:')
elif kind == "recheck-all":
    head = "def recheck(before, result, first=None):\n"
    if text.count(head) != 1:
        no("recheck's own definition line is not there once")
    text = text.replace(head, head + """    if first:  # planted: every finding of the first scan is rechecked, not only the fixed items
        _f = os.path.join(os.path.dirname(os.path.abspath(before)), "planted-every-finding")
        with open(_f, "w", encoding="utf-8") as _o:
            _o.writelines(json.dumps({k: x[k] for k in FIELDS}) + "\\n" for x in read_findings(first)[1])
        before = _f
""")
elif kind == "pass-unguarded":  # R2's guard gone: in the function that runs the pass, every early exit before it runs
    tree = ast.parse(text)
    runs = [f for f in ast.walk(tree) if isinstance(f, ast.FunctionDef) and {"STANDIN", "MAKE_IT_AUTOSCAN_TEST_STANDIN_PASS"} & names(f)
            and any(isinstance(n, ast.Attribute) and n.attr in ("run", "Popen") for n in ast.walk(f))]
    if len(runs) != 1:
        no(f"want one function that reads the stand-in variable and runs a program, found {len(runs)}")
    off = 0
    for st in runs[0].body:
        if {"STANDIN", "MAKE_IT_AUTOSCAN_TEST_STANDIN_PASS"} & names(st):
            break
        if isinstance(st, ast.If) and any(isinstance(n, (ast.Return, ast.Raise)) for b in st.body for n in ast.walk(b)):
            st.test, off = ast.Constant(False), off + 1
    if not off:
        no(f"no `if` that returns or raises before {runs[0].name} reads the stand-in variable")
    text = ast.unparse(tree)
elif kind == "own-comparison-dropped":  # R1: bring-in trusts git alone
    text = guard_off("your unsaved changes touch the same files", first=True)
elif kind == "settings-top-only":  # guard 1 sees a settings file only at the top folder
    tree, n = ast.parse(text), 0
    for cmp in [x for x in ast.walk(tree) if isinstance(x, ast.Compare) and "SETTINGS" in names(x)]:
        if isinstance(cmp.left, ast.Call) and ast.unparse(cmp.left.func) == "os.path.basename":
            cmp.left = cmp.left.args[0]; n += 1
    if not n:
        no("no `os.path.basename(...) in SETTINGS`")
    text = ast.unparse(tree)
elif kind == "manifest-any-item":  # guard 3 allows a manifest beside any fixed item's file
    tree, n = ast.parse(text), 0
    for comp in [x for x in ast.walk(tree) if isinstance(x, (ast.SetComp, ast.ListComp, ast.GeneratorExp)) and "MANIFESTS" in names(x)]:
        for g in comp.generators:
            keep = [i for i in g.ifs if "packages" not in names(i)]
            n += len(g.ifs) - len(keep); g.ifs = keep
    if not n:
        no("no condition on an item's packages where MANIFESTS is used")
    text = ast.unparse(tree)
elif kind in ("fixit-skip-dropped", "fixit-skip-widened"):  # R12 in fix-it-results.py: no suite, or every npm suite, a browser one
    tree, n = ast.parse(fixit), 0
    docs = {id(s.value) for s in ast.walk(tree) if isinstance(s, ast.Expr)}  # docstrings and bare strings: not code
    for node in ast.walk(tree):
        if isinstance(node, ast.Constant) and isinstance(node.value, str) and id(node) not in docs and ("playwright" in node.value or "cypress" in node.value):
            for w in ("playwright", "cypress"):
                node.value = node.value.replace(w, "\0never" if kind == "fixit-skip-dropped" else "")
            n += 1
    if not n:
        no("no text naming playwright or cypress in fix-it-results.py")
    fixit = ast.unparse(tree)
elif kind == "no-app-not-passed":  # R12: check runs the suites without --no-app
    tree, n = ast.parse(text), 0
    for node in ast.walk(tree):
        if isinstance(node, ast.List) and any(isinstance(e, ast.Constant) and e.value == "--no-app" for e in node.elts) and not any(
                isinstance(e, ast.Constant) and e.value == "--list" for e in node.elts):
            node.elts = [e for e in node.elts if not (isinstance(e, ast.Constant) and e.value == "--no-app")]; n += 1
    if not n:
        no("no list holding --no-app (and not --list) in the program")
    text = ast.unparse(tree)
elif kind == "old-phrase":  # R11 undone: the old words for a fix that passed and was never brought in
    if "the step that adds it didn't finish" not in text:
        no("the fifth reason is not in the program")
    text = text.replace("the step that adds it didn't finish", "it was not brought in")
elif kind == "rescan-reads-copy":  # K10 undone: in check, the pass is handed the side copy (the command's last word)
    tree = ast.parse(text)
    f = pass_runner(tree)
    calls = [n for n in ast.walk(f) if isinstance(n, ast.Call) and isinstance(n.func, ast.Attribute) and n.func.attr in ("run", "Popen") and n.args]
    if len(calls) != 1:
        no(f"{f.name}: want one run or Popen of the pass, found {len(calls)}")
    calls[0].args[0] = ast.Call(ast.Name("_planted_rescan_reads_copy", ast.Load()), [calls[0].args[0]], [])
    tree.body[1:1] = ast.parse(SIDE_COPY + '''
def _planted_rescan_reads_copy(cmd):
    """planted: in check, the folder handed to the pass is the side copy"""
    import os
    return list(cmd[:-1]) + [_planted_side_copy()] if os.environ.get("AUTOSCAN_VERB") == "check" else cmd
''').body
    text = ast.unparse(tree)
elif kind == "tests-in-copy":  # K10 undone: the project's tests run in the side copy
    tree = ast.parse(text)
    holds = lambda f: any(isinstance(n, ast.List) and "--no-app" in consts(n.elts) and "--list" not in consts(n.elts) for n in ast.walk(f))
    fs = [f for f in ast.walk(tree) if isinstance(f, ast.FunctionDef) and holds(f)]
    fs = [f for f in fs if not any(g is not f and any(g is n for n in ast.walk(f)) for g in fs)]  # the innermost
    if len(fs) != 1:
        no(f"want one function holding a list with --no-app (and not --list), found {len(fs)}")
    kws = [k for n in ast.walk(fs[0]) if isinstance(n, ast.Call) for k in n.keywords if k.arg == "cwd"]
    if not kws:
        no(f"{fs[0].name}: no call with cwd=")
    for k in kws:
        k.value = ast.Call(ast.Name("_planted_side_copy", ast.Load()), [], [])
    tree.body[1:1] = ast.parse(SIDE_COPY).body
    text = ast.unparse(tree)
elif kind == "replace-objects-on":  # K11 undone: git's object replacement left on (the setting renamed: git never reads it)
    import io, tokenize
    hits = []
    for tok in tokenize.generate_tokens(io.StringIO(text).readline):
        v = tok.string if tok.type == tokenize.NAME else None
        if tok.type == tokenize.STRING:
            try: v = ast.literal_eval(tok.string)
            except Exception: continue
        if v == "GIT_NO_REPLACE_OBJECTS": hits.append(tok)
    if len(hits) != 1: no(f"want GIT_NO_REPLACE_OBJECTS once (a string or a keyword), found {len(hits)}")
    (sr, sc), (er, ec) = hits[0].start, hits[0].end
    lines = text.split("\n")
    new = "GIT_NO_REPLACE_OBJECTS_LEFT_ON" if hits[0].type == tokenize.NAME else repr("GIT_NO_REPLACE_OBJECTS_LEFT_ON")
    lines[sr - 1] = lines[sr - 1][:sc] + new + lines[sr - 1][ec:]
    text = "\n".join(lines)
elif kind == "export-filtered":  # K10 undone: the export written as a checkout writes it (git's filters), not raw blobs
    import shlex
    tree = ast.parse(text)
    seqs = lambda c: [s for s in [c.args] + [a.elts for a in c.args if isinstance(a, (ast.List, ast.Tuple))] if {"cat-file", "--batch"} <= set(consts(s))]
    hits = [s for n in ast.walk(tree) if isinstance(n, ast.Call) for s in seqs(n)]
    if len(hits) != 1:
        no(f"want one git call holding 'cat-file' and '--batch', found {len(hits)}")
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    script = os.path.join(os.path.dirname(dst), "planted-cat.py")
    open(script, "w", encoding="utf-8").write(PLANTED_CAT)
    i = consts(hits[0]).index("cat-file")
    i = [k for k, e in enumerate(hits[0]) if isinstance(e, ast.Constant)][i]
    hits[0][i:i + 1] = [ast.Constant("-c"), ast.Constant(f"alias.planted-cat=!{shlex.quote(sys.executable)} -I {shlex.quote(script)}"),
                        ast.Constant("planted-cat")]
    text = ast.unparse(tree)
elif kind in ("object-check-dropped", "link-refusal-dropped"):
    class Swap(ast.NodeTransformer):
        def __init__(self, old, new): self.old, self.new = old, new
        def visit(self, node): return self.new if node is self.old else self.generic_visit(node)
    tree = ast.parse(text)
    if kind == "object-check-dropped":  # K12 undone: in the top-level function holding the one `cat-file --batch` call (the
        # function that writes the export), the one == or != with a computed hash (a .hexdigest() or .digest() call, or a
        # name assigned from one there) always says the object matches its id
        batch = lambda n: isinstance(n, ast.Call) and any({"cat-file", "--batch"} <= set(consts(s)) for s in
                                                          [n.args] + [a.elts for a in n.args if isinstance(a, (ast.List, ast.Tuple))])
        fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and any(batch(n) for n in ast.walk(f))]
        if len(fs) != 1: no(f"want one top-level function holding a git call with 'cat-file' and '--batch', found {len(fs)}")
        hashed = lambda e: any(isinstance(n, ast.Call) and isinstance(n.func, ast.Attribute) and n.func.attr in ("hexdigest", "digest")
                               for n in ast.walk(e))
        held = {t.id for n in ast.walk(fs[0]) if isinstance(n, ast.Assign) and hashed(n.value) for t in n.targets if isinstance(t, ast.Name)}
        hits = [n for n in ast.walk(fs[0]) if isinstance(n, ast.Compare) and len(n.ops) == 1 and isinstance(n.ops[0], (ast.Eq, ast.NotEq))
                and any(hashed(e) or (isinstance(e, ast.Name) and e.id in held) for e in [n.left] + n.comparators)]
        if len(hits) != 1: no(f"{fs[0].name}: want one == or != with a computed hash, found {len(hits)}")
        new = ast.Constant(isinstance(hits[0].ops[0], ast.Eq))
    else:  # K13 undone: in as_check, the one comparison with mode 120000 (a str, bytes or 0o120000) never finds a link
        fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and f.name == "as_check"]
        if len(fs) != 1: no(f"want one `def as_check`, found {len(fs)}")
        lit = lambda e: isinstance(e, ast.Constant) and type(e.value) in (str, bytes, int) and e.value in ("120000", b"120000", 0o120000)
        link = lambda e: lit(e) or (isinstance(e, (ast.Tuple, ast.List, ast.Set)) and any(lit(x) for x in e.elts))
        hits = [n for n in ast.walk(fs[0]) if isinstance(n, ast.Compare) and any(link(e) for e in [n.left] + n.comparators)]
        if len(hits) != 1 or len(hits[0].ops) != 1: no(f"as_check: want one comparison (not chained) with mode 120000, found {len(hits)}")
        new = ast.Constant(not isinstance(hits[0].ops[0], (ast.Eq, ast.In, ast.Is)))
    text = ast.unparse(Swap(hits[0], new).visit(tree))
elif kind == "linked-copy":  # K14.1 undone: the copy made as a linked worktree again (start wrapped, the copy re-made after it)
    tree = ast.parse(text)
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and f.name == "as_start"]
    if len(fs) != 1: no(f"want one `def as_start`, found {len(fs)}")
    fs[0].name = "_planted_as_start"
    tree.body += ast.parse(LINKED).body
    text = ast.unparse(tree)
elif kind in ("check-fetch-dropped", "reader-fetches", "bring-in-fetches", "last-fetch-dropped"):
    # K14.4-6: the fetch is one top-level function holding the program's one git call with "fetch" (it returns None when it
    # worked); check calls it once, with the verb's own parameters only; every other call of it is the last fetch (one)
    tree = ast.parse(text)
    gitcall = lambda n: isinstance(n, ast.Call) and "fetch" in consts(n.args + [e for a in n.args if isinstance(a, (ast.List, ast.Tuple)) for e in a.elts])
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and any(gitcall(n) for n in ast.walk(f))]
    if len(fs) != 1: no(f"want one top-level function holding a git call with 'fetch', found {len(fs)}")
    fetch = fs[0].name
    calls = lambda node: [n for n in ast.walk(node) if isinstance(n, ast.Call) and isinstance(n.func, ast.Name) and n.func.id == fetch]
    top = {f.name: f for f in tree.body if isinstance(f, ast.FunctionDef)}
    if "as_check" not in top: no("no `def as_check`")
    in_check = calls(top["as_check"])
    if len(in_check) != 1: no(f"as_check: want one call of {fetch}, found {len(in_check)}")
    class Swap(ast.NodeTransformer):
        def __init__(self, old): self.old = old
        def visit(self, node): return ast.Constant(None) if any(node is o for o in self.old) else self.generic_visit(node)
    if kind == "check-fetch-dropped":  # the person's branch read as it is: the call answers "it worked" and fetches nothing
        tree = Swap(in_check).visit(tree)
    elif kind == "last-fetch-dropped":
        # K26.2: a function as_check itself calls (the seal's own fetch, after the checks pass) is check's, not the last fetch
        checks = {n.func.id for n in ast.walk(top["as_check"]) if isinstance(n, ast.Call) and isinstance(n.func, ast.Name)}
        other = [n for f in tree.body if isinstance(f, ast.FunctionDef) and f.name not in ("as_check", fetch) and f.name not in checks
                 for n in calls(f)]
        if len(other) != 1: no(f"want one call of {fetch} outside as_check and what it calls (the last fetch), found {len(other)}")
        tree = Swap(other).visit(tree)
    else:  # reader or bring-in fetches first, as check does
        f = top.get("as_reader" if kind == "reader-fetches" else "as_bring_in")
        if not f: no("no `def as_reader` / `def as_bring_in`")
        params = {a.arg for a in f.args.args}
        used = {n.id for n in ast.walk(in_check[0]) if isinstance(n, ast.Name)} - {fetch}
        if not used <= params: no(f"the call of {fetch} in as_check uses {sorted(used - params)}, which {f.name} does not have")
        import copy
        f.body.insert(0, ast.Expr(copy.deepcopy(in_check[0])))
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "mark-test-dropped":  # K14.2 undone: R2's third test (the copy holds this run's mark) gone
    text = guard_off("the side copy is missing or is not this check's copy")
elif kind == "hooks-on-in-bring-in":  # K14.7 undone: in as_bring_in, the one setting that turns hooks off renamed, so git ignores it
    tree = ast.parse(text)
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and f.name == "as_bring_in"]
    if len(fs) != 1: no(f"want one `def as_bring_in`, found {len(fs)}")
    hits = [n for n in ast.walk(fs[0]) if isinstance(n, ast.Constant) and isinstance(n.value, str) and n.value.lower().startswith("core.hookspath=")]
    if len(hits) != 1: no(f"as_bring_in: want one string starting core.hooksPath=, found {len(hits)}")
    hits[0].value = "make-it.plantedHooksLeftOn=" + hits[0].value[len("core.hooksPath="):]
    text = ast.unparse(tree)
elif kind in ("fetch-fsck-off", "fetch-hooks-on", "fetch-tags", "fetch-submodules", "fetch-unforced"):
    # K15.3: one of the fetch's own rules taken out, in the git call with "fetch" (in F, the one top-level function
    # holding it; K16.2's ls-remote beside it carries some of the same settings, and is not the fetch)
    tree = ast.parse(text)
    gitcall = lambda n: isinstance(n, ast.Call) and "fetch" in consts(n.args + [e for a in n.args if isinstance(a, (ast.List, ast.Tuple)) for e in a.elts])
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and any(gitcall(n) for n in ast.walk(f))]
    if len(fs) != 1: no(f"want one top-level function holding a git call with 'fetch', found {len(fs)}")
    f = fs[0]
    fcalls = [n for n in ast.walk(f) if gitcall(n)]
    if len(fcalls) != 1: no(f"{f.name}: want one git call with 'fetch', found {len(fcalls)}")
    strs = [n for n in ast.walk(fcalls[0]) if isinstance(n, ast.Constant) and isinstance(n.value, str)]
    if kind in ("fetch-fsck-off", "fetch-hooks-on"):  # the setting renamed: git reads no setting of that name
        key = "fetch.fsckobjects=" if kind == "fetch-fsck-off" else "core.hookspath="
        hits = [n for n in strs if n.value.lower().startswith(key)]
        if len(hits) != 1: no(f"{f.name}: want one string starting {key}, found {len(hits)}")
        hits[0].value = "make-it.planted" + kind.replace("-", "") + "=" + hits[0].value.split("=", 1)[1]
    elif kind in ("fetch-tags", "fetch-submodules"):  # the option dropped (put as a second --quiet): git's default again
        word = "--no-tags" if kind == "fetch-tags" else "--no-recurse-submodules"
        hits = [n for n in strs if n.value == word]
        if len(hits) != 1: no(f"{f.name}: want one string {word}, found {len(hits)}")
        hits[0].value = "--quiet"
    else:  # the refspec's + dropped
        js = [n for n in ast.walk(fcalls[0]) if isinstance(n, ast.JoinedStr) and n.values and isinstance(n.values[0], ast.Constant) and str(n.values[0].value).startswith("+")]
        if len(js) != 1: no(f"{f.name}: want one f-string starting + (the forced refspec), found {len(js)}")
        js[0].values[0].value = js[0].values[0].value[1:]
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "check-gone-dropped":  # K14.4's refusal gone: in as_check, the one `if` whose body holds "is gone"
    tree = ast.parse(text)
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and f.name == "as_check"]
    if len(fs) != 1: no(f"want one `def as_check`, found {len(fs)}")
    holds = lambda node: any(isinstance(n, ast.Constant) and isinstance(n.value, str) and "is gone" in n.value for b in node.body for n in ast.walk(b))
    ifs = [n for n in ast.walk(fs[0]) if isinstance(n, ast.If) and holds(n)]
    if len(ifs) != 1: no(f"as_check: want one `if` whose body holds 'is gone', found {len(ifs)}")
    ifs[0].test = ast.Constant(False)
    text = ast.unparse(tree)
elif kind in ("reader-tip-dropped", "bring-in-check-tip-dropped", "bring-in-reader-tip-dropped"):
    # K15.3: a "tip as it is now" comparison (an `== tip`) made True: in as_reader the one; in as_bring_in the one whose
    # other side reads the name check, or the one whose other side reads the name reader
    tree = ast.parse(text)
    fname = "as_reader" if kind == "reader-tip-dropped" else "as_bring_in"
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and f.name == fname]
    if len(fs) != 1: no(f"want one `def {fname}`, found {len(fs)}")
    tip = lambda x: isinstance(x, ast.Name) and x.id == "tip"
    cmps = [n for n in ast.walk(fs[0]) if isinstance(n, ast.Compare) and len(n.ops) == 1 and isinstance(n.ops[0], ast.Eq)
            and (tip(n.left) or tip(n.comparators[0]))]
    if kind != "reader-tip-dropped":
        who = "check" if kind == "bring-in-check-tip-dropped" else "reader"
        other = lambda n: n.comparators[0] if tip(n.left) else n.left
        cmps = [n for n in cmps if who in {x.id for x in ast.walk(other(n)) if isinstance(x, ast.Name)}]
    if len(cmps) != 1: no(f"{fname}: want one `== tip` comparison ({kind}), found {len(cmps)}")
    class Swap(ast.NodeTransformer):
        def visit(self, node): return ast.Constant(True) if node is cmps[0] else self.generic_visit(node)
    text = ast.unparse(ast.fix_missing_locations(Swap().visit(tree)))
elif kind == "r2-recheck-dropped":  # K15.3: R2 not asked again right before the copy is removed
    tree = ast.parse(text)
    has_str = lambda f, s: any(isinstance(n, ast.Constant) and isinstance(n.value, str) and s in n.value for n in ast.walk(f))
    r2 = [f for f in tree.body if isinstance(f, ast.FunctionDef) and has_str(f, "the side copy is missing or is not this check's copy")]
    if len(r2) != 1: no(f"want one top-level function holding R2's words, found {len(r2)}")
    called = lambda node, name: [n for n in ast.walk(node) if isinstance(n, ast.Call) and isinstance(n.func, ast.Name) and n.func.id == name]
    rmtree = lambda f: any(isinstance(n, ast.Attribute) and n.attr == "rmtree" for n in ast.walk(f))
    rm = [f for f in tree.body if isinstance(f, ast.FunctionDef) and called(f, r2[0].name) and rmtree(f)]
    if len(rm) != 1: no(f"want one top-level function calling {r2[0].name} and rmtree (the removal), found {len(rm)}")
    hits = called(rm[0], r2[0].name)
    if len(hits) != 1: no(f"{rm[0].name}: want one call of {r2[0].name}, found {len(hits)}")
    class Swap(ast.NodeTransformer):
        def visit(self, node): return ast.Constant(None) if node is hits[0] else self.generic_visit(node)
    text = ast.unparse(ast.fix_missing_locations(Swap().visit(tree)))
elif kind == "merge-refusal-dropped":  # K15.4 undone
    text = guard_off("the fix holds a merge")
elif kind == "refetch-dropped":  # K15.1 undone: finish run again does not fetch again (its outcome as first recorded)
    # in as_finish, the one call of the fetch's function F (the one top-level function holding the git call with
    # "fetch"), or of a top-level function that calls F, becomes None. (A git stand-in that only skips the fetch is no
    # longer this: K16.2's ls-remote compare calls a skipped fetch failed, and the copy is LEFT.)
    tree = ast.parse(text)
    gitcall = lambda n: isinstance(n, ast.Call) and "fetch" in consts(n.args + [e for a in n.args if isinstance(a, (ast.List, ast.Tuple)) for e in a.elts])
    top = {f.name: f for f in tree.body if isinstance(f, ast.FunctionDef)}
    fs = [f for f in top.values() if any(gitcall(n) for n in ast.walk(f))]
    if len(fs) != 1: no(f"want one top-level function holding a git call with 'fetch', found {len(fs)}")
    calls = lambda g, name: [n for n in ast.walk(g) if isinstance(n, ast.Call) and isinstance(n.func, ast.Name) and n.func.id == name]
    reach = {fs[0].name} | {n for n, g in top.items() if calls(g, fs[0].name)}
    if "as_finish" not in top: no("want one `def as_finish`, found 0")
    hits = [n for n in ast.walk(top["as_finish"]) if isinstance(n, ast.Call) and isinstance(n.func, ast.Name) and n.func.id in reach]
    if len(hits) != 1: no(f"as_finish: want one call that fetches, found {len(hits)}")
    class Swap(ast.NodeTransformer):
        def visit(self, node): return ast.Constant(None) if node is hits[0] else self.generic_visit(node)
    text = ast.unparse(ast.fix_missing_locations(Swap().visit(tree)))
elif kind in ("k17-condition-dropped", "retry-follows-links", "record-after-rename"):
    tree = ast.parse(text)
    top = {f.name: f for f in tree.body if isinstance(f, ast.FunctionDef)}
    called = lambda node, name: [n for n in ast.walk(node) if isinstance(n, ast.Call) and isinstance(n.func, ast.Name) and n.func.id == name]
    has_str = lambda f, s: any(isinstance(n, ast.Constant) and isinstance(n.value, str) and s in n.value for n in ast.walk(f))
    rmtree = lambda f: any(isinstance(n, ast.Attribute) and n.attr == "rmtree" for n in ast.walk(f))
    r2 = [f for f in top.values() if has_str(f, "the side copy is missing or is not this check's copy")]
    if len(r2) != 1: no(f"want one top-level function holding R2's words, found {len(r2)}")
    rm = [f for f in top.values() if called(f, r2[0].name) and rmtree(f)]
    if len(rm) != 1: no(f"want one top-level function calling {r2[0].name} and rmtree (the removal), found {len(rm)}")
    if kind == "k17-condition-dropped":
        # K17.1 undone: the one top-level function holding the git call `merge-base --is-ancestor ... HEAD` (whether the
        # fix branch holds something the person's branch does not) gets back 558ade7d's body: its tip in HEAD, nothing else
        anc = lambda n: isinstance(n, ast.Call) and {"merge-base", "--is-ancestor", "HEAD"} <= set(consts(n.args))
        fs = [f for f in top.values() if any(anc(n) for n in ast.walk(f))]
        if len(fs) != 1: no(f"want one top-level function holding a git call with merge-base --is-ancestor and HEAD, found {len(fs)}")
        a = [x.arg for x in fs[0].args.args]
        if len(a) < 2: no(f"{fs[0].name}: want (top, save, ...), found {a}")
        fs[0].body = ast.parse(f'tip = _rev({a[0]}, "refs/heads/" + _branch({a[1]}))\n'
                               f'return bool(tip and tip != {a[1]} and _git({a[0]}, "merge-base", "--is-ancestor", tip, "HEAD", check=False).returncode)').body
    elif kind == "retry-follows-links":
        # K17.3 undone: the removal's retry goes through links. The one `for` in the removal (and the top-level functions
        # it calls) whose body holds os.chmod: in its iterable (and the top-level function that iterable calls), the one
        # os.path.islink call becomes False
        scope = [rm[0]] + [top[n.func.id] for n in ast.walk(rm[0]) if isinstance(n, ast.Call) and isinstance(n.func, ast.Name) and n.func.id in top and n.func.id != rm[0].name]
        chm = lambda node: any(isinstance(n, ast.Call) and isinstance(n.func, ast.Attribute) and n.func.attr == "chmod" for b in node.body for n in ast.walk(b))
        loops = list({id(n): n for g in scope for n in ast.walk(g) if isinstance(n, ast.For) and chm(n)}.values())
        if len(loops) != 1: no(f"{rm[0].name} and what it calls: want one `for` whose body holds os.chmod, found {len(loops)}")
        where = [loops[0].iter] + [top[n.func.id] for n in ast.walk(loops[0].iter) if isinstance(n, ast.Call) and isinstance(n.func, ast.Name) and n.func.id in top]
        isl = lambda n: isinstance(n, ast.Call) and isinstance(n.func, ast.Attribute) and n.func.attr == "islink"
        hits = list({id(n): n for w in where for n in ast.walk(w) if isl(n)}.values())
        if len(hits) != 1: no(f"the retry's iterable: want one os.path.islink call, found {len(hits)}")
        class Swap(ast.NodeTransformer):
            def visit(self, node): return ast.Constant(False) if node is hits[0] else self.generic_visit(node)
        tree = Swap().visit(tree)
    else:
        # K17.3 undone: the record written after the rename. In as_finish, the `if` whose body holds the string that begins
        # KEPT: its one statement that is a plain call of a top-level function (the run file saved) moves to right after
        # the statement in as_finish that calls the removal
        if "as_finish" not in top: no("want one `def as_finish`, found 0")
        fin = top["as_finish"]
        kstr = lambda n: (isinstance(n, ast.Constant) and isinstance(n.value, str) and n.value.startswith("KEPT ")) or \
            (isinstance(n, ast.JoinedStr) and n.values and isinstance(n.values[0], ast.Constant) and str(n.values[0].value).startswith("KEPT "))
        ifs = [n for n in ast.walk(fin) if isinstance(n, ast.If) and any(kstr(x) for b in n.body for x in ast.walk(b))
               and not any(isinstance(y, ast.If) and y is not n and any(kstr(x) for b in y.body for x in ast.walk(b)) for b in n.body for y in ast.walk(b))]
        if len(ifs) != 1: no(f"as_finish: want one innermost `if` whose body holds a string that begins KEPT, found {len(ifs)}")
        saves = [s for s in ifs[0].body if isinstance(s, ast.Expr) and isinstance(s.value, ast.Call) and isinstance(s.value.func, ast.Name) and s.value.func.id in top]
        if len(saves) != 1: no(f"as_finish: that `if`: want one plain call of a top-level function, found {len(saves)}")
        at = [i for i, s in enumerate(fin.body) if called(s, rm[0].name)]
        if len(at) != 1: no(f"as_finish: want one statement calling {rm[0].name}, found {len(at)}")
        ifs[0].body.remove(saves[0])
        if not ifs[0].body: ifs[0].body = [ast.Pass()]
        fin.body.insert(at[0] + 1, saves[0])
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind in ("D-without-the-ancestor-check", "D-when-not-added", "start-cleans-without-the-run"):
    tree = ast.parse(text)
    top = {f.name: f for f in tree.body if isinstance(f, ast.FunctionDef)}
    called = lambda node, name: [n for n in ast.walk(node) if isinstance(n, ast.Call) and isinstance(n.func, ast.Name) and n.func.id == name]
    has_str = lambda f, s: any(isinstance(n, ast.Constant) and isinstance(n.value, str) and s in n.value for n in ast.walk(f))
    rmtree = lambda f: any(isinstance(n, ast.Attribute) and n.attr == "rmtree" for n in ast.walk(f))
    r2 = [f for f in top.values() if has_str(f, "the side copy is missing or is not this check's copy")]
    if len(r2) != 1: no(f"want one top-level function holding R2's words, found {len(r2)}")
    rm = [f for f in top.values() if called(f, r2[0].name) and rmtree(f)]
    if len(rm) != 1: no(f"want one top-level function calling {r2[0].name} and rmtree (the removal), found {len(rm)}")
    if kind == "start-cleans-without-the-run":
        # K18.2 undone: in as_start, the one call of the removal that passes the stopped session's run (a keyword, or an
        # argument past the fifth) passes it no more
        if "as_start" not in top: no("want one `def as_start`, found 0")
        hits = [n for n in called(top["as_start"], rm[0].name) if n.keywords or len(n.args) > 5]
        if len(hits) != 1: no(f"as_start: want one call of {rm[0].name} passing the run (a keyword or a sixth argument), found {len(hits)}")
        hits[0].args, hits[0].keywords = hits[0].args[:5], []
    else:
        # K18.1 / K18.3 undone: in the removal, the one innermost `if` whose body holds the git call with "-D"; its test is an `and`
        # of operands: the one asking `merge-base --is-ancestor` is dropped (K18.1), or the one reading "added" becomes
        # the bare run it reads (K18.3: any run, added or not)
        dcall = lambda n: isinstance(n, ast.Call) and "-D" in consts(n.args)
        holds = lambda n: isinstance(n, ast.If) and any(dcall(x) for b in n.body for x in ast.walk(b))
        ifs = [n for n in ast.walk(rm[0]) if holds(n) and not any(holds(y) for b in n.body for y in ast.walk(b))]
        if len(ifs) != 1: no(f"{rm[0].name}: want one innermost `if` whose body holds the git call with -D, found {len(ifs)}")
        test = ifs[0].test
        if not (isinstance(test, ast.BoolOp) and isinstance(test.op, ast.And)): no(f"{rm[0].name}: the -D `if` is not an `and` of operands")
        if kind == "D-without-the-ancestor-check":
            ops = [v for v in test.values if any(isinstance(n, ast.Call) and "--is-ancestor" in consts(n.args) for n in ast.walk(v))]
            if len(ops) != 1: no(f"{rm[0].name}: the -D `if`: want one operand asking merge-base --is-ancestor, found {len(ops)}")
            test.values.remove(ops[0])
        else:
            ops = [v for v in test.values if any(isinstance(n, ast.Constant) and n.value == "added" for n in ast.walk(v))]
            if len(ops) != 1: no(f"{rm[0].name}: the -D `if`: want one operand reading 'added', found {len(ops)}")
            params = {a.arg for a in rm[0].args.args}
            names = {n.id for n in ast.walk(ops[0]) if isinstance(n, ast.Name) and n.id in params}
            if len(names) != 1: no(f"{rm[0].name}: that operand: want one parameter it reads (the run), found {sorted(names)}")
            test.values[test.values.index(ops[0])] = ast.Name(names.pop(), ast.Load())
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "case-check-dropped":  # K19.1 undone: the check that each saved name landed as itself (K22.1's words)
    text = guard_off("doesn't land on this disk exactly as it was saved")
elif kind == "old-reason-back":  # K22.1 undone: the one string literal (an f-string's literal part counts) holding the
    # ruled reason's words after `<name>: ` says the old reason again
    new = ("this name doesn't land on this disk exactly as it was saved (two saved names that differ only in upper and lower "
           "case, or a disk that stores accents another way), so the check can't run here")
    old = ("two saved names are one name to this disk (they differ only in upper and lower case, or in how an accent is "
           "stored), so it can't keep them apart")
    tree = ast.parse(text)
    hits = [n for n in ast.walk(tree) if isinstance(n, ast.Constant) and isinstance(n.value, str) and new in n.value]
    if len(hits) != 1: no(f"want one string literal holding K22.1's reason word for word, found {len(hits)}")
    hits[0].value = hits[0].value.replace(new, old)
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "git-killed":  # K22.2 (a) undone: the hold (the one top-level function or class other than main that calls
    # signal.signal) swaps no handler, so a stop kills the git that writes to the person's repo, as before
    tree = ast.parse(text)
    sig = lambda n: isinstance(n, ast.Call) and isinstance(n.func, ast.Attribute) and n.func.attr == "signal" \
        and isinstance(n.func.value, ast.Name) and n.func.value.id == "signal"
    holds = [f for f in tree.body if isinstance(f, (ast.FunctionDef, ast.ClassDef)) and f.name != "main" and any(sig(n) for n in ast.walk(f))]
    if len(holds) != 1: no(f"want one top-level function or class other than main that calls signal.signal (the hold), found {len(holds)}")
    class Swap(ast.NodeTransformer):
        def visit_Call(self, node):
            self.generic_visit(node)
            return ast.Constant(None) if sig(node) else node
    Swap().visit(holds[0])
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "repairs-again":  # K25.1 undone: in `def _put_back` (its first parameter the project's top, its last the run),
    # right before the one innermost statement holding "the step that adds it didn't finish" (the not-added record), the
    # program writes again: each file the save has that the fix changes, checked out from the save into the person's
    # index and files (git checkout -f <save> -- <name>, hooks off), as K23's put-back did
    tree = ast.parse(text)
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and f.name == "_put_back"]
    if len(fs) != 1: no(f"want one `def _put_back`, found {len(fs)}")
    args = [a.arg for a in fs[0].args.args]
    if len(args) < 2: no(f"_put_back: want the project's top first and the run last, found {args}")
    words = "the step that adds it didn't finish"
    has = lambda node: any(isinstance(n, ast.Constant) and isinstance(n.value, str) and words in n.value for n in ast.walk(node))
    stmts = [n for n in ast.walk(fs[0]) if isinstance(n, ast.stmt) and has(n)]
    inner = [s for s in stmts if not any(o is not s and has(o) and any(o is n for n in ast.walk(s)) for o in stmts)]
    if len(inner) != 1: no(f"_put_back: want one innermost statement holding {words!r}, found {len(inner)}")
    top, run = args[0], args[-1]
    repair = ast.parse(
        f'for _k25 in _git({top}, "diff", "--no-ext-diff", "--no-color", "--name-only", "-z", "--diff-filter=MD", {run}["save"], {run}["bring_in"]["merging"], '
        f'check=False).stdout.decode("utf-8", "surrogateescape").split("\\0"):\n'
        f'    _k25 and _git({top}, "-c", "core.hooksPath=/dev/null", "--literal-pathspecs", "checkout", "-f", {run}["save"], '
        f'"--", _k25, check=False)\n').body
    for node in ast.walk(fs[0]):
        for field in ("body", "orelse", "finalbody"):
            block = getattr(node, field, None)
            if isinstance(block, list) and any(s is inner[0] for s in block):
                i = [j for j, s in enumerate(block) if s is inner[0]][0]
                block[i:i] = repair
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "added-by-head":  # K25.2 undone: in `def _put_back` (its first parameter the project's top, its last the run),
    # the one `if` whose body (at any depth) holds a dict with the key "added" and the value True: its test becomes
    # `_rev(<top>, "HEAD") == <run>["bring_in"]["merging"]` (what HEAD points at, as before)
    tree = ast.parse(text)
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and f.name == "_put_back"]
    if len(fs) != 1: no(f"want one `def _put_back`, found {len(fs)}")
    args = [a.arg for a in fs[0].args.args]
    if len(args) < 2: no(f"_put_back: want the project's top first and the run last, found {args}")
    yes = lambda d: isinstance(d, ast.Dict) and any(isinstance(k, ast.Constant) and k.value == "added" and isinstance(v, ast.Constant)
                                                    and v.value is True for k, v in zip(d.keys, d.values))
    hits = [n for n in ast.walk(fs[0]) if isinstance(n, ast.If) and any(yes(d) for b in n.body for d in ast.walk(b))]
    if len(hits) != 1: no(f"_put_back: want one `if` whose body holds {{'added': True}}, found {len(hits)}")
    hits[0].test = ast.parse(f'_rev({args[0]}, "HEAD") == {args[-1]}["bring_in"]["merging"]', mode="eval").body
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "inside-by-string":  # K25.3 undone: the one top-level `def _inside` (the project's top first, the path second)
    # compares path strings again, as K22.3 did: links resolved, then the path must start with the project's own
    tree = ast.parse(text)
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and f.name == "_inside"]
    if len(fs) != 1 or len(fs[0].args.args) != 2: no(f"want one `def _inside` with two parameters (top, path), found {len(fs)}")
    top, path = (a.arg for a in fs[0].args.args)
    fs[0].body = ast.parse(f"real, mine = os.path.realpath({path}), os.path.realpath({top})\n"
                           "return real == mine or real.startswith(mine + os.sep)\n").body
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "own-group-again":  # K23.1 undone: in _git, the one start_new_session=True becomes False (git runs in the
    # program's own process group again, so a stop sent to the group reaches it)
    tree = ast.parse(text)
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and f.name == "_git"]
    if len(fs) != 1: no(f"want one `def _git`, found {len(fs)}")
    hits = [k for k in ast.walk(fs[0]) if isinstance(k, ast.keyword) and k.arg == "start_new_session"
            and isinstance(k.value, ast.Constant) and k.value.value is True]
    if len(hits) != 1: no(f"_git: want one start_new_session=True, found {len(hits)}")
    hits[0].value = ast.Constant(False)
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind in ("start-skips-put-back", "lock-raw-words"):
    tree = ast.parse(text)
    top = {f.name: f for f in tree.body if isinstance(f, ast.FunctionDef)}
    if kind == "start-skips-put-back":  # K23.3 undone: in as_start, the one call of _put_back becomes None
        if "as_start" not in top: no("want one `def as_start`, found 0")
        hits = [n for n in ast.walk(top["as_start"]) if isinstance(n, ast.Call) and isinstance(n.func, ast.Name) and n.func.id == "_put_back"]
        if len(hits) != 1: no(f"as_start: want one call of _put_back, found {len(hits)}")
        class Swap(ast.NodeTransformer):
            def visit(self, node): return ast.Constant(None) if node is hits[0] else self.generic_visit(node)
        Swap().visit(top["as_start"])
    else:  # K23.5 undone: in _why, the one `if` whose body calls the function that says a lock plainly is never taken
        words = [f.name for f in top.values() if any(isinstance(n, ast.Constant) and isinstance(n.value, str)
                                                     and "a git that was stopped may have left it" in n.value for n in ast.walk(f))]
        if len(words) != 1: no(f"want one top-level function holding 'a git that was stopped may have left it', found {len(words)}")
        if "_why" not in top: no("want one `def _why`, found 0")
        calls = lambda node: any(isinstance(n, ast.Call) and isinstance(n.func, ast.Name) and n.func.id == words[0] for b in node.body for n in ast.walk(b))
        hits = [n for n in ast.walk(top["_why"]) if isinstance(n, ast.If) and calls(n)]
        if len(hits) != 1: no(f"_why: want one `if` whose body calls {words[0]}, found {len(hits)}")
        hits[0].test = ast.Constant(False)
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "pipes-again":  # K24.1 undone: in _git, the one call with start_new_session=True (git that writes to the
    # person's repo) has its stdout and stderr keywords made subprocess.PIPE: git's output goes to pipes again
    tree = ast.parse(text)
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and f.name == "_git"]
    if len(fs) != 1: no(f"want one `def _git`, found {len(fs)}")
    alone = lambda n: any(k.arg == "start_new_session" and isinstance(k.value, ast.Constant) and k.value.value is True for k in n.keywords)
    hits = [n for n in ast.walk(fs[0]) if isinstance(n, ast.Call) and alone(n)]
    if len(hits) != 1: no(f"_git: want one call with start_new_session=True, found {len(hits)}")
    ks = [k for k in hits[0].keywords if k.arg in ("stdout", "stderr")]
    if len(ks) != 2: no(f"_git: want its start_new_session=True call to name stdout= and stderr=, found {len(ks)} of them")
    for k in ks:
        k.value = ast.parse("subprocess.PIPE", mode="eval").body
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "hup-not-held":  # K24.1 undone: the hold (the one top-level function or class other than main that calls
    # signal.signal) takes SIGHUP no more: its one signal.SIGHUP, an element of a tuple or list, is taken out
    tree = ast.parse(text)
    sig = lambda n: isinstance(n, ast.Call) and isinstance(n.func, ast.Attribute) and n.func.attr == "signal" \
        and isinstance(n.func.value, ast.Name) and n.func.value.id == "signal"
    holds = [f for f in tree.body if isinstance(f, (ast.FunctionDef, ast.ClassDef)) and f.name != "main" and any(sig(n) for n in ast.walk(f))]
    if len(holds) != 1: no(f"want one top-level function or class other than main that calls signal.signal (the hold), found {len(holds)}")
    hup = lambda e: isinstance(e, ast.Attribute) and e.attr == "SIGHUP"
    hits = [n for n in ast.walk(holds[0]) if isinstance(n, (ast.Tuple, ast.List)) and any(hup(e) for e in n.elts)]
    if len(hits) != 1 or sum(1 for n in ast.walk(holds[0]) if hup(n)) != 1:
        no(f"the hold: want one signal.SIGHUP, an element of a tuple or list, found {len(hits)}")
    hits[0].elts = [e for e in hits[0].elts if not hup(e)]
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "no-waiting-line":  # K24.2 undone: the one innermost statement holding K24.2's words (an f-string's
    # literal part counts) becomes `pass`: a stop while git is held says nothing
    tree = ast.parse(text)
    words = "waiting for git to finish changing your project"
    has = lambda node: any(isinstance(n, ast.Constant) and isinstance(n.value, str) and words in n.value for n in ast.walk(node))
    stmts = [n for n in ast.walk(tree) if isinstance(n, ast.stmt) and has(n)]
    inner = [s for s in stmts if not any(o is not s and has(o) and any(o is n for n in ast.walk(s)) for o in stmts)]
    if len(inner) != 1: no(f"want one innermost statement holding {words!r}, found {len(inner)}")
    class Swap(ast.NodeTransformer):
        def visit(self, node): return ast.Pass() if node is inner[0] else self.generic_visit(node)
    text = ast.unparse(ast.fix_missing_locations(Swap().visit(tree)))
elif kind == "finish-writes-not-held":  # K24.5 undone: in as_finish, the one `with _held():` whose body calls
    # _write_todo is gone (its body runs unheld): a stop during TODO.md's write or the marker's git ends the program there
    tree = ast.parse(text)
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and f.name == "as_finish"]
    if len(fs) != 1: no(f"want one `def as_finish`, found {len(fs)}")
    held = lambda w: any(isinstance(i.context_expr, ast.Call) and isinstance(i.context_expr.func, ast.Name) and i.context_expr.func.id == "_held" for i in w.items)
    todo = lambda w: any(isinstance(n, ast.Call) and isinstance(n.func, ast.Name) and n.func.id == "_write_todo" for b in w.body for n in ast.walk(b))
    hits = [n for n in ast.walk(fs[0]) if isinstance(n, ast.With) and held(n) and todo(n)]
    if len(hits) != 1: no(f"as_finish: want one `with _held():` whose body calls _write_todo, found {len(hits)}")
    class Swap(ast.NodeTransformer):
        def visit(self, node): return node.body if node is hits[0] else self.generic_visit(node)
    text = ast.unparse(ast.fix_missing_locations(Swap().visit(tree)))
elif kind in ("start-path-test-dropped", "copy-recorded-after-clone"):
    tree = ast.parse(text)
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and f.name == "as_start"]
    if len(fs) != 1: no(f"want one `def as_start`, found {len(fs)}")
    if kind == "start-path-test-dropped":  # K22.3 undone: in as_start, the one innermost `if` whose body holds a string
        # that begins NOT RUN: its test becomes False
        notrun = lambda node: any(isinstance(n, ast.Constant) and isinstance(n.value, str) and n.value.startswith("NOT RUN")
                                  for b in node.body for n in ast.walk(b))
        hits = [n for n in ast.walk(fs[0]) if isinstance(n, ast.If) and notrun(n)]
        inner = [h for h in hits if not any(o is not h and any(o is n for b in h.body for n in ast.walk(b)) for o in hits)]
        if len(inner) != 1: no(f"as_start: want one innermost `if` whose body holds a string that begins 'NOT RUN', found {len(inner)}")
        inner[0].test = ast.Constant(False)
    else:  # K22.5 undone: in as_start, the one statement of its own body, before the one holding "clone", that is a plain
        # call of _save_run (the copy's path recorded as this run's) moves to right after the first `for` after it
        body = fs[0].body
        at = [i for i, s in enumerate(body) if "clone" in {n.value for n in ast.walk(s) if isinstance(n, ast.Constant)}]
        if not at: no("as_start: want a statement holding 'clone', found 0")
        recs = [s for s in body[:at[0]] if isinstance(s, ast.Expr) and isinstance(s.value, ast.Call)
                and isinstance(s.value.func, ast.Name) and s.value.func.id == "_save_run"]
        if len(recs) != 1: no(f"as_start: want one plain call of _save_run before the clone, found {len(recs)}")
        loops = [i for i, s in enumerate(body) if i > at[0] and isinstance(s, ast.For)]
        if not loops: no("as_start: want a `for` after the statement holding 'clone' (the steps run), found 0")
        body.insert(loops[0] + 1, recs[0])
        body.remove(recs[0])
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "reports-not-recorded":  # K22.4 undone: in the function that runs the pass, the one statement of its own body,
    # before the one that runs the program, that is a plain call of a top-level function (the record) is removed
    tree = ast.parse(text)
    f = pass_runner(tree)
    top = {g.name for g in tree.body if isinstance(g, ast.FunctionDef)}
    at = [i for i, s in enumerate(f.body) if any(isinstance(n, ast.Attribute) and n.attr in ("run", "Popen") for n in ast.walk(s))]
    if not at: no(f"{f.name}: want a statement that runs the program, found 0")
    recs = [s for s in f.body[:at[0]] if isinstance(s, ast.Expr) and isinstance(s.value, ast.Call)
            and isinstance(s.value.func, ast.Name) and s.value.func.id in top]
    if len(recs) != 1: no(f"{f.name}: want one plain call of a top-level function before the pass runs (the record), found {len(recs)}")
    f.body.remove(recs[0])
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind in ("top-folder-only", "stop-swallowed"):
    tree = ast.parse(text)
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and f.name == "_export"]
    if len(fs) != 1: no(f"want one `def _export`, found {len(fs)}")
    if kind == "top-folder-only":  # K20.1 undone: in _export, the one `for` whose iterable splits a name by b"/": its one
        # step down (an assignment of an os.path.join) becomes `break`, so only each name's top folder is checked
        splits = lambda n: any(isinstance(x, ast.Call) and isinstance(x.func, ast.Attribute) and x.func.attr == "split"
                               and consts(x.args) == [b"/"] for x in ast.walk(n))
        loops = [n for n in ast.walk(fs[0]) if isinstance(n, ast.For) and splits(n.iter)]
        if len(loops) != 1: no(f"_export: want one `for` over a name split by b'/', found {len(loops)}")
        steps = [s for s in loops[0].body if isinstance(s, ast.Assign) and isinstance(s.value, ast.Call)
                 and isinstance(s.value.func, ast.Attribute) and s.value.func.attr == "join"]
        if len(steps) != 1: no(f"_export: that `for`: want one step down (x = os.path.join(...)), found {len(steps)}")
        loops[0].body[loops[0].body.index(steps[0])] = ast.Break()
    else:  # K20.2 undone: in _export, the one place that names Stopped (the `if` that re-raises it, or an `except
        # Stopped`) is removed, so a stop while the fix is copied out is swallowed as a failed export
        named = lambda n: any(isinstance(x, ast.Name) and x.id == "Stopped" for x in ast.walk(n))
        ifs = [n for n in ast.walk(fs[0]) if isinstance(n, ast.If) and named(n.test)]
        hs = [n for n in ast.walk(fs[0]) if isinstance(n, ast.ExceptHandler) and n.type is not None and named(n.type)]
        if len(ifs) + len(hs) != 1: no(f"_export: want one `if` or `except` naming Stopped, found {len(ifs) + len(hs)}")
        class Drop(ast.NodeTransformer):
            def visit_If(self, node): return ast.Pass() if ifs and node is ifs[0] else self.generic_visit(node)
            def visit_Try(self, node):
                self.generic_visit(node)
                node.handlers = [h for h in node.handlers if not (hs and h is hs[0])]
                return node
        tree = Drop().visit(tree)
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "export-oserror-only":  # K19.2 undone: in _export, the one handler that catches more than OSError catches only it
    tree = ast.parse(text)
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and f.name == "_export"]
    if len(fs) != 1: no(f"want one `def _export`, found {len(fs)}")
    hs = [h for h in ast.walk(fs[0]) if isinstance(h, ast.ExceptHandler) and not (isinstance(h.type, ast.Name) and h.type.id == "OSError")]
    if len(hs) != 1: no(f"_export: want one except that catches more than OSError, found {len(hs)}")
    hs[0].type = ast.Name("OSError", ast.Load())
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "symbolic-ref-short":  # K19.3 undone: the one git call holding "symbolic-ref" asks for the short name again
    tree = ast.parse(text)
    hits = [n for n in ast.walk(tree) if isinstance(n, ast.Call) and any(isinstance(a, ast.Constant) and a.value == "symbolic-ref" for a in n.args)]
    if len(hits) != 1: no(f"want one call holding 'symbolic-ref', found {len(hits)}")
    i = [j for j, a in enumerate(hits[0].args) if isinstance(a, ast.Constant) and a.value == "symbolic-ref"][0]
    hits[0].args.insert(i + 1, ast.Constant("--short"))
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "identity-author-dropped":  # K19.4 undone: the one tuple or list of the keys copied (holding "user.name")
    tree = ast.parse(text)            # loses each "author.*" and "committer.*" key
    hits = [n for n in ast.walk(tree) if isinstance(n, (ast.Tuple, ast.List)) and "user.name" in consts(n.elts)]
    if len(hits) != 1: no(f"want one tuple or list holding 'user.name', found {len(hits)}")
    keep = [e for e in hits[0].elts if not (isinstance(e, ast.Constant) and isinstance(e.value, str) and e.value.startswith(("author.", "committer.")))]
    if len(keep) == len(hits[0].elts): no("that tuple holds no author.* or committer.* key")
    hits[0].elts = keep
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "kept-line-dropped":  # K16.1 undone: the one string that begins the KEPT line made empty (a blank line instead)
    tree = ast.parse(text)
    starts = lambda n: (isinstance(n, ast.Constant) and isinstance(n.value, str) and n.value.startswith("KEPT ")) or \
        (isinstance(n, ast.JoinedStr) and n.values and isinstance(n.values[0], ast.Constant) and str(n.values[0].value).startswith("KEPT "))
    hits = [n for n in ast.walk(tree) if starts(n) and not (isinstance(n, ast.Constant) and any(isinstance(j, ast.JoinedStr) and n in j.values for j in ast.walk(tree)))]
    if len(hits) != 1: no(f"want one string that begins 'KEPT ', found {len(hits)}")
    class Swap(ast.NodeTransformer):
        def visit(self, node): return ast.Constant("") if node is hits[0] else self.generic_visit(node)
    text = ast.unparse(ast.fix_missing_locations(Swap().visit(tree)))
elif kind == "ls-remote-compare-dropped":  # K16.2 undone: a fetch that did not bring the copy's tip counts as one that worked
    text = guard_off("the fetched branch is not the side copy's")
elif kind == "removal-chmod-dropped":  # K16.3 undone: the removal's retry no longer opens a folder before it goes in
    # the removal: the one top-level function calling R2's function and rmtree; it and the top-level functions it calls
    # hold one os.chmod, which becomes None (not made)
    tree = ast.parse(text)
    has_str = lambda f, s: any(isinstance(n, ast.Constant) and isinstance(n.value, str) and s in n.value for n in ast.walk(f))
    r2 = [f for f in tree.body if isinstance(f, ast.FunctionDef) and has_str(f, "the side copy is missing or is not this check's copy")]
    if len(r2) != 1: no(f"want one top-level function holding R2's words, found {len(r2)}")
    called = lambda node, name: [n for n in ast.walk(node) if isinstance(n, ast.Call) and isinstance(n.func, ast.Name) and n.func.id == name]
    rmtree = lambda f: any(isinstance(n, ast.Attribute) and n.attr == "rmtree" for n in ast.walk(f))
    top = {f.name: f for f in tree.body if isinstance(f, ast.FunctionDef)}
    rm = [f for f in top.values() if called(f, r2[0].name) and rmtree(f)]
    if len(rm) != 1: no(f"want one top-level function calling {r2[0].name} and rmtree (the removal), found {len(rm)}")
    scope = [rm[0]] + [top[n.func.id] for n in ast.walk(rm[0]) if isinstance(n, ast.Call) and isinstance(n.func, ast.Name) and n.func.id in top and n.func.id != rm[0].name]
    hits = list({id(n): n for g in scope for n in ast.walk(g) if isinstance(n, ast.Call) and isinstance(n.func, ast.Attribute)
                 and n.func.attr == "chmod" and isinstance(n.func.value, ast.Name) and n.func.value.id == "os"}.values())
    if len(hits) != 1: no(f"{rm[0].name} and what it calls: want one os.chmod, found {len(hits)}")
    class Swap(ast.NodeTransformer):
        def visit(self, node): return ast.Constant(None) if node is hits[0] else self.generic_visit(node)
    text = ast.unparse(ast.fix_missing_locations(Swap().visit(tree)))
elif kind == "first-range-parent":  # K26.1 undone: the save's parent ("~1") is used only inside the one `if` that
    # tests the marker; that `if` (the one innermost whose body holds a string with "~1") always taken, so with no
    # marker a run covers save~1..save again
    tree = ast.parse(text)
    holds = lambda node: any(isinstance(n, ast.Constant) and isinstance(n.value, str) and "~1" in n.value for b in node.body for n in ast.walk(b))
    hits = [n for n in ast.walk(tree) if isinstance(n, ast.If) and holds(n)]
    inner = [h for h in hits if not any(o is not h and any(o is n for b in h.body for n in ast.walk(b)) for o in hits)]
    if len(inner) != 1: no(f'want one `if` whose body holds a string with "~1", found {len(inner)}')
    inner[0].test = ast.Constant(True)
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "seal-dropped":  # K26.2 undone: the seal step sits in one `if` whose body holds the string "watermark.py"
    text = guard_off("watermark.py")
elif kind == "seal-in-helper-copy":  # K26.8 undone: the seal written and committed in the copy the helper had. The seal
    # step is the one top-level function whose body holds a string with "watermark.py"; it makes the copy of its own
    # with its one call of a top-level function holding a git call with "clone", and that call's value is the folder it
    # seals and commits in. The call becomes the helper's copy.
    tree = ast.parse(text)
    holds = lambda f, w: any(isinstance(n, ast.Constant) and isinstance(n.value, str) and w in n.value for n in ast.walk(f))
    top = [f for f in tree.body if isinstance(f, ast.FunctionDef)]
    seal = [f for f in top if holds(f, "watermark.py")]
    if len(seal) != 1: no(f'want one top-level function holding "watermark.py", found {len(seal)}')
    gitcall = lambda n: isinstance(n, ast.Call) and "clone" in consts(n.args + [e for a in n.args if isinstance(a, (ast.List, ast.Tuple)) for e in a.elts])
    cloners = {f.name for f in top if any(gitcall(n) for n in ast.walk(f))}
    hits = [n for n in ast.walk(seal[0]) if isinstance(n, ast.Call) and isinstance(n.func, ast.Name) and n.func.id in cloners]
    if len(hits) != 1: no(f"{seal[0].name}: want one call of a function holding a git call with 'clone', found {len(hits)}")
    class Swap(ast.NodeTransformer):
        def visit(self, node): return ast.Call(ast.Name("_planted_side_copy", ast.Load()), [], []) if node is hits[0] else self.generic_visit(node)
    tree = Swap().visit(tree)
    tree.body[1:1] = ast.parse(SIDE_COPY).body
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "nested-unsaid":  # K26.4 undone: the nested app's NOT RUN line sits in one `if`; it is never taken
    text = guard_off("this app sits in a folder inside a bigger repo")
elif kind == "cleared-unread":  # K26.6 (a) undone: in `def as_scan`, the one comprehension whose condition (an `and`)
    # names both `reported` and `read`: every part of the `and` that names `read` dropped
    tree = ast.parse(text)
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and f.name == "as_scan"]
    if len(fs) != 1: no(f"want one `def as_scan`, found {len(fs)}")
    uses = lambda node, name: any(isinstance(n, ast.Name) and n.id == name for n in ast.walk(node))
    gens = [g for n in ast.walk(fs[0]) if isinstance(n, (ast.ListComp, ast.SetComp, ast.GeneratorExp)) for g in n.generators
            if len(g.ifs) == 1 and isinstance(g.ifs[0], ast.BoolOp) and isinstance(g.ifs[0].op, ast.And)
            and uses(g.ifs[0], "reported") and uses(g.ifs[0], "read")]
    if len(gens) != 1: no(f"as_scan: want one comprehension whose `and` names reported and read, found {len(gens)}")
    keep = [v for v in gens[0].ifs[0].values if not uses(v, "read")]
    gens[0].ifs = [ast.BoolOp(ast.And(), keep) if len(keep) > 1 else keep[0]]
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind in ("gone-file-kept", "trivy-read-dropped"):  # K27.2 undone. In `def as_scan`, the one comprehension whose `and`
    # names `reported` and `read` (as cleared-unread finds it): its part that names `read` is one `or`. (a): its one
    # operand that is a `not in` comparison (the line's file not in the save) becomes False. (b): its one operand holding
    # the string "trivy" (Trivy read every file of a save it ran over) becomes False.
    tree = ast.parse(text)
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and f.name == "as_scan"]
    if len(fs) != 1: no(f"want one `def as_scan`, found {len(fs)}")
    uses = lambda node, name: any(isinstance(n, ast.Name) and n.id == name for n in ast.walk(node))
    gens = [g for n in ast.walk(fs[0]) if isinstance(n, (ast.ListComp, ast.SetComp, ast.GeneratorExp)) for g in n.generators
            if len(g.ifs) == 1 and isinstance(g.ifs[0], ast.BoolOp) and isinstance(g.ifs[0].op, ast.And)
            and uses(g.ifs[0], "reported") and uses(g.ifs[0], "read")]
    if len(gens) != 1: no(f"as_scan: want one comprehension whose `and` names reported and read, found {len(gens)}")
    ors = [v for v in gens[0].ifs[0].values if uses(v, "read")]
    if len(ors) != 1 or not (isinstance(ors[0], ast.BoolOp) and isinstance(ors[0].op, ast.Or)):
        no("as_scan: want the part of that `and` that names read to be one `or`")
    if kind == "gone-file-kept":
        hit = [i for i, v in enumerate(ors[0].values) if isinstance(v, ast.Compare) and [type(o) for o in v.ops] == [ast.NotIn]]
    else:
        hit = [i for i, v in enumerate(ors[0].values) if any(isinstance(n, ast.Constant) and n.value == "trivy" for n in ast.walk(v))]
    if len(hit) != 1: no(f"as_scan: want one operand of that `or` for {kind}, found {len(hit)}")
    ors[0].values[hit[0]] = ast.Constant(False)
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "trivy-any-line":  # K27.5 undone: the `or` operand holding "trivy" (as trivy-read-dropped finds it) is one
    # `and` of three parts: the scanner test (holds "trivy"), the ran test (names `scanners`), and the secret-only test (the
    # one part that does neither); the secret-only test is dropped, so a vulnerability line counts as read too
    tree = ast.parse(text)
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and f.name == "as_scan"]
    if len(fs) != 1: no(f"want one `def as_scan`, found {len(fs)}")
    uses = lambda node, name: any(isinstance(n, ast.Name) and n.id == name for n in ast.walk(node))
    trivy = lambda node: any(isinstance(n, ast.Constant) and n.value == "trivy" for n in ast.walk(node))
    gens = [g for n in ast.walk(fs[0]) if isinstance(n, (ast.ListComp, ast.SetComp, ast.GeneratorExp)) for g in n.generators
            if len(g.ifs) == 1 and isinstance(g.ifs[0], ast.BoolOp) and isinstance(g.ifs[0].op, ast.And)
            and uses(g.ifs[0], "reported") and uses(g.ifs[0], "read")]
    if len(gens) != 1: no(f"as_scan: want one comprehension whose `and` names reported and read, found {len(gens)}")
    ors = [v for v in gens[0].ifs[0].values if uses(v, "read")]
    if len(ors) != 1 or not (isinstance(ors[0], ast.BoolOp) and isinstance(ors[0].op, ast.Or)):
        no("as_scan: want the part of that `and` that names read to be one `or`")
    ops = [v for v in ors[0].values if trivy(v)]
    if len(ops) != 1 or not (isinstance(ops[0], ast.BoolOp) and isinstance(ops[0].op, ast.And)):
        no('as_scan: want one operand of that `or` holding "trivy", an `and`')
    rest = [v for v in ops[0].values if not trivy(v) and not uses(v, "scanners")]
    if len(rest) != 1: no(f'as_scan: want one part of the "trivy" `and` that holds no "trivy" and names no scanners, found {len(rest)}')
    ops[0].values = [v for v in ops[0].values if v is not rest[0]]
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "partial-unread":  # K27.1 undone: `def _files` holds the string "PartialParsing" once (semgrep's errors of
    # that type are not "not read"); it becomes a string no error type holds, so a partial parse is unread again
    tree = ast.parse(text)
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and f.name == "_files"]
    if len(fs) != 1: no(f"want one `def _files`, found {len(fs)}")
    hits = [n for n in ast.walk(fs[0]) if isinstance(n, ast.Constant) and n.value == "PartialParsing"]
    if len(hits) != 1: no(f'_files: want the string "PartialParsing" once, found {len(hits)}')
    hits[0].value = "\0never"
    text = ast.unparse(tree)
elif kind == "existing-as-new":  # K27.3 undone: start records the save's own files (save~1..save) under the run's key
    # "own" only when there is no marker; `def as_scan` reads it once (run.get("own") or run["own"]); that read becomes
    # None, so a problem that was already there is NEW again
    tree = ast.parse(text)
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and f.name == "as_scan"]
    if len(fs) != 1: no(f"want one `def as_scan`, found {len(fs)}")
    own = lambda n: isinstance(n, ast.Constant) and n.value == "own"
    hits = [n for n in ast.walk(fs[0]) if (isinstance(n, ast.Call) and isinstance(n.func, ast.Attribute) and n.func.attr == "get"
                                          and n.args and own(n.args[0])) or (isinstance(n, ast.Subscript) and own(n.slice))]
    if len(hits) != 1: no(f'as_scan: want one read of the run\'s "own", found {len(hits)}')
    class Swap(ast.NodeTransformer):
        def visit(self, node): return ast.Constant(None) if node is hits[0] else self.generic_visit(node)
    text = ast.unparse(ast.fix_missing_locations(Swap().visit(tree)))
elif kind == "secret-in-title":  # K27.3 undone: a secret's value reaches the title. In `def _found`, the comprehension
    # over Trivy's Secrets takes its title with one .get("Title"); it takes Trivy's Match (the line, the value in it)
    tree = ast.parse(text)
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and f.name == "_found"]
    if len(fs) != 1: no(f"want one `def _found`, found {len(fs)}")
    holds = lambda node, w: any(isinstance(n, ast.Constant) and n.value == w for n in ast.walk(node))
    comps = [n for n in ast.walk(fs[0]) if isinstance(n, (ast.ListComp, ast.GeneratorExp)) and any(holds(g.iter, "Secrets") for g in n.generators)]
    hits = [n for c in comps for n in ast.walk(c.elt) if isinstance(n, ast.Call) and isinstance(n.func, ast.Attribute)
            and n.func.attr == "get" and n.args and isinstance(n.args[0], ast.Constant) and n.args[0].value == "Title"]
    if len(comps) != 1 or len(hits) != 1: no(f"_found: want one comprehension over Secrets taking one .get('Title'), found {len(comps)}, {len(hits)}")
    hits[0].args[0].value = "Match"
    text = ast.unparse(tree)
elif kind == "seal-fetch-unchecked":  # K27.4 (a) undone: what the seal's fetch brought back is checked in one `if` whose
    # body holds a string with "only the seal" (its reason); it is never taken
    text = guard_off("only the seal")
elif kind == "default-branch-dropped":  # K28.1 undone: the one top-level function holding the string
    # "refs/remotes/origin/HEAD" (the default branch's lookup: its None means the run takes save~1..save) returns None at
    # once, so a first check's own files are save~1..save though a default branch exists
    tree = ast.parse(text)
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef)
          and any(isinstance(n, ast.Constant) and n.value == "refs/remotes/origin/HEAD" for n in ast.walk(f))]
    if len(fs) != 1: no(f'want one top-level function holding "refs/remotes/origin/HEAD", found {len(fs)}')
    fs[0].body.insert(0, ast.Return(ast.Constant(None)))
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "secret-id-k27":  # K28.2 (a) undone: the secret-id rule is the one two-argument call whose first argument is
    # the string "[a-z][a-z0-9-]*" (re.fullmatch(pattern, the id)); it becomes K27's test again, not re.match("[A-Z][A-Z0-9]*-", the id)
    tree = ast.parse(text)
    hits = [n for n in ast.walk(tree) if isinstance(n, ast.Call) and len(n.args) == 2
            and isinstance(n.args[0], ast.Constant) and n.args[0].value == "[a-z][a-z0-9-]*"]
    if len(hits) != 1: no(f'want one two-argument call whose first argument is "[a-z][a-z0-9-]*", found {len(hits)}')
    k27 = ast.UnaryOp(ast.Not(), ast.Call(ast.Attribute(ast.Name("re", ast.Load()), "match", ast.Load()),
                                          [ast.Constant("[A-Z][A-Z0-9]*-"), hits[0].args[1]], []))
    class Swap(ast.NodeTransformer):
        def visit(self, node): return k27 if node is hits[0] else self.generic_visit(node)
    text = ast.unparse(ast.fix_missing_locations(Swap().visit(tree)))
elif kind == "trivy-exit-ignored":  # K28.2 (b) undone: Trivy's exit status is read by one expression, the outermost call
    # holding the string "trivy.exit", whose value is the text "0" for an exit of 0; it is "0" always, so a Trivy that
    # exited 1 counts as run with no error
    tree = ast.parse(text)
    holds = lambda node: any(isinstance(n, ast.Constant) and n.value == "trivy.exit" for n in ast.walk(node))
    calls = [n for n in ast.walk(tree) if isinstance(n, ast.Call) and holds(n)]
    hits = [h for h in calls if not any(o is not h and any(h is n for n in ast.walk(o)) for o in calls)]
    if len(hits) != 1: no(f'want one outermost call holding "trivy.exit", found {len(hits)}')
    class Swap(ast.NodeTransformer):
        def visit(self, node): return ast.Constant("0") if node is hits[0] else self.generic_visit(node)
    text = ast.unparse(ast.fix_missing_locations(Swap().visit(tree)))
elif kind == "trivy-any-target":  # K28.2 (c) undone: in `def _files`, the one comprehension whose `if` holds the string
    # "Packages" (Trivy's package targets); its `if` dropped, so any Results entry, a secret target too, lists its file
    tree = ast.parse(text)
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and f.name == "_files"]
    if len(fs) != 1: no(f"want one `def _files`, found {len(fs)}")
    gens = [g for n in ast.walk(fs[0]) if isinstance(n, (ast.ListComp, ast.SetComp, ast.GeneratorExp)) for g in n.generators
            if any(isinstance(x, ast.Constant) and x.value == "Packages" for i in g.ifs for x in ast.walk(i))]
    if len(gens) != 1: no(f'_files: want one comprehension whose `if` holds "Packages", found {len(gens)}')
    gens[0].ifs = []
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind in ("group-by-id", "cwe-ignored"):  # K29.1 / K29.5 undone. read_findings' finding is the one dict literal with
    # the string keys "id", "package" and "cwe" (package: the name the scanner gave, None for none; cwe: CWE-<n> or None).
    # group-by-id: its "package" becomes its id when it has one, so a package's findings are grouped by advisory again;
    # cwe-ignored: its "cwe" becomes None, so no code finding is grouped
    import copy
    tree = ast.parse(text)
    ds = [n for n in ast.walk(tree) if isinstance(n, ast.Dict) and {"id", "package", "cwe"} <= set(consts(n.keys))]
    if len(ds) != 1: no(f'want one dict with the keys "id", "package" and "cwe", found {len(ds)}')
    val = {k.value: i for i, k in enumerate(ds[0].keys) if isinstance(k, ast.Constant)}
    if kind == "cwe-ignored":
        ds[0].values[val["cwe"]] = ast.Constant(None)
    else:
        pkg = ds[0].values[val["package"]]
        ds[0].values[val["package"]] = ast.IfExp(ast.Compare(copy.deepcopy(pkg), [ast.Is()], [ast.Constant(None)]), ast.Constant(None),
                                                 copy.deepcopy(ds[0].values[val["id"]]))
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "pip-name-exact":  # K29.1 undone: the PEP 503 name is one expression, re.sub("[-_.]+", "-", NAME).lower(),
    # as the PEP writes it; it becomes NAME, so pip names are compared exactly
    tree = ast.parse(text)
    hits = [n for n in ast.walk(tree) if isinstance(n, ast.Call) and isinstance(n.func, ast.Attribute) and n.func.attr == "lower"
            and isinstance(n.func.value, ast.Call) and isinstance(n.func.value.func, ast.Attribute) and n.func.value.func.attr == "sub"
            and len(n.func.value.args) == 3 and isinstance(n.func.value.args[0], ast.Constant) and n.func.value.args[0].value == "[-_.]+"]
    if len(hits) != 1: no(f're.sub("[-_.]+", "-", NAME).lower(): want one, found {len(hits)}')
    class Swap(ast.NodeTransformer):
        def visit(self, node): return hits[0].func.value.args[2] if node is hits[0] else self.generic_visit(node)
    text = ast.unparse(ast.fix_missing_locations(Swap().visit(tree)))
elif kind == "known-before-grouping":  # K29.2 undone: as_scan has one loop over only_changed(...) (the findings before
    # grouping; its target one name) and a set `known` of the to-do lines' keys, (scanner, id, file); the loop first
    # drops a finding whose own key is known, so KNOWN is decided per finding before grouping
    tree = ast.parse(text)
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and f.name == "as_scan"]
    if len(fs) != 1: no(f"want one `def as_scan`, found {len(fs)}")
    loops = [n for n in ast.walk(fs[0]) if isinstance(n, ast.For) and isinstance(n.iter, ast.Call)
             and isinstance(n.iter.func, ast.Name) and n.iter.func.id == "only_changed" and isinstance(n.target, ast.Name)]
    if len(loops) != 1 or "known" not in names(fs[0]): no(f"as_scan: want one loop over only_changed(...) and a `known`, found {len(loops)}")
    x = loops[0].target.id
    loops[0].body.insert(0, ast.parse(f'if ({x}["scanner"], {x}["id"], {x}["file"]) in known:\n    continue').body[0])
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "existing-ungrouped":  # K29.2 undone: as_scan keeps the groups already there in `there`, a list, added to by
    # one call there.append(GROUP) (GROUP: the group's findings); it adds each finding as a group of its own instead
    tree = ast.parse(text)
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and f.name == "as_scan"]
    if len(fs) != 1: no(f"want one `def as_scan`, found {len(fs)}")
    hits = [n for n in ast.walk(fs[0]) if isinstance(n, ast.Expr) and isinstance(n.value, ast.Call) and isinstance(n.value.func, ast.Attribute)
            and n.value.func.attr == "append" and isinstance(n.value.func.value, ast.Name) and n.value.func.value.id == "there"
            and len(n.value.args) == 1]
    if len(hits) != 1: no(f"as_scan: want one there.append(GROUP), found {len(hits)}")
    hits[0].value.func.attr = "extend"
    hits[0].value.args = [ast.ListComp(ast.List([ast.Name("_one", ast.Load())], ast.Load()),
                                       [ast.comprehension(ast.Name("_one", ast.Store()), hits[0].value.args[0], [], 0)])]
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "message-as-title":  # K29.8 undone: in `def _found`, semgrep's findings are the one comprehension over
    # R["results"] whose element is a tuple with R["check_id"] fifth (the title, which scan's numbered line and the
    # program-written to-do line read plainly); that fifth element becomes R["extra"]["message"], the text semgrep built
    tree = ast.parse(text)
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and f.name == "_found"]
    if len(fs) != 1: no(f"want one `def _found`, found {len(fs)}")
    key = lambda n, w: isinstance(n, ast.Subscript) and isinstance(n.slice, ast.Constant) and n.slice.value == w
    comps = [n for n in ast.walk(fs[0]) if isinstance(n, (ast.ListComp, ast.GeneratorExp)) and any(key(g.iter, "results") for g in n.generators)
             and isinstance(n.elt, ast.Tuple) and len(n.elt.elts) > 4 and key(n.elt.elts[4], "check_id")]
    if len(comps) != 1: no(f'_found: want one comprehension over R["results"] whose tuple has R["check_id"] fifth, found {len(comps)}')
    r = comps[0].elt.elts[4].value
    comps[0].elt.elts[4] = ast.Subscript(ast.Subscript(r, ast.Constant("extra"), ast.Load()), ast.Constant("message"), ast.Load())
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "seal-verify-dropped":  # K28.4 undone: the seal step (the one top-level function holding "watermark.py", as
    # seal-in-helper-copy finds it) runs watermark.py verify at the save with the one call that has the string "verify"
    # among its arguments (a list's elements count); that call becomes a finished process of exit 0, so the seal is
    # renewed though it did not hold at the save
    tree = ast.parse(text)
    holds = lambda f, w: any(isinstance(n, ast.Constant) and isinstance(n.value, str) and w in n.value for n in ast.walk(f))
    seal = [f for f in tree.body if isinstance(f, ast.FunctionDef) and holds(f, "watermark.py")]
    if len(seal) != 1: no(f'want one top-level function holding "watermark.py", found {len(seal)}')
    hits = [n for n in ast.walk(seal[0]) if isinstance(n, ast.Call)
            and "verify" in consts(n.args + [e for a in n.args if isinstance(a, (ast.List, ast.Tuple)) for e in a.elts])]
    if len(hits) != 1: no(f'{seal[0].name}: want one call with "verify" among its arguments, found {len(hits)}')
    done = ast.parse('subprocess.CompletedProcess([], 0, b"", b"")', mode="eval").body
    class Swap(ast.NodeTransformer):
        def visit(self, node): return done if node is hits[0] else self.generic_visit(node)
    text = ast.unparse(ast.fix_missing_locations(Swap().visit(tree)))
elif kind == "merged-key-dropped":  # K28.6 undone: finish's to-do lines are written in the one top-level function
    # holding a string with "a fix was tried and not used: "; there, a merged item's other keys are added by the one call
    # whose argument is a comprehension whose element is an f-string starting " + " (`"".join(f" + {s} {id}" ...)`); that
    # call becomes "", so the line carries the first scanner's key only
    tree = ast.parse(text)
    holds = lambda f, w: any(isinstance(n, ast.Constant) and isinstance(n.value, str) and w in n.value for n in ast.walk(f))
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and holds(f, "a fix was tried and not used: ")]
    if len(fs) != 1: no(f'want one top-level function holding "a fix was tried and not used: ", found {len(fs)}')
    plus = lambda e: isinstance(e, ast.JoinedStr) and e.values and isinstance(e.values[0], ast.Constant) and str(e.values[0].value).startswith(" + ")
    hits = [n for n in ast.walk(fs[0]) if isinstance(n, ast.Call) and len(n.args) == 1
            and isinstance(n.args[0], (ast.GeneratorExp, ast.ListComp)) and plus(n.args[0].elt)]
    if len(hits) != 1: no(f'{fs[0].name}: want one call over a comprehension of f-strings starting " + ", found {len(hits)}')
    class Swap(ast.NodeTransformer):
        def visit(self, node): return ast.Constant("") if node is hits[0] else self.generic_visit(node)
    text = ast.unparse(ast.fix_missing_locations(Swap().visit(tree)))
elif kind == "added-earlier-dropped":  # K26.6 (c) undone: in `def as_start`, the one `if` whose test holds the string
    # "added" (the stopped run's bring-in record) is never taken
    tree = ast.parse(text)
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and f.name == "as_start"]
    if len(fs) != 1: no(f"want one `def as_start`, found {len(fs)}")
    hits = [n for n in ast.walk(fs[0]) if isinstance(n, ast.If) and any(isinstance(x, ast.Constant) and x.value == "added" for x in ast.walk(n.test))]
    if len(hits) != 1: no(f'as_start: want one `if` whose test holds "added", found {len(hits)}')
    hits[0].test = ast.Constant(False)
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "no-windows-line":  # K26.6 (d) undone: the one `except` that catches ImportError (or ModuleNotFoundError)
    # catches ArithmeticError instead, so a missing fcntl fails as before
    tree = ast.parse(text)
    names_of = lambda h: {n.id for n in ast.walk(h.type) if isinstance(n, ast.Name)} if h.type else set()
    hits = [h for h in ast.walk(tree) if isinstance(h, ast.ExceptHandler) and names_of(h) & {"ImportError", "ModuleNotFoundError"}]
    if len(hits) != 1: no(f"want one `except` that catches ImportError, found {len(hits)}")
    hits[0].type = ast.Name("ArithmeticError", ast.Load())
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "left-repeated":  # K26.6 (f) undone: in `def as_finish`, the one comprehension whose iterable holds the
    # string "left" and that has an `if`: its `if` dropped, so every recorded LEFT file is named again
    tree = ast.parse(text)
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and f.name == "as_finish"]
    if len(fs) != 1: no(f"want one `def as_finish`, found {len(fs)}")
    gens = [g for n in ast.walk(fs[0]) if isinstance(n, (ast.ListComp, ast.GeneratorExp, ast.SetComp)) for g in n.generators
            if g.ifs and any(isinstance(x, ast.Constant) and x.value == "left" for x in ast.walk(g.iter))]
    if len(gens) != 1: no(f'as_finish: want one comprehension over the run\'s "left" with an `if`, found {len(gens)}')
    gens[0].ifs = []
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind in ("line-ignored", "any-shared-line"):  # K30.5 undone. In the one top-level `def _join` (step 2: two
    # scanners' units joined), a unit's lines are the one set comprehension over X["line"], bound to one name L, and L is
    # compared once with `==` (the other unit's lines). line-ignored: that X["line"] becomes 0, so the lines are never
    # told apart (K29.5's rule: one file and CWE). any-shared-line: that `A == B` becomes bool(A & B), so a shared line joins
    tree = ast.parse(text)
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and f.name == "_join"]
    if len(fs) != 1: no(f"want one `def _join`, found {len(fs)}")
    line = lambda n: isinstance(n, ast.Subscript) and isinstance(n.slice, ast.Constant) and n.slice.value == "line"
    sets = [a for a in ast.walk(fs[0]) if isinstance(a, ast.Assign) and len(a.targets) == 1 and isinstance(a.targets[0], ast.Name)
            and isinstance(a.value, ast.SetComp) and line(a.value.elt)]
    if len(sets) != 1: no(f'_join: want one name bound to a set comprehension over X["line"], found {len(sets)}')
    L = sets[0].targets[0].id
    cmps = [n for n in ast.walk(fs[0]) if isinstance(n, ast.Compare) and len(n.ops) == 1 and isinstance(n.ops[0], ast.Eq)
            and any(isinstance(s, ast.Name) and s.id == L for s in [n.left] + n.comparators)]
    if len(cmps) != 1: no(f"_join: want one `==` comparing {L}, found {len(cmps)}")
    if kind == "line-ignored":
        sets[0].value.elt = ast.Constant(0)
    else:
        shared = ast.Call(ast.Name("bool", ast.Load()), [ast.BinOp(cmps[0].left, ast.BitAnd(), cmps[0].comparators[0])], [])
        class Swap(ast.NodeTransformer):
            def visit(self, node): return shared if node is cmps[0] else self.generic_visit(node)
        tree = Swap().visit(tree)
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "cwe-as-text":  # K30.1 undone: the one top-level `def _cwe` makes its numbers with one call int(...); it
    # becomes str(...), so CWE-078 is not bandit's 78
    tree = ast.parse(text)
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and f.name == "_cwe"]
    if len(fs) != 1: no(f"want one `def _cwe`, found {len(fs)}")
    hits = [n for n in ast.walk(fs[0]) if isinstance(n, ast.Call) and isinstance(n.func, ast.Name) and n.func.id == "int"]
    if len(hits) != 1: no(f"_cwe: want one call int(...), found {len(hits)}")
    hits[0].func.id = "str"
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "highest-not-nearest":  # K30.2 undone: one advisory's fix is chosen in the one top-level function holding a
    # call min(..., key=...); it becomes max(..., key=...), the highest listed fix instead of the nearest
    tree = ast.parse(text)
    hits = [(f, n) for f in tree.body if isinstance(f, ast.FunctionDef) for n in ast.walk(f) if isinstance(n, ast.Call)
            and isinstance(n.func, ast.Name) and n.func.id == "min" and any(k.arg == "key" for k in n.keywords)]
    if len(hits) != 1: no(f"want one top-level function's one call min(..., key=...), found {len(hits)}")
    hits[0][1].func.id = "max"
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "tool-text-in-reason":  # K30.3 undone: npm audit's decider is the one top-level function with an `if` whose
    # test is `"error" in R`; that `if` has one `return` of three values; its second (the reason) becomes
    # R["error"]["summary"], npm's own words
    tree = ast.parse(text)
    ifs = [(f, n) for f in tree.body if isinstance(f, ast.FunctionDef) for n in ast.walk(f) if isinstance(n, ast.If)
           and isinstance(n.test, ast.Compare) and isinstance(n.test.left, ast.Constant) and n.test.left.value == "error"
           and isinstance(n.test.ops[0], ast.In) and isinstance(n.test.comparators[0], ast.Name)]
    if len(ifs) != 1: no(f'want one `if "error" in R`, found {len(ifs)}')
    rets = [n for s in ifs[0][1].body for n in ast.walk(s) if isinstance(n, ast.Return) and isinstance(n.value, ast.Tuple) and len(n.value.elts) == 3]
    if len(rets) != 1: no(f'{ifs[0][0].name}: want one `return` of three values in the `if "error" in R`, found {len(rets)}')
    r = ifs[0][1].test.comparators[0].id
    rets[0].value.elts[1] = ast.parse(f'{r}["error"]["summary"]', mode="eval").body
    text = ast.unparse(ast.fix_missing_locations(tree))
elif kind == "title-uncut":  # K30.4 (b) undone: in `def as_scan`, an item's "title" is the one dict value _first(T); it
    # becomes T, the title uncut on scan's numbered line
    tree = ast.parse(text)
    fs = [f for f in tree.body if isinstance(f, ast.FunctionDef) and f.name == "as_scan"]
    if len(fs) != 1: no(f"want one `def as_scan`, found {len(fs)}")
    hits = [(d, i) for d in ast.walk(fs[0]) if isinstance(d, ast.Dict) for i, (k, v) in enumerate(zip(d.keys, d.values))
            if isinstance(k, ast.Constant) and k.value == "title" and isinstance(v, ast.Call) and isinstance(v.func, ast.Name)
            and v.func.id == "_first" and len(v.args) == 1]
    if len(hits) != 1: no(f'as_scan: want one dict whose "title" is _first(T), found {len(hits)}')
    d, i = hits[0]
    d.values[i] = d.values[i].args[0]
    text = ast.unparse(ast.fix_missing_locations(tree))
else:
    no("unknown kind " + kind)
os.makedirs(os.path.dirname(dst), exist_ok=True)
open(dst, "w", encoding="utf-8").write(text)
open(os.path.join(os.path.dirname(dst), "fix-it-results.py"), "w", encoding="utf-8").write(fixit)
PY
n=0
# control NAME HOW WHAT TEST...: plant WHAT the HOW way; every TEST (Class.test_name) must report FAIL or ERROR.
# Each control runs in the background, four at a time, its result line in $T/result-<n>; they are printed in order.
control() {
  n=$((n + 1))
  while [ "$(jobs -rp | wc -l)" -ge 4 ]; do sleep 0.2; done
  one_control "$@" > "$T/result-$n" &
}
one_control() {
  local name="$1" how="$2" what="$3" out rc t missed="" prog="$REAL"; shift 3
  local mlog="$T/planted-$n"; : > "$mlog"
  local -a envs=(AUTOSCAN_MUTANT_LOG="$mlog")
  case "$how" in
    wrap) envs+=(AUTOSCAN_WRAPPER="$T/wrap.py" AUTOSCAN_WRAP_MUTANT="$what") ;;
    git)  envs+=(AUTOSCAN_GIT_MUTANT="$what") ;;
    src)  prog="$T/mut-$n/security-pass.py"
          if ! out="$(python3 -I "$T/plant.py" "$what" "$REAL" "$prog" "$root")"; then bad "control not planted: $name ($out)"; return; fi
          echo "src $what" > "$mlog" ;;
  esac
  out="$(env AUTOSCAN_PROGRAM="$prog" "${envs[@]}" python3 -I "$PYT" "$@" 2>&1)"; rc=$?
  # K22.6: a fact that can't run on this disk skips and prints `SKIPPED <its id>: <why>` (after unittest's progress marks,
  # which end no line); a control whose every fact skipped is not run here (neither caught nor failed); its facts that
  # did run must still all fail
  local why="" w ran=0
  for t in "$@"; do
    w="$(printf '%s\n' "$out" | sed -nE "s/^[.sFEux]*SKIPPED [^ ]*\.${t#*.}: //p" | head -n 1)"
    if [ -n "$w" ] && [ "$(printf '%s\n' "$out" | grep -cE "^(FAIL|ERROR): ${t#*.} \(")" = 0 ]; then why="${why:-$w}"; else ran=1; fi
  done
  if [ "$ran" = 0 ]; then echo "not run here: $why (control: $name)"; return; fi
  if [ ! -s "$mlog" ]; then bad "control not planted: $name (the program never ran what this control changes)"; return; fi
  for t in "$@"; do
    [ "$(printf '%s\n' "$out" | grep -cE "^(FAIL|ERROR): ${t#*.} \(")" -gt 0 ] || \
      [ -n "$(printf '%s\n' "$out" | sed -nE "s/^[.sFEux]*SKIPPED [^ ]*\.${t#*.}: //p" | head -n 1)" ] || missed="$missed $t"
  done
  if [ "$rc" != 0 ] && [ -z "$missed" ]; then ok "caught: $name"
  else bad "not caught: $name (exit $rc; no FAIL or ERROR for:$missed)"; fi
}
if [ "$facts" = 1 ]; then
  control "the marker moved by a verb other than finish" wrap marker-early WholeRun.test_a_fix_brought_in
  control "the marker moved when the scan did not run" wrap marker-not-run WholeRun.test_the_scan_could_not_run Scan.test_not_run_when_a_scanner_could_not_run
  control "bring-in by a plain merge" git ff-only-to-merge BringIn.test_brought_in_by_fast_forward_and_other_unsaved_changes_kept
  control "bring-in when HEAD moved" src head-moved BringIn.test_refused_when_the_work_moved_on
  control "the copy's path not checked before the pass (a link to the person's folder scanned)" src pass-unguarded Start.test_a_copy_path_that_leads_to_the_person_s_folder_is_never_scanned
  control "the suppression guard made case-sensitive" src case-sensitive Check.test_a_suppression_marker_added_in_each_spelling
  control "a git diff without --no-ext-diff" git drop-no-ext-diff Check.test_a_suppression_marker_under_diff_external_and_color_always
  control "a git diff without --no-color" git drop-no-color Check.test_a_suppression_marker_under_diff_external_and_color_always
  control "recheck handed every item instead of the fixed ones" src recheck-all Check.test_only_the_fixed_items_are_rechecked
  control "the cache folder removed without the path check" wrap cache-unchecked Finish.test_report_folders_removed_only_where_f5_says
  control "reader ok taken without a CLEAN check" src reader-unchecked Reader.test_ok_refused_unless_the_last_check_was_clean
  control "finish dropping an item with no outcome" wrap drop-item WholeRun.test_a_fix_refused_at_bring_in_is_listed WholeRun.test_an_item_sent_and_never_committed_needs_a_person Suites.test_no_suite_that_can_run_at_a_save_ends_with_every_item_listed
  control "an item sent with no commit counted as a fix tried (W7)" src tried-without-commit Suites.test_no_suite_that_can_run_at_a_save_ends_with_every_item_listed WholeRun.test_an_item_sent_and_never_committed_needs_a_person
  control "finish run again working its outcome out anew (F1)" src outcome-recomputed Finish.test_finish_stopped_part_way_and_run_again
  control "a run file dated in the future counted as in flight (F7)" src no-lower-bound Start.test_f7_a_run_file_dated_in_the_future_is_not_a_run_in_flight
  control "a run file dated a little ahead taken for a leftover (F8)" src lower-bound-back Start.test_f8_a_run_file_dated_a_little_ahead_is_still_a_run_in_flight
  control "only the first status letter read for a rename (K1)" src status-first-letter BringIn.test_k1_a_rename_git_shows_on_the_unsaved_side_is_refused
  control "the secret check by the rule's name dropped (K5)" src secret-name-dropped Fix.test_k5_a_rule_named_for_a_hard_coded_secret_is_never_fixed
  control "git's own environment left in (K6)" src git-env-left-in Start.test_k6_git_s_own_environment_never_points_the_program_elsewhere
  control "the re-scan reads the side copy (K10)" src rescan-reads-copy Check.test_k10_a_clean_filter_the_helper_set_hides_nothing Check.test_k7_guard_6_compares_the_files_an_edit_hidden_by_skip_worktree
  control "the tests run in the side copy (K10)" src tests-in-copy Check.test_k10_an_unsaved_change_that_makes_the_tests_pass_never_counts
  control "git's object replacement left on (K11)" src replace-objects-on Check.test_k11_a_replace_ref_never_makes_the_saved_file_read_as_fixed
  control "the export made as a checkout writes it, with git's filters, not raw blobs (K10)" src export-filtered Check.test_k10_a_clean_filter_the_helper_set_hides_nothing
  control "the object check dropped: the export never compares an object with its id (K12)" src object-check-dropped Check.test_k12_the_save_s_stored_file_rewritten_under_an_empty_commit_is_not_clean Check.test_k12_the_fix_s_own_stored_file_rewritten_is_not_clean Check.test_k12_a_tree_rewritten_in_the_store_is_not_clean Scan.test_k12_a_save_whose_stored_file_was_changed_is_not_scanned
  control "the link refusal dropped: a fix may turn a file into a link (K13)" src link-refusal-dropped Check.test_k13_a_fix_that_makes_the_item_s_file_a_link_is_not_clean
  control "the copy made as a linked worktree again (K14.1)" src linked-copy SideCopy.test_k14_1_the_side_copy_is_its_own_repo_and_no_git_runs_in_it_after_fix
  control "the fetch dropped from check: the person's branch read as it is (K14.4)" src check-fetch-dropped SideCopy.test_k14_the_save_s_stored_file_rewritten_in_the_copy_s_store_is_refused_by_the_fetch_or_guard_2 SideCopy.test_k14_a_smudge_filter_the_helper_sets_in_its_copy_never_reaches_the_person
  control "reader fetching (K14.5)" src reader-fetches SideCopy.test_k14_5_a_commit_made_after_the_check_is_not_added_and_is_kept_not_used
  control "bring-in fetching (K14.5)" src bring-in-fetches SideCopy.test_k14_5_a_commit_made_after_the_check_is_not_added_and_is_kept_not_used
  control "the last fetch dropped (K14.6)" src last-fetch-dropped SideCopy.test_k14_6_a_fix_committed_and_never_checked_is_kept_at_finish Start.test_leftover_of_a_stopped_session_with_a_fix_commit
  control "the mark test dropped (K14.2)" src mark-test-dropped SideCopy.test_k14_2_a_copy_without_its_mark_or_swapped_for_a_link_is_never_fetched_nor_removed
  control "hooks left on in bring-in (K14.7)" src hooks-on-in-bring-in SideCopy.test_k14_7_bring_in_runs_no_hook_of_the_person_s_own
  control "finish run again after a stop does not fetch again (K15.1)" src refetch-dropped SideCopy.test_k15_1_a_commit_made_after_a_stopped_finish_is_kept_or_the_copy_left
  control "the person's name and email not written into the copy (K15.2)" git identity-unwritten SideCopy.test_k15_2_the_copy_commits_as_the_person_set_only_in_their_repo
  control "the fetch's object check off (K15.3)" src fetch-fsck-off SideCopy.test_k15_3_a_fix_object_git_s_checks_reject_is_refused_by_the_fetch
  control "hooks left on in the fetch (K15.3)" src fetch-hooks-on SideCopy.test_k15_3_check_s_fetch_runs_no_hook_of_the_person_s_own
  control "tags fetched (K15.3)" src fetch-tags SideCopy.test_k15_3_check_s_fetch_brings_in_no_tag
  control "submodules fetched (K15.3)" src fetch-submodules SideCopy.test_k15_3_check_s_fetch_never_goes_into_a_submodule
  control "the fetch not forced (K15.3)" src fetch-unforced SideCopy.test_k15_3_a_fix_rewritten_after_the_first_check_is_fetched_and_checked
  control "check's gone-branch refusal dropped (K14.4, K15.3)" src check-gone-dropped SideCopy.test_k15_3_check_refuses_when_the_copy_s_fix_branch_is_gone
  control "reader ok for any tip (K15.3)" src reader-tip-dropped SideCopy.test_k15_3_reader_ok_and_bring_in_refused_when_the_fix_branch_moved_after_the_check
  control "bring-in for a tip the last check did not see (K15.3)" src bring-in-check-tip-dropped SideCopy.test_k15_3_bring_in_refused_when_the_fix_branch_is_not_at_the_checked_tip
  control "bring-in for a tip the reader did not pass (K15.3)" src bring-in-reader-tip-dropped SideCopy.test_k15_3_bring_in_refused_when_the_reader_passed_an_earlier_tip
  control "R2 not asked again right before the copy is removed (K15.3)" src r2-recheck-dropped SideCopy.test_k15_3_the_copy_is_asked_again_right_before_it_is_removed
  control "the KEPT line dropped (K16.1)" src kept-line-dropped SideCopy.test_k16_1_a_kept_branch_no_not_used_line_names_is_told
  control "the ls-remote compare dropped: a fetch that did not bring the copy's tip counts as worked (K16.2)" src ls-remote-compare-dropped SideCopy.test_k16_2_a_copy_shallow_at_its_tip_is_not_clean_and_left
  control "the removal's chmod before it goes into a folder dropped (K16.3)" src removal-chmod-dropped SideCopy.test_k16_3_a_folder_with_no_permissions_in_the_copy_is_removed
  control "an empty name or email treated as unset (K16.3)" git identity-empty-unwritten SideCopy.test_k16_3_an_empty_name_is_written_into_the_copy_as_set
  control "KEPT for a fix branch whose tip bring-in added: the K17.1 condition dropped" src k17-condition-dropped SideCopy.test_k17_1_a_fix_added_then_the_person_switched_branch_is_not_kept
  control "the removal's retry follows links (K17.3)" src retry-follows-links SideCopy.test_k17_3_the_removal_never_follows_a_link_out_of_the_copy
  control "the KEPT record written after the rename (K17.3)" src record-after-rename SideCopy.test_k17_3_a_finish_stopped_right_after_the_rename_still_tells_on_its_rerun
  control "-D without asking whether the branch the run started on holds the fix (K18.1)" src D-without-the-ancestor-check SideCopy.test_k18_1_no_D_when_the_branch_the_fix_was_added_to_no_longer_holds_it
  control "start's clean-up of a stopped session without its run (K18.2)" src start-cleans-without-the-run SideCopy.test_k18_2_start_s_clean_up_passes_the_stopped_run
  control "-D for a run whose bring-in did not add the fix (K18.3)" src D-when-not-added SideCopy.test_k18_3_no_D_when_bring_in_did_not_add_the_fix
  control "the check that each saved name landed as itself dropped (K19.1)" src case-check-dropped SideCopy.test_k19_1_a_saved_name_that_can_t_land_as_itself_is_a_scan_not_run SideCopy.test_k19_1_a_scan_that_did_not_run_clears_no_to_do_line_nor_moves_the_marker SideCopy.test_k19_1_a_fix_whose_names_can_t_land_as_themselves_is_not_clean SideCopy.test_k20_3_a_folder_saved_in_both_accent_forms_is_a_scan_not_run_with_a_true_reason
  control "the name check only at each name's top folder (K20.1)" src top-folder-only SideCopy.test_k19_1_a_saved_name_that_can_t_land_as_itself_is_a_scan_not_run
  control "a stop during the export swallowed (K20.2)" src stop-swallowed SideCopy.test_k20_2_a_stop_during_the_export_stays_a_stop
  control "_export catching only OSError again (K19.2)" src export-oserror-only SideCopy.test_k19_2_an_export_that_fails_in_any_way_is_a_failed_export
  control "symbolic-ref --short put back (K19.3)" src symbolic-ref-short SideCopy.test_k19_3_the_run_records_the_branch_s_full_ref
  control "author.* and committer.* not copied (K19.4)" src identity-author-dropped SideCopy.test_k19_4_the_copy_commits_as_the_person_all_of_it
  control "the old reason put back (K22.1)" src old-reason-back SideCopy.test_k22_1_one_accented_name_on_hfs_is_a_scan_not_run_with_a_true_reason SideCopy.test_k19_1_a_saved_name_that_can_t_land_as_itself_is_a_scan_not_run SideCopy.test_k19_1_a_fix_whose_names_can_t_land_as_themselves_is_not_clean SideCopy.test_k20_3_a_folder_saved_in_both_accent_forms_is_a_scan_not_run_with_a_true_reason
  control "a stop kills the git that writes to the person's repo, as before (K22.2a)" src git-killed SideCopy.test_k22_2a_a_stop_to_the_program_waits_for_the_merge
  control "git that writes to the person's repo in the program's own group again (K23.1)" src own-group-again SideCopy.test_k23_1_a_group_stop_waits_for_the_merge
  control "start does not name the leftover of a half-made merge (K23.3, K25.1)" src start-skips-put-back SideCopy.test_k23_3_a_later_start_names_the_leftover
  control "the program repairs a half-made merge again (K25.1)" src repairs-again SideCopy.test_k23_1_git_killed_mid_merge_is_named_not_repaired SideCopy.test_k23_2_the_person_s_own_text_is_kept SideCopy.test_k23_3_a_merge_git_refused_part_way SideCopy.test_k23_4_nothing_is_written_once_the_person_saved_again SideCopy.test_k25_1_a_hidden_edit_keeps_its_mark_after_an_ordinary_refusal
  control "added judged by HEAD again (K25.2)" src added-by-head SideCopy.test_k25_2_a_merge_that_finished_then_the_person_moved_on_is_added SideCopy.test_k25_2_the_fix_checked_out_by_hand_after_git_was_killed_is_not_added
  control "the copy's path compared by its spelling again (K25.3)" src inside-by-string SideCopy.test_k25_3_a_copy_folder_that_leads_into_the_project_in_other_letter_case SideCopy.test_k25_3_a_copy_folder_that_leads_into_the_project_through_the_firmlink_path
  control "the lock line in git's raw words (K23.5)" src lock-raw-words SideCopy.test_k23_5_a_stale_ref_lock_is_named_and_left
  control "with no marker, a run covers save~1..save again (K26.1)" src first-range-parent SideCopy.test_k26_1_with_no_marker_a_save_whose_scan_did_not_run_is_covered_by_the_next_run SideCopy.test_k26_1_with_no_marker_one_run_after_three_saves_covers_all_three Start.test_range_with_no_marker_is_every_file_of_the_save  # K27.2: what is cleared no longer depends on the range
  control "a fix added in a sealed project without a new seal (K26.2)" src seal-dropped SideCopy.test_k26_2_a_fix_added_in_a_sealed_project_keeps_the_seal
  control "a partly parsed file counted as not read again (K27.1)" src partial-unread SideCopy.test_k27_1_a_file_semgrep_only_partly_parsed_counts_as_read
  control "a line whose file is gone from the save kept (K27.2 a)" src gone-file-kept SideCopy.test_k27_2_a_removed_key_a_deleted_file_and_a_fixed_setting_are_cleared Scan.test_cleared_a_line_whose_file_is_not_in_the_save
  control "a removed secret's line kept: Trivy's read dropped (K27.2 b)" src trivy-read-dropped SideCopy.test_k27_2_a_removed_key_a_deleted_file_and_a_fixed_setting_are_cleared
  control "a vulnerability line Trivy did not list cleared: the secret-only test dropped (K27.5)" src trivy-any-line SideCopy.test_k27_5_a_vulnerability_line_trivy_did_not_list_keeps_its_line
  control "a problem already there counted as NEW (K27.3)" src existing-as-new SideCopy.test_k27_3_the_first_check_says_which_problems_were_already_there SideCopy.test_k26_1_with_no_marker_a_save_whose_scan_did_not_run_is_covered_by_the_next_run SideCopy.test_k26_1_with_no_marker_one_run_after_three_saves_covers_all_three Start.test_range_with_no_marker_is_every_file_of_the_save
  control "a secret's value in a line the program writes (K27.3)" src secret-in-title SideCopy.test_k27_3_the_first_check_says_which_problems_were_already_there
  control "a seal save holding more than the seal used (K27.4 a)" src seal-fetch-unchecked SideCopy.test_k27_4a_a_seal_save_that_holds_more_than_the_seal_is_not_used
  control "a first check's own files from save~1..save though a default branch exists (K28.1)" src default-branch-dropped SideCopy.test_k28_1_a_first_check_on_a_feature_branch_counts_the_branch_s_own_work SideCopy.test_k28_1_origin_head_names_the_default_branch_before_a_local_main
  control "the secret-id rule dropped back to K27's upper-case test (K28.2 a)" src secret-id-k27 SideCopy.test_k28_2a_only_a_lower_case_trivy_id_is_a_secret_line
  control "Trivy's exit code ignored (K28.2 b)" src trivy-exit-ignored SideCopy.test_k28_2b_a_trivy_that_exited_non_zero_clears_no_secret_line
  control "any Results entry counting as a listed lock file (K28.2 c)" src trivy-any-target SideCopy.test_k28_2c_a_lock_file_listed_only_as_a_secret_target_keeps_its_advisory_line
  control "grouped by advisory, not package (K29.1)" src group-by-id SideCopy.test_k29_1_npm_audit_and_trivy_on_one_package_are_one_item
  control "pip names compared exactly (K29.1)" src pip-name-exact SideCopy.test_k29_1_pip_names_are_compared_the_pep_503_way
  control "KNOWN decided before grouping (K29.2)" src known-before-grouping SideCopy.test_k29_2_an_older_one_key_line_makes_the_package_known
  control "EXISTING not grouped (K29.2)" src existing-ungrouped SideCopy.test_k29_2_a_first_check_groups_what_was_already_there
  control "CWE ignored (K29.5)" src cwe-ignored SideCopy.test_k30_1_save4_is_one_item_per_spot_and_kind SideCopy.test_k30_1_shell3_is_six_items_one_per_spot_and_kind
  control "line sets ignored: one file and CWE is one item again (K30.1, K30.5)" src line-ignored SideCopy.test_k30_1_shell3_is_six_items_one_per_spot_and_kind SideCopy.test_k30_1_pairs_join_only_on_one_line_with_a_shared_cwe SideCopy.test_k30_5_semgrep_on_two_lines_and_b602_on_one_are_two_items
  control "any shared line joins (K30.5)" src any-shared-line SideCopy.test_k30_5_semgrep_on_two_lines_and_b602_on_one_are_two_items SideCopy.test_k30_5_another_rule_on_the_other_line_is_a_third_item SideCopy.test_k30_5_a_new_rule_never_rides_into_a_listed_item
  control "CWE numbers compared as text (K30.1)" src cwe-as-text SideCopy.test_k30_1_semgrep_s_cwe_spellings_join_bandit_s_number
  control "the highest fix, not the nearest (K30.2)" src highest-not-nearest SideCopy.test_k30_2_fixed_in_is_the_nearest_fix SideCopy.test_k30_k29_1_real_protobuf_and_jinja2_are_two_items
  control "a tool's error message quoted in the reason (K30.3)" src tool-text-in-reason SideCopy.test_k30_3_a_tool_s_error_text_reaches_no_output SideCopy.test_k30_3_the_real_npm_error_gives_the_program_s_own_reason
  control "the numbered line's title left uncut (K30.4 b)" src title-uncut SideCopy.test_k30_4b_a_long_advisory_title_is_cut_on_scan_s_line
  control "the message used as the title (K29.8)" src message-as-title SideCopy.test_k29_8_semgrep_s_title_is_its_rule_name_read_plainly SideCopy.test_k29_8_semgrep_s_message_reaches_no_output
  control "a merged item's to-do line with the first scanner's key only (K28.6)" src merged-key-dropped SideCopy.test_k28_6_a_merged_problem_left_on_the_list_stays_one_problem
  control "the seal renewed though verify failed at the save (K28.4)" src seal-verify-dropped SideCopy.test_k28_4_a_hand_change_in_the_range_is_never_sealed
  control "the seal committed in the copy the helper had (K26.8)" src seal-in-helper-copy SideCopy.test_k26_8_the_seal_commit_never_runs_where_the_helper_worked
  control "the copy's hooks folder not set to the person's (K26.3)" git hooks-path-unwritten SideCopy.test_k26_3_the_fix_s_save_runs_the_person_s_own_hooks
  control "a nested app skipped in silence (K26.4)" src nested-unsaid SideCopy.test_k26_4_a_nested_app_is_told_never_skipped
  control "a to-do line cleared though its scanner did not read the file (K26.6 a)" src cleared-unread SideCopy.test_k26_6a_a_to_do_line_the_reporting_scanner_did_not_read_is_never_cleared
  control "a fix added before the session died never told (K26.6 c)" src added-earlier-dropped SideCopy.test_k26_6c_a_fix_added_before_the_session_died_is_told_by_the_next_start
  control "a missing fcntl fails as before (K26.6 d)" src no-windows-line SideCopy.test_k26_6d_with_no_fcntl_start_says_it_does_not_run_on_windows
  control "every recorded LEFT file named again by finish (K26.6 f)" src left-repeated SideCopy.test_k26_6f_a_left_file_the_person_restored_is_not_named_again
  control "a held git's output to pipes again, so it dies with the program (K24.1)" src pipes-again SideCopy.test_k24_1_kill_9_on_the_program_alone_and_git_finishes
  control "SIGHUP not held (K24.1)" src hup-not-held SideCopy.test_k24_1_a_hang_up_to_the_group_waits_for_the_merge
  control "finish's two last writes not held (K24.5)" src finish-writes-not-held SideCopy.test_k24_5_a_stop_during_finish_s_two_last_writes_waits_for_them
  control "no line saying why a stop waits for git (K24.2)" src no-waiting-line SideCopy.test_k24_2_a_stop_while_a_held_git_hangs_says_why_it_waits SideCopy.test_k24_1_a_hang_up_to_the_group_waits_for_the_merge
  control "no path test in start (K22.3)" src start-path-test-dropped SideCopy.test_k22_3_start_refuses_a_side_copy_folder_inside_the_project
  control "report folders not recorded before the pass (K22.4)" src reports-not-recorded SideCopy.test_k22_4_no_report_folder_outlives_the_run
  control "the copy's path recorded after the clone (K22.5)" src copy-recorded-after-clone SideCopy.test_k22_5_a_start_stopped_in_its_clone_then_start_again
  control "the merge refusal dropped (K15.4)" src merge-refusal-dropped SideCopy.test_k15_4_a_fix_that_holds_a_merge_is_not_clean
  control "a branch holding an unused fix deleted" git rename-to-delete WholeRun.test_a_cheating_fix_sent_back_taken_out_and_not_used Start.test_leftover_of_a_stopped_session_with_a_fix_commit
  control "the stand-in run with the variable unset (the real pass not run)" wrap standin-always Scan.test_the_real_pass_runs_when_the_variable_is_unset
  control "finish counting fix commits instead of items" wrap count-commits WholeRun.test_one_commit_closing_two_items_counts_two
  control "the merge without -c merge.autoStash=false" git drop-autostash-off BringIn.test_the_merge_is_a_fast_forward_to_the_checked_commit_with_autostash_off
  control "bring-in trusting git alone (its own comparison of files dropped)" src own-comparison-dropped BringIn.test_a_staged_copy_of_the_fix_itself_is_refused
  control "the patch diff without --text" git drop-text Check.test_a_suppression_marker_in_a_file_marked_minus_diff
  control "a start that failed keeping what it made" git start-cleanup-skipped Start.test_a_start_that_fails_after_making_the_branch_and_the_copy_removes_them
  control "a report folder removed though its name is not a run folder's" wrap cache-unchecked Finish.test_a_report_folder_not_named_as_a_run_folder_is_left
  control "guard 1 seeing settings files only at the top folder" src settings-top-only Check.test_a_scanner_settings_file_in_a_subfolder_changed
  control "guard 3 allowing a manifest beside any fixed item" src manifest-any-item Check.test_a_manifest_changed_for_an_item_that_is_not_a_dependency
  control "the old 'it was not brought in' on NOT USED" src old-phrase WholeRun.test_a_fix_that_passed_and_was_never_brought_in
  control "the browser suite run at a save (the skip dropped)" src fixit-skip-dropped Suites.test_a_browser_suite_beside_a_python_suite
  control "every npm test script skipped (the skip widened)" src fixit-skip-widened Suites.test_an_npm_test_script_that_is_not_a_browser_suite_runs_and_counts
  control "check not passing --no-app" src no-app-not-passed Suites.test_a_browser_suite_beside_a_python_suite
  wait
  for k in $(seq 1 "$n"); do cat "$T/result-$k"; done
  [ "$(cat "$T"/result-* | grep -c '^FAIL')" = 0 ] || fail=1
  notrun="$(cat "$T"/result-* | grep -c '^not run here: ')"
else
  bad "controls not run: the facts must pass first, or a control proves nothing"
fi

[ ! -s "$ERRF" ] && ok "the whole run wrote nothing to stderr" || bad "the run wrote to stderr (a bad regex or an undefined helper fails here, not silently)"
[ "$fail" = 0 ] && echo "ALL PASSED (controls not run here: $notrun)" || { echo "SOME FAILED (controls not run here: $notrun)"; exit 1; }
