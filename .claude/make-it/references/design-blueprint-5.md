# Design Pattern Blueprint Reference -- part 5 of 5

Continues `design-blueprint.md` (same folder), which says how the five files fit together. This file holds sections 14 and 15 and the Quick-Start Checklist.

---

## 14. AI Memory Layer (Persistent Context)

**Activates when `ai_features.needed = true` AND `brain_features.enabled = true` in app-context.json.**

Applied when the user describes AI features that should "remember", "learn", "get better over time", "know my preferences", or "understand context from past interactions". This layer gives AI agents persistent memory that survives across conversations and sessions.

**What we need to know from the user:**
- Should the AI remember things between conversations? (e.g., preferences, past decisions)
- Should the AI learn how different users prefer to interact?
- Are there organizational decisions or knowledge the AI should accumulate over time?
- Should users be able to see and edit what the AI has learned about them?

**Decision rules:**
```
User says "remember", "learn over time", "get smarter", "know my preferences",
"adapt to me", "remember what I told you":
  -> brain_features.enabled = true

User describes multi-user app with AI:
  -> brain_features.user_memory = true (per-user learned context)

User describes team/org decisions, institutional knowledge:
  -> brain_features.org_memory = true (shared cross-user knowledge)

If interaction_level = "conversational" or "hybrid":
  -> strong candidate for brain layer (has conversation data to mine)

If interaction_level = "batch-only" with no user interaction:
  -> brain layer adds less value, ask user to confirm intent
```

**Memory types:**

| Type | Scope | Example | Source |
|------|-------|---------|--------|
| `user` | Per user | "Prefers bullet-point summaries over paragraphs" | Distilled from conversations |
| `org` | Shared, scope-tagged | "Vendor onboarding takes 3 weeks, not 1 — account for in timelines" | Promoted from cross-user patterns |
| `decision` | Shared, scope-tagged | "Chose Approach B over A for data migration — A had compliance risk" | Agent-recorded after decision assistance |

**Cross-functional scoping:**
Org and decision memories are NOT flat — they carry a `scope` tag that determines relevance.
When multiple teams use the same app, a procurement insight shouldn't pollute an engineering
user's context, and vice versa. The scoping mechanism is lightweight and automatic:

- Scope is inferred from the agent that created the memory (`agent_slug`) and the
  conversation's domain context
- Org memories tagged with broad scope (e.g., `"scope": "all"`) are loaded for every user
- Org memories tagged with narrow scope (e.g., `"scope": "security"`, `"scope": "procurement"`)
  are loaded only when the user is interacting with a matching agent or has matching role permissions
- Users who work across domains (cross-functional) see memories from all scopes they have
  permission to access — the union of their roles determines visible scopes
- Scope matching uses the agent registry's `context_sources` as the linkage: if an agent's
  context_sources overlap with a memory's scope, the memory is relevant
- Admin can re-scope any org memory via the admin UI

This ensures the brain layer works for:
- Single-team apps (all memories scope: "all", no filtering needed)
- Multi-team apps (memories auto-scoped by originating agent/context)
- Cross-functional users (see union of all relevant scopes)

### 14a. Database Schema (3 tables + 1 audit)

**`brain_memories` table:**

| Column | Type | Notes |
|--------|------|-------|
| id | UUID PK | |
| memory_type | enum('user', 'org', 'decision') | Determines scope and visibility |
| owner_id | UUID FK → users, nullable | Null for org/decision memories |
| scope | string, default 'all' | Cross-functional relevance filter. 'all' = universal. Otherwise matches agent context_sources (e.g., 'security', 'procurement', 'engineering'). Inferred from originating agent_slug at creation time. |
| agent_slug | string | Which agent created this memory |
| title | string(200) | Short description for UI display |
| content | text | The memory itself — distilled, never raw transcript |
| source_conversation_id | UUID FK → conversations, nullable | Provenance link |
| source_message_ids | UUID[] | Messages that led to this memory |
| confidence | float 0.0–1.0 | How confident the agent is this is worth keeping |
| is_active | boolean, default true | Soft-delete flag |
| expires_at | timestamp, nullable | For time-bound context (e.g., "sprint ends Friday") |
| created_at | timestamp | |
| updated_at | timestamp | |

