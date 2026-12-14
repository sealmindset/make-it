# Prompt Templates Reference

These are the 14 Claude Code prompts that /make-it generates BEHIND THE SCENES based on the user's answers. The user never sees or writes these prompts -- the skill fills in all [BRACKETS] automatically from the conversation context.

The skill executes these in order, skipping any that don't apply.

---

**The prompt templates reference is split into three files, read as one.** A reference to `prompt-templates.md` means all of them.

| File | Holds |
|------|-------|
| `prompt-templates.md` (this file) | Prompts #1 to #9e |
| `prompt-templates-2.md` | Prompt #10 (#10 through #10g) |
| `prompt-templates-3.md` | Prompts #11 to #14 |

Each file stays small enough for a skill to load whole (`scripts/test-references-load.sh`): a file
over the limit is skipped or cut short without an error.

## Prompt #1: Start a New Project

```
Create a new SaaS project called [PROJECT_NAME].

Purpose: [PURPOSE]
Main features: [FEATURES_LIST]
Users: [USER_DESCRIPTION]

Set up the project structure with:
- Frontend [FRONTEND_FRAMEWORK]
- Backend [BACKEND_FRAMEWORK]
- Mock services (for local development testing)
- Code quality tools (linting, formatting, type checking, pre-commit hooks -- configured automatically)
- Infrastructure [Terraform]
- Documentation

Also create:
- README.md with: project name/description, features, tech stack, prerequisites, quick start (clone, configure, run), project structure overview, test users/roles, API overview (link to docs if exists), development commands, and deployment notes. This is the front door for anyone visiting the repo -- it must describe what the project IS and how to use it. Do NOT mention /make-it, /ship-it, /resume-it, or Claude Code in the README.
- CHANGELOG.md with an initial "## [0.1.0] - [DATE]" entry listing the project setup
- TODO.md with high/medium/low priority sections (populate during build)
- .env.example with all required environment variables (commented with descriptions)
  - If a security scanner is configured in app-context.json, include its integration vars:
    # Security Scanner (optional -- configure if your org uses one)
    # SECURITY_SCANNER_URL=
    # SECURITY_SCANNER_API_KEY=
- Copy .env.example to .env for local development (this file is gitignored)

Dependency version rules:
- Always use the LATEST STABLE version of every dependency
- For Next.js, use the latest 15.x release (not 14.x)
- For React, use the version required by the chosen Next.js version
- Check for known CVEs before pinning any version
```

**Required context:** project name, purpose, features, users, stack choice
**Always runs:** Yes

---

## Prompt #2: Design the User Interface

```
Design a modern web interface for [PROJECT_NAME].

Pages needed:
- Login page
- Dashboard (main page after login)
[CUSTOM_PAGES]
- Admin panel
- User profile

Make it responsive and easy to use on mobile and browser.

Layout rules:
- Create ONE shared authenticated layout with sidebar navigation (not per-page layouts)
- All authenticated pages share this layout via a route group like (authenticated)/layout.tsx
- Do NOT duplicate the sidebar/layout in individual page directories
- The authenticated layout MUST include a header bar with this exact structure:
    Header Bar (h-14, border-b, bg-muted/40, px-6)
    ├── SidebarTrigger (expand/collapse sidebar)
    ├── Breadcrumbs (auto-generated from URL path)
    ├── Spacer (flex-1)
    ├── QuickSearch (⌘K command palette trigger button)
    └── ModeToggle (light/dark/system theme toggle)

Standard UI components (built into every app -- see Prompt #14 for details):
- Breadcrumbs: auto-generated from URL path, with SEGMENT_LABELS for all app pages
- DataTable: TanStack React Table v8 with Excel-style column filters -- use for ALL list pages
- QuickSearch: ⌘K/Ctrl+K command palette with all pages and app actions searchable
- ModeToggle: light/dark/system theme toggle with next-themes

Font rules:
- NEVER use external font CDNs (Google Fonts, Adobe Fonts, Typekit, etc.)
- Enterprise environments use SSL-inspecting proxies (Zscaler, Netskope, GlobalProtect, etc.)
  that block external font downloads during Docker builds, causing build failures
- ALWAYS use system font stacks:
    --font-sans: system-ui, -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
    --font-mono: ui-monospace, SFMono-Regular, "SF Mono", Menlo, Consolas, monospace;
- Do NOT import from next/font/google or any Google Fonts URL
- Configure font-sans and font-mono as CSS custom properties in globals.css

Data fetching rules:
- Each page must fetch data from the backend API using the API client (lib/api.ts)
- Do NOT use hardcoded mock data in page components
- If the backend is not yet connected, create a mock API service layer that returns
  sample data through the same API client interface, so swapping to real data later
  requires changing only the service layer, not every page

Frontend API proxy pattern (CRITICAL for auth cookies):
- next.config.ts MUST include rewrites() to proxy /api/* to the backend
  Example: { source: '/api/:path*', destination: `${process.env.BACKEND_INTERNAL_URL || 'http://localhost:8000'}/api/:path*` }
- Frontend API client BASE_URL MUST be "/api" (relative, same-origin path)
  NOT "http://localhost:PORT" or any absolute URL
- All apiGet/apiPost/etc calls use paths WITHOUT /api prefix: apiGet("/dashboard"), apiGet("/projects")
  The BASE_URL adds the /api prefix automatically
- BACKEND_INTERNAL_URL must be set in the frontend Dockerfile at build time for standalone output
- This pattern prevents cross-origin cookie blocking in modern browsers
```

**Required context:** project name, custom pages from features
**Always runs:** Yes

---

## Prompt #3: Choose Technology Stack

```
Recommend the best technology stack for [PROJECT_NAME].

Requirements:
- Type: [APP_TYPE]
- Users: [USER_COUNT_ESTIMATE]
- Security: [COMPLIANCE_NEEDS]
- Special features: [SPECIAL_FEATURES]

Suggest a modern technology stack:
- Next.js frontend
- [BACKEND_FRAMEWORK] backend (FastAPI, Node.js/Express, or similar)
- [DATABASE_TYPE] database
- [CLOUD_PROVIDER] cloud services

Version policy: Always use the latest stable release of each dependency.
Do NOT pin to older major versions (e.g., Next.js 14 when 15 is stable).
```

**Required context:** app type, user count, compliance, special features
**Always runs:** Yes (validates/confirms stack decision from Phase 2)

---

## Prompt #4: Design the Architecture

```
Design the system architecture for [PROJECT_NAME] using M.A.C.H. principles.

Key features:
[FEATURES_LIST]

Show me:
- How services should be separated
- What APIs are needed
- How frontend and backend connect
- Cloud services to use

Database setup:
- If using Python + SQLAlchemy: initialize Alembic (`alembic init alembic`),
  configure alembic.ini and env.py to use the async engine, and generate
  the initial migration from the models (`alembic revision --autogenerate -m "initial schema"`)
- If using Node + Prisma: initialize Prisma schema and generate the initial migration
- The database must be usable immediately after `docker-compose up` without manual steps
```

**Required context:** features list, stack choice
**Always runs:** Yes

---

## Prompt #5: Create Cloud Infrastructure

