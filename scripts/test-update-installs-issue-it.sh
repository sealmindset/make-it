#!/usr/bin/env bash
# E12-S17: `/make-it update` and both installers make sure /issue-it is installed and current on this computer, with
# /issue-it's own installer and its own check (owner's rules, 2026-12-13). Contract these checks pin:
#   - install.sh (and install.ps1, its twin) run one step at the very end of every install or update, and as the
#     action `issue-it` on its own (bash install.sh issue-it; curl ... | bash -s -- issue-it; install.ps1 issue-it;
#     $env:MAKEIT_ACTION = "issue-it"; irm ... | iex), which changes nothing of make-it and ends with success.
#     Never in `check` mode.
#   - The step acts on the exit code of /issue-it's own check (`install.sh --check` with bash; install.ps1 --check in
#     a separate pwsh): 0 current; 2 run the installer with no arguments, then check again; anything else "couldn't
#     check". It prints exactly one line that starts "/issue-it: " (the brief's lines, word for word), as the last
#     line. A version is shown, read from ~/.claude/issue-it-support/VERSION, never used to decide.
#   - It never: skips an installed /issue-it, asks, lets the child read input, passes --overwrite or
#     ISSUE_IT_OVERWRITE, calls launchctl/crontab/claude/systemctl/schtasks, runs issue.py or lessons.py, touches
#     ~/.claude/issue-it/ or anything else in the home folder but /issue-it's own files, changes the source folder,
#     leaves a temporary folder, downloads when MAKEIT_ISSUE_IT_SRC is set, downloads twice, replaces the EXIT trap of
#     make-it's own download, or fails or undoes the make-it install. A plugin that provides /issue-it is left alone.
#   - install.sh downloads /issue-it without git (git is never called): one `curl -fsSL` of main's tarball, input
#     closed, unpacked with tar. No curl: "couldn't check (curl is needed to download it)." A download or unpack that
#     ends non-zero is never used: nothing in it is run, and what was installed stays as it was. install.ps1 runs /issue-it's installer without the session's
#     ISSUE_IT_OVERWRITE / ISSUE_IT_CHECK (the session keeps both), with -NonInteractive and its input closed, with the
#     program the step itself runs in (never a hard-coded pwsh).
#   - A failed check is never reported as current (current, up to date, up-to-date, in any case), whatever its exit
#     code. A reason passed on in the line, and the names of files changed by hand, have no control characters (C0, DEL,
#     C1) or escape sequences (CSI and two-character ones); a reason is one line and at most 200 characters, cut with
#     "..." on a whole character. The cleaning works on any bytes, whatever the person's locale.
#   - Nothing reaches stderr from the step: an unreadable VERSION, a mktemp that fails. A temporary folder that can't
#     be made is said as such (install.ps1 too), never as a failed download. install.ps1 reads exit codes itself, even
#     with $PSNativeCommandUseErrorActionPreference on in the calling session.
#   - make-it.md's update step, README.md, docs/WINDOWS-SETUP.md, both installers' headers and "update
#     later" lines say so (tripwires for wording, not proof of behaviour).
# How: every installer run gets a throwaway HOME (and USERPROFILE, TMPDIR), recording stand-ins for launchctl,
# crontab, claude, systemctl and schtasks first on PATH (each must never be called), a pass-through mktemp that
# puts a template-less call in TMPDIR as GNU's does (macOS's does not), stand-ins for git and curl (no
# network: a clone or tarball of sealmindset/issue-it or sealmindset/make-it is served from a local tree), and a
# stand-in /issue-it installer through MAKEIT_ISSUE_IT_SRC whose exit codes each case decides (SI_* variables). Part
# "real" runs the real /issue-it installer from ISSUE_IT_SRC (skipped loudly without it; a failure in CI). The
# PowerShell twin runs under pwsh (skipped loudly without it; a failure in CI); its normal-run hooks ("psflow") are run
# from install.ps1's own AST with the Windows setup steps stubbed, so no Windows setup ever runs here.
# Usage: test-update-installs-issue-it.sh [ROOT [PART...]]   PARTs: action normal download ps psflow real text
#   (default: all of them). ONLY=<words> runs only the cases whose name holds those words. With no ROOT it checks
#   this repo, then runs each planted-fault control: a copy of the repo (ROOT = that copy) with one fault planted
#   must fail with the named line.
set -uo pipefail
export LC_ALL=C LANG=C   # the test's own text tools work on bytes: some lines here hold bytes that are not UTF-8
root="$(cd "$(dirname "$0")/.." && pwd)"; SELF="$root/scripts/$(basename "$0")"
NOROOT=0; [ $# -eq 0 ] && NOROOT=1
R="$(cd "${1:-$root}" && pwd)"
[ $# -gt 0 ] && shift
PARTS=" ${*:-action normal download ps psflow real text} "
part() { case "$PARTS" in *" $1 "*) return 0 ;; esac; return 1; }
only() { [ -z "${ONLY:-}" ] && return 0; case "$1" in *"$ONLY"*) return 0 ;; esac; return 1; }
fail=0
ok()  { echo "ok   $1"; }
nbad=0
bad() { echo "FAIL $1"; fail=1; nbad=$((nbad + 1)); }
passed() { [ "$nbad" = "$1" ] && ok "$2"; }   # passed MARK NAME: ok when nothing failed since MARK
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
exec 4>&2 2>"$T/test-stderr"   # anything the test itself writes to stderr is a failure (shown at the end)
command -v pwsh >/dev/null 2>&1 && HAVE_PWSH=1 || HAVE_PWSH=0
REAL_GIT="$(command -v git || echo /usr/bin/git)"; REAL_MKTEMP="$(command -v mktemp)"
SI="$T/si"; SILOG="$T/si.log"; RECLOG="$T/rec.log"; GITLOG="$T/git.log"; CURLLOG="$T/curl.log"
mkdir -p "$T/rec" "$T/mk" "$T/net" "$T/netc" "$T/cwd" "$T/tmp" "$T/empty-src" "$T/homes"
printf 'y\ny\ny\n' > "$T/answers"

# --- stand-ins -------------------------------------------------------------------------------------------------
for p in launchctl crontab claude systemctl schtasks; do
  printf '#!/bin/sh\necho "$(basename "$0") $*" >> "${SI_RECLOG:-/dev/null}"\nexit 0\n' > "$T/rec/$p"; chmod +x "$T/rec/$p"
done
mkdir -p "$SI/commands" "$SI/support/scripts" "$SI/support/references"
echo 0.13.0 > "$SI/VERSION"
echo "stand-in /issue-it command" > "$SI/commands/issue-it.md"
echo "# stand-in changelog" > "$SI/CHANGELOG.md"
echo "stand-in reference" > "$SI/support/references/low-risk.md"
for s in issue.py lessons.py; do   # tripwires: either one run at all is a failure
  printf 'import os, sys\nwith open(os.environ.get("SI_LOG") or os.devnull, "a") as f:\n    f.write("ran %%s %%s\\n" %% (os.path.basename(__file__), " ".join(sys.argv[1:])))\n' > "$SI/support/scripts/$s"
done
cat > "$SI/install.sh" <<'EOF'
#!/usr/bin/env bash
# Stand-in for /issue-it's install.sh (scripts/test-update-installs-issue-it.sh): the real one's arguments, exit codes,
# stdout and stderr, and the files it writes; each outcome is decided by SI_* variables. Every call is logged.
log="${SI_LOG:-/dev/null}"
mode=install
for a in "$@"; do
  case "$a" in
    --check) mode=check ;;
    --overwrite) mode=install-overwrite ;;
    *) echo "call mode=refused args=[$*] overwrite_env=[${ISSUE_IT_OVERWRITE:-}] check_env=[${ISSUE_IT_CHECK:-}] stdin=-" >> "$log"
       echo "issue-it: unknown argument '$a' (known: --overwrite, --check). Nothing was changed." >&2; exit 1 ;;
  esac
done
if IFS= read -r line 2>/dev/null; then stdin="got:$line"; else stdin=none; fi
echo "call mode=$mode args=[$*] overwrite_env=[${ISSUE_IT_OVERWRITE:-}] check_env=[${ISSUE_IT_CHECK:-}] stdin=$stdin" >> "$log"
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
C="$HOME/.claude"; SUP="$C/issue-it-support"; CMD="$C/commands/issue-it.md"
ver="$(tr -d '[:space:]' < "$here/VERSION")"
have=none; [ -f "$SUP/VERSION" ] && have="$(tr -d '[:space:]' < "$SUP/VERSION")"
if [ "$mode" = check ]; then
  if [ "$(grep -c 'mode=check' "$log")" -le 1 ]; then rc="${SI_CHECK1:-0}"; else rc="${SI_CHECK2:-0}"; fi
  case "$rc" in
    0) echo "/issue-it $have is up to date: every installed file matches the latest." ;;
    2) echo "Update available: installed $have, latest $ver. 1 installed files are missing or differ from the latest:"
       echo "  commands/issue-it.md" ;;
    *) [ -z "${SI_CHECK_OUT:-}" ] || echo "$SI_CHECK_OUT"; [ -z "${SI_CHECK_ERR:-}" ] || echo "$SI_CHECK_ERR" >&2 ;;
  esac
  exit "$rc"
fi
case "${SI_INSTALL:-0}" in
  0) if [ -f "$SUP/VERSION" ]; then before="$have"; elif [ -e "$SUP" ]; then before=unknown; else before=none; fi
     mkdir -p "$C/commands" "$SUP/scripts"
     cp "$here/commands/issue-it.md" "$CMD"; cp "$here"/support/scripts/*.py "$SUP/scripts/"; cp "$here/VERSION" "$SUP/VERSION"
     echo "Installed /issue-it $before -> $ver: ~/.claude/commands/issue-it.md and ~/.claude/issue-it-support/ (your config in ~/.claude/issue-it/ was not touched). Restart Claude Code, then run /issue-it watch <owner/repo> and /issue-it on. The background job stays off until you turn it on." ;;
  hand) echo "issue-it: not installed, because these files were changed or added after it was installed:" >&2
        printf '%s\n' "$SI_CHANGED" | tr '|' '\n' | sed 's/^/  /' >&2
        echo "Nothing was changed. Copy them somewhere if you want to keep them, then run: bash install.sh --overwrite" >&2
        exit 1 ;;
  *) [ -z "${SI_INSTALL_ERR:-}" ] || echo "$SI_INSTALL_ERR" >&2; exit "$SI_INSTALL" ;;
esac
EOF
chmod 644 "$SI/install.sh"   # run with bash, as the step must
cat > "$SI/install.ps1" <<'EOF'
# Stand-in for /issue-it's install.ps1 (scripts/test-update-installs-issue-it.sh): the real one's arguments, exit codes,
# output (Write-Host) and files; each outcome is decided by SI_* variables. Every call is logged.
function L($t) { if ($env:SI_LOG) { Add-Content -LiteralPath $env:SI_LOG -Value $t } }
$mode = "install"
foreach ($a in $args) {
    if ($a -eq "--check") { $mode = "check" } elseif ($a -eq "--overwrite") { $mode = "install-overwrite" }
    else { L "call mode=refused args=[$($args -join ' ')] overwrite_env=[$env:ISSUE_IT_OVERWRITE] check_env=[$env:ISSUE_IT_CHECK] stdin=-"
           Write-Host "issue-it: unknown argument '$a' (known: --overwrite, --check). Nothing was changed."; exit 1 }
}
if ($env:ISSUE_IT_CHECK -eq "1") { $mode = "check" }
if ($mode -eq "install" -and $env:ISSUE_IT_OVERWRITE -eq "1") { $mode = "install-overwrite" }
# a question: refused when it was started with -NonInteractive; then its input read to the end (closed input: none, at once)
$prompt = try { $null = Read-Host "stand-in question"; "answered" } catch { "refused" }
$sw = [Diagnostics.Stopwatch]::StartNew(); $in = [Console]::In.ReadToEnd(); $ms = $sw.ElapsedMilliseconds
$stdin = if ($in) { "got:" + (($in -split "`n")[0]) } else { "none" }
L "call mode=$mode args=[$($args -join ' ')] overwrite_env=[$env:ISSUE_IT_OVERWRITE] check_env=[$env:ISSUE_IT_CHECK] stdin=$stdin prompt=$prompt read_ms=$ms"
$UserDir = if ($env:USERPROFILE) { $env:USERPROFILE } else { $HOME }
$C = Join-Path $UserDir ".claude"; $Sup = Join-Path $C "issue-it-support"; $Cmd = Join-Path (Join-Path $C "commands") "issue-it.md"
$ver = (Get-Content -LiteralPath (Join-Path $PSScriptRoot "VERSION") -Raw).Trim()
$verFile = Join-Path $Sup "VERSION"
$have = if (Test-Path -LiteralPath $verFile -PathType Leaf) { (Get-Content -LiteralPath $verFile -Raw).Trim() } else { "none" }
if ($mode -eq "check") {
    $n = @(Get-Content -LiteralPath $env:SI_LOG | Where-Object { $_ -match 'mode=check' }).Count
    $v = if ($n -le 1) { $env:SI_CHECK1 } else { $env:SI_CHECK2 }
    $rc = if ($v) { [int]$v } else { 0 }
    if ($rc -eq 0) { Write-Host "/issue-it $have is up to date: every installed file matches the latest." }
    elseif ($rc -eq 2) { Write-Host "Update available: installed $have, latest $ver. 1 installed files are missing or differ from the latest:"; Write-Host "  commands/issue-it.md" }
    else { if ($env:SI_CHECK_OUT) { Write-Host $env:SI_CHECK_OUT }; if ($env:SI_CHECK_ERR) { Write-Host $env:SI_CHECK_ERR } }
    exit $rc
}
$inst = if ($env:SI_INSTALL) { $env:SI_INSTALL } else { "0" }
if ($inst -eq "0") {
    $before = if (Test-Path -LiteralPath $verFile -PathType Leaf) { $have } elseif (Test-Path -LiteralPath $Sup) { "unknown" } else { "none" }
    New-Item -ItemType Directory -Force -Path (Join-Path $C "commands"), (Join-Path $Sup "scripts") | Out-Null
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot "commands/issue-it.md") -Destination $Cmd -Force
    Copy-Item -Path (Join-Path $PSScriptRoot "support/scripts/*") -Destination (Join-Path $Sup "scripts") -Force
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot "VERSION") -Destination $verFile -Force
    Write-Host "Installed /issue-it $before -> ${ver}: ~\.claude\commands\issue-it.md and ~\.claude\issue-it-support\ (your config in ~\.claude\issue-it\ was not touched). Restart Claude Code, then run /issue-it watch <owner/repo>. The background job (/issue-it on) is macOS only for now."
    exit 0
}
if ($inst -eq "hand") {
    Write-Host "issue-it: not installed, because these files were changed or added after it was installed:"
    $env:SI_CHANGED -split '\|' | ForEach-Object { Write-Host "  $_" }
    Write-Host "Nothing was changed. Copy them somewhere if you want to keep them, then run: .\install.ps1 --overwrite"
    exit 1
}
if ($env:SI_INSTALL_ERR) { Write-Host $env:SI_INSTALL_ERR }
exit ([int]$inst)
EOF
mkdir -p "$T/tarsrc"; cp -R "$SI" "$T/tarsrc/issue-it-main"
cat > "$T/net/git" <<'EOF'
#!/usr/bin/env bash
# stand-in git: a clone of sealmindset/issue-it or sealmindset/make-it is served from a local tree (no network);
# anything else goes to the real git. Every call is logged.
echo "git $*" >> "${SI_GITLOG:-/dev/null}"
url=""; dest=""; clone=0
for a in "$@"; do case "$a" in clone) clone=1 ;; https://github.com/*) url="$a" ;; esac; dest="$a"; done
if [ "$clone" = 1 ] && [ -n "$url" ]; then
  echo "dest $dest" >> "${SI_GITLOG:-/dev/null}"
  echo "prompt ${GIT_TERMINAL_PROMPT-unset} $url" >> "${SI_GITLOG:-/dev/null}"
  echo "ssh [${GIT_SSH_COMMAND-unset}] $url" >> "${SI_GITLOG:-/dev/null}"
  echo "gitssh [${GIT_SSH-unset}] $url" >> "${SI_GITLOG:-/dev/null}"
  case "$url" in
    *sealmindset/issue-it*)
      if [ -n "${SI_GIT_FAIL:-}" ]; then echo "fatal: unable to access '$url/': Could not resolve host: github.com" >&2; exit 128; fi
      mkdir -p "$dest" && cp -R "$SI_TREE/." "$dest/"; exit $? ;;
    *sealmindset/make-it*)
      mkdir -p "$dest/.claude" && cp -R "$SI_MAKEIT_TREE/.claude/commands" "$SI_MAKEIT_TREE/.claude/make-it" "$dest/.claude/" \
        && cp "$SI_MAKEIT_TREE/VERSION" "$SI_MAKEIT_TREE/CONTENT_MANIFEST" "$dest/"; exit $? ;;
  esac
fi
exec "$SI_REAL_GIT" "$@"
EOF
cat > "$T/netc/curl" <<'EOF'
#!/usr/bin/env bash
# stand-in curl: sealmindset/issue-it's main tarball is served from a local tree (SI_CURL_FAIL: it fails as offline;
# SI_CURL_BROKEN: what it serves is not an archive; SI_CURL_ARCHIVE: that file, with exit SI_CURL_EXIT); every other address fails the way an offline curl does. Every
# call is logged, with whether its input was closed (looked at, never read).
echo "curl $*" >> "${SI_CURLLOG:-/dev/null}"
if [ /dev/stdin -ef /dev/null ]; then echo "curlin closed" >> "${SI_CURLLOG:-/dev/null}"; else echo "curlin open" >> "${SI_CURLLOG:-/dev/null}"; fi
url=""; o=""; prev=""
for a in "$@"; do case "$prev" in -o|--output) o="$a" ;; esac; case "$a" in http*) url="$a" ;; esac; prev="$a"; done
if [ "$url" = "https://github.com/sealmindset/issue-it/archive/refs/heads/main.tar.gz" ] && [ -z "${SI_CURL_FAIL:-}" ]; then
  if [ -n "${SI_CURL_ARCHIVE:-}" ]; then   # this archive as it is, then exit SI_CURL_EXIT (0 when unset)
    if [ -n "$o" ]; then cat "$SI_CURL_ARCHIVE" > "$o"; else cat "$SI_CURL_ARCHIVE"; fi; exit "${SI_CURL_EXIT:-0}"
  fi
  if [ -n "${SI_CURL_BROKEN:-}" ]; then
    if [ -n "$o" ]; then echo "<html>not an archive</html>" > "$o"; else echo "<html>not an archive</html>"; fi; exit 0
  fi
  if [ -n "$o" ]; then tar -C "$SI_TARSRC" -czf "$o" issue-it-main; else tar -C "$SI_TARSRC" -czf - issue-it-main; fi
  exit $?
fi
echo "curl: (6) Could not resolve host: github.com" >&2
exit 6
EOF
cp "$T/netc/curl" "$T/net/curl"
mkdir -p "$T/netg"; ln -s "$T/net/git" "$T/netg/git"   # the stand-in git alone (with a PATH that has no curl)
# macOS's mktemp ignores TMPDIR when it is given no template (GNU's uses it): this one gives such a call a template
# in $TMPDIR and is otherwise the real one, so a file or folder a run leaves behind shows in $TMPDIR on both
cat > "$T/mk/mktemp" <<'EOF'
#!/usr/bin/env bash
t=0; for a in "$@"; do case "$a" in -*) ;; *) t=1 ;; esac; done
if [ "$t" = 0 ] && [ -n "${TMPDIR:-}" ]; then exec "$SI_REAL_MKTEMP" "$@" "${TMPDIR%/}/tmp.XXXXXXXXXX"; fi
exec "$SI_REAL_MKTEMP" "$@"
EOF
chmod +x "$T/net/git" "$T/net/curl" "$T/netc/curl" "$T/mk/mktemp"

# a PATH with everything on this one but NAME (git, pwsh): links to each program
farm() {  # farm DIR NAME
  local d f n IFS=:
  mkdir -p "$1"
  for d in $PATH; do
    [ -d "$d" ] || continue
    for f in "$d"/*; do
      n="${f##*/}"; [ "$n" = "$2" ] && continue
      [ -x "$f" ] && [ ! -d "$f" ] && [ ! -e "$1/$n" ] && ln -s "$f" "$1/$n"
    done
  done
}

