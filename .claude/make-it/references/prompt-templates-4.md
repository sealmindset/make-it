# Prompt Templates Reference -- part 4 of 4

Continues `prompt-templates.md` (same folder), which says how the four files fit together. This file holds Prompt #10g, then Prompts #11 to #14.

---

### Prompt #10g: AI Accounting -- cost, value, and the model ladder (always runs if AI features exist)

```
Add AI accounting to [PROJECT_NAME]: count, price and name every AI call, measure what the AI's
work is worth, and check whether cheaper models are used where they are good enough.

Mode: [MODE]   (retrofit = an existing app, the main path | new-build = during /make-it Build)
Stack: [STACK]
Multi-tenant: [MULTI_TENANT]   (true adds tenant_id and fair-share infra; false = no tenant column anywhere)
Cloud bill: [INFRA_SOURCE]     (aws | azure | gcp | none; local dev always uses mock)
Cost-allocation tag key: [INFRA_TAG_KEY]
Agents (from the registry, AI17): [AGENTS_WITH_TIERS]
Admin gate: [ADMIN_GATE]        (the permission check the admin pages use, or "none")

Read ~/.claude/make-it/references/ai-accounting.md in full first. It is the spec; the section
numbers below are its sections. Build-standards checks: AC01-AC16, ACV01-ACV03.

--- STEP 1: FIND (retrofit mode; read-only, change nothing yet) ---
1. List every AI call site (section 12, step 1): file:line, agent (existing or a proposed slug),
   what it does in one plain line, and where its model comes from, with the value the deployed
   app actually resolves (rule 10).
2. Mark each of the seven surfaces none / partial / present, naming the files of anything that
   exists. A present surface is extended, never rebuilt.
3. Draft the ladder report (section 6): the verdict (no ladder / fixed per agent / routed per
   call) and one row per call site with the suggested tier, why, and the estimated saving. Keep
   it for the report; nothing is written to the project yet.
4. Stop and report: the call sites, the surfaces found, the ladder verdict and the three biggest
   savings, in plain words. Building waits for the plan approval of the skill that runs this
   prompt.
New-build mode: skip 1-2; draft the ladder report from each agent's planned tier.

--- STEP 2: METER (sections 3-5) ---
- Write the ladder report from step 1 to .make-it/ai-ladder.md.
- No agent registry (AI17)? Create it first from step 1's call-site list (slug, name, type,
  tier as deployed): AC03 checks every call against it.
- Migration: ai_usage_events, model_prices, ai_outcomes, value_baselines, agent_controls,
  tier_models, budget_caps, provider_breakers, control_audit_log, ai_comparisons, infra_cost_daily,
  vendor_spend, spend_statements, statement_counters. tenant_id columns only if multi-tenant.
- The one metering wrapper (section 4), with the agent slug a required argument. Route every
  call site from step 1 through it, one agent at a time, running that agent's existing tests
  after each. Never change what an agent sends to the model while doing this.
- Seed model_prices from each provider's current public price page (source URL + today's date);
  seed agent_controls (mode on, tier from the registry, escalate off in retrofit
  mode and on in new-build mode), statement_counters (one row) and tier_models (from AI_MODEL_HEAVY /
  STANDARD / LIGHT as deployed).
- The CI test for AC03.

--- STEP 3: OUTCOMES AND ROI (section 7) ---
- Hook accepted / corrected / redone into the app's own actions on AI results; add the
  correction-window job for auto / corrected where the app has no approve step.
- Rollups: cost per completed task (+ median, p90), verdict rates, done without a person;
  dollar ROI only where value_baselines has a row.

--- STEP 4: CONTROL PLANE (section 8) ---
- Agent mode / tier / escalation, tier models, budget caps checked before each call, the
  provider breaker, one-click prompt rollback (AI08 versions), control_audit_log on every change.
- The one-step escalation and the replay proof for stepping down (section 6).

--- STEP 5: INFRA AND STATEMENTS (sections 9-10) ---
- The [INFRA_SOURCE] adapter (AWS built; Azure / GCP stubs), the mock adapter for local dev, the
  daily collector, manual vendor lines.
- Spend statements with the counter-row numbering, frozen payload, print stylesheet.

--- STEP 6: PAGES (section 11) ---
- The seven surfaces under the "AI & Spend" sidebar group, behind ai_accounting.view /
  ai_accounting.manage (seed both for Super Admin and Admin). Use the app's DataTable and page
  patterns. Admin gate "none" → skip this step and STEP 5's statements, and list both as not
  built yet in TODO.md.

--- STEP 7: SEED AND VERIFY ---
- Dev seed: about 200 ledger rows over 30 days across every agent and tier, outcomes for most of
  their tasks, one value baseline, one budget cap, three days of mock infra rows, one vendor line.
- Run AC01-AC16; with the app running, ACV01-ACV03. Report each check passed or failed from what
  ran.

--- ENVIRONMENT VARIABLES ---
Add section 14's variables to .env.example and docker-compose.yml (INFRA_COST_SOURCE=mock in the
local .env), and to app settings when the G-series settings exist.
```