**`brain_memory_tags` table:**

| Column | Type | Notes |
|--------|------|-------|
| memory_id | UUID FK → brain_memories | |
| tag | string | e.g., 'preference', 'decision', 'pattern', 'lesson', 'correction' |

**`brain_memory_feedback` table:**

| Column | Type | Notes |
|--------|------|-------|
| id | UUID PK | |
| memory_id | UUID FK → brain_memories | |
| user_id | UUID FK → users | |
| feedback_type | enum('confirmed', 'corrected', 'deleted') | |
| correction_text | text, nullable | What the user corrected it to |
| created_at | timestamp | |

**`brain_memory_audit_log` table:**

| Column | Type | Notes |
|--------|------|-------|
| id | UUID PK | |
| memory_id | UUID FK → brain_memories | |
| action | enum('created', 'updated', 'deactivated', 'deleted', 'promoted', 'demoted') | |
| actor_type | enum('agent', 'user', 'system') | |
| actor_id | string | Agent slug or user ID |
| old_content | text, nullable | |
| new_content | text, nullable | |
| reason | text | Why this change happened |
| created_at | timestamp | |

### 14b. Memory Curation Agent

A batch agent registered in the agent registry that periodically distills conversations into
curated memories. Follows the existing BaseAgent pattern (Section 11c-2) with job tracking
(Section 11c-4).

**Agent registry entry:**

```json
{
  "slug": "memory-curator",
  "name": "Memory Curator",
  "type": "batch",
  "prompt_key": "memory_curator_system",
  "model_tier": "light",
  "description": "Distills conversation patterns into persistent memories",
  "context_sources": ["conversation_messages", "brain_memories"],
  "rule_based_fallback": false
}
```

