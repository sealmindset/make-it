# Design Pattern Blueprint Reference

This is the internal reference extracted from the AI Vibe Coded Design Pattern Guide.
The /make-it skill uses this to determine WHAT questions to ask and HOW to map answers to implementation decisions. This file is NEVER shown to the user directly.

**Guardrail tiers:** See `guardrails.md` for the tiered guardrail system. Tier 0 (universal) applies to every project. The design patterns below are primarily Tier 1 (web-app). During the Design phase, classify the project type first, then apply only the relevant patterns.

---

**The design blueprint is split into five files, read as one.** A reference to `design-blueprint.md` means all of them.

| File | Holds |
|------|-------|
| `design-blueprint.md` (this file) | the Decision Framework and sections 1 to 9 |
| `design-blueprint-2.md` | sections 10 to 11c-2 (10, 10a, 11, 11b, and section 11c from its start to 11c-2) |
| `design-blueprint-3.md` | sections 11c-3 to 12 (the rest of section 11c, then section 12) |
| `design-blueprint-4.md` | sections 12b to 13 |
| `design-blueprint-5.md` | sections 14 and 15 and the Quick-Start Checklist |

Each file stays small enough for a skill to load whole (`scripts/test-references-load.sh`): a file
over the limit is skipped or cut short without an error.

## Decision Framework

For each design pattern area below, the skill must gather enough information from the user's natural language answers to make the right architectural choice. The user does NOT need to understand these patterns -- the skill infers them.

### Step 0: Classify Project Type

Before applying any design patterns, classify the project:

| Type | Tiers | Signals |
|------|-------|---------|
| `web-app` | 0, 1 | Frontend + backend, browser-based, login, dashboards, CRUD |
| `extension` | 0, 2 | IDE plugin, browser extension, editor tooling |
| `cli` | 0, 3 | Command-line tool, terminal-based, no GUI |
| `library` | 0, 4 | Importable package, no standalone runtime |
| `api-service` | 0, 5 | Backend only, no frontend, serves other systems |

Record `project_type` and `active_tiers` in app-context.json. Only apply design patterns from active tiers. Document skipped patterns in `skipped_guardrails`.

**Sections 1-13 below are primarily Tier 1 (web-app) patterns.** For non-web projects, reference the appropriate tier in `guardrails-2.md` instead.

---

## 1. Authentication (OIDC)

**What we need to know from the user:**
- Will people need to log in?
- Is this for people inside your company or outside (public)?
- Do you already have a login system (Azure AD, Okta, Auth0, Keycloak, Google, GitHub)?

**Decision rules:**
- If login required + enterprise/internal -> Ask which identity provider (Azure AD/Entra ID, Okta, Keycloak, or other OIDC-compliant provider)
- If login required + public users -> Support multiple providers (Google, GitHub, Auth0, etc.)
- If no login needed -> Skip auth entirely (rare for business apps)

**Stack mapping:**
| Stack | Library |
|-------|---------|
| Next.js (full-stack) | NextAuth.js |
| NestJS / Express | openid-client v5 |
| FastAPI / Python | authlib |
| .NET | IdentityModel.AspNetCore.OAuth2Introspection (for OIDC) or provider-specific SDKs |

**Implementation generates:** Four endpoints: /auth/login, /auth/callback, /auth/me, /auth/logout (POST)
**Key principle:** The identity provider handles AUTHENTICATION. The app handles AUTHORIZATION. Never mix them.

**OIDC flow (reference implementation):**
```
Browser                    App Backend                mock-oidc / Real OIDC Provider
  |                            |                                |
  |-- GET /auth/login -------->|                                |
  |                            |-- Discover OIDC endpoints ---->|
  |                            |<-- authorization_endpoint -----|
  |<-- 302 Redirect -----------|                                |
  |-- GET /authorize ------------------------------------------>|
  |                            |                                |-- User picks identity
  |<-- 302 Redirect (code) -----------------------------------------|
  |-- GET /auth/callback?code= |                                |
  |                            |-- POST /token (exchange code)->|
  |                            |<-- { id_token, access_token } -|
  |                            |-- GET /userinfo (optional) --->|
  |                            |<-- { sub, email, name } -------|
  |                            |                                |
  |                            |-- Lookup user in DATABASE ----->|
  |                            |   (by oidc_subject)            |
  |                            |-- Read ALL roles from          |
  |                            |   user_roles table             |
  |                            |   (NOT from OIDC claims)       |
  |                            |-- Union permissions from ALL   |
  |                            |   effective roles              |
  |                            |                                |
  |                            |-- Sign JWT { sub, email, name, |
  |                            |     role_id, role_name,        |
  |                            |     roles: [{id,name}],        |
  |                            |     permissions[] }            |
  |                            |-- Set httpOnly cookie "token"  |
  |<-- 302 Redirect to /dashboard --|                           |
  |                            |                                |
  |-- GET /auth/me ----------->|                                |
  |                            |-- Validate JWT from cookie     |
  |<-- { sub, email, name,    -|                                |
  |      role_id, role_name,   |                                |
  |      roles: [{id,name}],   |                                |
  |      permissions[] }       |                                |
  |                            |                                |
  |-- POST /auth/logout ------>|                                |
  |                            |-- Clear cookie (maxAge=0)      |
  |<-- { message: "logged out" } --|                            |
```