**Required context:** agent registry (AI17) with tiers, stack, multi-tenancy, cloud provider,
deployment target, admin permission check
**Runs when:** ai_features.needed = true (every AI app; the accounting is not optional)
**Runs AFTER:** Prompt #10-provider, #10b/c (needs the provider layer, BaseAgent, the registry
and managed_prompts) and #10e (budget refusals reuse its safe error messages); after #10f when
the brain layer is built (its curator is an agent like any other)
**Retrofit:** /retrofit-it Phase F3 and the /resume-it catch-up run it with MODE = retrofit

---

## Prompt #11: Secure Everything

```
Implement security for [PROJECT_NAME] following Zero Trust principles.

Protect:
- Network: Use private connections for all services
- Data: Encrypt everything in transit and at rest
- Secrets: Store all passwords/keys in a managed secrets service
- Input: Validate all user input
[AI_SECURITY_LINE]
- Access: Only authenticated users with right permissions
- Secrets in git: gitleaks pre-commit hook configured (.gitleaks.toml allowlists mock tokens)
- Container scanning: Trivy config (trivy.yaml) for CI pipeline consumption

Rate limits: [RATE_LIMIT]
AI rate limits (if AI features): [AI_RATE_LIMIT] (separate from general API rate limits)

Verify AI operational safety controls (if AI features):
- Confirm sanitizePromptInput() is called before every AI invocation
- Confirm validateAgentOutput() is called after every AI response
- Confirm AI rate limiting middleware is applied to all AI routes
- Confirm prompt size validation rejects oversized inputs
- Confirm AI error responses do not leak provider details
- Confirm system prompts include anti-injection and anti-jailbreak instructions
- Confirm PII masking is active for external AI providers
These controls are implemented by Prompt #10e Parts 1-8. This prompt verifies they are wired.

Verify prompt template content validation (if Tier 2/3 prompt management):
- Confirm validatePromptTemplate() is called on all prompt save (PUT/POST) endpoints
- Confirm safety preamble is immutable: not in DB, not in admin UI, prepended by runtime
- Confirm get_prompt() output starts with safety preamble for every managed prompt
- Confirm new edits save as status=draft, not active
- Confirm Test button runs: blocklist + sanitize + test cases + mini NeMo check
- Confirm Publish button is disabled until testPromptDraft() passes
- Confirm render_prompt() sanitizes all variable values via sanitizePromptInput()
- Confirm template variables containing <script> are escaped in rendered output
- Confirm risk_flag warnings appear for suspicious patterns, overrides logged
- No skill puts a risk_flag count in the PR at ship, so there is nothing to confirm (ship-it-guide.md, "What make-it runs before /ship-it")
These controls are implemented by Prompt #10e Part 9. This prompt verifies they are wired.
```

**Required context:** whether AI features exist, rate limit needs
**Always runs:** Yes (security is non-negotiable)

---

## Prompt #12: Add Mock Services for Local Development

