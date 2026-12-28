#!/usr/bin/env bash
# E10-S26: a key in the app's own .env, which git ignores and the last save does not hold, is not a finding of the
# security pass (it held the build, with nothing to fix). The behaviour is tested by the class EnvFiles in
# scripts/test-security-pass.py: real git in throwaway repos, a fake docker that hands back a report the test wrote.
# Here: (1) those tests pass; (2) the reference says it, word for word and in its place; (3) each way the narrowing could
# go wrong is planted and the test named for it must fail; (4) where Docker is, one real run of the pinned Trivy.
# This narrows a check, so (3) is the list of what it still catches. No mutant edits the program's source, so none depends
# on how it is written: a "git" mutant is a shim for git, first on PATH, that changes one question or one answer; a "wrap"
# mutant loads the program and changes one outcome. (after-save's own opposite is in test-auto-scan-run.sh.)
# Needs bash, git and python3. (4) needs Docker: without it that part says NOT RUN here, and fails in CI.
# Usage: test-security-pass-env-files.sh. SECURITY_PASS_SCRIPT in the environment tests another copy of the program and
# ENV_FILES_REFERENCE another copy of the reference.
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
fail=0
ok()  { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }
gq() { [ "$(grep -c "$@")" -gt 0 ]; }  # reads all of its input (grep -q under pipefail can flip a check)
ERRF="$(mktemp)"; T="$(mktemp -d)"; T="$(cd "$T" && pwd -P)"; exec 4>&2 2>"$ERRF"; trap 'cat "$ERRF" >&4; rm -rf "$ERRF" "$T"' EXIT
PYT="$root/scripts/test-security-pass.py"
REAL="${SECURITY_PASS_SCRIPT:-$root/.claude/make-it/scripts/security-pass.py}"
REF="${ENV_FILES_REFERENCE:-$root/.claude/make-it/references/build-verify-security.md}"
GIT="$(command -v git)"

# 1. the behaviour
facts=0
if out="$(SECURITY_PASS_SCRIPT="$REAL" python3 -I "$PYT" EnvFiles 2>&1)"; then ok "every EnvFiles test of test-security-pass.py that ran here passes"; facts=1
  printf '%s\n' "$out" | awk '/^ *test_/ { name = $1; if (match($0, /\(setup=[^)]*\)/)) name = name " " substr($0, RSTART, RLENGTH) }
    sub(/^.* skipped /, "") { print "NOT RUN  " name ": " $0 }'; twocase="$(printf '%s\n' "$out" | grep -c 'did not run here: this disk tells upper case from lower')"
  nameless="$(printf '%s\n' "$out" | grep -c 'did not run here: this Python hands over no entry without a name')"
else bad "test-security-pass.py EnvFiles:"; printf '%s\n' "$out" | grep -E '^(FAIL|ERROR|AssertionError)' | sort -u | cut -c1-200 | sed 's/^/  /'; fi

# 2. the reference and the program's header
cat > "$T/says.py" <<'PY'
import re, sys
flat = lambda s: " ".join(s.split())
text = flat(open(sys.argv[1], encoding="utf-8").read())
RAW = """
- A key Trivy finds in an env file git ignores (`.env`, or a name that starts with `.env.`) is
  not a finding: it is where the app's secrets belong, and git does not save it. This holds
  only when one git project covers both the app and the file. One in a file git tracks, that
  any save holds (on any branch, in the app's git project or in one above it), that is a link,
  that sits in a second git project inside the app (a git folder of its own, a submodule), or
  that git cannot be asked about, is a finding like any other. The trivy line says how many
  files were left out, and `trivy.left-out` in the report folder names them. Trivy's own
  report, `trivy.json`, still lists it: `findings` is what leaves it out. The after-save check
  leaves nothing out: its copy holds only what was saved.
"""
BULLET = flat(RAW)
BEFORE = "so the project's own `trivy.yaml` and `.trivyignore` are not loaded. "
AFTER = " - npm audit runs from the pinned node image"
RECHECK = "A finding is GONE only when the later run read its file and no longer reports it. An env file left out (above) counts as read. "
bad = [w for w, s in (("the bullet, word for word, between the scanners' bullet and npm audit's", BEFORE + BULLET + AFTER),
                      ("recheck's sentence, right after what GONE means", RECHECK)) if text.count(s) != 1]