# --- helpers ---------------------------------------------------------------------------------------------------
snap() {  # every name under $1 with its content's checksum (.git left out); "(none)" when it is not there
  [ -e "$1" ] || { echo "(none)"; return; }
  ( cd "$1" && find . -name .git -prune -o -print | LC_ALL=C sort | while IFS= read -r p; do
      if [ -L "$p" ]; then echo "L $p $(readlink "$p")"; elif [ -f "$p" ]; then echo "F $p $(cksum < "$p")"; else echo "D $p"; fi
    done )
}
# the home folder but pwsh's own startup cache, which pwsh writes, not the step: ~/.cache/powershell and
# ~/.local/share/powershell (and the bare folders above them); home_snap also leaves out /issue-it's own files
whole_home() {
  snap "$H" | grep -v -E -e '^[DFL] \./\.cache/powershell( |/|$)' -e '^[DFL] \./\.local/share/powershell( |/|$)' \
    -e '^D \./\.cache$' -e '^D \./\.local$' -e '^D \./\.local/share$'
}
home_snap() { whole_home | grep -v -e ' \./\.claude/commands/issue-it\.md$' -e ' \./\.claude/commands/issue-it\.md ' -e ' \./\.claude/issue-it-support'; }
new_home() {  # new_home SEED: a throwaway home with a made-up make-it install, settings and ~/.claude/issue-it/
  NH=$((${NH:-0} + 1)); H="$T/homes/h$NH"
  mkdir -p "$H/.claude/commands" "$H/.claude/make-it" "$H/.claude/issue-it/lessons" "$H/Library/LaunchAgents"
  echo 9.9.9 > "$H/.claude/make-it/VERSION"; echo "an old make-it command" > "$H/.claude/commands/make-it.md"
  echo '{"model":"opus","permissions":{"allow":["Bash(ls:*)"]}}' > "$H/.claude/settings.json"
  echo '{"repos":["me/app"],"permission":"restricted"}' > "$H/.claude/issue-it/config.json"
  echo '{"seen":[1,2,3]}' > "$H/.claude/issue-it/state.json"
  echo "a lesson" > "$H/.claude/issue-it/lessons/one.md"
  : > "$H/.gitconfig"   # every run's GIT_CONFIG_GLOBAL
  local seed="${1%%+*}" extra=""
  case "$1" in *+*) extra="${1#*+}" ;; esac
  case "$seed" in
    none) ;;
    none-noconfig) rm -rf "$H/.claude/issue-it" ;;
    cmd-only) echo "an old /issue-it command" > "$H/.claude/commands/issue-it.md" ;;
    sup-only) mkdir -p "$H/.claude/issue-it-support" ;;
    v*) echo "an old /issue-it command" > "$H/.claude/commands/issue-it.md"; mkdir -p "$H/.claude/issue-it-support/scripts"
        echo "${seed#v}" > "$H/.claude/issue-it-support/VERSION"; echo "print('old')" > "$H/.claude/issue-it-support/scripts/issue.py" ;;
  esac
  mkdir -p "$H/.claude/plugins"
  case "$extra" in
    plugin) printf '{\n  "version": 2,\n  "plugins": {\n    "frontend-design@claude-plugins-official": [\n      {"scope": "user", "version": "1.0.0"}\n    ],\n    "issue-it@sealmindset-issue-it": [\n      {"scope": "user", "installPath": "/x/issue-it", "version": "0.13.0"}\n    ]\n  }\n}\n' > "$H/.claude/plugins/installed_plugins.json" ;;
    otherplugins) printf '{\n  "version": 2,\n  "plugins": {\n    "issue-it-extra@somewhere": [\n      {"scope": "user"}\n    ],\n    "my-issue-it@elsewhere": [\n      {"scope": "user"}\n    ]\n  }\n}\n' > "$H/.claude/plugins/installed_plugins.json" ;;
    badplugins) echo 'this is not JSON at all' > "$H/.claude/plugins/installed_plugins.json" ;;
    *) rmdir "$H/.claude/plugins" ;;
  esac
}
before() {  # what must not change: the home folder (but /issue-it's own files), ~/.claude/issue-it/, the source
  HB="$(home_snap)"; IB="$(snap "$H/.claude/issue-it")"; SRCDIR="$1"; SB="$(snap "$1")"
}
# run HOW SRC [VAR=VALUE...]: one installer run in the home $H, under a time limit, with stdin the answers file on
# fd 3 (so what was read can be told); SRC "-" leaves MAKEIT_ISSUE_IT_SRC unset. Sets rc and LEFT; output in
# $T/out and $T/err.
run() {
  local how="$1" s="MAKEIT_ISSUE_IT_SRC=$2" path="$T/rec:${PATH_PRE:+$PATH_PRE:}$T/mk:$T/net:$PATH" pipe="" cmd
  CUR_SRC="$2"; [ "$2" = - ] && s="SI_NO_SRC=1"
  shift 2
  : > "$SILOG"; : > "$RECLOG"; : > "$GITLOG"; : > "$CURLLOG"; rm -rf "$T/tmp"; mkdir -p "$T/tmp"
  case "$how" in
    sh-action) cmd=(bash "$R/install.sh" issue-it) ;;
    sh-action-nogit) cmd=(bash "$R/install.sh" issue-it); path="$T/rec:$T/mk:$T/netc:$T/nogit" ;;
    sh-action-nocurl) cmd=(bash "$R/install.sh" issue-it); path="$T/rec:$T/mk:$T/netg:$T/nocurl" ;;
    sh-normal-nocurl) cmd=(bash "$R/install.sh"); path="$T/rec:$T/mk:$T/netg:$T/nocurl" ;;
    sh-pipe-action) cmd=(bash -s -- issue-it); pipe="$R/install.sh" ;;
    sh-normal) cmd=(bash "$R/install.sh") ;;
    sh-remote) cmd=(bash); pipe="$R/install.sh" ;;
    sh-check) cmd=(bash "$R/install.sh" check) ;;
    ps-action) cmd=(pwsh -NoProfile -NonInteractive -File "$R/install.ps1" issue-it) ;;
    # pwsh puts its own folder first on PATH, so a bare `pwsh` would still be found here: in this session the names
    # pwsh and powershell (with .exe) are stand-ins that log the call and fail, as on a Windows that has no such program
    ps-alt) cmd=("$T/altps/powershell" -NoProfile -NonInteractive -Command 'foreach ($c in "pwsh", "pwsh.exe", "powershell", "powershell.exe") { Set-Item -Path "function:global:$c" -Value { Add-Content -LiteralPath $env:SI_LOG -Value "call mode=by-name args=[$args]"; throw "there is no such program here (stand-in)" } }; & $env:SI_PS1 issue-it')
            path="$T/rec:$T/mk:$T/net:$T/nopwsh" ;;
    ps-iex) cmd=(pwsh -NoProfile -NonInteractive -Command '$env:MAKEIT_ACTION = "issue-it"; Get-Content -Raw -LiteralPath $env:SI_PS1 | Invoke-Expression; Write-Host "SESSION-ENV [$env:ISSUE_IT_OVERWRITE] [$env:ISSUE_IT_CHECK]"; Write-Host "SESSION-STILL-OPEN"') ;;
    # the same, in a session that turned on $PSNativeCommandUseErrorActionPreference (a profile setting, pwsh 7.3+)
    ps-iex-native) cmd=(pwsh -NoProfile -NonInteractive -Command '$PSNativeCommandUseErrorActionPreference = $true; $env:MAKEIT_ACTION = "issue-it"; Get-Content -Raw -LiteralPath $env:SI_PS1 | Invoke-Expression; Write-Host "SESSION-ENV [$env:ISSUE_IT_OVERWRITE] [$env:ISSUE_IT_CHECK]"; Write-Host "SESSION-STILL-OPEN"') ;;
    # Test-Path throws on /issue-it's installer, with escape sequences and a bell in its message: the step's catch
    ps-throw) cmd=(pwsh -NoProfile -NonInteractive -Command 'function global:Test-Path { if ("$args" -match "install\.ps1") { throw "the disk`e[31m went`a away" }; Microsoft.PowerShell.Management\Test-Path @args }; & $env:SI_PS1 issue-it') ;;
    psflow-*) cmd=(pwsh -NoProfile -NonInteractive -File "$T/flow.ps1" "$R/install.ps1" "${how#psflow-}") ;;
  esac
  set -- perl -e 'alarm shift; exec @ARGV or die "cannot run $ARGV[0]\n"' 180 \
    env -u MAKEIT_ISSUE_IT_SRC -u ISSUE_IT_OVERWRITE -u ISSUE_IT_CHECK -u MAKEIT_ACTION -u GIT_TERMINAL_PROMPT -u GIT_SSH_COMMAND -u GIT_SSH \
    -u NO_PROXY -u no_proxy HTTPS_PROXY=http://127.0.0.1:9 https_proxy=http://127.0.0.1:9 HTTP_PROXY=http://127.0.0.1:9 \
    http_proxy=http://127.0.0.1:9 ALL_PROXY=http://127.0.0.1:9 GIT_CONFIG_GLOBAL="$H/.gitconfig" GIT_CONFIG_NOSYSTEM=1 \
    HOME="$H" USERPROFILE="$H" TMPDIR="${TMP_OVERRIDE:-$T/tmp}" PATH="$path" LC_ALL=C LANG=C \
    SI_LOG="$SILOG" SI_RECLOG="$RECLOG" SI_GITLOG="$GITLOG" SI_CURLLOG="$CURLLOG" SI_REAL_GIT="$REAL_GIT" SI_REAL_MKTEMP="$REAL_MKTEMP" \
    SI_TREE="$SI" SI_TARSRC="$T/tarsrc" SI_MAKEIT_TREE="$R" SI_PS1="$R/install.ps1" "$s" "$@" "${cmd[@]}"
  exec 3<"$T/answers"
  if [ -n "$pipe" ]; then ( cd "$T/cwd" && cat "$pipe" | "$@" >"$T/out" 2>"$T/err" )
  else ( cd "$T/cwd" && "$@" <&3 >"$T/out" 2>"$T/err" ); fi
  rc=$?
  LEFT="$(cat <&3)"; exec 3<&-
}
seq_of() { grep '^call ' "$SILOG" | sed 's/.*mode=\([^ ]*\).*/\1/' | tr '\n' ' ' | sed 's/ $//'; }
# post NAME KIND LANG: the checks every run of the step must pass. KIND: action (the action on its own), iex (the
# same, run under irm | iex), normal (the end of a make-it install or update), flow (install.ps1's normal-run
# hooks). LANG: sh or ps. Sets LINE (the /issue-it: line, without its indent).
post() {
  local n="$1" kind="$2" lang="$3" lines raw last d
  if [ "$rc" = 142 ]; then bad "$n: still running after 180 s (it waited for something)"
  elif [ "$rc" != 0 ]; then bad "$n: exit $rc (the step always ends with success)"; fi
  lines="$(cat "$T/out" "$T/err" | grep -c '^[[:space:]]*/issue-it: ')"
  [ "$lines" = 1 ] || bad "$n: $lines lines start /issue-it: (exactly one wanted)"
  raw="$(grep '^[[:space:]]*/issue-it: ' "$T/out" | head -n 1)"
  LINE="$(printf '%s' "$raw" | sed 's/^[[:space:]]*//')"
  if [ "$lang" = sh ] && [ -n "$raw" ]; then case "$raw" in "  /issue-it: "*) ;; *) bad "$n: the /issue-it: line is not printed after the installer's two spaces: '$raw'" ;; esac; fi
  if [ "$kind" = iex ]; then
    [ "$(grep -v '^[[:space:]]*$' "$T/out" | tail -n 1)" = SESSION-STILL-OPEN ] || bad "$n: the action ended the PowerShell session (an exit, not a return)"
  elif [ -n "$LINE" ]; then
    last="$(grep -v '^[[:space:]]*$' "$T/out" | tail -n 1 | sed 's/^[[:space:]]*//')"
    [ "$last" = "$LINE" ] || bad "$n: the /issue-it: line is not the last line printed (the last is: $last)"
  fi
  [ ! -s "$RECLOG" ] || bad "$n: a program that turns things on was called: $(tr '\n' ';' < "$RECLOG")"
  [ "$(grep -c '^ran ' "$SILOG")" = 0 ] || bad "$n: ran issue.py or lessons.py: $(grep '^ran ' "$SILOG" | tr '\n' ';')"
  [ "$(grep -c -e 'mode=install-overwrite' -e 'overwrite_env=\[[^]]' "$SILOG")" = 0 ] || bad "$n: an overwrite flag was passed to /issue-it's installer"
  [ "$(grep -c 'check_env=\[[^]]' "$SILOG")" = 0 ] || bad "$n: ISSUE_IT_CHECK reached /issue-it's installer (it then only checks)"
  [ "$(grep -c 'mode=refused' "$SILOG")" = 0 ] || bad "$n: /issue-it's installer was given an argument it refuses: $(grep 'mode=refused' "$SILOG" | head -n 1)"
  if [ "$lang" = sh ]; then
    [ "$(grep 'mode=check' "$SILOG" | grep -vc 'args=\[--check\]')" = 0 ] || bad "$n: /issue-it's check was not run as install.sh --check"
  fi
  [ "$(grep -c 'stdin=got:' "$SILOG")" = 0 ] || bad "$n: /issue-it's installer was given the input (its input must be closed)"
  [ "$(grep -c 'prompt=answered' "$SILOG")" = 0 ] || bad "$n: /issue-it's installer could ask (it was not started with -NonInteractive)"
  [ "$(grep -cE 'read_ms=[0-9]{4,}' "$SILOG")" = 0 ] || bad "$n: /issue-it's installer waited on its input (it must be closed, so it returns at once)"
  [ "$(printf '%s' "$LINE" | LC_ALL=C grep -c '[[:cntrl:]]')" = 0 ] || bad "$n: the /issue-it: line holds control characters: $(printf '%s' "$LINE" | LC_ALL=C cat -v)"
  [ "$(printf '%s' "$LINE" | grep -cE '\[[0-9;]*m')" = 0 ] || bad "$n: the /issue-it: line holds what is left of a colour code: $LINE"
  [ "$(printf '%s' "$LINE" | grep -c $'\xc2[\x80-\x9f]')" = 0 ] || bad "$n: the /issue-it: line holds a C1 control character (U+0080 to U+009F): $(printf '%s' "$LINE" | cat -v)"
  [ "$(printf '%s' "$LINE" | grep -c $'\xef\xbf\xbd')" = 0 ] || bad "$n: the /issue-it: line holds a replacement character (a character was cut in half)"
  case "$LINE" in "/issue-it: couldn't "*)
    r="$(printf '%s' "$LINE" | sed -e 's/^\/issue-it: couldn.t check (//' -e 's/^\/issue-it: couldn.t [a-z]*: //' -e 's/)\.$//' -e 's/\.$//')"
    nch="$(printf '%s' "$r" | wc -c | tr -d ' ')"   # bytes; characters counted only when it could matter
    [ "$nch" -le 200 ] || nch="$(printf '%s' "$r" | python3 -I -c 'import sys; print(len(sys.stdin.buffer.read().decode("utf-8", "replace")))')"
    [ "$nch" -le 200 ] || bad "$n: the reason in the line is longer than 200 characters ($nch)" ;;
  esac
  if [ "$kind" = action ] && [ "$lang" = sh ] && [ -s "$T/err" ]; then
    bad "$n: printed on stderr: $(head -c 300 "$T/err" | cat -v | tr '\n' ' ')"
  fi
  [ "$(grep '^ssh \[' "$GITLOG" | grep -ciE 'stricthostkeychecking=(no|accept-new)|userknownhostsfile=/dev/null')" = 0 ] \
    || bad "$n: the clone's ssh command weakens host-key checking: $(grep '^ssh \[' "$GITLOG" | head -n 1)"
  if [ "$kind" = action ] && [ "$lang" = sh ] && [ "$LEFT" != "$(cat "$T/answers")" ]; then
    bad "$n: its input was read (a question was asked, or /issue-it's installer was given the input)"
  fi
  if [ "$kind" = action ] || [ "$kind" = iex ]; then
    [ "$(cat "$T/out" "$T/err" | grep -c '?')" = 0 ] || bad "$n: printed a question: $(cat "$T/out" "$T/err" | grep '?' | head -n 1)"
    d="$(diff <(printf '%s\n' "$HB") <(home_snap) | grep '^[<>]' | head -n 3 | tr '\n' ' ')"
    [ -z "$d" ] || bad "$n: changed something else in the home folder: $d"
  fi
  [ "$(snap "$H/.claude/issue-it")" = "$IB" ] || bad "$n: ~/.claude/issue-it/ changed"
  [ "$(snap "$SRCDIR")" = "$SB" ] || bad "$n: the source folder changed (MAKEIT_ISSUE_IT_SRC is used as it is)"
  [ -z "$(ls -A "$T/tmp")" ] || bad "$n: left something in the temporary folder: $(ls -A "$T/tmp" | tr '\n' ' ')"
  if [ "$CUR_SRC" != - ]; then
    [ "$(cat "$GITLOG" "$CURLLOG" | grep -c 'sealmindset/issue-it')" = 0 ] || bad "$n: downloaded although MAKEIT_ISSUE_IT_SRC was set"
  fi
}
expect() {  # expect NAME WANT: WANT is =<the exact line> or ~<an extended regular expression for it>
  local n="$1" w="$2"
  case "$w" in
    =*) [ "$LINE" = "${w#?}" ] || bad "$n: the line is '${LINE:0:300}', want '${w#?}'" ;;
    *) [ "$(printf '%s\n' "$LINE" | grep -cE -- "${w#?}")" = 1 ] || bad "$n: the line is '${LINE:0:300}', want one matching ${w#?}" ;;
  esac
  case "$LINE" in "/issue-it: couldn't check"*)
    [ "$(printf '%s\n' "$LINE" | grep -ciE 'current|up[ -]to[ -]date')" = 0 ] || bad "$n: a check that failed is reported with the words current or up to date: $LINE" ;;
  esac
}
# a_case HOW LANG NAME SEED SEQ WANT [VAR=VALUE...]: the action in a new home; @H@ in WANT and VALUEs is that home
a_case() {
  local how="$1" lang="$2" name="$3" seed="$4" seq="$5" want="$6" n x a=() b0="$nbad" ow="" ck=""
  shift 6
  for x in "$@"; do case "$x" in ISSUE_IT_OVERWRITE=*) ow="${x#*=}" ;; ISSUE_IT_CHECK=*) ck="${x#*=}" ;; esac; done
  only "$name" || return 0
  case "$lang" in sh) n="action [$name]" ;; *) n="ps [$name]" ;; esac
  new_home "$seed"; want="${want//@H@/$H}"
  for x in "SI_CASE=$name" "$@"; do a+=("${x//@H@/$H}"); done
  before "$SI"
  [ -z "${A_PRE:-}" ] || eval "$A_PRE"
  run "$how" "$SI" "${a[@]}"
  [ -z "${A_POST:-}" ] || eval "$A_POST"
  case "$how" in ps-iex*) post "$n" iex ps ;; *) post "$n" action "$lang" ;; esac
  expect "$n" "$want"
  [ "$(seq_of)" = "$seq" ] || bad "$n: /issue-it's installer ran as '$(seq_of)', want '$seq'"
  for x in ${A_WORDS:-}; do
    [ "$(printf '%s' "$LINE" | grep -cF -- "$x")" = 1 ] || bad "$n: the line lost '$x': $(printf '%s' "$LINE" | cat -v)"
  done
  if [ -n "${A_UTF8:-}" ]; then
    printf '%s' "$LINE" | iconv -f UTF-8 -t UTF-8 > /dev/null 2>&1 || bad "$n: the /issue-it: line is not valid UTF-8 (a character was cut in half)"
  fi
  case "$how" in ps-iex*)
    [ "$(grep -c "^SESSION-ENV \[$ow\] \[$ck\]\$" "$T/out")" = 1 ] \
      || bad "$n: after the step the session's ISSUE_IT_OVERWRITE and ISSUE_IT_CHECK are not what they were ([$ow] [$ck]): $(grep '^SESSION-ENV' "$T/out" | head -n 1)" ;;
  esac
  passed "$b0" "$n: $(printf '%s' "${LINE:0:300}" | cat -v)"
}
CHK_ERR="issue-it: could not download https://github.com/sealmindset/issue-it. Check the internet connection. Nothing was changed."
PLUGIN_LINE="=/issue-it: provided by a plugin (issue-it@sealmindset-issue-it); its marketplace keeps it current. Nothing changed."
COLOUR="$(printf 'checking github.com\n\033[1;31mcould not reach github.com\033[0m\a')"   # escape sequences and a bell
LONG="$(printf 'the disk is full %.0s' $(seq 1 1180))"                                     # one line of 20,060 characters
CURRENT_WORDS=("Already Up-to-date." "UP TO DATE" "is current")
UPTODATE="/issue-it 0.12.0 is up to date: every installed file matches the latest."
TABDEL=$'col1\tcol2\x7fend'                                   # a tab and DEL
ESC2M=$'one\eMtwo'; ESC2C=$'one\ectwo'                        # two-character escapes: ESC M (Fe) and ESC c (Fs)
C1=$'could not\xc2\x85 reach\xc2\x9b github.com'               # U+0085 and U+009B
EURO300="$(printf '\xe2\x82\xac%.0s' $(seq 1 300))"            # 300 three-byte characters
EMOJI300="$(printf '\xf0\x9f\x98\x80%.0s' $(seq 1 300))"       # 300 characters outside the basic plane
LATIN1=$'could not reach github.com (caf\xe9)'                 # a byte that is not UTF-8
U8="$(locale -a 2>/dev/null | grep -i -E '^(en_US|C)\.utf-?8$' | head -n 1)"
# hand-changed names: an escape sequence that colours and wipes the line, a carriage return, a C1 character
ODD_NAMES=$'@H@/.claude/issue-it-support/red\e[31mALERT\e[0m\e[2K.md|@H@/.claude/issue-it-support/cr\rOVERPRINT.md|@H@/.claude/issue-it-support/nel\xc2\x85NEXT.md'
ODD_WORDS="red ALERT .md cr OVERPRINT.md NEXT.md"