```
Set up mock services for [PROJECT_NAME] so the full application can be tested
locally without any external dependencies or service tickets.

Mock services needed:
[MOCK_SERVICES_BLOCK]

For EACH mock service:
- If a ready-made mock exists in the mocksvcs catalog, use it directly:
  - mock-oidc (internal port 10090, host-mapped to 3007) -- OIDC Provider for local dev
  - mock-github (port 3006) -- GitHub REST API
  - mock-cribl (port 3005) -- Cribl Stream log ingestion
  - mock-jira (port 8443) -- Jira Software REST API v2/v3
  - mock-tempo (port 8444) -- Tempo Timesheets API v4 (shares seed data with mock-jira)
- If no ready-made mock exists, generate a custom one:
  1. A lightweight FastAPI application in mock_{service_name}/ that implements
     ONLY the endpoints the app actually calls (not the entire external API)
  2. Pre-seeded test data that matches the app's domain and use cases
  3. In-memory storage (data resets on container restart -- this is intentional)
  4. A health check endpoint at GET /health
  5. A Dockerfile (Python 3.12, Alpine base, non-root user)
  6. A docker-compose service entry with:
     - Health check
     - Shared network with the app services
     - Docker Compose profile "dev" (so mock services are excluded from production)
     - Environment variables for configuration

Note: mock-tempo requires mock-jira when both are included -- they share
a DATA_SEED for consistent user/project data across services.

Mock OIDC service (if auth is needed):
- Include mock-oidc as a Docker service built from source (Python 3.12 + FastAPI)
- Copy the mock-oidc source into mock-services/mock-oidc/ in the project
- Pre-seed with test users that match the app's roles:
  [MOCK_USERS_BLOCK]
- Default OIDC client: mock-oidc-client / mock-oidc-secret
- Split URL architecture is BUILT INTO the mock-oidc discovery document:
  configure MOCK_OIDC_EXTERNAL_BASE_URL (browser-facing, e.g., http://localhost:3007)
  and MOCK_OIDC_INTERNAL_BASE_URL (container-facing, e.g., http://mock-oidc:10090)
  as environment variables on the mock-oidc container
- The app does NOT need OIDC_INTERNAL_URL or URL rewriting -- mock-oidc handles it
- Serves a browser-based user picker for interactive login

mock-oidc Docker service pattern:
  mock-oidc:
    build: ./mock-services/mock-oidc
    environment:
      MOCK_OIDC_EXTERNAL_BASE_URL: http://localhost:${MOCK_OIDC_HOST_PORT:-3007}
      MOCK_OIDC_INTERNAL_BASE_URL: http://mock-oidc:10090
    ports:
      - "${MOCK_OIDC_HOST_PORT:-3007}:10090"
    healthcheck:
      test: ["CMD", "python3", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:10090/health')"]
      interval: 10s
      timeout: 5s
      retries: 3
    profiles: ["dev"]

mock-oidc Dockerfile (mock-services/mock-oidc/Dockerfile):
  FROM python:3.12-slim
  WORKDIR /app
  COPY requirements.txt .
  RUN pip install --no-cache-dir -r requirements.txt
  COPY . ./mock_oidc/
  EXPOSE 10090
  CMD ["uvicorn", "mock_oidc.main:app", "--host", "0.0.0.0", "--port", "10090"]

Environment variable wiring:
- .env must point all service URLs to the local mock services
- .env.example must document the production URLs (commented out) alongside
  the mock URLs (active) so developers understand what changes for production
- Example:
    # Local development (mock services)
    OIDC_ISSUER_URL=http://localhost:3007  # host-mapped port for mock-oidc
    JIRA_BASE_URL=http://localhost:8443
    TEMPO_BASE_URL=http://localhost:8444
    GITHUB_API_URL=http://localhost:3006
    # Production (uncomment and set real values for your OIDC provider)
    # OIDC_ISSUER_URL=https://your-oidc-provider.example.com
    # JIRA_BASE_URL=https://jira.example.com
    # TEMPO_BASE_URL=https://api.tempo.io
    # GITHUB_API_URL=https://api.github.com

Service client pattern:
- Every external dependency must have a client class/module
- The client reads its base URL from an environment variable
- The client does NOT check whether the URL points to a mock or real service
- No if/else branching for development vs production -- same code path everywhere
- CRITICAL: Service clients MUST only call endpoints that actually exist on the
  mock services. Before writing a service client method, verify the mock service
  implements that endpoint. Known mock service API contracts:
    - mock-jira: Use /rest/api/2/project/search for projects (NOT /rest/api/3/project).
      Use /rest/api/3/search/jql for issue search (NOT /rest/api/3/search GET).
      Use /rest/api/3/issue/{key} for individual issues.
    - mock-tempo: All requests require Authorization: Bearer header.
      Use /4/worklogs for worklogs, /4/teams for teams.
    - mock-oidc: Use /users/{sub} PUT to register users, /clients/{id} PUT for
      redirect URIs. Userinfo only returns sub, email, name, preferred_username
      (NO role or custom claims).
  If you're unsure whether an endpoint exists on a mock service, read the mock
  service's route files before writing the client method.

Mock service auth middleware:
- When generating custom mock services with Bearer token auth, the auth check
  MUST be case-insensitive: `authHeader.toLowerCase().startsWith("bearer ")`
- Different HTTP clients send "Bearer", "bearer", or "BEARER" -- a case-sensitive
  check causes intermittent 401 errors that are hard to debug
- Example (Python):
    class JiraClient:
        def __init__(self):
            self.base_url = os.getenv("JIRA_BASE_URL")
        async def get_projects(self):
            async with httpx.AsyncClient() as client:
                response = await client.get(f"{self.base_url}/rest/api/2/project/search")
                return response.json()

Mock service seeding (MANDATORY):
- Generate a seed script (scripts/seed-mock-services.sh) that runs after
  docker-compose --profile dev up and populates all mock services with app data:
    1. Wait for all mock services to be healthy (poll /health endpoints)
    2. Register app-specific users in mock-oidc via PUT /users/{sub} with
       correct name, email, and preferred_username matching the database seed users
    3. Remove any default mock-oidc users that don't belong to this app
       (mock-oidc may have pre-seeded users from other projects)
    4. Update the mock-oidc client redirect URIs via PUT /clients/{client_id}
       to include the app's actual frontend callback URL (e.g.,
       http://localhost:3100/api/auth/callback)
    5. Verify all mock services return data on their main endpoints
- The seed script must be idempotent (safe to run multiple times)
- The seed script takes every host port from the same variables docker-compose.yml uses (from
  the environment or the project's .env, with the build's port only as the default), never a
  literal, so in a worktree or copy with its own ports it seeds that project's own services
  (check M02)
- The seed script runs as part of the build-verify step, NOT left for the user

Environment variable name consistency (CRITICAL):
- docker-compose.yml environment variable names MUST exactly match the names
  used in the backend config class (e.g., pydantic Settings, dotenv, etc.)
- Common mismatches that cause silent failures:
    docker-compose: OIDC_ISSUER   →  backend expects: OIDC_ISSUER_URL
    docker-compose: JIRA_API_TOKEN →  backend expects: JIRA_AUTH_TOKEN
- After writing docker-compose.yml, cross-reference EVERY env var name against
  the backend config class field names. A single mismatch means the backend
  silently falls back to the default value (which is usually wrong).

Verification:
- After docker-compose --profile dev up, ALL mock services must respond to
  their health check endpoints
- The auth flow must work end-to-end against mock-oidc (login -> callback ->
  JWT cookie -> dashboard)
- Service clients must successfully call mock endpoints and return data
- Mock-oidc must have exactly the right users for this app (no extras, no missing)
```