```
Create Terraform configuration for [PROJECT_NAME] on [CLOUD_PROVIDER].

This is a DevOps handoff artifact -- the user never applies this. It will be
reviewed and applied by the DevOps team via automated pipeline.

Target: [CLOUD_PROVIDER]-specific resource organization, separated by environment.

Directory structure:
  infrastructure/
    main.tf           -- [CLOUD_PROVIDER] resources
    variables.tf      -- Configurable values (resource names, SKUs, tags)
    outputs.tf        -- Values needed by the app (connection strings, URLs)
    versions.tf       -- Provider version constraints
    backend.tf        -- Remote state backend configuration
    environments/
      dev.tfvars      -- Dev environment
      staging.tfvars  -- Staging environment
      prod.tfvars     -- Production environment

Services needed:
- Web app for frontend
- Functions for backend
- [DATABASE_TYPE] database
- File storage
[AI_SERVICES_LINE]

Security requirements:
- Private networking (no public access)
- All secrets in a managed secrets service (e.g., Key Vault, Secrets Manager)
- Encryption everywhere

Tagging requirements (all resources):
- app: [PROJECT_NAME]
- environment: var.environment
- managed-by: terraform
- owner: [USER_OR_TEAM]
```

**Required context:** database type, whether AI services needed
**Runs when:** User wants cloud deployment (not just local prototype)

---

## Prompt #6: Add Docker Support

```
Create Docker containers for [PROJECT_NAME].

Components to containerize:
- [FRONTEND_FRAMEWORK]
- [BACKEND_FRAMEWORK]

Mock services to include in docker-compose.yml for local development:
[MOCK_SERVICES_LIST]

Each mock service should:
- Have a health check endpoint
- Be on a shared Docker network with the app services
- Use environment variables from .env for configuration

Use Docker Compose profiles to separate mock services from production services:
- Default profile: app services only (frontend, backend, database, redis)
- "dev" profile: adds all mock services
- Local development runs: docker-compose --profile dev up
- Production deploys: docker-compose up (no mock services included)

Port conflict avoidance:
- Developer machines often have multiple Docker projects running simultaneously.
  Default ports (3000, 5432, 6379, 8000) are almost always already in use.
- BEFORE writing docker-compose.yml, run: `lsof -i :PORT` for each port you plan
  to use. If any port is occupied, pick an alternative immediately.
- Use a consistent port offset strategy for the project (e.g., if 3000 is taken,
  use 3001 for frontend, 8001 for backend, 5434 for postgres, 6383 for redis, etc.)
- Document the chosen ports in .env and .env.example
- Internal Docker networking is NOT affected -- containers talk to each other on
  their internal ports (e.g., redis:6379) regardless of host port mapping

Dockerfile and entrypoint rules:
- If the backend requires database migrations (Alembic, Prisma), the Dockerfile
  CMD MUST invoke an entrypoint.sh script, NOT the application server directly
- The entrypoint.sh script must: wait for DB, run migrations, then exec the server
- Example:
    # WRONG -- migrations never run:
    CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
    # CORRECT -- migrations run on every container start:
    RUN chmod +x entrypoint.sh
    CMD ["./entrypoint.sh"]
- If using pg_isready in entrypoint.sh, install postgresql-client in the Dockerfile

Registry proxy support (I08 -- Dockyard Gateway / ACR cache):
- Three prefix variables cover all upstream registries:
  - DOCKER_HUB_PREFIX -- for Docker Hub images (python, node, postgres, etc.)
  - MCR_PREFIX -- for Microsoft Container Registry images (mssql, dotnet, etc.)
  - GHCR_PREFIX -- for GitHub Container Registry images (zaproxy, org-specific, etc.)
- Every Dockerfile MUST declare the relevant ARG before each FROM instruction:
  - Docker Hub: `ARG DOCKER_HUB_PREFIX=` then `FROM ${DOCKER_HUB_PREFIX}python:3.12-slim`
  - MCR: `ARG MCR_PREFIX=` then `FROM ${MCR_PREFIX}mcr.microsoft.com/mssql/server:2022-latest`
  - GHCR: `ARG GHCR_PREFIX=` then `FROM ${GHCR_PREFIX}ghcr.io/zaproxy/zaproxy:stable`
- In multi-stage builds, repeat the relevant ARG before EACH FROM
  (Docker ARGs do not persist across build stages)
- docker-compose.yml services with `build:` include ALL three prefix args:
    args:
      - DOCKER_HUB_PREFIX=${DOCKER_HUB_PREFIX:-}
      - MCR_PREFIX=${MCR_PREFIX:-}
      - GHCR_PREFIX=${GHCR_PREFIX:-}
- docker-compose.yml services with `image:` use the matching prefix variable
- .env.example documents all three with auto-discovery instructions
- When a Dockyard Gateway (ACR proxy cache) is detected, all three prefixes route
  through the corporate registry, bypassing SSL-inspecting proxies entirely

Make containers secure and optimized for production.
```

**Required context:** stack choice, mock services list
**Runs when:** Multi-runtime stack OR user wants containers

---

## Prompt #7: Add Multi-Tenant Support

```
Make [PROJECT_NAME] support multiple organizations (multi-tenant).

Tenant type: [TENANT_TYPE]

Each tenant should have:
- Their own users
- Separate data
- Custom branding [optional]
- Different subscription levels [if needed]

Use shared database with tenant_id column.
```

**Required context:** tenant type (B2B/B2C/Both)
**Runs when:** Multi-tenancy needed (B2B SaaS, multiple orgs)

---

## Prompt #8: Add User Login