# --- Part action: install.sh issue-it, an exit-code table against the stand-in -------------------------------------
if part action; then
  for how in sh-action; do
  a_case $how sh "already current" v0.12.0 "check" "=/issue-it: already current (0.12.0)." SI_CHECK1=0
  a_case $how sh "already current, no VERSION file" cmd-only "check" "=/issue-it: already current (unknown)." SI_CHECK1=0
  a_case $how sh "not installed" none-noconfig "check install check" "=/issue-it: installed (0.13.0)." SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=0
  a_case $how sh "installed, an update there" v0.12.0 "check install check" "=/issue-it: updated (0.12.0 -> 0.13.0)." SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=0
  a_case $how sh "only its command file there" cmd-only "check install check" "=/issue-it: updated (unknown -> 0.13.0)." SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=0
  a_case $how sh "only its support folder there" sup-only "check install check" "=/issue-it: updated (unknown -> 0.13.0)." SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=0
  a_case $how sh "same version, files differ" v0.13.0 "check install check" "=/issue-it: updated (0.13.0 -> 0.13.0)." SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=0
  a_case $how sh "not installed, the second check still differs" none "check install check" "=/issue-it: couldn't install: its installer finished but its own check still reports a difference." SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=2
  a_case $how sh "installed, the second check still differs" v0.12.0 "check install check" "=/issue-it: couldn't update: its installer finished but its own check still reports a difference." SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=2
  a_case $how sh "not installed, its installer fails" none "check install" "~^/issue-it: couldn't install: .*could not download https://github\.com/sealmindset/issue-it.*\.$" SI_CHECK1=2 SI_INSTALL=1 SI_INSTALL_ERR="$CHK_ERR"
  a_case $how sh "installed, its installer fails" v0.12.0 "check install" "~^/issue-it: couldn't update: .*the disk is full \(stand-in 7f3a\).*\.$" SI_CHECK1=2 SI_INSTALL=1 SI_INSTALL_ERR="issue-it: the disk is full (stand-in 7f3a). Nothing was changed."
  a_case $how sh "its installer stops without a word" v0.12.0 "check install" "~^/issue-it: couldn't update: [^ ].*\.$" SI_CHECK1=2 SI_INSTALL=3
  a_case $how sh "files changed by hand" v0.12.0 "check install" "=/issue-it: not updated: these installed files were changed by hand and were left as they are: @H@/.claude/commands/issue-it.md, @H@/.claude/issue-it-support/scripts/issue.py." \
    SI_CHECK1=2 SI_INSTALL=hand "SI_CHANGED=@H@/.claude/commands/issue-it.md|@H@/.claude/issue-it-support/scripts/issue.py"
  a_case $how sh "the check fails (exit 1)" v0.12.0 "check" "~^/issue-it: couldn't check \(.*could not download https://github\.com/sealmindset/issue-it.*\)\.$" SI_CHECK1=1 SI_CHECK_ERR="$CHK_ERR"
  a_case $how sh "the check fails (exit 1) after printing up to date" v0.12.0 "check" "~^/issue-it: couldn't check \(.+\)\.$" SI_CHECK1=1 SI_CHECK_OUT="/issue-it 0.12.0 is up to date: every installed file matches the latest."
  a_case $how sh "the check stops with exit 3 and says nothing" v0.12.0 "check" "~^/issue-it: couldn't check \(.+\)\.$" SI_CHECK1=3
  for w in "${CURRENT_WORDS[@]}"; do
    a_case $how sh "the check fails (exit 1) after printing $w" v0.12.0 "check" "~^/issue-it: couldn't check \(.+\)\.$" SI_CHECK1=1 SI_CHECK_OUT="$w"
  done
  a_case $how sh "the check fails, printing colour codes" v0.12.0 "check" "~^/issue-it: couldn't check \(.*could not reach github\.com.*\)\.$" SI_CHECK1=1 SI_CHECK_OUT="$COLOUR"
  a_case $how sh "its installer fails, printing a 20,000-character line" v0.12.0 "check install" "~^/issue-it: couldn't update: the disk is full .*\.\.\.\.?$" SI_CHECK1=2 SI_INSTALL=1 SI_INSTALL_ERR="$LONG"
  a_case $how sh "the check stops with exit 3 after printing up to date" v0.12.0 "check" "~^/issue-it: couldn't check \(.+\)\.$" SI_CHECK1=3 SI_CHECK_OUT="$UPTODATE"
  A_PRE='chmod 000 "$H/.claude/issue-it-support/VERSION"'; A_POST='chmod 644 "$H/.claude/issue-it-support/VERSION"'
  a_case $how sh "its VERSION can't be read" v0.12.0 "check" "=/issue-it: already current (unknown)." SI_CHECK1=0
  A_PRE=""; A_POST=""
  a_case $how sh "the check fails, its reason holding a tab and DEL" v0.12.0 "check" "~^/issue-it: couldn't check \(col1 ?col2 ?end\)\.$" SI_CHECK1=1 SI_CHECK_OUT="$TABDEL"
  a_case $how sh "the check fails, its reason holding ESC M" v0.12.0 "check" "=/issue-it: couldn't check (onetwo)." SI_CHECK1=1 SI_CHECK_OUT="$ESC2M"
  a_case $how sh "the check fails, its reason holding ESC c" v0.12.0 "check" "=/issue-it: couldn't check (onetwo)." SI_CHECK1=1 SI_CHECK_OUT="$ESC2C"
  a_case $how sh "the check fails, its reason holding U+0085 and U+009B" v0.12.0 "check" "~^/issue-it: couldn't check \(could not ?reach ?github\.com\)\.$" SI_CHECK1=1 SI_CHECK_OUT="$C1"
  A_UTF8=1
  a_case $how sh "the check fails, a 300-character reason of a three-byte character" v0.12.0 "check" "~^/issue-it: couldn't check \(.*\.\.\.\)\.$" SI_CHECK1=1 SI_CHECK_OUT="$EURO300"
  A_UTF8=""
  A_WORDS="$ODD_WORDS"
  a_case $how sh "files with odd names changed by hand" v0.12.0 "check install" "~^/issue-it: not updated: these installed files were changed by hand and were left as they are: .+\.$" \
    SI_CHECK1=2 SI_INSTALL=hand "SI_CHANGED=$ODD_NAMES"
  A_WORDS=""
  if [ -n "$U8" ]; then
    A_WORDS="could not reach github.com caf"
    a_case $how sh "the check fails, its reason holding a byte that is not UTF-8, in a UTF-8 locale" v0.12.0 "check" "~^/issue-it: couldn't check \(could not reach github\.com \(caf.*\)\.$" \
      SI_CHECK1=1 SI_CHECK_OUT="$LATIN1" LANG="$U8" LC_ALL="$U8"
    A_WORDS=""
  else
    echo "SKIPPED  a reason that is not UTF-8 in a UTF-8 locale: no UTF-8 locale here -- NOT PROVEN on this machine"
    [ -z "${CI:-}" ] || bad "action: no UTF-8 locale, and CI is set: the cleaning under a UTF-8 locale went untested"
  fi
  a_case $how sh "no installer in MAKEIT_ISSUE_IT_SRC" v0.12.0 "" "~^/issue-it: couldn't .+" MAKEIT_ISSUE_IT_SRC="$T/empty-src"
  a_case $how sh "MAKEIT_ISSUE_IT_SRC is not there" v0.12.0 "" "~^/issue-it: couldn't .+" MAKEIT_ISSUE_IT_SRC="$T/no-such-folder"
  [ -e "$T/no-such-folder" ] && bad "action [MAKEIT_ISSUE_IT_SRC is not there]: the folder was made"
  a_case $how sh "a plugin provides it" v0.12.0+plugin "" "$PLUGIN_LINE" SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=0
  a_case $how sh "other plugins only" v0.12.0+otherplugins "check" "=/issue-it: already current (0.12.0)." SI_CHECK1=0
  a_case $how sh "a plugins file that is not JSON" v0.12.0+badplugins "check" "=/issue-it: already current (0.12.0)." SI_CHECK1=0
  done
  a_case sh-pipe-action sh "run as curl | bash -s -- issue-it" v0.12.0 "check install check" "=/issue-it: updated (0.12.0 -> 0.13.0)." SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=0
