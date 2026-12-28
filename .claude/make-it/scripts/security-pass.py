#!/usr/bin/env python3
"""Build-verify Part D's scanners, from pinned images. Spec: references/build-verify-security.md (Phase 1b, 6b).

Usage: security-pass.py scan <project>                         run the five scanners, print one line each
       security-pass.py audit-check <findings|coverage-ledger> <file>   run one of the audit's node checks
       security-pass.py findings <result.json> [--changed <file>]       one JSON line per finding of a scan's run
       security-pass.py recheck <earlier findings> <result.json> [--first <first result.json>]
                                                                        GONE, STILL or NOT RE-CHECKED for each
       security-pass.py after-save start|scan|fix <k>...|check [<k>...]|reader ok|no|bring-in|say <k> <words>|finish
                                                                        the check after a save, one verb at a time

`scan` lists the project's files from the disk (git is asked only about env files Trivy reported), runs Semgrep,
Bandit, npm audit, pip-audit and Trivy from images pinned by digest (pip-audit itself is installed in its image at run
time), and decides for each scanner one of: ran, NOT RUN (with the reason the tool gave), nothing to audit (with what it looked for).
Reports go to a private folder, ~/.cache/make-it-security/<project>/<run>/, with result.json beside them.
A key Trivy finds in an env file (.env, .env.*) that git ignores is no finding, when one git project covers both the app and
the file, and neither it nor one above it holds the file, staged or in any save; any doubt keeps it. trivy.left-out beside the
reports names those files.
Anything printed that came from the project or a tool is JSON-quoted: data, never a line of its own.
Exit: 0 the pass completed (whatever the lines say); 2 it could not do its job. `audit-check` exits with the
checker's own code. `findings` reads the reports beside result.json (--changed: a NUL-separated list of the project's
files; a finding is kept when its file, or the manifest or lock file it was audited from, is listed), prints each NOT
RUN scanner's line on stderr and exits 3 when there is one. `recheck` exits 0 only when every line is GONE (no NEW, no
INCOMPLETE), else 1; --first names the scan the earlier findings came from, so NEW is a key held more times than in it.
`after-save` (references/auto-scan.md) is always run from the person's project folder. `start` makes the branch
`auto-fix/<12>` at the save and a side copy of it beside the project (`<top>-worktrees/auto-fix-<12>`), where the fix
helper works: a repository of its own (its own objects, settings and refs, no remote; the person's name and email,
their author and committer settings, and their hooks folder as git resolves it for them (K26.3), the only settings
written into it), marked as this check's. What it covers is every file saved since the marker, or, with no marker,
every file of the save (K26.1); then a problem in no file of the person's own work is EXISTING, put on the to-do list
by the program and never fixed (K27.3). Their own work is what their branch changed since it left the default branch
(the merge-base with the branch origin/HEAD names, else a local main, else master), or the save's own changes when
there is none, the save is on it, or they share no history (K28.1).
Once the helper has it, no git command runs in it: its git is read only by fetch and `ls-remote` (an ordinary fetch of
its branch), run in the person's repo (forced, no tags, objects checked, no hook), by `check` and by `finish` before the
copy is removed whole; a fetch that leaves the person's branch other than the copy's, as ls-remote reads it, has failed. `scan` runs the pass on a fresh copy of the save and numbers the new items. An item is
one problem: a scanner's rule in a file, with a count (F3); dependency findings on one package in one lock file, the name
compared as its ecosystem does (K29.1); two scanners' rules in a file that cover exactly the same lines and share a CWE
number (K30.1, K30.5), with any rule linked to either, whatever the order (K30.8). Findings are grouped before any is
counted as KNOWN (a key of the group on a to-do line) or EXISTING (K29.2). `fix` lists the items sent to the
fix helper and the test suites `check` will run; `check` fetches, then runs the seven guards on the fetched fix branch
(no merge, settings files, suppression markers, files no item names or made into a link, the re-scan, the tests that
run without the app, and what is checked is the saved fix: the re-scan and the tests read a fresh copy of the tip, never
the side copy, the tests borrowing the packages the helper installed there); then, in a sealed project whose seal held at the save
(K28.4), it renews the seal as its own commit, in a copy of its own that no helper has had, fetched back the same way and used only as one
commit on the checked tip holding only the seal's files (K26.2, K26.8, K27.4 a). Each
fresh copy is written from git's own objects, each checked against its id, never by a checkout, into a private folder
beside the side copy (`auto-fix-<12>-export-*`), and removed with it; git's object replacement is off for the whole run.
`reader` records the second reader's verdict; `bring-in` fast-forwards the person's branch to the checked fix, with
hooks off (the person's own filters still run);
`say` records an item's plain line; `finish` writes TODO.md, moves the marker (git config make-it.autoscan) and cleans
up. A to-do line is cleared when its file is not in the save, or its scanner read the file in full and no longer
reports it (K27.2; a Trivy secret line's file is read when Trivy ran, K27.5). A file semgrep parsed only in part
(K27.1) is read enough for `scan` to run, never enough for a problem in it to count as gone, here or in `recheck`.
The run's state is the file `git rev-parse --git-path make-it-autoscan-run`. A verb out of order, with no run in
flight, or asked for what the run does not allow: one line on stderr, exit 2, nothing changed. Exit 1: a check that is
not clean, or a bring-in that is REFUSED. Exit 3: the scan could not run, or `start` found that the side copy's folder
leads into the project, an app in a folder inside a bigger repo (K26.4) or Windows (K26.6 d) (NOT RUN, nothing made).
A stop (SIGTERM, Ctrl-C or SIGHUP, to the program or its whole group) while git writes to the person's repo waits for
git, records the step and exits 2; the first stop while that git runs prints one line on stderr saying why, with git's
pid (K24.2), and a git that hangs is never killed. Every git command run while a stop is held has no tie to the program
(K23.1, K24.1): a session of its own, so no stop reaches it, stdin from /dev/null, and its output in temporary files
that have no name, never pipes, so it finishes alone if the program dies, and nothing of its output is left. They are
`start`'s branch, and its removal when start fails; every fetch into the person's repo (`check`'s, the seal's, and the
last one before the copy is removed); `bring-in`'s merge; the clean-up's rename or removal of the fix branch, in
`start` and `finish`; `finish`'s TODO.md and marker; and the reads among them. `bring-in`'s `git status` takes no
lock. A fix is added when its tip is on the run's branch, whatever HEAD points at (K25.2): a merge git finished alone
after the program died is ADDED by the next bring-in (R1), and counted by finish; a fix added by a run that never
finished is told by the next start (K26.6 c). A merge git did not finish (git killed, or refusing part way) is never
repaired (K25.1): the next bring-in, finish or start, or that bring-in, writes nothing to the person's files or index,
and names on a LEFT line each file git itself (`git status`, or `git diff <save>` once HEAD has moved) sees as not as
saved, with the save that holds it, and finish names it again while git still does (K26.6 f); restoring it is the
person's call. A lock file in git's way is named in plain words and never removed. The side copy's path is recorded as
the run's before it is cloned, and each report folder's before its pass writes to it, so the next start or finish
removes what a stopped verb left. The run file is synced to the disk each time it is written (K26.6 e).
Standard library only. Everything in the project is read as data, never run here.
Accepted limits: Windows is refused (exit 2; `after-save start` says so, exit 3). The kept pip options (--pre,
--prefer-binary, --require-hashes, --only-binary, --no-binary) change the audit only as they change the app's own
install. Trivy's own requirements reader does not split a line at the separator characters this script refuses for
pip (checked with U+001C only).
The fix helper runs as the person and can write anywhere they can; the packages it installed decide the tests' verdict.
"""
import collections
import contextlib
import hashlib
import json
import os
import re
import secrets
import shutil
import signal
import stat
import subprocess
import sys
import tempfile
import time
import unicodedata

IMAGES = {  # the one place the pins live; each is the multi-architecture index digest
    "semgrep": "semgrep/semgrep:1.85.0@sha256:b4c2272e0a2e59ca551ff96d3bbae657bd2b7356e339af557b27a96d9e751544",
    "bandit": "ghcr.io/pycqa/bandit/bandit@sha256:b405a808f5d50156aee921a77fb17c044d69d90ecef6499447a037678967c936",  # 1.9.4
    "trivy": "aquasec/trivy:0.68.2@sha256:05d0126976bdedcd0782a0336f77832dbea1c81b9cc5e4b3a5ea5d2ec863aca7",
    "node": "node:22-alpine@sha256:1314fb30ec37592d5845e5a160d522c0e680972aa534549940b8d73bde88481a",
    "python": "python:3.12-slim@sha256:5e2bdb1b0d542d5039cffb8181c65930093949194a65c365dfb1b0fe13a4fa5b",  # pip-audit has none
}
IMAGE_OF = {"semgrep": "semgrep", "bandit": "bandit", "npm-audit": "node", "pip-audit": "python", "trivy": "trivy"}
ORDER = ["semgrep", "bandit", "npm-audit", "pip-audit", "trivy"]
PRUNE = {"node_modules", ".git", ".tox", "site-packages", "__pycache__", ".next", "dist", "build", ".turbo",
         ".mypy_cache", ".pytest_cache", ".ruff_cache"}
LOCKS = ("package-lock.json", "npm-shrinkwrap.json")
NOTHING = {"bandit": "no Python code found", "npm-audit": "no package-lock.json or npm-shrinkwrap.json found",
           "pip-audit": "no requirements file found (requirements*.txt)"}
HARDEN = ["--cap-drop=ALL", "--security-opt", "no-new-privileges"]
NOBODY = ["--user", "65534:65534"]
PIP_CMD = "pip install -q --root-user-action=ignore pip-audit==2.9.0 >&2 && pip-audit --format=json -r requirements.txt"
LIMIT = 1_000_000  # bytes of one requirements file; a bigger file is NOT RUN, never partly read
WHY = ", so pip-audit was not run on this file"
NAME = r"[A-Za-z0-9](?:[A-Za-z0-9._-]*[A-Za-z0-9])?"
SPEC = r"(?:~=|===|==|!=|<=|>=|<|>)\s*[A-Za-z0-9.*+!_-]+"
REQ = re.compile(rf"^({NAME})\s*(?:\[\s*({NAME}(?:\s*,\s*{NAME})*)\s*\])?\s*({SPEC}(?:\s*,\s*{SPEC})*)?\s*$")
MARKER_VARS = {"python_version", "python_full_version", "os_name", "sys_platform", "platform_release", "platform_system",
               "platform_version", "platform_machine", "platform_python_implementation", "implementation_name",
               "implementation_version", "extra", "and", "or", "in", "not"}
MTOK = re.compile(r"""\s*(\(|\)|===|==|!=|<=|>=|~=|<|>|"[A-Za-z0-9._ *+!-]*"|'[A-Za-z0-9._ *+!-]*'|[A-Za-z_]+)""")
BREAKS = re.compile("[\x00-\x08\x0b-\x1f\x7f-\x9f\u2028\u2029]")  # every control character but tab and newline, and the
# Unicode line and paragraph separators: str.splitlines() breaks on several of them (\x0b \x0c \x1c-\x1e \x85 U+2028/9)
COMMENT = re.compile(r"(^|\s+)#.*$")  # pip's own rule: "#" starts a comment at line start or after whitespace
HASH = re.compile(r"^(sha256|sha384|sha512):[0-9a-fA-F]+$")
BINVAL = re.compile(rf"^(:all:|:none:|{NAME}(?:,{NAME})*)$")
FLAGS = {"--pre", "--prefer-binary", "--require-hashes"}  # kept as they are: they change no host and read no file
BINARY = {"--only-binary", "--no-binary"}  # kept with a checked value
INCLUDE, EDIT, INDEX, OTHER = ("a file include (-r or -c)", "an editable package (-e)", "a package index or host option",
                               "another pip option")
LONG = [("--requirement", INCLUDE), ("--constraint", INCLUDE), ("--editable", EDIT), ("--index-url", INDEX),
        ("--extra-index-url", INDEX), ("--find-links", INDEX), ("--trusted-host", INDEX), ("--no-index", INDEX)]
GLOB = set("*?[]{}!\\")
BASE = os.path.join(os.path.expanduser("~"), ".cache", "make-it-security")
AUDIT_DIR = os.path.join(os.path.expanduser("~"), ".claude", "make-it", "security-audit")
KEEP_DAYS = 7
TIMEOUT = 15 * 60  # one container
BUDGET = 45 * 60  # the whole pass
ARG_BUDGET = 100_000  # characters of file names on one Bandit command line
GIT_LIMIT = 10  # seconds, one question to git about an env file
GIT_VARS = ("GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE", "GIT_COMMON_DIR", "GIT_OBJECT_DIRECTORY",
            "GIT_ALTERNATE_OBJECT_DIRECTORIES", "GIT_NAMESPACE", "GIT_PREFIX")  # dropped, so git works where it is run (K6)


class PassError(Exception):
    pass


def q(text, limit=300):
    """Project or tool text as one quoted, escaped token: it can never start a line or read as ours."""
    text = str(text)
    return json.dumps(text if len(text) <= limit else text[:limit] + "...")


def _is_venv(path):
    if not os.path.isfile(os.path.join(path, "pyvenv.cfg")):
        return False
    for sub in ("bin", "Scripts"):
        d = os.path.join(path, sub)
        if os.path.isdir(d) and any(n.startswith("python") for n in os.listdir(d)):
            return True
    for lib in ("lib", "Lib"):
        d = os.path.join(path, lib)
        if os.path.isdir(os.path.join(d, "site-packages")):
            return True
        if os.path.isdir(d) and any(os.path.isdir(os.path.join(d, n, "site-packages")) for n in os.listdir(d) if n.startswith("python")):
            return True
    return False


def discover(project):
    """The files to audit, read from the disk: no git, no links followed, installed and built folders skipped."""
    found = {"py": [], "locks": [], "reqs": [], "venvs": [], "linked": []}
    for top, dirs, files in os.walk(project, followlinks=False):
        rel_top = os.path.relpath(top, project)
        rel = (lambda n: n) if rel_top == "." else (lambda n: rel_top + "/" + n)
        if rel_top != "." and _is_venv(top):  # a virtualenv, whatever its name; never the project root
            found["venvs"].append(rel_top); dirs[:] = []; continue
        dirs[:] = [d for d in dirs if d not in PRUNE and not os.path.islink(os.path.join(top, d))]
        for f in files:
            p = os.path.join(top, f)
            audited = f in LOCKS or (f.startswith("requirements") and f.endswith(".txt"))
            if os.path.islink(p):
                if audited:
                    found["linked"].append(rel(f))
                continue
            if not os.path.isfile(p):
                continue
            if f.endswith(".py") and "tests" not in rel(f).split("/")[:-1]:
                found["py"].append(rel(f))
            elif f in LOCKS:
                found["locks"].append(rel(f))
            elif audited:
                found["reqs"].append(rel(f))
    return {k: sorted(v) for k, v in found.items()}


def _kind(tok):
    """What a pip option is, in any spelling: -rFILE, --req (pip takes abbreviations), --INDEX-URL."""
    name = tok.split("=", 1)[0].lower()
    if not name.startswith("--"):
        return {"r": INCLUDE, "c": INCLUDE, "e": EDIT, "i": INDEX, "f": INDEX}.get(name[1:2], OTHER)
    return next((kind for full, kind in LONG if len(name) > 2 and full.startswith(name)), OTHER)


def _requirement(req):
    """A plain requirement re-written from its parsed pieces, or the kind of line it is."""
    spec, _, marker = req.partition(";")
    if "://" in req or re.match(r"^\s*(git|hg|svn|bzr)\+", req) or "@" in spec:
        return None, "a URL or VCS requirement"
    if spec.lstrip().startswith((".", "/", "~")):
        return None, "a local path requirement"
    m = REQ.match(spec)
    if not m:
        return None, "not a plain package requirement"
    out = m.group(1)
    if m.group(2):
        out += "[" + ",".join(x.strip() for x in m.group(2).split(",")) + "]"
    if m.group(3):
        out += ",".join(op + v for op, v in re.findall(r"(~=|===|==|!=|<=|>=|<|>)\s*([A-Za-z0-9.*+!_-]+)", m.group(3)))
    if _:
        toks, pos = [], 0
        while pos < len(marker.rstrip()):
            t = MTOK.match(marker, pos)
            if not t or (t.group(1)[0].isalpha() and t.group(1) not in MARKER_VARS):
                return None, "an environment marker this pass does not accept"
            toks.append('"' + t.group(1)[1:-1] + '"' if t.group(1)[0] in "'\"" else t.group(1)); pos = t.end()
        if not toks:
            return None, "an environment marker this pass does not accept"
        out += " ; " + " ".join(toks)
    return out, None