```
Add user authentication to [PROJECT_NAME] using Open Identity Connect (OIDC).

Login provider: [AUTH_PROVIDER]
Token expiry: [TOKEN_EXPIRY]
Auth library: [AUTH_LIBRARY] (e.g., authlib for Python, next-auth for Next.js)
JWT library: PyJWT (Python) or jsonwebtoken (Node.js)

Users should:
- Sign in with SSO (single sign-on)
- Stay logged in securely
- Automatically be created on first login

Implementation requirements:
- Generate the COMPLETE auth flow, not stubs or placeholders
- /auth/login must redirect to the OIDC provider authorization endpoint
- /auth/callback must exchange the authorization code for tokens using [AUTH_LIBRARY],
  get the userinfo from the OIDC provider, then look up the user in the APPLICATION
  DATABASE to get their role. The flow is:
    1. Exchange authorization code for tokens
    2. Call the OIDC userinfo endpoint to get sub, email, name
    3. Query the users table by oidc_subject (or fall back to email)
    4. If found: read ALL effective roles from the user_roles junction table (NOT from OIDC claims).
       Union permissions across all effective roles. The primary_role_id on the users table
       is the highest-precedence role (for display only).
    5. If not found: create a new user with default role ("User"), add to user_roles table
    6. If OIDC group mapping is configured: resolve ALL matching OIDC groups to roles,
       sync the user_roles table (add new matches, keep existing). Skip unmapped groups
       (never use raw group GUIDs as role names). Set primary_role_id to the highest-
       precedence matched role.
    7. Sign a stateless JWT containing {sub, email, name, role_id, role_name,
       roles: [{id, name}], permissions[]} using JWT_SECRET env var.
       role_id/role_name = primary role (display). roles = all effective roles.
       permissions = UNION across all roles. Set expiry to [TOKEN_EXPIRY].
    8. Set the JWT as an httpOnly, secure, sameSite=lax cookie named "token"
    9. Redirect to the dashboard
  CRITICAL: User roles MUST come from the application database, NOT from OIDC
  provider claims. The OIDC provider (mock-oidc in dev, or your configured provider
  in production) only provides identity (sub, email, name). It does NOT provide
  application-specific roles.
- /auth/me must validate the JWT from the cookie and return the decoded user
  (or 401 if no token, expired, or invalid signature)
- /auth/logout must be a POST endpoint that clears the JWT cookie (set maxAge=0
  or expires=past date) and returns a JSON response (e.g., {"message": "logged out"}).
  The frontend logout button must call this endpoint via POST (using the API client),
  then redirect to the login page via client-side navigation (router.push("/")).
  Do NOT implement logout as:
    - A GET endpoint (browsers can prefetch GET requests, causing unintended logouts)
    - A frontend-side link (<a href="/api/auth/logout">) -- this routes to the frontend,
      not the backend, causing a 404
    - A redirect-only endpoint -- the frontend needs to handle the redirect itself
- Include a middleware/dependency that validates the JWT from the cookie and extracts
  the current user for use in protected route handlers (e.g., get_current_user
  dependency in FastAPI)
- The JWT is STATELESS -- no server-side session store (no Redis, no database
  session table). All user info is in the token itself. This makes the app
  horizontally scalable without shared session infrastructure.

JWT signing:
- JWT_SECRET MUST be read from an environment variable (never hardcoded)
- Auto-generate JWT_SECRET in .env during project setup: `openssl rand -hex 32`
- .env.example should have `JWT_SECRET=` (empty) with comment: "Generate with: openssl rand -hex 32"
- In production, JWT_SECRET is provisioned via the cloud secrets manager

Frontend AuthMe type (MUST match JWT payload exactly):
- The /auth/me endpoint returns the decoded JWT payload directly
- AuthMe interface MUST be FLAT -- no .user wrapper, no nested objects:
  interface AuthMe {
    sub: string;
    email: string;
    name: string;
    role_id: string;           // Primary role (highest precedence, for display)
    role_name: string;         // Primary role name (for display)
    roles: {id: string; name: string}[];  // ALL effective roles
    permissions: string[];     // UNION of permissions across ALL roles
  }
- All frontend components use authMe.name (NOT authMe.user.display_name)
- All frontend components use authMe.role_name for display (NOT authMe.role.name)
- authMe.permissions is the union across all roles -- use for access control
- authMe.roles is available for role-specific logic (e.g., classification visibility)
- The User type (for /api/users responses) is SEPARATE from AuthMe

Frontend API client 401 handling (CRITICAL -- do NOT add global redirect):
- The API client's handleResponse function must NOT redirect to "/" on 401
- The login page calls /auth/me to check for existing sessions -- 401 is expected
- If handleResponse redirects on 401, the login page enters an infinite redirect loop
- Auth guards in route layouts handle unauthorized redirects (not the API client)

Mock OIDC configuration for local development:
- The OIDC issuer URL, client ID, and client secret MUST be read from environment
  variables (never hardcoded)
- .env file should point to the mock-oidc service (host-mapped port):
    OIDC_ISSUER_URL=http://localhost:3007
    OIDC_CLIENT_ID=mock-oidc-client
    OIDC_CLIENT_SECRET=mock-oidc-secret
- The mock-oidc service provides a user picker with pre-seeded test users
  (admin, analyst, regular user) so developers can test all role-based flows
- The same auth code works against any OIDC provider in production -- only the
  environment variables change
- Do NOT add any if/else branching for "mock mode" vs "real mode" -- the OIDC
  protocol is identical regardless of provider

Docker OIDC networking:
- The Python mock-oidc service handles internal/external URL split NATIVELY.
  Its discovery document (/.well-known/openid-configuration) returns:
    - Browser-facing endpoints (authorization_endpoint, end_session_endpoint) using
      MOCK_OIDC_EXTERNAL_BASE_URL (e.g., http://localhost:3007)
    - Server-to-server endpoints (token_endpoint, userinfo_endpoint, jwks_uri) using
      MOCK_OIDC_INTERNAL_BASE_URL (e.g., http://mock-oidc:10090)
- The app does NOT need an OIDC_INTERNAL_URL env var or URL rewriting helpers.
  The backend simply fetches /.well-known/openid-configuration from mock-oidc
  (via Docker network: http://mock-oidc:10090) and uses the returned URLs as-is.
  The authorization_endpoint already points to localhost for browser redirects,
  and the token_endpoint already points to the Docker hostname for server calls.
- In docker-compose.yml, set the app's OIDC_ISSUER_URL to the Docker network URL:
    OIDC_ISSUER_URL: http://mock-oidc:10090
- In .env (for local non-Docker development), use the host-mapped port:
    OIDC_ISSUER_URL=http://localhost:3007
- In production, most OIDC providers are reachable from both browser and backend,
  so no split is needed -- same URL works everywhere

Same-origin proxy for OIDC flow:
- The OIDC redirect_uri MUST go through the frontend proxy: {FRONTEND_URL}/api/auth/callback
  NOT {BACKEND_URL}/api/auth/callback
- The login endpoint (/api/auth/login) returns a 302 redirect to OIDC provider (not JSON)
- The login button does: window.location.href = "/api/auth/login" (browser navigation, not fetch)
- Cookies set by the callback are first-party (same origin as frontend)
- This eliminates cross-origin cookie issues that cause auth loops
```

**Required context:** auth provider, token expiry, auth library
**Runs when:** Authentication needed

---

## Prompt #9: User Management + RBAC Permissions