fi

# --- Part normal: the end of a make-it install or update, and check mode ------------------------------------------
n_case() {  # n_case NAME SRC WANT [VAR=VALUE...]: bash install.sh (make-it from this tree) in a home with an old make-it
  local name="$1" src="$2" want="$3" n="normal run [$1]" blk b0="$nbad"; shift 3
  only "$name" || return 0
  new_home v0.12.0; before "$SI"
  run sh-normal "$src" "SI_CASE=$name" "$@"
  post "$n" normal sh
  expect "$n" "$want"
  { [ "$(cat "$H/.claude/make-it/VERSION" 2>/dev/null)" = "$(cat "$R/VERSION")" ] && cmp -s "$H/.claude/commands/make-it.md" "$R/.claude/commands/make-it.md"; } \
    || bad "$n: make-it is not installed (the step must never fail or undo the make-it install)"
  grep -c '^Updated successfully' "$T/out" > /dev/null || bad "$n: the make-it update did not report success"
  blk="$(awk '/^  To update later:/{on=1; next} on' "$T/out" | grep -v '^[[:space:]]*/issue-it: ')"
  [ "$(printf '%s\n' "$blk" | grep -c '/issue-it')" -gt 0 ] || bad "$n: the 'To update later' lines don't say an update also installs /issue-it or brings it up to date"
  passed "$b0" "$n: make-it installed, then $LINE"
}
if part normal; then
  n_case "an update of make-it, /issue-it has an update" "$SI" "=/issue-it: updated (0.12.0 -> 0.13.0)." SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=0
  n_case "/issue-it's source holds no installer" "$T/empty-src" "~^/issue-it: couldn't .+"
  n_case "/issue-it's installer stops without a word" "$SI" "~^/issue-it: couldn't update: [^ ].*\.$" SI_CHECK1=2 SI_INSTALL=3
  if only "check mode"; then   # check changes nothing: no /issue-it step, nothing in the home folder, no download
    b0="$nbad"
    new_home v0.12.0; HALL="$(whole_home)"
    run sh-check "$SI" SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=0
    [ "$(cat "$T/out" "$T/err" | grep -c '/issue-it: ')" = 0 ] || bad "check mode: printed a /issue-it: line (check mode never runs the step)"
    [ ! -s "$SILOG" ] || bad "check mode: ran /issue-it's installer: $(seq_of)"
    [ "$(cat "$GITLOG" "$CURLLOG" | grep -c 'sealmindset/issue-it')" = 0 ] || bad "check mode: downloaded /issue-it"
    [ "$(whole_home)" = "$HALL" ] || bad "check mode: changed the home folder"
    [ ! -s "$RECLOG" ] || bad "check mode: a program that turns things on was called"
    [ "$rc" = 1 ] && [ "$(grep -c 'Could not check for updates' "$T/out")" = 1 ] || bad "check mode: offline, it should say it could not check and exit 1 (exit $rc)"
    passed "$b0" "check mode: no /issue-it step, nothing changed, nothing downloaded"
  fi
fi

# --- Part download: no MAKEIT_ISSUE_IT_SRC, so /issue-it's main is downloaded (stand-in git and curl) -------------
TARBALL="https://github.com/sealmindset/issue-it/archive/refs/heads/main.tar.gz"
DL_FAILED="=/issue-it: couldn't check (could not download https://github.com/sealmindset/issue-it; check the internet connection)."
web_only() {  # web_only NAME: git never called; curl called once, for main's tarball, with its input closed
  [ ! -s "$GITLOG" ] || bad "$1: git was called (the download of /issue-it never runs git): $(head -n 1 "$GITLOG")"
  local c; c="$(grep -c '^curl ' "$CURLLOG")"
  [ "$c" = 1 ] || bad "$1: curl was called $c times (once wanted, for main's tarball)"
  [ "$(grep '^curl ' "$CURLLOG" | grep -cF -- "$TARBALL")" = 1 ] || bad "$1: curl was not called with $TARBALL: $(grep '^curl ' "$CURLLOG" | head -n 1)"
  [ "$(grep -c '^curlin open' "$CURLLOG")" = 0 ] || bad "$1: curl was started with its input open (it must be closed)"
}
gone() {  # every folder a git clone was made into (make-it's own download) is gone again
  local d left=""
  while IFS= read -r d; do [ -e "$d" ] && left="$left $d"; done < <(sed -n 's/^dest //p' "$GITLOG")
  [ -z "$left" ] || bad "$1: a download folder was left behind:$left"
}
if part download; then
  name="with git there, downloads main's tarball with curl, never git"; n="download [$name]"
  if only "$name"; then
    b0="$nbad"
    new_home none; before "$SI"
    run sh-action - SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=0
    post "$n" action sh; expect "$n" "=/issue-it: installed (0.13.0)."
    web_only "$n"
    [ "$(seq_of)" = "check install check" ] || bad "$n: /issue-it's installer ran as '$(seq_of)'"
    passed "$b0" "$n"
  fi
  name="with git there, an update from main's tarball"; n="download [$name]"
  if only "$name"; then
    b0="$nbad"
    new_home v0.12.0; before "$SI"
    run sh-action - SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=0
    post "$n" action sh; expect "$n" "=/issue-it: updated (0.12.0 -> 0.13.0)."
    web_only "$n"
    [ "$(seq_of)" = "check install check" ] || bad "$n: /issue-it's installer ran as '$(seq_of)'"
    passed "$b0" "$n"
  fi
  [ -d "$T/nocurl" ] || { only "no curl" && farm "$T/nocurl" curl; }
  name="no curl on the computer"; n="download [$name]"
  if only "$name"; then
    b0="$nbad"
    [ -z "$(PATH="$T/nocurl" command -v curl)" ] || bad "$n: the PATH without curl still has curl"
    new_home v0.12.0; before "$SI"
    run sh-action-nocurl - SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=0
    post "$n" action sh; expect "$n" "=/issue-it: couldn't check (curl is needed to download it)."
    [ ! -s "$GITLOG" ] || bad "$n: git was called (the download of /issue-it never runs git): $(head -n 1 "$GITLOG")"
    [ ! -s "$SILOG" ] || bad "$n: ran an installer although nothing was downloaded"
    passed "$b0" "$n"
  fi
  name="no curl on the computer, a make-it update"; n="download [$name]"
  if only "$name"; then   # the make-it update itself (from this tree) still succeeds and exits 0
    b0="$nbad"
    new_home v0.12.0; before "$SI"
    run sh-normal-nocurl - SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=0
    post "$n" normal sh; expect "$n" "=/issue-it: couldn't check (curl is needed to download it)."
    { [ "$(cat "$H/.claude/make-it/VERSION" 2>/dev/null)" = "$(cat "$R/VERSION")" ] && cmp -s "$H/.claude/commands/make-it.md" "$R/.claude/commands/make-it.md"; } \
      || bad "$n: make-it is not installed (the step must never fail or undo the make-it install)"
    [ "$(grep -c 'sealmindset/issue-it' "$GITLOG")" = 0 ] || bad "$n: git was called for /issue-it"
    passed "$b0" "$n"
  fi
  name="a broken archive"; n="download [$name]"
  if only "$name"; then
    b0="$nbad"
    new_home v0.12.0; before "$SI"
    run sh-action - SI_CURL_BROKEN=1 SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=0
    post "$n" action sh; expect "$n" "$DL_FAILED"
    [ ! -s "$GITLOG" ] || bad "$n: git was called (the download of /issue-it never runs git): $(head -n 1 "$GITLOG")"
    [ ! -s "$SILOG" ] || bad "$n: ran an installer although nothing was unpacked"
    passed "$b0" "$n"
  fi
  name="mktemp fails, printing its own error"; n="download [$name]"
  if only "$name"; then
    b0="$nbad"
    mkdir -p "$T/failmk"
    printf '#!/bin/sh\necho "mktemp: failed to create directory via template: No space left on device" >&2\nexit 1\n' > "$T/failmk/mktemp"
    chmod +x "$T/failmk/mktemp"
    new_home none; before "$SI"
    PATH_PRE="$T/failmk" run sh-action - SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=0
    post "$n" action sh; expect "$n" "=/issue-it: couldn't check (no temporary folder could be made to download it)."
    [ ! -s "$GITLOG" ] && [ ! -s "$CURLLOG" ] || bad "$n: a download was tried"
    passed "$b0" "$n"
  fi
  name="without git, downloads main's tarball"; n="download [$name]"
  if only "$name"; then
    b0="$nbad"
    [ -d "$T/nogit" ] || farm "$T/nogit" git
    new_home none; before "$SI"
    run sh-action-nogit - SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=0 SI_CURL_SERVE=1
    post "$n" action sh; expect "$n" "=/issue-it: installed (0.13.0)."
    c="$(grep -c 'https://github.com/sealmindset/issue-it/archive/refs/heads/main.tar.gz' "$CURLLOG")"
    [ "$c" = 1 ] || bad "$n: downloaded main's tarball $c times"
    passed "$b0" "$n"
  fi
  name="no download possible"; n="download [$name]"
  if only "$name"; then
    b0="$nbad"
    new_home none; before "$SI"
    run sh-action - SI_CURL_FAIL=1 SI_GIT_FAIL=1 SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=0
    post "$n" action sh; expect "$n" "$DL_FAILED"
    [ ! -s "$GITLOG" ] || bad "$n: git was called (the download of /issue-it never runs git): $(head -n 1 "$GITLOG")"
    [ ! -s "$SILOG" ] || bad "$n: ran an installer although nothing was downloaded"
    passed "$b0" "$n"
  fi
  name="curl | bash update"; n="download [$name]"
  if only "$name"; then   # make-it and /issue-it both downloaded: each once, and neither download folder left
    new_home v0.12.0; before "$SI"
    run sh-remote - SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=0
    post "$n" normal sh; expect "$n" "=/issue-it: updated (0.12.0 -> 0.13.0)."
    [ "$(cat "$H/.claude/make-it/VERSION" 2>/dev/null)" = "$(cat "$R/VERSION")" ] || bad "$n: make-it is not installed"
    [ "$(grep '^git ' "$GITLOG" | grep -c 'clone.*sealmindset/make-it')" = 1 ] || bad "$n: make-it was not downloaded once"
    [ "$(grep -c 'sealmindset/issue-it' "$GITLOG")" = 0 ] || bad "$n: git was called for /issue-it: $(grep 'sealmindset/issue-it' "$GITLOG" | head -n 1)"
    [ "$(grep '^curl ' "$CURLLOG" | grep -cF -- "$TARBALL")" = 1 ] || bad "$n: downloaded main's tarball $(grep '^curl ' "$CURLLOG" | grep -cF -- "$TARBALL") times"
    gone "$n"
    passed "$b0" "$n"
  fi