def _line(line):
    """One logical line: (the line the script writes, None) or (None, the kind of line it refused)."""
    tokens = line.split(" ")  # pip's own split: the requirement ends at the first word that starts with "-"
    cut = next((i for i, t in enumerate(tokens) if t.startswith("-")), len(tokens))
    req, opts = " ".join(t for t in tokens[:cut] if t), [t for t in tokens[cut:] if t]
    flags = [t for t in opts if t.startswith("-")]
    for kind in (INCLUDE, EDIT, INDEX):  # the ones that reach another file or host are named first
        if any(t not in FLAGS | BINARY and _kind(t) == kind for t in flags):
            return None, kind
    out, hashes, i = [], [], 0
    while i < len(opts):
        t = opts[i]; name, eq, val = t.partition("=")
        takes = name in BINARY or name == "--hash"
        if takes and not eq:
            i += 1; val = opts[i] if i < len(opts) else ""
        if name == "--hash":
            if not req:
                return None, "a --hash with no package"
            if not HASH.match(val):
                return None, "a --hash that is not algorithm:hex"
            hashes.append(val)
        elif req or not ((t in FLAGS) or (name in BINARY and BINVAL.match(val))):
            return None, OTHER
        else:
            out.append(t if t in FLAGS else f"{name}={val}")
        i += 1
    if not req:
        return "\n".join(out), None
    text, why = _requirement(req)
    return (text + "".join(f" --hash={h}" for h in hashes), None) if text else (None, why)


def sanitise(raw):
    """D-A: the requirements file pip will see, written by this script from parsed pieces, or (None, why not).
    A file is used whole or not at all: too big, not UTF-8, a NUL byte or one line off the grammar makes it NOT RUN."""
    if len(raw) > LIMIT:
        return None, f"the file is larger than {LIMIT:,} bytes{WHY}"
    if b"\0" in raw:
        return None, "the file has a NUL byte" + WHY
    try:
        text = raw.decode("utf-8")
    except UnicodeDecodeError:
        return None, "the file is not UTF-8" + WHY
    text = text.lstrip("\ufeff").replace("\r\n", "\n").replace("\r", "\n")
    odd = BREAKS.search(text)  # pip splits lines with str.splitlines(): the two must never disagree on where a line ends
    if odd:
        return None, f"line {text.count(chr(10), 0, odd.start()) + 1}: a control or line-separator character{WHY}"
    lines = text.splitlines()
    logical, buf, start = [], [], 0
    for n, line in enumerate(lines, 1):  # pip's join_lines: a trailing backslash continues the line
        if not line.endswith("\\") or COMMENT.match(line):
            line = " " + line if COMMENT.match(line) else line
            if buf:
                logical.append((start, "".join(buf + [line]))); buf = []
            else:
                logical.append((n, line))
        else:
            start = start if buf else n
            buf.append(line.strip("\\"))
    if buf:
        logical.append((start, "".join(buf)))
    out = []
    for n, line in logical:
        line = COMMENT.sub("", line).strip()
        if line:
            text, kind = _line(line)
            if text is None:
                return None, f"line {n}: {kind}{WHY}"
            out.append(text)
    return "".join(l + "\n" for l in out), None


def private_dir(path, uid=None):
    """Make (mode 0700) or accept a folder only if it is a real folder, this user's, and no one else's to read."""
    if not hasattr(os, "getuid"):
        raise PassError("this script does not run on Windows yet")
    uid = os.getuid() if uid is None else uid
    try:
        os.mkdir(path, 0o700)
    except FileExistsError:
        pass
    except OSError as e:
        raise PassError(f"could not make the report folder {path}: {e}")
    st = os.lstat(path)
    if stat.S_ISLNK(st.st_mode) or not stat.S_ISDIR(st.st_mode):
        raise PassError(f"the report folder {path} is a link or not a folder: refused")
    if st.st_uid != uid or stat.S_IMODE(st.st_mode) & 0o077:
        raise PassError(f"the report folder {path} is not private to this user (owner {st.st_uid}, mode "
                        f"{oct(stat.S_IMODE(st.st_mode))}): refused")
    return path


def report_home(project, base=None):
    """The cache folder a scan of PROJECT makes its run folders in: <base>/<16 hex of its real path's hash>."""
    digest = hashlib.sha256(os.path.realpath(project).encode("utf-8", "surrogateescape")).hexdigest()
    return os.path.join(base or BASE, digest[:16])


def new_run(project, base=None):
    """A fresh run folder for this project; entries older than KEEP_DAYS are removed first, never followed."""
    base = base or BASE
    os.makedirs(os.path.dirname(base), exist_ok=True)
    private_dir(base)
    proj = private_dir(report_home(project, base))
    for old in os.listdir(proj):
        p = os.path.join(proj, old)
        st = os.lstat(p)
        if old.startswith("run-") and time.time() - st.st_mtime > KEEP_DAYS * 86400:
            try:
                shutil.rmtree(p) if stat.S_ISDIR(st.st_mode) else os.unlink(p)
            except OSError as e:
                raise PassError(f"could not remove the old report folder {p}: {e}")
    return tempfile.mkdtemp(prefix=time.strftime("run-%Y%m%d-%H%M%S-"), dir=proj)  # mode 0700


def unmountable(*paths):
    """Why Docker cannot take this path in a -v spec, or None."""
    for p in paths:
        bad = sorted({c for c in p if c == ":" or ord(c) < 32 or ord(c) == 127})
        if bad:
            return f"its path has a character Docker cannot mount ({q(''.join(bad))[1:-1]}), so it was not run"
    return None


def _chunks(files):
    out, cur, size = [], [], 0
    for f in files:
        if cur and size + len(f) + 1 > ARG_BUDGET:
            out.append(cur); cur, size = [], 0
        cur.append(f); size += len(f) + 1
    return out + ([cur] if cur else [])


def commands(project, found, pip_inputs):
    """(scanner, label, argv-after-name, refusal) for every container. The project goes in read-only, or one or two
    files of it do, or for pip-audit only the requirements file the script wrote itself; nothing else. A refusal means
    it is never run. pip_inputs: requirements file -> (the script's own copy, or None, and why not)."""
    src = ["-v", f"{project}:/src:ro", "-w", "/src"]
    # a virtualenv is left out only by an anchored path ("a/b"): a bare name would hide that name at any depth
    excl = [f"--exclude={n}" for n in sorted(PRUNE)] + [f"--exclude={v}" for v in found["venvs"] if "/" in v and not GLOB & set(v)]
    bad = unmountable(project)
    out = [("semgrep", None, HARDEN + src + [IMAGES["semgrep"], "semgrep", "scan", "--config", "p/owasp-top-ten", "--config",
                                             "p/security-audit", "--json", "--metrics=off"] + excl + ["."], bad)]
    for chunk in _chunks(found["py"]):
        out.append(("bandit", None, HARDEN + NOBODY + src + [IMAGES["bandit"], "-f", "json", "-q", "--"] + chunk, bad))
    for lock in found["locks"] + [l for l in found["linked"] if os.path.basename(l) in LOCKS]:
        folder = os.path.dirname(lock)
        pkg = os.path.join(folder, "package.json") if folder else "package.json"
        why = ("it is a link, which this pass never follows" if lock in found["linked"] else
               "there is no package.json beside it" if not os.path.isfile(os.path.join(project, pkg)) or os.path.islink(os.path.join(project, pkg))
               else unmountable(f"{project}/{pkg}", f"{project}/{lock}"))
        out.append(("npm-audit", lock, HARDEN + ["--user", "node", "-v", f"{project}/{pkg}:/app/package.json:ro", "-v",
                    f"{project}/{lock}:/app/{os.path.basename(lock)}:ro", "-w", "/app", IMAGES["node"], "npm", "audit", "--json"], why))
    for req in found["reqs"] + [r for r in found["linked"] if os.path.basename(r) not in LOCKS]:
        copy, why = pip_inputs[req]
        out.append(("pip-audit", req, HARDEN + ["-v", f"{copy}:/req/requirements.txt:ro", "-w", "/req",
                                                IMAGES["python"], "sh", "-c", PIP_CMD], why))
    out.append(("trivy", None, HARDEN + ["-v", f"{project}:/src:ro", "-w", "/", "-v", "make-it-trivy-cache:/root/.cache/trivy",
                                         IMAGES["trivy"], "fs", "--format", "json", "--quiet", "--skip-dirs", "node_modules",
                                         "--skip-dirs", ".venv", "/src"], bad))
    return out


def audit_cmd(kind, path, audit_dir=None):
    if kind not in ("findings", "coverage-ledger"):
        raise PassError(f"audit-check takes findings or coverage-ledger, not {q(kind)}")
    if not os.path.isfile(path) or os.path.islink(path):
        raise PassError(f"audit-check: no such file {q(path)}")
    why = unmountable(os.path.dirname(path), audit_dir or AUDIT_DIR)
    if why:
        raise PassError(f"audit-check: {why}")
    return ["docker", "run", "--rm", "--network", "none"] + HARDEN + NOBODY + [
        "-v", f"{audit_dir or AUDIT_DIR}:/audit:ro", "-v", f"{os.path.dirname(path)}:/audit-run:ro", IMAGES["node"], "node",
        f"/audit/validate-{kind}.cjs", f"/audit-run/{os.path.basename(path)}"]


# ---- deciding: each takes the parsed report and returns (summary, None, warnings) or (None, reason, 0) ----

def _semgrep(r):
    fatal = [e for e in r["errors"] if e.get("level") == "error"]
    if fatal:
        return None, (fatal[0].get("message") or "a fatal error").splitlines()[0], 0
    scanned = len(r["paths"]["scanned"])
    if not scanned:
        return None, "scanned no files", 0
    failed = {e.get("path") for e in r["errors"] if "PartialParsing" not in str(e.get("type"))}
    if len(failed) >= scanned:
        return None, f"every scanned file failed to parse or timed out ({len(failed)} of {scanned} files)", 0
    s = f"{len(r['results'])} findings, {scanned} files"
    s += f", {len(r['errors'])} file warnings" if r["errors"] else ""
    s += f", {len(r['skipped_rules'])} rules skipped" if r.get("skipped_rules") else ""
    return s, None, len(r["errors"])


def _bandit(r):
    files = [k for k in r["metrics"] if k != "_totals"]
    loc, errs = r["metrics"]["_totals"]["loc"], r["errors"]
    name = lambda e: e["filename"][2:] if e["filename"].startswith("./") else e["filename"]
    if not files or loc <= 0:
        return None, "read no lines of code", 0
    if len(errs) >= len(files):
        return None, f"could not parse any file (first: {name(errs[0])}: {errs[0].get('reason', '')})", 0
    s = f"{len(r['results'])} findings, {len(files)} files, {loc} lines"
    s += f", {len(errs)} file not parsed (first: {q(name(errs[0]), 200)})" if errs else ""
    return s, None, len(errs)


def _npm(r):
    if "error" in r:
        e = r["error"] if isinstance(r["error"], dict) else {}
        return None, r.get("message") or e.get("summary") or e.get("detail") or "npm audit reported an error", 0
    deps = r["metadata"].get("dependencies", {})
    total = deps.get("total") if isinstance(deps, dict) else deps
    return f"{r['metadata']['vulnerabilities']['total']} vulnerabilities in {int(total)} dependencies", None, 0


def _pip(r):
    deps = r["dependencies"]
    if not isinstance(deps, list):
        raise ValueError
    return f"{len(deps)} packages, {sum(1 for d in deps if d.get('vulns'))} vulnerable", None, 0


def _trivy(r):
    if r.get("SchemaVersion") != 2 or r.get("ArtifactName") != "/src":
        return None, f"the report is not for the project folder (target {r.get('ArtifactName')})", 0
    res = r.get("Results") or []
    return f"{len(res)} files, {sum(len(x.get('Vulnerabilities') or []) for x in res)} vulnerabilities", None, 0


DECIDE = {"semgrep": _semgrep, "bandit": _bandit, "npm-audit": _npm, "pip-audit": _pip, "trivy": _trivy}


def _read(path):
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            return f.read()
    except FileNotFoundError:
        return None


def _stderr_reason(err, code):
    lines = [l.strip() for l in (err or "").splitlines() if l.strip() and not l.strip().startswith(("Run 'docker", "See 'docker"))]
    marked = [l for l in lines if (l.lower().startswith("docker:") or any(w in l.lower() for w in ("error", "fatal", "failed", "denied")))
              and "complete log of this run" not in l]
    useful = [l for l in marked if "pip_audit._cli:Failed to install packages" not in l]  # pip-audit's wrapper says less than pip
    if marked or lines:
        return (useful or marked or lines)[-1]
    return f"no report and no error output (exit {code})"


def decide(run_dir, name, scanner):
    """One report: (True, summary, warnings) or (False, reason, 0). The reason is from the JSON when it gives one,
    else from stderr, else the exit code: never an empty file."""
    refusal = _read(os.path.join(run_dir, name + ".refused"))
    if refusal is not None:
        return False, refusal.strip(), 0
    text, err = _read(os.path.join(run_dir, name + ".json")), _read(os.path.join(run_dir, name + ".err"))
    code = (_read(os.path.join(run_dir, name + ".exit")) or "?").strip()
    try:
        summary, reason, warnings = DECIDE[scanner](json.loads(text))
    except Exception:
        return False, _stderr_reason(err, code), 0
    return (True, summary, warnings) if summary else (False, reason, 0)


def _reports(names, s):
    """One scanner's report names in a run folder, in the order collect() gives their parts."""
    bases = {n.rsplit(".", 1)[0] for n in names if n.rsplit(".", 1)[-1] in ("json", "err", "exit", "refused")}
    return sorted((b for b in bases if b == s or (b.startswith(s + "--") and b[len(s) + 2:].isdigit())),
                  key=lambda b: int(b[len(s) + 2:]) if "--" in b else 0)


def collect(run_dir):
    """Every scanner in ORDER gets exactly one state. A marker beside a report is an inconsistent folder: loud."""
    names = os.listdir(run_dir)
    out = {}
    for s in ORDER:
        marker = _read(os.path.join(run_dir, s + ".none"))
        reports = _reports(names, s)
        res = {"image": IMAGES[IMAGE_OF[s]], "counts": "", "warnings": 0, "reason": "", "parts": []}
        if marker is not None:
            if reports:
                raise PassError(f"{run_dir}: {s} has both a nothing-to-audit marker and a report")
            out[s] = dict(res, state="nothing to audit", reason=marker.strip())
            continue
        if not reports:
            out[s] = dict(res, state="NOT RUN", reason="no report: its step did not run")
            continue
        for n in reports:
            ok, text, warnings = decide(run_dir, n, s)
            label = None
            if "--" in n:
                raw = _read(os.path.join(run_dir, n + ".label"))
                if raw is None:
                    raise PassError(f"{run_dir}: {n} has no label")
                label = json.loads(raw)
            res["parts"].append({"file": label, "ran": ok, "text": text})
            res["warnings"] += warnings
        bad = [p for p in res["parts"] if not p["ran"]]
        res["state"] = "NOT RUN" if bad else "ran"
        res["counts"] = "; ".join(p["text"] for p in res["parts"] if p["ran"])
        res["reason"] = "; ".join(p["text"] for p in bad)
        out[s] = res
    return out


def line(s, res):
    """One line, with everything from the project or a tool quoted."""
    if res["state"] == "nothing to audit":
        return f"{s}: nothing to audit -- {res['reason']}"
    parts = res["parts"]
    if not parts:
        return f"{s}: NOT RUN -- {q(res['reason'])}"
    text = "; ".join((f"{q(p['file'])}: " if p["file"] is not None else "") + (p["text"] if p["ran"] else q(p["text"])) for p in parts)
    bad = sum(1 for p in parts if not p["ran"])
    if not bad:
        return f"{s}: ran -- {text}"
    return f"{s}: NOT RUN -- {text}" if len(parts) == 1 else f"{s}: NOT RUN for {bad} of {len(parts)} -- {text}"


# ---- findings and recheck: read-only, from a run folder scan wrote ----