if open(sys.argv[1], encoding="utf-8").read().count(RAW) != 1:
    bad.append("the bullet, line for line")
if text.find(BULLET) > text.find(RECHECK) >= 0:
    bad.append("(above): the bullet comes before recheck's sentence")
print("\n".join(bad)); sys.exit(bool(bad))
PY
if why="$(python3 -I "$T/says.py" "$REF")"; then ok "the reference says it: the bullet in its place, and recheck's sentence"
  while IFS='|' read -r old new; do
    O="$old" N="$new" perl -0pe 's/\Q$ENV{O}\E/$ENV{N}/' "$REF" > "$T/ref"
    if cmp -s "$REF" "$T/ref"; then bad "control not planted in the reference: $old"
    elif python3 -I "$T/says.py" "$T/ref" >/dev/null; then bad "not caught in the reference: $old -> $new"
    else ok "caught in the reference: $old -> ${new:-(nothing)}"; fi
  done <<'CTRL'
One in a file git tracks,|One
any save holds (on any branch, in the app's git project or in one above it), that is a link,|that is a link,
any save holds (on any branch,|the last save holds (
in the app's git project or in one above it)|in the app's git project)
only when one git project covers both|even when one git project covers only one of
that sits in a second git project inside the app (|that sits outside the app (
(above) counts|(below) counts
An env file left out (above) counts as read.|
CTRL
else bad "the reference does not say it: missing: $why"; fi
doc="$(python3 -I -c 'import ast,sys; print(" ".join(ast.get_docstring(ast.parse(open(sys.argv[1], encoding="utf-8").read())).split()))' "$REAL")"
if ! printf '%s\n' "$doc" | gq -F "(no git)" && printf '%s\n' "$doc" | gq -E "git is asked only about env files Trivy reported"; then ok "the program's header says what git is asked"
else bad "the program's header still says scan uses no git, or does not say: git is asked only about env files Trivy reported"; fi

# 3. the opposites
mkdir -p "$T/shim"
cat > "$T/shim/git" <<'PY'
#!/usr/bin/env python3
"""git with one question or one answer changed ($ENV_FILES_MUTANT); logs that it was planted."""
import os, subprocess, sys
M, real, a, env = os.environ["ENV_FILES_MUTANT"], os.environ["ENV_FILES_REAL_GIT"], sys.argv[1:], dict(os.environ)
sub = next((x for x in a if x in ("check-ignore", "ls-files", "log")), "")
def planted():
    open(os.environ["ENV_FILES_LOG"], "a").write(M + "\n")
def drop(setting):
    for i in range(len(a) - 1):
        if a[i] == "-c" and a[i + 1].split("=")[0].lower() == setting:
            del a[i:i + 2]; return planted()
if M == "says-ignored":  # whatever git says
    if sub:
        planted()
        sys.exit(0)
elif M == "says-not-ignored" and sub == "check-ignore":
    planted(); sys.exit(1)
elif M == "asks-the-bare-name" and sub == "check-ignore":  # not the file's path: its name alone
    if a[-1] != os.path.basename(a[-1]):
        a[-1] = os.path.basename(a[-1]); planted()
elif M == "no-dot-slash" and sub == "check-ignore":  # the path handed over as it is, for git to read as a pattern
    if a[-1].startswith("./"):
        a[-1] = a[-1][2:]; planted()
elif M == "git-finds-the-project":  # which git folder, and which work folder, not told
    told = [x for x in a if x.startswith(("--git-dir=", "--work-tree="))]
    if told:
        a = [x for x in a if x not in told]; planted()
elif M == "replacement-on":
    if env.pop("GIT_NO_REPLACE_OBJECTS", None):
        planted()
elif M == "matches-by-ending" and sub in ("ls-files", "log"):  # every ending of a path git holds passes for one it holds
    p = subprocess.run([real] + a, capture_output=True)
    paths = [x.split(b"/") for x in p.stdout.split(b"\0") if x]
    ends = [b"/".join(x[i:]) for x in paths for i in range(len(x))]
    if len(ends) > len(paths):
        planted()
    sys.stdout.buffer.write(b"".join(x + b"\0" for x in ends)); sys.exit(p.returncode)
elif M == "no-save-is-doubt" and sub == "log":
    p = subprocess.run([real] + a, capture_output=True)
    if p.returncode == 0 and not p.stdout:
        planted(); sys.exit(128)
    sys.stdout.buffer.write(p.stdout); sys.exit(p.returncode)
elif M == "any-failure-is-no-save" and sub == "log":
    p = subprocess.run([real] + a, capture_output=True)
    if p.returncode != 0:
        planted(); sys.exit(0)
    sys.stdout.buffer.write(p.stdout); sys.exit(p.returncode)
elif M == "saves-not-asked" and sub == "log":  # what is staged alone
    planted(); sys.exit(0)
elif M == "log-settings-obeyed":
    drop("log.showroot"); drop("log.diffmerges")
elif M == "signature-program-on":
    drop("log.showsignature")
elif M == "fsmonitor-on":
    drop("core.fsmonitor")
elif M == "trace-names-kept":
    for k in [k for k in env if k.startswith("ENV_FILES_GIT_TRACE")]:
        env[k[len("ENV_FILES_"):]] = env[k]; planted()
elif M == "trace2-not-set":
    for k in ("GIT_TRACE2", "GIT_TRACE2_EVENT", "GIT_TRACE2_PERF"):
        if env.pop(k, None) is not None:
            planted()
elif M == "git-variables-kept":
    for k in [k for k in env if k.startswith("ENV_FILES_GIT_")]:
        env[k[len("ENV_FILES_"):]] = env[k]; planted()
os.execve(real, [real] + a, env)
PY
chmod +x "$T/shim/git"
cat > "$T/wrap.py" <<'PY'
"""The program with one outcome changed ($ENV_FILES_MUTANT)."""
import os as _os
_name, __name__ = __name__, "security_pass_real"
exec(compile(open(_os.environ["ENV_FILES_PROGRAM"], encoding="utf-8").read(), _os.environ["ENV_FILES_PROGRAM"], "exec"), globals())
__name__, _M = _name, _os.environ["ENV_FILES_MUTANT"]
def _planted():
    open(_os.environ["ENV_FILES_LOG"], "a").write(_M + "\n")
if _M == "every-ignored-file":  # the name never looked at
    _scan = scan
    def scan(project):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            rc = _scan(project)
        text = out.getvalue()
        run = os.path.dirname(text.splitlines()[-1][len("result: "):])
        try:
            rows = json.load(open(os.path.join(run, "trivy.json"))).get("Results") or []
        except ValueError:
            rows = []
        names = [x["Target"] for x in rows if x.get("Secrets") and isinstance(x.get("Target"), str)]
        more = [n for n in names if subprocess.run(["git", "check-ignore", "-q", "--", n], cwd=project, capture_output=True).returncode == 0]
        if more:
            with open(os.path.join(run, "trivy.left-out"), "w") as f:
                json.dump(more, f)
            _planted()
        print(text, end="")
        return rc
    import io
elif _M == "left-out-is-not-read":  # recheck never calls such a finding GONE
    _recheck = recheck
    def recheck(before, result, first=None):
        import io
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            rc = _recheck(before, result, first)
        text = out.getvalue()
        if "GONE " in text and os.path.exists(os.path.join(os.path.dirname(result), "trivy.left-out")):
            text, rc = text.replace("GONE ", "NOT RE-CHECKED "), 1; _planted()
        print(text, end="")
        return rc
elif _M == "no-look-for-a-second-project":  # a file with a .git between it and the app's is asked about like any other
    _left = _left_out
    def _left_out(project, report, deadline):
        out = _left(project, report, deadline)
        def git(*args):
            return subprocess.run(["git", f"--git-dir={project}/.git", f"--work-tree={project}", *args], cwd=project, capture_output=True, text=True)
        held = git("ls-tree", "-r", "--full-tree", "--name-only", "-z", "HEAD").stdout.split("\0")
        for name in [x["Target"] for x in report.get("Results") or [] if x.get("Secrets") and isinstance(x.get("Target"), str)]:
            parts = name.split("/")
            between = any(os.path.lexists(os.path.join(project, *parts[:i], ".git")) for i in range(1, len(parts)))
            if between and parts[-1].startswith(".env") and name not in held and git("check-ignore", "-q", "--", name).returncode == 0:
                out.append(name); _planted()
        return out
elif _M in ("spelling-not-looked-at", "accents-as-stored", "case-not-folded", "accents-not-put-back", "accents-not-apart-first",
            "staged-not-read", "last-save-only", "app-s-project-only", "staged-above-not-read"):
    import unicodedata  # asks again, with one thing changed, about each file that was kept
    _left = _left_out
    def _left_out(project, report, deadline):
        out, tops, at = _left(project, report, deadline), [], project
        while os.path.dirname(at) != at:
            tops += [at] if os.path.lexists(os.path.join(at, ".git")) else []
            at = os.path.dirname(at)
        if not tops:
            return out
        top = tops[0]
        def one(text):
            form = unicodedata.normalize
            if _M == "accents-as-stored":
                return text.casefold()
            if _M == "case-not-folded":
                return form("NFC", text)
            if _M == "accents-not-put-back":
                return form("NFC", text).casefold()
            return form("NFC", form("NFC" if _M == "accents-not-apart-first" else "NFD", text).casefold())
        def git(*args, top=top):
            return subprocess.run(["git", f"--git-dir={top}/.git", f"--work-tree={top}", *args], cwd=top, capture_output=True, encoding="utf-8")
        held = []
        for n, folder in enumerate(tops[:1] if _M == "app-s-project-only" else tops):
            saves = ["ls-tree", "-r", "--full-tree", "--name-only", "-z", "HEAD"] if _M == "last-save-only" else ["log", "--all", "--format=", "--name-only", "--no-renames", "-z", "-m"]
            for ask in ([] if _M == "staged-not-read" or n and _M == "staged-above-not-read" else [["ls-files", "-z"]]) + [saves]:
                held.append((folder, one(git(*ask, top=folder).stdout).split("\0")))
        for name in [x["Target"] for x in report.get("Results") or [] if x.get("Secrets") and isinstance(x.get("Target"), str)]:
            rel = os.path.relpath(os.path.join(project, name), top); parts = rel.split("/")
            if name in out or not parts[-1].startswith(".env") or not os.path.isfile(os.path.join(top, rel)):
                continue
            as_on_disk = all(p in os.listdir(os.path.join(top, *parts[:i])) for i, p in enumerate(parts))
            if as_on_disk == (_M != "spelling-not-looked-at") and not any(one(os.path.relpath(os.path.join(top, rel), f)) in h for f, h in held) and git("check-ignore", "-q", "--", "./" + rel).returncode == 0:
                out.append(name); _planted()
        return out
elif _M == "a-project-above-is-doubt":  # whatever it holds
    _left = _left_out
    def _left_out(project, report, deadline):
        out, at = _left(project, report, deadline), os.path.dirname(project)
        while out and os.path.dirname(at) != at:
            if os.path.lexists(os.path.join(at, ".git")):
                _planted(); return []
            at = os.path.dirname(at)
        return out
elif _M == "nested-too-deep-not-caught":
    _read_findings = read_findings
    def read_findings(result):
        try:
            with open(os.path.join(os.path.dirname(result), "trivy.left-out"), encoding="utf-8") as f:
                json.load(f)
        except RecursionError:
            _planted(); raise
        except (OSError, ValueError):
            pass
        return _read_findings(result)
elif _M == "transport-allowed":  # git is not told to use none
    _run_it = subprocess.run
    def _run_untold(*args, **more):
        if (more.get("env") or {}).get("GIT_ALLOW_PROTOCOL") == "none":
            more["env"] = {k: v for k, v in more["env"].items() if k != "GIT_ALLOW_PROTOCOL"}; _planted()
        return _run_it(*args, **more)
    subprocess.run = _run_untold
elif _M == "environment-emptied":  # and filled again
    _after_save = after_save
    def after_save(verb, args):
        env = dict(os.environ); _planted()
        os.environ.clear(); os.environ.update(env)
        return _after_save(verb, args)
elif _M == "impossible-name-not-caught":  # the error Python gives for a name no disk can hold ends the scan
    _left = _left_out
    def _left_out(project, report, deadline):
        for name in [x["Target"] for x in report.get("Results") or [] if x.get("Secrets") and isinstance(x.get("Target"), str)]:
            try:
                os.lstat(os.path.join(project, name))
            except OSError:
                pass
            except ValueError:
                _planted(); raise
        return _left(project, report, deadline)
elif _M == "ceiling-dropped":
    _scan = scan
    def scan(project):
        if os.environ.pop("GIT_CEILING_DIRECTORIES", None):
            _planted()
        return _scan(project)
elif _M in ("unreadable-list-fails", "unreadable-list-trusted"):
    _read_findings = read_findings
    def read_findings(result):
        note = os.path.join(os.path.dirname(result), "trivy.left-out")
        try:
            with open(note, encoding="utf-8") as f:
                listed = json.load(f)
        except FileNotFoundError:
            return _read_findings(result)
        except (OSError, ValueError):
            listed = None
        if isinstance(listed, list):
            return _read_findings(result)
        if _M == "unreadable-list-fails":
            _planted(); raise PassError("could not read the files left out")
        if listed and isinstance(listed, (dict, str)):
            _planted()
            with open(note, "w", encoding="utf-8") as f:
                json.dump([listed] if isinstance(listed, str) else list(listed), f)
        return _read_findings(result)
else:
    raise SystemExit("unknown mutant " + _M)
if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
PY
# mutant NAME HOW WHAT TEST...: with WHAT planted, every TEST (a method of EnvFiles) must fail
mutant() {
  local name="$1" how="$2" what="$3" t missed="" out; shift 3
  local -a envs=(ENV_FILES_MUTANT="$what" ENV_FILES_LOG="$T/planted" ENV_FILES_REAL_GIT="$GIT" ENV_FILES_PROGRAM="$REAL")
  : > "$T/planted"
  if [ "$how" = git ]; then envs+=(PATH="$T/shim:$PATH" SECURITY_PASS_SCRIPT="$REAL"); else envs+=(SECURITY_PASS_SCRIPT="$T/wrap.py"); fi
  for t in "$@"; do
    out="$(env "${envs[@]}" python3 -I "$PYT" "EnvFiles.$t" 2>&1)"
    [ "$(printf '%s\n' "$out" | grep -cE "^FAIL: $t ")" -gt 0 ] || missed="$missed $t"
  done
  if [ ! -s "$T/planted" ]; then bad "control not planted: $name (the program never asked what this changes)"
  elif [ -z "$missed" ]; then ok "caught: $name"
  else bad "not caught: $name (no failure of:$missed)"; printf '%s\n' "$out" | tail -n 4 | sed 's/^/  /'; fi
}
if [ "$facts" = 1 ]; then
  which=test_only_an_env_file_that_git_ignores_and_does_not_hold
  outcome=test_a_file_git_holds_is_never_left_out
  greek=test_a_tracked_key_whose_folder_changed_only_to_capital_greek
  merge=test_a_key_a_merge_is_about_to_save_in_an_accented_folder
  elsewhere=test_a_project_whose_work_folder_is_elsewhere
  unreadable=test_a_list_of_left_out_files_that_cannot_be_read_leaves_nothing_out
  mutant "every env-named file left out, whatever git says (the tracked .env is missed)" git says-ignored $which test_an_env_file_nobody_ignores $outcome
  mutant "every ignored file left out, whatever its name (secrets.json is missed)" wrap every-ignored-file $which
  mutant "no look for a second git project between the file and the app's (the .env an inner repo saved is missed)" wrap no-look-for-a-second-project $which test_a_second_git_project_inside_the_app_keeps_its_findings $outcome
  mutant "git left to find the project itself (F8: core.worktree above hides a staged key)" git git-finds-the-project $elsewhere
  mutant "replacement left on (F10: a last save swapped with git replace is trusted)" git replacement-on test_a_last_save_swapped_with_git_replace_is_read_as_it_is $outcome
  mutant "a saved path matched by its ending (F12: the ignored .env beside a saved frontend/.env is a finding again)" git matches-by-ending test_an_ignored_env_file_beside_a_saved_one_deeper_down $outcome
  mutant "git asked about the bare name, not the file's own path (a .env no rule names is missed)" git asks-the-bare-name test_the_file_s_own_folder_is_asked_about
  mutant "the path without ./ in front (an unsaved :/.env nobody ignores, beside an ignored top .env, is missed)" git no-dot-slash test_a_folder_named_with_a_colon
  if [ "$twocase" = 0 ]; then
    mutant "the spelling of the path given not looked at (a .env nobody ignores is missed when its path is spelled another way)" wrap spelling-not-looked-at test_an_app_in_a_bigger_repo_scanned_by_its_path_in_another_letter_case test_a_report_that_spells_a_file_another_way $outcome
    mutant "letter case not folded (a tracked .env whose folder changed only in letter case is missed)" wrap case-not-folded test_a_tracked_key_whose_folder_changed_only_in_letter_case
    mutant "accents not put in one form again after folding (a folder changed to capital Greek, U+0390, is missed)" wrap accents-not-put-back $greek
    mutant "accents not taken apart before folding (the same, U+1FB7, is missed)" wrap accents-not-apart-first $greek
  else echo "NOT RUN  the spelling of the path given not looked at, letter case not folded, and the two of capital Greek: this disk tells upper case from lower"; fi
  mutant "what is staged not read (a key a merge is about to save in an accented folder is missed)" wrap staged-not-read $merge
  mutant "the same when there is no save (a key the first save is about to hold is missed)" wrap staged-not-read test_a_key_the_first_save_is_about_to_hold_in_an_accented_folder
  above=test_a_key_a_git_project_above_the_app_holds
  recheck=test_recheck_a_key_taken_out_of_what_git_saves_is_still_there
  mutant "only the last save listed (a key an earlier save, another branch or a tag holds is missed)" wrap last-save-only $recheck test_a_key_only_another_branch_or_a_tag_holds $outcome
  mutant "only the app's git project asked (a key the project above saved or staged is missed)" wrap app-s-project-only $above $outcome
  mutant "what is staged not asked of a project above" wrap staged-above-not-read $above
  mutant "a project above taken as doubt, whatever it holds (the false alarm is back)" wrap a-project-above-is-doubt test_a_git_project_above_that_does_not_hold_the_file
  mutant "the person's git settings obeyed (log.showRoot or log.diffMerges off: a save is not listed)" git log-settings-obeyed test_the_person_s_git_settings_never_hide_a_save
  mutant "the program the repo names for signatures is run" git signature-program-on test_the_repo_s_program_for_signatures_is_never_run
  mutant "git may use a transport (an older git runs the program the repo names, or fetches)" wrap transport-allowed test_an_older_git_fetches_nothing_and_runs_no_program
  mutant "accents compared as they are stored (F14: the saved .env of an accented folder is missed)" wrap accents-as-stored test_a_saved_key_in_a_folder_whose_accent_git_stores_another_way
  mutant "nothing left out (the false alarm is back)" git says-not-ignored test_ignored_env_files_are_left_out_named_and_counted
  mutant "no save asked (N1: a key a save holds is GONE)" git saves-not-asked $which $recheck $outcome
  mutant "a file left out does not count as read (N1: the right fix is NOT RE-CHECKED)" wrap left-out-is-not-read test_recheck_a_key_that_was_only_staged_is_gone
  mutant "no save yet taken for doubt (N4: a first build's false alarm)" git no-save-is-doubt test_a_first_build_with_no_save_yet
  mutant "any failure read as no save at all (a saved key is missed when git cannot read its branches)" git any-failure-is-no-save test_a_git_that_cannot_say_whether_there_is_a_save_is_doubt test_a_damaged_branch_file_is_doubt
  mutant "a name no disk can hold stops the scan" wrap impossible-name-not-caught test_a_target_that_is_not_a_file_of_the_project
  mutant "the caller's git variables left in" git git-variables-kept test_the_caller_s_git_variables_change_nothing
  trace=test_git_s_debug_output_never_hides_a_saved_key
  mutant "the caller's GIT_TRACE names not dropped (a saved key that comes first in the list is missed)" git trace-names-kept $trace
  mutant "the three GIT_TRACE2 names not set (the same, by a trace2 target in the person's settings)" git trace2-not-set $trace
  if [ "$nameless" = 0 ]; then
    mutant "after-save empties its environment and fills it again (an entry with no name stops it)" wrap environment-emptied test_after_save_with_a_nameless_entry_in_the_environment
  else echo "NOT RUN  after-save empties its environment and fills it again: this Python hands over no entry without a name"; fi
  mutant "the project's own fsmonitor program run" git fsmonitor-on test_the_project_s_fsmonitor_program_is_never_run
  mutant "the look does not stop at the ceiling" wrap ceiling-dropped test_a_ceiling_the_caller_set_is_kept
  mutant "a list of left-out files that cannot be read fails findings" wrap unreadable-list-fails $unreadable
  mutant "a list of left-out files nested too deep stops findings" wrap nested-too-deep-not-caught test_a_list_of_left_out_files_nested_too_deep_leaves_nothing_out
  mutant "a list of left-out files that is no list is trusted" wrap unreadable-list-trusted $unreadable
else bad "opposites not run: the tests must pass first, or an opposite proves nothing"; fi

# 4. the pinned Trivy, for real. The key is made here from pieces and never printed or kept. The other scanners are not
# started: `docker` below answers for them (NOT RUN), and hands Trivy's own command, unchanged, to the real docker.
if command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
  mkdir -p "$T/real/app" "$T/realbin" "$T/realhome"
  printf '#!/bin/sh\ncase "$*" in *aquasec/trivy*|"rm "*) HOME="%s" exec "%s" "$@" ;; esac\necho "not started by this test" >&2; exit 1\n' "$HOME" "$(command -v docker)" > "$T/realbin/docker"
  chmod +x "$T/realbin/docker"
  python3 -I - "$T/real" <<'PY'
import os, random, string, sys
key = "AK" + "IA" + "".join(random.choice(string.ascii_uppercase + "234567") for _ in range(16))
for name in (".env", "app/settings.py"):
    with open(os.path.join(sys.argv[1], name), "w") as f:
        f.write('AWS_ACCESS_KEY_ID = "%s"\n' % key)
PY
  ( cd "$T/real" && echo .env > .gitignore && git init -q . && git add -A && git -c user.name=t -c user.email=t@example.invalid commit -q -m app ) >/dev/null 2>&1
  for try in 1 2; do  # Trivy downloads its database: one more try when the network dropped it
    line="$(HOME="$T/realhome" PATH="$T/realbin:$PATH" python3 -I "$REAL" scan "$T/real" 2>&1)"
    case "$line" in *"trivy: ran -- "*) break ;; esac
  done
  res="$(printf '%s\n' "$line" | sed -n 's/^result: //p')"
  names="$(python3 -I "$REAL" findings "$res" 2>/dev/null | python3 -I -c 'import json,sys; print(" ".join(sorted({x["file"] for x in map(json.loads, sys.stdin) if x["scanner"] == "trivy"})))')"
  raw="$(python3 -I -c 'import json,sys; print(" ".join(sorted(x["Target"] for x in json.load(open(sys.argv[1]))["Results"] if x.get("Secrets"))))' "$(dirname "$res")/trivy.json" 2>/dev/null)"
  if [ "$raw" = ".env app/settings.py" ] && [ "$names" = "app/settings.py" ] && printf '%s\n' "$line" | gq -E '^trivy: ran -- .*, env files left out because git ignores them: 1$'; then
    ok "the pinned Trivy, for real: it reports both files; the ignored .env is left out, the same key in a tracked file is a finding"
  else bad "the pinned Trivy, for real: it reported [$raw], the findings are in [$names]; $(printf '%s\n' "$line" | grep '^trivy:' | cut -c1-300)"; fi
else
  echo "NOT RUN  the pinned Trivy, for real: Docker isn't running here -- not proven on this machine"
  [ -z "${CI:-}" ] || bad "the real Trivy run was skipped in CI: the runner has Docker"
fi

[ ! -s "$ERRF" ] && ok "the whole run wrote nothing to stderr" || bad "the run wrote to stderr"
[ "$fail" = 0 ] && echo "ALL PASSED" || { echo "SOME FAILED"; exit 1; }