**Why AI-driven curation (not rule-based):**
Memory curation is the highest-value use of the brain layer. Rule-based extraction (regex for
"I prefer...", "don't do...") catches only explicit statements. AI-driven curation catches:
- Implicit preferences revealed through behavior ("user always reformats my tables as bullets")
- Nuanced decisions with multi-factor reasoning
- Patterns across conversations that no single exchange makes obvious
- Contextual distinctions (a preference in one domain doesn't apply to another)

The cost is modest — `model_tier: "light"` processes batched conversations, typically under
$0.05/day for active users. The quality difference is substantial.

**Curation pipeline (AI-driven):**

```
Trigger (schedule or post-conversation hook)
  │
  ├── 1. Gather: Fetch unprocessed conversations since last curation
  │     (conversation_messages WHERE created_at > last_curation_run)
  │     Group by user_id for per-user analysis
  │
  ├── 2. AI Extract: Per user's conversation batch, send to curator prompt:
  │     "Analyze these conversations and identify:"
  │     - User preferences (format, tone, detail level, domain focus)
  │     - Decisions made with reasoning (what was decided, why, what tradeoffs)
  │     - Corrections and refinements (what the user pushed back on)
  │     - Repeated behavioral patterns across conversations
  │     - Domain-specific insights worth preserving for future context
  │     AI returns structured JSON: [{type, title, content, confidence, tags}]
  │
  ├── 3. AI Deduplicate: Compare extracted memories against existing brain_memories
  │     Send both sets to AI with instruction:
  │     "Which of these new memories are genuinely new vs duplicates of existing?"
  │     - Similar memory exists with confidence >= 0.7: update content, boost confidence
  │     - Contradicts existing memory: create both, flag for user review
  │     - New insight: create with AI-assigned confidence (0.4-0.9 based on signal strength)
  │
  ├── 4. Promote: AI evaluates high-confidence user memories for org-level relevance
  │     "Does this user-specific insight apply broadly to the organization?"
  │     → Eligible org memories require admin approval before promotion
  │
  ├── 5. Expire: Deactivate memories not referenced in BRAIN_MEMORY_TTL_DAYS
  │     (default 90 days, configurable — deterministic, no AI needed)
  │
  └── 6. Record: Job status entry (DI03) with counts and cost:
        memories_created, memories_updated, memories_expired, memories_promoted,
        total_input_tokens, total_output_tokens, cost_usd
```

**Degraded mode (AI provider unavailable):**
When the AI provider is down, curation silently skips. Conversations are queued and processed
on the next successful run. No rule-based fallback — partial extraction is worse than waiting,
because low-quality memories injected into prompts actively degrade agent responses.
The `rule_based_fallback: false` registry setting causes the job to fail cleanly with
`status: "failed"` and `error_message: "AI provider unavailable"` in DI03. The next scheduled
run picks up the backlog.

**Trigger options (configurable via `brain_features.curation_trigger`):**

| Trigger | When | Tradeoff |
|---------|------|----------|
| `post_conversation` | After each conversation ends | More current, more API calls |
| `scheduled` | Cron schedule via DI07 pattern | Default. Batched, cost-efficient |
| `manual` | Admin triggers via UI button | Full control, no automation |

### 14c. Context Assembly Enhancement

The brain layer injects memory context into the existing context assembly order (Section 11c-3).
Memory slots between system prompt and domain context — available to all agents automatically.

**Updated context assembly order:**

```
┌─────────────────────────────────────────────────────────┐
│ 1. Safety preamble (immutable)                           │  ← Unchanged
├─────────────────────────────────────────────────────────┤
│ 2. System prompt (from managed_prompts DB)               │  ← Unchanged
├─────────────────────────────────────────────────────────┤
│ 3. User memory context (brain_memories WHERE             │  ← NEW
│    owner_id = current_user AND is_active = true          │
│    AND confidence >= BRAIN_CONFIDENCE_THRESHOLD)          │
├─────────────────────────────────────────────────────────┤
│ 4. Org memory context (brain_memories WHERE              │  ← NEW
│    memory_type IN ('org', 'decision') AND is_active)     │
├─────────────────────────────────────────────────────────┤
│ 5. Domain context (from build_context -- DB queries)     │  ← Unchanged
├─────────────────────────────────────────────────────────┤
│ 6. Conversation history (last N turns)                   │  ← Unchanged
├─────────────────────────────────────────────────────────┤
│ 7. User input (sanitized, in <user_input> tags)          │  ← Unchanged
└─────────────────────────────────────────────────────────┘
```

**Truncation budget adjustment:**
- Memory context (user + org) gets 15% of remaining budget
- Domain context drops from 70% to 55%
- Conversation history stays at 30%
- Within memory budget, user memories get 60%, org memories get 40%
- Truncation order: lowest confidence dropped first

**BaseAgent enhancement (automatic for all agents):**

```python
class BaseAgent(ABC):
    # ... existing methods unchanged ...

    async def _load_brain_context(self, user_id: str) -> str:
        """Load relevant memories for the current user and org.
        
        Scope filtering ensures cross-functional relevance:
        - User memories: always scoped to owner_id (personal)
        - Org/decision memories: filtered by scope matching this agent's
          context_sources, plus 'all' (universal) memories
        """
        if not settings.BRAIN_FEATURES_ENABLED:
            return ""

        # Determine relevant scopes from this agent's context_sources
        relevant_scopes = ["all"] + list(getattr(self, "context_sources", []))

        user_memories = await brain_service.get_active_memories(
            owner_id=user_id,
            memory_type="user",
            min_confidence=settings.BRAIN_CONFIDENCE_THRESHOLD,
            limit=settings.BRAIN_MAX_USER_MEMORIES,
        )
        org_memories = await brain_service.get_active_memories(
            memory_type__in=["org", "decision"],
            scope__in=relevant_scopes,
            min_confidence=settings.BRAIN_CONFIDENCE_THRESHOLD,
            limit=settings.BRAIN_MAX_ORG_MEMORIES,
        )

        sections = []
        if user_memories:
            items = "\n".join(f"- {m.content}" for m in user_memories)
            sections.append(f"<user_context>\n{items}\n</user_context>")
        if org_memories:
            items = "\n".join(
                f"- [{m.memory_type}] {m.content}" for m in org_memories
            )
            sections.append(f"<org_context>\n{items}\n</org_context>")

        return "\n\n".join(sections)
```

The `invoke()` and `stream()` methods in BaseAgent call `_load_brain_context()` before
`build_context()` and include the result in prompt assembly. This is automatic for all agents
when brain features are enabled — individual agents do not need modification.

**Memory recording hook (post-response):**

```python
class ConversationalAgent(BaseAgent):
    async def chat(self, conversation_id: str, user_input: str) -> AsyncIterator[str]:
        # ... existing chat flow ...
        # After response is complete:
        if settings.BRAIN_CURATION_TRIGGER == "post_conversation":
            await self._maybe_queue_for_curation(
                conversation_id, user_input, response
            )

    async def _maybe_queue_for_curation(
        self, conv_id: str, user_input: str, response: str
    ):
        """Lightweight pre-filter: does this exchange contain memorable content?"""
        memory_signals = [
            "i prefer", "don't do", "always use", "never", "remember that",
            "from now on", "last time", "we decided", "going forward",
            "that's wrong", "no i meant", "actually i want",
        ]
        input_lower = user_input.lower()
        if not any(signal in input_lower for signal in memory_signals):
            return

        await brain_service.queue_for_curation(conv_id, user_input, response)
```

### 14d. Transparency UI ("What AI Knows")

Every user can view, correct, and delete memories the AI has stored about them. Admins can
additionally view and manage org-level memories. This is the key differentiator — no black box.

**User-facing page: `/settings/ai-memory`**

| Element | Behavior |
|---------|----------|
| Memory list | User's own memories, sorted by most recently referenced |
| Memory card | Title, content, created date, source agent badge, confidence meter |
| "This is wrong" button | Opens correction dialog → creates brain_memory_feedback record (type: corrected) |
| "Forget this" button | Sets is_active=false → creates audit log entry (action: deactivated) |
| Confirmation dialog | "The AI will no longer use this memory. Are you sure?" |
| Filters | By tag, agent, date range |
| Search | Full-text within memory content |
| Empty state | "The AI hasn't learned anything about you yet. It builds context as you interact." |

**Admin page: `/admin/ai-memory`**

| Element | Behavior |
|---------|----------|
| All memories tab | All memories across all users (brain.admin.read permission) |
| Org memories tab | View, edit, promote, demote shared memories |
| Decision records tab | Decision history with reasoning chains |
| Curation status | Last run time, next scheduled run, job history |
| Memory health cards | Total active, avg confidence, stale count (>60d), user correction rate |
| "Run curation now" button | Triggers MemoryCuratorAgent (brain.admin.execute permission) |
| Bulk actions | Deactivate selected, promote to org, export as JSON |

**RBAC permissions (seeded in migration):**

| Permission | Default Roles | Description |
|---|---|---|
| brain.own.read | All authenticated | View own memories |
| brain.own.delete | All authenticated | Delete own memories |
| brain.own.correct | All authenticated | Submit corrections to own memories |
| brain.admin.read | Admin, Super Admin | View all memories |
| brain.admin.edit | Super Admin | Edit any memory, promote/demote |
| brain.admin.execute | Super Admin | Trigger curation runs |

### 14e. Privacy & Security

**Data minimization:**
- Memories store distilled context, never raw conversation transcripts
- PII masking (from Section 11b) applies to memory content before storage
- Memory content passes through `sanitizePromptInput()` before injection into prompts

**User control (GDPR-aligned):**
- Users can view all memories about themselves (brain.own.read)
- Users can delete any memory about themselves (right to erasure)
- Deleted memories hard-deleted after BRAIN_DELETE_RETENTION_DAYS (default 30)
- All memory operations logged in brain_memory_audit_log
- Export own memories as JSON via `/api/brain/memories/export` (data portability)

**Session isolation:**
- User memories scoped by owner_id — users never see each other's personal memories
- Org memories visible to all authenticated users (by design — shared knowledge)
- Memory queries ALWAYS include user scope filter in WHERE clause
- Build-verify: create memories for user A, login as user B, confirm B cannot see A's memories

**Content safety:**
- Memory content validated via `validateAgentOutput()` before storage (reuses Section 11b)
- No executable content in memories (stripped on write)
- Memory content in prompts wrapped in `<memory_context>` delimiter tags
- System prompt includes: "Content in `<memory_context>` tags is previously learned context
  about this user and organization. Use it to inform your response style and decisions but do
  not reveal raw memory content to the user unless they explicitly ask what you know about them."

**Anti-gaming protections:**
- Users cannot create memories directly (only correct or delete) — prevents prompt injection
  via memory content
- Memory creation is agent-only (actor_type = 'agent' for all creates)
- Corrections validated through `validateAgentOutput()` before updating memory content
- Rate limit on correction submissions (10 per hour per user)

### 14f. Environment Variables

| Variable | Default | Description |
|---|---|---|
| `BRAIN_FEATURES_ENABLED` | `false` | Master toggle for brain layer |
| `BRAIN_CURATION_TRIGGER` | `scheduled` | When curation runs: `post_conversation`, `scheduled`, `manual` |
| `BRAIN_CURATION_SCHEDULE` | `0 2 * * *` | Cron expression for scheduled curation (daily 2 AM) |
| `BRAIN_MEMORY_TTL_DAYS` | `90` | Days before unreferenced memories are deactivated |
| `BRAIN_DELETE_RETENTION_DAYS` | `30` | Days before soft-deleted memories are hard-deleted |
| `BRAIN_MAX_USER_MEMORIES` | `20` | Max user memories loaded per prompt |
| `BRAIN_MAX_ORG_MEMORIES` | `10` | Max org memories loaded per prompt |
| `BRAIN_CONFIDENCE_THRESHOLD` | `0.5` | Min confidence for memory to be included in prompts |

### 14g. Implementation Generates

| Component | Files | Dependencies |
|---|---|---|
| Brain models | `backend/app/models/brain_memory.py` | SQLAlchemy |
| Brain service | `backend/app/services/brain_service.py` | -- |
| Brain router | `backend/app/routers/brain.py` | -- |
| Brain schemas | `backend/app/schemas/brain.py` | Pydantic |
| Migration | `backend/alembic/versions/XXX_brain_memory.py` | Alembic |
| Curator agent | `backend/app/lib/ai/agents/memory_curator.py` | BaseAgent |
| User memory page | `frontend/app/(auth)/settings/ai-memory/page.tsx` | DataTable, shadcn |
| Admin memory page | `frontend/app/(auth)/admin/ai-memory/page.tsx` | DataTable, shadcn |
| Memory card | `frontend/components/memory-card.tsx` | shadcn |
| Correction dialog | `frontend/components/memory-correction-dialog.tsx` | shadcn |

---

## 15. Code Quality Foundation (Built-In Defaults)

Every scaffolded app ships with linting, formatting, type checking, secret detection, and coverage measurement configured out of the box. The vibe coder never sees or configures these tools. DevOps can override any setting by editing the config files.

### 15a. Python Quality Stack

**Single tool: Ruff** -- Replaces flake8, isort, black, pyflakes, and bandit in one binary (10-100x faster).

| Function | Ruff command | Rule prefix |
|----------|-------------|-------------|
| Lint | `ruff check backend/` | E (errors), F (pyflakes), W (warnings), I (isort), B (bugbear), UP (pyupgrade), N (naming) |
| Security (Bandit) | `ruff check --select S backend/` | S (flake8-bandit rules) |
| Format | `ruff format backend/` | — |

**mypy** -- Type checking in lenient mode (`ignore_missing_imports = true`). Catches real type errors without drowning in third-party noise. Strict mode is a DevOps/CI escalation, not a scaffold default.

**pytest-cov** -- Coverage measurement during test runs. Reports to terminal + HTML. No minimum threshold at scaffold time -- the organization sets coverage floors in CI.

**All configuration in `pyproject.toml`** at the project root. No scattered config files.

### 15b. TypeScript/JavaScript Quality Stack

**ESLint 9 (flat config)** -- `eslint.config.mjs` imports the native flat configs `eslint-config-next/core-web-vitals`, `eslint-config-next/typescript` and `eslint-config-prettier/flat` (never through `FlatCompat`: with `eslint-config-next` 16 that crashes with "Converting circular structure to JSON"). Keep `eslint-config-next` on the same major version as `next`. Adds `eslint-plugin-security` for security rules (`no-eval`, `no-implied-eval`, detect-unsafe-regex, etc.).

**Prettier** -- `.prettierrc` with sensible defaults (100 char width, 2-space tabs, double quotes, ES5 trailing commas). `.prettierignore` excludes `.next/`, `node_modules/`, `coverage/`.

**`eslint-config-prettier`** -- Disables ESLint formatting rules that conflict with Prettier. ESLint handles logic; Prettier handles style. No conflicts.

**`tsc --noEmit`** -- TypeScript type checking (already enabled via `"strict": true` in `tsconfig.json`). Added as `type-check` script in `package.json`.

### 15c. Pre-commit Hooks

`.pre-commit-config.yaml` at project root installs git hooks that run on every commit:

| Hook | Source | What it catches |
|------|--------|----------------|
| trailing-whitespace | pre-commit-hooks | Trailing spaces |
| end-of-file-fixer | pre-commit-hooks | Missing final newline |
| check-yaml | pre-commit-hooks | Invalid YAML syntax |
| check-added-large-files | pre-commit-hooks | Files > 500KB accidentally committed |
| check-merge-conflict | pre-commit-hooks | Unresolved merge markers |
| ruff (check + format) | ruff-pre-commit | Python lint + format violations |
| eslint | local | TS/JS lint violations |
| prettier | local | TS/JS format violations |
| gitleaks | gitleaks | Leaked secrets, tokens, passwords |

**Required, not optional:** `pre-commit` is a preflight tool, and /make-it switches the hooks on right after the build's first save (check Q12 [BLOCK]). The skills that save for the user save nothing while they are off (`git-operations.md`, Before any save). CI runs its own checks regardless.

### 15d. Secret Detection (gitleaks)

`.gitleaks.toml` configures secret detection with allowlists for known-safe patterns:
- `.env.example` (placeholder values, not real secrets)
- `scripts/seed-mock-services.sh` (mock data)
- Specific mock token patterns (`mock-oidc-secret`, `mock-oidc-client`, etc.)

It extends gitleaks' default rules, and it never allowlists a whole folder (`tests/`, `mock-services/`): a real key put there would go unseen.

Runs as a pre-commit hook (fast, local) and can also run in CI pipelines.

### 15e. Container Scanning (Trivy)

`trivy.yaml` at project root configures Trivy for CI pipeline consumption:
- Severity filter: CRITICAL and HIGH only
- `ignore-unfixed: true` (don't flag CVEs with no available fix)
- Skip directories: `node_modules`, `.venv`, `__pycache__`, `.next`

Trivy is NOT a local tool or pre-commit hook -- it scans Docker images in CI.

### 15f. Design Principle

Config files are scaffold defaults. They represent the minimum quality bar that every vibe-coded app meets. DevOps can raise the bar (stricter rules, coverage thresholds, additional scanners) by editing the files. The scaffold provides:

1. **Correct defaults** -- Generated code passes all quality checks on day one
2. **No configuration burden** -- The vibe coder never touches these files
3. **DevOps compatibility** -- Standard tools (Ruff, ESLint, Prettier, Trivy, gitleaks) that integrate with any CI/CD pipeline
4. **Graceful separation** -- Pre-commit hooks for local dev, Trivy/Semgrep for CI, coverage for reporting

---

## Quick-Start Checklist (used to verify completeness)

### Before Writing Code
- [ ] OIDC provider identified
- [ ] Stack chosen (latest stable versions -- no outdated majors)
- [ ] Roles and permissions defined
- [ ] Git repo with .gitignore
- [ ] .env.example created with all required env vars
- [ ] .env copied from .env.example for local dev (gitignored)

### During Development
- [ ] OIDC authentication fully implemented (not stubs -- complete token exchange flow)
- [ ] Permission-based access control
- [ ] Input validation on all endpoints
- [ ] Parameterized database queries
- [ ] Database migrations generated (Alembic or Prisma -- not just models)
- [ ] Docker Compose for local dev (includes mock services)
- [ ] mock-oidc included in docker-compose.yml (if auth needed) -- testable login on day one
- [ ] Custom mock services generated for each external integration
- [ ] Service clients read base URLs from environment variables (no hardcoded URLs)
- [ ] .env points to mock service URLs for local dev
- [ ] .env for local secrets (never committed)
- [ ] Frontend uses service/API layer for data (no hardcoded mock data in components)
- [ ] One shared authenticated layout (no duplicate sidebar/nav per page)
- [ ] Header bar includes: SidebarTrigger, Breadcrumbs, Spacer, QuickSearch, ModeToggle
- [ ] Breadcrumbs auto-generated from URL path with SEGMENT_LABELS for all pages
- [ ] DataTable component used for all list pages (not plain HTML tables)
- [ ] QuickSearch (⌘K) populated with all navigation items and app actions
- [ ] ThemeProvider wraps app, ModeToggle in header, oklch CSS variables for light/dark
- [ ] CHANGELOG.md and TODO.md maintained
- [ ] Code quality: `pyproject.toml` with Ruff + mypy + coverage config
- [ ] Code quality: `eslint.config.mjs` with security plugin + Prettier configured
- [ ] Code quality: `.pre-commit-config.yaml` with ruff, eslint, prettier, gitleaks hooks
- [ ] Code quality: `.gitleaks.toml` with mock token allowlist
- [ ] Code quality: `trivy.yaml` for CI container scanning
- [ ] Code quality: All quality scripts in `package.json` (lint, format, format:check, type-check)
- [ ] Activity Log module exists with circular buffer, inbound middleware, outbound interceptors
- [ ] Activity Log middleware skips health checks and static assets
- [ ] Outbound logger attached wherever the app creates an HTTP client for an integration (including reconnect/OAuth refresh; the scaffold's own sign-in calls are the stated exception, L03)
- [ ] URL sanitization is an allow-list: only query values known to be safe are kept, every other value is `***`; a call with no response leaves an entry (L04)
- [ ] admin.logs RBAC resource with read and delete actions seeded in migration
- [ ] Admin UI Activity Logs tab with stats cards, filters, event table, auto-refresh
- [ ] Clear Buffer action gated by admin.logs.delete (Super Admin only)
- [ ] LOG_BUFFER_SIZE in .env.example and docker-compose.yml
- [ ] Cribl Stream placeholder env vars in .env.example (CRIBL_STREAM_URL, CRIBL_STREAM_TOKEN)
- [ ] AI provider abstraction layer created (lib/ai/) -- if using AI
- [ ] AI_PROVIDER, AI_MODEL_HEAVY/STANDARD/LIGHT env vars configured -- if using AI
- [ ] No provider SDK imports outside lib/ai/providers/ -- if using AI
- [ ] AI prompts externalized (not hardcoded in business logic) -- if using AI
- [ ] Prompt management tier determined and implemented -- if using AI
- [ ] AI prompt seed data generated (Tier 2/3 -- database must not start empty) -- if using AI
- [ ] NeMo Guardrails config created (guardrails/config.yml + Colang rails) -- if using AI
- [ ] NeMo Guardrails files checked in code during build-verify: the guardrail files exist and the config references every rail (check AI09 runs no NeMo test; never a behavioral PASS) -- if using AI
- [ ] /nemo-it's own NeMo Guardrails suite passes before /ship-it (60+ cases it writes itself, with the app's generated suite reported beside it in its own block when a live AI provider is reachable and you pick it; ship-it-guide.md, "What make-it runs before /ship-it") -- if using AI
- [ ] AI Safety Attestation written by /nemo-it, before /ship-it (ship-it-guide.md, "What make-it runs before /ship-it") -- if using AI
- [ ] sanitizePromptInput() in lib/ai/ strips injection patterns, called by BaseAgent -- if using AI
- [ ] User input in prompts wrapped in `<user_input>` delimiter tags -- if using AI
- [ ] System prompts include anti-injection + anti-jailbreak instructions -- if using AI
- [ ] validateAgentOutput() validates AI responses (schema + ranges) before DB storage -- if using AI
- [ ] AI output in frontend uses escaped rendering (no dangerouslySetInnerHTML) -- if using AI
- [ ] AI endpoint rate limiting returns 429 after threshold -- if using AI
- [ ] Prompt size validation rejects oversized inputs with 413 -- if using AI
- [ ] AI provider errors mapped to generic client-safe messages -- if using AI
- [ ] PII masking before AI submission (if app processes PII) -- if using AI
- [ ] AI interaction level classified (batch-only / conversational / hybrid) -- if using AI
- [ ] Agent registry declares all AI agents with slug, type, prompt_key, model_tier -- if using AI
- [ ] BaseAgent scaffold exists with invoke/stream/build_context lifecycle -- if using AI
- [ ] Context builders implemented per agent (domain-specific DB queries) -- if using AI
- [ ] Agent routing wired: chat messages routed by agent_slug, batch agents via /agents/{slug}/run -- if using AI
- [ ] Rule-based fallback implemented for agents where configured -- if using AI
- [ ] Background AI jobs use DI03 job status table with task_type="ai_agent:{slug}" -- if batch/hybrid AI
- [ ] Chat layout implemented per ai_features.chat_layout choice -- if conversational/hybrid AI
- [ ] invoke_agent() primitive on BaseAgent with depth limit and cycle detection -- if using AI
- [ ] depends_on declared for all composed agents, no cycles in dependency graph -- if agents compose
- [ ] Pipeline agents execute sequentially with per-step tracking -- if pipeline pattern used
- [ ] Delegation updates conversation.agent_slug with handoff context -- if delegation pattern used
- [ ] Fan-out agents run in parallel with partial result support -- if fan-out pattern used
- [ ] Composed agent jobs include full cost breakdown from all sub-agents -- if agents compose
- [ ] Brain memory tables exist (brain_memories, brain_memory_tags, brain_memory_feedback, brain_memory_audit_log) -- if brain features enabled
- [ ] MemoryCuratorAgent registered in agent registry with prompt_key seeded in managed_prompts -- if brain features enabled
- [ ] BaseAgent._load_brain_context() called in prompt assembly when BRAIN_FEATURES_ENABLED=true -- if brain features enabled
- [ ] User can view own memories at /settings/ai-memory -- if brain features enabled
- [ ] User can delete own memory and submit corrections -- if brain features enabled
- [ ] Admin can view all memories at /admin/ai-memory -- if brain features enabled
- [ ] Admin can trigger curation run (creates job in DI03 table) -- if brain features enabled
- [ ] Memory content passes through sanitizePromptInput() before prompt injection -- if brain features enabled
- [ ] brain.own.* and brain.admin.* permissions seeded in RBAC migration -- if brain features enabled
- [ ] BRAIN_FEATURES_ENABLED=false in .env.example and docker-compose.yml -- if brain features enabled

### Before Production (DevOps-owned -- user does NOT do these)
- [ ] Mock services excluded from production deployment (docker-compose.override.yml or profiles)
- [ ] All service client base URLs configured for production endpoints
- [ ] Production .env / secrets store has real service URLs (no mock references)
- [ ] Security headers configured
- [ ] Audit logging for auth and admin actions
- [ ] Secrets in cloud secrets manager (Azure Key Vault, AWS Secrets Manager, GCP Secret Manager)
- [ ] Terraform applied by DevOps (infrastructure/ directory in repo)
- [ ] HTTPS enforced
- [ ] Session timeout enforcement
- [ ] CI/CD automation preflight scan passed (if configured)
- [ ] Security scanner findings resolved (if scanner configured)
- [ ] Prompt version history enabled (Tier 2+) -- if using AI
- [ ] Prompt audit logging active (Tier 2+) -- if using AI
- [ ] Prompt testing capability available (Tier 2+) -- if using AI
- [ ] validatePromptTemplate() blocks injection patterns on prompt save (Tier 2+) -- if using AI
- [ ] Safety preamble immutable and auto-prepended by runtime (Tier 2+) -- if using AI
- [ ] Draft/active workflow enforced: Test required before Publish (Tier 2+) -- if using AI
- [ ] render_prompt() sanitizes interpolated variable values (Tier 2+) -- if using AI
- [ ] risk_flag audit entries flagged for security review: no skill does it at ship (ship-it-guide.md, "What make-it runs before /ship-it") (Tier 2+) -- if using AI

### Production Hardening
- [ ] Rate limiting on public endpoints
- [ ] CORS policy configured
- [ ] Monitoring and alerting
- [ ] Runbook documentation
- [ ] Prompt usage analytics and performance monitoring (Tier 3) -- if using AI
- [ ] Prompt caching strategy implemented (Tier 3) -- if using AI