```
Create a production-ready, database-driven RBAC system with full user management
for [PROJECT_NAME]. This is a STANDARD component of every app -- not optional.

Stack: [STACK]
Database: [DATABASE]
Auth provider: [AUTH_PROVIDER]
Pages/resources in this app: [PAGES_LIST]

--- DATABASE SCHEMA ---

Create these 5 tables (in addition to the existing users table):

1. roles
   - id: UUID primary key
   - name: VARCHAR(100) unique, not null
   - description: TEXT
   - is_system: BOOLEAN default false (true for predefined roles -- cannot be deleted)
   - is_active: BOOLEAN default true
   - created_by: UUID FK -> users (nullable for system roles)
   - created_at, updated_at: TIMESTAMP WITH TIMEZONE

2. permissions
   - id: UUID primary key
   - resource: VARCHAR(100) not null (page or feature name, e.g., "forecasts", "users")
   - action: VARCHAR(50) not null (one of: "view", "create", "edit", "delete")
   - description: TEXT (human-readable, e.g., "View the Forecasting page")
   - UNIQUE constraint on (resource, action)

3. role_permissions (junction table)
   - role_id: UUID FK -> roles, not null
   - permission_id: UUID FK -> permissions, not null
   - PRIMARY KEY (role_id, permission_id)

4. user_roles (junction table for multi-role support)
   - user_id: UUID FK -> users, not null, ondelete CASCADE
   - role_id: UUID FK -> roles, not null, ondelete CASCADE
   - PRIMARY KEY (user_id, role_id)
   This table stores ALL effective roles per user. Authorization MUST check this
   table (not just users.primary_role_id). A user's permissions are the UNION of
   permissions across all their effective roles.

5. Modify the existing users table:
   - Add primary_role_id: UUID FK -> roles (highest-precedence role, for DISPLAY only)
   - Keep email, name, oidc_subject, last_login, etc.
   - IMPORTANT: primary_role_id is for display purposes (showing "Admin" in the UI).
     Authorization MUST use the user_roles junction table, not primary_role_id.

WHY MULTI-ROLE IS MANDATORY:
Enterprise identity providers (Azure AD, Okta) assign users to multiple groups.
A user in both "Admin" and "Treasury" groups needs entitlements from BOTH roles.
A single role_id FK forces picking one role, silently dropping the other's
permissions. This causes 403 errors and missing page access that are extremely
hard to debug. The user_roles junction table prevents this by design.

Generate an Alembic migration (or Prisma migration) that:
a. Creates the roles, permissions, role_permissions, and user_roles tables
b. Migrates the existing users.role VARCHAR column to users.primary_role_id FK
c. Seeds the system roles, permissions, and default mappings (see below)
d. For each seeded user, inserts a corresponding row in user_roles linking the
   user to their default role

--- SEED DATA ---

System roles (is_system=true, cannot be deleted):

| Role | Description | Default Permission Level |
|------|-------------|------------------------|
| Super Admin | Full system access, can create custom roles and manage all users | ALL permissions |
| Admin | Can manage app settings, API keys, data sources. Cannot manage users or roles | All except user/role management |
| Manager | Can view most data and run operations (forecasts, scenarios) | View all + create/edit on operational pages |
| User | Read-only access to dashboards and reports | View-only on allowed pages |

Permissions auto-generated from this app's pages/resources:
For EACH page/resource in [PAGES_LIST], create 4 permission records:
- {resource}.view -- "View the {Page Name} page"
- {resource}.create -- "Create new items on {Page Name}"
- {resource}.edit -- "Edit items on {Page Name}"
- {resource}.delete -- "Delete items on {Page Name}"

Plus system permissions:
- users.view, users.create, users.edit, users.delete -- "Manage users"
- roles.view, roles.create, roles.edit, roles.delete -- "Manage roles"
- settings.view, settings.edit -- "Manage app settings"
- api_keys.view, api_keys.create, api_keys.delete -- "Manage API keys"

Default role-permission mappings:
- Super Admin: ALL permissions
- Admin: All EXCEPT users.* and roles.* (cannot manage users or roles)
- Manager: *.view on all resources + *.create and *.edit on operational resources
  (forecasts, scenarios, alerts, etc.) but NOT on admin resources (users, roles, settings)
- User: *.view only on non-admin resources (dashboard, forecasts, scenarios, alerts, finops)

--- RUNTIME PERMISSION SYSTEM ---

Create a permission service/module that:

1. Loads permissions from the database into an in-memory cache on startup:
   - Cache structure: { role_id: Set[permission_strings] }
   - Permission string format: "resource.action" (e.g., "forecasts.view", "users.create")

2. Provides these functions:
   - has_permission(user, resource, action) -> bool
     Queries ALL effective roles from user_roles table. Returns true if ANY role
     grants the permission (union semantics). Uses cached role->permissions mapping.
   - get_user_permissions(user) -> list[str]
     Returns the UNION of all permission strings across all of the user's effective roles
   - get_user_effective_roles(user) -> list[Role]
     Returns all roles from the user_roles table for the given user
   - sync_user_roles(user, role_names) -> None
     Updates user_roles table to match the given list of role names. Adds new roles,
     removes roles no longer in the list. Sets primary_role_id to the highest-
     precedence role. Used by OIDC group mapping during auth callback.
   - invalidate_cache()
     Called when roles, role_permissions, or user_roles are modified via admin API

3. Provides a route-protection middleware/dependency:
   - require_permission(resource, action) -- returns 403 if the user lacks the permission
   - Example usage in FastAPI:
     @router.get("/api/forecasts")
     async def list_forecasts(
         user: Annotated[CurrentUser, Depends(require_permission("forecasts", "view"))],
     ):
   - Example usage in Express/NestJS:
     @UseGuards(PermissionGuard("forecasts", "view"))

--- ADMIN API ENDPOINTS ---

User Management (require "users.view" / "users.create" / "users.edit" / "users.delete"):

GET    /api/admin/users              -- List all users with their roles
POST   /api/admin/users              -- Add a new user (by email). Body: { email, name, role_id }
                                       The user must exist in the OIDC provider (your org's
                                       identity directory). Creates a user record with the
                                       given role, ready for their first SSO login.
GET    /api/admin/users/{id}         -- Get user details with role and permissions
PUT    /api/admin/users/{id}         -- Update user (change role, update name)
DELETE /api/admin/users/{id}         -- Deactivate user (soft delete -- set is_active=false,
                                       do NOT hard delete)

Role Management (require "roles.view" / "roles.create" / "roles.edit" / "roles.delete"):

GET    /api/admin/roles              -- List all roles with permission counts
POST   /api/admin/roles              -- Create a custom role (Super Admin only).
                                       Body: { name, description, permission_ids[] }
GET    /api/admin/roles/{id}         -- Get role with full permission list
PUT    /api/admin/roles/{id}         -- Update role permissions.
                                       Body: { name?, description?, permission_ids[] }
                                       System roles: can change permissions but NOT name
                                       or is_system flag.
DELETE /api/admin/roles/{id}         -- Delete a custom role (Super Admin only).
                                       System roles CANNOT be deleted (return 400).
                                       Reassign users on this role to "User" before deleting.

Permission Reference:

GET    /api/admin/permissions        -- List all available permissions (grouped by resource).
                                       Used by the role management UI to show the permission
                                       matrix. Returns:
                                       [{ resource: "forecasts", permissions: [
                                         { id, action: "view", description },
                                         { id, action: "create", description },
                                         ...
                                       ]}]

After any role or role_permissions change, call invalidate_cache().

--- ADMIN UI PAGES ---

1. User Management page (/admin/users):
   - DataTable listing all users: name, email, primary role, all roles, last login, status (active/inactive)
   - "Add User" button -> modal/dialog:
     - Email input (required)
     - Name input (required)
     - Role multi-select (all active roles -- users can have multiple roles)
     - The highest-precedence selected role becomes the primary role (for display)
     - Note: "This person must have an account in your OIDC provider to sign in"
   - Row actions: Edit Roles (multi-select), Deactivate/Reactivate
   - Cannot deactivate yourself (prevent lockout)
   - Cannot change Super Admin role unless you are Super Admin

2. Role Management page (/admin/roles):
   - DataTable listing all roles: name, description, user count, type (System/Custom)
   - "Create Role" button (visible only to Super Admin) -> dialog:
     - Name, description inputs
     - Permission matrix (see below)
   - Click any role -> Permission editor:
     - Grid layout: rows = resources (pages), columns = actions (view/create/edit/delete)
     - Checkbox at each intersection
     - "Select All" per row (grant all CRUD for a resource)
     - "Select All" per column (grant an action across all resources)
     - System roles show a badge, cannot be deleted
     - Save button applies changes immediately
   - Row actions: Edit, Delete (custom roles only, Super Admin only)

3. These pages are protected by the users.view / roles.view permissions respectively.
   Regular users and managers should NOT see these pages in the sidebar.

--- INTEGRATION WITH AUTH ---

Update the auth callback (/auth/callback) to:
1. After looking up the user in the database, load ALL effective roles from user_roles table
2. If OIDC group mapping is configured: resolve ALL matching groups to roles,
   call sync_user_roles() to update user_roles table. Skip unmapped groups
   (never use raw group GUIDs as role names).
3. Union permissions across ALL effective roles
4. Determine primary role (highest precedence) for display
5. Sign a new JWT containing { sub, email, name, role_id, role_name,
   roles: [{id, name}], permissions[] } and set it as the httpOnly cookie.
   role_id/role_name = primary role. roles = all effective. permissions = union.

Update get_current_user middleware to:
1. Validate the JWT from the cookie and read roles and permissions from the token
2. Return a CurrentUser object with: subject, email, name, role_name, roles[], permissions[]

Update the frontend sidebar/navigation to:
1. Fetch user permissions from /auth/me on login
2. Show/hide sidebar items based on "{resource}.view" permission
3. Show/hide action buttons (Create, Edit, Delete) based on corresponding permissions
4. Admin pages (Users, Roles) only visible if user has "users.view" / "roles.view"
```