FIELDS = ("key", "scanner", "id", "severity", "file", "line", "title")
LEVELS = {"CRITICAL", "HIGH", "MEDIUM", "LOW", "INFO"}
WORDS = {"ERROR": "HIGH", "WARNING": "MEDIUM", "MODERATE": "MEDIUM"}  # semgrep's and npm's own words


def _sev(word):
    w = str(word or "").upper()
    w = WORDS.get(w, w)
    return w if w in LEVELS else "UNKNOWN"


def _norm(path):
    """A leading ./ never makes two names differ."""
    path = str(path)
    while path.startswith("./"):
        path = path[2:]
    return path


def _first(text):
    """K28.2 (d): a title's first line, at most 120 characters with the "…"."""
    line = (str(text or "").splitlines() or [""])[0]
    return line if len(line) <= 120 else line[:119] + "…"


def _cwe(s, x):
    """K30.1: a code finding's CWE numbers, as numbers (bandit's issue_cwe.id; each entry of semgrep's extra.metadata.cwe,
    a string or a list, as CWE-78: ... or CWE-078), or None."""
    raw = [(x.get("issue_cwe") or {}).get("id")] if s == "bandit" else (x["extra"].get("metadata") or {}).get("cwe")
    raw = raw if isinstance(raw, list) else [raw]
    return frozenset(int(n) for v in raw if v is not None for n in re.findall(r"[0-9]+", str(v).split(":")[0])) or None


def _vkey(v):
    """K30.2: a version compared part by part, as a number where a part is one."""
    return tuple((1, int(p)) if p.isascii() and p.isdigit() else (0, p) for p in re.split(r"[.+-]", v))


def _pre(v):
    # ponytail: K30.8, a part holding a letter is a pre-release, so a post-release (1.0.post1) is passed over when a plain
    # version is listed (accepted); PEP 440 and semver parsing if that ever costs a nearer fix
    return bool(re.search(r"[A-Za-z]", v))


def _nearest(given, installed):
    """K30.2: one advisory's fix: the lowest listed version above the installed one (a pre-release only when nothing else
    is), or None. A list may come in any order, or comma-separated; a leading >=, >, = or ^ is dropped."""
    vs = [s for g in given if g for s in (re.sub(r"^[\s>=^]+", "", p).strip() for p in str(g).split(",")) if s]
    above = [v for v in vs if not installed or _vkey(v) > _vkey(str(installed))]
    return min([v for v in above if not _pre(v)] or above, key=_vkey) if above else None


def _highest(versions):
    """K30.2: an item's fix: the highest of its advisories' nearest fixes (a pre-release only when nothing else is), or None."""
    vs = [v for v in versions if v]
    return max([v for v in vs if not _pre(v)] or vs, key=_vkey) if vs else None


def _readable(x):
    """K29.8: the title scan's lines and a program-written to-do line show. semgrep's is the last dotted part of its rule's
    name, `-` and `_` read as spaces; any other scanner's is its title."""
    return re.sub("[-_]", " ", x["title"].rsplit(".", 1)[-1]) if x["scanner"] == "semgrep" else x["title"]


def _secret_rule(rule):
    """K5: a rule named for a secret."""
    return "secrets" in rule.split(".") or bool(re.search(r"secret|hard-?coded?|passw(or)?d|credential", rule, re.I))


def _found(s, r, label):
    """One report's findings: (id, severity, file, line, title, package or None, the files it was audited from or None,
    the weakness (CWE-<n>) or None, the version that fixes it or None, the package's ecosystem or None). The title is the
    tool's name for the problem, never text it built from the code (A2): semgrep's message is never read (K29.8)."""
    if s == "semgrep":
        return [(x["check_id"], _sev(x["extra"].get("severity")), x["path"], x["start"]["line"], x["check_id"], None, None,
                 _cwe(s, x), None, None) for x in r["results"]]
    if s == "bandit":
        return [(x["test_id"], _sev(x.get("issue_severity")), x["filename"], x.get("line_number"), x.get("test_name"), None, None,
                 _cwe(s, x), None, None) for x in r["results"]]
    if s == "npm-audit":
        folder = os.path.dirname(label)
        src = {label, os.path.join(folder, "package.json") if folder else "package.json"}  # npm audit reads both
        out = []
        for name, v in r.get("vulnerabilities", {}).items():
            fix = v.get("fixAvailable")  # K29.6 (b): its version, when the update it names is this package's own
            fix = fix.get("version") if isinstance(fix, dict) and fix.get("name") == name else None
            for a in v.get("via", []):
                if isinstance(a, dict):  # a name instead is a package that is vulnerable through another one: listed there
                    ghsa = str(a.get("url", "")).rsplit("/", 1)[-1]
                    out.append((ghsa if ghsa.startswith("GHSA-") else a.get("source") or "unknown", _sev(a.get("severity")), label, 0,
                                a.get("title"), a.get("name") or name, src, None, fix, "npm"))
        return out
    if s == "pip-audit":
        return [(v["id"], "UNKNOWN", label, 0, v.get("description"), d["name"], {label}, None,
                 _nearest(v.get("fix_versions") or [], d.get("version")), "pip")
                for d in r["dependencies"] for v in d.get("vulns") or []]  # pip-audit gives no severity
    out = []
    for x in r.get("Results") or []:
        t = x["Target"]
        out += [(v["VulnerabilityID"], _sev(v.get("Severity")), t, 0, v.get("Title"), v.get("PkgName"), {t}, None,
                 _nearest([v.get("FixedVersion")], v.get("InstalledVersion")), x.get("Type")) for v in x.get("Vulnerabilities") or []]
        out += [(v.get("RuleID"), _sev(v.get("Severity")), t, v.get("StartLine"), v.get("Title"), None, None, None, None, None)  # never Match
                for v in x.get("Secrets") or []]
    return out


def _files(s, r, label):
    """The files one report shows its tool read, those it reported an error for, and those semgrep parsed only in part."""
    if s == "semgrep":  # K27.1: a partial parse is not an error, as _semgrep and semgrep itself count it; any other one is
        partly = lambda e: "PartialParsing" in str(e.get("type"))
        return (r["paths"]["scanned"], [e["path"] for e in r["errors"] if e.get("path") and not partly(e)],
                [e["path"] for e in r["errors"] if e.get("path") and partly(e)])
    if s == "bandit":
        return [k for k in r["metrics"] if k != "_totals"], [e["filename"] for e in r["errors"]], []
    if s == "trivy":  # K28.2 (c): a package target; a file listed only for its secrets is no read lock file. A lock file
        # with no advisory left is listed without them, and without its packages unless Trivy lists them all
        return [x["Target"] for x in r.get("Results") or []
                if x.get("Packages") or x.get("Vulnerabilities") or not x.get("Secrets")], [], []
    return [label], [], []  # npm audit and pip-audit: the file the part audited


NOT_READ = "the re-scan did not read its file"
NOT_LISTED = "the re-scan does not list its file"  # Trivy: a report lists every file it audited
PARTLY = "the re-scan parsed only part of its file"  # K27.1: read enough to run on, never enough to call a problem gone


def _load(path, what):
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError) as e:
        raise PassError(f"could not read {what} {q(path)}: {type(e).__name__}")


def read_findings(result):
    """Each scanner's state from result.json, and the findings of every part that ran, read from the reports beside it,
    in ORDER. A finding's key names the scanner, the rule or advisory, the file and, for a dependency, the package.
    Also, per scanner, each file a part that ran read: None when read in full, else why not (PARTLY: semgrep parsed
    only part of it; a finding in the rest can't be seen)."""
    scanners = _load(result, "the result")["scanners"]
    run_dir = os.path.dirname(os.path.abspath(result))
    names = os.listdir(run_dir)
    note = os.path.join(run_dir, "trivy.left-out")  # the env files whose secrets are no finding (_left_out)
    try:
        left = _load(note, "the files left out")
    except (PassError, RecursionError):  # not there, or not readable: nothing is left out
        left = None
    left = {_norm(n) for n in left} if isinstance(left, list) and all(isinstance(n, str) for n in left) else set()
    out, read = [], {s: {} for s in ORDER}
    for s in ORDER:
        res = scanners[s]
        if res["state"] == "nothing to audit":
            continue
        reports = _reports(names, s)
        if len(reports) != len(res["parts"]):
            raise PassError(f"{run_dir}: {s} has {len(reports)} reports but result.json lists {len(res['parts'])}")
        for n, part in zip(reports, res["parts"]):
            if not part["ran"]:
                continue
            r = _load(os.path.join(run_dir, n + ".json"), "the report")
            ok, failed, partly = _files(s, r, part["file"])
            read[s].update(dict.fromkeys(map(_norm, ok)))
            read[s].update(dict.fromkeys(map(_norm, partly), PARTLY))
            read[s].update(dict.fromkeys(map(_norm, failed), "the re-scan reported an error for its file"))
            if s == "trivy":
                read[s].update(dict.fromkeys(left))  # a file left out counts as read
            for fid, sev, path, ln, title, pkg, src, cwe, fixed, eco in _found(s, r, part["file"]):
                fid, path = str(fid), _norm(path)
                if s == "trivy" and src is None and path in left:  # src is None: a secret, not a package
                    continue
                key = json.dumps([s, fid, path] + ([str(pkg)] if pkg is not None else []), separators=(",", ":"))
                out.append({"key": key, "scanner": s, "id": fid, "severity": sev, "file": path, "line": int(ln or 0),
                            "title": str(title or fid), "from": {_norm(p) for p in src} if src else {path},
                            "package": None if pkg is None else str(pkg), "cwe": cwe, "fixed": fixed, "eco": eco})
    return scanners, out, read


PIP = ("pip", "pipenv", "poetry", "python-pkg", "uv", "pylock")  # Trivy's Python package types (K30.4 a)


def _unit(x):
    """K29.1, K30.5 step 1: the unit a finding belongs to. A dependency's (never a Trivy secret's) is its lock file and
    package, the name compared as its ecosystem does (pip: PEP 503; npm: exactly); any other finding's is its scanner,
    rule id and file (F3: one unit, with a count)."""
    if x["package"] is not None:
        return ("package", x["file"], re.sub("[-_.]+", "-", x["package"]).lower() if x["eco"] in PIP else x["package"])
    return (x["scanner"], x["id"], x["file"])


def _join(units):
    """K30.5 step 2, K30.8: two units from different scanners are one item when they cover exactly the same lines of the
    file and share a CWE number; a unit joins every item it links to, and those become one, whatever the order. Nothing
    else joins; a unit with no CWE never does. The items' findings, in the order first seen."""
    out = []  # each [file, lines, [(scanner, CWE numbers) per unit], findings]
    for xs in units.values():
        lines = {x["line"] for x in xs}
        cwe = set().union(*[x["cwe"] or () for x in xs])
        hit = [g for g in out if cwe and g[0] == xs[0]["file"] and g[1] == lines
               and any(s != xs[0]["scanner"] and c & cwe for s, c in g[2])]
        if not hit:
            out.append([xs[0]["file"], lines, [(xs[0]["scanner"], cwe)], list(xs)])
            continue
        for g in hit[1:]:  # K30.8: linked through this unit, so one item
            hit[0][1] |= g[1]; hit[0][2] += g[2]; hit[0][3] += g[3]
        out = [g for g in out if not any(g is h for h in hit[1:])]
        hit[0][1] |= lines; hit[0][2].append((xs[0]["scanner"], cwe)); hit[0][3] += xs
    return [g[3] for g in out]


def only_changed(found, listed):
    """A finding is kept when its file, or the manifest or lock file it was audited from, is listed."""
    return [x for x in found if x["from"] & listed]


def findings(result, changed=None):
    scanners, found, _ = read_findings(result)
    if changed is not None:
        try:
            with open(changed, "rb") as f:
                listed = {_norm(n.decode("utf-8", "surrogateescape")) for n in f.read().split(b"\0") if n}
        except OSError as e:
            raise PassError(f"could not read the changed-files list {q(changed)}: {type(e).__name__}")
        found = only_changed(found, listed)
    for x in found:
        print(json.dumps({k: x[k] for k in FIELDS}))
    bad = [s for s in ORDER if scanners[s]["state"] == "NOT RUN"]
    for s in bad:
        print(line(s, scanners[s]), file=sys.stderr)
    return 3 if bad else 0


def recheck(before, result, first=None):
    try:
        with open(before, encoding="utf-8") as f:
            text = f.read()
    except (OSError, ValueError) as e:
        raise PassError(f"could not read the earlier findings {q(before)}: {type(e).__name__}")
    old = []
    for l in text.split("\n"):
        if not l:
            continue
        try:
            x = json.loads(l)
        except ValueError:
            x = None
        if not isinstance(x, dict) or not isinstance(x.get("key"), str) or x.get("scanner") not in ORDER:
            raise PassError(f"{q(before)} is not a findings output: {q(l, 80)}")
        old.append((x["scanner"], x["key"], _norm(x.get("file", ""))))
    scanners, found, read = read_findings(result)
    was, was_found, _ = read_findings(first) if first else (None, None, None)
    now = {x["key"] for x in found}
    gone = True
    for s, k, f in old:
        why = read[s].get(f, NOT_LISTED if s == "trivy" else NOT_READ)  # GONE only when the re-scan read the file and no longer reports it
        if scanners[s]["state"] != "ran":  # a part that ran beside one that did not proves nothing about the rest
            print(f"NOT RE-CHECKED {json.dumps(k)} {q(scanners[s]['reason'])}")
        elif k in now:
            print("STILL " + json.dumps(k))
        elif why:
            print(f"NOT RE-CHECKED {json.dumps(k)} {q(why)}")
        else:
            print("GONE " + json.dumps(k))
        gone = gone and scanners[s]["state"] == "ran" and k not in now and not why
    keys, files = {k for _, k, _ in old}, {f for _, _, f in old}
    had = collections.Counter(x["key"] for x in was_found) if first else None  # with --first, NEW is a key held more times
    cnt = collections.Counter(x["key"] for x in found)
    new = dict.fromkeys(x["key"] for x in found
                        if (cnt[x["key"]] > had[x["key"]] if first else x["key"] not in keys and x["file"] in files))
    for k in new:  # a weakness traded in
        print("NEW " + json.dumps(k))
    incomplete = []  # the re-scan was not complete: one line per scanner, its first reason
    for s in ORDER:
        res, erred = scanners[s], [f for f in sorted(files) if s in ("semgrep", "bandit") and read[s].get(f)]
        if res["state"] == "NOT RUN":
            incomplete.append((s, res["reason"]))
        elif erred:
            incomplete.append((s, f"reported an error for {erred[0]}" + (f" and {len(erred) - 1} more" if len(erred) > 1 else "")))
        elif first and was[s]["state"] == "ran" and res["state"] != "ran":
            incomplete.append((s, f"ran in the first scan, but not in the re-scan: {res['state']} -- {res['reason']}"))
    for s, why in incomplete:
        print(f"INCOMPLETE {s} {q(why)}")
    return 0 if gone and not new and not incomplete else 1


class Stopped(Exception):
    """The script was told to stop (a kill or Ctrl-C)."""


def _stop(signum, frame):
    raise Stopped()


def _remove(name):
    try:
        subprocess.run(["docker", "rm", "-f", name], stdin=subprocess.DEVNULL, capture_output=True, timeout=60)
    except Exception:
        pass


def _run(argv, name, deadline):
    """Run one container; on timeout, a kill or Ctrl-C remove it. Returns (stdout, stderr, code)."""
    left = deadline - time.monotonic()
    if left <= 0:
        return b"", f"the pass's time budget ({BUDGET} seconds) ran out before it started\n".encode(), "budget"
    try:
        p = subprocess.run(["docker", "run", "--rm", "--name", name] + argv, stdin=subprocess.DEVNULL, capture_output=True,
                           timeout=min(TIMEOUT, left))
        return p.stdout, p.stderr, p.returncode
    except FileNotFoundError:
        return b"", b"docker: not found on this computer\n", 127
    except subprocess.TimeoutExpired:
        _remove(name)
        return b"", f"timed out after {int(min(TIMEOUT, left))} seconds; the container was removed\n".encode(), 124
    except (Stopped, KeyboardInterrupt):
        _remove(name)
        raise Stopped("the running container was removed")


def _write(run_dir, base, ext, data):
    with open(os.path.join(run_dir, f"{base}.{ext}"), "wb" if isinstance(data, bytes) else "w") as f:
        f.write(data)


