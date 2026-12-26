#!/usr/bin/env bash
# E12-S3: the git guards the pages rely on are installed and required.
#   Part 1  the rules, pinned whole, unit by unit: preflight offers pre-commit in its one install ask; build step
#           41c switches the hooks on, makes the first save (gitleaks scans it) and moves the project to `work`;
#           Q12 is [BLOCK]; the catch-up (/resume-it) and /retrofit-it switch the hooks on; every skill that saves
#           for the user runs the same hook check first, saves nothing on HOOKS OFF, and reads the commit's exit
#           code; the skills that assume a branch after a build name `work`; the scaffolds' configs.
#   Part 2  the hook check itself, and /try-it's save line, run as written in throwaway repos
#   Part 3  REAL behaviour: a throwaway copy of the scaffold, step 41c run as written (twice), then: a token in
#           the first save stops it; a save on main is refused; a key in backend/tests/ or mock-services/ is
#           found; a .tsx and a .py save on `work` go through with Docker absent (the frontend checks print
#           their skip line) and, when Docker is here, with the frontend checks run in the container.
#           Needs pre-commit and the network (it fetches the hooks): without them it says SKIPPED loudly, and
#           fails in CI, where the workflow installs pre-commit.
# Keys are built at run time; no secret is written in this repository.
set -uo pipefail
cd "$(dirname "$0")/.."
OLDROOT=$PWD
fail=0
ok()  { echo "ok    $*"; }
bad() { echo "FAIL  $*"; fail=1; }
T="$(mktemp -d)"; trap 'chmod -R u+w "$T" 2>/dev/null; rm -rf "$T"' EXIT
MK=.claude/commands/make-it.md; GO=.claude/make-it/references/git-operations.md
SC=.claude/make-it/scaffolds/fastapi-nextjs; SF=.claude/make-it/scaffolds/nextjs-fullstack

