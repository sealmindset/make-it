#!/usr/bin/env bash
# A held build is not sent: the stop in the app's own checks (E10-S22, Part B, Task 3; build-standards Q17).
#   T-*  the texts, word for word: the check script and the .pre-commit-config.yaml lines in both scaffolds, and
#        /resume-it's catch-up passage. (Before a Ship, Q17 and the README are in test-pass-before-ship.sh.)
#   H-*  REAL behaviour: a throwaway repo with a scaffold's own check file and a local bare remote, `pre-commit install`,
#        real commits and pushes.
#   P-*  held-build-stop.py, run as the passage runs it, on a repo built for each line it can print: that line, exit 0,
#        and what is left behind. "As it was" is byte for byte: files and their modes, what is staged, branches, git's
#        hook files, the repo's git config.
# No network, and nothing of the person's is read or written: HOME and PRE_COMMIT_HOME are temporary, git may use local
# files only, and the scaffolds' outside check repos are replaced (git's url.insteadOf) by local stand-ins whose checks
# only write their id to a log. Three stand-ins carry the stages their real makers give them (pre-commit-hooks v5.0.0).
# The real ones at a real push: test-git-guards.sh, Part 3, in CI.
# Needs pre-commit: without it this fails, it never skips.
# Usage: test-held-build-stop.sh [ROOT]. With no ROOT it checks this repo, then runs every planted opposite: each must
# turn red the check its name starts with. An opposite whose own check is already red proves nothing: NOT RUN, and it
# fails. SHOW=1 prints what each opposite was caught by.
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
command -v pre-commit >/dev/null 2>&1 || { echo "FAIL pre-commit is not installed: nothing here was checked"; exit 1; }
T="$(mktemp -d)"; trap 'chmod -R u+w "$T" 2>/dev/null; rm -rf "$T"' EXIT
rc=0
python3 -I - "${1:-$root}" "$T" "${1:+only}" <<'PY' 2>"$T/stderr" || rc=$?
import concurrent.futures as cf, itertools, os, re, shutil, signal, stat, subprocess, sys, time
R, TMP, ONLY = os.path.abspath(sys.argv[1]), os.path.realpath(sys.argv[2]), sys.argv[3] == "only"
signal.signal(signal.SIGINT, signal.default_int_handler)   # started in the background, all below would ignore SIGINT
SC = ".claude/make-it/scaffolds"
APPS = ("fastapi-nextjs", "nextjs-fullstack")
PROG = ".claude/make-it/scripts/held-build-stop.py"
RSF = ".claude/commands/resume-it.md"
CFG, CHK, STATE = ".pre-commit-config.yaml", "scripts/held-build-check.sh", ".make-it-state.md"

# --- the texts, word for word ---------------------------------------------------------------------------------
SCRIPT = r'''#!/usr/bin/env bash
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
'''
TOP = ['minimum_pre_commit_version: "3.2.0"', "default_install_hook_types: [pre-commit, pre-push]", "default_stages: [pre-commit]"]
TOP_NOTE = '''# The checks below run at every save (commit); held-build runs at every send (push). The one
# `pre-commit install` switches both on.
'''
STOCK = ("trailing-whitespace", "end-of-file-fixer", "check-added-large-files")
STOCK_NOTE = '''      # stages: the makers of these three mark them to run at a send too; here they run at a
      # save only, like every other check.
'''
HOOK = '''      # A held build is not sent: while the saved .make-it-state.md has a "Build held:" line
      # (a serious safety problem make-it could not fix), git push is refused. /resume-it lifts it.
      - id: held-build
        name: a held build is not sent
        entry: bash scripts/held-build-check.sh
        language: system
        stages: [pre-push]
        always_run: true
        pass_filenames: false
'''
PASSAGE = r'''   - **A held build is not sent (Q17):** when `.pre-commit-config.yaml` exists, run this in the project -- routine, no ask:
     ```bash
     python3 -I "$HOME/.claude/make-it/scripts/held-build-stop.py"
     ```
     Say one line for what it printed, and nothing when it printed nothing (the check is already there). `ADDED`: "I added one check to your project and saved that one change: it stops a build that is held for a serious safety problem from being sent by mistake." `SWITCHED ON`: nothing. `NOT ADDED form`: say nothing, and add to TODO.md, unless the line is already there: "The check that keeps a held build from being sent could not be added: this project's `.pre-commit-config.yaml` is set up differently from the one make-it writes." `NOT ADDED` with any other reason: say nothing; the next session tries again. Q17 never goes in the gaps list or its ask.
'''
RUN = 'python3 -I "$HOME/.claude/make-it/scripts/held-build-stop.py"'
MESSAGE = "Add the check that keeps a held build from being sent"
MARK = "makeit.heldbuildstop"
HELD = "Build held: 1 serious safety problem(s) still open -- a stranger can read every record. This version has not been sent."

# an app's check file as earlier scaffolds wrote it, with one check of the person's own (it refuses while $REFUSE exists)
OWN = '''      - id: own-check
        name: own-check
        entry: bash -c 'echo own-check >> "$RAN"; [ ! -e "$REFUSE" ]'
        language: system
        always_run: true
        pass_filenames: false
'''
OLD = '''# Pre-commit hooks
# Install: pre-commit install

repos:
  # General file hygiene
  - repo: https://github.com/pre-commit/pre-commit-hooks
    rev: v5.0.0
    hooks:
      - id: trailing-whitespace
      - id: end-of-file-fixer
      - id: check-yaml
      - id: check-added-large-files
        args: ["--maxkb=500"]
      - id: no-commit-to-branch
        args: ["--branch", "main", "--branch", "master"]

  - repo: local
    hooks:
''' + OWN + '''
  # Secret detection
  - repo: https://github.com/gitleaks/gitleaks
    rev: v8.29.1
    hooks:
      - id: gitleaks
'''

# --- helpers ----------------------------------------------------------------------------------------------------
class Bad(Exception): pass
def need(cond, why):
    if not cond: raise Bad(why)
def ids(t): return re.findall(r"^\s*- id: (\S+)", t, flags=re.M)
def strip(t):
    """A scaffold's check file without what this change adds: the one an app built earlier has."""
    for x in (TOP_NOTE + "\n".join(TOP) + "\n\n", STOCK_NOTE, HOOK): t = t.replace(x, "")
    return re.sub(r"(- id: (?:%s)\n)        stages: \[pre-commit\]\n" % "|".join(STOCK), r"\1", t)
def want(old):
    """The check file the program must leave, from the one it found (blank lines apart)."""
    out, ls = [], old.splitlines()
    for i, l in enumerate(ls):
        if l == "repos:": out += [x for x in TOP if not re.search("^" + x.split(":")[0] + ":", old, flags=re.M)]
        out.append(l)
        m = re.match(r"(\s*)- id: (\S+)$", l)
        if m and m[2] in STOCK:
            own = itertools.takewhile(lambda x: x.strip() and not re.match(r"\s*- ", x), ls[i + 1:])
            if not any(re.match(r"""\s*['"]?stages['"]?\s*:""", x) for x in own): out.append(m[1] + "  stages: [pre-commit]")
    return "\n".join(out + ["  - repo: local", "    hooks:"]) + "\n" + HOOK

