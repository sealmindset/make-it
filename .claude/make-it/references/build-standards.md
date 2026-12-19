# Build Standards (Shared Verification Checklist)

This is the **single source of truth** for what a compliant application looks like.
All three skills reference this file:

| Skill | When it runs these checks |
|-------|--------------------------|
| `/make-it` | Build-verify (Part A static checks; Part B runs every `[LIVE]` check on the running app) |
| `/retrofit-it` | Verify phase (Part A static checks; Part B runs /make-it's Part B steps) |
| `/resume-it` | Catch-up scan during context discovery; after a change that touches them, the `[LIVE]` checks that call no paid AI provider and leave no test records, on the running app (its live pass) |

**The standard is four files, read as one checklist.** "All checks" and "the latest build standards"
mean every check in all four. A check ID is defined once, in one file:

| File | Checks |
|------|--------|
| `build-standards.md` (this file) | S, VC, A, R, U, D, I |
| `build-standards-2.md` | M, G, X, T, Q, WM, V |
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

**S10** [Tier 0] [FIX] **Learnings file wired in** -- `LEARNINGS.md` exists in the project root, and `CLAUDE.md` imports it once, the way Build step h writes it: a `## Learnings` heading, a blank line, then `@LEARNINGS.md`. That heading is the next `## ` heading after the canary's heading, stepping past the muddy-water heading if it comes first, then past the keep-the-human heading if it comes next, and then past the right-question heading if it comes next. Fix: create the header-only file per `learnings.md` if it is missing; put the three lines directly before that next heading (at the end of the file if there is none). An `@LEARNINGS.md` line anywhere else is moved there, never copied, and a `## Learnings` heading it sits under goes with it, with any lines of the person's own under that heading, as S13 says. Leave every other line untouched. Never add entries during a fix -- each entry needs the user's yes.

**S11** [Tier 0] [FIX] **Settle, filter, verify in CLAUDE.md** -- In `CLAUDE.md`, the next `## ` heading after the canary's heading is `## Settle, filter, verify — the muddy-water principle`, and that section appears once. Fix: put the "Section -- copy exactly" block from `muddy-water.md` directly before the next `## ` heading after the canary's heading (at the end of the file if there is none): insert it word for word if it is missing, or move it there unchanged if it sits anywhere else. Never leave two copies; leave every other line untouched.

**S12** [Tier 0] [FIX] **Keep the human able to notice, in CLAUDE.md** -- In `CLAUDE.md`, the next `## ` heading after the canary's heading, stepping past the muddy-water heading if it comes first, is `## Keep the human able to notice — against approval fatigue and blind trust`, and that section appears once. Fix: put the "Section -- copy exactly" block from `human-in-the-loop.md` directly before that next heading (at the end of the file if there is none): insert it word for word if it is missing, or move it there unchanged if it sits anywhere else. Never leave two copies; leave every other line untouched. A section whose rule 4 still has the old sentence ("Now and then, plant a known harmless flaw in a review to check that attention is real, and reveal it right after.", which may wrap across lines) gets that rule 4 item replaced in place by rule 4 from the block, word for word, per "Old rule 4" in `human-in-the-loop.md`. That fix moves and copies nothing and changes no other line.

**S13** [Tier 0] [FIX] **Instruction-drift canary in CLAUDE.md** -- A root `CLAUDE.md` exists and its first section is `## Canary — instruction-drift check (highest priority)`. Fix: no `CLAUDE.md` → create it with only the `# Project instructions` title and the canary section from `make-it.md` Build step h (S10-S12 and S16 add the rest); `CLAUDE.md` without the canary → insert that section directly before the file's first `## ` heading, so the `#` title and any text under it stay together on top (at the end of the file if it has no `## ` heading), or move it there if it sits lower down. Fill `[BUILDER_NAME]` from `builder_name` in app-context.json; empty or absent → step h's `🐤 canary ok` fallback. Leave every other line untouched. Run it before S10-S12 and S16: all five write `CLAUDE.md`, and so does S14 (S14 last), and S10-S12 and S16 place their sections after the canary. In any order, they end as a fresh build has them -- canary, muddy-water, keep-the-human, right-question, `## Learnings` -- with the file's other sections after, in their old order. A block that S10-S12 and S16 move takes the blank line before it along, so none is left behind. No check that writes `CLAUDE.md` deletes a line the person wrote: a line of theirs under a section S10-S16 carry stays in the file, in its order, directly after that section's own block, whether the section is moved, replaced or left in place.

**S14** [Tier 0] [FIX] **Which make-it skill, when, in CLAUDE.md** -- In `CLAUDE.md`, the section `## Which make-it skill, when` appears once, directly after the `## Learnings` section that holds the `@LEARNINGS.md` import (it is the next `## ` heading after that one), and reads word for word as the "Section -- copy exactly" block of `skill-triggers.md`, with any lines of the person's own after the block. Fix, with S10-S13 and S16 as one change and S14 last: missing → insert the block directly before the next `## ` heading after that `## Learnings` section, with one blank line before it and one after it (at the end of the file if there is no such heading: one blank line before it, and the file ends with the block); an older or reworded copy → replace it with the block; a second copy → remove it; a copy anywhere else → move it there. Nothing else in the file changes: a line of the person's own after the block stays, as S13 says. In the catch-up list it is one plain line, "instructions that help me pick the right tool for each job", applied or left like any other [FIX] gap.

**S15** [Tier 0] [FIX] **Project specialist record** -- `.make-it/app-context.json` holds `expert_persona` as the record `references/expert-personas.md` describes (`primary`, `added`, `set_by`, `set_at`). An older value -- a plain text value, an empty one, a record with an empty `primary.specialist`, or no field -- fails. While `project_type` is unset the check is skipped with no line: it runs once `project_type` becomes set. Fix, once (at /resume-it's catch-up, or in /make-it's or /retrofit-it's build-verify): work the record out by the reference's rule from `app-context.json`, with `set_by` the skill running the check (`"/resume-it"`, `"/make-it"` or `"/retrofit-it"`) and `set_at` today's date, write it in place of the older value, and say one plain line to the user with the same line in `CHANGELOG.md` (for a plain text value that named a specialist, the line says what it was). The fix runs once: after it the check passes.

**S16** [Tier 0] [FIX] **An off-subject answer is "didn't run", in CLAUDE.md** -- In `CLAUDE.md`, the next `## ` heading after the canary's heading, stepping past the muddy-water heading if it comes first and then past the keep-the-human heading if it comes next, is `## An off-subject answer is "didn't run" — the right-question principle`, that section appears once, and it reads word for word as the "Section -- copy exactly" block of `right-question.md`, with any lines of the person's own after the block. A `## ` heading that begins `An off-subject answer is "didn't run"` is this section, whatever follows on the line. Fix: put that block directly before that next heading (at the end of the file if there is none): insert it word for word if it is missing, replace a reworded copy with it (its heading too), or move it there unchanged if it sits anywhere else. A line that is the person's own (it is not a changed form of one of the block's lines) is kept after the block, as S13 says, and so is text the person added to the end of one of the block's own lines, as its own line after the block. Never leave two copies and never reword the block; leave every other line untouched.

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