# --- Part 1: the rules, pinned whole --------------------------------------------------------------
python3 - <<'PY' || fail=1
import re, sys
flat = lambda s: re.sub(r"\s+", " ", s).strip()
UNITS = [
    ('make-it preflight checks pre-commit', '.claude/commands/make-it.md', "pre-commit --version 2>/dev/null   # runs the project's checks before every save (prerequisites.md #6)"),
    ('prerequisites #6 pre-commit', '.claude/make-it/references/prerequisites.md', '### 6. pre-commit\n\n**Why needed:** Runs the project\'s checks before every save: gitleaks\' scan for passwords and keys, and `no-commit-to-branch`, which stops a save straight to `main`. /make-it switches them on in every build (check Q12), and the skills that save for the user save nothing while they are off.\n**How to check:** `pre-commit --version 2>/dev/null`\n**What to tell the user it is:** "pre-commit -- runs your project\'s checks before every save: a scan for passwords and keys, and a stop on saving straight to the main copy"\n**If missing:** it is a Quick Fix, offered in preflight\'s one install ask with the other missing tools (a pick: install it, walk them through it, or their company\'s way), never installed without it.\n- macOS: `brew install pre-commit`\n- Windows: `py -m pip install --user pre-commit`\n- Linux: `pipx install pre-commit` or `python3 -m pip install --user pre-commit`'),
    ('prerequisites: the instant check', '.claude/make-it/references/prerequisites.md', '- pre-commit installed? `pre-commit --version 2>/dev/null`'),
    ('prerequisites: a quick fix', '.claude/make-it/references/prerequisites.md', '- Examples: Docker, GitHub CLI, VS Code, pre-commit'),
    ('make-it step b points at 41c and work', '.claude/commands/make-it.md', 'Step 41c switches these hooks on (`pre-commit install`), makes the first save, and moves the\n      project to its working branch, `work`. After that first save, all work goes on `work` or a\n      worktree branched from it (`scripts/worktree.sh new <branch>`), never on `main`/`master`.'),
    ('make-it step 41c', '.claude/commands/make-it.md', '41c. **Switch on the checks before every save, save the build, and move to `work` (silent -- checks Q12, VC02).** The hooks go on first, so the first save is checked too: gitleaks scans everything it saves. That one save skips only `no-commit-to-branch` (it is the save that belongs on the default branch) and the two frontend checks that run in Docker. Then the project moves to a working branch, `work`, so every later save goes there and the default branch stays as the build left it until /ship-it. Before it, run `git status --short` and check that nothing secret-looking is about to be saved (never save a `.env` or key file; the scaffold\'s `.gitignore` leaves them out). The save runs whenever something is unsaved before the move to `work`: a fix the security step already saved as its own commit (step 39b) is not the first save. Then, in the project (safe to run again): ```bash [ -s README.md ] || { echo "NO README"; exit 1; } [ -s .make-it/manifest.json ] && [ -s MAKE-IT.md ] || { echo "NOT SEALED"; exit 1; } v="$(python3 -I "$HOME/.claude/make-it/scripts/watermark.py" verify --app . 2>&1)"; rc=$? case "$rc $v" in "1 "*" changed outside make-it since "*|"1 "*"FAIL The code is not what make-it sealed"*) echo "SEAL OUT OF DATE"; exit 1 ;; "1 "*"FAIL The check could not finish"*) echo "SEAL NOT CHECKED: ${v%%$\'\\n\'*}" ;; [013]" "*"make-it check: "*) ;; *) echo "SEAL NOT CHECKED: ${v%%$\'\\n\'*}" ;; esac pre-commit install || { echo "HOOKS NOT ON"; exit 1; } hk="$(git rev-parse --git-path hooks/pre-commit)" [ -x "$hk" ] && grep -qs \'File generated by pre-commit\' "$hk" || { echo "HOOKS NOT ON"; exit 1; } if ! git rev-parse -q --verify HEAD >/dev/null || { ! git show-ref -q --verify refs/heads/work && [ -n "$(git status --porcelain -unormal)" ]; }; then git add -A && SKIP=no-commit-to-branch,eslint,prettier git commit -q -m "Initial build" || { echo "FIRST SAVE REFUSED"; exit 1; } fi [ "$(git branch --show-current)" = work ] || git switch -q work 2>/dev/null || git switch -q -c work || { echo "NO WORK BRANCH"; exit 1; } echo "HOOKS ON" ``` It must print `HOOKS ON` (Q12 is [BLOCK]). Otherwise fix the cause and run it again: - `NO README`: step 13 was skipped. Write `README.md` now as step 13 says (it describes the app, never make-it), then seal again (step 40b) and run this again. - `NOT SEALED`: step 40b was skipped or its seal did not finish. Run step 40b now, then run this again. If the seal cannot be written, stop before /try-it and tell the user: "I couldn\'t write your project\'s build record, so I\'ve stopped before showing you the app. [the reason, in plain words]" - `SEAL OUT OF DATE`: the app\'s files changed after the seal (a fix at step 41b, say), so the seal no longer matches them. Seal again (step 40b), then run this again. - `SEAL NOT CHECKED`: the check that compares the app\'s files with the seal couldn\'t run (the line says why); the save goes ahead, and the pull request\'s check compares them again. Tell the user in one line: "I couldn\'t check that your project\'s build record matches its code ([the reason, in plain words]); it is checked again when you ship." - `HOOKS NOT ON`: `pre-commit install` printed why above it. `pre-commit` missing: preflight\'s install ask for it. Another tool already manages this project\'s git hooks (`core.hooksPath` is set): stop before /try-it and tell the user: "I couldn\'t switch on the checks your project runs before every save (a scan for passwords and keys, and a stop on saving straight to the main copy), so I\'ve stopped before showing you the app. [the reason, in plain words]" - `FIRST SAVE REFUSED` and gitleaks names `backend/make-it-stamp.json`: that file is the seal\'s stamp, not a key. Add `\'\'\'^backend/make-it-stamp\\.json$\'\'\',` to the `paths` of the allowlist in `.gitleaks.toml` (Q08) and run this again. Never delete or change the stamp, the build record or `MAKE-IT.md` to get past the scan. - `FIRST SAVE REFUSED`: a hook that tidies files (trailing spaces, line endings, ruff\'s fixes) changed some -- run it again and they are saved; gitleaks found a value that looks like a password or key (its output names it: a `RuleID:` line, `leaks found: 1` or more) -- move it into `.env` (as the security step does), then run it again; gitleaks stopped without naming one (a `panic:`, a stack trace, killed, `no leaks found in partial scan`) or couldn\'t be set up -- it couldn\'t check, so nothing is saved: run it again, and if it keeps crashing, stop before /try-it and tell the user the "couldn\'t check" line (`git-operations.md`, After the save: A crash is not a finding); git doesn\'t know the user\'s name and email -- ask for them; git couldn\'t sign the save (`commit.gpgsign` is on, but no signing key works here) -- show the user git\'s own line above it, and ask them to fix signing or turn it off for this project (`git config commit.gpgsign false`). - After any fix above that changed the app\'s files, seal again (step 40b) before running this again: the pull request\'s check compares the app\'s files with the seal. Then tell the user, in one line: "Your project\'s saves go on a working copy called \'work\'; the main copy stays clean until you ship."'),
    ('make-it state file records the branch', '.claude/commands/make-it.md', 'Working branch: `work` (every save goes here; `main` holds the first build until /ship-it).'),
    ('Q12 [BLOCK]', '.claude/make-it/references/build-standards.md', "**Q12** [Tier 0] [BLOCK] **Pre-commit hooks installed locally** -- When `.pre-commit-config.yaml` exists, the file git runs before each commit (`git rev-parse --git-path hooks/pre-commit`) exists, can be run, and is pre-commit's own: it holds `File generated by pre-commit`. /make-it runs `pre-commit install` before the build's first save (build-verify step 41c, which then moves the project to its `work` branch), so in its first build-verify the check is made there, not in Part A. /resume-it's catch-up and /retrofit-it switch it on when it is off (one plain line), asking preflight's install pick for `pre-commit` first when it is missing. /wrap-it, /try-it, /argo-it, /fix-it, /resume-it, /retrofit-it and /deadcode-it run the same check before every save they make for the user and save nothing while it fails (`git-operations.md`, Before any save); the one save built with the hooks off by design is /argo-it's first-deploy save, which holds only argo-it's files and is checked by its own secret scan. CI does not depend on pre-commit hooks."),
    ('Q08 gitleaks rules and allowlist', '.claude/make-it/references/build-standards.md', "**Q08** [Tier 0] [FIX] **Secret detection configured (gitleaks)** -- `.gitleaks.toml` exists at project root. gitleaks hook is in `.pre-commit-config.yaml`. The allowlist names only known mock values (the mock-token patterns) and exact files (`.env.example`, the mock seed script, and in an app with a `backend/` folder the seal\'s stamp, `backend/make-it-stamp.json`: its file hashes sit beside names like `auth.py`, which the default rules read as keys), each path anchored -- never a whole folder such as `tests/` or `mock-services/`, which would hide a real key put there. The file extends gitleaks' default rules (`[extend]` with `useDefault = true`): a config that only lists allowlists has no rules, and gitleaks finds nothing."),
    ('git-operations: Before any save, After the save, The branch', '.claude/make-it/references/git-operations.md', '### Before any save\n\nA save a skill makes for the user never goes ahead with the project\'s hooks switched off. Before\nit, run:\n\n```bash\nhk="$(git rev-parse --git-path hooks/pre-commit)"; [ ! -f "$(git rev-parse --show-toplevel)/.pre-commit-config.yaml" ] || { [ -x "$hk" ] && grep -qs \'File generated by pre-commit\' "$hk"; } || echo "HOOKS OFF"\n```\n\nIt prints `HOOKS OFF` when the project has a `.pre-commit-config.yaml` but git has no working\npre-commit hook to run (check Q12). Then nothing is saved, and the user hears: "I haven\'t saved\nanything: the checks this project runs before every save (a scan for passwords and keys, and a stop\non saving straight to the main copy) are switched off on this computer. Run /resume-it to switch\nthem on." A project with no `.pre-commit-config.yaml` saves as before. Never get past it with\n`--no-verify`. The build\'s first save (/make-it step 41c) and /resume-it\'s Desktop hand-off are\nmade by the step that switches the hooks on. One save is built with the hooks off by design:\n/argo-it\'s first-deploy save (PHASE 5), which holds only argo-it\'s own files and is checked by its\nown secret scan before anything is sent.\n\n**After the save**, read `git commit`\'s exit code (never throw it away with `2>/dev/null` or\n`|| true`). Anything but 0 means nothing was saved: never say it was. Tell the user, from what the\nhook printed: "I couldn\'t save your changes: [what stopped it, in plain words -- the scan for\npasswords and keys found one in [file], line [N] / it would have saved straight to the main copy /\na check of the code failed in [file]]. They\'re still in your files, unsaved. [what to do next, in\nplain words -- for the main copy: "Say \'move my work to a working copy\' and I\'ll do it."]" -- never\nthe value itself.'),
    ('git-operations: The branch', '.claude/make-it/references/git-operations.md', '**The branch.** A /make-it project works on `work`: step 41c moves it there after the first save,\nso every save a skill makes lands on `work` (or a worktree branched from it), and `main` holds the\nfirst build until /ship-it sends `work` in for review. A project /make-it didn\'t build (one\n/retrofit-it upgrades, say) keeps its own branches.\n\n**Move to `work`.** An app built before step 41c existed still works on the default branch, where\n`no-commit-to-branch` refuses every save once its hooks are on. Any skill moves it, in the project,\nwhen /resume-it\'s catch-up has just switched the hooks on on the default branch, or when the user\nasks to move their work to a working copy (in those words or any that mean it, or by picking it):\n\n```bash\nb=$(git branch --show-current)\ncase $b in\n  main|master)\n    if git show-ref -q --verify refs/heads/work; then\n      git merge-base --is-ancestor "$b" work || { echo "WORK DIFFERS"; exit 0; }\n      git switch -q work || { echo "SWITCH FAILED"; exit 0; }\n    else\n      git switch -q -c work || { echo "SWITCH FAILED"; exit 0; }\n    fi\n    echo "MOVED" ;;\nesac\n```\n\nUnsaved changes travel with the switch. On `MOVED`, say the line step 41c says: "Your project\'s\nsaves go on a working copy called \'work\'; the main copy stays clean until you ship." On `WORK\nDIFFERS`: "Your project already has a working copy called \'work\' with saves that aren\'t in the main\ncopy, so I\'ve left you on the main copy. A developer can bring the two together." On `SWITCH\nFAILED`: "I couldn\'t move your work to the working copy \'work\': [git\'s reason, in plain words]. I\nhaven\'t changed anything." It prints nothing when the project isn\'t on the default branch.\n\n**Bring `work` level after a ship.** Once a pull request from `work` is merged (squash-merged, and\nthe branch deleted on GitHub, as usual), the next session brings the local `work` level with the\ndefault branch, at /resume-it\'s session start, every time:\n\n```bash\n[ "$(git branch --show-current)" = work ] && git fetch -q origin 2>/dev/null || exit 0\nd=$(git symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null); d=${d:-origin/main}\ngit rev-parse -q --verify "$d" >/dev/null || exit 0\nif git merge-base --is-ancestor work "$d"; then\n  [ "$(git rev-parse work)" = "$(git rev-parse "$d")" ] || { git merge -q --ff-only "$d" && echo "BROUGHT LEVEL" || echo "NOT LEVELLED"; }\nelif [ "$(git merge-tree --write-tree "$d" work 2>/dev/null | head -1)" = "$(git rev-parse "$d^{tree}")" ]; then\n  git reset -q --keep "$d" && echo "BROUGHT LEVEL" || echo "NOT LEVELLED"\nelse\n  echo "UNSHIPPED SAVES"\nfi\n```\n\n`work` restarts from the default branch\'s head only when everything it holds is already there (a\nmerged pull request); unsaved changes are kept (`--ff-only` and `--keep` refuse rather than\noverwrite them). On `BROUGHT LEVEL`, say: "Your shipped changes are in the main copy now, so your\nworking copy is up to date with it." On `UNSHIPPED SAVES`, say nothing unless the user is about to\nship: `work` holds saves that aren\'t in the main copy yet, and it is left as it is. On `NOT\nLEVELLED`: "Your working copy couldn\'t be brought up to date with the main copy, because your\nunsaved changes touch the same files. Nothing was changed."'),
    ('git-operations: the shipped hook', '.claude/make-it/references/git-operations.md', "make-it's installers add a Claude Code hook that refuses `git push --force`, `-f`, `--mirror`\n  and `+refspec` pushes (`~/.claude/make-it/hooks/no-force-push.sh`) and lets `--force-with-lease`\n  through."),
    ('worktree-workflow: /make-it moves to work', '.claude/make-it/references/worktree-workflow.md', '- **/make-it** — scaffolds `scripts/worktree.sh`, the `no-commit-to-branch` hook, and the\n  parameterized compose into every project; step 41c switches the hooks on, makes the first save\n  on the default branch, and moves the project to its working branch, `work`. Feature work goes\n  on `work` or a worktree branched from it; `main` stays as the build left it until /ship-it.'),
    ('worktree-workflow: /ship-it ships work', '.claude/make-it/references/worktree-workflow.md', "- **/ship-it** — ships the current worktree's branch (`work` after a build); the default branch stays clean."),
    ('ship-it-guide: the branch it sends', '.claude/make-it/references/ship-it-guide.md', "**The branch it sends.** A /make-it project is on `work` when /ship-it runs: the build's step 41c\nmade the first save on `main` and moved every later save to `work`. So /ship-it sends `work` (or\nthe branch of the worktree it runs in) as the pull request's branch, into `main`; it never commits\nto `main` (the project's `no-commit-to-branch` hook refuses that) and never pushes `main` past the\nfirst build. On the first ship, GitHub has no `main` yet: /ship-it has to push `main` as the build\nleft it, then open the pull request from `work`."),
    ('resume-it Desktop a ends on work', '.claude/commands/resume-it.md', 'then save the\n  bundle as /make-it\'s step 41c does: with a `.pre-commit-config.yaml`, run that step\'s block as written, leaving out its two lines that check for README.md and the seal (they belong to a finished build; a bundle is sealed at the end of this session) (hooks on, the first save on the default branch, then `work`); without one,\n  `git add -A && git commit -m "Initial build" && git switch -c work`. Either way it ends on\n  `work`, and all further work goes there (WORKTREE FIRST, below).'),
    ('resume-it Desktop c follows 41c', '.claude/commands/resume-it.md', "Before `build-verify`'s step 41c (hooks on, the first save on the default branch, then `work`),\n  do step a's `.gitignore` and `git status` secret check; feature work then goes on `work`."),
    ('resume-it worktree-first branches from work', '.claude/commands/resume-it.md', '`scripts/worktree.sh new <branch>` (it branches from where you are: `work` in a project /make-it\nbuilt, so `main` stays as the build left it until /ship-it).'),
    ('resume-it catch-up Q12', '.claude/commands/resume-it.md', '- **Hooks on (Q12):** when `.pre-commit-config.yaml` exists and the hook check (`git-operations.md`, Before any save) prints `HOOKS OFF`: if `pre-commit` is installed, run `pre-commit install` now -- routine, no ask -- and say one line: "I switched on the checks your project runs before every save: a scan for passwords and keys, and a stop on saving straight to the main copy." If `pre-commit` isn\'t installed, ask preflight\'s install pick for it (`make-it.md` preflight, the one ask for missing tools), then switch the hooks on the same way. If `pre-commit install` fails, say why in plain words (another tool already manages this project\'s git hooks, for example) and that the checks stay off. Once they are on, if the project is on its default branch, run "Move to `work`" (`git-operations.md`, The branch) and say its line. Q12 never goes in the gaps list or its ask.'),
    ('resume-it save', '.claude/commands/resume-it.md', 'Before that commit, run the hook check (`git-operations.md`, Before any save):\n`hk="$(git rev-parse --git-path hooks/pre-commit)"; [ ! -f "$(git rev-parse --show-toplevel)/.pre-commit-config.yaml" ] || { [ -x "$hk" ] && grep -qs \'File generated by pre-commit\' "$hk"; } || echo "HOOKS OFF"`.\nIf it prints `HOOKS OFF` (the catch-up couldn\'t switch the hooks on, or the user turned down\ninstalling pre-commit), commit nothing and say: "I haven\'t saved anything: the checks this project\nruns before every save (a scan for passwords and keys, and a stop on saving straight to the main\ncopy) are switched off on this computer. Say \'switch on the save checks\' and I\'ll set them up." After\nthe commit, read its exit code: anything but 0 means nothing was saved -- never say it was; say the\n"couldn\'t save" line (`git-operations.md`, After the save).'),
    ('retrofit Verify Q12', '.claude/commands/retrofit-it.md', "- **Q01-Q17**: Code quality (Q14, the dead-code upkeep reminder, is N/A right after a retrofit; Q12 is switched on the way /resume-it's catch-up does it, with its one plain line; Q17 is added by `held-build-stop.py`, as /resume-it's catch-up does)"),
    ('retrofit snapshot Q12, no work branch', '.claude/commands/retrofit-it.md', '**Before the snapshot, the hooks (Q12):** when the app has its own repo and a\n`.pre-commit-config.yaml`, run the hook check (`git-operations.md`, Before any save). On `HOOKS\nOFF`, switch the hooks on the way /resume-it\'s catch-up does (Q12: `pre-commit install` and its one\nplain line, preflight\'s install pick first when `pre-commit` is missing), then run the check again.\nStill `HOOKS OFF`: stop here, before any change, and tell the user: "I haven\'t changed or saved\nanything: the checks this project runs before every save (a scan for passwords and keys, and a stop\non saving straight to the main copy) are switched off on this computer. [when `pre-commit install`\nfailed: the reason, in plain words / otherwise: Run /retrofit-it again and pick Install when I ask\nabout pre-commit.]" A folder that wasn\'t under git yet gets the same step right after the\nsnapshot, before Phase 5: its snapshot is its first save, the one `pre-commit install` follows.\nUnlike /make-it\'s step 41c, nothing here moves the app to a `work` branch: an existing repo keeps\nits own branches, and Phase 5 makes the retrofit\'s own branch as it always has.'),
    ('wrap-it save: the hook check', '.claude/commands/wrap-it.md', '- Before staging anything, run the hook check (`git-operations.md`, Before any save):\n  `hk="$(git rev-parse --git-path hooks/pre-commit)"; [ ! -f "$(git rev-parse --show-toplevel)/.pre-commit-config.yaml" ] || { [ -x "$hk" ] && grep -qs \'File generated by pre-commit\' "$hk"; } || echo "HOOKS OFF"`. If it prints `HOOKS OFF`, save nothing and say, in place of the save\n  line: "I haven\'t saved anything: the checks this project runs before every save (a scan for passwords and keys, and a stop on saving straight to the main copy) are switched off on this computer. Run /resume-it to switch them on." The rest of the wrap-up goes on.'),
    ('wrap-it save: the exit code', '.claude/commands/wrap-it.md', '- Read the commit\'s exit code. Anything but 0 means nothing was saved (a hook refused it): never\n  say "Saved your changes". Say instead: "I couldn\'t save your changes: [what stopped it, in plain\n  words, from what the hook printed -- the scan for passwords and keys found one in [file], line\n  [N] / it would have saved straight to the main copy / a check of the code failed in [file]].\n  They\'re still on this computer, unsaved, so nothing is lost. [what to do next, in plain words --\n  for the main copy: "Say \'move my work to a working copy\' and I\'ll do it."]"'),
    ('try-it save: exit code and hook check', '.claude/commands/try-it.md', '- Unless an update is unfinished (above), stage and commit any fixes: `git add -A -- . \':(exclude).ship-it-go-live.json\' && { git diff --cached --quiet || git commit -m "Apply safety patches" -- . \':(exclude).ship-it-go-live.json\'; }`\n  (after a /make-it build this lands on `work`). If it exits with anything but 0, nothing was saved:\n  never say the patches were saved; when the app is presented, say the "couldn\'t save" line\n  (`git-operations.md`, After the save), filled from what the hook printed.\n- Before that save, run the hook check (`git-operations.md`, Before any save): `hk="$(git rev-parse --git-path hooks/pre-commit)"; [ ! -f "$(git rev-parse --show-toplevel)/.pre-commit-config.yaml" ] || { [ -x "$hk" ] && grep -qs \'File generated by pre-commit\' "$hk"; } || echo "HOOKS OFF"`.\n  If it prints `HOOKS OFF`, commit nothing, and when the app is presented say: "I haven\'t saved anything: the checks this project runs before every save (a scan for passwords and keys, and a stop on saving straight to the main copy) are switched off on this computer. Run /resume-it to switch them on."'),
    ('argo-it 5b step 4 hook check', '.claude/commands/argo-it.md', '# The project\'s checks before every save must be on: a .pre-commit-config.yaml and no pre-commit hook saves nothing\nhk="$(git rev-parse --git-path hooks/pre-commit)"; [ ! -f "$(git rev-parse --show-toplevel)/.pre-commit-config.yaml" ] || { [ -x "$hk" ] && grep -qs \'File generated by pre-commit\' "$hk"; } || { echo "HOOKS OFF"; exit 3; }'),
    ('argo-it HOOKS OFF rule', '.claude/commands/argo-it.md', '**If the block prints `HOOKS OFF`, stop here -- nothing was saved or sent.** The project has a\n`.pre-commit-config.yaml`, but git has no pre-commit hook to run (`git-operations.md`, Before any\nsave). Tell the user: "I haven\'t saved or sent anything: the checks this project runs before every\nsave (a scan for passwords and keys, and a stop on saving straight to the main copy) are switched\noff on this computer. What to do next: run /resume-it to switch them on, then run /argo-it again."'),
    ('fix-it saves', '.claude/commands/fix-it.md', '**Before any commit in Steps 7-9**, run the hook check (`git-operations.md`, Before any save):\n`hk="$(git rev-parse --git-path hooks/pre-commit)"; [ ! -f "$(git rev-parse --show-toplevel)/.pre-commit-config.yaml" ] || { [ -x "$hk" ] && grep -qs \'File generated by pre-commit\' "$hk"; } || echo "HOOKS OFF"`. If it prints `HOOKS OFF`, commit nothing: the fixes stay in the files,\nunsaved, and the report opens with: "I haven\'t saved anything: the checks this project runs before every save (a scan for passwords and keys, and a stop on saving straight to the main copy) are switched off on this computer. Run /resume-it to switch them on." After each commit, read its exit code: anything but 0 means\nthat finding\'s fix wasn\'t saved -- say so in its report line with the "couldn\'t save" line\n(`git-operations.md`, After the save), never "closed".'),
    ('deadcode-it precondition points at the check', '.claude/commands/deadcode-it.md', '(after the hook check in `delete-safe`; one commit of exactly those files on the current branch, message `chore: save work before'),
    ('ship-it-guide: what the plugin does today', '.claude/make-it/references/ship-it-guide.md', 'What the /ship-it plugin does today (it is a separate plugin, not changed with make-it; read from\nits SKILL.md): in ship mode it stays on a branch that isn\'t `main` ("If already on a feature\nbranch: stay on it"), commits there and runs `git push -u origin {branch}`, so it sends `work`. It\ndoes not push `main` first, so on a repository whose GitHub copy has no `main` yet, the pull\nrequest has no `main` to go into: until the plugin does that step, push `main` once by hand\n(`git push origin main`) before the first ship. Its save mode makes a `wip/...` branch from\n`work`. Its docai/VLF production mode requires `main` and pushes to it; it is not for /make-it\napps.'),
    ('ship-it-guide: work after the merge', '.claude/make-it/references/ship-it-guide.md', 'After the pull request from `work` is merged (squash-merged, and the branch deleted on GitHub, as\nusual), the next session brings the local `work` level with the default branch: /resume-it runs\n"Bring `work` level after a ship" (`git-operations.md`, The branch) at its start.'),
    ('resume-it 0a2 brings work level', '.claude/commands/resume-it.md', '**0a2. Bring `work` level (fixed check, every session):** run "Bring `work` level after a ship"\n(`git-operations.md`, The branch) and say its line, if it gives one. When the user asks to move\ntheir work to a working copy (in those words or any that mean it), run "Move to `work`" from the\nsame section.'),
    ('resume-it suggests the move', '.claude/commands/resume-it.md', '| On the default branch with the save checks on | "Your saves go to the main copy, which refuses them. Move your work to a working copy called \'work\'?" (picked: "Move to `work`", `git-operations.md`) |'),
    ('retrofit: the stop lines', '.claude/commands/retrofit-it.md', '/ for a password or key: \'Something in your unsaved changes looks like a password or key, so I didn\'t save it. Move it into your .env file, then run /retrofit-it again.\' / when the scan for passwords and keys stopped without a result: \'I couldn\'t check your changes for passwords and keys: the checking tool stopped without a result I can read. Nothing was saved and nothing was changed. Run /retrofit-it again; if it keeps happening, ask a developer to look at the secret scan (gitleaks) in your project\'s checks.\' / when that tool couldn\'t be set up: \'I couldn\'t set up the tool that checks your changes for passwords and keys, so nothing was checked, saved or changed. It usually means the tool couldn\'t be downloaded or built on this computer. Run /retrofit-it again; if it keeps happening, ask a developer to look at the secret scan (gitleaks) in your project\'s checks.\' / for another check: \'The check [its name] that your project runs before every save stopped the snapshot, so nothing was changed. Fix what it found, or ask a developer, then run /retrofit-it again.\']"'),
    ('E02-S108 git-operations: a crash is not a finding', '.claude/make-it/references/git-operations.md', '**A crash is not a finding.** Say the scan found a password or key only when its own output (its part of pre-commit\'s output, from its `- hook id:` line to the next hook\'s line) names one: gitleaks prints a `RuleID:` line for each one (the hook runs it with `--verbose`) and a count above zero (`leaks found: 2`, `3 leaks found in partial scan`; never `no leaks found`), trufflehog `Found verified result` or `Found unverified result`, detect-private-key `Private key found`, detect-secrets `Potential secrets about to be committed`. A key found ranks first: when a check of the code failed too, say the key, then that check. When the scan for passwords and keys failed without naming one (a `panic:` or a stack trace, a negative `- exit code:` when it was killed, a scan that stopped partway, or output in a form not listed here), the save is still refused: never treat a scan that didn\'t finish as clean. Then say: "I couldn\'t check your changes for passwords and keys: the checking tool stopped without a result I can read. Nothing was saved; your changes are still in your files. Try again; if it keeps happening, ask a developer to look at the secret scan (gitleaks) in your project\'s checks." When pre-commit couldn\'t set the scanner up (it prints `An unexpected error has occurred` after `Initializing environment for` the scanner, when it couldn\'t fetch it, say with no network, or after `Installing environment for` it, before any hook runs), say: "I couldn\'t set up the tool that checks your changes for passwords and keys, so nothing was checked and nothing was saved; your changes are still in your files. It usually means the tool couldn\'t be downloaded or built on this computer. Try again; if it keeps happening, ask a developer to look at the secret scan (gitleaks) in your project\'s checks." Any other hook that refused the save gets the line above, naming that check.'),
    ('E02-S108 wrap-it points at it', '.claude/commands/wrap-it.md', 'Say a password or key was found only when the scan\'s output names one; a scan that stopped without naming one gets the "couldn\'t check" line instead (`git-operations.md`, After the save: A crash is not a finding). The rest of the wrap-up goes on.'),
    ('E02-S108 argo-it points at it', '.claude/commands/argo-it.md', 'a scan for passwords and keys that stopped without naming one: the "couldn\'t check" line, never a found key (`git-operations.md`, After the save: A crash is not a finding)'),
    ('E02-S108 retrofit: the crash line', '.claude/commands/retrofit-it.md', "when the scan for passwords and keys stopped without a result: 'I couldn't check your changes for passwords and keys: the checking tool stopped without a result I can read. Nothing was saved and nothing was changed. Run /retrofit-it again; if it keeps happening, ask a developer to look at the secret scan (gitleaks) in your project's checks.' / when that tool couldn't be set up: 'I couldn't set up the tool that checks your changes for passwords and keys, so nothing was checked, saved or changed. It usually means the tool couldn't be downloaded or built on this computer. Run /retrofit-it again; if it keeps happening, ask a developer to look at the secret scan (gitleaks) in your project's checks.' / for another check:"),
    ('E02-S108 resume-it: the gitleaks rev lines', '.claude/commands/resume-it.md', 'Say one line for what it printed, and nothing when it printed nothing. `RAISED [old] v8.29.1`: "I updated your project\'s scan for passwords and keys (gitleaks [old] to v8.29.1) and saved that one change: the old version can crash on some newer Intel computers, and then every save is refused." `NOT RAISED [old] setup-failed`: "I tried to update your project\'s scan for passwords and keys and couldn\'t set the new version up on this computer, so I left it as it was; I\'ll try again next time." `NOT RAISED [old] save-refused`: "I tried to update your project\'s scan for passwords and keys, but the save was refused, so I left it as it was; I\'ll try again next time." `NOT RAISED [old] unfinished`: the unfinished-update line (top of this skill). `NOT RAISED [old] unsaved`: "Your project\'s scan for passwords and keys needs an update (gitleaks [old] can crash on some newer Intel computers), but its settings file has changes of yours that aren\'t saved, so I left it alone; once they\'re saved or undone, I\'ll update it next time." `NOT RAISED [old] default-branch`: "Your project\'s scan for passwords and keys needs an update (gitleaks [old] can crash on some newer Intel computers); I\'ll make it once your saves go on a working copy instead of the main copy." `NOT RAISED [old] hooks-off`: nothing more (the Q12 line above already says the checks are off; the update waits for them). `NOT RAISED [old] symlink` / `read-only`, and `LEFT AS IS form`: "Your project\'s scan for passwords and keys needs a developer to check it: [its settings file is a link to another file / its settings file can\'t be written / it is written in a form I don\'t change automatically], so I left it as it is. gitleaks should be 8.24.0 or later, because older ones can crash on some newer Intel computers." `REV UNKNOWN [rev]`: "Your project\'s scan for passwords and keys is pinned to [rev], which I can\'t compare with the version that fixed a crash on some newer Intel computers (8.24.0), so I left it as it is; a developer can check it." `SYSTEM GITLEAKS`: "Your project\'s scan for passwords and keys uses a gitleaks installed on this computer or in Docker, which I don\'t update; a developer should make sure it is version 8.24.0 or later, because older ones can crash on some newer Intel computers." Never in the gaps list or its ask.'),
    ('E02-S108 Q08: the version floor', '.claude/make-it/references/build-standards.md', 'The gitleaks hook\'s `rev` is `v8.24.0` or later (the scaffolds pin `v8.29.1`, the newest release that still builds with Go 1.23.8; the quality gate downloads the same version): pre-commit builds the hook with the computer\'s own Go, and an earlier gitleaks built with Go 1.24 or later crashes (`panic: wasm error: invalid table access`) on Intel processors with fast string copying (FSRM), so the save is refused with nothing checked. /resume-it\'s catch-up raises an older `rev` to the scaffold\'s and saves that one change alone, or puts it back when the new version can\'t be set up ("The secret scan\'s version (Q08)") and names a `gitleaks-system` or `gitleaks-docker` hook it can\'t update.'),
    ('deadcode-it saves', '.claude/commands/deadcode-it.md', 'Before the first save (precondition 3\'s "Save them", or the first batch), run the hook check\n(`git-operations.md`, Before any save): `hk="$(git rev-parse --git-path hooks/pre-commit)"; [ ! -f "$(git rev-parse --show-toplevel)/.pre-commit-config.yaml" ] || { [ -x "$hk" ] && grep -qs \'File generated by pre-commit\' "$hk"; } || echo "HOOKS OFF"`. On `HOOKS OFF`, save\nnothing, delete nothing more, and stop with: "I haven\'t saved anything: the checks this project runs before every save (a scan for passwords and keys, and a stop on saving straight to the main copy) are switched off on this computer. Run /resume-it to switch them on." After each save, read the commit\'s exit code:\nanything but 0 means that batch wasn\'t saved -- put its files back as they were, and say so with the\n"couldn\'t save" line (`git-operations.md`, After the save), never "Removed".'),
]
# build-standards.md and ship-it-guide.md are two files each now, with their -2 part: each read as one
PARTS = {'.claude/make-it/references/build-standards.md': ['.claude/make-it/references/build-standards.md', '.claude/make-it/references/build-standards-2.md'],
         '.claude/make-it/references/ship-it-guide.md': ['.claude/make-it/references/ship-it-guide.md', '.claude/make-it/references/ship-it-guide-2.md']}
