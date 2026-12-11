# Build Standards (Shared Verification Checklist)

This is the **single source of truth** for what a compliant application looks like.
All three skills reference this file:

| Skill | When it runs these checks |
|-------|--------------------------|
| `/make-it` | Build-verify (Part A static checks; Part B runs every `[LIVE]` check on the running app) |
| `/retrofit-it` | Verify phase (Part A static checks; Part B runs /make-it's Part B steps) |
| `/resume-it` | Catch-up scan during context discovery; after a change that touches them, the `[LIVE]` checks that call no paid AI provider and leave no test records, on the running app (its live pass) |

**The standard is three files, read as one checklist.** "All checks" and "the latest build standards"
mean every check in all three. A check ID is defined once, in one file:

| File | Checks |
|------|--------|
| `build-standards.md` (this file) | S, VC, A, R, U, D, I, M, G, X, T, Q, WM, V |
| `build-standards-features.md` | L, N, F, DI, P, and the Common Fix Cycle Issues table |
| `build-standards-ai.md` | AI, BN, BNV, AC, ACV |

Each file stays small enough for a skill to load whole (`scripts/test-references-load.sh`): a file
over the limit is skipped without an error, and its checks with it.

**How to use this file:**
- Each check has an ID (e.g., `S01`) for cross-referencing
- Checks are grouped by category
- Each check specifies which tiers it applies to
- `[FIX]` = auto-fix if failing, `[BLOCK]` = must pass before handoff, `[WARN]` = note in TODO.md
- `[SECURITY FIX]` after the severity = the check closes a hole that is open now in apps already built.
  /resume-it's catch-up presents a failing one first, on its own, and it is never put off or left out
  (approval-block.md: a security finding is never put off).
- `[LIVE]` after the severity = the check's method is checking the running app: a request, a browser
  action, an upload, a restart with one setting changed, or a command in a running container. /make-it's
  build-verify Part B has a step that names it; /resume-it runs that step in its live pass after a
  change that touches the check's area, when the check calls no paid AI provider and leaves no test
  records (its live-pass table says which).

**Version:** When this file is updated with new checks, `/resume-it` automatically detects
the gap on the next run and suggests the missing patterns as catch-up work.

---

## Structure & Configuration

**S01** [Tier 0] [FIX] **Project structure exists** -- All expected files for the project type are present.

**S02** [Tier 0] [FIX] **CHANGELOG.md exists** -- Has content from the build or retrofit.

**S03** [Tier 0] [FIX] **TODO.md exists** -- Has section headers and any known follow-ups.

**S04** [Tier 0] [FIX] **.gitignore configured** -- Excludes .env, credentials, node_modules, __pycache__, .next, venv, build artifacts.

**S05** [Tier 0] [BLOCK] **No secrets in committed files** -- .env is gitignored. .env.example has placeholder values only. JWT_SECRET is empty in .env.example with a generation comment.

**S06** [Tier 0] [FIX] **.env and .env.example both exist** -- .env has real local dev values. .env.example is the committed documentation. JWT_SECRET populated in .env (not empty).

**S07** [Tier 0] [BLOCK] **No hardcoded config values** -- Grep for hardcoded localhost ports or production URLs in application code. All URLs, keys, ports from environment variables.

**S08** [Tier 0] [FIX] **No stub endpoints** -- Search for "not yet implemented", "TODO: implement", "implement with" in route handlers. If found, complete the implementation.

**S09** [Tier 0] [BLOCK] **Project README describes the app** -- README.md must describe the application (not the tool that built it). Must include: app name and purpose, features, tech stack, prerequisites, getting started steps, test users (if applicable), architecture overview, deployment instructions, and environment variables. Must NOT mention /make-it, /ship-it, /resume-it, or Claude Code. **Red flag**: if README contains "scaffold", "placeholder", or "How Claude Uses This", it is the scaffold README and must be replaced.

**S10** [Tier 0] [FIX] **Learnings file wired in** -- `LEARNINGS.md` exists in the project root, and `CLAUDE.md` imports it once, the way Build step h writes it: a `## Learnings` heading, a blank line, then `@LEARNINGS.md`. That heading is the next `## ` heading after the canary's heading, stepping past the muddy-water heading if it comes first and then past the keep-the-human heading if it comes next. Fix: create the header-only file per `learnings.md` if it is missing; put the three lines directly before that next heading (at the end of the file if there is none). An `@LEARNINGS.md` line anywhere else is moved there, never copied, and its `## Learnings` heading goes with it if nothing else is under that heading. Leave every other line untouched. Never add entries during a fix -- each entry needs the user's yes.

**S11** [Tier 0] [FIX] **Settle, filter, verify in CLAUDE.md** -- In `CLAUDE.md`, the next `## ` heading after the canary's heading is `## Settle, filter, verify — the muddy-water principle`, and that section appears once. Fix: put the "Section -- copy exactly" block from `muddy-water.md` directly before the next `## ` heading after the canary's heading (at the end of the file if there is none): insert it word for word if it is missing, or move it there unchanged if it sits anywhere else. Never leave two copies; leave every other line untouched.

**S12** [Tier 0] [FIX] **Keep the human able to notice, in CLAUDE.md** -- In `CLAUDE.md`, the next `## ` heading after the canary's heading, stepping past the muddy-water heading if it comes first, is `## Keep the human able to notice — against approval fatigue and blind trust`, and that section appears once. Fix: put the "Section -- copy exactly" block from `human-in-the-loop.md` directly before that next heading (at the end of the file if there is none): insert it word for word if it is missing, or move it there unchanged if it sits anywhere else. Never leave two copies; leave every other line untouched. A section whose rule 4 still has the old sentence ("Now and then, plant a known harmless flaw in a review to check that attention is real, and reveal it right after.", which may wrap across lines) gets that rule 4 item replaced in place by rule 4 from the block, word for word, per "Old rule 4" in `human-in-the-loop.md`. That fix moves and copies nothing and changes no other line.

**S13** [Tier 0] [FIX] **Instruction-drift canary in CLAUDE.md** -- A root `CLAUDE.md` exists and its first section is `## Canary — instruction-drift check (highest priority)`. Fix: no `CLAUDE.md` → create it with only the `# Project instructions` title and the canary section from `make-it.md` Build step h (S10-S12 add the rest); `CLAUDE.md` without the canary → insert that section directly before the file's first `## ` heading, so the `#` title and any text under it stay together on top (at the end of the file if it has no `## ` heading), or move it there if it sits lower down. Fill `[BUILDER_NAME]` from `builder_name` in app-context.json; empty or absent → step h's `🐤 canary ok` fallback. Leave every other line untouched. Run it before S10-S12: all four write `CLAUDE.md`, and so does S14 (S14 last), and S10-S12 place their sections after the canary. In any order, they end as a fresh build has them -- canary, muddy-water, keep-the-human, `## Learnings` -- with the file's other sections after, in their old order. A block that S10-S12 move takes the blank line before it along, so none is left behind.

**S14** [Tier 0] [FIX] **Which make-it skill, when, in CLAUDE.md** -- In `CLAUDE.md`, the section `## Which make-it skill, when` appears once, directly after the `## Learnings` section that holds the `@LEARNINGS.md` import (it is the next `## ` heading after that one), and reads word for word as the "Section -- copy exactly" block of `skill-triggers.md`. Fix, with S10-S13 as one change and S14 last: missing → insert the block directly before the next `## ` heading after that `## Learnings` section, with one blank line before it and one after it (at the end of the file if there is no such heading: one blank line before it, and the file ends with the block); an older or reworded copy → replace it with the block; a second copy → remove it; a copy anywhere else → move it there. Nothing else in the file changes. In the catch-up list it is one plain line, "instructions that help me pick the right tool for each job", applied or left like any other [FIX] gap.

**S15** [Tier 0] [FIX] **Project specialist record** -- `.make-it/app-context.json` holds `expert_persona` as the record `references/expert-personas.md` describes (`primary`, `added`, `set_by`, `set_at`). An older value -- a plain text value, an empty one, a record with an empty `primary.specialist`, or no field -- fails. While `project_type` is unset the check is skipped with no line: it runs once `project_type` becomes set. Fix, once (at /resume-it's catch-up, or in /make-it's or /retrofit-it's build-verify): work the record out by the reference's rule from `app-context.json`, with `set_by` the skill running the check (`"/resume-it"`, `"/make-it"` or `"/retrofit-it"`) and `set_at` today's date, write it in place of the older value, and say one plain line to the user with the same line in `CHANGELOG.md` (for a plain text value that named a specialist, the line says what it was). The fix runs once: after it the check passes.

---

## Version Control & Worktrees

**VC01** [Tier 0] [FIX] **Worktree helper present** -- `scripts/worktree.sh` exists and is executable (new/list/rm). Stack-agnostic; seeds an isolated `.env` per worktree.

**VC02** [Tier 0] [BLOCK] **No-commit-to-main hook** -- `.pre-commit-config.yaml` includes `no-commit-to-branch` blocking `main`/`master`. This is the teeth behind "never commit out-of-turn to the default branch."

**VC03** [Tier 0] [FIX] **Compose is worktree-safe** -- `docker-compose.yml` declares `name: ${COMPOSE_PROJECT_NAME:-<slug>}` and every host port uses `${VAR:-default}` form (port mappings AND browser-facing URLs). Lets parallel worktrees isolate with zero edits. (N/A for non-Docker project types: cli, library.)

**VC04** [Tier 0] [FIX] **Worktrees gitignored** -- `.gitignore` excludes the `*-worktrees/` sibling pattern.

**VC05** [Tier 0] [FIX] **Branch discipline documented** -- The worktree + commit-discipline workflow is captured (see `worktree-workflow.md`): one feature per branch, never commit to the default branch, worktree-per-task, stage your own paths.

---

## Authentication & OIDC

**These checks apply to the SaaS auth pattern (OIDC + local RBAC) only.** If EasyAuth is selected (see design-blueprint.md Section 1b), skip all A01-A10 checks.

**A01** [Tier 1, 5*] [BLOCK] **Auth callback reads roles from database** -- Callback queries users table by oidc_subject. NEVER uses OIDC claims for roles.

**A02** [Tier 1, 5*] [BLOCK] **Logout is POST** -- Backend POST endpoint clears JWT cookie. Frontend logout button calls via POST (not GET link or `<a href>`).

**A03** [Tier 1] [BLOCK] **Same-origin proxy** -- next.config.ts has rewrites() routing /api/* to backend. Frontend BASE_URL="/api" (relative). BACKEND_INTERNAL_URL set in frontend Dockerfile/compose. OIDC redirect_uri uses FRONTEND_URL/api/auth/callback.

**A04** [Tier 1, 5*] [BLOCK] **OIDC state parameter** -- Login generates `secrets.token_urlsafe(32)`, stores in oidc_state httpOnly cookie (max_age=600), includes in authorization URL. Callback validates with `secrets.compare_digest()`, clears cookie after use.

**A05** [Tier 1] [FIX] **Set-Cookie workaround (Next.js 16+)** -- OIDC callback returns HTMLResponse (200) with JWT cookie + meta-refresh + JS redirect. NOT RedirectResponse (307 strips Set-Cookie).

**A06** [Tier 1, 5*] [BLOCK] **Cookie Secure flag from URL** -- Derived from `FRONTEND_URL.startswith("https")`. NEVER hardcoded. NEVER from NODE_ENV.

**A07** [Tier 1, 5*] [BLOCK] **Flat JWT payload with multi-role support** -- `{sub, email, name, role_id, role_name, roles: [{id, name}], permissions[]}` at top level. No `.user` wrapper object. `role_id` and `role_name` are the PRIMARY role (highest precedence, for display). `roles` is the full list of effective roles. `permissions` is the UNION of permissions across ALL effective roles.

**A08** [Tier 1] [BLOCK] **AuthMe type matches JWT** -- Frontend AuthMe type is flat and includes multi-role fields. All components use `authMe.name` not `authMe.user.display_name`. Permission checks use `authMe.permissions` (union of all roles). Display uses `authMe.role_name` (primary). `authMe.roles` available for role-specific UI (e.g., classification visibility).

**A09** [Tier 1] [BLOCK] **No global 401 redirect** -- API client handleResponse does NOT redirect to "/" on 401. Login page checks /auth/me (expects 401). Auth guard in layout handles redirects.

**A10** [Tier 1, 5*] [FIX] **ENFORCE_SECRETS pattern** -- `enforce_secrets()` called at app startup. When ENFORCE_SECRETS=true: JWT_SECRET must be >=32 chars and not a known default, OIDC_CLIENT_SECRET must not be mock default. ENFORCE_SECRETS=false in docker-compose (local dev).

---

## RBAC & Permissions

**These checks apply to the SaaS auth pattern (OIDC + local RBAC) only.** If EasyAuth is selected, skip all R01-R07 checks. If database is excluded (design-blueprint.md Section 3b), these checks are not applicable.

**R01** [Tier 1, 5*] [BLOCK] **Database-driven RBAC tables** -- roles, permissions, role_permissions, AND user_roles tables exist in migration. users table has a `primary_role_id` FK for display purposes. The `user_roles` many-to-many junction table (user_id, role_id) stores ALL effective roles per user. Authorization MUST check `user_roles` (not just `primary_role_id`).

**R01a** [Tier 1, 5*] [BLOCK] **Multi-role permission union** -- Permission checks MUST union permissions across ALL of a user's effective roles (from `user_roles`). If ANY role grants a permission, the user has it. Never check only the primary role. The auth callback must query `user_roles` to build the full permissions list for the JWT.

**R02** [Tier 1, 5*] [FIX] **4 system roles seeded** -- Super Admin, Admin, Manager, User with is_system=true.

**R03** [Tier 1, 5*] [FIX] **Scaffold permissions seeded** -- admin.users (read/create/update/delete), admin.roles (read/create/update/delete), admin.settings (read/update), admin.logs (read/delete).

**R04** [Tier 1, 5*] [BLOCK] **require_permission middleware** -- Used on ALL route handlers. Never check role strings directly. Pattern: `require_permission(resource, action)`. Permission check must use the union of all effective roles, not just the primary role. Write routes, concretely: every route whose method is POST, PUT, PATCH or DELETE carries `require_permission(...)` (in its signature or its `dependencies=`; `requirePermission` in a Next.js route handler), unless it is on the public list: `POST /api/auth/logout` (it only signs the caller out). A write route without it that isn't on the list is a FAIL naming the route. This is read from the code, so it holds where a live check can't tell: a route whose guard was removed names no permission to test.

**R04a** [Tier 1, 5*] [BLOCK] **Permission names consistent across stack** -- Backend `require_permission()` args, frontend `hasPermission()` args, sidebar nav permissions, quick-search permissions, and seed migration data MUST all use identical resource/action strings. Standard format: `admin.users`/`admin.roles` with actions `read`/`create`/`update`/`delete` (NEVER `view`/`edit`). Domain resources use the resource name directly (e.g., `projects.read`). Cross-reference all five locations after any permission change.

**R05** [Tier 1, 5*] [FIX] **Permission service** -- `has_permission(user, resource, action)` with in-memory cache and invalidation on role/permission changes.

**R06** [Tier 1] [FIX] **Admin UI** -- User Management + Role Management pages with permission matrix.

**R07** [Tier 1] [FIX] **Frontend permission gating** -- Sidebar shows/hides items based on permissions from JWT. Action buttons gated with `hasPermission(resource, action)` from `useAuth()`.

---

## UI & Frontend

**U01** [Tier 1] [BLOCK] **Standard UI components** -- All four must exist and be wired:
- `components/breadcrumbs.tsx` with SEGMENT_LABELS for all pages
- `components/data-table.tsx` + `data-table-column-header.tsx` + `data-table-toolbar.tsx` + `data-table-pagination.tsx` -- the FULL 4-file DataTable system (not just the main file)
- `components/quick-search.tsx` with NAVIGATION_ITEMS for all pages (Cmd+K)
- `components/mode-toggle.tsx` + `components/theme-provider.tsx` for light/dark/system theme

**U02** [Tier 1] [FIX] **Header bar structure** -- Authenticated layout header: `SidebarTrigger | Breadcrumbs | <spacer> | QuickSearch | ModeToggle`

**U03** [Tier 1] [FIX] **ThemeProvider** -- Wraps app in root layout with `suppressHydrationWarning`. oklch CSS variables. `@tanstack/react-table` and `next-themes` in package.json.

**U04** [Tier 1] [BLOCK] **System fonts only** -- No `next/font/google`, `fonts.googleapis.com`, or external font CDN references. Replace with system font stacks.

**U05** [Tier 1] [BLOCK] **No hardcoded mock data in pages** -- Pages fetch through service/API layer, not inline arrays.

**U06** [Tier 1] [BLOCK] **All list pages use DataTable** -- No plain HTML tables (`<table>`, `<tr>`, `<td>`) for data lists. Every page that displays tabular data MUST import and use the `<DataTable>` component from `@/components/data-table`. Grep for `<table` in page files -- any match outside the DataTable component itself is a violation.

**U07** [Tier 1] [FIX] **Frontend types match backend schemas** -- Field name spelling, nesting, list vs paginated response. Cross-reference Pydantic schemas against TypeScript interfaces.

**U08** [Tier 1] [BLOCK] **DataTable feature completeness** -- Every DataTable instance MUST have ALL of the following features working (these come from the scaffold's 4-file DataTable system -- if any are missing, the scaffold files were modified or bypassed):
- **Excel-like column filtering**: `DataTableColumnHeader` renders a filter icon on each column header. Clicking opens a dropdown with search box, "Select All"/"Clear" buttons, checkbox list with row counts, and max-height scrollable area. Uses `getFacetedRowModel()` and `getFacetedUniqueValues()` from TanStack.
- **Column sorting**: Click column headers to toggle ascending/descending/unsorted. Visual indicators (ArrowUp, ArrowDown, ChevronsUpDown icons).
- **Toolbar search**: Optional `searchKey` prop targets a specific column for real-time text filtering.
- **Toolbar faceted filters**: Optional `filterableColumns` prop renders filter buttons in the toolbar with badge showing active filter count.
- **Pagination**: Page size selector (10/20/50/100), First/Prev/Next/Last page buttons, "Page X of Y" indicator.
- **Column visibility toggle**: "Columns" dropdown button in toolbar to show/hide columns.
- **State persistence**: Sorting, filters, column visibility, and pagination state saved to localStorage via `storageKey` prop.
- **Row click**: `onRowClick` callback prop for row interaction.
Verification: Read `components/data-table.tsx` and confirm it imports from `@tanstack/react-table` and uses `getSortedRowModel`, `getFilteredRowModel`, `getFacetedRowModel`, `getPaginationRowModel`. Confirm `data-table-column-header.tsx` contains the Excel filter dropdown. Confirm `data-table-pagination.tsx` has page size selector and navigation buttons. Confirm `data-table-toolbar.tsx` has search input, faceted filter buttons, and column visibility dropdown.

**U09** [Tier 1] [BLOCK] **ModeToggle functional and wired** -- The light/dark/system theme toggle MUST be:
- **Present in header**: The authenticated layout header bar MUST render `<ModeToggle />` as the rightmost element (after QuickSearch).
- **ThemeProvider wrapping app**: Root layout MUST wrap children in `<ThemeProvider>` with `attribute="class"`, `defaultTheme="system"`, `enableSystem`, `disableTransitionOnChange`.
- **oklch CSS variables**: `globals.css` MUST define CSS custom properties for BOTH `:root` (light) and `.dark` (dark) themes using oklch color space. At minimum: `--background`, `--foreground`, `--card`, `--primary`, `--secondary`, `--muted`, `--accent`, `--destructive`, `--border`, `--input`, `--ring`, `--success`, `--warning`.
- **Tailwind wired**: `tailwind.config.ts` MUST set `darkMode: "class"` and extend colors to reference CSS variables (e.g., `primary: "var(--primary)"`).
- **All pages use theme variables**: No hardcoded colors in page components. All colors MUST use either CSS variables (`var(--primary)`, `var(--background)`) or Tailwind semantic classes (`bg-primary`, `text-muted-foreground`, `border-border`). Grep for hardcoded hex (`#[0-9a-fA-F]{3,8}`), `rgb(`, `hsl(`, or `oklch(` in page files -- any match in a `.tsx` page file (not globals.css) is a violation.
- **Hydration safe**: `<html>` and `<body>` tags MUST have `suppressHydrationWarning`. ModeToggle component MUST use `mounted` state pattern to prevent server/client mismatch.
Verification: Grep for `ModeToggle` in the authenticated layout file. Grep for `ThemeProvider` in root layout. Grep for `darkMode` in tailwind.config.ts. Check globals.css for `.dark` section.

---

## Database & Seed Data

**These checks require PostgreSQL.** If database is excluded (see design-blueprint.md Section 3b), skip all D01-D06 checks.

**D01** [Tier 1, 5] [BLOCK] **Database migrations exist** -- Alembic versions/ or Prisma migrations/ (not just model files).

**D02** [Tier 1, 5] [FIX] **Seed data exists** -- At least one user per role (oidc_subject matching mock-oidc), 10-20 domain items per list page, dashboard metrics show non-zero, recent timestamps.

**D03** [Tier 1, 5] [BLOCK] **Seed user oidc_subjects match mock-oidc** -- mock-admin, mock-manager, mock-user, mock-viewer aligned with DB seed.

**D04** [Tier 1, 5] [FIX] **Seed migration is idempotent** -- Safe to run multiple times.

**D05** [Tier 1] [FIX] **Alembic syntax rules** (if using SQLAlchemy):
- `sa.text("...").bindparams(...)` for parameterized inserts (NOT `op.execute()` with 2+ args)
- f-string literals for deterministic UUIDs (NOT PostgreSQL `::uuid` cast)
- `sa.Enum(create_type=False)` for existing enum columns (NOT `sa.String`)

**D06** [Tier 1] [BLOCK] **One migration head, no duplicate or dangling revisions** (if using Alembic) -- The backend container runs `alembic upgrade head` at start and dies on a broken chain, so Part A reads the chain first. Read every `.py` file except `__init__.py` in Alembic's `versions/` directory (scaffold: `backend/alembic/versions/`) for its `revision` and its `down_revision` -- a string, `None`, or a tuple of strings for a merge revision (each string in the tuple counts). The check fails if any of these is true: (1) **duplicate revision** -- two files declare the same `revision`; (2) **dangling revision** -- a `down_revision` names a revision no file declares; (3) **not exactly one head** -- the chain must have exactly one head, and a head is a revision that no file's `down_revision` names. How to check: the static read is required and decides; `grep -nE '^(down_)?revision[: =]' backend/alembic/versions/*.py` lists the values (read the file when a value spans lines). When alembic and the app's packages are installed, also run `alembic heads` where `alembic.ini` lives: any error, or more than one line of output, fails the check too, and a clean `alembic heads` never clears a static failure. Fix: change the app's migrations, never the scaffold's own (`001`-`003` keep their ids). Duplicate → give the app's file the next free id and set its `down_revision` to the current head. Dangling → point it at the revision id it meant (a file name such as `"003_prompt_management"` used for `"003"` is the usual slip). Not one head → add a merge revision with the next free id whose `down_revision` is a tuple of the heads (`alembic merge heads` writes one). Re-run the check until it passes.

---

## Docker & Infrastructure

**I01** [Tier 1, 5] [FIX] **Docker Compose exists** -- Profiles: default for app, "dev" for mocks.

**I02** [Tier 1, 5] [FIX] **Port availability** -- Check `lsof -i :PORT` for all ports. Remap if in use (increment by 100).

**I03** [Tier 1, 5] [FIX] **Health checks use 127.0.0.1** -- NOT localhost (IPv6 resolution issues in Alpine).
- Frontend: `wget --no-verbose --tries=1 --spider http://127.0.0.1:3000/`
- Backend: `python3 -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/health')"`
- mock-oidc: `python3 -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:10090/health')"`
- PostgreSQL: `pg_isready -U [APP_SLUG]` **(when database included)**

**I04** [Tier 1, 5] [FIX] **Non-root Docker user** -- Every Dockerfile creates and switches to appuser:appgroup (UID/GID 1001).

**I05** [Tier 1, 5] [BLOCK] **Backend Dockerfile uses entrypoint.sh** -- If DB migrations needed (Alembic/Prisma), CMD invokes entrypoint.sh (wait-for-DB → run migrations → exec server). NOT direct uvicorn/node. **If database is excluded (Section 3b), entrypoint.sh is not needed -- CMD can invoke the server directly.**

**I06** [Tier 1, 5] [BLOCK] **Env var names match backend config** -- Cross-reference pydantic Settings fields against docker-compose.yml environment block. Fix mismatches (OIDC_ISSUER vs OIDC_ISSUER_URL, etc.).

**I07** [Tier 1] [FIX] **Trailing-slash wrapper (FastAPI)** -- TrailingSlashASGI middleware prevents Docker hostname leaks in FastAPI redirects.

**I08** [Tier 0] [FIX] **Registry proxy support (Dockyard Gateway / ACR cache)** -- All Dockerfiles use `ARG DOCKER_HUB_PREFIX=` before each `FROM` instruction, with `FROM ${DOCKER_HUB_PREFIX}image:tag`. For MCR-sourced images (e.g., mssql, dotnet), use `ARG MCR_PREFIX=` and `FROM ${MCR_PREFIX}mcr.microsoft.com/...`. For GHCR-sourced images (e.g., zaproxy, custom org images), use `ARG GHCR_PREFIX=` and `FROM ${GHCR_PREFIX}ghcr.io/...`. In multi-stage builds, repeat the relevant `ARG` before EACH `FROM` (Docker ARGs do not persist across stages). All docker-compose.yml services with `build:` include ALL three prefix args: `args: [DOCKER_HUB_PREFIX=${DOCKER_HUB_PREFIX:-}, MCR_PREFIX=${MCR_PREFIX:-}, GHCR_PREFIX=${GHCR_PREFIX:-}]`. Services with `image:` use the matching prefix variable (e.g., `${DOCKER_HUB_PREFIX:-}postgres:16-alpine`). `.env.example` documents all three prefixes with auto-discovery instructions. When an organization operates a Dockyard Gateway (ACR proxy cache), all three prefixes route through it -- Docker Hub, MCR, and GHCR images all pull via the corporate registry, bypassing SSL-inspecting proxies (Zscaler, Netskope, GlobalProtect) entirely.

**I09** [Tier 0] [BLOCK] **`.dockerignore` exists and excludes secrets** -- Every project with a Dockerfile MUST have a `.dockerignore` that excludes at minimum: `.env*` (except `.env.example`), `.git/`, `__pycache__/`, `node_modules/`, `*.md` (except README.md), test directories, IDE config (`.vscode/`, `.idea/`). Without this, `COPY . .` bakes gitignored secrets (`.env`, `.env.azure`, `.env.local`) into the Docker image. Verification: `.dockerignore` exists AND contains a line matching `.env*` or `.env`.

**I10** [Tier 0] [BLOCK] **No `load_dotenv(override=True)`** -- Application code that loads local env files MUST NOT use `override=True` (Python) or `{ override: true }` (Node.js). This causes local dev files to silently overwrite environment variables injected by Kubernetes, Docker Compose, or CI/CD -- leading to production using stale dev endpoints or embedded credentials. Grep for `override=True` and `override: true` in all `.py`, `.ts`, `.js` files near `dotenv`/`load_dotenv` calls. Any match is a BLOCK finding. The correct pattern is `override=False` (or omitting the parameter).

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

**V15** [Tier 0] [FIX] **Security hardening ran (build-verify Part D)** -- After Part A/B/C pass, the automatic security scan must have executed. Verify: (1) Code pattern scan ran (grep-based checks for hardcoded secrets, SQL injection, XSS, insecure deserialization, missing timeouts). (2) If AI features present, AI safety wiring checks ran (sanitizePromptInput, validateAgentOutput, delimiter tags, rate limiting). (3) Any AUTO-class findings were fixed and verified in a re-scan cycle. (4) Remaining findings (if any) are logged in TODO.md under "Security Improvements". See `build-verify-security.md` for the full specification.

**V17** [Tier 0] [FIX] **Deep code audit ran and its Critical and High findings are fixed (build-verify security hardening)** -- After V15's scan-and-fix cycles, the deep code audit in `build-verify-security.md` Phase 6 must have run on this build's code. Verify: (1) it ran (both result checkers passed), or found no change since the last audit, or is recorded as NOT RUN with its reason in TODO.md -- never recorded as clean; (2) every confirmed Critical and High finding is fixed with a regression test that failed first, a fresh agent's re-check and its own commit, or is at the top of TODO.md "Security Improvements" with what was tried and the user was told in one plain line; (3) leads that need validation are in TODO.md as questions and were not fixed; (4) the live tests were re-run after the fixes. In /resume-it's catch-up, a project with no earlier audit run gets one (resume-it step 6c).

**V16** [AI] [BLOCK] [LIVE] **Agent routing works end-to-end** -- If the app has multiple AI agents: verify each conversational agent responds when its slug is used in a conversation (create conversation with agent_slug, send message, confirm response comes from correct agent context). Verify each batch agent creates a job when triggered via `POST /api/ai/agents/{slug}/run` (confirm job record appears in job status table with correct `task_type`). Verify unknown slug returns 404. If rule-based fallback is configured on any agent: misconfigure the AI provider endpoint, trigger the agent, verify fallback response is returned (conversational: "AI is temporarily unavailable" message; batch: job completes with `"ai_fallback": true` in result_data).