**Required context:** stack, database, auth provider, pages/resources list
**Always runs:** Yes -- every app gets database-driven RBAC with user management

---

## Prompt #9b: Database-Backed Application Settings

```
Create the database-backed application settings system for [PROJECT_NAME].
This is a STANDARD component of every web app -- not optional.

Stack: [STACK]
Database: [DATABASE]

--- DATABASE SCHEMA ---

Create these 2 tables:

1. app_settings
   - id: UUID primary key
   - key: VARCHAR(255) unique, not null, indexed (matches .env variable name)
   - value: TEXT nullable (null = use .env fallback)
   - group_name: VARCHAR(100) not null, indexed
   - display_name: VARCHAR(255) not null (human-readable label)
   - description: TEXT nullable
   - value_type: VARCHAR(20) not null, default "string" (string | int | bool)
   - is_sensitive: BOOLEAN default false
   - requires_restart: BOOLEAN default false
   - updated_by: VARCHAR(255) nullable
   - created_at, updated_at: TIMESTAMP WITH TIMEZONE

2. app_setting_audit_logs
   - id: UUID primary key
   - setting_id: UUID FK -> app_settings, not null
   - old_value: TEXT nullable (masked for sensitive settings)
   - new_value: TEXT nullable (masked for sensitive settings)
   - changed_by: VARCHAR(255) not null
   - created_at: TIMESTAMP WITH TIMEZONE

Generate an Alembic migration (or Prisma migration) that creates both tables
and seeds all .env variables as settings rows.

--- SEED DATA ---

Seed ALL .env variables from the project's .env.example into app_settings with
appropriate metadata. Group them logically:

| Group | Example Keys | requires_restart | is_sensitive |
|-------|-------------|-----------------|-------------|
| Database | DATABASE_URL, DB_POOL_SIZE | true | DATABASE_URL=true |
| Authentication | OIDC_ISSUER_URL, OIDC_CLIENT_ID, OIDC_CLIENT_SECRET, JWT_SECRET | true | CLIENT_SECRET=true, JWT_SECRET=true |
| Security | ENFORCE_SECRETS, CORS_ORIGINS | true | false |
| URLs | FRONTEND_URL, BACKEND_URL | true | false |
| Application | APP_NAME, LOG_LEVEL | false | false |
| AI Provider | AI_PROVIDER, AI_MODEL_HEAVY, AI_MODEL_STANDARD, AI_MODEL_LIGHT | false | false |
| AI Safety | AI_RATE_LIMIT_*, AI_MAX_*, AI_PII_MASKING_ENABLED | false | false |
| AI Credentials | ANTHROPIC_API_KEY, OPENAI_API_KEY, AZURE_AI_FOUNDRY_API_KEY | false | true |

Rules:
- Settings that affect startup (DATABASE_URL, JWT_SECRET, OIDC_*) -> requires_restart=true
- Settings that can be hot-reloaded (AI models, rate limits, log level) -> requires_restart=false
- Credentials and secrets -> is_sensitive=true
- display_name = human-readable version of the key (e.g., "JWT Secret" for JWT_SECRET)
- description = what the setting does and valid values

The seed migration must be idempotent (INSERT ... ON CONFLICT DO NOTHING).

--- SETTINGS SERVICE ---

Create a settings service (backend/app/services/settings_service.py or equivalent):

1. In-memory cache with 60-second TTL
2. get_setting(db, key, default) -> cascading precedence:
   a. Check cache (if not expired)
   b. Query app_settings table
   c. Fall back to os.getenv(key)
   d. Fall back to code default
3. invalidate_cache(key?) -> clear one key or entire cache
4. mask_sensitive(value, is_sensitive) -> returns "********" for sensitive values

The app MUST work without any DB settings rows. .env is always the fallback.
This means a fresh deployment with an empty app_settings table still functions
correctly using .env values.

--- RBAC PERMISSIONS ---

Add to the RBAC seed data:
- app_settings.view -- "View application settings"
- app_settings.edit -- "Edit application settings"

Grant to:
- Super Admin: app_settings.view + app_settings.edit
- Admin: app_settings.view + app_settings.edit
- Manager: (none)
- User: (none)

--- API ENDPOINTS ---

All endpoints require authentication. Permission checks via require_permission().

GET    /api/admin/settings          -- List all settings grouped by group_name.
                                      Sensitive values masked as "********".
                                      Requires: app_settings.view

PUT    /api/admin/settings/{key}    -- Update a single setting.
                                      Creates an audit log entry.
                                      Invalidates cache for that key.
                                      Requires: app_settings.edit

PUT    /api/admin/settings          -- Bulk update multiple settings.
                                      Body: { settings: [{ key, value }] }
                                      Creates audit log entry per setting.
                                      Invalidates entire cache.
                                      Requires: app_settings.edit

GET    /api/admin/settings/{key}/reveal
                                    -- Return the actual (unmasked) value of a
                                      sensitive setting. Requires: app_settings.edit

GET    /api/admin/settings/audit-log
                                    -- List recent audit log entries (newest first).
                                      Sensitive values masked in old_value/new_value.
                                      Requires: app_settings.view

--- ADMIN UI PAGE ---

Create /admin/settings page with:

1. Tab/section grouping by group_name (e.g., Database, Authentication, Security, URLs, AI Provider)
   - Each group is a collapsible card/section
   - Settings within each group displayed as a form

2. Setting row layout:
   - Display name (bold) + description (muted text below)
   - Value input (text field, or toggle for bool, or number input for int)
   - For sensitive settings: value shows "********" with an eye icon button to reveal
     (clicking eye calls /reveal endpoint, requires app_settings.edit permission)
   - "Requires restart" badge (orange/yellow) on settings with requires_restart=true

3. Save per group:
   - Each group section has a "Save" button that bulk-updates all settings in the group
   - Success toast: "Settings saved" or "Settings saved. Restart required for some changes."

4. Audit log tab:
   - Separate tab at the top: "Settings" | "Audit Log"
   - DataTable showing: timestamp, setting key, old value, new value, changed by
   - Sensitive values show "********" in the audit log

5. Permission gating:
   - Page requires app_settings.view (hide from sidebar if user lacks this permission)
   - Edit controls disabled if user lacks app_settings.edit
   - Reveal button hidden if user lacks app_settings.edit
```

