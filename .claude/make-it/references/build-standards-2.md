# Build Standards (Shared Verification Checklist) -- part 2 of 4

Continues `build-standards.md` (same folder), which says how the four files fit together. This file holds the M, G, X, T, Q, WM and V checks, from Mock Services to Live Verification Checks.

---

## Mock Services

**M01** [Tier 1, 5] [FIX] **mock-oidc exists** -- Copied from scaffold as-is (never regenerated). In docker-compose with profile: dev. Internal/external URL split configured. **SaaS auth pattern only -- skip if EasyAuth is selected.**

**M02** [Tier 1, 5] [FIX] **Seed script exists** -- scripts/seed-mock-services.sh registers users (one per role), removes non-app users, updates redirect URIs. It takes every host port from the same variables docker-compose.yml uses (`MOCK_OIDC_PORT`, and `FRONTEND_PORT` or `APP_PORT`, from the environment or the project's `.env`), with the build's port only as the default -- never a literal port in a URL -- so in a worktree or a copy with its own ports it seeds that project's own services. Fix: replace the script's literal-port lines with these (the scaffold's own; a Next.js full-stack app uses `APP_PORT` and `APP_URL` in place of `FRONTEND_PORT` and `FRONTEND_URL`), with the build's ports as the defaults and `ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"` above them:

```bash
env_port() {  # env_port NAME DEFAULT
    local v="${!1:-}"
    if [ -z "$v" ] && [ -f "$ROOT_DIR/.env" ]; then
        v="$(grep -E "^[[:space:]]*(export[[:space:]]+)?$1=" "$ROOT_DIR/.env" | tail -1 | cut -d= -f2- \
            | sed -e 's/[[:space:]]*#.*$//' | tr -d "\"' \r")"
    fi
    echo "${v:-$2}"
}
MOCK_OIDC_PORT="$(env_port MOCK_OIDC_PORT "[MOCK_OIDC_PORT]")"
FRONTEND_PORT="$(env_port FRONTEND_PORT "[FRONTEND_PORT]")"
MOCK_OIDC_URL="http://localhost:${MOCK_OIDC_PORT}"
CLIENT_ID="mock-oidc-client"
FRONTEND_URL="http://localhost:${FRONTEND_PORT}"
```

**M03** [Tier 1, 5] [BLOCK] **Service client ↔ mock contracts** -- Cross-reference client methods with mock route files. Fix endpoint mismatches.

**M04** [Tier 1, 5] [BLOCK] **All service URLs from env vars** -- Never hardcoded base URLs in client code.

**M05** [Tier 1, 5] [WARN] **The practice sign-in can ask for an access code** -- `mock-services/mock-oidc/app.py` contains `MOCK_OIDC_ACCESS_CODE` (read the file, never a version guess). An older copy can't run on a cluster, so /argo-it offers only the organisation's sign-in until it is updated. Update, never a silent replace: first compare the app's copy with the scaffold versions it can have come from: with its built-in return addresses emptied (the `CLIENT_ID: {"redirect_uris": [...]},` list written as `[]`), its sha256 is in `~/.claude/make-it/scaffolds/mock-oidc-releases.sha256` (every released scaffold copy) -- or it isn't, and the app changed it. Listed there (the same apart from the `redirect_uris` list): replace it with the scaffold's, keeping only that list (the app's own return addresses, with its ports). Not listed -- the app changed its practice sign-in -- show the person the differences in plain words and ask one select: **Update it** (the app's own changes are dropped; a copy is kept as `mock-oidc/app.py.before-update`) or **Keep mine** (the TODO line says /argo-it offers only the organisation's sign-in until it is updated). Either way a copy of the app's file is kept before anything is written. Local development is unchanged (no code set means no code asked). **SaaS auth pattern only -- skip if EasyAuth is selected.**

---

## Application Settings

**These checks require PostgreSQL.** If database is excluded (see design-blueprint.md Section 3b), skip all G01-G07 checks.

**G01** [Tier 1] [FIX] **Settings tables exist** -- app_settings and app_setting_audit_logs tables in migration.

**G02** [Tier 1] [FIX] **Settings service** -- get_setting() with cascading precedence: DB > .env > code default. In-memory cache (60s TTL). invalidate_cache() and mask_sensitive().

**G03** [Tier 1] [FIX] **All .env vars seeded** -- app_settings table populated with metadata (group_name, display_name, description, value_type, is_sensitive, requires_restart).

**G04** [Tier 1] [FIX] **Settings REST API** -- GET /api/admin/settings (masked), PUT /api/admin/settings/{key}, GET /api/admin/settings/{key}/reveal, GET /api/admin/settings/audit-log.

**G05** [Tier 1] [FIX] **Admin Settings page** -- /admin/settings with group tabs, masked sensitive values, inline editing, audit log.

**G06** [Tier 1] [FIX] **Settings RBAC** -- app_settings.view and app_settings.edit permissions. Super Admin and Admin only.

**G07** [Tier 1] [FIX] **Graceful fallback** -- App starts correctly with empty app_settings table (falls back to .env).

---

## Security

**X01** [Tier 0] [BLOCK] **No secrets in code** -- Grep for API keys, passwords, tokens in committed files.

**X02** [Tier 0] [FIX] **Input validation** -- At system boundaries (user input, API responses, file parsing).

**X03** [Tier 0] [FIX] **Latest stable dependencies** -- No outdated majors. Check for known CVEs.

**X05** [Tier 1] [FIX] **Security headers** -- Appropriate headers for production (HSTS, CSP, X-Frame-Options, etc.).

**X06** [Tier 0] [BLOCK] **No module-level throws (Next.js)** -- Secret/config assertions deferred to runtime functions, not import-time throws.

**X07** [Tier 0] [FIX] **Dependency vulnerability audit** -- Run `pip-audit -r backend/requirements.txt` (Python) and/or `npm audit` (Node.js) to detect known CVEs. Auto-fix with retry loop: (1) `pip-audit --fix` / `npm audit fix`, (2) re-audit to verify, (3) manual version pin if auto-fix insufficient, (4) repeat up to 3 cycles. Remaining vulnerabilities after 3 cycles logged to TODO.md with severity, package, and CVE ID. Install `pip-audit` if not available. Runs silently during /resume-it static scan and /try-it smoke test. Rebuild affected Docker services if requirements.txt or package.json changed.

**X09** [Tier 0] [BLOCK] **No code built to attack the computer running it** -- Run `~/.claude/make-it/scripts/hostile-code-check.py` before anything in the project is installed, tested, built or started; `~/.claude/make-it/references/hostile-code.md` is the whole procedure. A match stops the run and goes to the user. It is never auto-fixed, never edited or deleted, never downgraded to TODO.md, and only the user can clear it. The one exception is the check's exit 3, which exists only in a project the user marked as their own: a weakness in their own code is fixed first (root cause, failing test, fix), then the run carries on. An answer the user gave once (a cleared file, "this project is mine", "stop") is kept outside the project for those exact files and not asked again. "Could not finish" is not a pass. Finding nothing does not prove the project is safe.

**X08** [Tier 1, 5] [WARN] **ICS/OT integration detection** -- Scan service client code, dependency lists, and environment variables for references to industrial control system protocols and endpoints. Detection patterns:
- **Protocol libraries**: `pymodbus`, `opcua`, `asyncua`, `python-opcua`, `bacpypes`, `pydnp3`, `snap7`, `pycomm3`, `cpppo`, `node-opcua`, `modbus-serial`, `jsmodbus`
- **Protocol URIs/ports**: `opc.tcp://`, `modbus://`, port references to 502 (Modbus), 4840 (OPC-UA), 47808 (BACnet), 20000 (DNP3), 102 (S7/ISO-TSAP), 44818 (EtherNet/IP)
- **Env var patterns**: variable names containing `SCADA`, `PLC`, `HMI`, `RTU`, `DCS`, `OPC_UA`, `MODBUS`, `BACNET`, `DNP3`, `ICS_`, `OT_`
- **Endpoint patterns**: URL paths containing `/api/v*/scada`, `/api/v*/plc`, `/historian`, `/tags`, `/points`, service client class names containing `ScadaClient`, `PlcClient`, `HistorianClient`, `OpcClient`
On detection: do NOT block the build. Add a `[SECURITY-OT]` section to TODO.md with:
  1. "This app connects to industrial control systems — verify network segmentation with your OT security team before production deployment"
  2. "Ensure ICS/OT endpoints are only reachable from an isolated network segment, not from the general enterprise network"
  3. "Review SANS ICS Five Critical Controls: ICS-specific incident response plan, defensible network architecture, ICS network visibility and monitoring, secure remote access, risk-based vulnerability management"
  4. List each detected protocol/endpoint with the file and line where it was found
Also add `ics_ot_integration: true` to app-context.json and include the detected protocols in `ics_ot_protocols[]`. No skill checks `ics_ot_integration` or asks for an OT security review sign-off at ship (ship-it-guide.md, "What /ship-it Does"); the `[SECURITY-OT]` items in TODO.md are the reminder. Motivation: the January 2026 SADM Monterrey water utility attack (Dragos report) demonstrated that AI-assisted attackers can identify and target ICS endpoints from enterprise IT networks without prior OT knowledge — network segmentation is the critical control that prevented deeper compromise.

---

## Test Infrastructure

**T01** [Tier 1, 5] [FIX] **pytest configuration** -- pytest.ini with asyncio_mode=auto, testpaths=tests.

**T02** [Tier 1, 5] [FIX] **Test conftest.py** -- In-memory SQLite with UUID compat patch, auth bypass via dependency overrides, admin_client/user_client/viewer_client fixtures, seed_user() helper.

**T03** [Tier 1, 5] [FIX] **Health endpoint tests** -- tests/integration/test_health.py with basic smoke tests.

**T04** [Tier 1] [FIX] **Playwright scaffolding** -- e2e/package.json, e2e/playwright.config.ts targeting FRONTEND_PORT, e2e/tests/health.spec.ts.

**T05** [Tier 0] [FIX] **Existing tests preserved** -- After any retrofit or update, existing tests still pass.

---

## Code Quality & Formatting

**Q01** [Tier 0] [FIX] **Python linter configured (Ruff)** -- `pyproject.toml` exists at project root with `[tool.ruff]` section. `ruff` is in `backend/requirements.txt`. `ruff check backend/` exits 0 on scaffold code. Ruff replaces flake8, isort, pyflakes, and bandit (via `S` security rules).

**Q02** [Tier 0] [FIX] **Python formatter configured (Ruff format)** -- `pyproject.toml` has `[tool.ruff.format]` section. `ruff format --check backend/` produces zero diffs on scaffold code.

**Q03** [Tier 0] [FIX] **TypeScript/JavaScript linter configured (ESLint)** -- `eslint.config.mjs` (flat config) exists in the frontend directory. `eslint-plugin-security` is in `devDependencies`. `npx eslint .` from `frontend/` exits 0 on scaffold code.

**Q04** [Tier 0] [FIX] **TypeScript/JavaScript formatter configured (Prettier)** -- `.prettierrc` exists in the frontend directory. `prettier` is in `devDependencies`. `npx prettier --check .` from `frontend/` produces zero diffs on scaffold code.

**Q05** [Tier 0] [FIX] **Pre-commit hooks configured** -- `.pre-commit-config.yaml` exists at project root. Hooks include: trailing-whitespace, end-of-file-fixer, ruff (check + format), eslint, prettier, and gitleaks. Verification: `pre-commit run --all-files` exits 0 (or produces only auto-fixable changes).

**Q06** [Tier 0] [WARN] **Python test coverage measured** -- `pytest-cov` is in `backend/requirements.txt`. `pyproject.toml` has `[tool.coverage.run]` section. `pytest --cov` produces a coverage report. No minimum threshold enforced at scaffold time -- the organization sets thresholds in CI.

**Q07** [Tier 0] [FIX] **Python type checking configured (mypy)** -- `pyproject.toml` has `[tool.mypy]` section. `mypy` is in `backend/requirements.txt`. Lenient mode (`ignore_missing_imports = true`). Configuration errors are BLOCK; type-check warnings are WARN.

**Q08** [Tier 0] [FIX] **Secret detection configured (gitleaks)** -- `.gitleaks.toml` exists at project root. gitleaks hook is in `.pre-commit-config.yaml`. The allowlist names only known mock values (the mock-token patterns) and exact files (`.env.example`, the mock seed script, and in an app with a `backend/` folder the seal's stamp, `backend/make-it-stamp.json`: its file hashes sit beside names like `auth.py`, which the default rules read as keys), each path anchored -- never a whole folder such as `tests/` or `mock-services/`, which would hide a real key put there. The file extends gitleaks' default rules (`[extend]` with `useDefault = true`): a config that only lists allowlists has no rules, and gitleaks finds nothing. The gitleaks hook's `rev` is `v8.24.0` or later (the scaffolds pin `v8.29.1`, the newest release that still builds with Go 1.23.8; the quality gate downloads the same version): pre-commit builds the hook with the computer's own Go, and an earlier gitleaks built with Go 1.24 or later crashes (`panic: wasm error: invalid table access`) on Intel processors with fast string copying (FSRM), so the save is refused with nothing checked. /resume-it's catch-up raises an older `rev` to the scaffold's and saves that one change alone, or puts it back when the new version can't be set up ("The secret scan's version (Q08)") and names a `gitleaks-system` or `gitleaks-docker` hook it can't update. An app built before the stamp was listed is fixed by /resume-it's catch-up, with no ask: it adds the line `'''^backend/make-it-stamp\.json$''',` to the `paths` of the allowlist in `.gitleaks.toml` and saves that one change.

**Q09** [Tier 0] [FIX] **Container scanning configured (Trivy)** -- `trivy.yaml` exists at project root with severity filter (`CRITICAL`, `HIGH`) and `skip-dirs`. This is a configuration file for CI pipelines. The build's own Trivy scan (build-verify Part D, Phase 1b) runs locally on every build from a pinned image, without loading this file, or is recorded as NOT RUN with its reason when it cannot run.

**Q10** [Tier 0] [FIX] **Quality scripts in package.json** -- Frontend `package.json` has all four quality scripts: `lint` (eslint + prettier check), `format` (prettier --write), `format:check` (prettier --check), `type-check` (tsc --noEmit).

**Q11** [Tier 0] [FIX] **Python config consolidated in pyproject.toml** -- All Python tool configuration (ruff, mypy, pytest, coverage) lives in `pyproject.toml` at the project root. No scattered `.flake8`, `.isort.cfg`, `.black`, or `mypy.ini` files.

**Q12** [Tier 0] [BLOCK] **Pre-commit hooks installed locally** -- When `.pre-commit-config.yaml` exists, the file git runs before each commit (`git rev-parse --git-path hooks/pre-commit`) exists, can be run, and is pre-commit's own: it holds `File generated by pre-commit`. /make-it runs `pre-commit install` before the build's first save (build-verify step 41c, which then moves the project to its `work` branch), so in its first build-verify the check is made there, not in Part A. /resume-it's catch-up and /retrofit-it switch it on when it is off (one plain line), asking preflight's install pick for `pre-commit` first when it is missing. /wrap-it, /try-it, /argo-it, /fix-it, /resume-it, /retrofit-it and /deadcode-it run the same check before every save they make for the user and save nothing while it fails (`git-operations.md`, Before any save); the one save built with the hooks off by design is /argo-it's first-deploy save, which holds only argo-it's files and is checked by its own secret scan. CI does not depend on pre-commit hooks.

**Q13** [Tier 0] [FIX] **CI quality gate workflow exists** -- `.github/workflows/quality-gate.yml` exists with four jobs: `python-quality` (ruff lint, ruff format, mypy, pytest), `frontend-quality` (eslint, prettier, tsc), `security-scan` (gitleaks, pip-audit, npm audit, trivy), and `attestation` (generates `quality-gate-report.json`). Workflow triggers on PRs to `main`. Attestation job uploads the report as a workflow artifact with 90-day retention. **Fix:** Copy from scaffold template (`.claude/make-it/scaffolds/fastapi-nextjs/.github/workflows/quality-gate.yml`), replace `[APP_SLUG]` with app slug from `app-context.json`.

**Q14** [Tier 0] [WARN] **Dead-code upkeep reminder (no tools)** -- Runs no tools, changes nothing and writes nothing (not even TODO.md). Gap when `docs/DELETION_LOG.md` on the current branch has no `/deadcode-it` run (dropped or never-kept cleanups don't count), or the newest is 30+ days old and HEAD has 20+ commits since it, or a cleanup branch is waiting to be kept or dropped (`deadcode.md` §8). /resume-it turns a gap into a suggestion to run `/deadcode-it`. N/A in /make-it's first build-verify and right after /retrofit-it (the code was just written or changed), and when the project has no Python or JS/TS code.

**Q16** [Tier 0] [BLOCK] **No `${{ }}` expression in a workflow step's script text** -- In every file under `.github/workflows/`, no `${{` appears in a step's script text: the value of `run:` (one line or a `|` or `>` block) or the `script:` input of `actions/github-script`. GitHub pastes an expression into the script before the shell runs it, so a value someone else chooses (a branch name, a pull request title, an issue or commit message) would run as code in the CI runner. In a workflow that runs only on `pull_request`, like the scaffold's, that gives an attacker nothing extra: the pull request's own code already runs there with the same read-only token. Under a `pull_request_target`, `issue_comment` or `workflow_run` trigger it is a real hole, so the pattern is kept out of every workflow. Expressions in `env:`, `with:`, `if:` and `uses:` are not script text and are fine. **Fix:** move each expression out of the script into the step's `env:` under an upper-case name and use the quoted variable instead (`BRANCH: ${{ github.head_ref }}` in `env:`, then `"$BRANCH"` in the script; in `script:`, `process.env.BRANCH`), the way the scaffold's `quality-gate.yml` does. The workflow's output stays the same. An app built before this check fails it (its `quality-gate.yml` puts the branch name into the attestation step's shell command), and /resume-it's catch-up offers it with the other must-do updates and fixes it when the user picks that group ("Not now" puts it off). This check reads only `.github/workflows/`: composite actions (`.github/actions/`) and other CI systems' pipelines (GitLab, Jenkins, Azure DevOps) are not covered. N/A when the project has no `.github/workflows/`.

**Q17** [Tier 0] [FIX] **A held build is not sent** -- When `.pre-commit-config.yaml` exists at the top of the project's repo: it has the `held-build` check, at the send only (`stages: [pre-push]`), running `scripts/held-build-check.sh`, which is there; it names `pre-push` in `default_install_hook_types`, so the one `pre-commit install` switches it on with the rest, and sets `default_stages: [pre-commit]`, with `stages: [pre-commit]` on the three checks whose makers mark them for a send too (`trailing-whitespace`, `end-of-file-fixer`, `check-added-large-files`), so every other check make-it wrote still runs only at a save; and the file git runs before each send (`git rev-parse --git-path hooks/pre-push`) is pre-commit's own: it holds `File generated by pre-commit`. While the saved `.make-it-state.md` of the version being sent has a `Build held:` line, `git push` is refused with that line (`build-verify-security.md`, Before a Ship). A version saved while the build was held is sent once the version checked out comes after it and has no such line (not in a shallow copy too short for git to see the order). The scaffolds carry it. An app built earlier gets it from `held-build-stop.py`, which /resume-it's catch-up and /retrofit-it's Verify run (routine, no ask, one plain line): it changes only `.pre-commit-config.yaml` and `scripts/held-build-check.sh`, saves them alone, and switches the check on; a check file it does not recognise is left as it is and named in TODO.md, and a project that has any git hook besides the ones make-it sets up is left as it is. Besides git's hook files, the one thing it writes outside those two files is `makeit.heldbuildstop` in the repo's own git config, which lets another branch of the same repo get the check too. Until a branch has this change, a send made from it runs that branch's save checks and is not stopped by a hold. Such a send is refused when one of those checks refuses it (the one against saving to `main` does, on `main`), or when that branch has no check file. In /make-it's first build-verify the last condition is met at step 41c, with Q12, not in Part A. An app with no `.pre-commit-config.yaml`, or nested in a bigger repo, has no such stop, and that is said, not hidden (README, Before a ship).

---

## Build Record (the make-it watermark)

Spec: `~/.claude/make-it/references/watermark.md`. The record is a claim; the organization's check in GitHub is the proof.

**WM01** [Tier 0] [FIX] **The build record exists and is current** -- `.make-it/manifest.json` exists, parses, has `schema: 1`, and matches the code as it is now. Fix: run `python3 -I "$HOME/.claude/make-it/scripts/watermark.py" write` (silent; nothing is asked). It is committed with the change it describes.

**WM02** [Tier 0] [FIX] **The record names the make-it release** -- `framework.version` and `framework.content_manifest_sha256` are set. Fix: the same `write`.

**WM03** [Tier 1] [WARN] **Security files are as released, or their change is explained** -- every `security_files` entry is `match`, or is `changed` with a `note` saying which fix changed it and in which commit (`watermark.py note`). A `missing` entry, or a `changed` one nobody can explain, is noted in TODO.md under "Security Improvements": the organization's check will send it to security review. Never restore or overwrite the file to make this pass.

**WM04** [Tier 0] [FIX] **Only the script writes the record** -- no skill, fix or agent edits `.make-it/manifest.json` by hand. If it was edited, run `write` again: it rebuilds the record from the code.

**WM05** [Tier 0] [FIX] **The project is sealed and the seal matches the code** -- `.make-it/ledger/` holds at least one entry, and `python3 -I "$HOME/.claude/make-it/scripts/watermark.py" verify` reports no file changed outside make-it and an unbroken history. Fix: finish the skill's own checks, then `watermark.py seal --skill <this skill>` and commit what it wrote. A damaged history is never sealed over silently: `seal` refuses, and only the user can restart it (`--restart "<why>"`), which `MAKE-IT.md` then shows.

**WM06** [Tier 1] [FIX] **The app reports its stamp to admins** -- `backend/app/routers/about.py` exists, is registered in `main.py`, and its route is guarded by `require_permission("admin.settings", "read")`; the admin settings page has the "About this app" card. Fix: copy both from the scaffold. Never make the route public.

**WM07** [Tier 0] [FIX] **The project's CI checks the seal** -- `.github/workflows/quality-gate.yml` has the `watermark` job, which runs `watermark.py verify` and fails when the code does not match its seal. Fix: copy the job from the scaffold's workflow. A project built by another CI system (a `Jenkinsfile`, `.gitlab-ci.yml`, `azure-pipelines.yml`) has `scripts/watermark-check.sh` and a stage that runs `bash scripts/watermark-check.sh`. Fix: copy the script from the scaffold and add the stage. Where the organization's own pipeline already runs the check, the stage is not needed.

---

## Live Verification Checks

These checks run after the app is started (Docker containers up, health checks passing).

**V01** [Tier 0] [FIX] **SSL proxy detection with Dockyard Gateway / ACR cache auto-discovery** -- Check for Zscaler/Netskope/GlobalProtect before Docker builds. If detected: (1) Check if `DOCKER_HUB_PREFIX` is already set in `.env` -- skip if all three prefixes configured. (2) Check Azure CLI availability and login: `az account show`. (3) Discover ACR registries: `az acr list --query "[].{name:name, loginServer:loginServer}" -o json`. Look for registries with names containing "dockyard", "proxy", or "cache" as likely candidates. (4) For each ACR, check for proxy cache rules: `az acr cache list --registry <name> -o json`. Cache rules map upstream registries (docker.io, mcr.microsoft.com, ghcr.io) to local paths through the ACR. (5) If an ACR with cache rules is found (Dockyard Gateway), auto-configure ALL three prefixes in `.env`: `DOCKER_HUB_PREFIX=<loginServer>/docker.io/library/`, `MCR_PREFIX=<loginServer>/mcr.microsoft.com/`, `GHCR_PREFIX=<loginServer>/ghcr.io/`. The prefix format may vary by ACR cache rule configuration -- read the actual `sourceRepository` and `targetRepository` from each cache rule to construct the correct prefix. (6) Run `az acr login --name <acrName>` to authenticate Docker. (7) Tell user: "I detected a corporate SSL proxy and found a Dockyard Gateway (registry cache) at <loginServer>. I've configured your project to pull Docker images through it -- Docker Hub, MCR, and GHCR images all route through your corporate registry. No need to disable your proxy." (8) If no ACR with cache rules is found, fall back to make-it step 21's security-tool ask (try the build first; the pause ask comes on a certificate error, names every tool found, takes the tool plus how long, and ends with the turn-it-back-on reminder -- the same wording and timing as /try-it step 1).

**V02** [Tier 1, 5] [BLOCK] [LIVE] **All containers healthy** -- Poll health endpoints (timeout 120s per service).

**V03** [Tier 1, 5] [BLOCK] [LIVE] **Seed script runs** -- `bash scripts/seed-mock-services.sh` completes without error. **SaaS auth pattern only -- skip if EasyAuth or no mock services.**

**V04** [Tier 1, 5*] [BLOCK] [LIVE] **Auth flow works for EACH role** -- **SaaS auth pattern only -- skip if EasyAuth.** -- Login through mock-oidc, JWT cookie set, /auth/me returns correct roles from DB (primary role + all effective roles), permissions are the union across all effective roles, dashboard loads with content, logout clears cookie. For users with multiple roles, verify that permissions from ALL roles are present in the JWT.

**V05** [Tier 1, 5] [BLOCK] [LIVE] **Every API endpoint responds** -- 2xx, valid JSON, non-empty arrays from list endpoints.

**V06** [Tier 1] [BLOCK] [LIVE] **Every page loads** -- HTTP 200, meaningful content (not empty tables).

**V07** [Tier 1, 5*] [BLOCK] [LIVE] **Permission boundaries** -- Correct access per role. 403 for unauthorized.

**V08** [Tier 1, 5] [FIX] **Activity Logs capturing** -- /api/admin/logs/stats returns data. /api/admin/logs/events has entries after requests.

**V09** [Tier 1, 5] [BLOCK] **Docker build cache** -- After source fixes, rebuild with `--no-cache` to prevent stale output.

**V10** [Tier 1, 5] [FIX] **Notifications working** -- GET /api/notifications/count returns { unreadCount } > 0 (seed data). GET /api/notifications returns notifications scoped to the logged-in user. PATCH /api/notifications marks notification as read. Different users see different unread counts (validates scoping). Bell badge reflects count (Tier 1).

**V12** [Tier 1] [BLOCK] [LIVE] **DataTable features work on every list page** -- For each page that displays tabular data, verify with a browser/curl check:
- Page HTML contains TanStack DataTable markup (look for the pagination row-count text like "Page 1 of", page size selector, and column header buttons)
- Page has data rows (seed data must populate tables -- no "No results" empty states on first load)
- Column headers are clickable (rendered as `<button>` elements, not plain text)
- Filter icon exists in column headers (the Excel-like filter dropdown trigger)
- Toolbar area contains: search input (if searchKey configured), column visibility "Columns" button, and pagination controls
- Pagination shows correct controls: page size dropdown, First/Prev/Next/Last buttons
- If the page source contains `<table` or `<tr>` elements outside the DataTable component, this is a violation -- all tabular data must go through DataTable

**V13** [Tier 1] [BLOCK] [LIVE] **Theme toggle works end-to-end** -- Verify:
- The authenticated layout header contains the ModeToggle component (visible as a button with Sun/Moon/Monitor icon)
- The `<html>` element has a `class` attribute that changes between light/dark (managed by next-themes)
- globals.css contains both `:root` and `.dark` CSS variable blocks
- Pages render correctly in both themes (no elements with hardcoded colors that ignore the theme)
- localStorage key `"theme"` is used by next-themes for persistence

**V11** [Tier 1, 5] [BLOCK] [LIVE] **File upload works end-to-end** -- If the app has a Documents page or file upload feature: upload a valid PDF via the upload API endpoint, verify 200 response with extracted text content (not empty). Upload an image, verify base64 return. Upload oversized file, verify 413 rejection. Verify Docker volume mount exists (`docker exec {container} ls /app/data/documents`). If pdf-parse is in package.json, verify the import uses `pdf-parse/lib/pdf-parse` (NOT default import) by grepping the source.

**V14** [AI] [BLOCK] [LIVE] **SSE streaming and chat work end-to-end** -- If the app has AI features: navigate to the chat page, send a message, verify tokens stream incrementally (not all-at-once after a delay). Verify conversation appears in the sidebar. Reload the page -- verify conversation history is preserved. Open a second browser/incognito session as a different user -- verify they cannot see the first user's conversations. POST to the chat endpoint with `Accept: text/event-stream` and verify `Content-Type: text/event-stream` response with `data:` events. POST with `Accept: application/json` and verify a complete JSON response (non-streaming fallback). Verify heartbeat events arrive during long generations (check for `{"heartbeat": true}` events).

**V15** [Tier 0] [FIX] **Security hardening ran (build-verify Part D)** -- After Part A/B/C pass, the automatic security scan must have executed. Verify: (1) Code pattern scan ran (grep-based checks for hardcoded secrets, SQL injection, XSS, insecure deserialization, missing timeouts). (2) If AI features present, AI safety wiring checks ran (sanitizePromptInput, validateAgentOutput, delimiter tags, rate limiting). (3) Any AUTO-class findings were fixed and verified in a re-scan cycle. (4) Remaining findings (if any) are logged in TODO.md under "Security Improvements", and a CRITICAL one the cycles could not fix held hand-off (`build-verify-security.md`, The Hold). See `build-verify-security.md` for the full specification.

**V17** [Tier 0] [FIX] **Deep code audit ran and its Critical and High findings are fixed (build-verify security hardening)** -- After V15's scan-and-fix cycles, the deep code audit in `build-verify-security.md` Phase 6 must have run on this build's code. Verify: (1) it ran (both result checkers passed), or found no change since the last audit, or is recorded as NOT RUN with its reason in TODO.md -- never recorded as clean; (2) every confirmed Critical and High finding is fixed with a regression test that failed first, a fresh agent's re-check and its own commit, or is at the top of TODO.md "Security Improvements" with what was tried and the user was told: a High in one plain line, a Critical by the hold, which kept the app from being shown as ready (`build-verify-security.md`, The Hold), or is a Critical that The Hold's rule leaves out, listed and told as 6d there has it; (3) leads that need validation are in TODO.md as questions and were not fixed; (4) the live tests were re-run after the fixes. In /resume-it's catch-up, a project with no earlier audit run gets one (resume-it step 6c).

**V16** [AI] [BLOCK] [LIVE] **Agent routing works end-to-end** -- If the app has multiple AI agents: verify each conversational agent responds when its slug is used in a conversation (create conversation with agent_slug, send message, confirm response comes from correct agent context). Verify each batch agent creates a job when triggered via `POST /api/ai/agents/{slug}/run` (confirm job record appears in job status table with correct `task_type`). Verify unknown slug returns 404. If rule-based fallback is configured on any agent: misconfigure the AI provider endpoint, trigger the agent, verify fallback response is returned (conversational: "AI is temporarily unavailable" message; batch: job completes with `"ai_fallback": true` in result_data).
