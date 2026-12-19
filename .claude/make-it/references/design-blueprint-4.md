# Design Pattern Blueprint Reference -- part 4 of 5

Continues `design-blueprint.md` (same folder), which says how the five files fit together. This file holds sections 12b to 13.

---

## 12b. Activity Logs (In-Memory Observability)

**Applied by default for all web-app and api-service projects (Tier 0 -- no user questions needed).** Every app includes an in-memory activity log system that captures all inbound API requests and outbound HTTP calls to external services. This provides real-time observability without external dependencies.

**Why this exists:**
- Developers and admins need visibility into what the app is doing without setting up external logging infrastructure
- Captures the full request/response lifecycle for debugging, auditing, and performance analysis
- Future-ready for Cribl Stream forwarding (env vars pre-configured, implementation deferred)
- Ephemeral by design -- all data lost on restart, no persistent storage overhead

**Architecture: Circular Buffer + Middleware + Interceptors**

```
Inbound HTTP Request                    Outbound HTTP Call
       |                                       |
       v                                       v
┌─────────────────────┐              ┌──────────────────────┐
│ Request Logger       │              │ Outbound Logger       │
│ Middleware           │              │ (Axios/httpx          │
│ (captures method,    │              │  interceptor)         │
│  path, status,       │              │ (captures service,    │
│  duration, user)     │              │  url, status,         │
│                      │              │  duration, errors)    │
└──────────┬──────────┘              └──────────┬───────────┘
           |                                    |
           v                                    v
     ┌─────────────────────────────────────────────┐
     │           LogService (singleton)             │
     │  ┌───────────────────────────────────────┐  │
     │  │    LogStore (circular buffer)          │  │
     │  │    - FIFO eviction at maxEvents        │  │
     │  │    - Default: 10,000 events            │  │
     │  │    - Configurable: LOG_BUFFER_SIZE     │  │
     │  └───────────────────────────────────────┘  │
     └──────────────────┬──────────────────────────┘
                        |
           ┌────────────┼────────────┐
           v            v            v
     GET /events   GET /stats   DELETE /events
     (filtered,    (buffer %,   (clear buffer,
      paginated,   by type,     Super Admin
      newest first) by service)  only)
```

**LogEvent schema (unified for both inbound and outbound):**

```typescript
interface LogEvent {
  id: string;
  timestamp: string;            // ISO 8601 UTC
  type: 'request' | 'outbound';

  // Inbound request fields (type='request')
  method?: string;              // GET, POST, PUT, DELETE
  path?: string;                // /api/projects, /api/admin/users
  statusCode?: number;          // 200, 401, 500
  durationMs?: number;          // response time
  userEmail?: string;           // from JWT
  userRole?: string;            // from JWT
  ip?: string;                  // client IP
  userAgent?: string;           // truncated to 200 chars

  // Outbound call fields (type='outbound')
  service?: string;             // 'jira', 'tempo', 'github', etc.
  url?: string;                 // full URL with secrets stripped
  requestMethod?: string;       // GET, POST, PUT, DELETE
  responseStatus?: number;      // 200, 404, 500
  responseDurationMs?: number;  // round-trip time
  error?: string;               // error message (truncated to 500 chars)

  [key: string]: unknown;       // flexible extra fields
}
```

**Core components (framework-agnostic requirements, NestJS reference impl):**

| Component | Purpose | NestJS Pattern | FastAPI Pattern | Express Pattern |
|-----------|---------|---------------|-----------------|-----------------|
| LogStore | Circular buffer, FIFO eviction, query, stats | Plain class | Plain class | Plain class |
| LogService | Injectable singleton wrapping LogStore | `@Injectable()` | Singleton dependency | Module export |
| LogModule | Global module exporting LogService | `@Global() @Module()` | N/A (FastAPI DI) | N/A |
| RequestLoggerMiddleware | Captures inbound requests | `NestMiddleware` | Starlette middleware | Express middleware |
| attachOutboundLogger | Axios/httpx interceptor factory | Function | Function | Function |
| LogController | REST API for events, stats, clear | `@Controller('admin/logs')` | `APIRouter(prefix='/admin/logs')` | `Router()` |