**Required context:** stack, database, list of all .env variables from the project
**Always runs:** Yes -- every web app gets database-backed settings management

---

## Prompt #9c: Activity Logs (In-Memory Observability)

```
Create the in-memory activity log system for [PROJECT_NAME].
This is a STANDARD component of every web app and API service -- not optional.

Stack: [STACK]
External integrations: [INTEGRATIONS_LIST]

The activity log captures ALL inbound API requests and ALL outbound HTTP calls
to external services in a circular buffer. It provides real-time observability
without external dependencies. All data is ephemeral -- lost on restart.

--- CORE: LOG STORE (framework-agnostic) ---

Create a LogStore class (NOT a database model -- pure in-memory):

Fields per event:
- id: string (auto-incrementing counter)
- timestamp: string (ISO 8601 UTC, auto-set on add)
- type: 'request' | 'outbound'

Request fields (type='request'):
- method, path, statusCode, durationMs
- userEmail, userRole (from JWT), ip, userAgent (truncated 200 chars)

Outbound fields (type='outbound'):
- service (e.g., 'jira', 'tempo'), url (sanitized), requestMethod
- responseStatus, responseDurationMs, error (truncated 500 chars)

LogStore methods:
- add(event) -- push to buffer, FIFO evict when > maxEvents
- query(filters) -- filter by type, service, method, path, status range,
  userEmail, since timestamp, free text search; paginate with limit/offset;
  return newest first
- stats() -- totalReceived, bufferSize, bufferMax, bufferUsagePct,
  eventsByType, eventsByService, eventsByStatus (bucketed: 2xx/4xx/5xx),
  recentErrorCount (last 5 minutes, status >= 400)
- clear() -- empty the buffer

Constructor: maxEvents parameter, defaults to parseInt(LOG_BUFFER_SIZE || '10000')

--- CORE: LOG SERVICE (injectable singleton) ---

Wraps LogStore. Exposes:
- logRequest(event) -- adds event with type='request'
- logOutbound(event) -- adds event with type='outbound'
- query(filters), stats(), clear() -- delegates to LogStore

The service MUST be globally available (injected into any module that needs it):
- NestJS: @Global() @Module() with LogService as provider + export
- FastAPI: singleton dependency via Depends()
- Express: module-level singleton export

--- INBOUND REQUEST MIDDLEWARE ---

Create middleware that logs all inbound API requests:

1. Record start time on request entry
2. On response 'finish' event, capture:
   - method, path (originalUrl), statusCode, durationMs
   - userEmail and userRole from the verified user on the request object. The auth code
     that verifies the JWT MUST put it there (FastAPI: get_current_user sets
     request.state.user; Express/NestJS: req.user), or every event's user is empty.
     Never put the token or cookie on the request. Test it through the real sign-in
     path, not an override of the auth dependency (build-standards L09)
   - ip: the visitor's address. Requests arrive through a proxy (the same-origin
     frontend or an ingress), so take it from X-Forwarded-For only when the request
     comes from a proxy named in TRUSTED_PROXIES, right-most untrusted address first
     (Express: trust proxy set to those addresses, never true), and have the frontend
     proxy append the address that connected to it (build-standards L11)
   - userAgent (truncated to 200 chars)
   - The server's own console log (uvicorn, gunicorn, morgan) prints the path without
     its query string: the sign-in callback carries the one-time code in it (L10)
3. Skip noise (do NOT log these paths):
   - /health, /health/*, /healthz
   - /_next/*, *.js, *.css, *.ico, *.png, *.svg, *.map
4. Call logService.logRequest() with captured data

Wire the middleware to run on ALL routes:
- NestJS: configure() in AppModule applying to all routes
- FastAPI: app.add_middleware()
- Express: app.use()

--- OUTBOUND HTTP INTERCEPTOR ---

Create an interceptor factory function: attachOutboundLogger(httpClient, serviceName, logService)

For Axios (Node.js):
1. Request interceptor: stamp config._logStartTime = Date.now()
2. Response interceptor (success): calculate duration, call logService.logOutbound()
3. Response interceptor (error): calculate duration, extract error message, call logService.logOutbound()
   A call that got no response (refused, timed out, name not found) is logged too: no status, and the
   error's type or code (error.code) as the error, never its message, which can hold the address

For httpx (Python):
1. Create a custom transport or event hook that captures timing and status
2. Same capture fields as Axios pattern
3. httpx has no hook for a call that got no response: wrap the client's send, log the error's type, re-raise

URL sanitization (MUST apply before logging):
- Parse the full URL (resolve relative URLs against baseURL)
- Allow-list, never a list of bad names: keep a query parameter's value only if its key is one known to
  be safe AND the value has the shape that key carries: digits for page, per_page, page_size, limit,
  offset; lower-case field names or asc/desc for sort, sort_by, order, order_by; a short word for format,
  lang, locale; a version number or a date for version, api-version. Replace every other value with '***'
  (access_token, client_secret, code, X-Amz-Signature and any name nobody listed)
- Write a key only if it reads as a name (name characters, under 20, at most two digits); anything else
  where a key should be, and a value with no key, is '***'
- Drop user:password@ and the fragment; replace a path segment with '***' when it holds an e-mail address,
  or is 20+ characters and neither a UUID nor plain lower-case words. Do the same to the path of every
  request the app logs or prints
- A call to something that cannot be an address is recorded as an invalid address, with none of it kept
- Return the sanitized URL string
- Apply the same masking to every address (any scheme, or relative with a query string) in what the server
  prints (an unhandled error's traceback, the HTTP client's own request log line), and keep the HTTP
  library's header-printing debug loggers at INFO (build-standards L04)

Error message extraction:
- Try: response.data.errorMessages[0], response.data.message, error.message
- Truncate to 500 characters

CRITICAL: Attach the outbound logger at EVERY point where an HTTP client instance is created:
- Service constructor (initial client creation)
- Connection update methods (when URL/credentials change)
- OAuth token refresh (when a new client is created with fresh tokens)
- Any method that creates a new axios/httpx instance

For each service client in the app ([INTEGRATIONS_LIST]):
- Read the service class to find ALL locations where axios.create() or httpx.AsyncClient()
  is called
- Attach outbound logger at each location with the correct service name

--- REST API ENDPOINTS ---

Create a controller/router at /admin/logs:

GET /api/admin/logs/events
  - Permission: admin.logs.read
  - Query params: type, service, method, path, statusMin, statusMax, userEmail,
    since, q (free text), limit (default 100, max 1000), offset (default 0)
  - Parse statusMin/statusMax as integers
  - Returns: { events: LogEvent[], total: number }

GET /api/admin/logs/stats
  - Permission: admin.logs.read
  - Returns: LogStats object (see design-blueprint-4.md Section 12b)

DELETE /api/admin/logs/events
  - Permission: admin.logs.delete
  - Clears the buffer
  - Log "Activity log buffer cleared by admin"
  - Returns: { success: true, message: 'Log buffer cleared' }

--- RBAC PERMISSIONS ---

Add to the RBAC seed data / permission migration:

Resource: admin.logs
Actions: read, delete

Grant to:
- Super Admin: admin.logs.read + admin.logs.delete (via wildcard)
- Admin: admin.logs.read only
- Manager: (none)
- User: (none)

--- ADMIN UI: ACTIVITY LOGS TAB ---

Add an "Activity Logs" tab to the Admin panel (between API Keys and Settings,
or as appropriate for the app's admin layout).

Tab contents:

1. Stats cards row (5 cards):
   - BUFFER: count + "X% of Y" + percentage
   - TOTAL RECEIVED: lifetime count
   - REQUESTS: count of type='request'
   - OUTBOUND: count of type='outbound'
   - RECENT ERRORS (5M): count of errors in last 5 minutes

2. Filter controls row:
   - Type dropdown: All Types / request / outbound
   - Service dropdown: All Services / [dynamic from stats]
   - Method dropdown: All Methods / GET / POST / PUT / DELETE / PATCH
   - Search input: "Search logs (path, URL, error, email)..."
   - Search button
   - Auto-refresh checkbox (when checked, polls every 5 seconds)
   - Clear Buffer button (red/outline, with confirm dialog)
     - Visible only if user has admin.logs.delete permission (Super Admin)

3. Results header:
   - "Showing X of Y events"
   - Status breakdown badges (e.g., "2xx: 150", "4xx: 10", "5xx: 2")

4. Event table:
   - TIME: formatted timestamp (locale time)
   - TYPE: badge -- "IN" (blue) for request, "OUT" (purple) for outbound
   - METHOD: HTTP method
   - PATH / URL: path for requests, full sanitized URL for outbound
   - STATUS: color-coded (green for 2xx, yellow for 3xx/4xx, red for 5xx, gray for 0)
   - DURATION: Xms
   - USER / SERVICE: userEmail for requests, service name for outbound
   - ERROR: error message if present

5. Service breakdown (optional sidebar or inline):
   - Show event counts per service from stats

6. Auto-refresh behavior:
   - When checkbox checked, call fetchLogs() every 5 seconds
   - Clear interval when unchecked or tab changes

--- ENVIRONMENT VARIABLES ---

Add to .env.example:
# Activity Log
# In-memory circular buffer size (events lost on restart)
LOG_BUFFER_SIZE=10000
# Future: Cribl Stream forwarding
# CRIBL_STREAM_URL=
# CRIBL_STREAM_TOKEN=

Add to docker-compose.yml app service environment:
LOG_BUFFER_SIZE: ${LOG_BUFFER_SIZE:-10000}
```