**Required context:** list of external integrations, auth roles for mock users
**Runs when:** Always (every app has at least auth, which needs mock-oidc)

---

## Prompt #13: Seed Data for Local Development

```
Generate seed data for [PROJECT_NAME] so the app is fully populated on first startup.
The user should open the app and immediately see a living, realistic experience -- NOT
empty pages, NOT blank dashboards, NOT "no data found" messages.

Stack: [STACK]
Database: [DATABASE]
Migration tool: [MIGRATION_TOOL]
Roles: [ROLES_LIST]
Pages: [PAGES_LIST]
Mock OIDC test users: [MOCK_USERS_BLOCK]
External integrations: [INTEGRATIONS_LIST]

Generate a seed migration or startup script that populates the database with:

1. **Users (one per role, matching mock-oidc test users):**
   For each role defined in app-context.json, create a user record with:
   - email matching the mock-oidc test user for that role
   - oidc_subject matching the mock-oidc subject ID (e.g., "mock-admin", "mock-user")
   - name matching the mock-oidc display name
   - role set correctly
   - last_login set to a recent date (so the app looks active)
   CRITICAL: The oidc_subject in the database MUST exactly match the "sub" claim
   that mock-oidc returns in its userinfo response. This is how the auth callback
   maps an OIDC login to a database user with the correct role. If these don't
   match, the user will be created as a new "user" role instead of getting their
   intended role (admin, manager, etc.).
   The mock service seed script (scripts/seed-mock-services.sh) must register
   users in mock-oidc with the same subject IDs used in the database seed.

2. **Core domain records (enough to populate every page):**
   For each page/feature in the app, generate realistic sample data:
   - List pages: 15-25 records with varied statuses, dates, and owners
   - Dashboard metrics: enough underlying data to produce meaningful aggregations
   - Charts/graphs: data spanning at least 6 months of history
   - Detail pages: records with enough related data to look complete
   - Use realistic names, descriptions, and values from the app's domain
   - Vary the data: mix of statuses (active, completed, pending, failed),
     different date ranges, different owners/creators
   - Include some "recent" activity (today, this week) so the app feels alive

3. **Integration-sourced records (if the app syncs from external systems):**
   Create records that look like they were synced from external services:
   - Data source records showing connected/synced status with recent timestamps
   - Sample data that matches the mock service responses
   - Use the same DATA_SEED naming conventions as mock services for consistency

4. **Edge cases and variety:**
   - At least one item in each possible status (don't make everything "active")
   - At least one high-priority/critical item (for alerts, dashboards)
   - Some old records and some very recent ones
   - Records created by different users (spread ownership across roles)

Implementation:
- If using Alembic: create a data migration (separate from the schema migration)
  that uses bulk_insert or op.execute to populate tables
- If using Prisma: create a seed.ts file referenced in package.json prisma.seed
- The seed must be idempotent -- check if data already exists before inserting
  (e.g., use INSERT ... ON CONFLICT DO NOTHING, or check row count first)
- The seed runs automatically on first startup (called from the startup script
  or as part of the migration chain)
- Use deterministic IDs (uuid5 with namespace) so the seed can be re-run safely

Alembic seed data pitfalls (CRITICAL -- these cause migration failures):

1. op.execute() takes ONE argument only:
   # WRONG -- TypeError: execute() takes 2 positional arguments but 3 were given
   op.execute(sa.text("UPDATE x SET y = :val"), {"val": "foo"})
   # CORRECT -- bind params onto the text() object itself
   op.execute(sa.text("UPDATE x SET y = :val").bindparams(val="foo"))

2. sa.text() bind params conflict with PostgreSQL :: cast syntax:
   # WRONG -- SQLAlchemy parses `:lead_id::uuid` as bind param named "lead_id::uuid"
   sa.text("UPDATE teams SET lead_id = :lead_id::uuid WHERE id = :team_id::uuid")
   # CORRECT -- use f-string with deterministic UUIDs (safe for seed data with known IDs)
   sa.text(f"UPDATE teams SET lead_id = '{LEAD_UUID}' WHERE id = '{TEAM_UUID}'")

3. PostgreSQL enum columns require enum types in sa.table():
   If the schema migration creates a column with sa.Enum("open", "closed", name="my_status"),
   the seed data sa.table() definition MUST also use the enum type:
   # WRONG -- ProgrammingError: column "status" is of type my_status but expression is VARCHAR
   sa.column("status", sa.String)
   # CORRECT -- reference the existing enum type (create_type=False prevents recreation)
   sa.column("status", sa.Enum("open", "closed", name="my_status", create_type=False))

4. UUID columns with VARCHAR bind params:
   When inserting into UUID columns via bulk_insert with sa.table(), pass uuid.UUID
   objects (not strings) for UUID columns. If using raw SQL, PostgreSQL accepts UUID
   strings without explicit casts when the column type is UUID.

Data volume guidelines:
- Users: 1 per role (4-6 typically)
- Primary domain objects: 15-25 each (forecasts, scenarios, projects, etc.)
- Secondary/child objects: 3-5 per parent (tasks per project, items per list)
- History/log records: 50-100 (activity feeds, audit logs)
- Dashboard data: enough for 6-12 months of chart data points
```