**Inbound request middleware rules:**
- Captures: method, path (originalUrl), statusCode, durationMs, userEmail, userRole, ip, userAgent
- Skips noise: health checks (`/health`), static assets (`/_next`, `.js`, `.css`, `.ico`, `.png`, `.svg`)
- Logs on response `finish` event (not on request entry) to capture the final status code
- Records the visitor's address: from X-Forwarded-For only when a proxy named in `TRUSTED_PROXIES` sent it, right-most untrusted address first, with the frontend proxy appending the address that connected to it (build-standards L11)
- The server's own console log prints paths without their query string, because the sign-in callback carries the one-time code in it (build-standards L10)
- Extracts user info from the request object, where the auth code that verifies the JWT MUST put the verified user (FastAPI: `get_current_user` sets `request.state.user`; Express/NestJS: `req.user`). Without it every event's user is empty (build-standards L09). Never the token or cookie itself

**Outbound HTTP interceptor rules:**
- Attaches to every axios/httpx instance that calls an external service
- Stamps request start time, calculates duration on response
- Captures: service name, sanitized URL, method, status, duration, error message
- URL sanitization is an allow-list, not a list of bad names: a query value is kept only under a name known to be safe (paging, sorting, format, language, version) and only when it has the shape that name carries (digits, lower-case field names, a short word, a version number); every other value is `***`. A name is written only if it reads as a name; `user:password@` and the fragment are dropped; a path segment that holds an e-mail address, or is 20+ characters and neither a UUID nor plain lower-case words, is `***`, in outgoing addresses and in the path of requests to the app. The same masking applies to every address the server prints (build-standards L04)
- A call that got no response (refused, timed out, name not found) is logged too: no status, the error's type as the error, never its text
- Error messages: truncated to 500 chars, extracts meaningful message from response body
- Must be attached at every point where an HTTP client is created (constructor, reconnect, OAuth refresh)

**RBAC permissions:**
- Resource: `admin.logs`
- Actions: `read` (view events and stats), `delete` (clear buffer)
- Super Admin: gets both via wildcard
- Admin: gets `admin.logs.read`
- Manager/User: no access

**API endpoints (all require authentication + admin.logs permission):**

| Method | Path | Permission | Description |
|--------|------|-----------|-------------|
| GET | /api/admin/logs/events | admin.logs.read | Query events with filters, pagination |
| GET | /api/admin/logs/stats | admin.logs.read | Buffer stats, counts by type/service/status |
| DELETE | /api/admin/logs/events | admin.logs.delete | Clear the buffer (Super Admin only) |

**Query parameters for GET /events:**
- `type` -- filter by 'request' or 'outbound'
- `service` -- filter by service name (jira, tempo, etc.)
- `method` -- filter by HTTP method
- `path` -- substring match on path or URL
- `statusMin`, `statusMax` -- filter by status code range
- `userEmail` -- substring match on user email
- `since` -- ISO timestamp, return events after this time
- `q` -- free text search across path, URL, error, userEmail, service
- `limit` (default 100, max 1000), `offset` (default 0) -- pagination

**Stats response structure:**
```json
{
  "totalReceived": 1234,
  "bufferSize": 1000,
  "bufferMax": 10000,
  "bufferUsagePct": 10.0,
  "eventsByType": { "request": 500, "outbound": 500 },
  "eventsByService": { "jira": 300, "tempo": 200 },
  "eventsByStatus": { "2xx": 900, "4xx": 80, "5xx": 20 },
  "recentErrorCount": 5
}
```

**Admin UI -- Activity Logs tab (under Admin section):**

The Activity Logs tab is part of the Admin panel, alongside User Management, API Keys, and Settings.

- **Stats cards row:** Buffer usage (count + percentage), Total Received, Requests count, Outbound count, Recent Errors (5min window)
- **Filter controls:** Type dropdown (All/Request/Outbound), Service dropdown, Method dropdown, Search input, Search button
- **Auto-refresh toggle:** Checkbox that polls every 5 seconds when enabled
- **Clear Buffer button:** Visible only to Super Admin (guarded by `isSuperAdmin` or `admin.logs.delete` permission), with confirm dialog
- **Event table:** Time, Type (IN/OUT badges), Method, Path/URL, Status (color-coded: green 2xx, yellow 4xx, red 5xx), Duration, User/Service, Error
- **Status breakdown:** Badge showing count by status bucket (e.g., "2xx: 150, 4xx: 10")
- **Empty state:** "No activity recorded yet. Events will appear as the app handles requests."