**Required context:** stack, list of external integrations (for outbound interceptor wiring)
**Always runs:** Yes -- every web app and API service gets activity logs

---

## Prompt #9d: Notification System

```
Add an in-app notification system to ${APP_NAME}. This provides a centralized
inbox for events that require user attention — escalations, assignments, status
changes, deadlines, and system alerts.

Reference: design-blueprint-4.md Section 12c and build-standards.md N01-N08.

--- DATABASE MODEL ---

Create a notifications table (no foreign keys to domain tables -- uses string IDs):

  id                String    PK, auto-generated (cuid/uuid)
  recipientType     String?   "INTERNAL" | "VENDOR" | custom
  recipientId       String?   User ID for targeted, null for broadcast
  notificationType  String    App-specific type (see TYPE CONFIGURATION below)
  title             String    Display title
  message           String?   Full message body
  relatedEntityType String?   Domain entity name for navigation
  relatedEntityId   String?   Entity ID for "Go to" link
  sentBy            String?   Agent/service name or "System"
  sentAt            DateTime?
  readAt            DateTime? null = unread
  status            String    default "PENDING" (PENDING/SENT/READ/FAILED)
  createdAt         DateTime  auto

--- NOTIFICATION QUERY HELPER ---

Create a shared module (lib/notifications or services/notification_service):

  buildNotificationWhere(userId, roleName):
    Internal roles → OR(
      recipientType='INTERNAL' AND recipientId IS NULL,    // broadcast
      recipientType='INTERNAL' AND recipientId=userId      // targeted
    )
    External roles → recipientType='VENDOR' AND recipientId=userId

  withUnreadFilter(where):
    Adds readAt IS NULL constraint

Both API routes import this helper for consistent scoping.

--- REST API ---

All endpoints require authentication (use same permission gate as dashboard).

GET /api/notifications
  Query: status=UNREAD (optional), limit=20 (max 50), offset=0
  Response: { notifications: [...], unreadCount: number, total: number }
  Uses buildNotificationWhere + optional withUnreadFilter
  Orders by createdAt DESC

PATCH /api/notifications
  Body: { ids: string[] } OR { markAllRead: true }
  Scoped to current user (same WHERE clause + id filter)
  Updates: readAt=now(), status='READ'
  Response: { updated: number }

GET /api/notifications/count
  Lightweight polling endpoint (single COUNT query)
  Response: { unreadCount: number }

--- NOTIFICATION BELL COMPONENT (Tier 1 / web-app only) ---

Create NotificationBell component for the header:

1. Bell button with dynamic unread badge
   - Badge hidden when count=0, shows "9+" when >9
   - 30s polling on /api/notifications/count

2. Dropdown panel (absolute right-0, z-50, w-96)
   - Header: "Notifications" + "Mark all read" link
   - Scrollable list: max-h-96 overflow-y-auto
   - Each item: color-coded left border, title (truncated), sentBy badge, time ago, unread dot
   - Empty state: muted bell icon + "No notifications"
   - Click-outside-to-close (useRef + mousedown listener)

3. Detail Dialog (existing Dialog/Modal component)
   - Type badge + sentBy agent name
   - Full message body
   - Timestamp
   - "Go to [entity]" button → router navigation
   - Opening the dialog marks the notification as read

Create NotificationItem presentational component:
   - Receives notification data + onClick handler
   - Renders color-coded border, icon, title, metadata

Replace the static bell button in the header with <NotificationBell />.

--- TYPE CONFIGURATION ---

Derive notification types from ${APP_NAME}'s domain events.

Minimum 3 types. Map each to: { borderColor, bgColor, textColor, icon, label }.

Color convention:
  - Red (destructive/urgent): escalations, critical alerts, SLA breaches
  - Orange (warning/action): assignments, remediation required, approvals needed
  - Blue (informational): status changes, document requests, system updates
  - Yellow (caution): approaching deadlines, expiring items
  - Purple (request): external requests, review requests
  - Gray: default/fallback for unknown types

Each type uses a distinct Lucide icon (AlertTriangle, Shield, FileText, Clock, etc.).

--- ENTITY-TO-ROUTE MAPPING ---

Create getEntityRoute(entityType, entityId) function mapping relatedEntityType
to the app's page routes:

  ${ENTITY_TYPE_1} → /${ROUTE_1}/{entityId}
  ${ENTITY_TYPE_2} → /${ROUTE_2}
  ...
  default → /dashboard (or home page)

Also create entityLabel(entityType) for the "Go to" button text.

Build from the app's actual page structure.

--- SEED DATA ---

Add 5+ sample notifications to the seed script:

1. Capture user IDs when creating seed users (store in userMap)
2. Capture domain entity IDs when creating seed data (store in entityMap)
3. Create notifications AFTER users and entities exist
4. Requirements:
   - At least 2 broadcast (recipientId=null) -- visible to all internal users
   - At least 2 targeted (recipientId=specific user) -- visible only to that user
   - At least 1 already-read (status=READ, readAt set)
   - Spread across multiple notification types
   - Timestamps: 1d, 2d, 3d, 5d, 10d ago
   - Reference real seeded entity IDs in relatedEntityId
5. Expected counts per role should differ (validates scoping works)

--- NOTIFICATION CREATION POINTS ---

Add notification creation calls to existing service/agent logic.

Scan ${APP_NAME}'s services and agents for events that should trigger notifications:
- Entity created/assigned → notify assignee
- Status changed to urgent → broadcast escalation
- Deadline approaching → notify owner
- External request sent → notify requestor
- Error/failure detected → notify admin

Pattern: prisma.notification.create({ data: { ... } }) or ORM equivalent
inside the existing service method, AFTER the primary action succeeds.

Server-side only -- no public POST /api/notifications endpoint.
```

