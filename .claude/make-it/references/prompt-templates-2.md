# Prompt Templates Reference -- part 2 of 4

Continues `prompt-templates.md` (same folder), which says how the four files fit together. This file holds Prompts #9b to #9e, then Prompt #10 from its start through #10-provider.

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

---

## Prompt #10: Design AI Architecture

**This prompt has two parts: provider setup (always runs if AI is used) and prompt
management (tier-dependent). The provider setup runs FIRST, then the appropriate
prompt management tier.**

### Prompt #10-provider: AI Provider Abstraction -- SCAFFOLD-BASED (always runs if AI features exist)

```
Set up the AI provider abstraction layer for [PROJECT_NAME].

Primary provider: [AI_PROVIDER] (e.g., claude_agent, anthropic_foundry, anthropic, openai, ollama)
  Default for single-user local apps: claude_agent (Claude Code subscription -- no API key).
Failover provider: [AI_FAILOVER_PROVIDER] (optional -- auto-switches on primary failure)

Model tiering:
- Heavy tasks (complex reasoning, multi-step analysis): [AI_MODEL_HEAVY]
- Standard tasks (summarization, classification): [AI_MODEL_STANDARD]
- Light tasks (simple completion, routing): [AI_MODEL_LIGHT]

Copy the provider abstraction scaffold from
~/.claude/make-it/scaffolds/fastapi-nextjs/backend/app/lib/ai/
into the project.  The scaffold provides a battle-tested, pre-built AI
provider layer:

lib/ai/
├── __init__.py                      # Re-exports get_ai_provider()
├── provider.py                      # Abstract base class AIProvider
│   - complete(system_prompt, user_prompt, model?, max_tokens?): str
│   - stream(system_prompt, user_prompt, model?, max_tokens?): AsyncIterator[str]
│   - estimate_cost(input_tokens, output_tokens): float  (override per-provider)
│   - usage: UsageStats  (tracks tokens, cost, request count per instance)
├── factory.py                       # Factory with failover support
│   - _build_provider(name): AIProvider
│   - get_ai_provider(): AIProvider  (wraps in FailoverProvider if AI_FAILOVER_PROVIDER set)
├── model_tier.py                    # Maps feature complexity to model
│   - get_model(tier: 'heavy'|'standard'|'light'): str
│   - Reads from AI_MODEL_HEAVY, AI_MODEL_STANDARD, AI_MODEL_LIGHT env vars
├── self_annealing.py                # Model auto-correction for Anthropic providers
│   - validate_model(model): str  (catches non-Claude models, corrects to default)
│   - detect_model_error(error_message): bool  (recognizes model-not-found API errors)
│   - extract_corrected_model(error_message, current_model): str  (returns safe fallback)
├── errors.py                        # Client-safe error sanitization
│   - AIProviderError, AIRateLimitError, AIAuthenticationError,
│     AIContextLengthError, AIServiceUnavailableError
│   - sanitize_ai_error(exc): AIProviderError
├── sanitize.py                      # Input sanitization (prompt injection defense)
│   - sanitize_prompt_input(text): str  (filters injection patterns, wraps in <user_input> tags)
├── validate.py                      # Output validation
│   - strip_html(text): str  (XSS prevention)
│   - validate_json_schema(text, schema): dict  (structured output validation)
│   - sanitize_ai_output(text): str
└── providers/
    ├── anthropic_foundry.py         # Azure AI Foundry with Claude (dual-mode auth)
    │   - Self-annealing: retries with corrected model on model errors
    │   - Cost tracking: per-model pricing (per 1M tokens)
    │   - Dual auth: API key or DefaultAzureCredential
    ├── anthropic_direct.py          # Direct Anthropic API
    │   - Self-annealing + cost tracking (same as foundry)
    ├── claude_agent.py              # Claude Code SUBSCRIPTION via Agent SDK (no API key)
    │   - Default for single-user local apps; auth = CLAUDE_CODE_OAUTH_TOKEN
    │   - Drives the Claude Code CLI (claude-agent-sdk), single-shot and text-only: no tools
    │     in the model's context (tools=[] + every built-in tool disallowed), permission mode
    │     dontAsk (never bypassPermissions), nothing loaded from disk or saved to it. The CLI's
    │     session report is checked before the model's reply is read; a reply that shows a tool
    │     ends the call, which detects but does not prevent (build-standards AI29)
    │   - When selected: add claude-agent-sdk>=0.2.186,<0.3 to requirements, install the Claude Code
    │     CLI in the backend Dockerfile, wire CLAUDE_CODE_OAUTH_TOKEN through env
    ├── openai_provider.py           # OpenAI API (GPT-4o, GPT-5, o-series)
    │   - Reasoning model support: max_completion_tokens, merged system prompt
    │   - Standard model support: max_tokens, temperature, system role
    │   - Cost tracking: per-model pricing (per 1K tokens)
    ├── ollama.py                    # Local Ollama (httpx, no auth, cost=0)
    └── failover.py                  # Decorator: wraps primary + secondary provider
        - On primary failure, marks _primary_failed, routes to secondary
        - Works for both complete() and stream()

Rules:
- Business logic (agents, services, routes) MUST import from lib/ai/
  -- NEVER import provider SDKs (anthropic, openai) directly
- Each agent/service declares its model tier (heavy, standard, or light)
- The factory resolves the actual provider + model at runtime from env vars
- All provider-specific configuration comes from environment variables
- If AI_PROVIDER is not set, throw a helpful error with setup instructions
  (do NOT silently fall back to a hardcoded provider)
- UsageStats on each provider tracks tokens + cost -- surface in admin/diagnostics
- Self-annealing catches model misconfiguration at init AND at runtime (API errors)
- Failover is opt-in via AI_FAILOVER_PROVIDER env var

Environment variables to add to .env.example:
AI_PROVIDER=[AI_PROVIDER]
AI_FAILOVER_PROVIDER=              # Optional (e.g. ollama). Leave empty to disable.
AI_MODEL_HEAVY=[AI_MODEL_HEAVY]
AI_MODEL_STANDARD=[AI_MODEL_STANDARD]
AI_MODEL_LIGHT=[AI_MODEL_LIGHT]
[PROVIDER_SPECIFIC_VARS]
OPENAI_API_KEY=                    # When AI_PROVIDER=openai
```

**Required context:** AI provider choice, model tier assignments, provider-specific config
**Runs when:** ai_features.needed = true (any AI usage level)
**Scaffold source:** `~/.claude/make-it/scaffolds/fastapi-nextjs/backend/app/lib/ai/`