**Environment variables:**
```bash
# Activity Log
LOG_BUFFER_SIZE=10000           # Circular buffer max events (default: 10,000)

# Future: Cribl Stream forwarding (not yet implemented)
# CRIBL_STREAM_URL=             # HTTP endpoint for Cribl Stream source
# CRIBL_STREAM_TOKEN=           # Bearer token for Cribl Stream auth
```

**docker-compose.yml addition:**
```yaml
# In the app service environment block:
LOG_BUFFER_SIZE: ${LOG_BUFFER_SIZE:-10000}
```

**Implementation generates:**
- LogStore class (circular buffer with query/stats/clear)
- LogService (injectable singleton wrapping LogStore)
- LogModule (global module for app-wide availability)
- RequestLoggerMiddleware (inbound request capture)
- attachOutboundLogger() function (outbound HTTP interceptor)
- LogController (REST API endpoints)
- RBAC permissions (admin.logs.read, admin.logs.delete)
- Admin UI Activity Logs tab
- Environment variables in .env.example and docker-compose.yml
- Cribl Stream placeholder env vars (future-ready)

**Key principles:**
- Ephemeral -- all data lost on restart, no database tables, no persistent storage
- Zero external dependencies -- no Redis, no log aggregator needed for basic functionality
- Low overhead -- circular buffer with configurable size, noise-filtered middleware
- Security -- URL sanitization keeps only query values known to be safe and masks the rest, auth required for all endpoints
- Framework-agnostic design -- same pattern works in NestJS, FastAPI, Express, or any HTTP framework

---

## 12c. Notification System (In-App Notifications)

**Applied by default for all web-app and api-service projects (Tier 0 -- no user questions needed).** Every app includes an in-app notification system that alerts users to events requiring their attention — escalations, assignments, status changes, approaching deadlines, and system alerts.

**Why this exists:**
- Users need to know when things happen that require their attention without checking every page
- Provides a centralized inbox for action items generated by agents, services, and background jobs
- Color-coded priority helps users triage — urgent items (red) stand out from informational ones (blue)
- "Go to" navigation from notification details eliminates the search-for-context problem
- Seed data means the notification bell works immediately after first deploy

**Architecture: Bell → Dropdown → Detail Dialog → Navigation**

```
                Header Bar
                    |
            ┌───────────────┐
            │ NotificationBell│
            │  [Bell Icon]   │─── 30s polling ──→ GET /api/notifications/count
            │  [Badge: 4]   │                     { unreadCount: 4 }
            └───────┬───────┘
                    │ click
                    v
            ┌───────────────────────┐
            │ Dropdown Panel (w-96)  │── on open ──→ GET /api/notifications?status=UNREAD
            │ ┌───────────────────┐ │               { notifications: [...], unreadCount: 4 }
            │ │ "Notifications"   │ │
            │ │ [Mark all read]   │ │── click ─────→ PATCH /api/notifications
            │ ├───────────────────┤ │               { markAllRead: true }
            │ │ ████ Escalation   │ │
            │ │ ████ Remediation  │ │
            │ │ ████ Doc Request  │ │
            │ │ ████ Assignment   │ │
            │ └───────────────────┘ │
            └───────┬───────────────┘
                    │ click item
                    v
            ┌───────────────────────┐
            │ Detail Dialog          │── on open ──→ PATCH /api/notifications
            │ [Type Badge] [Agent]  │               { ids: ["notif-id"] }
            │ Full message body...  │
            │ Created: 2 hours ago  │
            │                       │
            │ [Close]  [Go to ➔]   │── click ─────→ router.push(entityRoute)
            └───────────────────────┘
```

**Notification model (universal schema -- works for any domain):**

```
notifications table:
  id                String    PK, auto-generated
  recipientType     String?   "INTERNAL" | "VENDOR" | "ROLE" | custom
  recipientId       String?   User ID (targeted) or null (broadcast)
  notificationType  String    App-specific: "ESCALATION", "ASSIGNMENT", etc.
  title             String    Display title (shown in dropdown)
  message           String?   Full message body (shown in detail dialog)
  relatedEntityType String?   Domain entity: "Vendor", "Project", "Ticket", etc.
  relatedEntityId   String?   Entity ID for "Go to" navigation
  sentBy            String?   Agent/service name or "System"
  sentAt            DateTime?
  readAt            DateTime? null = unread
  status            String    "PENDING" | "SENT" | "READ" | "FAILED"
  createdAt         DateTime  auto
```