**Critical auth rules:**
- Auth callback redirects use EXTERNAL frontend URL (NEXTAUTH_URL / FRONTEND_URL env var),
  NOT request.url. Inside Docker, request.url resolves to the internal container address.
- Cookie Secure flag derived from frontend URL protocol, NOT NODE_ENV.
  `secure = FRONTEND_URL.startsWith("https")`
- Logout is POST (not GET -- browsers prefetch GET, causing unintended logouts)
- JWT is STATELESS -- no server-side session store (no Redis, no DB sessions)
- /auth/me returns FLAT object: { sub, email, name, role_id, role_name, roles: [{id, name}], permissions[] }
  -- no .user wrapper, no nested Role object
  -- role_id/role_name = primary role (highest precedence, for display)
  -- roles = ALL effective roles from user_roles table
  -- permissions = UNION of permissions across ALL effective roles
- OIDC state parameter MANDATORY (RFC 6749 Section 10.12): /auth/login generates a random
  state value (`crypto.randomBytes(16).toString('hex')`), stores it in an httpOnly cookie
  (`oidc_state`), and passes it to the authorization URL. /auth/callback validates the
  returned state matches the cookie value. Reject with `error=state_mismatch` if they
  differ. This prevents CSRF attacks on the login flow.
- Next.js 16+ strips Set-Cookie headers from redirect (307) responses -- ALL approaches
  fail (NextResponse.redirect().cookies.set(), cookies() from next/headers, raw headers).
  Workaround: return an HTML page (status 200) with Set-Cookie header +
  `<meta http-equiv="refresh" content="0;url=...">` + `window.location.href` JavaScript
  redirect instead of a 307. This is the ONLY reliable way to set cookies during the
  OIDC login redirect in Next.js 16+. Apply this pattern to /auth/login.