COUNT = itertools.count()
class Place:
    """One check's own folder: a home with make-it installed from W (path under the root -> bytes), a log, an environment."""
    def __init__(s, W):
        s.W, s.dir = W, os.path.join(TMP, f"c{next(COUNT)}")
        s.home = os.path.join(s.dir, "home"); os.makedirs(s.home)
        shutil.copy(os.path.join(TMP, "gitconfig"), os.path.join(s.home, ".gitconfig"))
        for p, b in W.items():
            if p.startswith(".claude/make-it/") and b is not None: s.put(os.path.join(s.home, p), b)
        s.ran, s.refuse = os.path.join(s.dir, "ran"), os.path.join(s.dir, "refuse")
        s.env = {"PATH": os.environ["PATH"], "HOME": s.home, "PRE_COMMIT_HOME": os.path.join(TMP, "pre-commit-home"), "TMPDIR": s.dir,
                 "GIT_CONFIG_NOSYSTEM": "1", "GIT_TERMINAL_PROMPT": "0", "PRE_COMMIT_COLOR": "never", "LC_ALL": "C", "RAN": s.ran, "REFUSE": s.refuse}
    def put(s, p, b):
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, "wb") as f: f.write(b if isinstance(b, bytes) else b.encode())
    def sh(s, d, cmd, ok=True, **env):
        r = subprocess.run(["bash", "-c", cmd], cwd=d, env={**s.env, **env}, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
        if ok and r.returncode: raise Bad(f"set-up: `{cmd[:90]}` ended {r.returncode}: {r.stdout.strip()[-300:]}")
        return r
    def out(s, d, cmd): return s.sh(d, cmd).stdout.strip()
    def log(s):
        if not os.path.exists(s.ran): return []
        with open(s.ran) as f: t = f.read().split()
        os.remove(s.ran); return t
    def repo(s, files, install=True):
        d = os.path.join(s.dir, "app"); shutil.rmtree(d, ignore_errors=True); shutil.rmtree(d + ".git", ignore_errors=True); os.makedirs(d)
        s.sh(s.dir, "git init -q --bare app.git"); s.sh(d, "git init -q -b work && git remote add origin ../app.git")
        for p, b in files.items(): s.put(os.path.join(d, p), b)
        s.sh(d, "git add -A && git commit -q -m base")
        if install: s.sh(d, "pre-commit install")
        s.log(); return d
    def save(s, d, files):
        for p, b in files.items(): s.put(os.path.join(d, p), b)
        s.sh(d, "git add -A && git commit -q -m 'a save'"); return s.log()

with open(os.path.join(TMP, "folds"), "w"): FOLDS = os.path.exists(os.path.join(TMP, "FOLDS"))   # does the file system take Scripts for scripts?
CHECKS = {}  # id -> (what it says, function of a Place; raises Bad)
def check(cid, says):
    def add(f): CHECKS[cid] = (says, f); return f
    return add
def text(p, path):
    need(p.W[path] is not None, f"{path} is missing"); return p.W[path].decode()

# --- T: the texts -------------------------------------------------------------------------------------------------
@check("T-script", "both scaffolds: scripts/held-build-check.sh, word for word")
def _(p):
    for s in APPS: need(text(p, f"{SC}/{s}/{CHK}") == SCRIPT, f"{s}: it differs")
@check("T-top", "both scaffolds' check file: the three settings and their comment, right before repos:")
def _(p):
    for s in APPS: need(text(p, f"{SC}/{s}/{CFG}").count("\n\n" + TOP_NOTE + "\n".join(TOP) + "\n\nrepos:\n") == 1, f"{s}: not there as written")
@check("T-hook", "both scaffolds' check file: held-build, word for word, the last check of the block prettier is in")
def _(p):
    for s in APPS: need(re.search(r"\n      - id: prettier\n(?:        .*\n)+" + re.escape(HOOK) + r"\n", text(p, f"{SC}/{s}/{CFG}")), f"{s}: not there as written")
@check("T-stock", "both scaffolds' check file: stages: [pre-commit] right under the three checks marked for a send, with the comment")
def _(p):
    st = "        stages: [pre-commit]\n"
    for s in APPS:
        t = text(p, f"{SC}/{s}/{CFG}")
        need(STOCK_NOTE + "      - id: trailing-whitespace\n" + st + "      - id: end-of-file-fixer\n" + st in t, f"{s}: the first two, or the comment, are not as written")
        need("      - id: check-added-large-files\n" + st + "        args:" in t, f"{s}: check-added-large-files is not as written")
@check("T-passage", "/resume-it: the catch-up passage, word for word, right after Q12's and before Q08's")
def _(p):
    t = text(p, RSF); need(t.count(PASSAGE) == 1, f"it is there {t.count(PASSAGE)} times as written")
    before, after = t.split(PASSAGE)
    need(before.splitlines()[-1].startswith("   - **Hooks on (Q12):**"), "the line before it is not Q12's")
    need(after.startswith("   - **The secret scan's version (Q08):**"), "the line after it is not Q08's")

# --- H: a scaffold's own check file, for real ---------------------------------------------------------------------
def app(p, name, state="# State\n"):
    f = {CFG: text(p, f"{SC}/{name}/{CFG}"), STATE: state, "a.ts": "1\n",
         "scripts/precommit-in-container.sh": 'echo "$1" >> "$RAN"\n'}   # stands in for the container: no Docker here
    if p.W[f"{SC}/{name}/{CHK}"] is not None: f[CHK] = p.W[f"{SC}/{name}/{CHK}"]
    return p.repo(f)
def shown(out): return re.findall(r"^(.*?)\.{3,}.*(?:Passed|Failed|Skipped)$", out, flags=re.M)
def remote(p, d, ref, to): return p.out(d, f"git ls-remote {to} refs/heads/{ref} | cut -f1")
def sent(p, d, ref="work", to="origin", opt=""):
    p.log(); r = p.sh(d, f"git push {opt} {to} {ref}", ok=False)
    need(r.returncode == 0, f"a send of {ref} to {to} was refused: {r.stdout.strip()[-300:]}")
    need(shown(r.stdout) == ["a held build is not sent"], f"a send of {ref} to {to} showed these checks: {shown(r.stdout)}; want held-build and no other")
    need(remote(p, d, ref, to) == p.out(d, f"git rev-parse {ref}"), f"a send of {ref} to {to} did not arrive")
    return p.log()
def refused(p, d, ref="work", to="origin", src=None):
    before = remote(p, d, ref, to); r = p.sh(d, f"git push {to} {src or ref}:refs/heads/{ref}", ok=False)
    need(r.returncode != 0, f"a send of {src or ref} to {to} sent a held version")
    for l in ("Not sent: this version of your app is held.", HELD, "Run /resume-it: it starts with this."):
        need(l in r.stdout.splitlines(), f"a send of {src or ref} to {to} was refused without the line \"{l[:60]}\": {r.stdout.strip()[-300:]}")
    need(remote(p, d, ref, to) == before, f"a send of {src or ref} to {to} was refused, and the remote moved")
def hold(p, d): p.save(d, {STATE: f"# State\n\n## Current Status\n{HELD}\n"})
def lift(p, d): p.save(d, {STATE: "# State\n\n## Current Status\nready\n"})

for s in APPS:
    def save_and_send(p, s=s):
        d = app(p, s)
        for h in ("pre-commit", "pre-push"):
            f = os.path.join(d, ".git/hooks", h)
            need(os.access(f, os.X_OK) and b"File generated by pre-commit" in open(f, "rb").read(), f"a plain `pre-commit install` did not switch {h} on")
        r = p.save(d, {"a.ts": "2\n"}); every = [i for i in ids(text(p, f"{SC}/{s}/{CFG}")) if i != "held-build"]
        need(sorted(r) == sorted(every), f"a save ran {sorted(r)}; want every save check: {sorted(every)}")
        need("held build" not in p.out(d, "git commit --allow-empty -m again"), "a save ran held-build")
        r = sent(p, d); need(r == [], f"the first send ran save checks: {r}")
        p.save(d, {"a.ts": "3\n"}); r = sent(p, d); need(r == [], f"a later send ran save checks: {r}")
    check(f"H-{s}", f"{s}: one `pre-commit install` switches both on; a save runs every save check and not held-build; a send runs held-build alone")(save_and_send)
@check("H-held", "a held saved version is refused, first send and later ones, with its line and what to run; the line taken out and saved, it is sent")
def _(p):
    d = app(p, APPS[0]); hold(p, d); refused(p, d); lift(p, d); sent(p, d); hold(p, d); refused(p, d); lift(p, d); sent(p, d)
@check("H-disk", "a hold line only in the file on disk does not refuse (the stated limit), first send and later ones")
def _(p):
    d = app(p, APPS[0]); f = os.path.join(d, STATE); p.put(f, HELD + "\n"); sent(p, d)
    p.sh(d, f"git checkout -q {STATE}"); p.save(d, {"a.ts": "2\n"}); p.put(f, HELD + "\n"); sent(p, d)
@check("H-disk-lift", "a hold taken out only in the file on disk still refuses")
def _(p):
    d = app(p, APPS[0]); hold(p, d); p.put(os.path.join(d, STATE), "# State\n"); refused(p, d)
@check("H-nostate", "a project with no saved state file is not stopped")
def _(p):
    d = app(p, APPS[0]); p.sh(d, f"git rm -q {STATE} && git commit -q -m none"); sent(p, d)
@check("H-mention", "the words anywhere but at the start of a line are not a hold")
def _(p):
    d = app(p, APPS[0]); p.save(d, {STATE: "# State\n- the `Build held:` line came out today\nNo Build held: line\n"}); sent(p, d)
@check("H-named", "a held branch sent by name from a clean one is refused, and a clean one from a held one is sent: to an empty remote, by address, to a known one")
def _(p):
    d = app(p, APPS[0]); p.sh(d, "git branch clean"); hold(p, d); p.sh(d, "git init -q --bare ../two.git && git remote add two ../two.git && git switch -q clean")
    refused(p, d); refused(p, d, to="../app.git"); p.sh(d, "git switch -q work"); sent(p, d, "clean")
    p.sh(d, "git switch -q clean"); p.save(d, {"a.ts": "2\n"}); refused(p, d)
    p.sh(d, "git switch -q work"); sent(p, d, "clean"); sent(p, d, "clean", "two")
@check("H-commit", "a held version sent by its commit id is refused")
def _(p):
    d = app(p, APPS[0]); p.sh(d, "git branch clean"); hold(p, d); p.sh(d, "git switch -q clean"); refused(p, d, src=p.out(d, "git rev-parse work"))
# An earlier save of a build that has since been fixed (design 3.11).
@check("H-first-ship", "a first build held on main, the lift saved on work: main is sent to an empty remote, and work after it")
def _(p):
    d = app(p, APPS[0], f"# State\n\n## Current Status\n{HELD}\n"); p.sh(d, "git branch main"); refused(p, d, "main"); lift(p, d)
    sent(p, d, "main"); sent(p, d, opt="-u")
@check("H-first-ship-known", "the same when the remote already knows another branch")
def _(p):
    d = app(p, APPS[0]); p.sh(d, "git branch other"); sent(p, d, "other"); hold(p, d); p.sh(d, "git branch main"); refused(p, d, "main"); lift(p, d)
    sent(p, d, "main"); sent(p, d, opt="-u")
@check("H-cut", "a branch cut while the build was held, with no saves of its own, is sent by name from the fixed work, whose state file only mentions the words")
def _(p):
    d = app(p, APPS[0]); hold(p, d); p.sh(d, "git branch cut"); p.save(d, {"a.ts": "2\n"}); refused(p, d, "cut")
    p.save(d, {STATE: "# State\n- the `Build held:` line came out today\n"}); sent(p, d, "cut")
@check("H-still", "a held branch sent by name from a later version that is still held is refused: to an empty remote, to a known one")
def _(p):
    d = app(p, APPS[0]); p.sh(d, "git branch other"); hold(p, d); p.sh(d, "git branch main"); p.save(d, {"a.ts": "2\n"}); refused(p, d, "main")
    sent(p, d, "other"); refused(p, d, "main")
@check("H-still-disk", "the same when the later version's line is taken out only in the file on disk, not saved: unstaged, then staged")
def _(p):
    d = app(p, APPS[0]); hold(p, d); p.sh(d, "git branch main"); p.save(d, {"a.ts": "2\n"}); p.put(os.path.join(d, STATE), "# State\n"); refused(p, d, "main")
    p.sh(d, f"git add {STATE}"); refused(p, d, "main")
@check("H-gone", "a held earlier save sent from a later saved version that has no state file at all goes out")
def _(p):
    d = app(p, APPS[0]); hold(p, d); p.sh(d, "git branch main"); refused(p, d, "main"); p.sh(d, f"git rm -q {STATE} && git commit -q -m none"); sent(p, d, "main")
# pipefail handed down by the shell. A read stops at the first line and git is cut off while still writing: certain, not
# likely, because 4 MB can't fit in what grep takes at once (under 100 KB) and the pipe (64 KB; 1 MB on a Linux with 64 KB pages).
BIG = f"{HELD}\n" + "a line of the state file\n" * 170000
def refused_with_pipefail(p, d, ref):
    for how, o in ((f"bash -o pipefail {CHK}", {}), (f"bash {CHK}", {"SHELLOPTS": "pipefail"})):
        r = p.sh(d, how, ok=False, PRE_COMMIT_LOCAL_BRANCH=f"refs/heads/{ref}", **o)
        need(r.returncode == 1 and HELD in r.stdout.splitlines(), f"`{how}` {o} let {ref} through")
    p.env["SHELLOPTS"] = "pipefail"; refused(p, d, ref)
@check("H-pipefail", "pipefail handed down and a 4 MB state file: a held version is refused, run by hand and in a real send")
def _(p):
    d = app(p, APPS[0]); p.save(d, {STATE: BIG}); refused_with_pipefail(p, d, "work")
@check("H-pipefail-later", "the same for a held earlier save sent from a later version that is still held, whose state file is 4 MB")
def _(p):
    d = app(p, APPS[0]); hold(p, d); p.sh(d, "git branch main"); p.save(d, {STATE: BIG}); refused_with_pipefail(p, d, "main")

# --- P: the program ---------------------------------------------------------------------------------------------
def folder(p, d, what):
    """The folder git names for WHAT, whole; None where there is no git repo. (No `cd "$(git ...)"`: with nothing named, one bash stays where it is and another fails.)"""
    r = p.sh(d, f"git rev-parse {what} 2>/dev/null", ok=False); return os.path.join(d, r.stdout.removesuffix("\n")) if r.returncode == 0 else None
GITDIR = 'ls -A "$(git rev-parse --git-dir)" | grep -vx COMMIT_EDITMSG'   # a list of the program's own, left behind, would show here
def snap(p, d, config=True):
    """Everything a person could find changed: name -> value."""
    o = {k: p.sh(d, c, ok=False).stdout for k, c in {"HEAD": "git rev-parse HEAD; git symbolic-ref -q HEAD", "branches and tags": "git for-each-ref",
         "what is staged": "git ls-files -s", "git status": "git status --porcelain -uall", "what git looks away from": "git ls-files -v",
         "the staged change": "git diff --cached", "ORIG_HEAD": "git rev-parse -q --verify ORIG_HEAD", "the message git keeps": 'for m in SQUASH_MSG MERGE_MSG; do cat "$(git rev-parse --git-path $m)"; done', "stashes": "git stash list", "what git's folder holds": GITDIR}.items()}
    for top, tag in ((d, "file"), (folder(p, d, "--git-path hooks"), "git hook")):
        for b, ds, fs in os.walk(top):
            ds[:] = [x for x in ds if x != ".git"]
            for f in fs:
                q = os.path.join(b, f); r = os.path.relpath(q, top)
                if r.endswith(".sample") or r == ".git": continue
                if os.path.islink(q): o[f"{tag} {r}"] = os.readlink(q)
                else:
                    with open(q, "rb") as g: o[f"{tag} {r}"] = (stat.S_IMODE(os.stat(q).st_mode), g.read())
    if config:
        with open(os.path.join(folder(p, d, "--git-common-dir"), "config"), "rb") as g: o["the repo's git config"] = g.read()
    return o
def hook_files(p, d):
    """git's two hook files that matter here: name -> (mode, bytes)."""
    o, top = {}, folder(p, d, "--git-path hooks")
    if top is None: return o   # no git repo: no hook files
    for h in ("pre-commit", "pre-push"):
        q = os.path.join(top, h)
        if os.path.isfile(q):
            with open(q, "rb") as f: o[h] = (stat.S_IMODE(os.stat(q).st_mode), f.read())
    return o
def own_line(p, d, h="pre-commit"):
    """A line of the person's own in a hook file pre-commit wrote: an install rewrites that file whole, and the line is gone."""
    q = os.path.join(d, ".git/hooks", h)
    with open(q) as f: a, b = f.read().split("\n", 1)
    with open(q, "w") as f: f.write(a + "\necho my own line >/dev/null\n" + b)
SEND_ONLY = "install --hook-type pre-push"   # the one install the program may run
def calls(p):
    """How the last run called pre-commit, one line a call."""
    f = p.ran + ".calls"
    if not os.path.exists(f): return []
    with open(f) as h: return h.read().splitlines()
def installs(p, want, what="it"):
    got = [c for c in calls(p) if "install" in c.split()]; need(got == want, f"{what} ran these installs of pre-commit: {got}; want {want}")
def program(p, d, **env):
    need(p.W[PROG] is not None, f"{PROG} is missing"); p.was = hook_files(p, d)
    if "PATH" not in env: env["PATH"] = stub(p, "-", ":")
    if os.path.exists(p.ran + ".calls"): os.remove(p.ran + ".calls")
    return p.sh(d, RUN, ok=False, **env)
def said(r, line):
    line = line + "\n" if line else ""
    need(r.returncode == 0 and r.stdout == line, f"it printed {r.stdout[-300:]!r}, exit {r.returncode}; want {line!r}, exit 0")
def leaves(p, d, line, config=True, **env):
    a = snap(p, d, config); r = program(p, d, **env); said(r, line); b = snap(p, d, config)
    diff = sorted(k for k in {**a, **b} if a.get(k) != b.get(k)); need(not diff, f"after \"{line}\" these changed: {', '.join(diff)}")
def no(p, d, why, **env): leaves(p, d, "NOT ADDED " + why, **env)
def mark(p, d): return p.sh(d, f"git config --local --get {MARK}", ok=False).stdout.strip()
def old(p, cfg=OLD): d = p.repo({CFG: cfg, STATE: "# State\n", "a.txt": "1\n", "b.txt": "1\n"}); own_line(p, d); return d
def placed(p, cfg=None, install=True):
    d = p.repo({CFG: cfg or want(OLD), CHK: text(p, f"{SC}/{APPS[0]}/{CHK}"), STATE: "# State\n", "a.txt": "1\n"}, install)
    if install: own_line(p, d)
    return d
def unsent(p, cfg=None):
    """In place, and not switched on: git has no pre-push file."""
    d = placed(p, cfg); q = os.path.join(d, ".git/hooks/pre-push")
    if os.path.exists(q): os.remove(q)
    return d
def saves(p, d): return int(p.out(d, "git rev-list --count HEAD"))
def added(p, d, cfg=OLD, marked="true", files=(CFG, CHK)):
    n = saves(p, d); g = p.out(d, GITDIR); r = program(p, d); ran = p.log(); said(r, "ADDED"); made(p, d, n, cfg, marked, files)
    need(p.out(d, GITDIR) == g, "it left something in git's folder")
    installs(p, [] if "pre-push" in p.was else [SEND_ONLY]); return ran
def made(p, d, n, cfg=OLD, marked="true", files=(CFG, CHK)):
    """The one save the program makes, on top of N."""
    need(saves(p, d) == n + 1, "it did not leave exactly one new commit")
    m = p.out(d, "git log -1 --format=%B"); need(m == MESSAGE, f"the commit's message is {m!r}")
    f = p.out(d, "git show --name-only --format= HEAD").split(); need(f == [*files], f"the commit holds {f}; want {' and '.join(files)} alone")
    need(not p.out(d, f"git status --porcelain -- {CFG} {CHK}"), "the two files are not saved as they stand")
    with open(os.path.join(d, CFG)) as h: got = h.read()
    g, w = ([l for l in t.splitlines() if l.strip()] for t in (got, want(cfg)))
    bad = next((f"line {i + 1} reads {x!r}; want {y!r}" for i, (x, y) in enumerate(itertools.zip_longest(g, w)) if x != y), None)
    need(not bad, f"the check file, blank lines apart: {bad}")
    it = iter(got.splitlines()); need(all(l in it for l in cfg.splitlines()), "a line the file had was changed")
    with open(os.path.join(d, CHK), "rb") as h: need(h.read() == p.W[f"{SC}/{APPS[0]}/{CHK}"], "the check script is not the scaffold's")
    need(mark(p, d) == marked, f"the mark reads {mark(p, d)!r}; want {marked!r}")
    now = hook_files(p, d); need(all(now.get(h) == x for h, x in p.was.items()), f"git's own hook files that were there are not byte for byte as before: {[h for h, x in p.was.items() if now.get(h) != x]}")
def stops(p, d, ref="work"):
    """The app as the program left it: a send runs held-build alone, and a held version is refused."""
    r = sent(p, d, ref); need(r == [], f"a send runs save checks: {r}"); hold(p, d); refused(p, d, ref)
def stub(p, verb, then):
    """A PATH where pre-commit is the real one, and writes down how it was called; but for one verb: that one runs, then THEN."""
    b = os.path.join(p.dir, "bin"); real = shutil.which("pre-commit"); p.put(os.path.join(b, "pre-commit"),
      f'#!/usr/bin/env bash\necho "$*" >> "$RAN.calls"\nfor a in "$@"; do [ "$a" = {verb} ] && {{ "{real}" "$@" >/dev/null 2>&1; {then}; }}; done\nexec "{real}" "$@"\n')
    os.chmod(os.path.join(b, "pre-commit"), 0o755); return b + ":" + p.env["PATH"]
def theirs(p, d, h="pre-push"): q = os.path.join(d, ".git/hooks", h); p.put(q, '#!/bin/sh\necho theirs >> "$RAN"\n'); os.chmod(q, 0o755)

@check("P-args", "any argument: one line on stderr, exit 2, nothing changed")
def _(p):
    d = old(p); need(p.W[PROG] is not None, f"{PROG} is missing")
    for a in ("--check", "."):
        s = snap(p, d); r = p.sh(d, f"{RUN} {a} 2>/dev/null", ok=False); need(r.returncode == 2 and not r.stdout, f"{a}: exit {r.returncode}, stdout {r.stdout!r}")
        r = p.sh(d, f"{RUN} {a} 2>&1 >/dev/null", ok=False); need(len(r.stdout.splitlines()) == 1, f"{a}: stderr has {len(r.stdout.splitlines())} lines")
        need(snap(p, d) == s, f"{a}: something changed")
@check("P-nofile", "no check file, or no git repo: nothing printed, nothing changed")
def _(p):
    leaves(p, p.repo({"a.txt": "1\n"}, install=False), "")
    d = os.path.join(p.dir, "plain"); p.put(os.path.join(d, CFG), OLD); said(program(p, d), "")
    with open(os.path.join(d, CFG)) as f: need(os.listdir(d) == [CFG] and f.read() == OLD, "outside a git repo: something changed")
@check("P-nested", "an app inside a bigger repo: NOT ADDED nested, everything as it was")
def _(p):
    d = old(p); p.save(d, {f"app/{CFG}": OLD}); a = snap(p, d); said(program(p, os.path.join(d, "app")), "NOT ADDED nested"); need(snap(p, d) == a, "something changed")
@check("P-there", "in place and switched on: nothing printed; the mark is set when it was not, and nothing else changes")
def _(p):
    d = placed(p); leaves(p, d, "", config=False); need(mark(p, d) == "true", "the mark is not set"); leaves(p, d, "")
@check("P-switched", "in place, not switched on: SWITCHED ON, the send check is on, the mark is set, nothing saved")
def _(p):
    d = unsent(p); a = snap(p, d, config=False); said(program(p, d), "SWITCHED ON")
    b = snap(p, d, config=False); need("git hook pre-push" in b, "there is no pre-push hook"); b.pop("git hook pre-push"); need(a == b, "something else changed")
    need(mark(p, d) == "true", "the mark is not set"); installs(p, [SEND_ONLY]); stops(p, d)
@check("P-switched-locked", "SWITCHED ON is printed also when the mark cannot be written")
def _(p):
    d = placed(p); os.remove(os.path.join(d, ".git/hooks/pre-push")); p.put(os.path.join(d, ".git/config.lock"), ""); said(program(p, d), "SWITCHED ON")
@check("P-there-off", "in place, not switched on, and the save checks off: NOT ADDED hooks-off")
def _(p): no(p, placed(p, install=False), "hooks-off")
TYPES_OVER = "default_install_hook_types:\n  - pre-commit\n  - pre-push"
@check("P-there-unnamed", "in place, but the file does not name pre-push (no such line, a comment only, pre-commit alone): NOT ADDED setup-failed, never SWITCHED ON, and pre-commit is not called")
def _(p):
    for x in ("", "# " + TOP[1] + "\n", "default_install_hook_types: [pre-commit]\n"):
        d = unsent(p, want(OLD).replace(TOP[1] + "\n", x)); no(p, d, "setup-failed"); need(calls(p) == [], f"pre-commit was called: {calls(p)}; want nothing run")
@check("P-there-lines", "in place, and default_install_hook_types is a list over several lines: NOT ADDED setup-failed, and pre-commit is not called")
def _(p): d = unsent(p, want(OLD).replace(TOP[1], TYPES_OVER)); no(p, d, "setup-failed"); need(calls(p) == [], f"pre-commit was called: {calls(p)}; want nothing run")
for tid, what, cfg in (("broken", "a check file pre-commit cannot use", want(OLD) + "      - id: broken\n"), ("newer", "a check file that asks for a newer pre-commit than this one", want(OLD).replace(TOP[0], TOP[0].replace("3.2.0", "99.0.0")))):
    def unusable(p, cfg=cfg): d = unsent(p, cfg); no(p, d, "setup-failed"); installs(p, [])
    check(f"P-there-{tid}", f"in place, not switched on, and {what}: NOT ADDED setup-failed, no send hook, no install run")(unusable)
@check("P-there-order", "in place, not switched on, and pre-push not named: the guards are named first, hooks-off and then other-checks")
def _(p):
    d = unsent(p, want(OLD).replace(TOP[1], TYPES_OVER)); q = os.path.join(d, ".git/hooks/post-checkout"); p.put(q, "mine\n"); no(p, d, "other-checks"); rm_hook(p, d); no(p, d, "hooks-off")
@check("P-scriptless", "the file has the check and the script is missing: NOT ADDED script-missing, before any guard (on main too)")
def _(p):
    d = p.repo({CFG: want(OLD)}); own_line(p, d); no(p, d, "script-missing"); p.sh(d, "git switch -q -c main"); no(p, d, "script-missing")

def moved_aside(p, d): theirs(p, d); p.put(os.path.join(d, ".git/hooks/pre-push.legacy"), "# an older one\n")
for tid, what, do in (("theirs", "someone else's pre-push", theirs), ("legacy", "someone else's pre-push and an older one beside it, pre-push.legacy", moved_aside),
                      ("config", "a pre-commit hook installed with another check file", lambda p, d: p.sh(d, "pre-commit install -t pre-commit --config=other.yaml"))):
    def there(p, do=do): d = placed(p); os.remove(os.path.join(d, ".git/hooks/pre-push")); do(p, d); no(p, d, "other-checks")
    check(f"P-there-{tid}", f"in place, not switched on, and {what}: NOT ADDED other-checks, everything as it was")(there)
@check("P-there-notplain", "in place, and a pre-push pre-commit wrote with other options: that is not switched on; NOT ADDED other-checks, with the mark and without")
def _(p):
    d = placed(p); p.sh(d, "pre-commit install -t pre-push --allow-missing-config"); no(p, d, "other-checks"); p.sh(d, f"git config --local {MARK} true"); no(p, d, "other-checks")

def rm_hook(p, d): os.remove(os.path.join(d, ".git/hooks/pre-commit"))
def git_file(name): return lambda p, d: p.put(os.path.join(d, ".git", name), p.out(d, "git rev-parse HEAD") + "\n")
def edit(p, d):
    with open(os.path.join(d, CFG), "a") as f: f.write("# my note\n")
def ro(p, d): os.chmod(os.path.join(d, CFG), 0o444)
def sh(cmd): return lambda p, d: p.sh(d, cmd)
def other(h): return sh(f"pre-commit install -t {h}")
def on(b): return sh(f"git switch -q -c {b}")
def hook_file(name, body="mine\n"): return lambda p, d: p.put(os.path.join(d, ".git/hooks", name), body)
marked = sh(f"git config --local {MARK} true")
own_script = sh(f"mkdir -p scripts && echo mine > {CHK} && git add {CHK} && git commit -q --no-verify -m script")
def edit_script(p, d): p.put(os.path.join(d, CHK), "mine, changed\n")
def flag(o, f): return sh(f"git update-index --{o} {f}")
FLAGS = [(f"flag-{k}-{n}{'-edit' if e else ''}", f"git is told to look away from {f} ({o}), {'edited' if e else 'not edited'}", o, f, e)
         for k, f, ed in (("config", CFG, edit), ("script", CHK, edit_script)) for n, o in (("assume", "assume-unchanged"), ("skip", "skip-worktree")) for e in (None, ed)
         if not (e and f == CFG)]   # the check file, edited: P-hidden and P-hidden-skip
def ignored(make): return sh(f"echo scripts/ > .gitignore && git add .gitignore && git commit -q --no-verify -m ignore && mkdir -p scripts && {make}")
squashed = sh("git switch -q -c side && echo 2 > a.txt && git commit -qa --no-verify -m side && git switch -q work && git merge -q --squash side && test -s .git/SQUASH_MSG")
picked = sh("git switch -q -c side && echo 2 > a.txt && git commit -qa --no-verify -m side && git switch -q work && git cherry-pick -n side && test -s .git/MERGE_MSG && test ! -e .git/CHERRY_PICK_HEAD")
def reverting(p, d): p.save(d, {"a.txt": "2\n"}); p.sh(d, "git revert --no-commit HEAD && git rev-parse REVERT_HEAD")
link = sh(f"mv {CFG} real.yaml && ln -s real.yaml {CFG} && git add -A && git commit -q --no-verify -m link")
def above(line): return OLD.replace("\nrepos:\n", f"\n{line}\nrepos:\n")
FORM = above("default_stages: [pre-commit]")
def with_stages(x): return OLD.replace(OWN, OWN + "        stages:" + x + "\n")
GUARDS = [  # id, what, the line, what is done to the app's repo, its check file
 ("symlink", "the check file is a link", "symlink", [link], OLD), ("readonly", "it cannot be written", "read-only", [ro], OLD),
 ("merge", "a merge is unfinished", "unfinished", [git_file("MERGE_HEAD")], OLD), ("rebase", "a rebase is unfinished", "unfinished", [git_file("rebase-merge/head")], OLD),
 ("apply", "a rebase by patches is unfinished", "unfinished", [git_file("rebase-apply/head")], OLD),
 ("revert", "a revert is unfinished", "unfinished", [reverting], OLD), ("cherry", "a cherry-pick is unfinished", "unfinished", [git_file("CHERRY_PICK_HEAD")], OLD),
 ("sequencer", "a row of picks or reverts is unfinished", "unfinished", [git_file("sequencer/todo")], OLD), ("bisect", "a bisect has begun, a branch still checked out", "unfinished", [sh("git bisect start")], OLD),
 ("squash", "git keeps the message of a git merge --squash", "unfinished", [squashed], OLD),
 ("picked", "git keeps the message of a git cherry-pick -n", "unfinished", [picked], OLD),
 ("nobranch", "no branch is checked out", "unfinished", [sh("git switch -q --detach")], OLD),
 ("unsaved", "it has the person's unsaved change", "unsaved", [edit], OLD), ("staged", "that change is staged", "unsaved", [edit, sh("git add -A")], OLD),
 ("script", "an unsaved scripts/held-build-check.sh is there", "unsaved", [lambda p, d: p.put(os.path.join(d, CHK), "mine\n")], OLD),
 ("script-unseen", "the same, and git is told not to show new files", "unsaved", [lambda p, d: p.put(os.path.join(d, CHK), "mine\n"), sh("git config --local status.showUntrackedFiles no")], OLD),
 ("hidden", "it has a change git is told not to look for (assume-unchanged)", "unsaved", [sh(f"git update-index --assume-unchanged {CFG}"), edit], OLD),
 ("hidden-skip", "it has a change git is told not to look for (skip-worktree)", "unsaved", [sh(f"git update-index --skip-worktree {CFG}"), edit], OLD),
 *[(i, w, "unsaved", ([own_script] if f == CHK else []) + [flag(o, f)] + ([e] if e else []), OLD) for i, w, o, f, e in FLAGS],
 ("script-ignored", "a never-saved scripts/held-build-check.sh is there, and .gitignore covers it", "unsaved", [ignored(f"echo mine > {CHK}")], OLD),
 ("script-ignored-link", "the same, a link to a file that does not exist", "unsaved", [ignored(f"ln -s ../made-by-link {CHK}")], OLD),
 ("script-gone", "a saved scripts/held-build-check.sh that the person deleted", "unsaved", [own_script, sh(f"rm {CHK}")], OLD),
 *[(f"scripts-{i}", w, "unsaved", [sh(f"{c} && rm {n} && mkdir scripts"), *x], OLD) for i, w, n, c, x in (
   ("staged", "the person staged a new file named scripts and put a folder there", "scripts", "echo only-staged-words > scripts && git add scripts", []),
   ("staged-refused", "the same, and their own check would refuse the save", "scripts", "echo only-staged-words > scripts && git add scripts", [lambda p, d: p.put(p.refuse, "")]),
   ("staged-case", "the same, the file named Scripts", "Scripts", "echo only-staged-words > Scripts && git add Scripts", []),
   ("deleted", "the deletion of a saved file named scripts is staged, and a folder is there now", "scripts", "echo 1 > scripts && git add scripts && git commit -q --no-verify -m s && git rm -q --cached scripts", []),
   ("edited", "a saved file named scripts has a staged edit, and a folder is there now", "scripts", "echo 1 > scripts && git add scripts && git commit -q --no-verify -m s && echo only-staged-words > scripts && git add scripts", []))],
 ("script-link", "scripts/held-build-check.sh is saved as a link to a file of the person's", "unsaved", [sh(f"mkdir -p scripts && ln -s ../b.txt {CHK} && git add {CHK} && git commit -q --no-verify -m link")], OLD),
 ("main", "the branch is main", "default-branch", [on("main")], OLD), ("master", "the branch is master", "default-branch", [on("master")], OLD),
 ("off", "the save checks are off", "hooks-off", [rm_hook], OLD), ("off-theirs", "git's pre-commit file is someone else's", "hooks-off", [lambda p, d: theirs(p, d, "pre-commit")], OLD),
 ("off-norun", "git's pre-commit file cannot be run", "hooks-off", [sh("chmod -x .git/hooks/pre-commit")], OLD),
 ("other-push", "the person has pre-commit at a send, no mark", "other-checks", [other("pre-push")], OLD),
 ("other-msg", "the person has pre-commit at commit-msg", "other-checks", [other("commit-msg")], OLD),
 ("other-msg-mark", "the same with the mark set: it covers pre-push alone", "other-checks", [other("pre-push"), other("commit-msg"), marked], OLD),
 ("other-global", "a mark in the person's global git config does not count", "other-checks", [other("pre-push"), sh(f"git config --global {MARK} true")], OLD),
 ("other-theirs", "someone else's pre-push", "other-checks", [theirs], OLD), ("other-legacy", "someone else's pre-push and an older one beside it, pre-push.legacy", "other-checks", [moved_aside], OLD),
 ("other-config", "the pre-commit hook was installed with another check file", "other-checks", [sh("pre-commit install --config=other.yaml")], OLD),
 ("other-allow", "the pre-commit hook was installed with --allow-missing-config", "other-checks", [sh("pre-commit install --allow-missing-config")], OLD),
 ("other-file", "any other hook of the person's", "other-checks", [hook_file("post-checkout")], OLD), ("other-file-mark", "the same with the mark set", "other-checks", [other("pre-push"), marked, hook_file("post-checkout")], OLD),
 ("other-aside", "a hook moved aside, commit-msg.legacy, whoever wrote it", "other-checks", [hook_file("commit-msg.legacy", "# File generated by pre-commit\n")], OLD),
 ("other-push-plain", "the mark is set, and the pre-push hook was installed with --allow-missing-config", "other-checks", [sh("pre-commit install -t pre-push --allow-missing-config"), marked], OLD),
 ("other-push-norun", "the mark is set, and the pre-push hook cannot be run", "other-checks", [other("pre-push"), marked, sh("chmod -x .git/hooks/pre-push")], OLD),
 ("form-autocrlf", "Windows line endings that git changes itself: not an unsaved change", "form", [sh(f"git config --local core.autocrlf true && perl -pi -e 's/\\n/\\r\\n/' {CFG} && git add {CFG} && git diff --cached --quiet")], OLD),
 ("form-crlf", "Windows line endings", "form", [], OLD.replace("\n", "\r\n")), ("form-last", "a setting after repos:", "form", [], OLD + "\nfail_fast: true\n"),
 ("form-indent", "its items stand at the edge", "form", [], re.sub(r"^  ", "", OLD, flags=re.M)), ("form-flow", "repos: on one line", "form", [], "repos: []\n"),
 ("form-one", "one item is written in braces", "form", [], OLD + "  - {repo: local, hooks: [{id: x, name: x, entry: 'true', language: system}]}\n"),
 ("form-stages", "it sets default_stages", "form", [], FORM), ("form-types", "it sets default_install_hook_types", "form", [], above("default_install_hook_types: [pre-commit]")),
 ("form-min", "it asks for a pre-commit older than 3.2.0", "form", [], above('minimum_pre_commit_version: "2.10.0"')),
 ("form-stock", "one of the three checks marked for a send is written in braces", "form", [], OLD.replace("      - id: end-of-file-fixer\n", "      - {id: end-of-file-fixer}\n")),
 ("form-send", "a check of the person's own runs at a send, stages: [pre-push]", "form", [], with_stages(" [pre-push]")),
 ("form-send-old", "the same by its older name, stages: [push]", "form", [], with_stages(" [push]")),
 ("form-send-lines", "the same, its stages: a list over several lines", "form", [], with_stages("\n          - pre-push")),
 ("form-send-anchor", "the same, its name written with an anchor: [&a pre-push]", "form", [], with_stages(" [&a pre-push]")),
 ("form-send-tag", "the same, its name written with a tag: [!!str pre-push]", "form", [], with_stages(" [!!str pre-push]")),
 ("form-send-escape", 'the same, its name written with an escape: ["pre\\x2dpush"]', "form", [], with_stages(' ["pre\\x2dpush"]')),
 *[(f"form-id-{i}", f"a stock check's name written {w}", "form", [], OLD.replace("- id: trailing-whitespace\n", f"- id:{x}\n")) for i, w, x in (("tag", "with a tag", " !!str trailing-whitespace"),
   ("anchor", "with an anchor", " &x trailing-whitespace"), ("escape", "with an escape", ' "trailing\\x2dwhitespace"'), ("below", "on the line below", "\n          trailing-whitespace"))],
 ("form-lines", "a stages: list over several lines that names pre-commit alone", "form", [], with_stages("\n          - pre-commit")),
 # the order: two apply, the first is named
 ("order1", "a link and unwritable", "symlink", [link, ro], OLD), ("order2", "unwritable and unfinished", "read-only", [git_file("MERGE_HEAD"), ro], OLD),
 ("order3", "unfinished and unsaved", "unfinished", [git_file("MERGE_HEAD"), edit], OLD), ("order4", "unsaved, on main", "unsaved", [on("main"), edit], OLD),
 ("order5", "on main, save checks off", "default-branch", [on("main"), rm_hook], OLD), ("order6", "save checks off, others on", "hooks-off", [other("commit-msg"), rm_hook], OLD),
 ("order7", "others on, and a form it does not know", "other-checks", [other("commit-msg")], FORM)]
for gid, what, why, do, cfg in GUARDS:
    def guard(p, why=why, do=do, cfg=cfg):
        d = old(p, cfg)
        for f in do: f(p, d)
        no(p, d, why); installs(p, [])
    check(f"P-{gid}", f"{what}: NOT ADDED {why}, everything as it was, no install run")(guard)

@check("P-added", "ADDED: one commit, its message, the two files alone, made with the save checks on; then a send runs held-build alone and refuses a held version")
def _(p):
    d = old(p); ran = added(p, d); need(sorted(ran) == sorted(ids(OLD)), f"its save ran these checks: {sorted(ran)}; want all of the project's")
    leaves(p, d, ""); stops(p, d)
@check("P-mine", "ADDED leaves the person's other changes as they were: one staged, one not, one new file")
def _(p):
    d = old(p)
    for f in ("a.txt", "b.txt", "c.txt"): p.put(os.path.join(d, f), f"mine {f}\n")
    p.sh(d, "git add a.txt"); see = "git status --porcelain; git diff; cat a.txt b.txt c.txt"; a = p.out(d, see); added(p, d); need(p.out(d, see) == a, "they read differently")
for s in APPS:
    def earlier(p, s=s):
        cfg = strip(text(p, f"{SC}/{s}/{CFG}")); d = p.repo({CFG: cfg, STATE: "# State\n", "scripts/precommit-in-container.sh": 'echo "$1" >> "$RAN"\n'}); own_line(p, d); added(p, d, cfg); stops(p, d)
    check(f"P-added-{s}", f"ADDED on the check file an app built earlier from {s} has")(earlier)
def variant(cid, says, cfg):
    def f(p): d = old(p, cfg); added(p, d, cfg); stops(p, d)
    check(cid, says)(f)
variant("P-min", "ADDED keeps a minimum_pre_commit_version of the file's own that is high enough (3.10.0 is above 3.2.0)", above('minimum_pre_commit_version: "3.10.0"\n'))
variant("P-stages", "ADDED adds no second stages: line to a check that has its own", OLD.replace('        args: ["--maxkb=500"]\n', '        args: ["--maxkb=500"]\n        stages: [pre-commit, manual]\n')
        .replace("- id: end-of-file-fixer\n", "- id: end-of-file-fixer\n        stages: [manual, pre-commit]\n").replace("      - id: check-yaml\n", "      # stages: [pre-push] was tried here\n      - id: check-yaml\n"))
i, j = OLD.index("      - id: trailing"), OLD.index("\n  - repo: local")
variant("P-indent", "ADDED lines its stages: line up with the id above it", OLD[:i] + re.sub(r"^  ", "", OLD[i:j], flags=re.M) + OLD[j:])
variant("P-noend", "ADDED on a file whose last line has no line end", OLD.rstrip("\n"))
@check("P-sample", "ADDED: the .sample files git puts there do not count")
def _(p): d = old(p); hook_file("post-merge.sample", "# File generated by pre-commit\n")(p, d); added(p, d)
@check("P-script-saved", "ADDED when a scripts/held-build-check.sh is saved already, with nothing unsaved or hidden about it")
def _(p): d = old(p); own_script(p, d); added(p, d)
@check("P-scripts-folder", "ADDED when a scripts folder with files of the person's is saved already")
def _(p): d = old(p); p.save(d, {"scripts/run.sh": "x\n"}); added(p, d)
@check("P-script-ours", "ADDED when the scaffold's own script is saved already: the save holds the check file alone")
def _(p):
    d = old(p); p.save(d, {CHK: text(p, f"{SC}/{APPS[0]}/{CHK}")}); added(p, d, files=(CFG,)); stops(p, d)
for vid, key in (("quoted", "'stages': [manual]"), ("spaced", "stages : [manual]")):
    variant(f"P-stages-{vid}", f"ADDED adds no second stages line to a check that has {key}", OLD.replace("- id: trailing-whitespace\n", f"- id: trailing-whitespace\n        {key}\n"))
variant("P-id-quoted", "ADDED with a check of the person's own whose plain name stands in quotes", OLD.replace("- id: own-check\n", '- id: "own-check"\n'))
variant("P-id-comment", "ADDED with a comment after the plain name of a check of the person's own", OLD.replace("- id: own-check\n", "- id: own-check # why\n"))
variant("P-stages-comment", "ADDED puts the stages: line under a check that has the word only in a comment at a line's end", OLD.replace("- id: trailing-whitespace\n", "- id: trailing-whitespace\n        language: system # stages: [manual] later\n"))
@check("P-folder-space", "ADDED in a project folder whose name ends in a space, as in any other")
def _(p): d = old(p); os.rename(d, d + " "); d += " "; added(p, d); stops(p, d)
@check("P-hooks-unlisted", "git's hooks folder cannot be listed: nothing printed, exit 0, everything as it was; the check in place already, and not")
def _(p):
    for d in (old, unsent):
        d = d(p); h = os.path.join(d, ".git/hooks"); m = stat.S_IMODE(os.stat(h).st_mode); a = snap(p, d); os.chmod(h, 0o311)
        try: r = program(p, d)
        finally: os.chmod(h, m)
        said(r, ""); b = snap(p, d); diff = sorted(k for k in {**a, **b} if a.get(k) != b.get(k)); need(not diff, f"these changed: {', '.join(diff)}")
def own_entry(x): return OLD.replace(re.search(r"entry: bash -c 'echo own-check.*", OLD)[0], "entry: " + x)
@check("P-sweep", "a check of the person's own runs git add -A: NOT ADDED save-refused, the branch where it was, their new file, unsaved edit, staged file and ORIG_HEAD as they were")
def _(p):
    d = old(p, own_entry("git add -A")); p.sh(d, "git update-ref ORIG_HEAD HEAD && echo private > notes.txt && echo edit >> a.txt && echo staged >> b.txt && git add b.txt"); no(p, d, "save-refused")
for tid, what, entry in (("config", "puts the check file back as it was saved", "git checkout HEAD -- .pre-commit-config.yaml"), ("script", "takes scripts out of every save", "git reset -q -- scripts"),
                         ("rewrite", "rewrites the check file and stages that (the named limit)", """bash -c 'echo "# tidied" >> .pre-commit-config.yaml; git add .pre-commit-config.yaml'""")):
    def tree(p, entry=entry):
        d = old(p, own_entry(entry)); p.sh(d, "echo edit >> a.txt && echo staged >> b.txt && git add b.txt"); no(p, d, "save-refused"); no(p, d, "save-refused")
    check(f"P-tree-{tid}", f"a check of the person's own {what}: NOT ADDED save-refused, everything as it was, and the same again")(tree)
@check("P-tree-nested", "a check of the person's own stages a nested repo that git is told to ignore: NOT ADDED save-refused, everything as it was")
def _(p):
    d = old(p, own_entry("git add -f sm")); p.sh(d, "git init -q ../sub && git -C ../sub commit -q --allow-empty -m one && git submodule --quiet add ../sub sm && git config -f .gitmodules submodule.sm.ignore all && git add -A && git commit -q --no-verify -m sm && git -C sm commit -q --allow-empty -m two")
    no(p, d, "save-refused")
@check("P-sweep-own-save", "a check of the person's own makes a save itself, and that is the last one: it is never moved, and nothing is printed")
def _(p):
    d = old(p, own_entry("bash -c 'git add -A && git commit -q --no-verify -m auto'")); p.put(os.path.join(d, "notes.txt"), "private\n"); a = p.out(d, "git rev-parse HEAD"); said(program(p, d), "")
    b = p.out(d, "git log -1 --format='%s %P'"); need(b == f"auto {a}", f"the last save is {b!r}; want theirs, on top of {a}"); need("notes.txt" in p.out(d, "git show --name-only --format= HEAD").split(), "their save does not hold their file")
def their_save(p, d, before):
    b = p.out(d, "git log -1 --format='%s %P'"); need(b == f"theirs {before}", f"the last save is {b!r}; want theirs, on top of {before}")
@check("P-theirs-between", "a check of the person's own makes a save without our two files, so git refuses the program's: NOT ADDED save-refused, their save the last one, everything else as it was")
def _(p):
    d = old(p, own_entry("bash -c 'git update-ref HEAD $(git commit-tree -p HEAD -m theirs HEAD^{tree})'")); p.sh(d, "echo edit >> a.txt && echo staged >> b.txt && git add b.txt")
    h = p.out(d, "git rev-parse HEAD"); a = snap(p, d); said(program(p, d), "NOT ADDED save-refused"); b = snap(p, d); their_save(p, d, h)
    diff = sorted(k for k in {**a, **b} if a.get(k) != b.get(k) and k not in ("HEAD", "branches and tags")); need(not diff, f"these changed: {', '.join(diff)}")
@check("P-theirs-changed", "a check of the person's own adds a line to the check file and saves it with our change in it: nothing printed, their save the last one, the two files on disk as it holds them")
def _(p):
    d = old(p, own_entry("""bash -c 'echo "# theirs" >> .pre-commit-config.yaml; git add .pre-commit-config.yaml; git commit -q --no-verify -m theirs'"""))
    h = p.out(d, "git rev-parse HEAD"); said(program(p, d), ""); their_save(p, d, h); t = p.out(d, f"git show HEAD:{CFG}"); need("- id: held-build" in t and "# theirs" in t, "set-up: their save does not hold our change and their line")
    n = p.out(d, f"git diff --name-only HEAD -- {CFG} {CHK}"); need(not n, f"not on disk as their save holds them: {n.split()}")
@check("P-theirs-script", "a check of the person's own makes a save that takes in our script and not the check file: nothing printed, their save the last one, our two files still on disk")
def _(p):
    d = old(p, own_entry("bash -c 'git reset -q -- .pre-commit-config.yaml; git commit -q --no-verify -m theirs'")); h = p.out(d, "git rev-parse HEAD"); said(program(p, d), ""); their_save(p, d, h)
    f = p.out(d, "git show --name-only --format= HEAD").split(); need(f == [CHK], f"set-up: their save holds {f}; want our script alone")
    need(not p.out(d, f"git diff --name-only HEAD -- {CHK}"), "the script is not on disk as their save holds it")
    with open(os.path.join(d, CFG)) as g: need("- id: held-build" in g.read(), "the check file was put back")
@check("P-own-save-ours", "a check of the person's own makes a save itself, and it takes in our two files and nothing else: not the program's, so never moved, and nothing is printed")
def _(p):
    d = old(p, own_entry("git commit -q --no-verify --allow-empty -m theirs")); a = p.out(d, "git rev-parse HEAD"); said(program(p, d), "")
    b = p.out(d, "git log -1 --format='%s %P'"); need(b == f"theirs {a}", f"the last save is {b!r}; want theirs, on top of {a}")
@check("P-refused-rename", "a refused save, with a rename staged and git's rename limit at 1: NOT ADDED save-refused, the staged rename as it was")
def _(p):
    d = old(p); p.sh(d, "seq 40 > a.txt && git add a.txt && git commit -q --no-verify -m long && git mv a.txt moved.txt && echo more >> moved.txt && git add moved.txt && git config diff.renameLimit 1")
    need(p.out(d, "git diff --cached --name-status").startswith("R"), "set-up: git does not see the rename"); p.put(p.refuse, ""); no(p, d, "save-refused")
if FOLDS:
    @check("P-scripts-case", "an app with a saved Scripts/run.sh: NOT ADDED, everything as it was, nothing staged; the person's next save holds only their file")
    def _(p):
        d = old(p); p.sh(d, "mkdir Scripts && echo x > Scripts/run.sh && git add -A && git commit -q --no-verify -m s"); a = snap(p, d); r = program(p, d)
        need(r.returncode == 0 and re.fullmatch(r"NOT ADDED [a-z-]+\n", r.stdout), f"it printed {r.stdout[-300:]!r}, exit {r.returncode}; want one NOT ADDED line, exit 0")
        b = snap(p, d); diff = sorted(k for k in {**a, **b} if a.get(k) != b.get(k)); need(not diff, f"these changed: {', '.join(diff)}")
        p.sh(d, "echo m > mine.txt && git add mine.txt && git commit -q -m mine"); f = p.out(d, "git show --name-only --format= HEAD").split(); need(f == ["mine.txt"], f"the person's next save holds {f}")
else: print("not run here: P-scripts-case (an app with a saved Scripts/run.sh): this file system tells Scripts from scripts")
@check("P-branch", "ADDED on another branch of the same repo, the mark set and the pre-push hook on: no install is run, and that file is byte for byte as before, a line of the person's in it")
def _(p):
    d = old(p); p.sh(d, "git branch older"); added(p, d); own_line(p, d, "pre-push"); p.sh(d, "git switch -q older"); added(p, d); stops(p, d, "older")
@check("P-worktree", "ADDED in a worktree: the mark counts for the whole repo, and the main folder gets the check too")
def _(p):
    d = old(p); p.sh(d, "git worktree add -q ../wt -b side"); added(p, os.path.join(p.dir, "wt")); need(mark(p, d) == "true", "the main folder does not see the mark"); added(p, d)
@check("P-worktree-merge", "a merge unfinished in a worktree: NOT ADDED unfinished there, everything as it was")
def _(p):
    d = old(p); p.sh(d, "git worktree add -q ../wt -b side"); w = os.path.join(p.dir, "wt"); p.sh(w, 'git rev-parse HEAD > "$(git rev-parse --git-path MERGE_HEAD)"'); no(p, w, "unfinished")
@check("P-locked", "ADDED is printed also when the mark cannot be written; the next run sets it and prints nothing")
def _(p):
    d = old(p); l = os.path.join(d, ".git/config.lock"); p.put(l, ""); added(p, d, marked=""); os.remove(l); leaves(p, d, "", config=False); need(mark(p, d) == "true", "the next run did not set the mark")
SETUP = [("validate", "pre-commit validate-config fails", "validate-config", "exit 1"), ("install", "pre-commit install fails half-way", "install", "exit 1"),
         ("notthere", "pre-commit install ends well and the send hook is not there", "install", 'rm -f "$(git rev-parse --git-path hooks/pre-push)"; exit 0')]
for sid, what, verb, then in SETUP:
    def setup(p, verb=verb, then=then):
        d = old(p); path = stub(p, verb, then); no(p, d, "setup-failed", PATH=path); installs(p, [SEND_ONLY] if verb == "install" else [])
    check(f"P-setup-{sid}", f"{what}: NOT ADDED setup-failed, the files and git's hook files as they were")(setup)
@check("P-refused", "the project's own checks refuse the save: NOT ADDED save-refused, all as it was, with a staged file too; once they pass, ADDED")
def _(p):
    d = old(p); p.put(p.refuse, ""); no(p, d, "save-refused"); p.put(os.path.join(d, "a.txt"), "staged\n"); p.sh(d, "git add a.txt"); no(p, d, "save-refused")
    os.remove(p.refuse); p.log(); added(p, d)
@check("P-refused-tidy", "a check that changes the file and refuses: NOT ADDED save-refused, the file as it was")
def _(p): no(p, old(p, OLD.replace('[ ! -e "$REFUSE" ]', 'echo "# tidied" >> .pre-commit-config.yaml')), "save-refused")
@check("P-refused-mark", "a refused save on another branch leaves the mark that was set and the hook that was on")
def _(p):
    d = old(p); p.sh(d, "git branch older"); added(p, d); p.sh(d, "git switch -q older"); p.put(p.refuse, ""); no(p, d, "save-refused")

# told to stop: the command it is running waits until the test lets it go, so the signal always lands in the middle of it
WAIT = 'touch "$RAN.on"; while [ -e "$REFUSE" ]; do sleep 0.05; done; '
def stop(p, d, sig, path=None):
    """The program, sent SIG (it alone) while a git or pre-commit command of its own runs; that command then goes on. What it printed."""
    need(p.W[PROG] is not None, f"{PROG} is missing"); p.put(p.refuse, ""); p.was = hook_files(p, d)
    q = subprocess.Popen(["python3", "-I", os.path.join(p.home, PROG)], cwd=d, env={**p.env, "PATH": path or p.env["PATH"]}, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, start_new_session=True)
    try:
        for _ in range(2400):
            if os.path.exists(p.ran + ".on") or q.poll() is not None: break
            time.sleep(0.05)
        need(q.poll() is None and os.path.exists(p.ran + ".on"), "it ended, or 2 minutes went by, before the command the test holds")
        q.send_signal(sig); time.sleep(0.5); os.remove(p.refuse)
        try: return q.communicate(timeout=120)[0]   # ends when all that holds its output has ended
        except subprocess.TimeoutExpired: raise Bad("it did not end within 2 minutes of the command it was running")
    finally:
        if os.path.exists(p.refuse): os.remove(p.refuse)
        try: os.killpg(q.pid, signal.SIGKILL)
        except (ProcessLookupError, PermissionError): pass
        q.wait()
def mine(p, d): p.put(os.path.join(d, "b.txt"), "mine\n")   # an unsaved change: pre-commit moves it aside while a save runs
def slow(then): return OLD.replace("""'echo own-check >> "$RAN"; [ ! -e "$REFUSE" ]'""", f"'{WAIT}{then}'")
for sname, sig in (("term", signal.SIGTERM), ("int", signal.SIGINT)):
    def stop_made(p, sig=sig):
        cfg = slow("true"); d = old(p, cfg); mine(p, d); n = saves(p, d); o = stop(p, d, sig); need(o == "", f"it printed {o!r}; want nothing")
        made(p, d, n, cfg); need(p.out(d, "git status --porcelain; cat b.txt") == "M b.txt\nmine", "the person's unsaved change is not as it was")
    check(f"P-stop-made-{sname}", f"told to stop (SIG{sname.upper()}) during the save, which then goes through: the save stays, the mark is set, nothing printed, the person's unsaved change is there")(stop_made)
    def stop_refused(p, sig=sig):
        d = old(p, slow("false")); mine(p, d); a = snap(p, d); o = stop(p, d, sig); need(o == "", f"it printed {o!r}; want nothing"); b = snap(p, d)
        diff = sorted(k for k in {**a, **b} if a.get(k) != b.get(k)); need(not diff, f"these changed: {', '.join(diff)}")
    check(f"P-stop-refused-{sname}", f"told to stop (SIG{sname.upper()}) during a save that is then refused: everything as it was, nothing printed")(stop_refused)
    for verb in ("validate-config", "install"):
        def stop_setup(p, sig=sig, verb=verb):
            d = old(p); mine(p, d); path = stub(p, verb, WAIT + "exit 0"); a = snap(p, d); o = stop(p, d, sig, path); need(o == "", f"it printed {o!r}; want nothing"); b = snap(p, d)
            diff = sorted(k for k in {**a, **b} if a.get(k) != b.get(k)); need(not diff, f"these changed: {', '.join(diff)}")
        check(f"P-stop-{verb}-{sname}", f"told to stop (SIG{sname.upper()}) during `pre-commit {verb}`: everything as it was, nothing printed")(stop_setup)

# --- the opposites: (check id: what is planted, what is changed in the files under test) -----------------------------
def sub(path, a, b):
    def f(W):
        t = (W[path] or b"").decode(); need(t.count(a) == 1, f"its text is there {t.count(a)} times"); return {**W, path: t.replace(a, b).encode()}
    return f
def both(name, a, b):
    def f(W):
        for s in APPS: W = sub(f"{SC}/{s}/{name}", a, b)(W)
        return W
    return f
def says(line): return lambda W: {**W, PROG: f"import sys\nsys.exit(2) if sys.argv[1:] else sys.stdout.write({(line + chr(10)) if line else ''!r})\n".encode()}
def wrap(post="", pre="", out="", env=""):
    """The program as it is, with PRE run before it, ENV set for it, POST run after it, or OUT printed for its line."""
    def f(W):
        code = ("import os, subprocess, sys\nq = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'held-build-stop-real.py')\n"
          f"n = 'CFG={CFG}; CHK={CHK}; HK=$(git rev-parse --git-path hooks 2>/dev/null); '\n"
          "def b(c): subprocess.run(['bash', '-c', n + c], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)\n"
          f"b({pre!r})\nr = subprocess.run(['bash', '-c', {env!r} + ' exec python3 -I \"$0\" \"$@\"', q] + sys.argv[1:], capture_output=True, text=True)\n"
          f"o = {out!r} + '\\n' if {out!r} and r.stdout else r.stdout\nsys.stdout.write(o); sys.stderr.write(r.stderr); sys.stdout.flush()\nb({post!r})\nsys.exit(r.returncode)\n")
        return {**W, PROG: code.encode(), PROG.replace(".py", "-real.py"): W[PROG]}
    return f
# a program with no guard at all: it makes the change and saves it past the project's checks
NAIVE = f'''import os, subprocess
C, S, H, TOP = {(CFG, CHK, HOOK, TOP)!r}
t = open(C).read()
if 'held-build' not in t: t = t.replace('repos:', '\\n'.join(TOP) + '\\nrepos:', 1) + '\\n  - repo: local\\n    hooks:\\n' + H
try: open(C, 'w').write(t)
except OSError: pass
os.makedirs('scripts', exist_ok=True)
open(S, 'w').write(open(os.path.dirname(os.path.abspath(__file__)) + '/../scaffolds/{APPS[0]}/' + S).read())
subprocess.run(['bash', '-c', 'pre-commit install --hook-type pre-push; git add ' + C + ' ' + S + '; git commit --no-verify -m x'], capture_output=True)
print('ADDED')
'''
def naive(W): return {**W, PROG: NAIVE.encode()}
# a program that makes the change right and gets a stop wrong. MODE dies: no handling; kills: it stops the command it runs, then puts all back;
# back: it waits, then puts all back though the save was made; tells: it waits and does right, and prints ADDED; leaves: it waits and leaves all as it is
# JUDGE: code run after its save, to say whether that save is the right one
def stopped(mode, judge=""):
    code = f'''import os, re, signal, subprocess, sys
C, S, M, MODE = {(CFG, CHK, MARK, mode)!r}
TOP, HOOK, STOCK = {(TOP, HOOK, STOCK)!r}
told, now = [], [None]
def on(*a):
    told.append(1)
    if MODE == 'kills' and now[0]: os.killpg(now[0].pid, signal.SIGTERM)
if MODE != 'dies': signal.signal(signal.SIGTERM, on); signal.signal(signal.SIGINT, on)
def run(*a):
    now[0] = subprocess.Popen(a, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True); r = now[0].wait(); now[0] = None; return r
old = open(C).read()
def back():
    if MODE != 'leaves':
        run('git', 'reset', '-q', '--', C, S); open(C, 'w').write(old)
        for f in (S, '.git/hooks/pre-push'):
            if os.path.exists(f): os.remove(f)
    sys.exit()
t = re.sub(r'(- id: (?:' + '|'.join(STOCK) + r')\\n)', r'\\1        stages: [pre-commit]\\n', old).replace('\\nrepos:', '\\n' + '\\n'.join(TOP) + '\\nrepos:', 1)
os.makedirs('scripts', exist_ok=True)
open(S, 'w').write(open(os.path.dirname(os.path.abspath(__file__)) + '/../scaffolds/{APPS[0]}/' + S).read())
open(C, 'w').write(t + '\\n  - repo: local\\n    hooks:\\n' + HOOK)
for c in (('pre-commit', 'validate-config', C), ('pre-commit', 'install', '--hook-type', 'pre-push'), ('git', 'add', S)):
    if run(*c) or told: back()
r = run('git', 'commit', '-q', '-m', {MESSAGE!r}, '--', C, S)
if r or (told and MODE == 'back'): back()
{judge}
run('git', 'config', '--local', M, 'true')
if not told or MODE == 'tells': print('ADDED')
'''
    return lambda W: {**W, PROG: code.encode()}
def undone(cond): return f"""def ask(*a, **e): return subprocess.run(a, env={{**os.environ, **e}}, stdout=subprocess.PIPE, text=True).stdout.strip()
if {cond}: run('git', 'update-ref', 'HEAD', 'HEAD^'); print('NOT ADDED save-refused'); back()"""
BY_LIST = undone("not set(ask('git', 'diff-tree', '--no-commit-id', '--name-only', '-r', 'HEAD').split()) <= {C, S}")
BY_DISK = undone("ask('bash', '-c', 'git read-tree HEAD^ && git update-index --add -- \"$0\" \"$1\" && git write-tree', C, S, GIT_INDEX_FILE=os.path.abspath('../after')) != ask('git', 'rev-parse', 'HEAD^{tree}')")
BY_FILE = "if not subprocess.run(['git', 'diff', '--quiet', 'HEAD^', 'HEAD', '--', C]).returncode: print('NOT ADDED save-refused'); back()"
RE = "; git commit -qa --amend --no-edit --no-verify"   # the change goes into the program's own save
HOOK_ON = 'printf "#!/bin/sh\\n# File generated by pre-commit\\n" > "$HK/pre-push"; chmod +x "$HK/pre-push"'
BARE = 'cp -p "$HK/pre-commit" "$HK/../kept"; pre-commit install; mv "$HK/../kept" "$HK/pre-commit"'   # a bare install, the person's line put back after it
AGAIN = "pre-commit install --hook-type pre-push"
ELSEWHERE = '[ "$(git branch --show-current)" = work ] || '
STAGED = 'mkdir -p scripts; echo x > "$CHK"; git add "$CHK"; rm "$CHK"'
UNMARK, SETMARK = f"git config --local --unset {MARK}", f"git config --local {MARK} yes"
REF = "${PRE_COMMIT_TO_REF:-${PRE_COMMIT_LOCAL_BRANCH:-HEAD}}"
ANCESTOR = 'git merge-base --is-ancestor "$sent" HEAD 2>/dev/null'
UNHELD = "! git cat-file -p HEAD:.make-it-state.md 2>/dev/null | grep -q '^Build held:'"
RULE = f"{ANCESTOR} &&\n  {UNHELD} && exit 0\n"
READS = '''held=$(git cat-file -p "$sent:.make-it-state.md" 2>/dev/null | grep -m1 '^Build held:') || exit 0\n''' + RULE
CONTROLS = [
 ("T-script: one scaffold's differs", sub(f"{SC}/{APPS[1]}/{CHK}", "every send", "each send")),
 ("T-top: one setting is gone", sub(f"{SC}/{APPS[1]}/{CFG}", TOP[0] + "\n", "")),
 ("T-top: their comment is gone", sub(f"{SC}/{APPS[0]}/{CFG}", TOP_NOTE, "")),
 ("T-hook: it runs only when files changed", sub(f"{SC}/{APPS[1]}/{CFG}", "        stages: [pre-push]\n        always_run: true\n", "        stages: [pre-push]\n")),
 ("T-hook: its comment is gone", sub(f"{SC}/{APPS[0]}/{CFG}", HOOK.split("      - id")[0], "")),
 ("T-stock: the comment is gone", sub(f"{SC}/{APPS[1]}/{CFG}", STOCK_NOTE, "")),
 ("T-stock: one of the three has no stages:", sub(f"{SC}/{APPS[1]}/{CFG}", "check-added-large-files\n        stages: [pre-commit]\n", "check-added-large-files\n")),
 ("T-passage: ADDED claims it cannot be sent anywhere", sub(RSF, "it stops a build that is held for a serious safety problem from being sent by mistake.", "while a build is held, it can't be sent anywhere.")),
 ("T-passage: the to-do line is added every session", sub(RSF, "add to TODO.md, unless the line is already there: \"The check that keeps", "add to TODO.md: \"The check that keeps")),
 ("T-passage: another passage stands between it and Q12's", sub(RSF, PASSAGE, "   - **Something else:** x\n" + PASSAGE)),
 ("T-passage: another passage follows it", sub(RSF, PASSAGE, PASSAGE + "   - **Something else:** x\n")),
 *[(f"H-{s}: {n}", sub(f"{SC}/{s}/{CFG}", a, b)) for s in APPS for n, a, b in (
   ("one install switches on the save checks alone", TOP[1] + "\n", ""), ("the save checks run at a send too", TOP[2] + "\n", ""),
   ("held-build runs at a save too", "stages: [pre-push]", "stages: [pre-commit, pre-push]"), ("held-build runs at a save only", "stages: [pre-push]", "stages: [pre-commit]"),
   *((f"{i} runs at a send, as its maker marks it", f"- id: {i}\n        stages: [pre-commit]\n", f"- id: {i}\n") for i in STOCK),
   ("a save check no longer runs at a save", "- id: check-merge-conflict\n", "- id: check-merge-conflict\n        stages: [manual]\n"))],
 ("H-held: it only warns", both(CHK, "exit 1\n", "exit 0\n")), ("H-held: the held line is not shown", both(CHK, ' "$held" ', " ")),
 ("H-held: what to run is not said", both(CHK, ' "Run /resume-it: it starts with this."', "")), ("H-held: it refuses always", both(CHK, "|| exit 0\n" + RULE, "\n")),
 ("H-disk: it reads the file on disk", both(CHK, READS, READS.replace('git cat-file -p "$sent:.make-it-state.md"', "cat .make-it-state.md").replace("git cat-file -p HEAD:.make-it-state.md", "cat .make-it-state.md"))),
 ("H-disk-lift: it reads the file on disk", both(CHK, 'git cat-file -p "$sent:.make-it-state.md"', "cat .make-it-state.md")),
 ("H-nostate: no state file refuses", both(CHK, "|| exit 0\n" + RULE, "|| { git cat-file -e HEAD:.make-it-state.md 2>/dev/null && exit 0; }\n")),
 ("H-mention: the words anywhere count", both(CHK, READS, READS.replace("'^Build held:'", "'Build held:'"))),
 ("H-named: it reads the version checked out", both(CHK, REF, "HEAD")), ("H-named: a first send reads the version checked out", both(CHK, REF, "${PRE_COMMIT_TO_REF:-HEAD}")),
 ("H-commit: a first send reads the version checked out", both(CHK, REF, "${PRE_COMMIT_TO_REF:-HEAD}")),
 *[(f"{c}: the version sent is judged by its own state file alone", both(CHK, RULE, "")) for c in ("H-first-ship", "H-first-ship-known", "H-cut")],
 *[(f"{c}: it need not be an earlier one", both(CHK, ANCESTOR, "true")) for c in ("H-named", "H-commit")],
 ("H-named: later goes by the date", both(CHK, ANCESTOR, '[ "$(git log -1 --format=%ct HEAD)" -ge "$(git log -1 --format=%ct "$sent")" ]')),
 ("H-named: the version checked out must be the earlier one", both(CHK, ANCESTOR, 'git merge-base --is-ancestor HEAD "$sent" 2>/dev/null')),
 ("H-cut: the words anywhere in the later version count", both(CHK, "grep -q '^Build held:'", "grep -q 'Build held:'")),
 ("H-gone: the later version must have a state file", both(CHK, UNHELD, "git cat-file -e HEAD:.make-it-state.md 2>/dev/null &&\n  " + UNHELD)),
 ("H-pipefail: pipefail is left on", both(CHK, "set +o pipefail\n", "")),
 # grep -m1 in the second read: every grep stops there; whether each one's -q leaves the rest unread is not known
 ("H-pipefail-later: pipefail is left on", lambda W: both(CHK, "set +o pipefail\n", "")(both(CHK, "grep -q '^Build held:'", "grep -m1 '^Build held:' >&2")(W))),
 ("H-still: the version checked out is not read", both(CHK, UNHELD, "true")),
 ("H-still-disk: the version checked out is read from the disk", both(CHK, "git cat-file -p HEAD:.make-it-state.md", "cat .make-it-state.md")),
 ("P-args: an argument is ignored", naive), ("P-args: nothing on stderr", says("")), ("P-nofile: it says so", says("NOT ADDED no-file")), ("P-nofile: a file is left behind", wrap("touch left")),
 ("P-nested: it is added in the inner folder", naive), ("P-nested: a file is left behind", wrap("touch left")),
 ("P-there: it says so", says("SWITCHED ON")), ("P-there: the mark is not set", wrap(UNMARK)), ("P-there: something else is written", wrap("touch left")),
 ("P-switched: nothing is switched on", says("SWITCHED ON")), ("P-switched: the mark is not set", wrap(UNMARK)), ("P-switched: a save is made", wrap("git commit -q --no-verify --allow-empty -m x")),
 ("P-switched-locked: it says it failed", wrap(out="NOT ADDED setup-failed")), ("P-there-off: it is switched on", wrap("pre-commit install")),
 ("P-there-unnamed: it says SWITCHED ON", wrap(out="SWITCHED ON")), ("P-there-unnamed: the mark is set", wrap(SETMARK)),
 *[(f"P-{c}: a bare install", wrap("pre-commit install")) for c in ("added", "switched", *(f"added-{s}" for s in APPS))],
 *[(f"P-{c}: a bare install, the person's line put back after it", wrap(BARE)) for c in ("added", "switched")],
 ("P-branch: an install over the pre-push that is there", wrap(ELSEWHERE + AGAIN)),
 ("P-branch: the same, that file put back after it", wrap(ELSEWHERE + '{ cp -p "$HK/pre-push" "$HK/../kept"; ' + AGAIN + '; mv "$HK/../kept" "$HK/pre-push"; }')),
 ("P-script-link: the right word, and the file it points to is written over", wrap('echo x > "$CHK"')),
 *[(f"P-form-send-{x}: the right word, after an install that is taken back", wrap(AGAIN + '; rm -f "$HK/pre-push"')) for x in ("anchor", "tag", "escape")],
 ("P-stages: a list of two plain names is refused", says("NOT ADDED form")),
 ("P-script-ours: only a save of exactly the two files counts", says("NOT ADDED save-refused")),
 *[(f"P-stages-{v}: the exact text stages: is looked for", wrap("perl -pi -e 's/^(      - id: trailing-whitespace)$/$1\\n        stages: [pre-commit]/' \"$CFG\"" + RE)) for v in ("quoted", "spaced")],
 ("P-folder-space: git's answer is stripped of every space", lambda W: {**W, PROG: b"import os, subprocess\nos.path.samefile(subprocess.check_output(['git', 'rev-parse', '--show-toplevel'], text=True).strip(), '.')\nprint('ADDED')\n"}),
 ("P-folder-space: the same, and the error is caught", says("")),
 ("P-hooks-unlisted: the error is not caught", lambda W: {**W, PROG: b"import os\nos.listdir('.git/hooks')\n"}), ("P-hooks-unlisted: the folder counts as empty", naive),
 ("P-sweep: what the save holds is not looked at", stopped("tells")), ("P-sweep: the right word, and the branch is not put back", wrap(f"git add -A; git commit -q --no-verify -m '{MESSAGE}'")),
 ("P-sweep: the right word, and the swept-in file stays staged", wrap("git add notes.txt")), ("P-sweep: the right word, and the unsaved edit is lost", wrap("git checkout -q -- a.txt")),
 ("P-sweep: the right word, and their staged file is unstaged", wrap("git reset -q")), ("P-sweep: ORIG_HEAD is moved", wrap("git update-ref -d ORIG_HEAD")),
 ("P-sweep-own-save: the branch is put back without a look at the message", wrap("git update-ref HEAD HEAD^")), ("P-sweep-own-save: it says ADDED", says("ADDED")),
 *[(f"P-tree-{i}: the save is judged by {n}", stopped("tells", j)) for i, n, j in (("script", "its list of files", BY_LIST), ("nested", "its list of files", BY_LIST), ("rewrite", "its list of files", BY_LIST),
   ("rewrite", "the files as they are on disk after it", BY_DISK), ("config", "whether the check file is new, and one is left", BY_FILE))],
 *[(f"P-tree-{i}: the save is not looked at", stopped("tells")) for i in ("config", "script", "nested", "rewrite")],
 ("P-tree-script: the right word, and a list of the program's own is left behind", wrap('cp "$HK/../index" "$HK/../held-build-stop.index"')), ("P-added: something is left in git's folder", wrap('touch "$HK/../left"')),
 ("P-mine: the tree is built from the person's own staged list", says("NOT ADDED save-refused")),
 *[(f"P-scripts-{i}: the right word, and the staged file is dropped", wrap(f"git rm -q --cached -f {n}")) for i, n in (("staged", "scripts"), ("staged-refused", "scripts"), ("staged-case", "Scripts"), ("edited", "scripts"))],
 ("P-scripts-folder: any scripts counts", says("NOT ADDED unsaved")), ("P-id-quoted: quotes are refused", says("NOT ADDED form")),
 ("P-theirs-between: nothing is put back, and nothing is printed", stopped("leaves")), ("P-theirs-between: the right word, and nothing is put back", wrap('echo "# x" >> "$CFG"; mkdir -p scripts; echo x > "$CHK"; git add "$CHK"')),
 ("P-theirs-between: their save is taken back", wrap("git update-ref HEAD HEAD^")),
 ("P-theirs-changed: the two files are put back", wrap('git reset -q -- "$CFG" "$CHK"; git show "HEAD^:$CFG" > "$CFG"; rm "$CHK"')), ("P-theirs-changed: the same, and it says so", says("NOT ADDED save-refused")),
 ("P-theirs-script: the check file alone is compared, so both are put back", wrap('git reset -q -- "$CFG" "$CHK"; git show "HEAD^:$CFG" > "$CFG"; rm "$CHK"')),
 ("P-theirs-script: the check file is put back", wrap('git show "HEAD^:$CFG" > "$CFG"')), ("P-theirs-script: it says it was refused", says("NOT ADDED save-refused")),
 ("P-scripts-deleted: the right word, and the deletion is unstaged", wrap("git reset -q -- scripts")), ("P-id-comment: a comment after the name is refused", says("NOT ADDED form")),
 ("P-own-save-ours: ADDED without a look at the message", says("ADDED")), ("P-own-save-ours: the branch is put back", wrap("git update-ref HEAD HEAD^")),
 ("P-refused-rename: the right word, and the old name is unstaged", wrap("git reset -q -- a.txt")),
 ("P-stages-comment: the key is found anywhere in a line", wrap("perl -0pi -e 's/        stages: \\[pre-commit\\]\\n//' \"$CFG\"" + RE)),
 ("P-picked: the right word, and the message is gone", wrap('rm -f "$HK/../MERGE_MSG"')),
 ("P-squash: the right word, and the message is gone", wrap('rm -f "$HK/../SQUASH_MSG"')),
 ("P-script-ignored: it is not seen, and the save fails", says("NOT ADDED save-refused")), ("P-script-ignored: the right word, and it is written over", wrap('echo x > "$CHK"')),
 ("P-script-ignored-link: the right word, and the link is written through", wrap('echo x > "$CHK"')), ("P-script-ignored-link: the right word, and the link is gone", wrap('rm "$CHK"')),
 ("P-script-gone: the right word, and it is there again", wrap('git checkout -q -- "$CHK"')),
 *([("P-scripts-case: our script is unstaged under our own spelling of its name", wrap(STAGED + '; git reset -q -- "$CHK"')), ("P-scripts-case: it says ADDED", naive)] if FOLDS else []),
 ("P-script-saved: it counts as unsaved", says("NOT ADDED unsaved")),
 *[(f"P-there-{c}: {n}", w) for c in ("broken", "newer", "lines", "unnamed") for n, w in (("the send hook is switched on without a look at the file", wrap(AGAIN + "; " + SETMARK, out="SWITCHED ON")),
   ("the right word, and the send hook is left on", wrap(AGAIN)), ("the right word, after an install that is taken back", wrap(AGAIN + '; rm -f "$HK/pre-push"')))],
 ("P-there-order: the file is looked at first", says("NOT ADDED setup-failed")),
 *[(f"P-{i}: the flag is not seen", wrap(pre=f"git update-index --no-{o} {f}")) for i, _, o, f, e in FLAGS if not e],
 *[(f"P-{i}: the right word, and the edit is written over", wrap('echo x > "$CHK"')) for i, _, o, f, e in FLAGS if e],
 *[(f"P-{i}: refused, and half a save is left", wrap("git commit -q --no-verify --allow-empty -m x", out="NOT ADDED save-refused")) for i, _, o, f, e in FLAGS if not e],
 ("P-scriptless: it says form", wrap(out="NOT ADDED form")), ("P-scriptless: the script is put there", wrap('mkdir -p scripts; echo x > "$CHK"')),
 *[(f"P-{g[0]}: no guard", naive) for g in GUARDS if not g[0].startswith("order")],
 *[(f"P-{g}: the right word, and the send hook is left on", wrap(HOOK_ON)) for g in ("symlink", "main", "other-msg", "form-last")],
 *[(f"P-{g}: the right word, and the mark is set", wrap(SETMARK)) for g in ("readonly", "off", "other-push", "form-min")],
 *[(f"P-{g}: the right word, and the file is changed", wrap('echo "# x" >> "$CFG"')) for g in ("merge", "unsaved", "form-crlf")],
 *[(f"P-{i}: the second one is named", says("NOT ADDED " + w)) for i, w in (("order1", "read-only"), ("order2", "unfinished"), ("order3", "unsaved"), ("order4", "default-branch"), ("order5", "hooks-off"), ("order6", "other-checks"), ("order7", "form"))],
 ("P-added: it says so and does nothing", says("ADDED")), ("P-added: the save skips the project's checks", wrap(env="SKIP=own-check,gitleaks")), ("P-added: past every check", naive),
 ("P-added: a third file is in the save", wrap("touch third && git add third" + RE)), ("P-added: another message", wrap("git commit -q --amend --no-verify -m Update")),
 ("P-added: two saves", wrap("git commit -q --allow-empty --no-verify -m x")), ("P-added: the mark is not set", wrap(UNMARK)), ("P-added: the send hook is not on", wrap('rm -f "$HK/pre-push"')),
 ("P-added: a line of the person's is changed", wrap('perl -pi -e "s/maxkb=500/maxkb=900/" "$CFG"' + RE)), ("P-added: another script is copied", wrap('echo "exit 0" > "$CHK"' + RE)),
 ("P-mine: the staged file goes into the save", wrap("git commit -q --amend --no-edit --no-verify")), ("P-mine: the unstaged change is lost", wrap("git checkout -q -- b.txt")), ("P-mine: all is staged", wrap("git add -A")),
 *[(f"P-added-{s}: refused", says("NOT ADDED form")) for s in APPS], *[(f"P-added-{s}: the three keep their makers' stages", wrap("perl -0pi -e 's/^( +)stages: \\[pre-commit\\]\\n//mg' \"$CFG\"" + RE)) for s in APPS],
 ("P-min: 3.10.0 is read as older than 3.2.0", says("NOT ADDED form")), ("P-min: the file's own minimum is replaced", wrap('perl -pi -e "s/3\\.10\\.0/3.2.0/" "$CFG"' + RE)),
 ("P-stages: a second stages: line", wrap("perl -pi -e 's/^(      - id: end-of-file-fixer)$/$1\\n        stages: [pre-commit]/' \"$CFG\"" + RE)),
 ("P-indent: always eight spaces", wrap("perl -pi -e 's/^      stages: \\[pre-commit\\]$/        stages: [pre-commit]/' \"$CFG\"" + RE)),
 ("P-noend: refused", says("NOT ADDED form")), ("P-sample: they count", says("NOT ADDED other-checks")),
 ("P-branch: the mark is not read", wrap(pre=UNMARK)), ("P-branch: the mark is never left", wrap(UNMARK)),
 ("P-worktree: the mark is the worktree's own", wrap(f"{UNMARK}; git config extensions.worktreeConfig true; git config --worktree {MARK} true")),
 ("P-worktree-merge: no guard", naive), ("P-worktree-merge: only the main folder is looked at", says("ADDED")),
 ("P-locked: it says it was not added", wrap(out="NOT ADDED save-refused")), ("P-locked: the next run sets nothing", wrap(UNMARK)),
 *[(f"P-setup-{s[0]}: {n}", w) for s in SETUP for n, w in (("it says ADDED", naive), ("the send hook is left on", wrap(HOOK_ON)), ("the script is left behind", wrap('mkdir -p scripts; echo x > "$CHK"')))],
 ("P-there-theirs: it is moved aside and the send check switched on", wrap("pre-commit install", out="SWITCHED ON")), ("P-there-theirs: the right word, and it is moved aside", wrap("pre-commit install")),
 ("P-there-legacy: the right word, and the older one is gone", wrap("pre-commit install")), ("P-there-config: the right word, and it is written over", wrap("pre-commit install")),
 ("P-there-notplain: it counts as switched on", says("")), ("P-there-notplain: the mark is set", wrap(SETMARK)), ("P-there-notplain: the right word, and it is written over", wrap("pre-commit install")),
 *[(f"P-{g}: the right word, and pre-commit is installed over it", wrap("pre-commit install -t pre-commit -t pre-push")) for g in ("other-theirs", "other-legacy", "other-config", "other-allow", "other-push-plain", "other-push-norun")],
 ("P-revert: the right word, and the revert is ended", wrap("git commit -q --no-verify --allow-empty -m x")), ("P-nobranch: a save on no branch", wrap("git commit -q --no-verify --allow-empty -m x")),
 *[(f"P-hidden{x}: the right word, and the change is no longer hidden", wrap(f'git update-index --no-{o} "$CFG"')) for x, o in (("", "assume-unchanged"), ("-skip", "skip-worktree"))],
 ("P-form-autocrlf: it is read as an unsaved change", says("NOT ADDED unsaved")),
 *[(f"P-stop-made-{s}: {n}", stopped(m)) for s in ("term", "int") for n, m in (("it dies, and the mark is not set", "dies"), ("it stops the save itself", "kills"), ("the files are put back under the save", "back"), ("it still prints", "tells"))],
 *[(f"P-stop-{w}-{s}: {n}", stopped(m)) for w in ("refused", "validate-config", "install") for s in ("term", "int") for n, m in (("it dies, and nothing is put back", "dies"), ("it waits, and nothing is put back", "leaves"))],
 *[(f"P-stop-refused-{s}: it stops the save itself", stopped("kills")) for s in ("term", "int")],
 ("P-refused: it is saved past the refusal", naive), ("P-refused: the send hook is left on", wrap(HOOK_ON)), ("P-refused: the script stays staged", wrap('mkdir -p scripts; echo x > "$CHK"; git add "$CHK"; rm "$CHK"')),
 ("P-refused: the staged file is no longer staged", wrap("git reset -q")), ("P-refused: the mark is set", wrap(SETMARK)),
 ("P-refused-tidy: what the check wrote stays", wrap('echo "# tidied" >> "$CFG"')), ("P-refused-tidy: the file's mode is not put back", wrap('chmod +x "$CFG"')),
 ("P-refused-mark: the mark is taken out", wrap('[ "$(git branch --show-current)" = work ] || ' + UNMARK)), ("P-refused-mark: the hook is taken out", wrap('[ "$(git branch --show-current)" = work ] || rm -f "$HK/pre-push"')),
]

# --- run -----------------------------------------------------------------------------------------------------------
fail = 0
def ok(m): print(f"ok   {m}")
def bad(m):
    global fail; print(f"FAIL {m}"); fail = 1
WORLD = {}
for q in [f"{SC}/{s}/{f}" for s in APPS for f in (CFG, CHK)] + [PROG, RSF]:
    f = os.path.join(R, q); WORLD[q] = None
    if os.path.isfile(f):
        with open(f, "rb") as h: WORLD[q] = h.read()
# the stand-ins: one local git repo for each outside check repo the check files name, at the version they name
found = {}
for t in [OLD] + [(WORLD[f"{SC}/{s}/{CFG}"] or b"").decode() for s in APPS]:
    for url, rev, body in re.findall(r"^  - repo: (https://\S+)\n    rev: (\S+)\n(.*?)(?=^  - repo:|\Z)", t, flags=re.S | re.M):
        a, b = found.setdefault(url, (set(), set())); a.add(rev); b.update(ids(body))
conf = "[user]\n\tname = held build test\n\temail = held@example.invalid\n[protocol]\n\tallow = never\n[protocol \"file\"]\n\tallow = always\n[gc]\n\tauto = 0\n[maintenance]\n\tauto = false\n"
for n, (url, (revs, hs)) in enumerate(sorted(found.items())):
    d = os.path.join(TMP, "standins", str(n)); os.makedirs(d)
    with open(os.path.join(d, ".pre-commit-hooks.yaml"), "w") as f:
        for h in sorted(hs):
            f.write(f"- id: {h}\n  name: {h}\n  entry: bash -c 'echo {h} >> \"$RAN\"'\n  language: system\n  always_run: true\n  pass_filenames: false\n")
            if h in STOCK: f.write("  stages: [pre-commit, pre-push, manual]\n")
    subprocess.run(["bash", "-c", "git init -q && git add -A && git -c user.name=t -c user.email=t@example.invalid commit -q -m x && for r in \"$@\"; do git tag \"$r\"; done", "x", *sorted(revs)],
                   cwd=d, env={"PATH": os.environ["PATH"], "HOME": TMP, "GIT_CONFIG_NOSYSTEM": "1"}, check=True)
    conf += f'[url "{d}"]\n\tinsteadOf = {url}\n'
with open(os.path.join(TMP, "gitconfig"), "w") as f: f.write(conf)
def result(f, W):
    p = Place(W)
    try: f(p)
    except Bad as e: return str(e) or "no"
    finally: subprocess.run(["chmod", "-R", "u+w", p.dir]); shutil.rmtree(p.dir, ignore_errors=True)
    return None
for cfg in [OLD] + [(WORLD[f"{SC}/{s}/{CFG}"] or OLD.encode()).decode() for s in APPS]:  # fill pre-commit's own folder before anything runs side by side
    why = result(lambda p: p.save(p.repo({CFG: cfg, "scripts/precommit-in-container.sh": "\n"}), {"x": "1\n"}), WORLD)
    if why: bad(f"the throwaway repos do not work here: {why[:400]}")
with cf.ThreadPoolExecutor(min(8, os.cpu_count() or 2)) as pool:
    red = set(); runs = {c: pool.submit(result, f, WORLD) for c, (_, f) in CHECKS.items()}
    for cid, (what, _) in CHECKS.items():
        why = runs[cid].result()
        if why is None: ok(f"{cid}: {what}")
        else: red.add(cid); bad(f"{cid}: {what}\n     {' '.join(why.split())[:400]}")
    if not ONLY:
        lone = [c for c in CHECKS if not any(n.split(":")[0] == c for n, _ in CONTROLS)]
        if lone: bad(f"(control) no opposite for: {', '.join(lone)}")
        caught, notrun, jobs = 0, [], []
        for name, f in CONTROLS:
            cid = name.split(":")[0]
            if cid not in CHECKS: bad(f"(control) no such check: {name}"); continue
            if cid in red: notrun.append(name); continue
            try: jobs.append((name, pool.submit(result, CHECKS[cid][1], f(WORLD))))
            except Bad as e: bad(f"(control) not planted, {e}: {name}")
        for name, j in jobs:
            why = " ".join((j.result() or "").split())
            if not why: bad(f"(control) not caught: {name}")
            elif why.startswith("set-up:"): bad(f"(control) its set-up broke, so it proves nothing: {name}\n     {why[:300]}")
            else: caught += 1
            if os.environ.get("SHOW") and why: print(f"     {name}\n       -> {why[:220]}")
        if notrun: bad(f"(control) NOT RUN: {len(notrun)} of {len(CONTROLS)} opposites, because their own check is red above")
        print(f"{'ok  ' if caught == len(CONTROLS) else 'note'} (control) {caught} of {len(CONTROLS)} opposites caught, each at its own check")
sys.exit(fail)
PY
if [ -s "$T/stderr" ]; then echo "FAIL the run wrote to stderr:"; sed "s/^/  stderr: /" "$T/stderr"; rc=1; fi
[ "$rc" = 0 ] && echo "ALL PASSED" || { echo "SOME FAILED"; exit 1; }