No foreign keys to domain tables — uses string IDs for maximum flexibility. This means notifications survive even if the referenced entity is deleted (graceful degradation: "Go to" button hidden when entity not found).

**Recipient scoping (how the query helper works):**

The shared query helper `buildNotificationWhere(userId, roleName)` builds a Prisma/SQLAlchemy WHERE clause:

```
Internal users (matching internal role names):
  WHERE (recipientType='INTERNAL' AND recipientId IS NULL)    -- broadcast
     OR (recipientType='INTERNAL' AND recipientId=userId)     -- targeted

External/vendor users:
  WHERE recipientType='VENDOR' AND recipientId=userId         -- targeted only

Unread filter (composable):
  AND readAt IS NULL
```

This OR-based approach means:
- Broadcast notifications (recipientId=null) reach ALL internal users
- Targeted notifications reach only the specific user
- Different users see different unread counts (broadcast + their targeted set)

**Notification type configuration (domain-adapted):**

During build, derive 3+ notification types from the app's domain events. Each type maps to visual config:

```typescript
const TYPE_CONFIG = {
  ESCALATION:           { border: 'red-500',    bg: 'red-50',    text: 'red-700',    icon: AlertTriangle, label: 'Escalation' },
  ASSIGNMENT:           { border: 'orange-500', bg: 'orange-50', text: 'orange-700', icon: UserPlus,      label: 'Assignment' },
  STATUS_CHANGE:        { border: 'blue-500',   bg: 'blue-50',   text: 'blue-700',   icon: RefreshCw,     label: 'Status Change' },
  APPROACHING_DEADLINE: { border: 'yellow-500', bg: 'yellow-50', text: 'yellow-700', icon: Clock,         label: 'Deadline' },
  DOCUMENT_REQUEST:     { border: 'purple-500', bg: 'purple-50', text: 'purple-700', icon: FileText,      label: 'Document' },
}
```

Convention: red = urgent/escalation, orange = action-required, blue = informational, yellow = warning/deadline, purple = request. Adapt types and colors to the specific app domain.

**Entity-to-route mapping (domain-adapted):**

During build, map `relatedEntityType` values to the app's page routes:

```typescript
function getEntityRoute(entityType: string | null, entityId: string | null): string | null {
  if (!entityType) return null
  switch (entityType) {
    case 'Vendor':     return entityId ? `/vendors/${entityId}` : '/vendors'
    case 'Project':    return entityId ? `/projects/${entityId}` : '/projects'
    case 'Ticket':     return `/tickets`
    case 'Document':   return '/documents'
    default:           return '/dashboard'
  }
}
```

Build this mapping from the app's actual page structure discovered during ideation/design.

**Where notifications get created (server-side only):**

Notifications are emitted by backend services, agents, or system events — NEVER by the client. Common creation points:
- Agent/service completes a task that needs user attention
- Background job detects an anomaly or approaching deadline
- Status change on a domain entity triggers notification to assigned users
- Escalation logic in remediation/SLA workflows
- System health alerts or maintenance announcements

Pattern: `prisma.notification.create({ data: { ... } })` or equivalent ORM call inside existing service logic.

**Polling vs WebSocket:**

Default implementation uses 30-second polling on the lightweight `/api/notifications/count` endpoint (single COUNT query, very fast). WebSocket/SSE upgrade path is available for future enhancement but NOT included in initial scaffold — polling is simpler, works everywhere, and adequate for most apps.

**Implementation checklist (from build-standards.md N01-N08):**
- Notification database model
- Notification query helper (shared, user-scoped)
- REST API (GET list, PATCH mark-read, GET count)
- Notification bell component with dropdown + detail dialog (Tier 1 only)
- Entity-to-route mapping for "Go to" navigation
- Notification type color coding (3+ types, domain-specific)
- Seed notifications (5+, mixed broadcast/targeted, referencing real entities)
- Server-side notification creation in service/agent logic

---

## 12d. File Upload & Document Processing

**Applied by default for all web-app and api-service projects that have a Documents page, file attachments, or any entity that accepts uploaded files.** Provides a reusable drag-drop-browse upload component, in-memory file processing pipeline, multi-format text extraction, and persistent Docker volume storage.