bad = 0
for label, f, text in UNITS:
    if flat(text) in flat("".join(open(p, encoding="utf-8").read() for p in PARTS.get(f, [f]))):
        print("ok    %s pins: %s" % (f, label))
    else:
        print("FAIL  %s lacks: %s" % (f, label)); bad = 1
sys.exit(bad)
PY
BS=.claude/make-it/references/build-standards.md; BS2=.claude/make-it/references/build-standards-2.md
if grep -q 'Q12\*\* \[Tier 0\] \[WARN\]' "$BS" "$BS2"; then bad "Q12 is still [WARN]"; else ok "Q12 is no longer [WARN]"; fi
if grep -qiE 'where (it is |pre-commit is )?installed' "$BS" "$BS2" "$GO"; then bad "a 'where installed' escape is in the rules"; else ok "no 'where installed' escape in the rules"; fi
if grep -nE -- 'git (commit|push|merge|rebase|am)[^`]*--no-verify' .claude/commands/*.md .claude/make-it/references/*.md >/dev/null; then bad "a skill runs git with --no-verify"; else ok "no skill runs git with --no-verify"; fi
grep -n 'git commit' .claude/commands/try-it.md | grep -q '2>/dev/null' && bad "try-it's save still throws its error away" || ok "try-it's save keeps its error output"
# the scaffolds: hooks that run on any machine, the frontend checks in the container, gitleaks with its rules
for d in "$SC" "$SF"; do
  grep -q '^default_language_version:' "$d/.pre-commit-config.yaml" && bad "$d: hooks still need one exact python" || ok "$d: the hooks run with any python3"
  grep -q 'no-commit-to-branch' "$d/.pre-commit-config.yaml" && grep -q 'id: gitleaks' "$d/.pre-commit-config.yaml" && ok "$d: config has no-commit-to-branch and gitleaks" || bad "$d: config lost a guard"
  # E02-S108: gitleaks before v8.24.0 (go-re2 1.8 / wazero 1.8.2), built with Go >= 1.24, panics on Intel CPUs with FSRM
  python3 -c 'import re,sys; m=re.search(r"gitleaks/gitleaks\n\s+rev: v8\.(\d+)\.", open(sys.argv[1]).read()); sys.exit(0 if m and int(m.group(1))>=24 else 1)' "$d/.pre-commit-config.yaml" \
    && ok "$d: gitleaks is pinned at v8.24.0 or later (no crash on Intel runners)" || bad "$d: gitleaks is pinned before v8.24.0, which crashes on Intel CPUs with Go 1.24+"
  qg="$d/.github/workflows/quality-gate.yml"; hr=$(sed -n '/gitleaks\/gitleaks/{n;s/^ *rev: //p;}' "$d/.pre-commit-config.yaml")
  [ ! -f "$qg" ] || { grep -q "GITLEAKS_VERSION=$hr " "$qg" && ! grep -q 'releases/latest' "$qg"; } \
    && ok "$d: the quality gate downloads the same gitleaks as the hook ($hr), never 'latest'" || bad "$d: the quality gate's gitleaks differs from the hook's $hr, or is 'latest'"
  if [ -f "$qg" ]; then  # the download is checked against a pinned hash before it runs; a wrong hash fails the step
    gstep=$(python3 - "$qg" <<'PY2'
import re, sys, textwrap
t = open(sys.argv[1], encoding="utf-8").read()
a = t.find("- name: Download gitleaks"); b = t.find("\n      - name:", a + 1); step = t[a:b] if a >= 0 else ""
m = re.search(r"run: \|\n((?:\s{10}.*\n)+)", step + "\n")
# its own step, which may not continue on error (a mismatch fails the job); then the scan runs ./gitleaks
print(textwrap.dedent(m.group(1)) + "./gitleaks" if m and "continue-on-error" not in step else "")
PY2
)
    pin=$(printf '%s' "$gstep" | grep -oE '[0-9a-f]{64}' | head -1)
    if [ -z "$pin" ]; then bad "$d: the quality gate runs gitleaks without a download step that checks its hash and fails the job"; else
      Q="$T/qg"; rm -rf "$Q"; mkdir -p "$Q/bin" "$Q/w" "$Q/pkg"; printf '#!/bin/sh\necho FAKE-GITLEAKS-RAN\n' > "$Q/pkg/gitleaks"; chmod +x "$Q/pkg/gitleaks"
      tar -czf "$Q/gl.tgz" -C "$Q/pkg" gitleaks; good=$( (sha256sum "$Q/gl.tgz" 2>/dev/null || shasum -a 256 "$Q/gl.tgz") | cut -c1-64)
      printf '#!/bin/sh\nout=""; while [ $# -gt 0 ]; do case $1 in -o) out=$2; shift;; esac; shift; done\n[ -n "$out" ] && cp "%s" "$out" || cat "%s"\n' "$Q/gl.tgz" "$Q/gl.tgz" > "$Q/bin/curl"; chmod +x "$Q/bin/curl"
      command -v sha256sum >/dev/null || printf '#!/bin/sh\nexec shasum -a 256 "$@"\n' > "$Q/bin/sha256sum"; chmod +x "$Q/bin/sha256sum" 2>/dev/null
      o1=$(cd "$Q/w" && PATH="$Q/bin:$PATH" bash -e -c "${gstep//$pin/$good}" 2>&1); r1=$?; rm -f "$Q/w/"*
      o2=$(cd "$Q/w" && PATH="$Q/bin:$PATH" bash -e -c "${gstep//$pin/0000000000000000000000000000000000000000000000000000000000000000}" 2>&1); r2=$?
      [ "$r1" = 0 ] && case $o1 in *FAKE-GITLEAKS-RAN*) true ;; *) false ;; esac && [ "$r2" != 0 ] && case $o2 in *FAKE-GITLEAKS-RAN*) false ;; *) true ;; esac \
        && ok "$d: the quality gate runs gitleaks only when the download matches the pinned hash (a wrong hash fails the step)" || bad "$d: the quality gate's hash check doesn't hold (right: $r1, wrong: $r2)"
      sums=$(command curl -sfL "https://github.com/gitleaks/gitleaks/releases/download/$hr/gitleaks_${hr#v}_checksums.txt" 2>/dev/null)
      if [ -z "$sums" ]; then echo "SKIPPED  the quality gate's pinned hash against gitleaks' published checksums: couldn't download them -- NOT PROVEN here"
      else printf '%s\n' "$sums" | grep -q "^$pin  gitleaks_${hr#v}_linux_x64.tar.gz$" && ok "$d: the pinned hash is gitleaks' published one for $hr linux_x64" || bad "$d: the pinned hash isn't gitleaks' published one for $hr"; fi
    fi
  fi
  [ "$(grep -c 'entry: bash scripts/precommit-in-container.sh' "$d/.pre-commit-config.yaml")" = 2 ] && [ -x "$d/scripts/precommit-in-container.sh" ] && ! grep -q 'npx ' "$d/.pre-commit-config.yaml" \
    && ok "$d: eslint and prettier run through the container script, never npx on the host" || bad "$d: a frontend hook still needs the app's packages on the host"
  python3 -c 'import sys,tomllib; d=tomllib.load(open(sys.argv[1],"rb")); a=d.get("allowlist",{}); ps=a.get("paths",[])
sys.exit(0 if d.get("extend",{}).get("useDefault") is True and all(p.startswith(("^","(^|/)")) for p in ps) and not any("tests/" in p or "mock-services/" in p for p in ps) else 1)' "$d/.gitleaks.toml" \
    && ok "$d: .gitleaks.toml keeps the default rules, allowlists no folder, anchors every path" || bad "$d: .gitleaks.toml has no rules, or allowlists a folder"
done
sk=$(python3 - "$MK" <<'PY'
import re, sys
t = open(sys.argv[1], encoding="utf-8").read()
b = re.search(r"^41c\. .*?```bash\n(.*?)\n```", t, re.S | re.M)
print(";".join(sorted(set(re.findall(r"SKIP=(\S+)", b.group(1) if b else "")))))
PY
)
[ "$sk" = "no-commit-to-branch,eslint,prettier" ] && ok "41c's first save skips only no-commit-to-branch and the container checks (ruff runs on it)" || bad "41c skips more than it should: $sk"
cmp -s "$SC/scripts/precommit-in-container.sh" "$SF/scripts/precommit-in-container.sh" && ok "both scaffolds ship the same container script" || bad "the scaffolds' container scripts differ"

# --- Part 2: the hook check, and try-it's save line, run as written ----------------------------------
gate_line=$(python3 - "$GO" <<'PY'
import re, sys
t = open(sys.argv[1], encoding="utf-8").read()
m = re.search(r"### Before any save.*?```bash\n(.*?)\n```", t, re.S)
print(m.group(1) if m else "")
PY
)
if [ -z "$gate_line" ]; then bad "no hook check found in git-operations.md to run"; else
  git init -q -b main "$T/g" && cd "$T/g"
  [ -z "$(bash -c "$gate_line")" ] && ok "check: no .pre-commit-config.yaml -> nothing printed (saves as before)" || bad "check: a project without pre-commit was stopped"
  echo 'repos: []' > .pre-commit-config.yaml
  [ "$(bash -c "$gate_line")" = "HOOKS OFF" ] && ok "check: config and no hook -> HOOKS OFF" || bad "check: config and no hook was not stopped"
  mkdir -p sub && [ "$(cd sub && bash -c "$gate_line")" = "HOOKS OFF" ] && ok "check: run from a subfolder -> HOOKS OFF" || bad "check: missed from a subfolder"
  printf '#!/bin/sh\nexit 0\n' > .git/hooks/pre-commit; chmod +x .git/hooks/pre-commit
  [ "$(bash -c "$gate_line")" = "HOOKS OFF" ] && ok "check: some other pre-commit hook -> HOOKS OFF" || bad "check: a hook that isn't pre-commit's passed"
  printf '#!/usr/bin/env bash\n# File generated by pre-commit: https://pre-commit.com\n' > .git/hooks/pre-commit
  [ -z "$(bash -c "$gate_line")" ] && ok "check: pre-commit's hook -> nothing printed" || bad "check: pre-commit's own hook was refused"
  chmod -x .git/hooks/pre-commit
  [ "$(bash -c "$gate_line")" = "HOOKS OFF" ] && ok "check: pre-commit's hook that can't be run (git skips it) -> HOOKS OFF" || bad "check: a hook git would skip passed"
  chmod +x .git/hooks/pre-commit
  git config core.hooksPath "$T/elsewhere"
  [ "$(bash -c "$gate_line")" = "HOOKS OFF" ] && ok "check: core.hooksPath points away from the hook -> HOOKS OFF" || bad "check: core.hooksPath hid a missing hook"
  git config --unset core.hooksPath
  git worktree add -q "$T/g-wt" -b wt 2>/dev/null; cp .pre-commit-config.yaml "$T/g-wt/"
  [ -z "$(cd "$T/g-wt" && bash -c "$gate_line")" ] && ok "check: a worktree shares the repo's hook" || bad "check: a worktree was stopped though the hook is there"
  cd - >/dev/null
fi
# try-it's save, run as written under a hook that refuses: its exit code and the hook's words reach the skill
tryline=$(python3 - <<'PY'
import re
t = open(".claude/commands/try-it.md", encoding="utf-8").read()
m = re.search(r"stage and commit any fixes: `([^`]*git commit[^`]*)`", t)
print(m.group(1) if m else "")
PY
)
if [ -z "$tryline" ]; then bad "no try-it save line found to run"; else
  git init -q -b main "$T/tr" && cd "$T/tr" && git config user.name t && git config user.email t@example.invalid
  git commit -q --allow-empty -m base; printf '#!/bin/sh\necho "refused by the test hook" >&2\nexit 1\n' > .git/hooks/pre-commit; chmod +x .git/hooks/pre-commit
  echo x > fix.txt
  out=$(bash -c "$tryline" 2>&1); rc=$?
  [ "$rc" != 0 ] && case $out in *"refused by the test hook"*) true ;; *) false ;; esac && [ "$(git rev-list --count HEAD)" = 1 ] \
    && ok "try-it's save under a refusing hook: non-zero exit and the hook's words come back, nothing saved" || bad "try-it's save hid a refusal (exit $rc: $out)"
  rm -f .git/hooks/pre-commit; git add -A; git commit -q -m clean; out=$(bash -c "$tryline" 2>&1); rc=$?
  [ "$rc" = 0 ] && ok "try-it's save with nothing to save exits 0 (not read as a refusal)" || bad "try-it's save with nothing to save failed ($rc: $out)"
  cd - >/dev/null
fi

# "Move to work" and "Bring work level after a ship", run as written (git-operations.md, The branch)
blk() { python3 - "$GO" "$1" <<'PY'
import re, sys
t = open(sys.argv[1], encoding="utf-8").read()
m = re.search(r"\*\*" + re.escape(sys.argv[2]) + r".*?```bash\n(.*?)\n```", t, re.S)
print(m.group(1) if m else "")
PY
}
mv_blk=$(blk 'Move to `work`.**'); lv_blk=$(blk 'Bring `work` level after a ship.**')
repo() { rm -rf "$1"; git init -q -b main "$1"; (cd "$1" && git config user.name t && git config user.email t@example.invalid && echo a > a.txt && git add a.txt && git commit -q -m one); }
if [ -z "$mv_blk" ] || [ -z "$lv_blk" ]; then bad "the move and level blocks aren't in git-operations.md"; else
  repo "$T/mv1"; cd "$T/mv1"; echo unsaved >> a.txt
  [ "$(bash -c "$mv_blk")" = MOVED ] && [ "$(git branch --show-current)" = work ] && grep -q unsaved a.txt && ok "move: on main -> on work, unsaved changes kept" || bad "move: didn't move to work with the changes"
  [ -z "$(bash -c "$mv_blk")" ] && ok "move: already on work -> nothing" || bad "move: ran again on work"
  repo "$T/mv2"; cd "$T/mv2"; git branch work; echo b >> a.txt; git commit -qam two
  out=$(bash -c "$mv_blk"); [ "$out" = "WORK DIFFERS" ] && [ "$(git branch --show-current)" = main ] && ok "move: a work branch without main's head -> WORK DIFFERS, stays on main" || bad "move: switched to a work branch that lacks main's saves ($out)"
  git branch -f work main; [ "$(bash -c "$mv_blk")" = MOVED ] && [ "$(git branch --show-current)" = work ] && ok "move: a work branch that has main's head -> switched to it" || bad "move: didn't switch to a work branch holding main's head"
  # level: a GitHub stand-in, then the three cases
  git init -q --bare "$T/origin.git"; repo "$T/lv"; cd "$T/lv"; git remote add origin "$T/origin.git"; git push -q origin main; git remote set-head origin main
  git switch -q -c work
  [ -z "$(bash -c "$lv_blk")" ] && ok "level: work level with main -> nothing" || bad "level: acted on a level branch"
  echo feature >> a.txt; git commit -qam feature
  [ "$(bash -c "$lv_blk")" = "UNSHIPPED SAVES" ] && [ "$(git log -1 --format=%s)" = feature ] && ok "level: work holds an unshipped save -> left as it is" || bad "level: an unshipped save was touched"
  # the pull request is squash-merged on GitHub: main gets one new save with work's change
  git clone -q "$T/origin.git" "$T/gh" && (cd "$T/gh" && git config user.name t && git config user.email t@example.invalid)
  (cd "$T/gh" && git fetch -q "$T/lv" work && git merge -q --squash FETCH_HEAD && git commit -qm "feature (#1)" && git push -q origin main)
  echo unsaved > b.txt
  [ "$(bash -c "$lv_blk")" = "BROUGHT LEVEL" ] && [ "$(git rev-parse work)" = "$(git rev-parse origin/main)" ] && [ -e b.txt ] && ok "level: merged and behind -> work restarts from main, unsaved changes kept" || bad "level: a merged work branch wasn't brought level"
  cd "$OLDROOT"
fi

# --- Part 3: real behaviour ---------------------------------------------------------------------------
skip3() { echo "SKIPPED  Part 3 (real saves through the scaffold's hooks): $1 -- NOT PROVEN on this machine"; [ -z "${CI:-}" ] || bad "Part 3 skipped in CI: $1"; }
block41=$(python3 - "$MK" <<'PY'
import re, sys
t = open(sys.argv[1], encoding="utf-8").read()
m = re.search(r"^41c\. .*?```bash\n(.*?)\n```", t, re.S | re.M)
print(m.group(1) if m else "")
PY
)
key() { python3 -c 'import secrets,string; a=string.ascii_letters+string.digits; print("gh"+"p_"+"".join(secrets.choice(a) for _ in range(36)))'; }
newapp() {  # a throwaway copy of the scaffold with its placeholders filled, git started, an identity set
  rm -rf "$1"; mkdir -p "$1"
  rsync -a --exclude README.md "$OLDROOT/$SC/" "$1/"
  (cd "$1" && grep -rlI '\[APP_SLUG\]\|\[APP_NAME\]' . | xargs sed -i.bak -e 's/\[APP_SLUG\]/guards-test/g' -e 's/\[APP_NAME\]/Guards Test/g' && find . -name '*.bak' -delete
   git init -q -b main . && git config user.name "git guards test" && git config user.email "guards@example.invalid")
}
finished() {  # E02-S124: step 41c saves only a finished build -- a README.md and the repo's own seal, as steps 13 and 40b leave it
  printf '# Guards Test\n\nA throwaway app for the git guards test.\n' > "$1/README.md"
  printf '{"checks_run": ["static analysis"], "deep_audit": "not run: test", "findings_fixed": 0, "findings_open": 0}\n' > "$T/results.json"
  (cd "$1" && python3 -I "$OLDROOT/.claude/make-it/scripts/watermark.py" seal --skill make-it --results "$T/results.json" --framework "$OLDROOT/.claude/make-it" >/dev/null) \
    && [ -s "$1/.make-it/manifest.json" ] && [ -s "$1/MAKE-IT.md" ] || bad "the throwaway app could not be sealed"
}
OLDROOT=$PWD
if ! command -v pre-commit >/dev/null 2>&1; then skip3 "pre-commit is not installed"
elif ! command -v rsync >/dev/null 2>&1; then skip3 "rsync is not installed"
elif [ -z "$block41" ]; then bad "no step 41c block found in make-it.md to run"
else
  # 1. a token in the build's first save stops it: gitleaks scans the first save
  # sealed with the token in it, as a build would be: step 41c's seal check passes, and gitleaks is what stops the save
  newapp "$T/first"; cd "$T/first"
  k=$(key); printf 'TOKEN = "%s"\n' "$k" > backend/app/settings_local.py; finished "$T/first"
  out=$(bash -c "$block41" 2>&1)
  if ! pre-commit install-hooks >"$T/ih" 2>&1; then skip3 "the hooks could not be fetched (no network?): $(tail -2 "$T/ih" | tr '\n' ' ')"
  else
    case $out in *"FIRST SAVE REFUSED"*) [ -z "$(git rev-parse -q --verify HEAD)" ] && ! printf '%s' "$out" | grep -qF "$k" && ok "41c: a token in the first save stops it (gitleaks scanned it), unsaved, the token not printed" || bad "41c: refused, but saved or printed the token" ;;
      *) bad "41c: the first save went through with a token in it: $out" ;; esac
    rm -f backend/app/settings_local.py; finished "$T/first"  # the token moved out: sealed again, as step 41c's bullets say
    # 2. as written, twice: hooks on, one save on main, ends on work; the second run changes nothing
    out=$(bash -c "$block41" 2>&1); out2=$(bash -c "$block41" 2>&1)
    if [ "${out##*$'\n'}" = "HOOKS ON" ] && [ "${out2##*$'\n'}" = "HOOKS ON" ] && [ -x .git/hooks/pre-commit ] && [ "$(git rev-list --count main)" = 1 ] && [ "$(git log -1 --format=%s main)" = "Initial build" ] && [ "$(git branch --show-current)" = work ] && [ "$(git rev-list --count HEAD)" = 1 ]; then
      ok "41c, run as written twice: hooks on, one save on main (Initial build), the project on work, the second run a no-op"
    else bad "41c did not end with HOOKS ON on work: $out / $out2"; fi
    # 3. a save on main is refused by no-commit-to-branch
    git switch -q main; echo more >> .gitignore; git add .gitignore
    if git commit -q -m "straight to main" >"$T/c1" 2>&1; then bad "a save straight to main went through"
    else grep -q "commit to branch" "$T/c1" && ok "a save straight to main is refused by no-commit-to-branch" || bad "a save to main failed, but not by no-commit-to-branch: $(tail -3 "$T/c1")"; fi
    git reset -q --hard; git switch -q work
    # 3b. a send, with the real outside checks: held-build runs and no other check does (one whose maker marks it for a send too
    # would show here), and a held version is refused. Everything else about the stop: test-held-build-stop.sh, with stand-ins.
    sends() { grep -E '\.\.\..*(Passed|Failed|Skipped)$' "$1" | sed 's/\.\.\..*[.)]/ /'; }
    git init -q --bare "$T/first.git"; git remote add origin "$T/first.git"
    if git push origin work >"$T/s1" 2>&1 && [ "$(sends "$T/s1")" = "a held build is not sent Passed" ]; then ok "a send runs held-build and no other check (the real ones, at the versions the scaffold pins)"
    else bad "a send was refused, or ran other checks than held-build: $(sends "$T/s1" | tr '\n' ';') $(tail -3 "$T/s1" | tr '\n' ' ')"; fi
    printf 'Build held: 1 serious safety problem(s) still open -- a test. This version has not been sent.\n' > .make-it-state.md
    if ! { git add .make-it-state.md && git commit -q -m "a hold"; } >"$T/s2" 2>&1; then bad "the save of a hold was refused: $(tail -3 "$T/s2" | tr '\n' ' ')"
    elif git push origin work >"$T/s3" 2>&1; then bad "a held version was sent"
    else [ "$(sends "$T/s3")" = "a held build is not sent Failed" ] && grep -q '^Build held: 1 serious' "$T/s3" && ok "a held version is refused at a send, with its line" || bad "a held version was refused, but not by held-build alone: $(sends "$T/s3" | tr '\n' ';')"; fi
    git reset -q --hard "$(git rev-parse main)"; git remote remove origin
    # 4. keys in backend/tests/ and mock-services/ are found (no folder is allowlisted)
    for f in backend/tests/test_planted.py mock-services/planted/server.py; do
      mkdir -p "$(dirname "$f")"; k=$(key); printf 'TOKEN = "%s"\n' "$k" > "$f"; git add "$f"
      if git commit -q -m "a key" >"$T/c2" 2>&1; then bad "a key in $f went through"; git reset -q --hard HEAD~1
      else
        grep -q "Detect hardcoded secrets.*Failed" "$T/c2" && ok "a key in $f is refused by gitleaks" || bad "a key in $f was refused, but not by gitleaks: $(grep -E 'Failed|Passed' "$T/c2" | tr '\n' ' ')"
        grep -qF "$k" "$T/c2" && bad "the refusal of a key in $f printed the key" || ok "the refusal of a key in $f doesn't print the key"
        git reset -q
      fi
      rm -rf "$(dirname "$f")/planted" "$f"
    done
    # control: the old allowlist (a tests/ folder entry, no default rules) lets the same key through
    cp .gitleaks.toml "$T/gl.toml"; printf 'title = "old"\n[allowlist]\n  paths = [\x27\x27\x27tests/\x27\x27\x27]\n' > .gitleaks.toml
    k=$(key); printf 'TOKEN = "%s"\n' "$k" > backend/tests/test_planted.py; git add .gitleaks.toml backend/tests/test_planted.py
    git commit -q -m control >"$T/c3" 2>&1 && git reset -q --soft HEAD~1
    grep -q "Detect hardcoded secrets.*Passed" "$T/c3" && ok "control: with the old allowlist gitleaks lets the same key through (the fix is what catches it)" \
      || bad "control: gitleaks refused the key even with the old allowlist -- the key test proves nothing about the fix"
    git reset -q
    cp "$T/gl.toml" .gitleaks.toml; rm -f backend/tests/test_planted.py; git checkout -q -- . 2>/dev/null
    # 5. a .tsx and a .py save on work with Docker absent: the frontend checks say they skipped, the save goes through
    # Docker absent: a docker that can't run, first on the PATH (git and the rest stay where they are)
    mkdir -p "$T/nodocker"; printf '#!/bin/sh\nexit 127\n' > "$T/nodocker/docker"; chmod +x "$T/nodocker/docker"
    printf 'export const planted = "hello";\n' > frontend/lib/planted.ts
    printf 'export function Planted() {\n  return <p>hello</p>;\n}\n' > frontend/components/planted.tsx
    printf 'def planted() -> str:\n    return "hello"\n' > backend/app/planted.py
    git add frontend/lib/planted.ts frontend/components/planted.tsx backend/app/planted.py
    if PATH="$T/nodocker:$PATH" git commit -m "frontend and backend, no Docker" >"$T/c4" 2>&1; then
      grep -q "SKIPPED: the eslint check of your frontend code, because Docker isn't running" "$T/c4" && grep -q "CI runs this check" "$T/c4" \
        && ok "no Docker: a .tsx and a .py save go through, the frontend checks print their skip line" || bad "no Docker: saved without the skip line: $(grep -i eslint "$T/c4")"
    else bad "no Docker: a .tsx/.py save was refused: $(tail -6 "$T/c4")"; fi
    # 6. with Docker: the frontend checks run in the container -- a clean change passes, a badly formatted one is refused
    if command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
      printf 'export const planted2 = "hello";\n' > frontend/lib/planted2.ts; git add frontend/lib/planted2.ts
      s=$(date +%s)
      if git commit -m "frontend with Docker" >"$T/c5" 2>&1; then
        grep -q "SKIPPED" "$T/c5" && bad "with Docker: the frontend checks skipped: $(grep SKIPPED "$T/c5")" || ok "with Docker: a clean .ts save passes eslint and prettier in the container ($(( $(date +%s) - s ))s, first run builds the packages)"
      else bad "with Docker: a clean .ts save was refused: $(tail -8 "$T/c5")"; fi
      printf 'export   const   ugly={a:1}\n' > frontend/lib/ugly.ts; git add frontend/lib/ugly.ts
      s=$(date +%s)
      if git commit -m "badly formatted" >"$T/c6" 2>&1; then bad "with Docker: a badly formatted file was saved"
      else grep -qi "prettier.*Failed\|eslint.*Failed" "$T/c6" && ok "with Docker: a badly formatted .ts file is refused by the container checks ($(( $(date +%s) - s ))s, warm)" || bad "with Docker: refused, but not by the frontend checks: $(tail -6 "$T/c6")"; fi
      git reset -q; rm -f frontend/lib/ugly.ts
    else echo "SKIPPED  Part 3.6 (frontend checks in the container): Docker isn't running here -- NOT PROVEN on this machine"
      [ -z "${CI:-}" ] || bad "Part 3.6 skipped in CI: the runner has Docker"; fi
    # E02-S124: the seal's stamp (file hashes beside names like auth.py, which gitleaks' default rules read as keys) is on
    # the starter's allowlist, so a sealed build's first save goes through. Control: the same copy without that one
    # line is refused, gitleaks naming the stamp. The stamp itself is saved as the seal wrote it.
    # Each copy is sealed as it is run (step 41c's seal check refuses a seal its files no longer match).
    newapp "$T/stamp"; cd "$T/stamp"; cp .gitleaks.toml "$T/gl-stamp.toml"
    grep -vF "'''^backend/make-it-stamp\\.json\$'''," "$T/gl-stamp.toml" > .gitleaks.toml; finished "$T/stamp"
    if [ "$(wc -l < "$T/gl-stamp.toml")" -ne "$(( $(wc -l < .gitleaks.toml) + 1 ))" ]; then bad "the starter's .gitleaks.toml has no line for the seal's stamp to take out"
    else
      out=$(bash -c "$block41" 2>&1)
      case $out in *"FIRST SAVE REFUSED"*) [ -z "$(git rev-parse -q --verify HEAD)" ] && [ "$(printf '%s\n' "$out" | grep -c 'File: *backend/make-it-stamp\.json')" -gt 0 ] \
          && ok "control: without the stamp's line in .gitleaks.toml, a sealed build's first save is refused, gitleaks naming backend/make-it-stamp.json" \
          || bad "control: the first save was refused without the stamp's line, but gitleaks didn't name backend/make-it-stamp.json" ;;
        *) bad "control: without the stamp's line in .gitleaks.toml, a sealed build's first save went through -- the line proves nothing" ;; esac
    fi
    cp "$T/gl-stamp.toml" .gitleaks.toml; finished "$T/stamp"; cp backend/make-it-stamp.json "$T/stamp.json"
    out=$(bash -c "$block41" 2>&1)
    if [ "${out##*$'\n'}" = "HOOKS ON" ] && [ "$(git rev-list --count main 2>/dev/null)" = 1 ] && git show main:backend/make-it-stamp.json 2>/dev/null | cmp -s - "$T/stamp.json"; then
      ok "a sealed build's first save goes through with the starter's .gitleaks.toml, the stamp saved as the seal wrote it"
    else bad "a sealed build's first save was refused with the starter's .gitleaks.toml: $(printf '%s\n' "$out" | grep -E 'FIRST SAVE|File:|RuleID' | head -6 | tr '\n' ' ')"; fi
    cd "$OLDROOT"
    # 7. ruff and ruff-format, at the version the scaffold's config pins, are clean on a fresh copy of the scaffold
    newapp "$T/ruff"; cd "$T/ruff"; git add -A
    pre-commit run ruff --all-files >"$T/r1" 2>&1; r1=$?; pre-commit run ruff-format --all-files >"$T/r2" 2>&1; r2=$?
    [ "$r1" = 0 ] && ok "the scaffold passes its own ruff hook (the pinned version, all files, nothing to fix)" || bad "the scaffold fails its ruff hook: $(grep -E '^[a-z].*:[0-9]+:[0-9]+:|Found' "$T/r1" | head -5 | tr '\n' ' ')"
    [ "$r2" = 0 ] && ok "the scaffold passes its own ruff-format hook" || bad "the scaffold fails ruff-format: $(grep -i 'reformat' "$T/r2" | head -3 | tr '\n' ' ')"
    cd "$OLDROOT"
    # 8. /retrofit-it's snapshot, run as written: the project's lint hooks don't stop it, a secret does
    snap=$(python3 - <<'PY'
import re
t = open(".claude/commands/retrofit-it.md", encoding="utf-8").read()
m = re.search(r"Run it from the app folder:\n\n```bash\n(.*?)\n```", t, re.S)
print(m.group(1) if m else "")
PY
)
    if [ -z "$snap" ]; then bad "no retrofit snapshot block found to run"; else
      L="$T/legacy"; rm -rf "$L" "$L.pre-retrofit"; mkdir -p "$L" && cd "$L" && git init -q -b main . && git config user.name t && git config user.email t@example.invalid
      printf 'repos:\n  - repo: local\n    hooks:\n      - id: flake8\n        name: a lint check this legacy app fails\n        entry: "false"\n        language: system\n  - repo: https://github.com/gitleaks/gitleaks\n    rev: v8.29.1\n    hooks:\n      - id: gitleaks\n' > .pre-commit-config.yaml
      echo "x = 1" > app.py; git add -A; SKIP=flake8 git commit -q -m legacy; pre-commit install >/dev/null
      echo "y = 2" >> app.py
      out=$(bash -c "$snap" 2>&1)
      case $out in *"snapshot: tag "*) [ "$(git log -1 --format=%s)" = "Save pre-retrofit state" ] && ok "retrofit snapshot: a lint hook the app fails doesn't stop it (saved with the security hooks only)" || bad "retrofit snapshot: tagged without saving the changes" ;;
        *) bad "retrofit snapshot: the app's lint hook stopped it: $out"
           SKIP=flake8 pre-commit run 2>&1 | tail -15 ;; esac
      git tag -d "$(git tag | head -1)" >/dev/null; rm -rf "$L.pre-retrofit"
      # hooks it doesn't know (an official gitleaks id, trufflehog, anything else) run; a known lint id is skipped
      printf 'repos:\n  - repo: local\n    hooks:\n' > .pre-commit-config.yaml
      for id in gitleaks-system trufflehog our-own-check; do
        printf '      - id: %s\n        name: %s\n        entry: touch ran-%s\n        language: system\n        pass_filenames: false\n' "$id" "$id" "$id" >> .pre-commit-config.yaml
      done
      printf '      - id: ruff\n        name: ruff\n        entry: "false"\n        language: system\n' >> .pre-commit-config.yaml
      git add .pre-commit-config.yaml; SKIP=ruff,gitleaks-system,trufflehog,our-own-check git commit -q -m hooks; echo "z = 3" >> app.py
      out=$(bash -c "$snap" 2>&1)
      [ -e ran-gitleaks-system ] && [ -e ran-trufflehog ] && [ -e ran-our-own-check ] && case $out in *"snapshot: tag "*) true ;; *) false ;; esac \
        && ok "retrofit snapshot: gitleaks-system, trufflehog and an unknown check run on it; the ruff id that fails is skipped" || bad "retrofit snapshot: a hook it doesn't know was skipped, or ruff stopped it: $out"
      git tag -d "$(git tag | head -1)" >/dev/null; rm -rf "$L.pre-retrofit" ran-*
      sed -i.bak 's/entry: touch ran-our-own-check/entry: "false"/' .pre-commit-config.yaml && rm -f .pre-commit-config.yaml.bak
      git add .pre-commit-config.yaml; SKIP=our-own-check,ruff git commit -q -m failing-hook; echo "w = 4" >> app.py
      out=$(bash -c "$snap" 2>&1)
      case $out in *"SNAPSHOT FAILED: the check 'our-own-check' your project runs before every save stopped it"*) ok "retrofit snapshot: an unknown check that fails stops it, named" ;;
        *) bad "retrofit snapshot: an unknown failing check wasn't named: $(printf '%s' "$out" | tail -2)" ;; esac
      rm -rf "$L.pre-retrofit" ran-*; git checkout -q -- app.py
      # E02-S108: the secret scan's own outcome decides the line -- a finding it names, a crash, a kill, a partial
      # scan, a tool that couldn't be set up each get their own; one stub per finding form, so dropping one is caught
      key_line="SNAPSHOT FAILED: what looks like a password or key is in your unsaved changes"
      crash="SNAPSHOT FAILED: the scan for passwords and keys stopped without a result I can read"
      setup="SNAPSHOT FAILED: the tool that checks for passwords and keys couldn't be set up, so nothing was checked"
      stubcfg() {  # $1 = the secret hook's id; $2 = "lint" to put a failing lint hook first
        printf 'repos:\n  - repo: local\n    hooks:\n' > .pre-commit-config.yaml
        [ "${2:-}" = lint ] && printf '      - id: our-own-lint\n        name: our-own-lint\n        entry: "false"\n        language: system\n        pass_filenames: false\n' >> .pre-commit-config.yaml
        [ "${2:-}" = bigfile ] && printf 'echo "leaks found: 3.bin (600 KB) exceeds 500 KB."; exit 1\n' > big.sh && printf '      - id: check-added-large-files\n        name: check for added large files\n        entry: bash big.sh\n        language: system\n        pass_filenames: false\n' >> .pre-commit-config.yaml
        printf '      - id: %s\n        name: %s\n        entry: bash stub.sh\n        language: system\n        pass_filenames: false\n' "$1" "$1" >> .pre-commit-config.yaml
      }
      for c in rule-lines count partial-count partial-none panic signal private-key trufflehog detect-secrets lint-then-key bigfile-then-crash; do
        id=gitleaks; extra=""
        case $c in
          rule-lines) printf 'echo "Finding:     TOKEN = \\"REDACTED\\""\necho "RuleID:      github-pat"\necho "File:        app.py"\necho "Line:        1"\nexit 1\n' > stub.sh; want=$key_line ;;
          count) printf 'echo "WRN leaks found: 2"\nexit 1\n' > stub.sh; want=$key_line ;;
          partial-count) printf 'echo "ERR failed to scan Git repository"\necho "WRN 3 leaks found in partial scan"\nexit 1\n' > stub.sh; want=$key_line ;;
          partial-none) printf 'echo "ERR failed to scan Git repository"\necho "WRN no leaks found in partial scan"\nexit 1\n' > stub.sh; want=$crash ;;
          panic) printf 'echo "panic: wasm error: invalid table access"; echo; echo "goroutine 1 [running]:"\necho "github.com/wasilibs/go-re2/internal.newRE(...)"\nexit 2\n' > stub.sh; want=$crash ;;
          signal) printf 'kill -9 $$\n' > stub.sh; want=$crash ;;
          private-key) id=detect-private-key; printf 'echo "Private key found: keys.pem"\nexit 1\n' > stub.sh; want=$key_line ;;
          trufflehog) id=trufflehog; printf 'echo "Found unverified result 🐷🔑❓"\nexit 183\n' > stub.sh; want=$key_line ;;
          detect-secrets) id=detect-secrets; printf 'echo "ERROR: Potential secrets about to be committed to git repo!"\nexit 1\n' > stub.sh; want=$key_line ;;
          bigfile-then-crash) extra=bigfile; printf 'echo "panic: wasm error: invalid table access"\nexit 2\n' > stub.sh; want=$crash ;;
          lint-then-key) extra=lint; printf 'echo "RuleID:      github-pat"\necho "WRN leaks found: 1"\nexit 1\n' > stub.sh; want=$key_line ;;
        esac
        stubcfg "$id" $extra
        git add -A; SKIP=$id,our-own-lint,check-added-large-files git commit -q -m "stub $c"; echo "s = '$c'" >> app.py
        out=$(bash -c "$snap" 2>&1)
        [ "$(printf '%s' "$out" | tail -1)" = "$want" ] && [ "$(git log -1 --format=%s)" = "stub $c" ] \
          && ok "retrofit snapshot: a secret scan that ends in '$c' gets its own line, and saves nothing" || bad "retrofit snapshot: a secret scan that ends in '$c' said: $(printf '%s' "$out" | tail -1)"
        rm -rf "$L.pre-retrofit"; git checkout -q -- app.py
      done
      git rm -q -f stub.sh big.sh
      # the scanner can't be set up (pre-commit's install error, before any hook runs): its own line, nothing saved
      G="$T/fake-gitleaks"; rm -rf "$G"; mkdir -p "$G"; (cd "$G" && git init -q -b main . && printf -- '- id: gitleaks\n  name: Detect hardcoded secrets\n  entry: gitleaks\n  language: python\n  pass_filenames: false\n' > .pre-commit-hooks.yaml \
        && printf 'raise SystemExit("cannot be built")\n' > setup.py && git add -A && git -c user.name=t -c user.email=t@example.invalid commit -qm x)
      printf 'repos:\n  - repo: %s\n    rev: %s\n    hooks:\n      - id: gitleaks\n' "$G" "$(git -C "$G" rev-parse HEAD)" > .pre-commit-config.yaml
      git add -A; SKIP=gitleaks git commit -q -m "stub setup"; echo "s = 'setup'" >> app.py
      out=$(bash -c "$snap" 2>&1)
      [ "$(printf '%s' "$out" | tail -1)" = "$setup" ] && [ "$(git log -1 --format=%s)" = "stub setup" ] \
        && ok "retrofit snapshot: a scanner that can't be set up gets its own line, and saves nothing" || bad "retrofit snapshot: a scanner that can't be set up said: $(printf '%s' "$out" | tail -1)"
      rm -rf "$L.pre-retrofit"; git checkout -q -- app.py
      # no network: pre-commit stops while fetching the scanner (Initializing environment for ...), before installing it
      printf 'repos:\n  - repo: %s\n    rev: v8.29.1\n    hooks:\n      - id: gitleaks\n' "$T/no-such-host/gitleaks/gitleaks" > .pre-commit-config.yaml
      git add -A; pre-commit uninstall >/dev/null; git commit -q -m "stub offline"; pre-commit install >/dev/null; echo "s = 'offline'" >> app.py
      out=$(bash -c "$snap" 2>&1)
      [ "$(printf '%s' "$out" | tail -1)" = "$setup" ] && [ "$(git log -1 --format=%s)" = "stub offline" ] \
        && ok "retrofit snapshot: a scanner that can't be fetched (no network) gets the set-up line, and saves nothing" || bad "retrofit snapshot: a scanner that can't be fetched said: $(printf '%s' "$out" | tail -1)"
      rm -rf "$L.pre-retrofit"; git checkout -q -- app.py
      printf 'repos:\n  - repo: https://github.com/gitleaks/gitleaks\n    rev: v8.29.1\n    hooks:\n      - id: gitleaks\n' > .pre-commit-config.yaml
      git add -A; git commit -q -m back
      k=$(key); printf 'TOKEN = "%s"\n' "$k" > keys.py
      out=$(bash -c "$snap" 2>&1)
      case $out in *"SNAPSHOT FAILED: "*"password or key"*) printf '%s' "$out" | grep -qF "$k" && bad "retrofit snapshot: the refusal printed the key" || ok "retrofit snapshot: a key in the unsaved changes stops it, with the true line" ;;
        *) bad "retrofit snapshot: a key didn't stop it, or the line is wrong: $(printf '%s' "$out" | tail -2)" ;; esac
      cd "$OLDROOT"
    fi
  fi
    # E02-S108: /resume-it raises an old gitleaks rev -- only that line, saved alone, behind the skill's own checks
    cd "$OLDROOT"
    gl_blk=$(python3 - <<'PY2'
import re, textwrap
t = open(".claude/commands/resume-it.md", encoding="utf-8").read()
m = re.search(r"\*\*The secret scan's version \(Q08\):\*\*.*?```bash\n(.*?)\n *```", t, re.S)
print(textwrap.dedent(m.group(1)) if m else "")   # the block sits in a list item: run it dedented, as written
PY2
)
    scaf_rev=$(sed -n '/gitleaks\/gitleaks/{n;s/^ *rev: //p;}' "$SC/.pre-commit-config.yaml")
    if [ -z "$gl_blk" ]; then bad "resume-it has no block that raises an old gitleaks rev"; else
      case $gl_blk in *"$scaf_rev"*) ok "resume-it raises to the scaffold's gitleaks rev ($scaf_rev)" ;; *) bad "resume-it's raise block doesn't name the scaffold's rev $scaf_rev" ;; esac
      # pre-commit as the skill finds it, except that its hook set-up can be made to fail (offline, Go too old)
      realpc=$(command -v pre-commit); mkdir -p "$T/pcw"
      printf '#!/bin/sh\n[ "$1" = install-hooks ] && [ -n "${FAIL_SETUP:-}" ] && { echo "offline" >&2; exit 3; }\nexec "%s" "$@"\n' "$realpc" > "$T/pcw/pre-commit"; chmod +x "$T/pcw/pre-commit"
      glrepo() {  # $1 dir, $2 config ("" = none), $3 branch; the config saved, hooks on
        rm -rf "$1"; git init -q -b "${3:-work}" "$1"; (cd "$1" && git config user.name t && git config user.email t@example.invalid
          echo a > a.txt; [ -z "$2" ] || printf '%s' "$2" > .pre-commit-config.yaml; git add -A && git commit -q -m base && pre-commit install >/dev/null)
      }
      runblk() { (cd "$1" && PATH="$T/pcw:$PATH" bash -c "$gl_blk" 2>&1); }
      glsame() {  # $1 name, $2 dir, $3 output wanted, $4 config wanted (bytes, "" = no file)
        local out after n; out=$(runblk "$2"); n=$(git -C "$2" rev-list --count HEAD)
        after=""; [ -e "$2/.pre-commit-config.yaml" ] && after="$(cat "$2/.pre-commit-config.yaml"; echo .)"
        [ "$out" = "$3" ] && [ "$after" = "${4:+$4.}" ] && [ "$n" = 1 ] && ok "resume-it gitleaks rev: $1 -> left as it is, nothing saved" || bad "resume-it gitleaks rev: $1 (out: $out; saves: $n)"
      }
      glraise() {  # $1 name, $2 dir, $3 old rev, $4 config wanted after
        local out; out=$(runblk "$2")
        if [ "$out" = "RAISED $3 $scaf_rev" ] && [ "$(cat "$2/.pre-commit-config.yaml"; echo .)" = "$4." ] && [ "$(git -C "$2" rev-list --count HEAD)" = 2 ] \
          && [ "$(git -C "$2" show --numstat --format= HEAD)" = "$(printf '1\t1\t.pre-commit-config.yaml')" ] && [ -z "$(git -C "$2" status --porcelain)" ]; then
          ok "resume-it gitleaks rev: $1 -> raised, that one line saved alone"
          echo b >> "$2/a.txt"; (cd "$2" && git commit -q -m later -- a.txt >"$T/later" 2>&1) && ok "resume-it gitleaks rev: $1 -> a later save goes through" || bad "resume-it gitleaks rev: $1 -> a later save was refused: $(tail -3 "$T/later")"
        else bad "resume-it gitleaks rev: $1 (out: $out; saves: $(git -C "$2" rev-list --count HEAD); $(git -C "$2" status --porcelain | tr '\n' ' '))"; fi
      }
      old=$'repos:\n  - repo: https://github.com/astral-sh/ruff-pre-commit\n    rev: v0.8.6\n    hooks:\n      - id: ruff\n        types: [text]\n        files: ^$\n  - repo: https://github.com/gitleaks/gitleaks\n    rev: v8.22.1   # pinned\n    hooks:\n      - id: gitleaks\n        entry: gitleaks git --pre-commit --staged --verbose --log-level warn\n        args: ["--redact"]\n'
      d="$T/gl"
      glrepo "$d" "$old"; glraise old-pin "$d" v8.22.1 "${old/rev: v8.22.1   # pinned/rev: $scaf_rev   # pinned}"
      glrepo "$d" "$old"; FAIL_SETUP=1; export FAIL_SETUP
      glsame "set-up fails" "$d" "NOT RAISED v8.22.1 setup-failed" "$old"; unset FAIL_SETUP
      glraise "set-up fails, next run" "$d" v8.22.1 "${old/rev: v8.22.1   # pinned/rev: $scaf_rev   # pinned}"
      q="${old/rev: v8.22.1/rev: \"v8.18.4\"}"; glrepo "$d" "$q"; glraise quoted "$d" v8.18.4 "${q/\"v8.18.4\"/\"$scaf_rev\"}"
      c="${old/gitleaks\/gitleaks/gitleaks/gitleaks   # the secret scan}"; glrepo "$d" "$c"; glraise "a comment after repo:" "$d" v8.22.1 "${c/rev: v8.22.1/rev: $scaf_rev}"
      glrepo "$d" "${old/v8.22.1/$scaf_rev}"; glsame new-pin "$d" "" "${old/v8.22.1/$scaf_rev}"
      glrepo "$d" "${old/v8.22.1/v8.30.1}"; glsame "newer pin" "$d" "" "${old/v8.22.1/v8.30.1}"
      x="${old/v8.22.1/4f5c3e1b2a0d9c8e7f6a5b4c3d2e1f0a9b8c7d6e}"; glrepo "$d" "$x"; glsame sha "$d" "REV UNKNOWN 4f5c3e1b2a0d9c8e7f6a5b4c3d2e1f0a9b8c7d6e" "$x"
      x=$'repos:\n  - repo: https://github.com/gitleaks/gitleaks\n    rev: v8.22.1\n    hooks:\n      - id: gitleaks-system\n'; glrepo "$d" "$x"; glsame system "$d" "SYSTEM GITLEAKS" "$x"
      x=$'repos:\n  - repo: https://github.com/gitleaks/gitleaks\n    rev: v8.18.0\n    hooks:\n      - id: gitleaks-docker\n'; glrepo "$d" "$x"; glsame docker "$d" "SYSTEM GITLEAKS" "$x"
      x=$'repos:\n  - {repo: "https://github.com/gitleaks/gitleaks", rev: v8.22.1, hooks: [{id: gitleaks}]}\n'; glrepo "$d" "$x"; glsame "flow style" "$d" "LEFT AS IS form" "$x"
      glrepo "$d" ""; glsame "no file" "$d" "" ""
      x=$'repos:\n  - repo: https://github.com/astral-sh/ruff-pre-commit\n    rev: v0.8.6\n    hooks:\n      - id: ruff\n'; glrepo "$d" "$x"; glsame "no gitleaks" "$d" "" "$x"
      glrepo "$d" "$old"; git -C "$d" rev-parse HEAD > "$d/.git/MERGE_HEAD"; glsame "an unfinished merge" "$d" "NOT RAISED v8.22.1 unfinished" "$old"
      glrepo "$d" "$old"; printf '# my own note\n' >> "$d/.pre-commit-config.yaml"; glsame "the person's unsaved edit" "$d" "NOT RAISED v8.22.1 unsaved" "$old# my own note"$'\n'
      glrepo "$d" "$old" main; glsame "the default branch" "$d" "NOT RAISED v8.22.1 default-branch" "$old"
      glrepo "$d" "$old"; rm -f "$d/.git/hooks/pre-commit"; glsame "hooks off" "$d" "NOT RAISED v8.22.1 hooks-off" "$old"
      glrepo "$d" "$old"; chmod 444 "$d/.pre-commit-config.yaml"; glsame "read-only" "$d" "NOT RAISED v8.22.1 read-only" "$old"; chmod 644 "$d/.pre-commit-config.yaml"
      glrepo "$d" ""; printf '%s' "$old" > "$T/real-config.yaml"; ln -s "$T/real-config.yaml" "$d/.pre-commit-config.yaml"; git -C "$d" add -A; git -C "$d" commit -q --amend -m base
      glsame symlink "$d" "NOT RAISED v8.22.1 symlink" "$old"; [ "$(cat "$T/real-config.yaml")" = "$(printf '%s' "$old")" ] && ok "resume-it gitleaks rev: the file a link points at is untouched" || bad "resume-it gitleaks rev: wrote through a link"
    fi
  cd "$OLDROOT"
fi

[ "$fail" = 0 ] && echo "PASS test-git-guards" || echo "FAILED test-git-guards"
exit $fail