def _bandit_report(out, code):
    """A batch's report if it gave one: exit 0 or 1 and Bandit's own JSON."""
    if code not in (0, 1):
        return None
    try:
        r = json.loads(out)
        return r if isinstance(r.get("errors"), list) and isinstance(r.get("results"), list) and "_totals" in r["metrics"] else None
    except Exception:
        return None


def _git_env(env):
    """ENV, changed in place for git, here and in after_save: it works where it is run (K6), on the real objects (K11)."""
    for name in GIT_VARS:
        env.pop(name, None)
    env["GIT_NO_REPLACE_OBJECTS"] = "1"
    return env


def _left_out(project, report, deadline):
    """The env files whose secret findings in Trivy's REPORT are no finding: a regular file named .env or .env.*,
    no link on its way, in the app's git project and no second one, ignored there, and held by neither that project nor one
    above it, staged or in any save. The projects are found by a plain look for .git, and git is told them, never asked: git's
    settings can change its answer. Any doubt (no git, an error, the time limit) keeps the findings."""
    names = sorted({x["Target"] for x in report.get("Results") or [] if x.get("Secrets") and isinstance(x.get("Target"), str)})
    has_git = lambda folder: os.path.lexists(os.path.join(folder, ".git"))
    ceilings = {os.path.realpath(c) for c in os.environ.get("GIT_CEILING_DIRECTORIES", "").split(os.pathsep) if os.path.isabs(c)}
    at, tops = project, []  # the app's git project, then each one above it
    while True:
        tops += [at] if has_git(at) else []
        up = os.path.dirname(at)
        if up == at or up in ceilings:
            break
        at = up
    if not tops:
        return []
    top = tops[0]
    # git prints nothing but its answer: a debug line in front of the list would hide its first name (0: the settings' form too)
    # no transport at all: an older git does not know GIT_NO_LAZY_FETCH, and would fetch with a program the repo names
    env = dict(_git_env({k: v for k, v in os.environ.items() if not k.startswith("GIT_TRACE")}), GIT_NO_LAZY_FETCH="1",
               GIT_ALLOW_PROTOCOL="none", GIT_TRACE2="0", GIT_TRACE2_EVENT="0", GIT_TRACE2_PERF="0")

    def ask(top, *args):
        """(git's exit code, its output) for the project TOP, or (None, "") when it gave no answer."""
        limit = min(GIT_LIMIT, deadline - time.monotonic())
        try:
            if limit > 0:
                p = _git(top, f"--git-dir={os.path.join(top, '.git')}", f"--work-tree={top}", "-c", "core.fsmonitor=false",
                         "-c", "safe.bareRepository=explicit", *args, check=False, env=env, timeout=limit)
                return p.returncode, os.fsdecode(p.stdout)
        except (OSError, subprocess.TimeoutExpired):
            pass
        return None, ""

    def ours(name):
        """NAME is such a file, in no second git project, and ignored."""
        path = os.path.join(project, name)
        at, base = path, os.path.basename(path)
        if not (base == ".env" or base.startswith(".env.")) or os.path.isabs(name):
            return False
        try:
            if os.path.realpath(path) != path or not os.path.isfile(path):  # a link on its way, or a ".."
                return False
            while at != top:  # each name spelled as the disk has it (git looks by its own spelling), and no second project
                at, part = os.path.split(at)
                if part not in os.listdir(at) or (at != top and has_git(at)):
                    return False
        except (OSError, ValueError):  # ValueError: a name no disk holds (a NUL)
            return False
        return ask(top, "check-ignore", "-q", "--", "./" + os.path.relpath(path, top))[0] == 0  # ./: git reads a leading ":" as a pattern

    # one spelling for both sides: git's may differ from the disk's in letter case or in how an accent is stored. Accents are
    # taken apart before the fold, or a capital and a small form of some Greek letters stay unequal
    one = lambda text: unicodedata.normalize("NFC", unicodedata.normalize("NFD", text).casefold())
    out = [name for name in names if ours(name)]
    staged = ["ls-files", "-z"]
    saved = ["-c", "log.showRoot=true", "-c", "log.diffMerges=separate", "-c", "log.showSignature=false",  # told, or a setting
             "log", "--all", "--format=", "--name-only", "--no-renames", "-z", "-m"]  # could hide a save, or run a program
    for folder in tops if out else []:
        for args in (staged, saved):
            code, listed = ask(folder, *args)
            if code != 0:
                return []
            held = set(one(listed).split("\0"))
            out = [name for name in out if one(os.path.relpath(os.path.join(project, name), folder)) not in held]
    return out


def scan(project):
    if not os.path.isdir(project):
        raise PassError(f"no such project folder: {q(project)}")
    project = os.path.realpath(project)
    run_dir = new_run(project)
    found = discover(project)
    linked_locks = [l for l in found["linked"] if os.path.basename(l) in LOCKS]
    linked_reqs = [l for l in found["linked"] if l not in linked_locks]
    for s, have in (("bandit", found["py"]), ("npm-audit", found["locks"] + linked_locks), ("pip-audit", found["reqs"] + linked_reqs)):
        if not have:
            _write(run_dir, s, "none", NOTHING[s] + "\n")
    pip_inputs = {}
    for n, req in enumerate(found["reqs"] + linked_reqs, 1):  # D-A: pip only ever sees the script's own copy
        copy = os.path.join(run_dir, f"pip-audit--{n}.req.txt")
        if req in linked_reqs:
            pip_inputs[req] = (copy, "it is a link, which this pass never follows"); continue
        try:
            with open(os.path.join(project, req), "rb") as f:
                text, why = sanitise(f.read(LIMIT + 1))
        except OSError:
            text, why = None, "the file could not be read" + WHY
        why = why or unmountable(copy)
        if text is not None and not why:
            _write(run_dir, f"pip-audit--{n}", "req.txt", text)
        pip_inputs[req] = (copy, why)
    token, deadline = secrets.token_hex(6), time.monotonic() + BUDGET
    cmds = commands(project, found, pip_inputs)
    batches = sum(1 for c in cmds if c[0] == "bandit")
    index, bandit, k = {}, [], 0
    for i, (s, label, argv, why) in enumerate(cmds, 1):
        base = s
        if label is not None:
            index[s] = index.get(s, 0) + 1
            base = f"{s}--{index[s]}"
            _write(run_dir, base, "label", json.dumps(label) + "\n")
        if why:
            _write(run_dir, base, "refused", why + "\n")
            continue
        if s == "bandit" and bandit is None:
            continue  # a batch already failed: Bandit is NOT RUN, the rest is not started
        try:
            out, err, code = _run(argv, f"make-it-sp-{token}-{i}", deadline)
        except Stopped:
            raise
        except Exception as e:  # one scanner's failure never erases another's
            out, err, code = b"", f"could not start: {type(e).__name__}: {e}\n".encode(), "?"
        if s == "bandit":
            k += 1
            report = _bandit_report(out, code)
            if report is None:  # never another batch's report in its place
                _write(run_dir, "bandit", "json", out); _write(run_dir, "bandit", "err", err); _write(run_dir, "bandit", "exit", f"{code}\n")
                _write(run_dir, "bandit", "refused", f"batch {k} of {batches}: {_stderr_reason(err.decode('utf-8', 'replace'), code)}\n")
                bandit = None
            else:
                bandit.append(report)
            continue
        _write(run_dir, base, "json", out); _write(run_dir, base, "err", err); _write(run_dir, base, "exit", f"{code}\n")
    if bandit:
        merged = {"errors": [], "metrics": {"_totals": {"loc": 0}}, "results": []}
        for r in bandit:
            merged["errors"] += r["errors"]; merged["results"] += r["results"]
            for key, v in r["metrics"].items():
                if key == "_totals":
                    merged["metrics"]["_totals"]["loc"] += v["loc"]
                else:
                    merged["metrics"][key] = v
        _write(run_dir, "bandit", "json", json.dumps(merged)); _write(run_dir, "bandit", "err", ""); _write(run_dir, "bandit", "exit", "0\n")
    res = collect(run_dir)
    with open(os.path.join(run_dir, "result.json"), "w") as f:
        json.dump({"project": project, "run_dir": run_dir, "scanners": res}, f, indent=1)
    left = []
    if res["trivy"]["state"] == "ran":
        left = _left_out(project, json.loads(_read(os.path.join(run_dir, "trivy.json"))), deadline)  # read as decide() did
    if left:
        _write(run_dir, "trivy", "left-out", json.dumps(left))
    for s in ORDER:
        print(line(s, res[s]) + (f", env files left out because git ignores them: {len(left)}" if s == "trivy" and left else ""))
    print(f"result: {q(os.path.join(run_dir, 'result.json'), 10_000)[1:-1]}")
    return 0


# ---- after-save: the check after a save, one verb at a time (references/auto-scan.md) ----

VERBS = ("start", "scan", "fix", "check", "reader", "bring-in", "say", "finish")
STANDIN = "MAKE_IT_AUTOSCAN_TEST_STANDIN_PASS"  # for the tests only: the path of a stand-in for the pass
HEADING = "## Security Improvements"
TODO_LINE = re.compile(r"^- (.*) -- (.+) \((\S+ \S+(?: \+ \S+ \S+)*)\) -- (needs a person|a fix was tried and not used(?:: '.+')?)$")
SETTINGS = {".semgrepignore", ".bandit", ".trivyignore", "trivy.yaml"}
SUPPRESS = re.compile(r"nosec|nosem|trivy:ignore|eslint-disable", re.I)  # nosem covers nosemgrep
MANIFESTS = ("package.json", "pyproject.toml", "Pipfile")
EXPORT = "-export-"  # K10: a fresh copy of a saved commit is the folder <side copy's name>-export-<random>/saved
PERSON = ("your unsaved changes touch the same files", "you're on a different branch now",  # bring-in's reasons that
          "your work moved on while I was checking")                                       # are the person's side
BROWSER_SKIP = ": not at a save (needs the app running)"
ODD = re.compile("[\\x00-\\x1f\\x7f\\x85\\u2028\\u2029]")


class Refused(Exception):
    """A verb out of order, with no run in flight, or asked for what the run does not allow: exit 2, nothing changed."""


def plain(text):
    """Project or tool text as it is, unless it could break a line: then quoted."""
    return q(text, 10_000) if ODD.search(str(text)) else str(text)


def _git(cwd, *args, check=True, env=None, timeout=None):  # timeout: outside the hold only (a held git is never killed)
    if not _held.depth:
        p = subprocess.run(["git", *args], cwd=cwd, stdin=subprocess.DEVNULL, capture_output=True, env=env, timeout=timeout)
    else:
        # K23.1, K24.1: inside the hold, git has no tie to the program: a session of its own (no stop sent to the
        # program's group reaches it), and its output in files with no name (made in the temporary folder and removed
        # at once), never pipes: if the program dies, git finishes alone, and nothing of its output is left
        with tempfile.TemporaryFile() as o, tempfile.TemporaryFile() as e:
            g = subprocess.Popen(["git", *args], cwd=cwd, stdin=subprocess.DEVNULL, stdout=o, stderr=e, env=env,
                                 start_new_session=True)
            _held.pid = g.pid
            try:
                rc = g.wait()
            finally:
                _held.pid = None
            o.seek(0)
            e.seek(0)
            p = subprocess.CompletedProcess(g.args, rc, o.read(), e.read())
    if check and p.returncode:
        raise PassError(f"git {args[0]} failed: {_why(p)}")
    return p


class _held:
    """K22.2 (a), K24.1: a stop (SIGTERM, Ctrl-C, SIGHUP) that comes while the block runs, git writing to the person's
    repo, waits: git is never killed part way. The block finishes, with its record, and the stop is then raised as
    Stopped. Blocks nest: only the outermost one takes the signals and raises. While one is open, git runs alone
    (K23.1, K24.1, _git); the first stop while it runs says why the program waits (K24.2)."""
    depth = 0
    pid = None  # the held git running now

    @staticmethod
    def _got(n, f):
        if _held.pid and not _held.said:
            _held.said = True
            try:  # K24.2; a terminal that closed has taken stderr with it
                print(f"waiting for git to finish changing your project (git pid {_held.pid}); stopping it part way "
                      "would leave your files half changed", file=sys.stderr, flush=True)
            except OSError:
                pass
        _held.got.append(n)

    def __enter__(self):
        if not _held.depth:
            _held.got, _held.said = [], False
            self.old = [(s, signal.signal(s, _held._got)) for s in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP)]
        _held.depth += 1

    def __exit__(self, kind, e, tb):
        _held.depth -= 1
        if _held.depth:
            return
        for s, h in self.old:
            signal.signal(s, h)
        if _held.got and kind is None:
            raise Stopped("it let git finish changing your project first, and recorded what it did")


def _out(cwd, *args):
    s = _git(cwd, *args).stdout.decode("utf-8", "surrogateescape")
    return s[:-1] if s.endswith("\n") else s


def _lock_words(path):
    """K23.5: a lock file in git's way, said plainly. It is never removed here: a git still running may own it."""
    return (f"git's lock file {plain(path)} is in the way: a git that was stopped may have left it, and a git still "
            "running may own it, so it is left as it is; once no git is running, it can be removed")


def _why(p):
    """Git's own reason: its fatal: or error: line, else its last line; K23.5: a lock file in its way, in plain words."""
    err = (p.stderr or b"").decode("utf-8", "replace")
    # git's "Unable to create '<path>'", read by the quoted full path (ponytail: a translation without the quotes is said raw)
    lock = re.search(r"'(/[^'\n]*\.lock)'", err)
    if lock:
        return _lock_words(lock.group(1))
    lines = [l.strip() for l in err.splitlines() if l.strip()]
    marked = [l for l in lines if l.startswith(("fatal:", "error:"))]
    return q((marked or lines)[0] if marked else lines[-1]) if lines else f"exit {p.returncode}"


def _rev(cwd, ref):
    p = _git(cwd, "rev-parse", "-q", "--verify", ref + "^{commit}", check=False)
    return p.stdout.decode().strip() if p.returncode == 0 else None


def _head(folder):
    return _rev(folder, "HEAD") if os.path.isdir(folder) else None


def _names(top, a, b, *only):
    p = _git(top, "diff", "--no-ext-diff", "--no-color", "--no-renames", "--no-relative", "--name-only", "-z", *only, a, b)
    return [_norm(n.decode("utf-8", "surrogateescape")) for n in p.stdout.split(b"\0") if n]


def _status(folder):
    """(XY, path) for every change `git status` shows in FOLDER, each untracked file by itself."""
    # K23.1: --no-optional-locks: it never writes the index (it would refresh it), so no stop can leave its lock
    out, f = [], _git(folder, "--no-optional-locks", "status", "--porcelain", "-z", "--untracked-files=all").stdout.split(b"\0")
    while f:
        e = f.pop(0).decode("utf-8", "surrogateescape")
        if len(e) > 3:
            out.append((e[:2], e[3:]))
            if set(e[:2]) & set("RC") and f:  # K1: a rename or copy, staged or not: its old path follows
                out.append((e[:2], f.pop(0).decode("utf-8", "surrogateescape")))
    return out


def _copy(top, save):
    """The side copy's path, always worked out from the top folder and the save, never read back (R2)."""
    return os.path.join(os.path.dirname(top), os.path.basename(top) + "-worktrees", "auto-fix-" + save[:12])


def _branch(save):
    return "auto-fix/" + save[:12]


def _branch_ref(top):
    """K19.3: the branch checked out in TOP as its full ref (refs/heads/<name>), or "" when none is. Never the short
    name: --short gives heads/<name> when a tag has the same name, and a check would then read another ref."""
    return _git(top, "symbolic-ref", "-q", "HEAD", check=False).stdout.decode("utf-8", "surrogateescape").strip()


def _workdir(common, save):
    return os.path.join(common, "make-it-autoscan", save[:12])


def _mark(top, save):
    """K14.2: the file in the side copy's own git folder that names the save it was made for (the program's, not git's)."""
    return os.path.join(_copy(top, save), ".git", "make-it-autoscan-copy")


def _inside(top, path):
    """R2, K22.3, K25.3: PATH leads into the person's own folder: a folder on its resolved path (links resolved; PATH
    need not exist yet) is that folder by identity (device and inode), however the path spells it (case, a firmlink)."""
    p = os.path.realpath(path)
    while True:
        try:
            if os.path.samefile(p, top):
                return True
        except OSError:  # not there (yet)
            pass
        if os.path.dirname(p) == p:
            return False
        p = os.path.dirname(p)