**Why this exists:**
- Every non-trivial app eventually needs file upload -- building it correctly from day one avoids retrofitting
- PDF extraction has a known cross-platform trap (`pdf-parse` index.js debug wrapper) that breaks in production Docker containers but works perfectly in local development -- encoding the fix in the standard prevents this recurring issue
- In-memory buffer processing eliminates temp file management, permission issues, and cleanup headaches
- Docker volume ensures uploaded documents survive container rebuilds

**Architecture: Upload Zone → Buffer → Extract → Process → Store**

```
Browser                                   Server
   |                                        |
   |  FileUploadZone Component              |
   |  ┌──────────────────────────┐          |
   |  │  ┌────────────────────┐  │          |
   |  │  │  Drag & Drop Zone  │  │          |
   |  │  │  Click to Browse   │  │          |
   |  │  │  Paste support     │  │          |
   |  │  └────────────────────┘  │          |
   |  │  [file.pdf] 2.4 MB ✓    │          |
   |  │  [Upload] [Cancel]       │          |
   |  └──────────┬───────────────┘          |
   |             │ FormData POST            |
   |             v                          |
   |     POST /api/{resource}/upload ──────>│
   |                                        │── Validate size (MAX_FILE_SIZE)
   |                                        │── Read into Buffer (in-memory)
   |                                        │── Detect file type (ext + MIME)
   |                                        │
   |                                        │── extractContent(buffer, name, mime)
   |                                        │   ├── PDF:  pdf-parse/lib/pdf-parse ⚠️
   |                                        │   ├── DOCX: JSZip → word/document.xml
   |                                        │   ├── XLSX: ExcelJS → sheets/rows
   |                                        │   ├── Image: base64 + MIME (for AI vision)
   |                                        │   └── Text: UTF-8 decode
   |                                        │
   |                                        │── Process (AI extract, parse, etc.)
   |                                        │── Store to /app/data/documents (volume)
   |  <── { extractedText, metadata } ──────│
   |                                        |
```

**⚠️ CRITICAL: pdf-parse production trap (F03)**

The `pdf-parse` npm package contains a debug code path in its `index.js`:

```javascript
// pdf-parse/index.js -- the PROBLEM
let isDebugMode = !module.parent;   // ← undefined in webpack/turbopack bundles = true
if (isDebugMode) {
    let PDF_FILE = './test/data/05-versions-space.pdf';
    let dataBuffer = Fs.readFileSync(PDF_FILE);  // ← ENOENT in production Docker
    ...
}
```

When Next.js (Turbopack) or webpack bundles this module, `module.parent` is `undefined`, so `!module.parent` evaluates to `true`, triggering `Fs.readFileSync('./test/data/05-versions-space.pdf')`. This file exists in `node_modules/` during development but is NOT included in:
- Next.js standalone output (`.next/standalone`)
- Production Docker images (pruned dependencies)
- Any webpack/turbopack bundle

**The fix is mandatory and simple:** Import the actual parser directly, bypassing the wrapper:

```typescript
// WRONG -- triggers debug file read in production bundles
import pdfParse from 'pdf-parse'

// WRONG -- dynamic import still loads index.js
const pdf = await import('pdf-parse')

// RIGHT -- bypasses index.js debug wrapper entirely
const pdfParseLib = require('pdf-parse/lib/pdf-parse')
```

The `pdf-parse/lib/pdf-parse.js` file is the actual PDF parser (wrapping pdfjs-dist). It has no debug code, no test file reads, and works identically in dev and production.

**Python is NOT affected** -- `pdfplumber`, `PyPDF2`, and `pdfminer` do not have this issue.

**FileUploadZone component (Tier 1 only):**

```
FileUploadZone (reusable, composable)
├── Props: accept (MIME string), maxSize (bytes), onFile (callback), disabled
├── States: idle → dragover → selected → uploading → success/error
├── Drag events: onDragOver (preventDefault + highlight), onDragLeave (remove highlight),
│                onDrop (preventDefault + extract files[0] + validate + call onFile)
├── Click: hidden <input type="file" accept={accept}> triggered by zone click
├── Display: file name, size (human-readable), type icon, remove button
├── Validation: client-side size check + type check before upload (server re-validates)
└── Styling: dashed border idle, blue highlight on dragover, green on success, red on error
```