fi

# --- Part ps / psflow: install.ps1 under pwsh --------------------------------------------------------------------
cat > "$T/flow.ps1" <<'PS'
# Runs install.ps1's own functions here, with the Windows setup steps stubbed (nothing of the Windows setup runs):
# skills = Update-SkillsOnly; final = the main try block after Show-FinalReport; check = check mode.
param([string]$Ps1, [string]$Mode)
$A = [System.Management.Automation.Language.Parser]::ParseFile($Ps1, [ref]$null, [ref]$null)
$top = $A.EndBlock.Statements
foreach ($s in $top) { if ($s -is [System.Management.Automation.Language.FunctionDefinitionAst]) { . ([scriptblock]::Create($s.Extent.Text)) } }
foreach ($s in $top) {
    if ($s -is [System.Management.Automation.Language.IfStatementAst]) { break }
    if ($s -is [System.Management.Automation.Language.AssignmentStatementAst]) { . ([scriptblock]::Create($s.Extent.Text)) }
}
function Install-MakeItSkills($state) { Write-Host "STUB: make-it's skills installed"; return $state }
function Run-Text($stmts) { . ([scriptblock]::Create((@($stmts | ForEach-Object { $_.Extent.Text }) -join "`n"))) }
switch ($Mode) {
    "skills" { Update-SkillsOnly }
    "final" {
        function Install-Software($state) { return $state }
        function Configure-GitBash($state) { return $state }
        function Install-ClaudeCode($state) { return $state }
        function Configure-AzureAuth($state) { return $state }
        function Verify-Setup($state) { return $true }
        function Show-FinalReport($allGood) { Write-Host "STUB: the final report" }
        $state = [PSCustomObject]@{ completed = @() }
        $try = @($top | Where-Object { $_ -is [System.Management.Automation.Language.TryStatementAst] -and $_.Extent.Text -match 'Show-FinalReport' })[-1]
        Run-Text (@($try.Body.Statements) + @($top | Where-Object { $_.Extent.StartOffset -gt $try.Extent.EndOffset }))
    }
    "check" {
        function Check-Update { Write-Host "STUB: the check"; return 0 }
        $if = @($top | Where-Object { $_ -is [System.Management.Automation.Language.IfStatementAst] -and $_.Clauses[0].Item1.Extent.Text -match '-eq "check"' })[0]
        Run-Text $if.Clauses[0].Item2.Statements
    }
}
PS
WIN=" Its background check is macOS only for now."
if part ps || part psflow; then
  if [ "$HAVE_PWSH" = 0 ]; then
    echo "SKIPPED  install.ps1's /issue-it step: pwsh is not installed here -- NOT PROVEN on this machine"
    [ -z "${CI:-}" ] || bad "ps: pwsh is missing, and CI is set: install.ps1's /issue-it step went untested"
  fi
fi
if part ps && [ "$HAVE_PWSH" = 1 ]; then
  a_case ps-action ps "not installed" none-noconfig "check install check" "=/issue-it: installed (0.13.0).$WIN" SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=0
  a_case ps-action ps "installed, an update there" v0.12.0 "check install check" "=/issue-it: updated (0.12.0 -> 0.13.0).$WIN" SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=0
  a_case ps-action ps "already current" v0.12.0 "check" "=/issue-it: already current (0.12.0)." SI_CHECK1=0
  a_case ps-action ps "installed, the second check still differs" v0.12.0 "check install check" "=/issue-it: couldn't update: its installer finished but its own check still reports a difference." SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=2
  a_case ps-action ps "the check fails (exit 1) after printing up to date" v0.12.0 "check" "~^/issue-it: couldn't check \(.+\)\.$" SI_CHECK1=1 SI_CHECK_OUT="/issue-it 0.12.0 is up to date: every installed file matches the latest."
  a_case ps-action ps "files changed by hand" v0.12.0 "check install" "=/issue-it: not updated: these installed files were changed by hand and were left as they are: @H@/.claude/commands/issue-it.md, @H@/.claude/issue-it-support/scripts/issue.py." \
    SI_CHECK1=2 SI_INSTALL=hand "SI_CHANGED=@H@/.claude/commands/issue-it.md|@H@/.claude/issue-it-support/scripts/issue.py"
  a_case ps-action ps "no installer in MAKEIT_ISSUE_IT_SRC" v0.12.0 "" "~^/issue-it: couldn't .+" MAKEIT_ISSUE_IT_SRC="$T/empty-src"
  a_case ps-action ps "a plugin provides it" v0.12.0+plugin "" "$PLUGIN_LINE" SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=0
  a_case ps-action ps "other plugins only" v0.12.0+otherplugins "check" "=/issue-it: already current (0.12.0)." SI_CHECK1=0
  a_case ps-action ps "only its support folder there" sup-only "check install check" "=/issue-it: updated (unknown -> 0.13.0).$WIN" SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=0
  a_case ps-action ps "the check stops with exit 3" v0.12.0 "check" "~^/issue-it: couldn't check \(.+\)\.$" SI_CHECK1=3
  a_case ps-action ps "the check stops with exit 127" v0.12.0 "check" "~^/issue-it: couldn't check \(.+\)\.$" SI_CHECK1=127
  for w in "${CURRENT_WORDS[@]}"; do
    a_case ps-action ps "the check fails (exit 1) after printing $w" v0.12.0 "check" "~^/issue-it: couldn't check \(.+\)\.$" SI_CHECK1=1 SI_CHECK_OUT="$w"
  done
  a_case ps-action ps "the check fails, printing colour codes" v0.12.0 "check" "~^/issue-it: couldn't check \(.*could not reach github\.com.*\)\.$" SI_CHECK1=1 SI_CHECK_OUT="$COLOUR"
  a_case ps-action ps "its installer fails, printing a 20,000-character line" v0.12.0 "check install" "~^/issue-it: couldn't update: the disk is full .*\.\.\.\.?$" SI_CHECK1=2 SI_INSTALL=1 SI_INSTALL_ERR="$LONG"
  # the child is started with the program the step runs in: here pwsh under another name, and no pwsh on PATH
  if only "under another name"; then
    [ -d "$T/nopwsh" ] || farm "$T/nopwsh" pwsh
    mkdir -p "$T/altps"; ln -sf "$(command -v pwsh)" "$T/altps/powershell"
    [ -z "$(PATH="$T/nopwsh" command -v pwsh)" ] || bad "ps: the PATH without pwsh still has pwsh"
  fi
  a_case ps-alt ps "run by PowerShell under another name, no pwsh on PATH" v0.12.0 "check install check" "=/issue-it: updated (0.12.0 -> 0.13.0).$WIN" SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=0
  a_case ps-action ps "the check stops with exit 3 after printing up to date" v0.12.0 "check" "~^/issue-it: couldn't check \(.+\)\.$" SI_CHECK1=3 SI_CHECK_OUT="$UPTODATE"
  a_case ps-action ps "the check fails, its reason holding a tab and DEL" v0.12.0 "check" "~^/issue-it: couldn't check \(col1 ?col2 ?end\)\.$" SI_CHECK1=1 SI_CHECK_OUT="$TABDEL"
  a_case ps-action ps "the check fails, its reason holding ESC M" v0.12.0 "check" "=/issue-it: couldn't check (onetwo)." SI_CHECK1=1 SI_CHECK_OUT="$ESC2M"
  a_case ps-action ps "the check fails, its reason holding ESC c" v0.12.0 "check" "=/issue-it: couldn't check (onetwo)." SI_CHECK1=1 SI_CHECK_OUT="$ESC2C"
  a_case ps-action ps "the check fails, its reason holding U+0085 and U+009B" v0.12.0 "check" "~^/issue-it: couldn't check \(could not ?reach ?github\.com\)\.$" SI_CHECK1=1 SI_CHECK_OUT="$C1"
  A_UTF8=1
  a_case ps-action ps "the check fails, a 300-character reason of a character outside the basic plane" v0.12.0 "check" "~^/issue-it: couldn't check \(.*\.\.\.\)\.$" SI_CHECK1=1 SI_CHECK_OUT="$EMOJI300"
  A_UTF8=""
  A_WORDS="$ODD_WORDS"
  a_case ps-action ps "files with odd names changed by hand" v0.12.0 "check install" "~^/issue-it: not updated: these installed files were changed by hand and were left as they are: .+\.$" \
    SI_CHECK1=2 SI_INSTALL=hand "SI_CHANGED=$ODD_NAMES"
  A_WORDS=""
  a_case ps-throw ps "an error with escape sequences reaches the step's catch" v0.12.0 "" "=/issue-it: couldn't check (the disk went away)." SI_CHECK1=0
  # the temporary folder can't be made (read-only): said as such, nothing downloaded (dead proxy, offline stand-ins)
  name="the temporary folder can't be made"
  if only "$name"; then
    mkdir -p "$T/ro-tmp"; chmod 555 "$T/ro-tmp"
    TMP_OVERRIDE="$T/ro-tmp/"
    b0="$nbad"; n="ps [$name]"
    new_home v0.12.0; before "$SI"
    run ps-action - SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=0
    TMP_OVERRIDE=""
    post "$n" action ps; expect "$n" "=/issue-it: couldn't check (no temporary folder could be made to download it)."
    [ ! -s "$GITLOG" ] && [ ! -s "$CURLLOG" ] && [ ! -s "$SILOG" ] || bad "$n: something was downloaded or run"
    chmod 755 "$T/ro-tmp"; [ -z "$(ls -A "$T/ro-tmp")" ] || bad "$n: left something in the temporary folder"
    passed "$b0" "$n: $LINE"
  fi
  # $PSNativeCommandUseErrorActionPreference (pwsh 7.3 and later) on in the calling session
  only "native-command errors on" && PSV="$(pwsh -NoProfile -NonInteractive -Command '$PSVersionTable.PSVersion.Major * 100 + $PSVersionTable.PSVersion.Minor' 2>/dev/null | tr -d '[:space:]')"
  if ! only "native-command errors on"; then :
  elif [ "${PSV:-0}" -ge 703 ] 2>/dev/null; then
    a_case ps-iex-native ps "native-command errors on, the check fails (exit 1)" v0.12.0 "check" "~^/issue-it: couldn't check \(.*could not download https://github\.com/sealmindset/issue-it.*\)\.$" SI_CHECK1=1 SI_CHECK_ERR="$CHK_ERR"
    a_case ps-iex-native ps "native-command errors on, its installer fails (exit 1)" v0.12.0 "check install" "~^/issue-it: couldn't update: .*could not download https://github\.com/sealmindset/issue-it.*\.$" SI_CHECK1=2 SI_INSTALL=1 SI_INSTALL_ERR="$CHK_ERR"
    a_case ps-iex-native ps "native-command errors on, an update there" v0.12.0 "check install check" "=/issue-it: updated (0.12.0 -> 0.13.0).$WIN" SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=0
  else
    echo "SKIPPED  install.ps1 with \$PSNativeCommandUseErrorActionPreference on: pwsh here is older than 7.3 ($PSV) -- NOT PROVEN on this machine"
    [ -z "${CI:-}" ] || bad "ps: pwsh older than 7.3 in CI: \$PSNativeCommandUseErrorActionPreference went untested"
  fi
  a_case ps-iex ps "run as irm | iex with MAKEIT_ACTION" v0.12.0 "check install check" "=/issue-it: updated (0.12.0 -> 0.13.0).$WIN" SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=0
  # a person's leftover ISSUE_IT_OVERWRITE / ISSUE_IT_CHECK: /issue-it's installer sees neither, the session keeps both
  a_case ps-iex ps "a leftover ISSUE_IT_OVERWRITE and ISSUE_IT_CHECK in the session" none-noconfig "check install check" "=/issue-it: installed (0.13.0).$WIN" \
    SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=0 ISSUE_IT_OVERWRITE=1 ISSUE_IT_CHECK=1
fi
if part psflow && [ "$HAVE_PWSH" = 1 ]; then
  name="Update-SkillsOnly"; n="psflow [$name]"
  if only "$name"; then
    b0="$nbad"
    new_home v0.12.0; before "$SI"; run psflow-skills "$SI" SI_CHECK1=0
    post "$n" flow ps; expect "$n" "=/issue-it: already current (0.12.0)."
    a="$(grep -n 'Restart Claude Code for changes to take effect' "$T/out" | head -n 1 | cut -d: -f1)"; b="$(grep -n '/issue-it: ' "$T/out" | head -n 1 | cut -d: -f1)"
    [ -n "$a" ] && [ -n "$b" ] && [ "$b" -gt "$a" ] || bad "$n: the /issue-it: line does not come after Update-SkillsOnly's last lines"
    passed "$b0" "$n"
  fi
  name="after the final report"; n="psflow [$name]"
  if only "$name"; then
    b0="$nbad"
    new_home v0.12.0; before "$SI"; run psflow-final "$SI" SI_CHECK1=0
    post "$n" flow ps; expect "$n" "=/issue-it: already current (0.12.0)."
    a="$(grep -n 'STUB: the final report' "$T/out" | head -n 1 | cut -d: -f1)"; b="$(grep -n '/issue-it: ' "$T/out" | head -n 1 | cut -d: -f1)"
    [ -n "$a" ] && [ -n "$b" ] && [ "$b" -gt "$a" ] || bad "$n: the /issue-it: line does not come after Show-FinalReport"
    passed "$b0" "$n"
  fi
  name="check mode"; n="psflow [$name]"
  if only "$name"; then
    b0="$nbad"
    new_home v0.12.0; HALL="$(whole_home)"; run psflow-check "$SI" SI_CHECK1=2 SI_INSTALL=0 SI_CHECK2=0
    [ "$(grep -c 'check_exit=0' "$T/out")" = 1 ] || bad "$n: check mode did not run (exit $rc): $(tail -n 3 "$T/err" | tr '\n' ' ')"
    [ "$(cat "$T/out" "$T/err" | grep -c '/issue-it: ')" = 0 ] && [ ! -s "$SILOG" ] && [ "$(whole_home)" = "$HALL" ] \
      || bad "$n: check mode ran /issue-it's installer or changed the home folder ($(seq_of))"
    passed "$b0" "$n"
  fi
fi