def _copy_problem(top, save):
    """R2: why the side copy of SAVE is not one this check may fetch from, borrow from or remove, or None. Its path is
    worked out, never read back; K14.2: it must hold this run's mark, read as a plain file (no git command runs in it)."""
    folder = _copy(top, save)
    if os.path.islink(folder) or _inside(top, folder):
        return "the side copy's path is a link or leads into your own folder"
    mark = _mark(top, save)
    try:
        if os.path.islink(os.path.dirname(mark)) or os.path.islink(mark):
            raise OSError
        with open(mark, encoding="ascii") as f:
            mine = f.read() == save + "\n"
    except (OSError, ValueError):
        mine = False
    if not mine:
        return "the side copy is missing or is not this check's copy"
    return None


def _fetch(top, save, src=None):
    """K14.4: the side copy's fix branch fetched into the person's own, by an ordinary fetch run in the person's repo (the
    only way anything comes back from the copy): forced, no tags, no submodules, received objects checked, no hook, git's
    words in English (a gone branch is told by them); then ls-remote, the one other read of the copy, must show the tip
    the person's branch now holds (K16.2). K26.8: SRC, the seal's own copy (no helper has had it, so it has no mark), is
    fetched from the same way. Returns None when it worked, else why not."""
    why = None if src else _copy_problem(top, save)
    if why:
        return why
    src, ref = src or _copy(top, save), "refs/heads/" + _branch(save)
    env = dict(os.environ, LC_ALL="C")
    with _held():  # K23.1: the fetch writes the person's refs and objects
        p = _git(top, "-c", "fetch.fsckObjects=true", "-c", "core.hooksPath=/dev/null", "fetch", "-q", "--no-tags",
                 "--no-recurse-submodules", "--no-write-fetch-head", src, f"+{ref}:{ref}", check=False, env=env)
    if p.returncode:
        return _why(p)
    # K16.2: a copy made shallow at its tip lets the fetch exit 0 without moving the branch: the copy's branch as
    # ls-remote reads it (the same way in, with the same settings) must be what the person's branch now holds
    p = _git(top, "-c", "core.hooksPath=/dev/null", "ls-remote", src, ref, check=False, env=env)
    theirs = [l.split("\t")[0] for l in p.stdout.decode("utf-8", "surrogateescape").split("\n") if l.endswith("\t" + ref)]
    if p.returncode or theirs != [_rev(top, ref)]:
        return "the fetched branch is not the side copy's"
    return None


def _keep(top, save):
    """K14.6: the last fetch, before a side copy is removed whole, so nothing the helper saved is lost. None when the copy
    may go (fetched, or not there), else why it is left, a gone branch in check's words (K15.5)."""
    why = _fetch(top, save) if os.path.lexists(_copy(top, save)) else None
    return f"the fix branch {_branch(save)} is gone" if why and "couldn't find remote ref" in why else why


def _free(top, branch):
    """R6: the first free name of auto-fix/<short>-not-used, -not-used-2, -not-used-3, ..."""
    name, n = branch + "-not-used", 1
    while _rev(top, "refs/heads/" + name):
        n += 1
        name = f"{branch}-not-used-{n}"
    return name


def _save_run(run_file, run):
    """Written whole or not at all: a temporary file beside it, then a rename. K26.6 (e): the file, then its folder (the
    rename), synced to the disk before it returns."""
    tmp = f"{run_file}.tmp-{os.getpid()}"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(run, f)
        f.flush()
        os.fsync(f.fileno())
    os.replace(tmp, run_file)
    d = os.open(os.path.dirname(run_file), os.O_RDONLY)
    try:
        os.fsync(d)
    finally:
        os.close(d)


def _read_run(run_file):
    """The run file, or None when it is not one this program wrote (a save that is not a full commit id)."""
    try:
        with open(run_file, encoding="utf-8") as f:
            run = json.load(f)
    except (OSError, ValueError):
        return None
    return run if isinstance(run, dict) and re.fullmatch(r"[0-9a-f]{40}|[0-9a-f]{64}", str(run.get("save"))) else None


def _load_run(top, run_file):
    if not os.path.lexists(run_file):
        raise Refused("no run is in flight: `after-save start` begins one")
    run = _read_run(run_file)
    if not run or _rev(top, run["save"]) != run["save"]:
        raise Refused("the run file cannot be read or names no commit here; the next `after-save start` cleans it up")
    return run


def _tip(top, run):
    tip = _rev(top, "refs/heads/" + _branch(run["save"]))
    if not tip:
        raise Refused(f"the fix branch {_branch(run['save'])} is gone")
    return tip


def _numbers(run, args, sent=None):
    """The item numbers asked for; one that is not allowed refuses the whole call."""
    out = []
    for a in args:
        if not re.fullmatch(r"[1-9][0-9]{0,5}", a) or int(a) > len(run["items"]):
            raise Refused(f"{q(a)} is not the number of a new item of this run")
        if sent is not None and int(a) not in sent:
            raise Refused(f"item {a} was not sent to be fixed")
        out.append(int(a))
    return sorted(set(out))


def _scanned(run):
    if not (run.get("scan") or {}).get("ran"):
        raise Refused("this comes after a scan that ran")


def _todo(top):
    try:
        with open(os.path.join(top, "TODO.md"), encoding="utf-8", errors="surrogateescape", newline="") as f:
            return f.read().split("\n")
    except FileNotFoundError:
        return None


def _section(lines):
    """(the heading's line, the end of its section) or None."""
    h = next((i for i, l in enumerate(lines) if l.rstrip() == HEADING), None)
    if h is None:
        return None
    return h, next((i for i in range(h + 1, len(lines)) if re.match(r"#{1,2}\s", lines[i])), len(lines))


def _todo_items(lines):
    """Each line under the heading in F9's form: (its text, its keys: (scanner, rule id, file) for each scanner it names;
    K28.6: a merged item's line names them all, `scanner id + scanner id`)."""
    sec = _section(lines or [])
    out = []
    for l in lines[sec[0] + 1:sec[1]] if sec else []:
        m = TODO_LINE.match(l.rstrip("\r"))
        keys = tuple((*p.split(" "), m.group(2)) for p in m.group(3).split(" + ")) if m else ()
        if keys and all(k[0] in ORDER for k in keys):
            out.append((l.rstrip("\r"), keys))
    return out


def _write_todo(top, add, cleared):
    """F9: the lines added under the heading (file and heading made only for a line to add), cleared lines removed. A
    line already there is not added again, so finish can be run again."""
    old = _todo(top)
    lines = list(old or [])
    if any(l.endswith("\r") for l in lines):  # the file's own line ending
        add = [a + "\r" for a in add]
    sec = _section(lines)
    if sec:
        h, e = sec
        body = [l for l in lines[h + 1:e] if l.rstrip("\r") not in cleared]
        have = {l.rstrip("\r") for l in body}
        last = max((i for i, l in enumerate(body) if l.strip()), default=-1)
        body[last + 1:last + 1] = [a for a in add if a.rstrip("\r") not in have]
        lines = lines[:h + 1] + body + lines[e:]
    elif add:
        lines = (lines[:-1] if lines and lines[-1] == "" else lines) + ([""] if lines else []) + [HEADING, ""] + add + [""]
    if lines != (old or []):
        with open(os.path.join(top, "TODO.md"), "w", encoding="utf-8", errors="surrogateescape", newline="") as f:
            f.write("\n".join(lines))


def _pass(top, run_file, run, folder):
    """The quick pass on FOLDER, a fresh copy of a saved commit (_export), never the side copy or the person's folder:
    (its result.json or None, why it did not run or None). The side copy must pass R2's checks first. Each result.json
    is recorded in the run, for finish to remove; K22.4: and, before the pass runs, the cache folder it makes its report
    folder in, so finish removes that report folder too when the pass is stopped before it names it."""
    why = _copy_problem(top, run["save"])
    if why:
        return None, why
    standin = os.environ.get(STANDIN)
    if standin:  # R9: the real scanners did not run, and that is said
        print(f"STAND-IN {standin}")
        run["standin"] = standin
    cmd = [standin, folder] if standin else [sys.executable, "-I", os.path.abspath(__file__), "scan", folder]
    _note_report(run_file, run, folder)
    # the look for a git project stops below the copy's parent folder, so nothing saved is left out
    env = dict(os.environ, GIT_CEILING_DIRECTORIES=os.path.dirname(folder))
    p = subprocess.run(cmd, stdin=subprocess.DEVNULL, capture_output=True, env=env)
    last = (p.stdout.decode("utf-8", "surrogateescape").splitlines() or [""])[-1]
    result = None
    if last.startswith("result: "):
        try:
            result = json.loads('"' + last[8:] + '"')  # the pass prints the path JSON-escaped
        except ValueError:
            result = last[8:]
        run["results"].append(result)
        run.setdefault("printed", []).append(report_home(folder))  # F5 judges what the pass named, as before
    if p.returncode:
        return result, f"the pass exited {p.returncode}: {_why(p)}"
    return result, None if result else "the pass printed no result"


def _note_report(run_file, run, folder):
    """K22.4: the cache folder the pass makes its report folder in for FOLDER, recorded in RUN and, on its own, in the run
    file on disk: a verb stopped part way records nothing else (a stopped check is not counted)."""
    home = report_home(folder)
    run.setdefault("reports", []).append(home)
    disk = _read_run(run_file)
    if disk:
        disk["reports"] = disk.get("reports", []) + [home]
        _save_run(run_file, disk)


def _remove_unnamed(run):
    """K22.4: each run-* folder, never a link, in a cache folder recorded for a pass of RUN that was stopped before it
    named its result (a result it named is F5's, _remove_reports), then that cache folder when it is empty. The recorded
    path must be a project folder directly in the cache, as report_home makes it. Each failure as (False, path, why)."""
    out, run = [], run or {}
    for h in sorted(set(run.get("reports", [])) - set(run.get("printed", []))):
        if (os.path.dirname(h) != BASE or not re.fullmatch(r"[0-9a-f]{16}", os.path.basename(h))
                or os.path.islink(h) or not os.path.isdir(h)):
            continue
        for n in sorted(os.listdir(h)):
            p = os.path.join(h, n)
            if n.startswith("run-") and os.path.isdir(p) and not os.path.islink(p):
                try:
                    shutil.rmtree(p)
                except OSError as e:
                    out.append((False, p, q(str(e))))
        try:
            os.rmdir(h)
        except OSError:
            pass
    return out


def _remove_reports(results):
    """Each report folder, only when its real path is a run folder directly under a project folder of the cache."""
    out, base = [], os.path.realpath(BASE)
    for r in results:
        d = os.path.dirname(r)
        real = os.path.realpath(d)
        if (not os.path.isabs(r) or ".." in r.split(os.sep) or os.path.islink(d)
                or os.path.dirname(os.path.dirname(real)) != base or not os.path.basename(real).startswith("run-")):
            out.append((False, d, "not a report folder in the check's own cache, so it was left"))
            continue
        try:
            if os.path.isdir(real):
                shutil.rmtree(real)
        except OSError as e:
            out.append((False, real, q(str(e))))
            continue
        try:
            os.rmdir(os.path.dirname(real))
        except OSError:
            pass
    return out


def _unused(top, save, run=None):
    """True when the fix branch holds a commit the person's branch does not have (it is kept, never deleted). K17.1:
    never when RUN's bring-in added the fix and the branch's tip is the tip it added, or an ancestor of it: nothing in it
    is new, wherever the person is now. K25.6: the person's branch is RUN's (K25.2); HEAD only for a run with none."""
    tip = _rev(top, "refs/heads/" + _branch(save))
    bring = (run or {}).get("bring_in") or {}
    if tip and bring.get("added") and not _git(top, "merge-base", "--is-ancestor", tip, bring["tip"], check=False).returncode:
        return False  # a commit is its own ancestor: the added tip itself holds nothing new
    if (run or {}).get("branch"):
        return bool(tip and tip != save and not _on_branch(top, run, tip))
    return bool(tip and tip != save and _git(top, "merge-base", "--is-ancestor", tip, "HEAD", check=False).returncode)


def _folders(copy):
    """COPY, then each folder in it, never a link, each given before os.walk goes into it (top down, one at a time), so
    a folder made readable when it is given can be walked (K16.3: a mode-000 folder)."""
    yield copy
    for d, dirs, _ in os.walk(copy):
        yield from (p for p in (os.path.join(d, n) for n in dirs) if not os.path.islink(p))


def _clean(top, common, save, results, left, kept=None, run=None):
    """Remove a run's fresh copies of saved files (K10), its side copy whole (K14.6; LEFT is what the last fetch, _keep,
    gave: None, or why the copy is left as it is), its fix branch (renamed KEPT, or the first free -not-used name, when it
    holds a commit the person's branch does not have, else `branch -d`; K17.1: `branch -D` when -d refused only because
    the person is on another branch than the one RUN's bring-in added the fix to), its report folders and working files.
    K22.5: a RUN whose start was stopped part way owns the copy at its path, which has no mark yet, unless that path is a
    link or leads into the person's folder. K22.4: the report folders of its passes stopped before they named them.
    Returns (each step as (done, path, what), the name the branch was kept under or None)."""
    ev, copy, branch = [], _copy(top, save), _branch(save)
    home, stem = os.path.dirname(copy), os.path.basename(copy) + EXPORT
    for n in sorted(os.listdir(home)) if os.path.isdir(home) and not os.path.islink(home) else []:  # R2's rules
        p = os.path.join(home, n)
        if n.startswith(stem) and os.path.isdir(p) and not os.path.islink(p):
            try:
                shutil.rmtree(p)
            except OSError as e:
                ev.append((False, p, q(str(e))))
    if os.path.lexists(copy):
        why = left or _copy_problem(top, save)  # R2 again, right before the removal
        if why and (run or {}).get("starting") and not (os.path.islink(copy) or _inside(top, copy)):
            why = None  # K22.5: half made by this run's own start
        if not why:
            try:
                shutil.rmtree(copy)
            except OSError:
                for d in _folders(copy):  # K15.5, K16.3: a folder the helper locked is opened, then once more
                    try:
                        os.chmod(d, 0o700)
                    except OSError:
                        pass
                try:
                    shutil.rmtree(copy)
                except OSError as e:
                    why = q(str(e))
        if why:
            ev.append((False, copy, why))
        else:
            ev.append((True, copy, "the side copy, removed"))
            try:
                os.rmdir(os.path.dirname(copy))
            except OSError:
                pass
    with _held():  # K23.1: the fix branch kept, renamed or deleted in the person's repo
        tip = _rev(top, "refs/heads/" + branch)
        if _unused(top, save, run):
            kept = kept or _free(top, branch)
            p = _git(top, "branch", "-m", branch, kept, check=False)
            ev.append((False, branch, _why(p)) if p.returncode else (True, branch, f"renamed {kept}: it holds a fix that was not used"))
        elif tip:
            p = _git(top, "branch", "-d", branch, check=False)
            if p.returncode and ((run or {}).get("bring_in") or {}).get("added") and not _git(
                    top, "merge-base", "--is-ancestor", tip, run["branch"], check=False).returncode:  # K19.3: its full ref
                p = _git(top, "branch", "-D", branch, check=False)  # K17.1: the branch the fix was added to holds its tip
            ev.append((False, branch, _why(p)) if p.returncode else (True, branch, "deleted"))
    ev += _remove_reports(results) + _remove_unnamed(run)
    work = _workdir(common, save)
    try:
        if os.path.lexists(work):
            shutil.rmtree(work)
        os.rmdir(os.path.dirname(work))
    except OSError as e:
        if os.path.lexists(work):
            ev.append((False, work, q(str(e))))
    return ev, kept


