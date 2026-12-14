# Prompt Templates Reference

These are the 14 Claude Code prompts that /make-it generates BEHIND THE SCENES based on the user's answers. The user never sees or writes these prompts -- the skill fills in all [BRACKETS] automatically from the conversation context.

The skill executes these in order, skipping any that don't apply.

---

**The prompt templates reference is split into four files, read as one.** A reference to `prompt-templates.md` means all of them.

| File | Holds |
|------|-------|
| `prompt-templates.md` (this file) | Prompts #1 to #9 |
| `prompt-templates-2.md` | Prompts #9b to #9e, then Prompt #10 from its start through #10-provider |
| `prompt-templates-3.md` | Prompts #10a to #10f (#10a, #10b, #10-upgrade, #10c, #10d, #10e and #10f) |
| `prompt-templates-4.md` | Prompt #10g, then Prompts #11 to #14 |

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