**Required context:** roles, pages, features, integrations, mock-oidc test users, database/ORM choice
**Runs when:** Always -- every app needs seed data for a meaningful first-run experience

---

## Prompt #14: Standard UI Components

```
Generate the four standard UI components for [PROJECT_NAME]. These components provide
a polished, production-ready experience out of the box. They are built into every app
by default -- the user can customize them after the initial build.

Stack: Next.js with Tailwind CSS, shadcn/ui, lucide-react
Pages: [PAGES_LIST]
Roles: [ROLES_LIST]

Generate ALL FOUR components below. Do NOT skip any.

--- Component 1: Breadcrumb Navigation ---

File: components/breadcrumbs.tsx

Create an auto-generated breadcrumb component that derives breadcrumbs from the current
URL path using usePathname().

Requirements:
- SEGMENT_LABELS map populated with ALL pages in this app:
  [For each page, map the URL segment to a human-readable label, e.g.:
   "dashboard": "Dashboard",
   "forecasting": "Forecasting",
   "scenarios": "Scenarios",
   "settings": "Settings",
   "admin": "Admin",
   "users": "Users",
   etc.]
- Home icon (lucide Home) as first breadcrumb, links to /
- ChevronRight separators between items (aria-hidden)
- Last item styled as current page (font-medium, text-foreground, not clickable, aria-current="page")
- Intermediate items are clickable links (text-muted-foreground, hover:text-foreground)
- UUID/ID segments auto-detected (regex for UUIDs, numeric IDs) and truncated
- Kebab-case/snake_case segments auto-converted to Title Case
- Returns null on dashboard/home page (no breadcrumbs needed)
- nav element with aria-label="Breadcrumb"

--- Component 2: DataTable with Excel-Style Filters ---

**IMPORTANT: For FastAPI + Next.js scaffold builds, the DataTable is PROVIDED by the scaffold
(4 files copied as-is). Do NOT regenerate these files. Only use this section for non-scaffold
builds or as a reference for what the scaffold provides.**

Files (all 4 are REQUIRED -- missing any file breaks features):
- components/data-table.tsx (main container -- wires TanStack models, renders table)
- components/data-table-column-header.tsx (Excel-style filter popover per column)
- components/data-table-toolbar.tsx (global search, faceted filter buttons, column visibility)
- components/data-table-pagination.tsx (page size selector, page navigation buttons)

Dependencies to install: @tanstack/react-table

Requirements:
- Custom filter function (arrIncludesFilter) for array-based multi-select filtering
- State: sorting, columnFilters, columnVisibility, pagination -- ALL persisted to localStorage
- LocalStorage persistence with configurable storageKey prop (e.g., "users-table")
- Persisted state keys: {storageKey}:sorting, {storageKey}:columnFilters, etc.
- Error handling on localStorage (graceful fallback on quota or parse errors)
- Column header (DataTableColumnHeader) with:
  - Sort toggle: click to cycle ascending → descending → unsorted
  - Visual sort indicators: ArrowUp (asc), ArrowDown (desc), ChevronsUpDown (unsorted)
  - Excel-like filter dropdown with:
    - Search box to filter available values ("Search values...")
    - "Select All" / "Clear" buttons
    - Checkbox list showing each unique value with row count
    - Max-height scrollable area (192px) for long value lists
    - "X of Y selected" indicator
    - Close on outside click (useRef + document mousedown listener)
  - Uses getFacetedRowModel() and getFacetedUniqueValues() for smart value extraction
- Toolbar (DataTableToolbar) with:
  - Search input targeting a specific column (via searchKey prop)
  - Faceted filter buttons (via filterableColumns prop) with badge showing active count
  - Column visibility "Columns" dropdown with checkboxes per column
  - Active filter count badge
  - "Reset" button to clear all filters when customizations are active
- Pagination (DataTablePagination) with:
  - Page size selector dropdown: 10, 20, 50, 100 rows
  - Navigation: First (ChevronsLeft), Prev (ChevronLeft), Next (ChevronRight), Last (ChevronsRight)
  - "Page X of Y" text indicator
  - Row count display (total filtered rows)
  - Smart button disabling (first page disables First/Prev, last page disables Next/Last)

DataTable component props:
  columns: ColumnDef<TData, TValue>[]   -- column definitions (MUST use DataTableColumnHeader)
  data: TData[]                          -- data array from API
  searchKey?: string                     -- column ID for toolbar search
  searchPlaceholder?: string             -- search input placeholder text
  filterableColumns?: FilterableColumn[] -- toolbar faceted filter definitions
  storageKey?: string                    -- localStorage key prefix for state persistence
  onRowClick?: (row: TData) => void      -- row click callback

**MANDATORY: Every column definition MUST use DataTableColumnHeader for the header property:**
```typescript
// CORRECT -- provides Excel filtering + sorting
header: ({ column }) => <DataTableColumnHeader column={column} title="Status" />