def _export(top, save, commit):
    """K10: COMMIT's files exactly as saved, in a new folder beside the side copy: (its path, None) or (None, why not).
    The entries from ls-tree, the bytes from cat-file --batch: no checkout, filter, line-ending or attribute rule, each of
    which reads settings the helper can write. The folder is made as a checkout makes one (the scanners' containers do
    not all run as this user) inside a private one (mode 0700). Each write is checked first to stay in it, never through
    a link; a link is made as a link, after every file, never followed; a submodule is skipped; .git is never written.
    K12: every object read (the commit, each tree, each file) is hashed as git names it and must match its id:
    cat-file returns whatever bytes are kept under an id, unchecked, and the helper can write the person's store too."""
    home = os.path.dirname(_copy(top, save))
    if os.path.islink(home):
        return None, "the side copy's folder is a link"
    try:
        folder = os.path.join(tempfile.mkdtemp(prefix=os.path.basename(_copy(top, save)) + EXPORT, dir=home), "saved")
        os.mkdir(folder)
    except OSError as e:
        return None, f"no folder could be made for it ({e.strerror})"
    p = _git(top, "ls-tree", "-r", "-t", "-z", "--full-tree", commit, check=False)
    if p.returncode:
        return None, f"git could not list its files: {_why(p)}"
    algo = _git(top, "rev-parse", "--show-object-format", check=False).stdout.decode("ascii", "replace").strip()
    if algo not in ("sha1", "sha256"):
        return None, "git did not say how it names what it keeps"
    # (order, kind, what cat-file is asked for, the file to write or None, name): the commit and its folders first, read
    # only to be checked; then every file, then the links
    want = [(0, b"commit", commit.encode(), None, "the commit"), (0, b"tree", commit.encode() + b"^{tree}", None, "its top folder")]
    for e in filter(None, p.stdout.split(b"\0")):
        meta, path = e.split(b"\t", 1)
        mode, kind, oid = meta.split()
        name, parts = plain(os.fsdecode(path)), path.split(b"/")
        if kind == b"tree":
            want.append((0, kind, oid, None, name))
            continue
        if kind != b"blob":
            continue  # a submodule
        if {b"", b".", b".."} & set(parts):
            return None, f"{name} would leave the folder"
        if b".git" in {x.lower() for x in parts}:  # its own repo, which the tests' runner would then read
            return None, f"{name} is a name git keeps for itself"
        want.append((2 if mode == b"120000" else 1, kind, oid, (int(mode, 8), path), name))
    want.sort(key=lambda w: w[0])
    # ponytail: every saved file is held in memory at once; read cat-file's answer as a stream if a project outgrows that.
    # ponytail: a file kept in Git LFS is exported as its pointer, so a test that needs its content fails and the fix is
    # listed, not added; add a smudge step if that ever bites.
    b = subprocess.run(["git", "cat-file", "--batch"], cwd=top, input=b"".join(w[2] + b"\n" for w in want), capture_output=True)
    if b.returncode:
        return None, f"git could not read its files: {_why(b)}"
    root, out, at = os.fsencode(os.path.realpath(folder)), b.stdout, 0
    for order, kind, _, file, name in want:
        nl = out.find(b"\n", at)
        head = out[at:nl].split() if nl >= 0 else []
        if len(head) != 3 or head[1] != kind or not head[2].isdigit():
            return None, f"git could not read {name}"
        data, at = out[nl + 1:nl + 1 + int(head[2])], nl + 2 + int(head[2])
        if hashlib.new(algo, kind + b" %d\0" % len(data) + data).hexdigest() != head[0].decode():
            return None, "a file in git's store does not match its name (the store was changed)"
        if not file:
            continue
        (mode, path), link = file, order == 2
        full = os.path.join(os.fsencode(folder), path)
        try:
            if os.path.realpath(os.path.dirname(full)) != os.path.normpath(os.path.join(root, os.path.dirname(path))):
                return None, f"{name} would leave the folder"  # a link made earlier is in its path
            os.makedirs(os.path.dirname(full), exist_ok=True)
            if link:
                os.symlink(data, full)
            else:
                fd = os.open(full, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o755 if mode & 0o111 else 0o644)
                with os.fdopen(fd, "wb") as f:
                    f.write(data)
        except Exception as e:  # K19.2: any error is the export failing, not only OSError (a link's target with a NUL byte)
            if isinstance(e, Stopped):
                raise
            return None, f"{name} could not be written (" + (
                e.strerror if isinstance(e, OSError) and e.strerror else "this disk can't hold it as it is saved") + ")"
    # K19.1: each saved name, part by part, must be in its parent folder's listing exactly as saved: a disk that ignores
    # case writes lib/y.py into a Lib/ already there, and the scanners would then name Lib/y.py, which no changed file is
    listed = {}
    try:
        for _, _, _, file, name in want:
            at = os.fsencode(folder)
            for part in file[1].split(b"/") if file else []:
                if at not in listed:
                    listed[at] = set(os.listdir(at))
                if part not in listed[at]:
                    return None, (f"{name}: this name doesn't land on this disk exactly as it was saved (two saved names "
                                  "that differ only in upper and lower case, or a disk that stores accents another way), so "
                                  "the check can't run here")
                at = os.path.join(at, part)
    except OSError as e:
        return None, f"its files could not be listed ({e.strerror or type(e).__name__})"
    return folder, None


def _borrow(top, save, folder):
    """K10, before the tests: each .venv and node_modules folder the helper's install step made in the side copy (not one
    inside another such folder, never through a link) is linked into FOLDER at the same path, where the saved files leave
    that path free. Then FOLDER gets its own new, empty repo for the runner's record; nothing is committed in it.
    Returns why that failed, or None."""
    root, copy = os.path.realpath(folder), _copy(top, save)
    try:
        for d, dirs, _ in os.walk(copy) if not _copy_problem(top, save) else []:  # R2: never the person's folder
            rel = os.path.relpath(d, copy)
            for n in dirs:
                src, dst = os.path.join(d, n), os.path.join(folder, rel, n)
                if (n in (".venv", "node_modules") and not os.path.islink(src) and not os.path.lexists(dst)
                        and os.path.isdir(os.path.dirname(dst))
                        and os.path.realpath(os.path.dirname(dst)) == os.path.normpath(os.path.join(root, rel))):
                    os.symlink(src, dst)
            dirs[:] = [n for n in dirs if n not in (".git", ".venv", "node_modules") and not os.path.islink(os.path.join(d, n))]
    except OSError as e:
        return f"the installed packages could not be linked in ({e.strerror or type(e).__name__})"
    p = _git(folder, "init", "-q", check=False)
    return f"its own record could not be made: {_why(p)}" if p.returncode else None


def _runner():
    return [sys.executable, "-I", os.path.join(os.path.dirname(os.path.abspath(__file__)), "fix-it-results.py")]