# --- Part real: the real /issue-it installer, from ISSUE_IT_SRC ----------------------------------------------------
if part real; then
  if [ -z "${ISSUE_IT_SRC:-}" ]; then
    echo "SKIPPED  the real /issue-it installer: ISSUE_IT_SRC is not set (a checkout of sealmindset/issue-it) -- NOT PROVEN on this machine"
    [ -z "${CI:-}" ] || bad "real: no ISSUE_IT_SRC, and CI is set: the workflow fetches /issue-it and sets it"
  elif [ ! -f "$ISSUE_IT_SRC/install.sh" ] || [ ! -f "$ISSUE_IT_SRC/VERSION" ]; then
    bad "real: ISSUE_IT_SRC=$ISSUE_IT_SRC holds no install.sh or VERSION: not a checkout of /issue-it"
  else
    RV="$(tr -d '[:space:]' < "$ISSUE_IT_SRC/VERSION")"
    real_run() {  # real_run NAME HOW WANT
      local n="real [$1]" b0="$nbad"
      before "$ISSUE_IT_SRC"; run "$2" "$ISSUE_IT_SRC"
      post "$n" action "${2%%-*}"; expect "$n" "$3"
      passed "$b0" "$n: $(printf '%s' "$LINE" | cat -v)"
    }
    new_home none
    real_run "first run installs it" sh-action "=/issue-it: installed ($RV)."
    [ -f "$H/.claude/commands/issue-it.md" ] && [ -f "$H/.claude/issue-it-support/VERSION" ] || bad "real [first run installs it]: ~/.claude/commands/issue-it.md or ~/.claude/issue-it-support/ is not there"
    [ -z "$(ls -A "$H/Library/LaunchAgents")" ] || bad "real [first run installs it]: something was put in ~/Library/LaunchAgents"
    real_run "a second run" sh-action "=/issue-it: already current ($RV)."
    py="$H/.claude/issue-it-support/scripts/issue.py"
    if [ -f "$py" ]; then
      echo "# changed by hand" >> "$py"; kept="$(cksum < "$py")"
      real_run "a file changed by hand" sh-action "=/issue-it: not updated: these installed files were changed by hand and were left as they are: $py."
      [ "$(cksum < "$py")" = "$kept" ] || bad "real [a file changed by hand]: the changed file was not left as it is"
      sup="$H/.claude/issue-it-support"
      printf 'x' > "$sup/$(printf 'red\033[31mALERT\033[0m\033[2K.md')"; printf 'x' > "$sup/$(printf 'cr\rOVERPRINT.md')"
      printf 'x' > "$sup/$(printf 'nel\302\205NEXT.md')"
      real_run "files with odd names added by hand" sh-action "~^/issue-it: not updated: these installed files were changed by hand and were left as they are: .+\.$"
      for x in $ODD_WORDS; do
        [ "$(printf '%s' "$LINE" | grep -cF -- "$x")" = 1 ] || bad "real [files with odd names added by hand]: the line lost '$x': $(printf '%s' "$LINE" | cat -v)"
      done
    else bad "real: the installed copy has no issue-it-support/scripts/issue.py"; fi
    if [ "$HAVE_PWSH" = 1 ]; then
      new_home none
      real_run "install.ps1, first run" ps-action "=/issue-it: installed ($RV).$WIN"
      real_run "install.ps1, a second run" ps-action "=/issue-it: already current ($RV)."
    fi
    # A13: the real tree's archive as GitHub serves it (sorted, under issue-it-main/), whole and cut. Its install.sh
    # logs each run to SI_LOG first ("unpacked-ran"), so a run of anything unpacked shows.
    mkdir -p "$T/arc"
    python3 -I - "$ISSUE_IT_SRC" "$T/arc" <<'PY' || bad "real: the test archives could not be made"
import gzip, io, os, sys, tarfile
src, out = sys.argv[1], sys.argv[2]
files = []
for root, dirs, fs in os.walk(src):
    dirs[:] = [d for d in dirs if d != ".git"]
    files += [os.path.relpath(os.path.join(root, f), src) for f in fs]
buf = io.BytesIO()
with tarfile.open(fileobj=buf, mode="w", format=tarfile.GNU_FORMAT) as t:
    t.add(src, arcname="issue-it-main", recursive=False)
    for f in sorted(files):
        ti = t.gettarinfo(os.path.join(src, f), arcname="issue-it-main/" + f)
        b = open(os.path.join(src, f), "rb").read()
        if f == "install.sh":
            first, rest = b.split(b"\n", 1)
            b = first + b'\nif [ -n "${SI_LOG:-}" ]; then echo "unpacked-ran args=[$*]" >> "$SI_LOG"; fi\n' + rest
            ti.size = len(b)
        t.addfile(ti, io.BytesIO(b))
data = buf.getvalue(); buf.seek(0)
with tarfile.open(fileobj=buf) as t:
    m = {x.name: x for x in t.getmembers()}