**Required context:** stack, domain entities, page routes, service/agent list, seed user data
**Always runs:** Yes -- every web app and API service gets notifications (like Activity Logs)

---

## Prompt #9e: File Upload & Document Processing

```
Add file upload and document processing to ${APP_NAME}. This provides a reusable
drag-drop-browse upload component, in-memory file processing, multi-format text
extraction, and persistent Docker volume storage.

Reference: design-blueprint-4.md Section 12d and build-standards.md F01-F08.

--- UPLOAD COMPONENT (Tier 1 / web-app only) ---

Create a reusable FileUploadZone component (components/file-upload-zone.tsx):

1. Drop zone with visual states:
   - idle: dashed border, upload icon, "Drag & drop, click to browse" text
   - dragover: blue highlight border, "Drop file here" text
   - selected: file name + size + type icon + remove button
   - uploading: progress bar or spinner
   - error: red border + error message

2. Drag events:
   - onDragOver: preventDefault + set dragover state
   - onDragEnter: preventDefault (for nested elements)
   - onDragLeave: remove dragover state
   - onDrop: preventDefault + extract files[0] + validate + call onFile callback

3. Click-to-browse:
   - Hidden <input type="file" accept={accept} /> triggered by zone click
   - accept prop controls allowed file types (e.g., ".pdf,.docx,.xlsx,.png,.jpg")

4. Props interface:
   - accept: string (MIME types / extensions)
   - maxSize: number (bytes, default from MAX_FILE_SIZE env)
   - onFile: (file: File) => void
   - disabled: boolean
   - className: string (composable styling)

5. Client-side validation (before upload):
   - File size against maxSize
   - File type against accept list
   - Show user-friendly error ("This file is too large" not "413")

No external upload libraries -- use native HTML5 drag events and FormData.

--- UPLOAD API ROUTE ---

Create POST /api/${UPLOAD_RESOURCE}/upload (or /api/onboarding/extract, etc.):

1. Accept multipart/form-data with a single "file" field
2. Validate file size BEFORE reading full buffer:
   - Check file.size against MAX_FILE_SIZE env var (default 50MB)
   - Return 400 if no file, 413 if oversized
3. Read file into Buffer (Node.js) or bytes (Python) IN MEMORY
   - const arrayBuffer = await file.arrayBuffer()
   - const buffer = Buffer.from(arrayBuffer)
4. Call extractContent(buffer, file.name, file.type)
5. Process extracted content (AI extraction, parsing, etc.)
6. Return structured response with extracted data
7. RBAC: requirePermission('${RESOURCE}', 'edit')

CRITICAL: Never write to temp files. Process entirely in memory.

--- TEXT EXTRACTION UTILITY ---

Create lib/documents/extract-text.ts (or equivalent):

Exports: extractContent(buffer, filename, mimeType) → { text, isImage, imageBase64?, imageMime? }
Exports: getFileType(filename, mimeType) → 'pdf' | 'docx' | 'xlsx' | 'image' | 'text'

Format handlers:

1. PDF -- ⚠️ MANDATORY: use pdf-parse/lib/pdf-parse DIRECTLY
   ```typescript
   // CRITICAL: Import the lib directly, NOT the package root
   // pdf-parse/index.js has debug code that does Fs.readFileSync('./test/data/...')
   // which fails in Next.js standalone/Docker production builds
   const pdfParseLib = require('pdf-parse/lib/pdf-parse')

   async function extractPdfText(buffer: Buffer): Promise<string> {
     const data = await pdfParseLib(buffer)
     return data.text
   }
   ```
   NEVER use: import pdfParse from 'pdf-parse'
   NEVER use: const pdf = await import('pdf-parse')
   These trigger the debug wrapper that crashes in production Docker.

2. DOCX -- JSZip (already a common dep)
   - Load buffer with JSZip.loadAsync(buffer)
   - Read 'word/document.xml'
   - Strip XML tags, normalize whitespace

3. XLSX -- ExcelJS (Node.js) or openpyxl (Python)
   - Iterate sheets and rows
   - Join cell values as CSV-like text per sheet

4. Images -- Return as base64 for AI vision processing
   - Detect MIME type from extension
   - Return { text: '', isImage: true, imageBase64, imageMime }

5. Plain text -- UTF-8 decode
   - Buffer.toString('utf-8')

Each handler wrapped in try/catch with descriptive error messages.
File type detection uses BOTH extension and MIME type for reliability.

--- DOCKER VOLUME ---

1. Add named volume to docker-compose.yml:
   ```yaml
   services:
     app:
       volumes:
         - ${APP_NAME_LOWER}-documents:/app/data
       environment:
         - DOCUMENTS_PATH=/app/data/documents
         - UPLOAD_CACHE_PATH=/app/data/uploads

   volumes:
     ${APP_NAME_LOWER}-documents:
   ```

2. Add to Dockerfile (BEFORE USER directive):
   ```dockerfile
   RUN mkdir -p /app/data/documents /app/data/uploads && \
       chown -R nextjs:nodejs /app/data
   ```

3. Add to .env.example:
   ```
   DOCUMENTS_PATH=/app/data/documents
   UPLOAD_CACHE_PATH=/app/data/uploads
   MAX_FILE_SIZE=52428800
   ```

--- UPLOAD WIZARD (if app has Documents page) ---

Create an upload wizard component that chains:
1. FileUploadZone → file selection
2. Processing state → "Extracting content..."
3. Review state → show extracted data with edit capability
4. Confirm → save to database + optionally store file to DOCUMENTS_PATH

Wire into the Documents page (or relevant entity page) with a trigger button.

--- RBAC ---

Upload endpoints use requirePermission for the relevant resource.
File size validation is server-side (never trust client Content-Length).
File type validation is server-side (check extension, not just Content-Type).
```

**Required context:** stack, document-related pages, entity types that accept files
**Runs when:** App has a Documents page, file attachments, or any upload feature. Also runs when AI agents process uploaded files (AURA pattern). Skip if the app has no file handling at all.