def _lock(common):
    """The repo's lock, held until this process ends, so two starts in one repo never run at once (K22.5: nor a finish
    that removes a half-made copy while a start still makes it)."""
    import fcntl  # ponytail: held until this process ends
    try:
        fcntl.flock(os.open(common, os.O_RDONLY), fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        raise Refused("another `after-save start` is running in this repo")


def _windows():
    """K26.6 (d): with no fcntl (Windows) there is no lock, so start says the check doesn't run there (3); else None."""
    try:
        import fcntl  # noqa: F401
    except ImportError:
        print("NOT RUN this check doesn't run on Windows yet")
        return 3
    return None


def _nested(top):
    """K26.4: an app in a folder inside a bigger repo (its .make-it/app-context.json at or above this folder, below the
    repo's top, which has none) is told the check doesn't cover that layout yet (3), never skipped in silence; else
    None. The top is found by identity, as _inside finds it."""
    here = os.getcwd()
    while not os.path.samefile(here, top) and os.path.dirname(here) != here:
        if os.path.isfile(os.path.join(here, ".make-it", "app-context.json")):
            print("NOT RUN this app sits in a folder inside a bigger repo, and the check after a save doesn't cover "
                  "that layout yet")
            return 3
        here = os.path.dirname(here)
    return None


def _settings(top, commit):
    """What a copy's settings get from the person's repo, as (key, value) pairs, for a copy of COMMIT. K15.2: their name
    and email as git resolves them there (`git config`, never `git var`, which makes one up); where none is set (`git
    config --get` exits non-zero), nothing. K16.3: one set empty is written as set, so the copy's git refuses it as the
    person's does. K19.4: the author and committer settings too, so a commit there lands under the same author and
    committer as the person's own. K26.3: their hooks folder as git resolves it for their repo, so a commit there runs
    the hooks their own save would: core.hooksPath as set, kept relative when that folder is part of COMMIT (the copy
    holds it at the same path), else their own folder, absolute (their repo's hooks folder when none is set)."""
    who = [(k, p.stdout.decode("utf-8", "surrogateescape").rstrip("\n"))
           for k in ("user.name", "user.email", "author.name", "author.email", "committer.name", "committer.email")
           for p in [_git(top, "config", "--get", k, check=False)] if p.returncode == 0]
    p = _git(top, "config", "--type=path", "--get", "core.hooksPath", check=False)
    hooks = p.stdout.decode("utf-8", "surrogateescape").rstrip("\n") if p.returncode == 0 else _out(
        top, "rev-parse", "--git-path", "hooks")
    if os.path.isabs(hooks) or _git(top, "cat-file", "-e", f"{commit}:{os.path.normpath(hooks)}",
                                    check=False).returncode:
        hooks = os.path.join(top, hooks)  # one already absolute stays as it is
    return who + [("core.hooksPath", hooks)]


def as_start(top, run_file, common, args):
    if args:
        raise Refused("start takes no arguments")
    if not os.path.isfile(os.path.join(top, ".make-it", "app-context.json")):
        rc = _nested(top)
        if rc:
            return rc
        print("NOT A MAKE-IT PROJECT")
        return 0
    rc = _windows()
    if rc:
        return rc
    _lock(common)
    save = _rev(top, "HEAD")
    if not save:
        raise Refused("nothing is saved yet")
    copy, branch = _copy(top, save), _branch(save)
    worktrees = os.path.join(common, "worktrees")
    for f in [os.path.join(common, "make-it-autoscan-run")] + [os.path.join(worktrees, n, "make-it-autoscan-run")
                                                              for n in (os.listdir(worktrees) if os.path.isdir(worktrees) else [])]:
        # ponytail: R13, a plain age check (every verb rewrites the run file); a session that crashed blocks checks here
        # for up to 30 minutes, and a run that goes 30 minutes with no verb can be taken over by a second session.
        # An older run file, or one dated more than 30 minutes in the future (F7, F8: a shared disk's clock can run a
        # little ahead), is a leftover here and blocks nothing in another worktree. K22.5: so is the record of a start
        # that never finished: a start still running would hold the lock taken above.
        if os.path.lexists(f) and abs(time.time() - os.lstat(f).st_mtime) < 30 * 60 and not (_read_run(f) or {}).get("starting"):
            raise Refused("a security check is already running in this project")
    left, cleaned = [], set()
    if os.path.lexists(run_file):  # a stopped session's run
        old = _read_run(run_file)
        if old:
            left += [(False, n, what) for n, what in _put_back(top, run_file, old) or []]  # K23.3: a half-made merge first
            if (old.get("bring_in") or {}).get("added"):  # K26.6 (c): its fix was added before the session stopped
                to = old.get("branch") or ""
                to = to[len("refs/heads/"):] if to.startswith("refs/heads/") else to or "the commit you were on"
                print(f"ADDED EARLIER {old['bring_in']['tip']} to {plain(to)}: an earlier check added its fix to your "
                      "work, then stopped before it finished")
            left += _clean(top, common, old["save"], old.get("results", []), _keep(top, old["save"]), run=old)[0]
            cleaned.add(old["save"][:12])
        os.remove(run_file)
        left.append((True, run_file, "the run file of a run that did not finish, removed"))
    if save[:12] not in cleaned and _rev(top, "refs/heads/" + branch):  # a fix branch for this save no run file names
        left += _clean(top, common, save, [], _keep(top, save))[0]
    for done, path, what in left:
        print(f"LEFTOVER {plain(path)}: {what}" if done else f"LEFT {plain(path)}: {what}")
    marker = _git(top, "config", "--local", "--get", "make-it.autoscan", check=False).stdout.decode().strip()
    if marker == save:
        print("NOTHING NEW")
        return 0
    base = None
    if marker:  # from where the marker and the save meet, else the save's parent; K26.1: with none, every file saved
        p = _git(top, "merge-base", marker, save, check=False)
        base = (p.stdout.decode().strip() if p.returncode == 0 else None) or _rev(top, save + "~1")
    base = base or _out(top, "hash-object", "-t", "tree", os.devnull)
    changed = _names(top, base, save)
    # K27.3, K28.1: with no marker, the files the person's own work changed (a root save: all of them)
    own = None if marker else _names(top, _default_base(top, save) or _rev(top, save + "~1") or base, save)
    if not changed:
        print("NOTHING NEW")
        return 0
    if _inside(top, copy):  # K22.3: R2's path test, before anything is made or cloned
        print("NOT RUN the folder beside your project where the check makes its copy leads back into your project, "
              "so nothing was copied")
        return 3
    if os.path.lexists(copy):
        stuck = [what for done, path, what in left if not done and path == copy]
        raise Refused(f"the side copy's folder {q(copy)} is already there" + (f" and could not be removed: {stuck[0]}" if stuck else ""))
    parent_was, branch_was = os.path.lexists(os.path.dirname(copy)), _rev(top, "refs/heads/" + branch)
    head = _branch_ref(top)
    # K22.5: the copy's path (worked out from the save) recorded as this run's before anything is made, so a start stopped
    # part way leaves a run the next start or finish cleans up, the half-made copy with it
    _save_run(run_file, {"save": save, "branch": head, "changed": changed, "results": [], "checks": 0, "starting": True})
    # K14.1: the copy is a repo of its own, never a linked worktree: the branch is made here, then cloned with git's own
    # transport (--no-local: its own objects, no alternates, no hard links) and left with no remote; its config and refs
    # are its own. Every git command in it runs before the fix helper has it. What is written into its settings is the
    # person's identity and hooks folder (_settings: K15.2, K16.3, K19.4, K26.3).
    steps = [(top, "branch", branch, save),
             (top, "clone", "-q", "--no-local", "--no-tags", "--single-branch", "-o", "origin", "-b", branch, top, copy),
             (copy, "remote", "remove", "origin")] + [(copy, "config", k, v) for k, v in _settings(top, save)]
    why = None
    for cwd, *args in steps:
        with _held() if args[0] == "branch" else contextlib.nullcontext():  # K23.1: start's branch, in the person's repo
            p = _git(cwd, *args, check=False)
        if p.returncode:
            why = _why(p)
            break
    if not why and _head(copy) != save:
        why = "it is not at the save"
    if not why:
        try:
            with open(_mark(top, save), "x", encoding="ascii") as f:  # K14.2: this check's copy
                f.write(save + "\n")
        except OSError as e:
            why = f"its mark could not be written ({e.strerror or type(e).__name__})"
    if why:  # R7: remove what this call made, and only that
        if os.path.lexists(copy) and not os.path.islink(copy):
            shutil.rmtree(copy, ignore_errors=True)
        if not branch_was and _rev(top, "refs/heads/" + branch):
            with _held():  # K23.1
                _git(top, "branch", "-d", branch, check=False)
        if not parent_was:
            try:
                os.rmdir(os.path.dirname(copy))
            except OSError:
                pass
        if os.path.lexists(run_file):
            os.remove(run_file)
        raise Refused(f"could not make the side copy: {why}")
    os.makedirs(_workdir(common, save), 0o700, exist_ok=True)
    _save_run(run_file, {"save": save, "branch": head, "changed": changed, "own": own, "results": [], "checks": 0})
    print(f"RUN {save}")
    print(f"COPY {plain(copy)}")
    print(f"CHANGED {len(changed)}")
    return 0


def as_scan(top, run_file, common, run, args):
    if args:
        raise Refused("scan takes no arguments")
    if "scan" in run:
        raise Refused("the scan has already run in this run")
    listed = set(run["changed"])
    folder, why = _export(top, run["save"], run["save"])  # K10: the save as saved, never the side copy
    result, why = (None, f"the save could not be copied out to scan it: {why}") if why else _pass(top, run_file, run, folder)
    if not why:
        try:
            scanners, found, read = read_findings(result)
            bad = [line(s, scanners[s]) for s in ORDER if scanners[s]["state"] == "NOT RUN"]
            bad += [f"{s} could not read {plain(f)}" for s in ("semgrep", "bandit") for f in sorted(listed)
                    if read[s].get(f) not in (None, PARTLY)]  # R8; K27.1: a partial parse is read enough to scan
            why = "; ".join(bad) or None
        except Stopped:
            raise
        except Exception as e:  # findings could not do its job: never "clean"
            why = f"the findings could not be read: {q(str(e))}"
    if why:
        run["scan"] = {"ran": False, "reason": why}
        _save_run(run_file, run)
        print(f"NOT RUN {why}")
        return 3
    reported = {(x["scanner"], x["id"], x["file"]) for x in found}
    todo = _todo_items(_todo(top))
    known = {k for _, ks in todo for k in ks}
    own = run.get("own")  # K27.3: with no marker, the person's own files; a problem in none of them was already there
    units = {}
    for x in only_changed(found, listed):  # K29.1, K30.5: grouped first; K29.2: then KNOWN and EXISTING, by group
        units.setdefault(_unit(x), []).append(x)
    items, there = [], []
    for xs in _join(units):  # in ORDER: xs[0] is semgrep's finding when semgrep is in the group (K29.9: its title)
        if {(x["scanner"], x["id"], x["file"]) for x in xs} & known:  # any of its keys on a to-do line (K28.6, K29.2)
            continue
        if own is not None and all(x["from"].isdisjoint(own) for x in xs):
            there.append(xs)
            continue
        pairs = list(dict.fromkeys((x["scanner"], x["id"]) for x in xs))
        items.append({"scanner": pairs[0][0], "id": pairs[0][1], "file": xs[0]["file"], "title": _first(_readable(xs[0])),
                      "severity": xs[0]["severity"], "lines": [x["line"] for x in xs],
                      "packages": sorted({p for x in xs for p in json.loads(x["key"])[3:]}),
                      "findings": [{f: x[f] for f in FIELDS} for x in xs], "with": [list(p) for p in pairs[1:]],
                      "fixed": _highest([x["fixed"] for x in xs])})
    for it in items:
        it["count"] = max(collections.Counter((f["scanner"], f["id"]) for f in it["findings"]).values())  # K28.6
        it["secret"] = any((s == "trivy" and not it["packages"]) or (s == "bandit" and i in ("B105", "B106", "B107"))
                           or _secret_rule(i) for s, i in [(it["scanner"], it["id"])] + [tuple(w) for w in it["with"]])
    # K27.2, K27.5: a key no longer reported is gone when its file is not in the save, or when the scanner that reported
    # it read the file in full (as recheck's GONE asks; else K26.6 (a): it stays, a partial parse too). Trivy reports a
    # file only while it holds a secret, so a secret line's file was read when Trivy ran over the save with no error
    # (K28.2 b: its exit 0, too); a secret line is one whose id is a Trivy secret rule's, lower case (K28.2 a); any other
    # is an advisory's, read only when Trivy's report lists its lock file as a package target (K28.2 c, _files)
    saved = set(_names(top, _out(top, "hash-object", "-t", "tree", os.devnull), run["save"]))
    scanners["trivy"]["exit"] = (_read(os.path.join(os.path.dirname(os.path.abspath(result)), "trivy.exit")) or "").strip()
    gone = {k for _, ks in todo for k in ks
            if k not in reported and (k[2] not in saved
                                      or (k[0] == "trivy" and (scanners["trivy"]["state"], scanners["trivy"]["exit"]) == ("ran", "0")
                                          and re.fullmatch("[a-z][a-z0-9-]*", k[1]))
                                      or read.get(k[0], {}).get(k[2], NOT_READ) is None)}
    # K27.3: each problem already there written by the program: the first line of the scanner's own title, cut to 120
    # characters (K28.2 d; never a secret's value: Trivy's is its rule's), its lines, the file, every key (K29.2)
    at = lambda lines: ", line " + ", ".join(map(str, sorted(lines - {0}))) if lines - {0} else ""
    run.update(scan={"ran": True}, first=result, items=items, known=sum(1 for _, ks in todo if set(ks) & reported),
               cleared=[l for l, ks in todo if set(ks) <= gone],  # K28.6: a merged item's line, once every key is gone
               existing=[f"- {plain(_first(_readable(xs[0])))}{at({x['line'] for x in xs})} -- {plain(xs[0]['file'])} ("
                         + " + ".join(f"{s} {plain(i)}" for s, i in dict.fromkeys((x["scanner"], x["id"]) for x in xs))
                         + ") -- needs a person" for xs in there])
    _save_run(run_file, run)
    print(f"NEW {len(items)}")
    for n, it in enumerate(items, 1):
        print(f"{n}. {it['scanner']} {plain(it['id'])}" + "".join(f" + {s} {plain(i)}" for s, i in it["with"])
              + f" {plain(it['file'])} x{it['count']} -- {plain(it['title'])}"
              + (f" -- fixed in {plain(it['fixed'])}" if it["fixed"] else ""))  # K29.6 (b)
    print(f"KNOWN {run['known']}")
    print(f"CLEARED {len(run['cleared'])}")
    if own is not None:
        print(f"EXISTING {len(there)}")
    return 0


def as_fix(top, run_file, common, run, args):
    _scanned(run)
    if "sent" in run or run.get("bring_in"):
        raise Refused("fix runs once in a run, before bring-in, and it has run")
    if not args:
        raise Refused("fix takes the numbers of the items to send")
    ks = _numbers(run, args)
    secret = [k for k in ks if run["items"][k - 1]["secret"]]
    if secret:
        raise Refused(f"item {secret[0]} is a secret: a hardcoded secret is never moved by the automatic run")
    copy = _copy(top, run["save"])
    listing = os.path.join(_workdir(common, run["save"]), "fix-list.jsonl")
    with open(listing, "w", encoding="utf-8") as f:
        f.writelines(json.dumps(dict(run["items"][k - 1], number=k)) + "\n" for k in ks)
    p = subprocess.run(_runner() + ["check", "tests", "--no-app", "--list"], cwd=copy, stdin=subprocess.DEVNULL, capture_output=True)
    tests = [l for l in p.stdout.decode("utf-8", "replace").splitlines() if l.startswith("TESTS ")] or [
        f"TESTS could not be listed: {_why(p)}"]
    run["sent"] = ks
    run["browser"] = [l[6:-len(BROWSER_SKIP)] for l in tests if l.endswith(BROWSER_SKIP)]
    _save_run(run_file, run)
    print(f"FIX {len(ks)}")
    print(f"COPY {plain(copy)}")
    print(f"BRANCH {_branch(run['save'])}")
    print(f"LIST {plain(listing)}")
    for l in tests:
        print(l)
    return 0


def _added(patch):
    """The lines a patch adds (hunk lines starting +, never a file header)."""
    hunk = False
    for l in patch.decode("utf-8", "surrogateescape").split("\n"):
        if l.startswith("diff --git "):
            hunk = False
        elif l.startswith("@@"):
            hunk = True
        elif hunk and l.startswith("+"):
            yield l


def _key_text(key):
    return " ".join(plain(x) for x in json.loads(key)[:3])


def _rescan(top, run_file, run, ks, work, folder):
    """Guard 4: the pass on FOLDER, the fresh copy of the tip (K10), then this file's recheck of the fixed items against
    it, the first scan as --first."""
    result, why = _pass(top, run_file, run, folder)
    if why:
        return [f"the re-scan could not run: {why}"]
    before = os.path.join(work, f"fixed-{run['checks']}.jsonl")
    with open(before, "w", encoding="utf-8") as f:
        f.writelines(json.dumps(row) + "\n" for k in ks for row in run["items"][k - 1]["findings"])
    p = subprocess.run([sys.executable, "-I", os.path.abspath(__file__), "recheck", before, result, "--first", run["first"]],
                       stdin=subprocess.DEVNULL, capture_output=True)
    if p.returncode not in (0, 1):
        return [f"the re-scan could not be compared: {_why(p)}"]
    still, new, unsure = [], [], []
    for l in p.stdout.decode("utf-8", "surrogateescape").splitlines():
        word, _, rest = l.partition(" ")
        if word == "STILL":
            still.append(_key_text(json.loads(rest)))
        elif word == "NEW":
            new.append(_key_text(json.loads(rest)))
        elif word in ("NOT", "INCOMPLETE"):
            unsure.append(rest)
    out = ["a fixed item is still reported: " + ", ".join(still)] if still else []
    out += ["something new is reported: " + ", ".join(new)] if new else []
    if unsure or (p.returncode and not out):
        out.append("the re-scan could not confirm every fix: " + "; ".join(unsure or ["recheck did not pass"]))
    return out


def _tests(run, folder):
    """Guard 5: the project's tests in FOLDER, the fresh copy of the tip (K10), never the side copy, by /fix-it's own
    runner, without the suites that need the app (R12). A suite that failed or did not run is named; NOT RUN is not a
    pass, and no suite at all is `no test ran`."""
    p = subprocess.run(_runner() + ["start", run["first"]], cwd=folder, stdin=subprocess.DEVNULL, capture_output=True)
    if p.returncode:
        return [f"the project's tests did not run: {_why(p)}"]
    p = subprocess.run(_runner() + ["check", "tests", "--no-app"], cwd=folder, stdin=subprocess.DEVNULL, capture_output=True)
    if p.returncode == 0:
        return []
    out = []
    for l in p.stdout.decode("utf-8", "replace").splitlines():
        m = re.match(r"CHECK tests \| (.*?) \| (.*) \| (FAILED|NOT RUN) \| (.*)$", l)
        if not m or m.group(4) == "needs the app running":
            continue
        folder = "." if m.group(1) == "(project folder)" else m.group(1).rstrip("/")
        if folder == "-":
            out.append("the project's tests did not run: no test ran")
        else:
            out.append(f"the project's tests {'failed' if m.group(3) == 'FAILED' else 'did not run'} in {plain(folder)} "
                       f"({plain(m.group(2))}): {q(m.group(4))}")
    return out or [f"the project's tests did not run: no test ran ({_why(p)})"]


def _default_base(top, save):
    """K28.1: where the save's branch left the default branch (the branch refs/remotes/origin/HEAD points to, else a
    local main, else a local master): their merge-base. None (the run then takes the save's parent) when there is no
    default branch, the save is on it, or they share no history."""
    p = _git(top, "rev-parse", "-q", "--verify", "--symbolic-full-name", "refs/remotes/origin/HEAD", check=False)
    default = next((r for r in (p.stdout.decode("utf-8", "surrogateescape").strip(), "refs/heads/main", "refs/heads/master")
                    if r and _rev(top, r)), None)
    p = _git(top, "merge-base", default, save, check=False) if default else None
    base = p.stdout.decode().strip() if p and p.returncode == 0 else None
    return base if base != save else None


def _own_copy(top, save, folder):
    """K26.8: a copy of the program's own, that no helper has had: the fix branch cloned from the person's repo into
    FOLDER, in the run's work folder (removed with it), with git's own transport as start clones (K14.1). Its folder."""
    shutil.rmtree(folder, ignore_errors=True)  # a stopped check's
    _git(top, "clone", "-q", "--no-local", "--no-tags", "--single-branch", "-b", _branch(save), top, folder)
    return folder


def _seal(top, run, tip, work):
    """K26.2, K26.8: in a sealed project (.make-it/sealed-files.txt at TIP), the seal renewed over the fix by the
    program once every guard has passed, as /resume-it renews it (watermark.py seal, beside this program); never the
    helper's to do, and never in its copy (K14.3). It is done in a copy of the program's own at the fetched TIP
    (_own_copy), with the person's identity and hooks in its settings (_settings), committed there as one commit holding
    only the seal's files, after the helper's fix, and fetched back as the fix is (_fetch, K14.4's checks), and anything
    else coming back with it is not used (K27.4 a); then that copy is removed. The person's folder and index are never
    touched. With no seal, nothing about it changes. Returns (why it could not be renewed, or None; the fix branch's
    tip)."""
    folder = os.path.join(work, "seal")
    if not _git(top, "cat-file", "-e", f"{tip}:.make-it/sealed-files.txt", check=False).returncode:
        try:
            mine = _own_copy(top, run["save"], folder)
            if _head(mine) != tip:
                raise PassError("its copy is not at the fix")
            # K28.4: renewed only when the seal held at the person's save (verify printed no FAIL line: its exit 0, or
            # 3 for a security review), checked in this copy before the fix; else the fix goes in unsealed
            sealer = os.path.join(os.path.dirname(os.path.abspath(__file__)), "watermark.py")
            _git(mine, "-c", "core.hooksPath=/dev/null", "checkout", "-q", "--detach", run["save"])
            p = subprocess.run([sys.executable, "-I", sealer, "verify", "--app", mine], cwd=mine,
                               stdin=subprocess.DEVNULL, capture_output=True)
            if p.returncode not in (0, 3):
                return None, tip
            _git(mine, "-c", "core.hooksPath=/dev/null", "checkout", "-q", _branch(run["save"]))
            for k, v in _settings(top, tip):
                _git(mine, "config", k, v)
            p = subprocess.run([sys.executable, "-I", sealer, "seal", "--skill", "auto-scan", "--app", mine], cwd=mine,
                               stdin=subprocess.DEVNULL, capture_output=True)  # K27.4 (b): the seal's history credits this check
            if p.returncode:
                raise PassError(_why(p))
            seal = (".make-it", "MAKE-IT.md", ".gitattributes", "backend/make-it-stamp.json")  # what the seal writes
            _git(mine, "add", "-A", "--", *[n for n in seal if os.path.lexists(os.path.join(mine, n))])
            staged = _names(mine, "--cached", "HEAD")
            if staged:  # else the seal already holds: nothing to commit
                _git(mine, "commit", "-q", "-m", "chore: renew the seal over the security fix (make-it)")
                why = _fetch(top, run["save"], mine)
                if why:
                    raise PassError(why)
                new = _tip(top, run)
                # K27.4 (a): exactly one commit on the checked tip, holding exactly the files staged above (a hook of the
                # person's may have added to it, or made a commit after it)
                if (_out(top, "rev-list", "--parents", f"{tip}..{new}") != f"{new} {tip}"
                        or sorted(_names(top, tip, new)) != sorted(staged)):
                    raise PassError("what came back is not one save on the fix holding only the seal's files")
                tip = new
        except PassError as e:
            return f"the project's seal could not be renewed: {e}", tip
        finally:
            shutil.rmtree(folder, ignore_errors=True)
    return None, tip


def as_check(top, run_file, common, run, args):
    if "sent" not in run or run.get("bring_in"):
        raise Refused("check comes after fix and before bring-in")
    if run["checks"] >= 2:
        raise Refused("a run has at most two checks, and both have run")
    ks = _numbers(run, args, run["sent"])
    fetched = _fetch(top, run["save"])  # K14.4: what is checked is what the fetch brought into the person's repo
    if fetched and "couldn't find remote ref" in fetched:
        raise Refused(f"the fix branch {_branch(run['save'])} is gone")
    tip, save, work = _tip(top, run), run["save"], _workdir(common, run["save"])
    run["checks"] += 1
    if fetched:
        run["check"] = {"clean": False, "tip": tip}
        _save_run(run_file, run)
        print("NOT CLEAN")
        print(f"the saved fix could not be fetched from the side copy: {fetched}")
        return 1
    if not ks or tip == save:
        run["check"] = {"clean": False, "tip": tip}
        _save_run(run_file, run)
        print("NOTHING FIXED")
        return 1
    run["claimed"] = sorted(set(run.get("claimed", [])) | set(ks))  # a commit was made for these
    reasons = []
    if _out(top, "rev-list", "--min-parents=2", f"{save}..{tip}"):  # K15.4: guards 1-3 judge the save-to-tip difference only
        reasons.append("the fix holds a merge")
    names = _names(top, save, tip)
    settings = [n for n in names if os.path.basename(n) in SETTINGS]
    if settings:
        reasons.append("a scanner settings file changed: " + ", ".join(map(plain, settings)))
    patch = _git(top, "diff", "--no-ext-diff", "--no-color", "--no-textconv", "--text", "--no-relative", save, tip).stdout
    diff = os.path.join(work, f"diff-{run['checks']}.patch")
    with open(diff, "wb") as f:
        f.write(patch)
    if any(SUPPRESS.search(l) for l in _added(patch)):
        reasons.append("a line the fix added holds a suppression marker (a comment that silences a scanner)")
    fixed = [run["items"][k - 1] for k in ks]
    allowed = {it["file"] for it in fixed} | {_norm(os.path.join(os.path.dirname(it["file"]), m))
                                              for it in fixed if it["packages"] for m in MANIFESTS}
    extra = [n for n in names if n not in allowed]
    if extra:
        reasons.append("a file changed that no fixed item names: " + ", ".join(map(plain, extra)))
    raw = _git(top, "diff", "--no-ext-diff", "--no-color", "--no-renames", "--no-relative", "--raw", "-z", save, tip).stdout.split(b"\0")[::2]
    if any(m.split()[1] == b"120000" for m in raw if m):  # K13: a changed path left as a link (its new mode)
        reasons.append("the fix made a file into a link")
    folder, why = _export(top, save, tip)  # guard 6 (K10): what is checked is the saved fix, never the side copy
    if why:
        reasons.append(f"the saved fix could not be copied out to check it: {why}")
    else:
        reasons += _rescan(top, run_file, run, ks, work, folder)
        why = _borrow(top, save, folder)  # after the re-scan: the scanners never read the borrowed folders
        reasons += [f"the project's tests did not run: {why}"] if why else _tests(run, folder)
    if not reasons:  # K26.2, K26.8: after every guard has passed, never before
        why, tip = _seal(top, run, tip, work)
        reasons += [why] if why else []
    run["check"] = {"clean": not reasons, "tip": tip}
    run["fixed"] = ks
    _save_run(run_file, run)
    print(f"DIFF {plain(diff)}")
    if not reasons:
        print(f"CLEAN {tip}")
        return 0
    print("NOT CLEAN")
    for r in reasons:
        print(r)
    return 1


def as_reader(top, run_file, common, run, args):
    if args not in (["ok"], ["no"]):
        raise Refused("reader takes ok or no")
    if not run["checks"] or run.get("bring_in"):
        raise Refused("the reader's verdict comes after a check and before bring-in")
    tip, last = _tip(top, run), run["check"]
    if args == ["ok"] and not (last["clean"] and last["tip"] == tip):
        raise Refused("reader ok needs a CLEAN check for the fix branch's tip as it is now")
    run["reader"] = {"ok": args == ["ok"], "tip": tip}
    _save_run(run_file, run)
    return 0


def as_bring_in(top, run_file, common, run, args):
    if args:
        raise Refused("bring-in takes no arguments")
    if "scan" not in run:
        raise Refused("bring-in comes after the scan")
    merging = "merging" in (run.get("bring_in") or {})
    left = _put_back(top, run_file, run)  # K22.2 (b): the last bring-in's merge did not finish
    if left is not None:
        for n, what in left:
            print(f"LEFT {plain(n)}: {what}")
        print(f"REFUSED {run['bring_in']['reason']}")
        return 1
    if merging:  # K24.1, K24.4, R1: git finished the merge alone after the program died: ADDED, never "tried twice"
        tip = run["bring_in"]["tip"]
        print(f"ADDED {_out(top, 'rev-list', '--count', run['save'] + '..' + tip)} {tip}")
        return 0
    if run.get("bring_in"):
        raise Refused("bring-in is never tried twice in a run")
    tip, check, reader, save = _tip(top, run), run.get("check") or {}, run.get("reader") or {}, run["save"]
    branch = _branch_ref(top)
    head = _rev(top, "HEAD")
    ignorecase = _git(top, "config", "--bool", "core.ignorecase", check=False).stdout.strip() == b"true"
    fold = str.casefold if ignorecase else str  # F5: on a case-insensitive disk, names that differ by case are one file
    reason = None
    if not (check.get("clean") and check.get("tip") == tip):
        reason = "not checked"
    elif not (reader.get("ok") and reader.get("tip") == tip):
        reason = "the reader has not passed it"
    elif branch != run["branch"]:
        reason = "you're on a different branch now"
    elif head == tip:
        pass  # already brought in: a run stopped between the fast-forward and its record
    elif head != save:
        reason = "your work moved on while I was checking"
    elif {fold(n) for n in _names(top, save, tip)} & {fold(p) for _, p in _status(top)}:  # R1: never git alone
        reason = "your unsaved changes touch the same files"
    else:
        with _held():  # K22.2 (a), K23.1: the merge runs alone; a stop waits for it, and for its record
            # K22.2 (b): recorded first, so the next verb can tell a merge that did not finish
            run["bring_in"] = {"merging": tip}
            _save_run(run_file, run)
            p = _git(top, "-c", "core.hooksPath=/dev/null", "-c", "merge.autoStash=false", "merge", "--ff-only", tip, check=False)  # K14.7
            if _on_branch(top, run, tip):  # K25.2
                run["bring_in"] = {"added": True, "tip": tip}
                _save_run(run_file, run)
            elif p.returncode < 0:  # git itself was killed (kill -9, a crash): its leftover named, or its lock (K23.7)
                for n, what in _put_back(top, run_file, run) or []:
                    print(f"LEFT {plain(n)}: {what}")
                reason = run["bring_in"].get("reason")
            else:  # K23.3, K25.1: what git wrote before it refused is named; a lock already there: git wrote nothing
                for n, what in [] if os.path.lexists(_index_lock(top)) else _put_back(top, run_file, run) or []:
                    print(f"LEFT {plain(n)}: {what}")
                reason = f"git refused the fast-forward: {_why(p)}"
    if reason:
        run["bring_in"] = {"added": False, "reason": reason}
        _save_run(run_file, run)
        print(f"REFUSED {reason}")
        return 1
    run["bring_in"] = {"added": True, "tip": tip}
    _save_run(run_file, run)
    print(f"ADDED {_out(top, 'rev-list', '--count', save + '..' + tip)} {tip}")
    return 0


def _index_lock(top):
    return os.path.join(top, _out(top, "rev-parse", "--git-path", "index.lock"))


def _on_branch(top, run, tip):
    """K25.2: the fix's TIP is on the run's branch (reachable from its full ref, K19.3); what HEAD points at does not
    count. A run started with no branch checked out has only HEAD."""
    return _git(top, "merge-base", "--is-ancestor", tip, run.get("branch") or "HEAD", check=False).returncode == 0


def _not_saved(top, save, names, moved):
    """K25.1: git itself is the judge. Which of NAMES it sees as not as saved: `git status` while HEAD is the save, `git
    diff <save>` once HEAD has MOVED. Neither writes the person's index: status takes no optional lock, and git diff
    (which refreshes the index it reads, optional locks or not) reads a copy of it. Returns (those names, None), or
    (NAMES, git's own reason) when git can't tell."""
    with tempfile.TemporaryDirectory() as d:
        if moved:
            index, env = os.path.join(top, _out(top, "rev-parse", "--git-path", "index")), dict(os.environ)
            env["GIT_INDEX_FILE"] = os.path.join(d, "index")
            if os.path.isfile(index):
                shutil.copyfile(index, env["GIT_INDEX_FILE"])
            p = _git(top, "-c", "core.splitIndex=false", "--literal-pathspecs", "diff", "--no-ext-diff", "--no-color",
                     "--no-renames", "--no-relative", "--name-only", "-z", save, "--", *names, check=False, env=env)
        else:
            p = _git(top, "--no-optional-locks", "status", "--porcelain", "-z", "--no-renames", "--untracked-files=all",
                     check=False)
    if p.returncode:
        return names, _why(p)
    seen = {_norm(e.decode("utf-8", "surrogateescape")[0 if moved else 3:]) for e in p.stdout.split(b"\0") if e}
    return [n for n in names if n in seen], None


def _put_back(top, run_file, run):
    """K22.2 (b), K23.4, K23.7, K25.1, K25.2: a bring-in whose merge did not finish (its record still says `merging`),
    found by the next bring-in, finish or start, or by bring-in itself when git refused part way. Added when the fix's
    tip is on the run's branch (R1). Else nothing is written to the person's files or index, ever: each file the fix
    changes that git itself sees as not as saved is named (_not_saved; every one when git can't tell). With git's index
    lock there, the lock is named too (Refused). Else recorded as not added, with its reason. Returns None when the
    merge was added or there was none, else the (name, why) of each file named, recorded in the run for finish."""
    b = run.get("bring_in") or {}
    if "merging" not in b:
        return None
    save, tip = run["save"], b["merging"]
    if _on_branch(top, run, tip):
        run["bring_in"] = {"added": True, "tip": tip}
        _save_run(run_file, run)
        return None
    names, moved = _names(top, save, tip), _rev(top, "HEAD") != save
    left, cant = _not_saved(top, save, names, moved)
    lock = _index_lock(top)
    if os.path.lexists(lock):  # K23.7: git was killed and left its lock
        for n in left:
            print(f"LEFT {plain(n)}: it may not be as you saved it, and git's lock file is there")  # K26.6 (g)
        raise Refused(_lock_words(lock))
    why = (f"git couldn't check this file ({cant}), so it may not be as you saved it" if cant  # K25.6
           else "the step that adds the fix was stopped part way, so this file may not be as you saved it" if moved  # K23.4
           else "the step that adds the fix didn't finish, so this file is not as you saved it")
    why += f"; your save {save[:12]} holds it as it was"
    out = [(n, why) for n in left]
    run["bring_in"] = {"added": False, "reason": "the step that adds it didn't finish"}
    run["left"] = run.get("left", []) + out
    _save_run(run_file, run)
    return out


def as_say(top, run_file, common, run, args):
    _scanned(run)
    if len(args) < 2:
        raise Refused("say takes an item number and its plain words")
    k = _numbers(run, args[:1])[0]
    words = " ".join(args[1:]).strip()
    if not words or ODD.search(words):
        raise Refused("the plain words must be one line of text")
    run.setdefault("said", {})[str(k)] = words
    _save_run(run_file, run)
    return 0


def _outcome(top, run):
    """R5: every item's outcome, the to-do lines, the marker, the kept branch's name, whether the side copy is left and
    the lines to print, worked out once, before anything is written or removed, after the last fetch (K14.6)."""
    items, said, bring, save = run.get("items", []), run.get("said", {}), run.get("bring_in") or {}, run["save"]
    fixed = sorted(run.get("fixed", [])) if bring.get("added") else []
    missing = [str(k) for k in range(1, len(items) + 1) if k not in fixed and str(k) not in said]
    if missing:
        raise Refused("these new items have no plain line yet (say): " + " ".join(missing))
    left = _keep(top, save)
    tip = _rev(top, "refs/heads/" + _branch(save))
    tried = [] if bring.get("added") or not tip or tip == save else sorted(run.get("claimed") or run.get("sent", []))
    kept = _free(top, _branch(save)) if tried else None
    out = [f"STAND-IN {run['standin']}"] if run.get("standin") else []
    if not run["scan"]["ran"]:
        return {"todo": [], "marker": None, "kept": kept, "left": left, "out": out + [f"SCAN not run: {run['scan']['reason']}"]}
    todo = [f"- {said[str(k)]} -- {plain(it['file'])} ({it['scanner']} {plain(it['id'])}"
            + "".join(f" + {s} {plain(i)}" for s, i in it.get("with", [])) + ") -- "  # K28.6: every merged scanner's key
            + (f"a fix was tried and not used: '{kept}'" if k in tried else "needs a person")
            for k, it in enumerate(items, 1) if k not in fixed] + run.get("existing", [])  # K27.3: no say for these
    out.append(f"FIXED {len(fixed)}")
    out += [f"BROWSER TESTS NOT RUN {plain(b)}" for b in run.get("browser", []) if fixed]
    out.append(f"LISTED {len(items) - len(fixed) - len(tried)}")
    if tried:
        check, reader = run.get("check") or {}, run.get("reader") or {}
        why = (bring["reason"] if bring.get("reason") in PERSON  # R11: one of S4's five, word for word
               else "the step that adds it didn't finish" if check.get("clean") and check.get("tip") == reader.get("tip") == tip and reader.get("ok")
               else "it didn't pass its checks")
        out.append(f"NOT USED {len(tried)} {kept}: {why}")
    out.append(f"KNOWN {run['known']}")
    if any(items[k - 1]["packages"] for k in fixed):
        out.append("PACKAGE CHANGE")
    return {"todo": todo, "marker": bring["tip"] if bring.get("added") else save, "kept": kept, "left": left, "out": out}


def as_finish(top, run_file, common, run, args):
    if args:
        raise Refused("finish takes no arguments")
    if run.get("starting") and "scan" not in run:  # K22.5: a start stopped part way; _clean removes its half-made copy
        _lock(common)
        run["scan"] = {"ran": False, "reason": "it was stopped while it made its clean copy"}
    if "scan" not in run:
        raise Refused("finish comes after the scan")
    _put_back(top, run_file, run)  # K22.2 (b), K25.1: a merge that did not finish is named before anything is worked out
    if "outcome" not in run:  # run again after a stop: the recorded outcome, never a new one
        run["outcome"] = _outcome(top, run)
        _save_run(run_file, run)
    else:  # K15.1: the last fetch again, for a commit made since the stop; left when either fetch says so
        run["outcome"]["left"] = _keep(top, run["save"]) or run["outcome"]["left"]
    o = run["outcome"]
    if not o["kept"] and _unused(top, run["save"], run):  # K16.1: a branch kept that no NOT USED line names is told anyway
        o["kept"] = _free(top, _branch(run["save"]))
        o["todo"].append(f"- a fix branch holds a commit made after the check: '{o['kept']}' -- needs a person")
        o["out"].append(f"KEPT {o['kept']}: it holds a commit made after the check; nothing in it was brought in")
        _save_run(run_file, run)  # before anything is written or renamed, so a run again after a stop still tells
    if o["marker"]:
        # K22.2 (a), K23.1: a stop waits for these two writes (K24.3: the clean-up holds its own)
        with _held():
            _write_todo(top, o["todo"], run.get("cleared", []))
            _git(top, "config", "--local", "make-it.autoscan", o["marker"])
    # K25.1, K26.6 (f): each file a half-made merge left, named again while git itself still sees it as not as saved
    # (every one when git can't tell)
    names = [n for n, _ in run.get("left", [])]
    still = set(_not_saved(top, run["save"], names, _rev(top, "HEAD") != run["save"])[0]) if names else set()
    ev = [(False, n, what) for n, what in run.get("left", []) if n in still]
    ev += _clean(top, common, run["save"], run["results"], o["left"], o["kept"], run)[0]
    os.remove(run_file)
    for done, path, what in ev:
        if not done:
            print(f"LEFT {plain(path)}: {what}")
    for l in o["out"]:
        print(l)
    return 0


def after_save(verb, args):
    _git_env(os.environ)  # K6, K11: for every git call, and every program started
    p = _git(None, "rev-parse", "--show-toplevel", check=False)
    if p.returncode:
        raise Refused("this folder is not inside a git project")
    top = p.stdout.decode("utf-8", "surrogateescape")[:-1]
    run_file = os.path.join(top, _out(top, "rev-parse", "--git-path", "make-it-autoscan-run"))
    common = os.path.abspath(os.path.join(top, _out(top, "rev-parse", "--git-common-dir")))
    if verb == "start":
        return as_start(top, run_file, common, args)
    run = _load_run(top, run_file)
    return {"scan": as_scan, "fix": as_fix, "check": as_check, "reader": as_reader, "bring-in": as_bring_in,
            "say": as_say, "finish": as_finish}[verb](top, run_file, common, run, args)


def main(argv):
    signal.signal(signal.SIGTERM, _stop)
    try:
        if argv[:1] == ["scan"] and len(argv) == 2:
            return scan(argv[1])
        if argv[:1] == ["audit-check"] and len(argv) == 3:
            return subprocess.run(audit_cmd(argv[1], os.path.abspath(argv[2])), stdin=subprocess.DEVNULL).returncode
        if argv[:1] == ["findings"] and (len(argv) == 2 or (len(argv) == 4 and argv[2] == "--changed")):
            return findings(argv[1], argv[3] if len(argv) == 4 else None)
        if argv[:1] == ["recheck"] and (len(argv) == 3 or (len(argv) == 5 and argv[3] == "--first")):
            return recheck(argv[1], argv[2], argv[4] if len(argv) == 5 else None)
        if argv[:1] == ["after-save"] and len(argv) >= 2 and argv[1] in VERBS:
            return after_save(argv[1], argv[2:])
    except Refused as e:
        print(f"security-pass after-save: {e}", file=sys.stderr)
        return 2
    except PassError as e:
        print(f"security-pass: {e}", file=sys.stderr)
        return 2
    except (Stopped, KeyboardInterrupt) as e:
        print("security-pass: stopped by a signal" + (f"; {e}" if str(e) else ""), file=sys.stderr)
        return 2
    except Exception as e:
        print(f"security-pass: unexpected error: {type(e).__name__}: {e}", file=sys.stderr)
        return 2
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