The component is self-contained with no external upload libraries. Every app's upload page imports `<FileUploadZone />` and wires it to the relevant API endpoint.

**Docker volume for persistent storage:**

```yaml
# docker-compose.yml
services:
  app:
    volumes:
      - {app}-documents:/app/data    # persistent across rebuilds
    environment:
      - DOCUMENTS_PATH=/app/data/documents
      - UPLOAD_CACHE_PATH=/app/data/uploads

volumes:
  {app}-documents:
```

The Dockerfile creates the directories with correct ownership:
```dockerfile
RUN mkdir -p /app/data/documents /app/data/uploads && \
    chown -R appuser:appgroup /app/data
```

**In-memory processing (no temp files):**

File upload routes read the entire file into a buffer and pass it directly to the extraction pipeline. No `writeFileSync` to a temp directory, no cleanup needed, no permission issues in containers. The buffer is garbage-collected after the request completes.

For files that need persistent storage (user downloads, audit trail), write to the Docker volume path (`DOCUMENTS_PATH`) after processing.

**Implementation checklist (from build-standards.md F01-F08):**
- FileUploadZone component (drag/drop/browse/paste)
- Upload API route with in-memory buffer processing
- pdf-parse/lib/pdf-parse direct import (NOT default import)
- Multi-format extraction (PDF, DOCX, XLSX, images, text)
- Docker volume for document persistence
- Environment variables (DOCUMENTS_PATH, UPLOAD_CACHE_PATH, MAX_FILE_SIZE)
- Upload wizard for document-centric pages
- RBAC on all upload endpoints

---

## 13. Standard UI Components (Built-In Defaults)

**Applied by default for all apps (no user questions needed).**

Every app generated by /make-it includes four standard UI components that provide a polished, production-ready experience out of the box. The user can customize or replace any of these after the build is completed.

**Header bar layout pattern (authenticated layout):**

```
Header Bar (h-14, border-b, bg-muted/40)
├── SidebarTrigger (expand/collapse sidebar button)
├── Breadcrumbs (auto-generated from URL path)
├── Spacer (flex-1)
├── QuickSearch (⌘K / Ctrl+K command palette)
└── ModeToggle (light/dark/system theme toggle)
```

**Component 1: Breadcrumb Navigation**

Auto-generated breadcrumbs from the current URL path. Positioned in the header bar to the right of the sidebar trigger.