// WRONG -- no filtering, no sorting, defeats the purpose of the DataTable
header: "Status"
```

Every list page in the app MUST use this DataTable component with ALL props configured.
Define column definitions with DataTableColumnHeader for each list page:
[PAGES_THAT_HAVE_LISTS]

--- Component 3: Navigation Search (Command Palette) ---

File: components/quick-search.tsx

Create a command palette accessible via ⌘K (Mac) / Ctrl+K (Windows).

Requirements:
- Trigger button: outline variant, search icon, "Search..." text, ⌘K keyboard hint badge
- Modal dialog (shadcn Dialog) with search input and scrollable results list
- Fuzzy search with weighted scoring across title, description, and keywords:
  - Exact title match: highest priority
  - Title starts with query: high priority
  - Title contains query: medium priority
  - Keyword match: medium priority
  - Description contains: low priority
- Keyboard navigation: Arrow Up/Down, Enter to select, Escape to close, Tab to cycle
- selectedIndex state with scroll-into-view behavior
- Footer with keyboard hint badges (↑↓ Navigate, ↵ Select, Esc Close)
- Reset query and selection when dialog closes

Populate NAVIGATION_ITEMS with ALL pages in this app:
[For each page:
  { id: "page-slug", title: "Page Name", description: "What this page does",
    href: "/page-path", icon: AppropriateIcon, keywords: ["related", "terms"],
    category: "navigation" }
]

Populate SETTINGS_ITEMS for any settings/admin pages.

--- Component 4: Theme Toggle (Light/Dark/System) ---

**IMPORTANT: For FastAPI + Next.js scaffold builds, both theme files are PROVIDED by the scaffold
(copied as-is). Do NOT regenerate these files. Only use this section for non-scaffold builds.**

Files (both REQUIRED):
- components/theme-provider.tsx (next-themes wrapper)
- components/mode-toggle.tsx (cycle toggle button)

Dependencies to install: next-themes

Requirements:
- ThemeProvider: client component wrapping NextThemesProvider, passes all props through
- Root layout integration:
  - <html lang="en" suppressHydrationWarning>
  - <body suppressHydrationWarning>
  - ThemeProvider with attribute="class", defaultTheme="system", enableSystem,
    disableTransitionOnChange
- ModeToggle: single button that CYCLES through themes on click: light → dark → system → light
  - Icons change per current theme: Sun (light), Moon (dark), Monitor (system)
  - mounted state pattern to prevent hydration mismatch (render disabled placeholder until mounted)
  - Title attribute shows current theme name
- globals.css must include oklch CSS variables for both :root (light) and .dark themes
  covering: background, foreground, card, popover, primary, secondary, muted, accent,
  destructive, border, input, ring, success, warning, and their -foreground variants
- tailwind.config.ts must set darkMode: "class" and extend all theme colors via CSS variables

**CRITICAL: All pages MUST respond to the theme toggle (build-verify check U09, V13):**
- No hardcoded colors anywhere in .tsx page files (no hex #fff, no rgb(), no hsl(), no oklch() literals)
- All colors via CSS variables (var(--primary), var(--background), etc.) or Tailwind semantic
  classes (bg-primary, text-muted-foreground, border-border)
- Status badges use color-mix: `color-mix(in oklch, var(--primary) 15%, transparent)`
- Inline styles must reference CSS variables, never literal color values
- Build-verify greps page files for hardcoded color patterns -- violations are auto-fixed

--- Layout Integration ---

The authenticated layout (e.g., app/(authenticated)/layout.tsx) MUST wire these components
into the header bar:

<div className="flex h-14 items-center gap-4 border-b bg-muted/40 px-6">
  <SidebarTrigger />
  <Breadcrumbs />
  <div className="flex-1" />
  <QuickSearch />
  <ModeToggle />
</div>

This header bar sits above the page content, inside the main content area (right of sidebar).

--- Frontend/Backend Type Alignment (CRITICAL) ---

Frontend TypeScript interfaces MUST exactly match backend Pydantic schema field names.
Read each backend schema (schemas/*.py) before creating frontend types.

Common mismatches to avoid:
- Backend field_name vs frontend fieldName (use snake_case to match Python)
- Backend returns list[] but frontend expects PaginatedResponse wrapper
- Backend has 'title' but frontend defines 'label'
- Backend has 'task_count' but frontend defines 'tasks_count'

Build-verify must compare backend response JSON keys against frontend type definitions.
```

**Required context:** pages list, roles list, features
**Always runs:** Yes -- every app gets these four standard UI components