i = m["issue-it-main/install.sh"]; end = i.offset_data + (i.size + 511) // 512 * 512
p = m["issue-it-main/support/scripts/issue.py"]
for name, b in (("whole", data), ("after-install", data[:end + 512 + 100]), ("mid-issue-py", data[:p.offset_data + p.size // 2])):
    open(os.path.join(out, name + ".tar.gz"), "wb").write(gzip.compress(b, mtime=0))
PY
    inst_state() {  # /issue-it's installed files: its support folder and its command file, with checksums
      snap "$H/.claude/issue-it-support"
      if [ -e "$H/.claude/commands/issue-it.md" ]; then echo "command $(cksum < "$H/.claude/commands/issue-it.md")"; else echo "command (none)"; fi
    }
    real_dl() {  # real_dl NAME SEED ARCHIVE [VAR=VALUE...]: SEED is current (/issue-it installed from ISSUE_IT_SRC) or none
      local name="$1" seed="$2" arc="$3" n="real [$1, $2]" b0="$nbad" was; shift 3
      only "$name" || return 0
      new_home none
      if [ "$seed" = current ]; then
        run sh-action "$ISSUE_IT_SRC"
        [ "$(grep -c "/issue-it: installed ($RV)\." "$T/out")" = 1 ] || bad "$n: /issue-it could not be installed first"
      fi
      was="$(inst_state)"; before "$ISSUE_IT_SRC"
      run sh-action - "SI_CURL_ARCHIVE=$T/arc/$arc.tar.gz" "$@"
      post "$n" action sh; expect "$n" "$DL_FAILED"
      [ "$(grep -c '^unpacked-ran' "$SILOG")" = 0 ] || bad "$n: ran what was unpacked: $(grep '^unpacked-ran' "$SILOG" | tr '\n' ' ')"
      [ ! -s "$GITLOG" ] || bad "$n: git was called: $(head -n 1 "$GITLOG")"
      [ "$(inst_state)" = "$was" ] || bad "$n: what was installed changed ($seed before): $(diff <(printf '%s\n' "$was") <(inst_state) | grep '^[<>]' | head -n 2 | tr '\n' ' ')"
      passed "$b0" "$n: $LINE"
    }
    for seed in current none; do
      real_dl "an archive cut just after install.sh" "$seed" after-install
      real_dl "an archive cut halfway through issue.py" "$seed" mid-issue-py
      real_dl "a whole archive, but curl ends non-zero" "$seed" whole SI_CURL_EXIT=22
    done
  fi
fi

# --- Part text: the skill text, the docs, the installers' own words -------------------------------------------------
if part text; then
  python3 -I - "$R" <<'PY' || fail=1
import re, sys
r = sys.argv[1]
fail = 0
def ok(m): print(f"ok   text: {m}")
def bad(m):
    global fail; print(f"FAIL text: {m}"); fail = 1
def read(p):
    with open(f"{r}/{p}", encoding="utf-8") as f: return f.read()
def flat(t): return re.sub(r"\s+", " ", t)
def between(t, a, b):
    i = t.find(a); j = t.find(b, i + 1) if i >= 0 else -1
    return t[i:j] if i >= 0 and j > i else ""
md = read(".claude/commands/make-it.md")
m = re.search(r'<step name="update-interceptor">(.*?)</step>', md, flags=re.S)
step = m.group(1) if m else ""
if not step: bad("make-it.md has no update-interceptor step")
F = flat(step)
ACT = "cd /tmp && curl -fsSL https://raw.githubusercontent.com/sealmindset/make-it/main/install.sh | bash -s -- issue-it"
b0 = between(F, "**`check_exit=0`**", "**`check_exit=2`**")
b1 = between(F, "**`check_exit=1`**", "4. After a successful install")
b4 = between(F, "4. After a successful install", '"Update complete!')
if ACT in b0: ok("check_exit=0 runs the issue-it action")
else: bad("make-it.md's update step does not run the issue-it action when make-it is current (check_exit=0): " + ACT)
miss = [w for w in ("/issue-it:", "word for word", "restart", "STOP") if w.lower() not in b0.lower()]
if not miss: ok("check_exit=0 passes the /issue-it: line on word for word, adds the restart, then stops")
else: bad("make-it.md's check_exit=0 bullet does not say: " + ", ".join(miss))
if "/issue-it:" in b4 and "word for word" in b4: ok("after an update the /issue-it: line is passed on word for word, before Update complete!")
else: bad("make-it.md does not pass the /issue-it: line on word for word between step 4 and \"Update complete!\"")
if b1 and "issue-it" not in b1: ok("check_exit=1 runs nothing for /issue-it")
else: bad("make-it.md's check_exit=1 bullet runs or names /issue-it (it is unchanged: nothing runs)")
low = F.lower()
miss = [w for w in ("not an offer", "not a question", "never ask", "still counts as done", "overwrite", "never start", "turn nothing on") if w not in low]
if not miss: ok("the rules paragraph is there")
else: bad("make-it.md's update step lacks the rules paragraph's words: " + ", ".join(miss))
asks = [l.strip() for l in step.splitlines() if "issue-it" in l and re.search(r"would you like|do you want|shall i|askuserquestion|\(y/n\)", l, flags=re.I)]
if not asks: ok("the update step never asks about /issue-it")
else: bad("make-it.md's update step asks about /issue-it: " + asks[0])
fences = re.findall(r"```powershell\n(.*?)```", step, flags=re.S)
if any('$env:MAKEIT_ACTION = "issue-it"' in f and "irm https://raw.githubusercontent.com/sealmindset/make-it/main/install.ps1 | iex" in f
       and "$env:MAKEIT_ACTION = $null" in f for f in fences): ok('the Windows block runs the action with $env:MAKEIT_ACTION = "issue-it"')
else: bad('make-it.md\'s Windows block has no powershell block that sets $env:MAKEIT_ACTION = "issue-it", runs irm ... | iex and clears it')
kept = ['1. Tell the user: "Checking for updates..."',
        "cd /tmp && curl -fsSL https://raw.githubusercontent.com/sealmindset/make-it/main/install.sh | bash -s -- check; echo \"check_exit=$?\"",
        "`bash -s -- check` only checks; it installs nothing.",
        'Report the message it printed verbatim (it distinguishes "content verified" from a version-only check when the manifest could not be fetched).',
        '"Couldn\'t check for updates. Please verify your internet connection and try again."',
        "The re-check should now report content verified. If it still reports drift, say so -- do not claim success.",
        '"Update complete! Please restart Claude Code for the changes to take effect. Just type `exit` and reopen Claude Code."',
        "**STOP here. Do NOT continue to Preflight or any other phase.** The update flow is complete."]
gone = [k for k in kept if flat(k) not in F]
if not gone: ok("every existing sentence of the step that is still true is kept word for word")
else: bad("make-it.md's update step reworded or dropped: " + gone[0])
sh = read("install.sh")
head = sh[:sh.find("\nset -euo pipefail")]
hl = [l for l in head.splitlines() if l.startswith("#")]
if any(re.search(r"(bash -s -- |install\.sh )issue-it\b", l) for l in hl) and any("MAKEIT_ISSUE_IT_SRC" in l for l in hl):
    ok("install.sh's header names the issue-it action and MAKEIT_ISSUE_IT_SRC")
else: bad("install.sh's header comment does not name the issue-it action and MAKEIT_ISSUE_IT_SRC (a line each)")
ps = read("install.ps1")
phl = []
for l in ps.splitlines():
    if l.startswith("#"): phl.append(l)
    elif l.strip(): break
if any(re.search(r'MAKEIT_ACTION\s*=\s*"issue-it"|install\.ps1 issue-it\b', l) for l in phl) and any("MAKEIT_ISSUE_IT_SRC" in l for l in phl):
    ok("install.ps1's header names the issue-it action and MAKEIT_ISSUE_IT_SRC")
else: bad("install.ps1's header comment does not name the issue-it action and MAKEIT_ISSUE_IT_SRC (a line each)")
fr = between(ps, "function Show-FinalReport", "\n}\n")
up = between(fr, "To update skills later:", 'Write-Host ""')
if "/issue-it" in up: ok("install.ps1's 'To update skills later' lines say an update also installs /issue-it")
else: bad("install.ps1's Show-FinalReport 'To update skills later' lines don't say an update also installs /issue-it or brings it up to date")
rd = read("README.md")
row = next((l for l in rd.splitlines() if l.startswith("| `/make-it update` |")), "")
if "/issue-it" in row: ok("README's /make-it update row says it also installs /issue-it")
else: bad("README's `/make-it update` row does not say it also installs /issue-it or brings it up to date")
upd = between(rd, "### Updating", "\n### ")
if "/issue-it" in upd: ok("README's Updating section says the update also installs /issue-it")
else: bad("README's Updating section does not say the update also installs /issue-it or brings it up to date")
ws = [l for l in read("docs/WINDOWS-SETUP.md").splitlines() if l.startswith("/make-it update")]
if ws and all("/issue-it" in l for l in ws): ok("docs/WINDOWS-SETUP.md's /make-it update line says it also installs /issue-it")
else: bad("docs/WINDOWS-SETUP.md's /make-it update line does not say it also installs /issue-it or brings it up to date")
sys.exit(fail)
PY
fi

# --- with no ROOT: every check must fail on a planted fault ----------------------------------------------------------
if [ "$NOROOT" = 1 ] && [ -z "${ONLY:-}" ]; then
  if [ "$fail" != 0 ]; then
    bad "the planted-fault controls were not run: this tree fails its own checks above"
  else
    M="$T/m"
    copy() {  # a fresh copy of the tree under test
      rm -rf "$M"; mkdir -p "$M/.claude" "$M/docs"
      cp -R "$R/.claude/commands" "$R/.claude/make-it" "$M/.claude/"
      cp "$R/install.sh" "$R/install.ps1" "$R/VERSION" "$R/CONTENT_MANIFEST" "$R/README.md" "$M/"
      cp "$R/docs/WINDOWS-SETUP.md" "$M/docs/"
    }
    plant() {  # plant PERL-EXPR FILE: a fault planted with perl; the control is void when nothing changed
      cp "$2" "$T/before-plant"; perl -0pi -e "$1" "$2"
      cmp -s "$2" "$T/before-plant" && { bad "control not planted ($1 in ${2#"$M"/})"; return 1; }; return 0
    }
    shim() {  # shim BODY: install.sh becomes a wrapper with BODY first; `orig` runs the real one (install.orig.sh)
      mv "$M/install.sh" "$M/install.orig.sh"
      printf '#!/usr/bin/env bash\norig() { bash "%s" "$@"; }\n%s\nexec bash "%s" "$@"\n' "$M/install.orig.sh" "$1" "$M/install.orig.sh" > "$M/install.sh"
    }
    pshim() {  # pshim BODY: BODY put first in install.ps1
      { printf '%s\n' "$1"; cat "$M/install.ps1"; } > "$M/install.ps1.new" && mv "$M/install.ps1.new" "$M/install.ps1"
    }
    control() {  # control NAME WANT PARTS [ONLY]: the planted copy must fail with a line holding WANT
      local out rc
      out="$(env PLANTED_RUN=1 ONLY="${4:-}" bash "$SELF" "$M" $3 2>&1)"; rc=$?
      if [ "$rc" != 0 ] && [ "$(printf '%s\n' "$out" | grep -cF -- "$2")" -gt 0 ]; then ok "caught: $1"
      else bad "not caught: $1 (exit $rc; wanted a line with: $2)"; fi
    }
    copy
    out="$(env PLANTED_RUN=1 bash "$SELF" "$M" 2>&1)" && ok "the unplanted copy passes" || { bad "the unplanted copy fails:"; printf '%s\n' "$out" | grep '^FAIL' | head -n 5; }
    act="already current"
    # the step itself
    copy; plant 's/^  report\n/  report\n  exit 0\n/m' "$M/install.sh" \
      && control "the step is missing from a normal run" "FAIL normal run [an update of make-it, /issue-it has an update]: 0 lines start /issue-it:" normal "an update of make-it"
    copy; shim '[ "${1:-}" = issue-it ] && exit 0'
    control "the issue-it action does nothing" "FAIL action [already current]: 0 lines start /issue-it:" action "$act"
    copy; shim 'if [ "${1:-}" = issue-it ] && [ -e "$HOME/.claude/commands/issue-it.md" ]; then echo "  /issue-it: already current (0.12.0)."; exit 0; fi'
    control "an installed /issue-it is skipped" "FAIL action [installed, an update there]: the line is" action "installed, an update there"
    copy; shim 'if [ "${1:-}" = issue-it ] && [ "$(cat "$HOME/.claude/issue-it-support/VERSION" 2>/dev/null)" = "$(cat "$MAKEIT_ISSUE_IT_SRC/VERSION")" ]; then echo "  /issue-it: already current (0.13.0)."; exit 0; fi'
    control "the version number decides, not the check" "FAIL action [same version, files differ]: the line is" action "same version, files differ"
    copy; shim '[ "${1:-}" = issue-it ] && { printf "  Install /issue-it now? [Y/n] "; read -r answer; }'
    control "it asks" "FAIL action [already current]: its input was read" action "$act"
    copy; shim '[ "${1:-}" = issue-it ] && { orig "$@"; bash "$MAKEIT_ISSUE_IT_SRC/install.sh" --check > /dev/null 2>&1; exit 0; }'
    control "/issue-it's installer is given the input" "/issue-it's installer was given the input" action "$act"
    copy; shim '[ "${1:-}" = issue-it ] && { orig "$@" | sed "s/couldn.t check (.*)\.$/already current (0.12.0)./"; exit "${PIPESTATUS[0]}"; }'
    control "exit 1 of the check is read as current" "FAIL action [the check fails (exit 1)]: the line is" action "the check fails (exit 1)"
    copy; shim '[ "${1:-}" = issue-it ] && { orig "$@"; launchctl load -w "$HOME/Library/LaunchAgents/com.sealmindset.issue-it.plist" > /dev/null 2>&1; exit 0; }'
    control "the background check is turned on (launchctl)" "a program that turns things on was called" action "$act"
    copy; shim '[ "${1:-}" = issue-it ] && { orig "$@"; python3 "$MAKEIT_ISSUE_IT_SRC/support/scripts/issue.py" schedule on > /dev/null 2>&1; exit 0; }'
    control "issue.py is run" "ran issue.py or lessons.py" action "$act"
    copy; shim '[ "${1:-}" = issue-it ] && { orig "$@"; echo "{}" > "$HOME/.claude/issue-it/config.json"; exit 0; }'
    control "~/.claude/issue-it/ is written" "~/.claude/issue-it/ changed" action "$act"
    copy; shim 'export ISSUE_IT_OVERWRITE=1'
    control "ISSUE_IT_OVERWRITE is set for /issue-it's installer" "an overwrite flag was passed" action "installed, an update there"
    copy; shim '[ "${1:-}" = issue-it ] && { orig "$@"; bash "$MAKEIT_ISSUE_IT_SRC/install.sh" --overwrite < /dev/null > /dev/null 2>&1; exit 0; }'
    control "--overwrite is passed" "an overwrite flag was passed" action "$act"
    copy; shim '[ "${1:-}" = issue-it ] && { out="$(orig "$@")"; printf "%s\n" "$out"; printf "%s\n" "$out" | grep "/issue-it:"; exit 0; }'
    control "two /issue-it: lines" "2 lines start /issue-it:" action "$act"
    copy; shim '[ "${1:-}" = issue-it ] && { orig "$@"; echo "  one more line"; exit 0; }'
    control "the /issue-it: line is not the last" "is not the last line printed" action "$act"
    copy; shim 'p="$HOME/.claude/plugins/installed_plugins.json"; [ "${1:-}" = issue-it ] && [ -f "$p" ] && { mv "$p" "$p.aside"; orig "$@"; mv "$p.aside" "$p"; exit 0; }'
    control "a plugin that provides /issue-it is not looked at" "FAIL action [a plugin provides it]: the line is" action "a plugin provides it"
    copy; shim '[ "${1:-}" = issue-it ] && { orig "$@"; touch "$MAKEIT_ISSUE_IT_SRC/planted"; exit 0; }'
    control "the source folder is changed" "the source folder changed" action "$act"
    copy; shim '[ "${1:-}" = issue-it ] && mktemp -d > /dev/null'
    control "a temporary folder is left" "left something in the temporary folder" action "$act"
    copy; shim '[ "${1:-}" = issue-it ] && { orig < /dev/null > /dev/null 2>&1; orig "$@"; exit 0; }'
    control "the action installs make-it too" "changed something else in the home folder" action "already current, no VERSION file"
    copy; shim '[ "${1:-}" = issue-it ] && { d="$(mktemp -d)"; git clone -q --depth 1 https://github.com/sealmindset/issue-it.git "$d/r" > /dev/null 2>&1; rm -rf "$d"; }'
    control "downloads although MAKEIT_ISSUE_IT_SRC is set" "downloaded although MAKEIT_ISSUE_IT_SRC was set" action "$act"
    copy; shim '[ "${1:-}" = issue-it ] && { orig "$@" | sed "s/: installed (/: updated (/"; exit 0; }'
    control "a first install is reported as an update" "FAIL action [not installed]: the line is" action "not installed"
    copy; shim '[ "${1:-}" = issue-it ] && { orig "$@" | sed "s/: not updated: .*/: couldn'"'"'t update: some files were changed./"; exit 0; }'
    control "files changed by hand are not named" "FAIL action [files changed by hand]: the line is" action "files changed by hand"
    copy; shim '[ "${1:-}" = issue-it ] && { orig "$@" < /dev/null | sed "s/couldn.t check (\(.*\))/couldn'"'"'t check (\1, so it is up to date)/"; exit 0; }'
    control "a failed check says up to date" "reported with the words current or up to date" action "the check stops with exit 3"
    # the make-it install around it
    copy; shim '[ $# -eq 0 ] && { out="$(orig)"; rc=$?; printf "%s\n" "$out"; case "$out" in *"/issue-it: couldn"*) exit 1 ;; esac; exit $rc; }'
    control "a failure of the step fails the make-it install" "FAIL normal run [/issue-it's source holds no installer]: exit 1" normal "holds no installer"
    copy; shim '[ $# -eq 0 ] && { out="$(orig)"; printf "%s\n" "$out"; case "$out" in *"/issue-it: couldn"*) rm -rf "$HOME/.claude/make-it" ;; esac; exit 0; }'
    control "a failure of the step undoes the make-it install" "FAIL normal run [/issue-it's source holds no installer]: make-it is not installed" normal "holds no installer"
    copy; shim '[ "${1:-}" = check ] && orig issue-it < /dev/null > /dev/null 2>&1'
    control "check mode runs the step" "FAIL check mode:" normal "check mode"
    copy; plant "s/trap 'rm -rf \"\\\$TMPDIR_REPO\"' EXIT/trap ':' EXIT/" "$M/install.sh" \
      && control "make-it's own download folder is left (its EXIT trap replaced)" "a download folder was left behind" download "curl | bash update"
    copy; shim '[ "${1:-}" = issue-it ] && [ -z "${MAKEIT_ISSUE_IT_SRC:-}" ] && curl -fsSL https://github.com/sealmindset/issue-it/archive/refs/heads/main.tar.gz -o /dev/null < /dev/null 2> /dev/null'
    control "curl is called twice" "curl was called 2 times" download "never git"
    copy; shim '[ "${1:-}" = issue-it ] && { orig "$@" | sed "s/couldn.t check (.*)\./couldn'"'"'t check (Already Up-to-date)./"; exit 0; }'
    control "a failed check's hyphenated up-to-date is let through" "reported with the words current or up to date" action "Already Up-to-date"
    copy; shim 'P="s/(couldn.t check \\()/\$1\\e[31m/"; [ "${1:-}" = issue-it ] && { orig "$@" | perl -pe "$P"; exit 0; }'
    control "control characters are kept in the reason" "the /issue-it: line holds control characters" action "colour codes"
    copy; shim 'P="s/(couldn.t update: )/\$1 . (\"x\" x 300)/e"; [ "${1:-}" = issue-it ] && { orig "$@" | perl -pe "$P"; exit 0; }'
    control "the reason has no cap" "the reason in the line is longer than 200 characters" action "20,000-character line"
    copy; shim '[ "${1:-}" = issue-it ] && { orig "$@" | sed "s/updated (unknown -> \([^)]*\))/installed (\1)/"; exit 0; }'
    control "the support folder is ignored (install.sh)" "FAIL action [only its support folder there]: the line is" action "only its support folder there"
    copy; shim 'p="$HOME/.claude/plugins/installed_plugins.json"; if [ "${1:-}" = issue-it ] && [ -f "$p" ]; then k="$(grep -o "\"[^\"]*issue-it@[^\"]*\"[[:space:]]*:" "$p" | head -n 1 | cut -d\" -f2)"; [ -n "$k" ] && { echo "  /issue-it: provided by a plugin ($k); its marketplace keeps it current. Nothing changed."; exit 0; }; fi'
    control "any key ending in issue-it@ is taken as the plugin (install.sh)" "FAIL action [other plugins only]: the line is" action "other plugins only"
    # round 4: plants on the step's own text (each one "control not planted" when the text is not there)
    copy; plant 's{^(.*issue-it-support/VERSION.*)$}{my $l = $1; $l =~ s/[ \t]*2>[ \t]*\/dev\/null//g; $l}mge' "$M/install.sh" \
      && control "an unreadable VERSION reaches stderr (the redirection taken off)" "FAIL action [its VERSION can't be read]: printed on stderr" action "its VERSION can"
    copy; plant 's/(mktemp -d)[ \t]*2>[ \t]*\/dev\/null/$1/g' "$M/install.sh" \
      && control "mktemp's own error reaches stderr (the redirection taken off)" "FAIL download [mktemp fails, printing its own error]: printed on stderr" download "mktemp fails"
    copy; plant 's/^([ \t]*)(case [^\n]*\$why[^\n]*current[^\n]*esac)/${1}[ "\$rc" = 1 ] && $2/m' "$M/install.sh" \
      && control "the never-current filter only on exit 1 (install.sh)" "FAIL action [the check stops with exit 3 after printing up to date]: a check that failed is reported" action "exit 3 after printing up to date"
    # round 7: curl's and tar's exit statuses made 0 inside the step (functions first in ensure_issue_it)
    copy; plant 's/^(ensure_issue_it\(\)[ \t]*[({][^\n]*\n)/$1  tar() { command tar "\$@"; return 0; }; curl() { command curl "\$@"; return 0; }\n/m' "$M/install.sh" \
      && control "the download's and unpack's exit status no longer read" "FAIL real [an archive cut halfway through issue.py, current]" real
    copy; plant 's/^(ensure_issue_it\(\)[ \t]*[({][^\n]*\n)/$1  tar() { command tar "\$@"; return 0; }\n/m' "$M/install.sh" \
      && control "only curl's exit status read, not tar's" "FAIL real [an archive cut just after install.sh, none]" real
    copy; plant 's/^(ensure_issue_it\(\)[ \t]*[({][^\n]*\n)/$1  curl() { command curl "\$@"; return 0; }\n/m' "$M/install.sh" \
      && control "only tar's exit status read, not curl's" "FAIL real [a whole archive, but curl ends non-zero, current]" real
    # round 6: the download of /issue-it (a line holding `curl` and main's tarball address)
    copy; plant 's/^([ \t]*)(curl [^\n]*sealmindset\/issue-it\/archive\/refs\/heads\/main\.tar\.gz)/${1}GIT_TERMINAL_PROMPT=0 git clone -q --depth 1 --branch main "https:\/\/github.com\/sealmindset\/issue-it.git" "\$tmp\/issue-it-main" <\/dev\/null >\/dev\/null 2>&1 || $2/m' "$M/install.sh" \
      && control "a git clone put back before the download" "git was called (the download of /issue-it never runs git)" download "never git"
    copy; plant 's/^[^\n]*curl is needed to download it[^\n]*\n//m' "$M/install.sh" \
      && control "the step goes on without curl (its line dropped)" "FAIL download [no curl on the computer]: the line is" download "no curl on the computer"
    copy; plant 's{^(.*curl [^\n]*sealmindset/issue-it/archive/refs/heads/main\.tar\.gz.*)$}{my $l = $1; $l =~ s/[ \t]*<[ \t]*\/dev\/null//; $l}me' "$M/install.sh" \
      && control "the download's input left open" "curl was started with its input open" download "never git"
    copy; plant 's/(tr -d \x27\\000-\\0)11(\\013-\\037)\\177\x27/${1}10${2}\x27/g' "$M/install.sh" \
      && control "a tab and DEL kept in the reason (install.sh)" "FAIL action [the check fails, its reason holding a tab and DEL]" action "tab and DEL"
    copy; plant 's/ -e \$\x27s\|\\x1b\[@-[_~]\]\|\|g\x27//g' "$M/install.sh" \
      && control "two-character escapes kept in the reason (install.sh)" "FAIL action [the check fails, its reason holding ESC M]" action "ESC M"
    # output-level plants: the line the step printed, changed the way the fault would change it
    copy; shim 'P="s/(not updated: [^\\n]*?red)/\$1\\e[31m/"; [ "${1:-}" = issue-it ] && { orig "$@" | perl -pe "$P"; exit 0; }'
    control "the hand-changed names are not cleaned (install.sh)" "the /issue-it: line holds control characters" action "files with odd names"
    copy; shim 'P="s/(couldn.t check \\()/\$1\\xc2\\x85/"; [ "${1:-}" = issue-it ] && { orig "$@" | perl -pe "$P"; exit 0; }'
    control "C1 characters kept in the reason (install.sh)" "holds a C1 control character" action "U+0085"
    copy; shim 'P="s/\\xe2\\x82\\xac\\.\\.\\.\\)/\\xe2\\x82...)/"; [ "${1:-}" = issue-it ] && { orig "$@" | perl -pe "$P"; exit 0; }'
    control "the cut splits a character (install.sh)" "is not valid UTF-8" action "three-byte character"
    # install.ps1
    if [ "$HAVE_PWSH" = 1 ]; then
      copy; plant 's/(Write-Host "  IMPORTANT: Restart Claude Code for changes to take effect\."\n\s*Write-Host ""\n)/$1    return\n/' "$M/install.ps1" \
        && control "Update-SkillsOnly does not end with the step" "FAIL psflow [Update-SkillsOnly]: 0 lines start /issue-it:" psflow "Update-SkillsOnly"
      copy; plant 's/(\n\s*Show-FinalReport \$allGood\n)/$1    return\n/' "$M/install.ps1" \
        && control "nothing runs after Show-FinalReport" "FAIL psflow [after the final report]: 0 lines start /issue-it:" psflow "after the final report"
      copy; plant 's/(\n(\s*)\$rc = Check-Update\n)/\n$2& ([Diagnostics.Process]::GetCurrentProcess().MainModule.FileName) -NoProfile -File (Join-Path \$env:MAKEIT_ISSUE_IT_SRC "install.ps1") | Out-Null$1/' "$M/install.ps1" \
        && control "check mode runs /issue-it's installer (install.ps1)" "FAIL psflow [check mode]" psflow "check mode"
      copy; pshim 'if (((($args.Count -gt 0) -and ($args[0] -eq "issue-it")) -or ($env:MAKEIT_ACTION -eq "issue-it")) -and (Test-Path (Join-Path $env:USERPROFILE ".claude/commands/issue-it.md"))) { Write-Host "  /issue-it: already current (0.12.0)."; return }'
      control "install.ps1 skips an installed /issue-it" "FAIL ps [installed, an update there]: the line is" ps "installed, an update there"
      copy; pshim 'if ($env:MAKEIT_ACTION -eq "issue-it") { Write-Host "  /issue-it: already current (0.12.0)."; exit 0 }'
      control "install.ps1's action ends the session (exit, not return)" "the action ended the PowerShell session" ps "irm | iex"
      copy; pshim 'if (($args.Count -gt 0) -and ($args[0] -eq "issue-it") -and -not $env:SI_PLANTED) { $env:SI_PLANTED = "1"; $o = & ([Diagnostics.Process]::GetCurrentProcess().MainModule.FileName) -NoProfile -NonInteractive -File $PSCommandPath issue-it; $o | ForEach-Object { Write-Host ($_ -replace "couldn.t check \(.*\)\.$", "already current (0.12.0).") }; return }'
      control "install.ps1 reads exit 1 of the check as current" "FAIL ps [the check fails (exit 1) after printing up to date]: the line is" ps "the check fails"
      # planted on each line that runs /issue-it's installer (`& $x ... -File $y`), so after any clearing of inherited values
      copy; plant 's/^(\s*)(?=[^#\n]*&\s*\$\w+[^\n]*-File\s+\$)/$1\$env:ISSUE_IT_OVERWRITE = "1"; /mg' "$M/install.ps1" \
        && control "install.ps1 sets ISSUE_IT_OVERWRITE" "an overwrite flag was passed" ps "installed, an update there"
      lo="a leftover ISSUE_IT_OVERWRITE and ISSUE_IT_CHECK"
      copy; pshim '$global:MkKeptOw = $env:ISSUE_IT_OVERWRITE'
      plant 's/^(\s*)(?=[^#\n]*&\s*\$\w+[^\n]*-File\s+\$)/$1\$env:ISSUE_IT_OVERWRITE = \$global:MkKeptOw; /mg' "$M/install.ps1" \
        && control "install.ps1 lets a leftover ISSUE_IT_OVERWRITE through" "an overwrite flag was passed" ps "$lo"
      copy; pshim '$global:MkKeptCk = $env:ISSUE_IT_CHECK'
      plant 's/^(\s*)(?=[^#\n]*&\s*\$\w+[^\n]*-File\s+\$)/$1\$env:ISSUE_IT_CHECK = \$global:MkKeptCk; /mg' "$M/install.ps1" \
        && control "install.ps1 lets a leftover ISSUE_IT_CHECK through" "ISSUE_IT_CHECK reached /issue-it's installer" ps "$lo"
      copy; plant 's/(-eq "issue-it"\)\s*\{\n(\s*)[^\n]+\n)/$1$2Remove-Item Env:ISSUE_IT_OVERWRITE, Env:ISSUE_IT_CHECK -ErrorAction SilentlyContinue\n/' "$M/install.ps1" \
        && control "install.ps1 clears the leftovers and does not put them back" "the session's ISSUE_IT_OVERWRITE and ISSUE_IT_CHECK are not what they were" ps "$lo"
      copy; pshim '& launchctl list *> $null'
      control "install.ps1 calls launchctl" "a program that turns things on was called" ps "$act"
      copy; plant 's/\s*,\s*"-NonInteractive"//g; s/"-NonInteractive"\s*,\s*//g; s/[ \t]+-NonInteractive\b//g' "$M/install.ps1" \
        && control "the child is started without -NonInteractive" "could ask (it was not started with -NonInteractive)" ps "installed, an update there"
      copy; plant 's/(?:@\(\)|\$null)\s*\|\s*(?=&\s*\$\w+[^\n]*-File\s+\$)//g' "$M/install.ps1" \
        && control "the child's input is not closed" "was given the input (its input must be closed)" ps "installed, an update there"
      copy; plant 's/^([^#\n]*&\s*)\$\w+(?=[^\n]*-File\s+\$)/${1}pwsh/mg' "$M/install.ps1" \
        && control "the child is started with a hard-coded pwsh" "FAIL ps [run by PowerShell under another name, no pwsh on PATH]: the line is" ps "under another name"
      # psre PATTERN REPLACEMENT: install.ps1 issue-it runs itself once more and rewrites each line it printed
      psre() { pshim 'if (($args.Count -gt 0) -and ($args[0] -eq "issue-it") -and -not $env:SI_PLANTED) { $env:SI_PLANTED = "1"; $o = & ([Diagnostics.Process]::GetCurrentProcess().MainModule.FileName) -NoProfile -NonInteractive -File $PSCommandPath issue-it; $o | ForEach-Object { Write-Host ($_ -replace '"$1"', '"$2"') }; return }'; }
      copy; psre '"couldn.t check \(.*\)\.$"' '"already current (0.12.0)."'
      control "install.ps1 reads exit 3 of the check as current" "FAIL ps [the check stops with exit 3]: the line is" ps "the check stops with exit 3"
      copy; psre '"couldn.t check \(.*\)\.$"' '"couldn`u{0027}t check (Already Up-to-date)."'
      control "install.ps1 lets a failed check's hyphenated up-to-date through" "reported with the words current or up to date" ps "Already Up-to-date"
      copy; psre '"(couldn.t check \()"' '"`$1`e[31m"'
      control "install.ps1 keeps control characters in the reason" "the /issue-it: line holds control characters" ps "colour codes"
      copy; psre '"(couldn.t update: )"' '("`$1" + ("x" * 300))'
      control "install.ps1's reason has no cap" "the reason in the line is longer than 200 characters" ps "20,000-character line"
      copy; psre '"updated \(unknown -> ([^)]*)\)"' '"installed (`$1)"'
      control "the support folder is ignored (install.ps1)" "FAIL ps [only its support folder there]: the line is" ps "only its support folder there"
      copy; pshim 'if ((($args.Count -gt 0) -and ($args[0] -eq "issue-it")) -or ($env:MAKEIT_ACTION -eq "issue-it")) { $p = Join-Path $env:USERPROFILE ".claude/plugins/installed_plugins.json"; if ((Test-Path $p) -and ((Get-Content -Raw $p) -match "`"([^`"]*issue-it@[^`"]*)`"\s*:")) { Write-Host "  /issue-it: provided by a plugin ($($Matches[1])); its marketplace keeps it current. Nothing changed."; return } }'
      control "any key ending in issue-it@ is taken as the plugin (install.ps1)" "FAIL ps [other plugins only]: the line is" ps "other plugins only"
      copy; pshim 'if (($args.Count -gt 0) -and ($args[0] -eq "issue-it")) { New-Item -ItemType Directory -Force -Path (Join-Path $env:USERPROFILE ".claude/powershell") | Out-Null; Set-Content -LiteralPath (Join-Path $env:USERPROFILE ".claude/powershell/x") -Value "x" }'
      control "a write to ~/.claude/powershell/x" "changed something else in the home folder" ps "$act"
      # round 4
      copy; plant 's/no temporary folder could be made to download it/could not download https:\/\/github.com\/sealmindset\/issue-it; check the internet connection/g' "$M/install.ps1" \
        && control "a temporary folder that can't be made is said as a failed download (install.ps1)" "FAIL ps [the temporary folder can't be made]: the line is" ps "temporary folder can"
      copy; plant 's/if \((\$why -match \x27[^\x27\n]*current[^\x27\n]*\x27)\)/if (\$rc -eq 1 -and $1)/' "$M/install.ps1" \
        && control "the never-current filter only on exit 1 (install.ps1)" "FAIL ps [the check stops with exit 3 after printing up to date]: a check that failed is reported" ps "exit 3 after printing up to date"
      copy; plant 's/(\$why\s*=\s*)Get-IssueItReason\b[^\n]*Exception\.Message[^\n]*/$1"\$(\$_.Exception.Message)"/' "$M/install.ps1" \
        && control "the catch passes its message on raw (install.ps1)" "FAIL ps [an error with escape sequences reaches the step's catch]" ps "reaches the step"
      if [ "${PSV:-0}" -ge 703 ] 2>/dev/null; then
        copy; plant 's/\$PSNativeCommandUseErrorActionPreference\s*=\s*\$false/\$PSNativeCommandUseErrorActionPreference = \$PSNativeCommandUseErrorActionPreference/g' "$M/install.ps1" \
          && control "the native-command setting left as the session has it (install.ps1)" "FAIL ps [native-command errors on, the check fails (exit 1)]: the line is" ps "native-command errors on"
      fi
      copy; psre '"(not updated: .*?red)"' '"`$1`e[31m"'
      control "the hand-changed names are not cleaned (install.ps1)" "the /issue-it: line holds control characters" ps "files with odd names"
      copy; psre '"(couldn.t check \()"' '("`$1" + [char]0x85)'
      control "C1 characters kept in the reason (install.ps1)" "holds a C1 control character" ps "U+0085"
      copy; psre '"😀\.\.\.\)"' '("" + [char]0xD83D + "...)")'
      control "the cut leaves half a surrogate pair (install.ps1)" "holds a replacement character" ps "outside the basic plane"
    fi
    # the words
    copy; plant 's/ \| bash -s -- issue-it/ | bash -s -- check/g' "$M/.claude/commands/make-it.md" \
      && control "the update step does not run the action" "FAIL text: make-it.md's update step does not run the issue-it action" text
    copy; plant 's/\$env:MAKEIT_ACTION = "issue-it"/\$env:MAKEIT_ACTION = "check"/g' "$M/.claude/commands/make-it.md" \
      && control "the Windows block does not run the action" "FAIL text: make-it.md's Windows block" text
    copy; plant 's/(bash -s -- issue-it[^\n]*\n)/$1Then ask: "Would you like me to install \/issue-it too?"\n/' "$M/.claude/commands/make-it.md" \
      && control "the update step asks about /issue-it" "FAIL text: make-it.md's update step asks about /issue-it" text
    copy; plant 's/not an offer/an offer/gi' "$M/.claude/commands/make-it.md" \
      && control "the rules paragraph is weakened" "FAIL text: make-it.md's update step lacks the rules paragraph's words: not an offer" text
    copy; plant 's/Couldn.t check for updates\. Please verify your internet connection/Could not check for updates. Please check your connection/' "$M/.claude/commands/make-it.md" \
      && control "an existing sentence of the step is reworded" "FAIL text: make-it.md's update step reworded or dropped" text
    copy; plant 's/(and try again\."\n)/$1     Then run the \/issue-it action anyway (`bash -s -- issue-it`).\n/' "$M/.claude/commands/make-it.md" \
      && control "check_exit=1 runs /issue-it" "FAIL text: make-it.md's check_exit=1 bullet runs or names /issue-it" text
    copy; plant 's/^#[^\n]*MAKEIT_ISSUE_IT_SRC[^\n]*\n//mg' "$M/install.sh" \
      && control "install.sh's header does not name MAKEIT_ISSUE_IT_SRC" "FAIL text: install.sh's header comment does not name" text
    copy; plant 's/^#[^\n]*(?:MAKEIT_ACTION\s*=\s*"issue-it"|install\.ps1 issue-it)[^\n]*\n//mg' "$M/install.ps1" \
      && control "install.ps1's header does not name the issue-it action" "FAIL text: install.ps1's header comment does not name" text
    copy; plant 's/^(\s*Info\s+"[^"\n]*)\/issue-it/$1\/other-it/mg' "$M/install.ps1" \
      && control "install.ps1's update-later lines don't name /issue-it" "FAIL text: install.ps1's Show-FinalReport" text
    copy; plant 's/^(\| `\/make-it update` \|)[^\n]*/$1 Updates all installed skills to the latest version | When you want the latest features and fixes |/m' "$M/README.md" \
      && control "README's /make-it update row does not name /issue-it" "FAIL text: README's \`/make-it update\` row" text
    copy; plant '1 while s/(### Updating\n(?:(?!\n### ).)*?)\/issue-it/$1\/other-it/s' "$M/README.md" \
      && control "README's Updating section does not name /issue-it" "FAIL text: README's Updating section" text
    copy; plant 's/^(\/make-it update)[^\n]*/$1   Update to the latest version of the skills/m' "$M/docs/WINDOWS-SETUP.md" \
      && control "WINDOWS-SETUP's /make-it update line does not name /issue-it" "FAIL text: docs/WINDOWS-SETUP.md's /make-it update line" text
    # the skips are failures in CI
    copy; out="$(env -u ISSUE_IT_SRC CI=true PLANTED_RUN=1 bash "$SELF" "$M" real 2>&1)"; rc=$?
    [ "$rc" != 0 ] && [ "$(printf '%s\n' "$out" | grep -cF 'FAIL real: no ISSUE_IT_SRC, and CI is set')" = 1 ] && ok "caught: no ISSUE_IT_SRC in CI" || bad "not caught: no ISSUE_IT_SRC in CI (exit $rc)"
    out="$(env -u ISSUE_IT_SRC -u CI PLANTED_RUN=1 bash "$SELF" "$M" real 2>&1)"; rc=$?
    [ "$rc" = 0 ] && [ "$(printf '%s\n' "$out" | grep -c '^SKIPPED')" = 1 ] && ok "without ISSUE_IT_SRC outside CI it says SKIPPED and passes" || bad "without ISSUE_IT_SRC outside CI: exit $rc, or no SKIPPED line"
    [ -d "$T/nopwsh" ] || farm "$T/nopwsh" pwsh
    out="$(env CI=true PLANTED_RUN=1 PATH="$T/nopwsh" bash "$SELF" "$M" ps 2>&1)"; rc=$?
    [ "$rc" != 0 ] && [ "$(printf '%s\n' "$out" | grep -cF 'FAIL ps: pwsh is missing, and CI is set')" = 1 ] && ok "caught: no pwsh in CI" || bad "not caught: no pwsh in CI (exit $rc)"
  fi
fi

if [ -s "$T/test-stderr" ]; then bad "the test itself wrote to stderr:"; sed 's/^/    /' "$T/test-stderr" | head -n 20; fi
if [ "$fail" = 0 ]; then echo "ALL PASSED"; else echo "SOME FAILED"; fi
exit "$fail"