**Frontend proxy pattern (prevents cross-origin cookie blocking):**
- Next.js rewrites in next.config.ts proxy /api/* to the backend
- Frontend BASE_URL="/api" (relative, same-origin)
- OIDC redirect_uri goes through frontend: {FRONTEND_URL}/api/auth/callback
- Login endpoint returns 302 redirect (not JSON)
- BACKEND_INTERNAL_URL env var set at Docker build time for standalone output

---

## 2. Authorization (Database-Driven RBAC with User Management)

**What we need to know from the user:**
- What types of users will use this app? (e.g., admins, managers, regular users)
- What can each type of user do? What should they NOT be able to do?
- Are there any sensitive actions only certain people should perform?
- Do you need to control what different people can do within the app? (e.g., some
  can view data but only certain people can change it)

**Decision rules:**
- ALWAYS implement database-driven RBAC with admin UI (this is standard for every app)
- **ALWAYS use multi-role model** -- users can have multiple effective roles (e.g., Admin + Treasury)
- Single-role apps (just authenticated vs. not) -> still use RBAC with multi-role tables, just with fewer roles assigned
- Default system roles: Super Admin, Admin, Manager, User (4 predefined, cannot be deleted)
- Super Admin can create custom roles with any permission combination
- Permission granularity defaults to page-level CRUD (view, create, edit, delete per resource)
- Permissions, roles, and role-permission mappings live in the DATABASE (not code config)
- Admins can modify role permissions via the UI without code deploys
- Authorization checks UNION permissions across all effective roles (if ANY role grants it, user has it)

**Database schema (5 tables):**
1. `roles` -- id, name, description, is_system (true for predefined roles), is_active, created_by, timestamps
2. `permissions` -- id, resource (page/feature name), action (view, create, edit, delete), description
3. `role_permissions` -- role_id, permission_id (many-to-many junction table)
4. `user_roles` -- user_id, role_id (many-to-many junction table for ALL effective roles per user). This is the source of truth for authorization.
5. `users` table gets a `primary_role_id` foreign key to `roles` (highest-precedence role, for display only). Authorization MUST use `user_roles`, not `primary_role_id`.

**Why multi-role is mandatory:**
Enterprise identity providers (Azure AD, Okta) assign users to multiple groups. A user might be in both "Admin" and "Treasury" groups, needing entitlements from both. A single role_id FK forces picking one, silently dropping the other's permissions. This causes 403 errors and missing page access that are extremely hard to debug. The multi-role model prevents this by design.

**User provisioning:**
- Admin adds users to the app by email or OIDC lookup (person must exist in the identity provider)
- Admin assigns one or more roles to the new user (stored in `user_roles` table)
- The highest-precedence role is stored as `primary_role_id` on the users table (for display)
- User logs in via SSO and ALL their effective roles + unioned permissions are loaded from the database
- When OIDC group mapping is configured, the auth callback resolves ALL matching groups to roles and syncs `user_roles` automatically
- Users who don't exist in the identity provider need an IT ticket first -- the app does NOT support
  separate login methods or email-based invites

**Admin UI pages (generated for every app):**
- **User Management** -- List users, add new user (by email), assign/change role, deactivate
- **Role Management** -- List roles, create custom roles (Super Admin only), edit role permissions
- **Permission matrix** -- Visual grid of roles × permissions with toggle controls

**API endpoints (generated for every app):**
- GET/POST /admin/users -- list and add users
- GET/PUT/DELETE /admin/users/{id} -- get, update role, deactivate
- GET/POST /admin/roles -- list and create roles (create = Super Admin only)
- GET/PUT/DELETE /admin/roles/{id} -- get, update permissions, delete (custom roles only)
- GET /admin/permissions -- list all available permissions

**Runtime permission checking:**
- `has_permission(user, resource, action)` queries ALL effective roles from `user_roles` (with in-memory cache). Returns true if ANY role grants the permission (union semantics).
- Cache invalidated when roles, role-permissions, or user_roles are modified via admin API
- Middleware/dependency: `require_permission(resource, action)` for route protection
- Anti-pattern to avoid: `if (user.role === 'admin')` -- always use `has_permission()`
- Anti-pattern to avoid: checking only `primary_role_id` for authorization -- always use `user_roles`

**Seed data:**
- 4 system roles with default permission mappings
- Permissions auto-generated from app pages (one set of view/create/edit/delete per page)
- Super Admin gets all permissions
- Admin gets all except user/role management
- Manager gets view + limited create/edit
- User gets view-only

**Implementation generates:** Database tables (including user_roles junction), migration, seed data, admin API (with multi-role assignment), admin UI,
runtime permission loader with multi-role union caching, middleware for route protection

---

## 2b. Database-Backed Application Settings

**Applied by default for all web-app projects (no user questions needed).** Every web app includes a database-backed settings management system that allows admins to configure application behavior without code changes or redeployment.

**Cascading precedence:** DB value > .env value > code default. The app always works without any DB settings rows -- .env is the fallback.

**Database schema (2 tables):**

1. `app_settings`
   - id: UUID primary key
   - key: VARCHAR(255) unique, not null, indexed (matches .env var name, e.g., `OIDC_ISSUER_URL`)
   - value: TEXT nullable (null = use .env fallback)
   - group_name: VARCHAR(100) not null, indexed (e.g., "Database", "Authentication", "Security", "URLs", "AI Provider")
   - display_name: VARCHAR(255) not null (human-readable, e.g., "OIDC Issuer URL")
   - description: TEXT nullable (explains what the setting does)
   - value_type: VARCHAR(20) not null, default "string" (one of: string, int, bool)
   - is_sensitive: BOOLEAN default false (JWT secrets, API keys, passwords)
   - requires_restart: BOOLEAN default false (DATABASE_URL, JWT_SECRET, OIDC_* = true; AI models, RAG params = false)
   - updated_by: VARCHAR(255) nullable (email of last editor)
   - created_at, updated_at: TIMESTAMP WITH TIMEZONE

2. `app_setting_audit_logs`
   - id: UUID primary key
   - setting_id: UUID FK -> app_settings, not null
   - old_value: TEXT nullable (masked as "********" for sensitive settings)
   - new_value: TEXT nullable (masked as "********" for sensitive settings)
   - changed_by: VARCHAR(255) not null
   - created_at: TIMESTAMP WITH TIMEZONE

**Settings service (in-memory cache, 60s TTL):**
- `get_setting(db, key, default)` -- cascading lookup: cache -> DB -> .env -> code default
- `invalidate_cache(key?)` -- clear one key or entire cache
- `mask_sensitive(value, is_sensitive)` -- returns "********" for sensitive values
- Cache automatically expires after 60 seconds (no explicit invalidation needed for hot-reloaded settings)

**RBAC permissions:**
- `app_settings.view` -- granted to Super Admin and Admin only
- `app_settings.edit` -- granted to Super Admin and Admin only
- Reveal endpoint (actual value of sensitive settings) requires `app_settings.edit`

**API endpoints:**
- GET /api/admin/settings -- list all settings (sensitive values masked)
- PUT /api/admin/settings/{key} -- update a single setting + audit log
- PUT /api/admin/settings -- bulk update multiple settings + audit log
- GET /api/admin/settings/{key}/reveal -- reveal actual value of sensitive setting (requires edit permission)
- GET /api/admin/settings/audit-log -- list recent audit log entries

**Admin UI page (/admin/settings):**
- Tab/section grouping by group_name (e.g., Database, Authentication, Security, URLs, AI Provider)
- Sensitive values masked by default with an eye icon to reveal (requires app_settings.edit)
- Inline editing with save per group (bulk save support)
- "Requires restart" badge on settings that need a server restart to take effect
- Audit log tab showing who changed what, when, with old/new values (sensitive values masked)

**Seed migration:**
- All .env variables seeded into app_settings with appropriate metadata
- Settings that affect startup (DATABASE_URL, JWT_SECRET, OIDC_*) marked requires_restart=true
- Settings that can be hot-reloaded (AI_MODEL_*, AI_RATE_LIMIT_*) marked requires_restart=false
- Sensitive settings (JWT_SECRET, API keys, passwords) marked is_sensitive=true
- Grouped logically: Database, Authentication, Security, URLs, Application, AI Provider (if applicable)

**Design rules:**
- .env is always the fallback -- the app works without any DB settings rows
- Sensitive values masked in API responses and audit logs ("********")
- The reveal endpoint requires edit permission
- No application code reads .env directly -- all reads go through the settings service
- Cache TTL of 60s means hot-reloaded settings take effect within 1 minute

**Implementation generates:** Settings model, audit log model, migration, service with cache, API router, admin UI page, seed data, RBAC permissions

---

## 3. Technology Stack

**What we need to know from the user:**
- What kind of app? (internal business tool, AI/ML app, data pipeline, API service)
- Web app, mobile app, or both?
- Any special features? (real-time chat, file uploads, AI, dashboards)
- How many users expected?
- Any compliance needs? (HIPAA, SOC2)

**Decision tree:**
```
Internal business tool (CRUD + dashboards)
  -> Next.js + Tailwind + PostgreSQL
  -> Backend: Next.js API routes (simplest) or separate NestJS/FastAPI

AI/ML application
  -> Next.js frontend + FastAPI backend (Python)
  -> Why: Python ecosystem for AI (LangChain, OpenAI SDK, pandas)

Data pipeline / automation
  -> FastAPI or Azure Functions (Python)
  -> Frontend only if needed

High-traffic API service
  -> NestJS or FastAPI
  -> Consider Azure Container Apps for scaling
```

**Stack options:**
| Layer | Option A (Node.js) | Option B (Python) |
|-------|-------------------|------------------|
| Frontend | Next.js + Tailwind | Next.js + Tailwind |
| Backend | NestJS | FastAPI |
| Database | PostgreSQL | PostgreSQL |
| ORM/Driver | Prisma or pg | SQLAlchemy or asyncpg |
| Auth | openid-client | authlib |
| Validation | Zod | Pydantic |
| Auth tokens | Stateless JWT (jsonwebtoken) | Stateless JWT (PyJWT) |

---

## 4. Multi-Tenancy

**What we need to know from the user:**
- Is this for one company/team, or will multiple organizations use it?
- Does each organization need their own separate data?
- Is this a product you'll sell to other companies (B2B SaaS)?

**Decision rules:**
- Single org / internal tool -> Skip multi-tenancy
- Multiple orgs sharing deployment -> Shared-schema with tenant_id + RLS
- B2B SaaS product -> Required, use tenant_id on every table

**Implementation generates:** tenant_id UUID column, PostgreSQL RLS policies

---

## 5. Security Essentials

**Always implemented (Tier 1 - Day One):**
- Input validation (Pydantic for Python, Zod for Node.js)
- Parameterized queries (never string concatenation for SQL)
- HTTPS in production

**Before production (Tier 2):**
- Security headers (X-Frame-Options, CSP, HSTS, X-Content-Type-Options)
- Audit logging (login/logout, user management, settings changes, API key ops)
- Secrets in cloud provider's secrets manager (Azure Key Vault, AWS Secrets Manager, GCP Secret Manager) -- not .env files

**Production hardening (Tier 3):**
- Rate limiting on API endpoints
- CORS policy configuration
- AI prompt injection protection (if using LLMs)
- Zero Trust networking

---

## 6. Infrastructure as Code

**What we need to know from the user:**
- Where will this be hosted? (Azure, AWS, GCP, or local only)
- Is this a prototype/first version, or production from day one?

**Decision rules:**
- Always generate Terraform as part of the build -- it's a handoff artifact for DevOps
- The user never runs Terraform. DevOps owns provisioning and deployment.
- First deploy / prototype -> Terraform still generated (DevOps applies it)
- Cloud provider determines Terraform provider:
  - Azure -> Terraform with azurerm provider
  - AWS -> Terraform with aws provider
  - GCP -> Terraform with google provider
  - None / Local only -> Skip IaC generation
- All environments in a single cloud account/subscription, separated by cloud-specific naming conventions

**Environment model:**
| Environment | Resource Namespace | Applied By |
|-------------|-------------------|------------|
| Dev | `{app-name}-dev` (resource group / account / project) | CI/CD automation / DevOps team |
| Staging | `{app-name}-staging` | DevOps team |
| Prod | `{app-name}-prod` | DevOps team (with approval gate) |

**State backend:** Configured for the chosen cloud provider (Azure Storage Account, S3 bucket, GCS bucket) -- managed by DevOps

**Implementation generates:** infrastructure/ directory with main.tf, variables.tf, outputs.tf, versions.tf, backend.tf, environments/

**DevOps handoff:** Terraform is included in the /ship-it PR. CI/CD automation validates it (`terraform validate`, `terraform plan`), posts the plan as a PR comment, and the DevOps team reviews before applying. See ship-it-guide.md for the full lifecycle.

### Secret Management (Infrastructure Layer)

Secrets live in the **infrastructure layer, not the application layer**. The app never calls a secrets SDK directly -- the platform injects secrets as environment variables transparently.

**The pattern:**

```
Terraform stores secret --> Cloud Secrets Manager
Container starts --> Managed Identity fetches from Secrets Manager --> Injects as env var
App reads process.env.MY_SECRET --> Gets the real secret value
```

**How it works per cloud provider:**

| Layer | Azure | AWS | GCP |
|-------|-------|-----|-----|
| Secret store | Key Vault | Secrets Manager | Secret Manager |
| Identity | User-Assigned Managed Identity | IAM Task Role | Workload Identity |
| Role grant | "Key Vault Secrets User" on the vault | `secretsmanager:GetSecretValue` policy | `secretmanager.secretAccessor` role |
| Injection | Container App secret_kv_vars | ECS secrets valueFrom | Cloud Run secret env vars |

**Azure example (Terraform):**

1. **Key Vault with secrets** -- Terraform creates the vault and populates secrets:
   ```hcl
   resource "azurerm_key_vault_secret" "jira_api_token" {
     name         = "jira-api-token"
     value        = var.jira_api_token
     key_vault_id = azurerm_key_vault.main.id
   }
   ```

2. **Managed Identity with role assignment** -- Identity granted read access to the vault:
   ```hcl
   resource "azurerm_user_assigned_identity" "ca" {
     name                = "${var.app_name}-identity"
     resource_group_name = azurerm_resource_group.main.name
     location            = azurerm_resource_group.main.location
   }

   resource "azurerm_role_assignment" "kv_secrets_user" {
     scope                = azurerm_key_vault.main.id
     role_definition_name = "Key Vault Secrets User"
     principal_id         = azurerm_user_assigned_identity.ca.principal_id
   }
   ```

3. **Container App pulls secrets at runtime** -- Platform injects as env vars:
   ```hcl
   secret_kv_vars = {
     "JIRA_API_TOKEN" = {
       key_vault_secret_id = azurerm_key_vault_secret.jira_api_token.id
       identity            = azurerm_user_assigned_identity.ca.id
     }
   }
   ```

4. **App code reads env vars** -- No SDK, no Key Vault client, no secret fetching logic:
   ```typescript
   const token = process.env.JIRA_API_TOKEN;  // Injected by platform
   ```

**Key principles:**
- App code NEVER imports a secrets SDK (no `@azure/keyvault-secrets`, no `aws-sdk/secrets-manager`)
- Terraform creates secrets with placeholder values; DevOps populates real values
- Managed identity eliminates credential rotation for service-to-vault auth
- Local development uses `.env` files (mock values); production uses the secrets manager
- The same `process.env.MY_SECRET` code works in both environments -- zero code branching

**Decision rules:**
- Every secret referenced in `.env.example` gets a corresponding Terraform secret resource
- Every Terraform secret gets wired to the container runtime via managed identity injection
- If the app needs a new secret, add it to `.env.example` AND `infrastructure/key_vault.tf` (or equivalent)

---

## 7. Containerization

**What we need to know from the user:**
- (Inferred from stack choice -- user doesn't need to answer this directly)

**Decision tree:**
```
Single runtime (just Node.js OR just Python)?
  Yes -> Cloud provider's app service (no container needed)
         Azure: App Service
         AWS: Elastic Beanstalk or App Runner
         GCP: App Engine
  No (e.g., Python backend + Node.js frontend)
    -> Docker Compose for local dev
    -> Cloud provider's container service for production
       Azure: Container Apps
       AWS: ECS/Fargate or App Runner
       GCP: Cloud Run
```

**Always generate:** Docker Compose for local development (even if deploying without containers)
**Dockerfile pattern:** Multi-stage builds, non-root user, Alpine base images, copy package files first
**`.dockerignore` mandatory:** Generated alongside every Dockerfile. Excludes `.env*` (except `.env.example`), `.git/`, `__pycache__/`, `node_modules/`, test dirs, IDE config. Prevents secrets from being baked into images via `COPY . .`.
**`load_dotenv` safety:** All `load_dotenv()` calls for local override files (`.env.azure`, `.env.local`) MUST use `override=False`. This ensures Kubernetes/Docker Compose environment variables always take precedence over local dev files. `override=True` is banned -- it causes production to silently use stale dev endpoints and embedded credentials.

---

## 8. M.A.C.H. Architecture

**Applied by default for all apps (no user questions needed):**
- **A (API-first):** Define API contract before building UI. Frontend calls backend API -- no business logic in React.
- **C (Cloud-native):** Use managed services (PostgreSQL Flexible Server, Redis Cache)
- **H (Headless):** Backend returns JSON, not HTML
- **M (Microservices):** Start as monolith with clear module boundaries. Extract later only when needed.

---

## 9. AI Provider Architecture

**What we need to know from the user:**
- (Inferred from features -- does the app use AI/LLM features?)
- Which AI provider does your organization use? (Azure AI Foundry, direct Anthropic, OpenAI, or local?)
- Do different features need different AI models? (complex reasoning vs simple classification)

**Decision rules -- provider selection:**
```
AI features mentioned?
  No  -> Skip AI provider entirely
  Yes -> Determine primary provider:

  *** PRINCIPLE: Subscription by default for single-user local apps ***
  Single individual + local run (users.estimated_count == 1 / "just me"
  AND deployment.target == "local" or deployment.prototype_only == true):
    -> Default: claude_agent (uses the builder's Claude Code Pro/Max subscription
       via the Claude Agent SDK + local Claude Code CLI -- NO API key, no per-token billing)
    -> Fallback / override: anthropic (direct API key) if the person prefers metered
       billing or has no subscription
    This is a SILENT smart default: select claude_agent automatically, state it in the
    plain-English Design summary ("uses your Claude Code subscription -- no extra cost
    beyond your plan"), and make switching to an API key a one-line .env change.

  Enterprise / corporate environment:
    -> Azure AI Foundry with Claude (primary -- complies with enterprise data policies)
    -> Fallback: OpenAI via Azure OpenAI Service

  Multi-user / shared / team (not a single individual), still pre-deployment:
    -> Direct Anthropic API (Claude)   [a personal subscription token is single-identity;
       do NOT default a multi-user app to claude_agent]
    The claude_agent provider is configured text-only (no tools, nothing loaded from the
    container), and build check AI29 verifies it.
    -> OR OpenAI API
    -> OR local Ollama (for privacy / offline development)

  Always:
    -> Provider MUST be configurable via environment variable (AI_PROVIDER)
    -> Model MUST be configurable per feature tier (AI_MODEL_HEAVY, AI_MODEL_STANDARD, AI_MODEL_LIGHT)
    -> No provider names hardcoded in business logic -- only in the provider abstraction layer

  *** ON SHIP: the subscription default is local-individual ONLY ***
    When a claude_agent app later ships to others / production / multi-user, ASK before
    moving it to anthropic (API key) or the org's enterprise provider: the user picks the
    billing mode by name (the billing ask in ship-it-guide.md), and nothing switches before
    the pick. And WARN never to commit or ship the personal CLAUDE_CODE_OAUTH_TOKEN (it is single-identity,
    has subscription usage limits, and is not a deployment credential). See ship-it-guide.md.
```

**Multi-provider abstraction pattern (scaffold-based):**

Every app that uses AI gets the provider abstraction scaffold copied from
`~/.claude/make-it/scaffolds/fastapi-nextjs/backend/app/lib/ai/`.
Business logic calls `provider.complete(system_prompt, user_prompt)` -- never
imports a provider SDK directly.

```
lib/ai/
├── __init__.py                      # Re-exports get_ai_provider()
├── provider.py                      # Abstract base class AIProvider
│   - complete(), stream(), estimate_cost()
│   - UsageStats dataclass (tracks tokens, cost, request count)
├── factory.py                       # Factory + failover wiring
│   - _build_provider(name): instantiate by provider name
│   - get_ai_provider(): returns provider, wrapped in FailoverProvider if configured
├── model_tier.py                    # Maps tier to model name from env vars
├── self_annealing.py                # Auto-corrects invalid model names (Anthropic)
├── errors.py                        # Client-safe error sanitization
├── sanitize.py                      # Input sanitization (prompt injection defense)
├── validate.py                      # Output validation (XSS, schema)
└── providers/
    ├── anthropic_foundry.py         # Azure AI Foundry (dual auth + self-annealing + cost)
    ├── anthropic_direct.py          # Direct Anthropic API (self-annealing + cost)
    ├── claude_agent.py              # Claude Code SUBSCRIPTION via Agent SDK (no API key)
    ├── openai_provider.py           # OpenAI (GPT-4o/5/o-series, reasoning model support)
    ├── ollama.py                    # Local Ollama (httpx, no auth, cost=0)
    └── failover.py                  # Decorator: primary -> secondary on failure
```

**Model tiering (per-feature complexity):**

| Tier | Use Case | Claude Model | OpenAI Equivalent | Env Var |
|------|----------|-------------|-------------------|---------|
| Heavy | Complex reasoning, multi-step analysis, code generation | claude-opus-4-6 | gpt-4.1 | AI_MODEL_HEAVY |
| Standard | Summarization, classification, structured extraction | claude-sonnet-4-6 | gpt-4.1-mini | AI_MODEL_STANDARD |
| Light | Simple completion, routing, fast classification | claude-haiku-4-5 | gpt-4.1-nano | AI_MODEL_LIGHT |

Each AI feature/agent declares its tier. The model-tier module resolves the actual model
name from environment variables, falling back to sensible defaults.

**Authentication per provider:**

| Provider | Auth Method | Env Vars Needed |
|----------|-----------|-----------------|
| `claude_agent` | Claude Code subscription (Agent SDK + local CLI) | `CLAUDE_CODE_OAUTH_TOKEN` (from `claude setup-token`) -- no API key |
| `anthropic_foundry` | API key **or** `DefaultAzureCredential` (dual-mode) | `AZURE_AI_FOUNDRY_ENDPOINT` + optionally `AZURE_AI_FOUNDRY_API_KEY` |
| `anthropic` | API key | `ANTHROPIC_API_KEY` |
| `openai` | API key | `OPENAI_API_KEY` |
| `ollama` | None (local) | `OLLAMA_BASE_URL` |

**`claude_agent` (Claude Code subscription) -- default for single-user local apps.**
Drives the local Claude Code CLI via the `claude-agent-sdk` Python package; the CLI
carries the subscription login, so there is no API key and no per-token billing (usage
counts against the Claude Pro/Max plan, which has its own rate/usage limits).

Build-time requirements when `ai_providers.primary == "claude_agent"`:
1. Add `claude-agent-sdk>=0.2.186,<0.3` to `backend/requirements.txt`.
2. Install the Claude Code CLI in the backend Dockerfile (after `USER appuser`):
   ```dockerfile
   ENV PATH="/home/appuser/.local/bin:${PATH}"
   RUN curl -fsSL https://claude.ai/install.sh | bash || \
       echo "WARNING: Claude Code CLI install skipped; claude_agent needs it at runtime."
   ```
3. Wire `CLAUDE_CODE_OAUTH_TOKEN` through `.env`, `.env.example`, and the backend
   service env in `docker-compose.yml`.
4. The agent layer treats AI as "available" only when `CLAUDE_CODE_OAUTH_TOKEN` is set;
   otherwise it returns a friendly "run `claude setup-token`" message (no crash).

The provider, factory registration, and config field already ship in the scaffold
(`lib/ai/providers/claude_agent.py`); the SDK import is lazy, so these are inert for
builds that use a different provider.

**Azure AI Foundry supports TWO authentication modes.** The provider MUST try both
in priority order:

1. **API key** (if `AZURE_AI_FOUNDRY_API_KEY` is set and non-empty): Pass it directly
   to the Anthropic SDK as `api_key`. This is the simplest approach and works in all
   environments (local dev, Docker containers, CI/CD). The Anthropic SDK handles the
   rest -- no Azure-specific SDK needed for this mode.

2. **DefaultAzureCredential** (fallback when no API key): Uses `azure-identity` SDK
   to obtain a bearer token from Azure AD. Picks up credentials from:
   - Managed Identity (production on Azure)
   - Azure CLI (`az login` -- local development)
   - Environment variables (`AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_CLIENT_SECRET`)
   - Visual Studio / VS Code credentials
   The provider calls `credential.get_token("https://cognitiveservices.azure.com/.default")`
   and passes the token as `api_key` to the Anthropic SDK.

**Why dual-mode matters:** Some Azure AI Foundry endpoints accept API keys directly
(e.g., `sn-aifoundry-dev.services.ai.azure.com`), while others require Azure AD JWT
tokens (e.g., endpoints behind Azure API Management). The provider auto-detects which
to use based on whether `AZURE_AI_FOUNDRY_API_KEY` is set.

Add `azure-identity` to dependencies ONLY if supporting the DefaultAzureCredential
fallback. If the project only uses API key auth, `azure-identity` is not required.

**Provider implementation pattern (Python):**
```python
class AnthropicFoundryProvider(AIProvider):
    def __init__(self):
        api_key = settings.AZURE_AI_FOUNDRY_API_KEY
        if not api_key:
            # Fallback to DefaultAzureCredential
            from azure.identity import DefaultAzureCredential
            credential = DefaultAzureCredential()
            token = credential.get_token("https://cognitiveservices.azure.com/.default")
            api_key = token.token
        self.client = AsyncAnthropic(
            api_key=api_key,
            base_url=settings.AZURE_AI_FOUNDRY_ENDPOINT,
        )
```

**Environment variables (added to .env.example):**
```bash
# AI Provider Configuration
# claude_agent (subscription, default for single-user local apps) | anthropic_foundry | anthropic | openai | ollama
AI_PROVIDER=claude_agent
AI_FAILOVER_PROVIDER=                  # Optional failover (e.g. ollama). Leave empty to disable.
# Claude Code subscription auth (claude_agent). Generate with: claude setup-token
CLAUDE_CODE_OAUTH_TOKEN=
AI_MODEL_HEAVY=claude-opus-4-6    # Complex reasoning tasks
AI_MODEL_STANDARD=claude-sonnet-4-6  # Standard tasks
AI_MODEL_LIGHT=claude-haiku-4-5     # Simple/fast tasks

# Provider-specific settings (only configure the provider you're using)
# Azure AI Foundry (anthropic_foundry) -- supports API key or DefaultAzureCredential
AZURE_AI_FOUNDRY_ENDPOINT=https://your-endpoint.services.ai.azure.com/anthropic
AZURE_AI_FOUNDRY_API_KEY=             # If set, uses API key auth. If empty, falls back to DefaultAzureCredential.

# Direct Anthropic (anthropic)
ANTHROPIC_API_KEY=

# OpenAI (openai)
OPENAI_API_KEY=

# Ollama (ollama -- local development, no key needed)
OLLAMA_BASE_URL=http://localhost:11434
```

**Resilience patterns (built into scaffold):**

1. **Self-annealing** (`self_annealing.py`): Anthropic providers validate model names
   at init and at runtime. If a non-Claude model name sneaks in (config typo, env drift),
   the provider auto-corrects to `claude-sonnet-4-20250514` and logs a warning.
   On API model-not-found errors, retries with the corrected model.

2. **Failover** (`providers/failover.py`): Decorator pattern wrapping primary + secondary
   provider. On primary failure, marks `_primary_failed` and routes all subsequent calls
   to secondary. Configured via `AI_FAILOVER_PROVIDER` env var (e.g., `ollama` as
   fallback when cloud provider is down).

3. **Cost tracking** (`provider.py` `UsageStats`): Every provider instance accumulates
   `total_input_tokens`, `total_output_tokens`, `total_cost_usd`, and `request_count`.
   Each provider overrides `estimate_cost()` with model-specific pricing. Ollama returns 0.

4. **Error sanitization** (`errors.py`): All provider exceptions mapped to client-safe
   messages. Internal details (API keys, endpoints, stack traces) logged but never
   returned to frontend.

**Implementation uses scaffold:**
- Copy `~/.claude/make-it/scaffolds/fastapi-nextjs/backend/app/lib/ai/` into project
- Add `AI_PROVIDER`, `AI_FAILOVER_PROVIDER`, model tier vars to .env.example
- Add `anthropic` and `openai` to requirements.txt
- Add `AI_PROVIDER`, `AI_FAILOVER_PROVIDER`, `OPENAI_API_KEY` to Settings class in config.py