- Uses `usePathname()` to parse URL segments into breadcrumb items
- SEGMENT_LABELS map for human-readable names (populated from the app's pages)
- Home icon as first breadcrumb (links to dashboard)
- ChevronRight separators between items
- Last item styled as current page (not clickable)
- UUID/ID segments auto-detected and truncated
- Kebab-case and snake_case auto-converted to Title Case
- Hidden on the dashboard/home page
- ARIA support: `aria-label="Breadcrumb"`, `aria-current="page"`
- Component: `components/breadcrumbs.tsx`

**Component 2: DataTable with Excel-Style Filters**

Reusable paginated DataTable built on TanStack React Table v8 with Excel-style column filter popovers.
The scaffold provides the complete 4-file DataTable system. These files are COPIED AS-IS from the
scaffold and MUST NOT be regenerated or simplified. Every list page in every app MUST use this
component -- no plain HTML tables, no simplified alternatives.

**4-file system (all required -- missing any file means broken features):**
- `components/data-table.tsx` -- Main container: wires TanStack models, renders table, delegates to sub-components
- `components/data-table-column-header.tsx` -- Excel-like filter popover per column: sort toggle (ArrowUp/ArrowDown/ChevronsUpDown), filter dropdown with search box, "Select All"/"Clear" buttons, checkbox list with row counts, max-height scrollable area. Uses `getFacetedRowModel()` and `getFacetedUniqueValues()` for smart value extraction.
- `components/data-table-toolbar.tsx` -- Toolbar: global search input (via `searchKey` prop), faceted filter buttons (via `filterableColumns` prop) with active-count badges, column visibility "Columns" dropdown, reset button to clear all customizations
- `components/data-table-pagination.tsx` -- Pagination: page size selector (10/20/50/100), First/Prev/Next/Last page buttons with icons, "Page X of Y" indicator, row count display

**Mandatory features (build-verify checks U06, U08, V12):**
- Excel-like column filtering with multi-select checkboxes and value counts
- Column sorting with visual direction indicators (ascending/descending/unsorted)
- Toolbar search targeting a specific column via `searchKey` prop
- Toolbar faceted filters via `filterableColumns` prop with badge showing active count
- Pagination with page size selector and navigation buttons
- Column visibility toggle (show/hide columns)
- State persistence to localStorage via `storageKey` prop (filters, sorting, visibility, page size)
- Row click callback via `onRowClick` prop

**Every column definition MUST use DataTableColumnHeader:**
```typescript
// CORRECT -- provides Excel filtering + sorting on this column
header: ({ column }) => <DataTableColumnHeader column={column} title="Status" />

// WRONG -- no filtering, no sorting, just plain text
header: "Status"
```

**Every DataTable instance MUST set these props:**
- `columns` -- with DataTableColumnHeader on every column
- `data` -- from API fetch (never hardcoded)
- `storageKey` -- unique per page (e.g., "projects-table") for state persistence
- `searchKey` -- the most-searched column ID for toolbar search
- Optional: `filterableColumns` for toolbar-level faceted filters, `onRowClick` for navigation

Dependencies: `@tanstack/react-table` v8
Every list page in the app uses this DataTable component instead of plain HTML tables.

**Component 3: Navigation Search (Command Palette)**

Quick search / command palette accessible via ⌘K (Mac) or Ctrl+K (Windows). Positioned in the header bar upper-right area.

- Trigger button with search icon and keyboard shortcut hint
- Modal dialog with search input and results list
- Fuzzy search across page titles, descriptions, and keywords
- Keyboard navigation: Arrow keys, Enter to select, Escape to close, Tab to cycle
- Grouped results by category (Navigation, Settings, Actions)
- Recent searches stored in localStorage
- Instant page navigation on selection
- NAVIGATION_ITEMS populated from the app's page list during build
- SETTINGS_ITEMS and ACTION_ITEMS populated from the app's features
- Component: `components/quick-search.tsx`

**Component 4: Theme Toggle (Light/Dark/System)**

Light/dark/system theme toggle using `next-themes`. Positioned as the rightmost item in the header bar.
The scaffold provides both files. These are COPIED AS-IS and MUST NOT be regenerated.
Build-verify check U09 verifies the toggle is wired and all pages respond to theme changes.

- Cycles through three themes: light → dark → system → light (single button click)
- Icons change per theme: Sun (light), Moon (dark), Monitor (system)
- `suppressHydrationWarning` on `<html>` and `<body>` to prevent mismatches
- `mounted` state pattern to prevent server/client rendering conflicts
- ThemeProvider with `attribute="class"`, `defaultTheme="system"`, `enableSystem`, `disableTransitionOnChange`
- Persists theme choice in localStorage (key: `"theme"`) across sessions
- Respects OS `prefers-color-scheme` preference when set to System
- oklch CSS variables for both `:root` (light) and `.dark` (dark) color schemes
- `tailwind.config.ts` MUST set `darkMode: "class"` and extend all colors via CSS variables
- Dependencies: `next-themes`
- Components: `components/theme-provider.tsx`, `components/mode-toggle.tsx`
- ThemeProvider wraps the entire app in the root layout

**CRITICAL: All pages must respond to the theme toggle (U09):**
- No hardcoded colors (hex, rgb, hsl, oklch literals) in `.tsx` page files
- All colors via CSS variables (`var(--primary)`, `var(--background)`) or Tailwind semantic classes (`bg-primary`, `text-muted-foreground`, `border-border`)
- Status badges use `color-mix(in oklch, var(--*) 15%, transparent)` for theme-aware tinting
- Inline styles MUST reference CSS variables, never literal color values
- Build-verify greps all page files for hardcoded colors -- any match is a violation

**Implementation generates:**

| Component | Files | Dependencies |
|-----------|-------|-------------|
| Breadcrumbs | `components/breadcrumbs.tsx` | lucide-react |
| DataTable | `components/data-table.tsx`, `data-table-column-header.tsx`, `data-table-toolbar.tsx`, `data-table-pagination.tsx` | @tanstack/react-table v8 |
| QuickSearch | `components/quick-search.tsx` | shadcn dialog, input, button |
| ModeToggle | `components/theme-provider.tsx`, `components/mode-toggle.tsx` | next-themes |
