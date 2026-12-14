# Design Pattern Blueprint Reference -- part 3 of 5

Continues `design-blueprint.md` (same folder), which says how the five files fit together. This file holds sections 11c-3 to 12 (the rest of section 11c, from 11c-3 to 11c-8, then section 12).

---

### 11c-3. Context Builder Pattern

Each agent's `build_context()` gathers domain-specific data to feed into the AI prompt.
This is the primary customization point per app -- the scaffold provides the structure,
the Build phase fills in the domain queries.

**Context assembly order (full prompt composition):**

```
┌─────────────────────────────────────────────────────────┐
│ 1. Safety preamble (immutable, from Section 10a)        │  ← Never truncated
├─────────────────────────────────────────────────────────┤
│ 2. System prompt (from managed_prompts DB, per agent)   │  ← Never truncated
├─────────────────────────────────────────────────────────┤
│ 3. Domain context (from build_context -- DB queries,    │  ← Truncated FIRST
│    document content, external API data)                 │     when budget exceeded
├─────────────────────────────────────────────────────────┤
│ 4. Conversation history (conversational agents only --  │  ← Truncated SECOND
│    last N turns from conversation_messages)             │     (oldest messages dropped)
├─────────────────────────────────────────────────────────┤
│ 5. User input (sanitized, in <user_input> tags)         │  ← Never truncated
└─────────────────────────────────────────────────────────┘
```

**Truncation strategy (when total exceeds AI_MAX_PROMPT_CHARS):**
1. Calculate budget: total - (preamble + system_prompt + user_input) = remaining for context + history
2. Allocate 70% of remaining to domain context, 30% to conversation history
3. If domain context exceeds its budget, truncate least-important sections (agent decides priority)
4. If history exceeds its budget, drop oldest messages first (keep most recent turns)
5. Never truncate preamble, system prompt, or user input

**Domain context examples (from real apps):**

| App Type | Agent | Context Sources | Data Gathered |
|----------|-------|-----------------|---------------|
| Security audit | Security Architect | repos, vulns, findings | Repo metadata, CVE list, severity counts, architecture patterns |
| Finance | Spend Analyst | vendors, contracts, invoices | Vendor profiles, contract terms, spend by fiscal year |
| IT portfolio | App Rationalizer | applications, usage, costs | App metadata, sign-in trends, annual cost, risk scores |
| Shadow IT | SaaS Detector | emails, expenses, vendors | Email signals, expense line items, vendor catalog |

Context builders query the app's own database tables. The `context_sources` field in the
agent registry documents which tables/APIs are accessed, making the data flow auditable.

### 11c-4. Background Job Tracking (Batch Agents)

Batch agents (type="batch") process data in bulk -- enriching vendors, scoring applications,
extracting contracts. These operations can take minutes and need lifecycle tracking.

**Reuse DI03 job status table** (Section 12d Data Integration). No separate ai_jobs table.
The `task_type` column distinguishes AI jobs: `"ai_agent:{slug}"`.

**AI-specific data in `result_data` JSON:**

```json
{
  "agent_slug": "vendor-enrichment",
  "model_used": "claude-sonnet-4-20250514",
  "total_input_tokens": 45200,
  "total_output_tokens": 12800,
  "cost_usd": 0.34,
  "items_processed": 47,
  "items_succeeded": 45,
  "items_failed": 2,
  "failed_items": [
    {"id": "vendor-123", "error": "Insufficient data for enrichment"},
    {"id": "vendor-456", "error": "Context exceeded token limit"}
  ]
}
```

**Batch processing pattern:** Agents that process multiple items commit results per-item
(DI03 batch pattern from F15), report per-item progress (F16), and track per-item failures
(F17). A single bad item never aborts the entire batch.

**Job status page (DI04):** AI agent jobs appear alongside data integration jobs. The agent
name is a filterable column. Token usage and cost are visible for AI jobs.

### 11c-5. Agent Routing

**Conversational agents** are routed via the `agent_slug` field on the `conversations` table
(defined in AI12). The chat endpoint flow:

```
POST /api/ai/conversations/{id}/messages
  │
  ├── Look up conversation → get agent_slug
  ├── Look up agent class from registry
  ├── agent.build_context(conversation_id=id)
  ├── agent.stream(user_input)
  │   └── SSE stream tokens to client (AI11)
  ├── Store complete response in conversation_messages
  └── Return
```

When creating a new conversation, the frontend passes the desired `agent_slug`:
```
POST /api/ai/conversations
  Body: { "agent_slug": "security-architect" }
```

**Batch agents** use a separate endpoint:

```
POST /api/ai/agents/{slug}/run
  Body: { "params": { ... } }  // Agent-specific parameters
  │
  ├── Look up agent class from registry (404 if unknown)
  ├── Validate params
  ├── agent.create_job(user_id, params)
  ├── Launch agent.run_batch() as background task
  └── Return { "job_id": "..." }

GET /api/ai/agents/{slug}/jobs
  └── List jobs for this agent (filtered by current user)
```

### 11c-6. Rule-Based Fallback

When the AI provider is unavailable (network error, rate limit, misconfiguration), agents
with `rule_based_fallback: true` can return useful responses without AI.

**Conversational agents in fallback mode:**
- Return a system message: "AI is temporarily unavailable. Please try again shortly."
- Do NOT store a conversation_message (the failed attempt is invisible to the user)
- The chat panel shows a retry button

**Batch agents in fallback mode:**
- Apply deterministic analysis: threshold-based scoring, keyword matching, rule engines
- Mark the job as `status: "completed_without_ai"` in the job status table
- Include a note in result_data: `"ai_fallback": true, "fallback_reason": "Provider unreachable"`
- The job status page shows a badge indicating the result used fallback logic

**Example -- Tailspend Recommendation Agent fallback:**
```python
async def fallback(self, contract_data: str, **kwargs) -> str:
    # Deterministic rules when AI unavailable
    contract = json.loads(contract_data)
    if contract["annual_cost"] < 5000:
        return json.dumps({"recommendation": "ELIMINATE", "confidence": 0.7,
                           "reason": "Below $5k threshold -- likely shadow IT"})
    if contract["similar_vendors_count"] > 2:
        return json.dumps({"recommendation": "CONSOLIDATE", "confidence": 0.6,
                           "reason": f"{contract['similar_vendors_count']} similar vendors detected"})
    return json.dumps({"recommendation": "REVIEW", "confidence": 0.3,
                       "reason": "Insufficient signals for automated recommendation"})
```

Fallback is declared per agent in the registry, not globally. Not all agents need it --
some are better off returning an error than a low-confidence deterministic result.

### 11c-7. Chat UI Layout

When `ai_interaction_level` is `"conversational"` or `"hybrid"`, the app needs a chat
interface. The layout choice determines WHERE the chat lives.

**Record in app-context.json as `ai_features.chat_layout`:**

| Layout | Description | When to use |
|--------|-------------|-------------|
| `dedicated` | Full-page chat at `/ai/chat` or `/assistant` with conversation sidebar | Chat is a primary feature -- users spend significant time in conversation |
| `embedded` | Slide-out panel on domain pages (e.g., vendor detail has an AI assistant panel) | Chat supports specific workflows -- context is page-scoped |
| `both` | Dedicated page + embedded panels on key domain pages | Chat is both a primary feature and a contextual tool |

The chat panel components (AI13) work in both layouts. The difference is routing and
how the `agent_slug` is determined:
- **Dedicated:** User selects an agent or the app has a single default agent
- **Embedded:** The page determines the agent (vendor detail → vendor analyst agent)

**Implementation generates:**
- Agent registry module (lib/ai/agents/)
- BaseAgent abstract class with full lifecycle
- Concrete agent subclasses (one per registered agent)
- Context builder per agent (domain-specific DB queries)
- Agent routing: chat endpoint agent_slug lookup + batch agent endpoint
- Background job tracking wired to DI03 table (for batch agents)
- Rule-based fallback methods (for agents with fallback: true)
- Chat layout per ai_features.chat_layout choice

### 11c-8. Agent Composition & Orchestration

Agents can operate independently OR compose together. Four patterns, from simplest to most
complex. Each pattern builds on the `invoke_agent()` primitive.

**Agent schema addition -- `depends_on` (optional):**

```json
{
  "slug": "full-analysis",
  "name": "Full Analysis",
  "type": "batch",
  "prompt_key": "full_analysis_system",
  "model_tier": "standard",
  "depends_on": ["risk-scorer", "cost-analyzer", "compliance-checker"],
  "context_sources": ["applications", "costs", "policies"],
  "rule_based_fallback": false
}
```

The `depends_on` array documents which agents this agent calls. It is declarative only --
the actual calls happen in code via `invoke_agent()`. Purpose: makes the dependency graph
visible in app-context.json without reading code, enables cycle detection at design time,
and allows build-verify to validate that all dependencies exist in the registry.

#### 11c-8a. invoke_agent() Primitive

BaseAgent provides a helper to call any other agent through the registry. This is the
foundation for all composition patterns.

```python
class BaseAgent(ABC):
    # ... existing methods ...

    _composition_depth: int = 0
    _composition_visited: set[str] = set()
    _composition_usage: dict = {}  # rolled-up token/cost tracking

    async def invoke_agent(self, slug: str, input: str, **context_params) -> str:
        """Call another agent through the registry. Tracks depth, prevents loops, rolls up cost."""
        max_depth = settings.AI_MAX_COMPOSITION_DEPTH  # default: 5
        if self._composition_depth >= max_depth:
            raise CompositionDepthExceeded(
                f"Agent composition depth {self._composition_depth} exceeds max {max_depth}"
            )
        if slug in self._composition_visited:
            raise CompositionCycleDetected(
                f"Cycle detected: {slug} already in call chain {self._composition_visited}"
            )

        agent = get_agent(slug)
        # Propagate composition tracking to child
        agent._composition_depth = self._composition_depth + 1
        agent._composition_visited = self._composition_visited | {self.slug}

        result = await agent.invoke(input, **context_params)

        # Roll up usage stats to parent
        self._composition_usage[slug] = {
            "input_tokens": agent._usage.total_input_tokens,
            "output_tokens": agent._usage.total_output_tokens,
            "cost_usd": agent._usage.total_cost_usd,
            "model_used": agent._last_model,
        }

        return result

    def get_total_composition_cost(self) -> dict:
        """Sum all nested agent costs including self."""
        total_input = self._usage.total_input_tokens
        total_output = self._usage.total_output_tokens
        total_cost = self._usage.total_cost_usd
        for slug, usage in self._composition_usage.items():
            total_input += usage["input_tokens"]
            total_output += usage["output_tokens"]
            total_cost += usage["cost_usd"]
        return {
            "total_input_tokens": total_input,
            "total_output_tokens": total_output,
            "total_cost_usd": total_cost,
            "agents_called": list(self._composition_usage.keys()),
            "breakdown": self._composition_usage,
        }
```

**Safety guarantees:**
- **Depth limit:** Default 5 (configurable via `AI_MAX_COMPOSITION_DEPTH`). Prevents runaway chains.
- **Cycle detection:** Visited set tracks every slug in the current call chain. Agent A calling Agent B calling Agent A raises `CompositionCycleDetected`.
- **Cost rollup:** Parent agent accumulates token/cost data from all children. Job `result_data` includes the full breakdown.

#### 11c-8b. Pipeline Pattern (Sequential Orchestration)

Agent A's output feeds into Agent B's input, which feeds into Agent C. Sequential chain
where each step transforms or enriches the data.

```python
class PipelineAgent(BatchAgent):
    """Executes a sequence of agents, each feeding into the next."""
    pipeline_slugs: list[str]  # e.g., ["extract", "classify", "recommend"]

    async def build_context(self, **kwargs) -> str:
        """Pipeline agents build context for the first step only."""
        return await self._build_initial_context(**kwargs)

    async def invoke(self, input: str, **context_params) -> str:
        result = input
        step_results = []

        for i, slug in enumerate(self.pipeline_slugs):
            try:
                result = await self.invoke_agent(slug, result, **context_params)
                step_results.append({"step": i, "agent": slug, "status": "completed"})
            except Exception as e:
                step_results.append({"step": i, "agent": slug, "status": "failed", "error": str(e)})
                if self.rule_based_fallback:
                    return await self.fallback(input, step_results=step_results, **context_params)
                raise PipelineStepFailed(slug, i, e)

        self._pipeline_results = step_results
        return result
```

**When to use:** Data flows linearly through stages. Example: Extract text from PDF →
Classify document type → Score risk → Generate recommendation.

**Job tracking:** Pipeline batch agents create one parent job. Each pipeline step updates
progress. `result_data` includes `step_results` array showing what each agent produced.

#### 11c-8c. Delegation Pattern (Conversational Handoff)

A conversational agent recognizes it can't handle a request and hands off to a specialist
agent -- mid-conversation, with context preserved.

```python
class DelegatingAgent(ConversationalAgent):
    """Conversational agent that can delegate to specialists."""
    delegation_map: dict[str, str]  # condition_key -> agent_slug

    async def chat(self, conversation_id: str, user_input: str) -> AsyncIterator[str]:
        # Check if delegation is needed
        delegate_slug = await self._should_delegate(user_input)

        if delegate_slug:
            # Update conversation to route future messages to delegate
            await conversation_service.update_agent(
                conversation_id,
                agent_slug=delegate_slug,
                delegated_from=self.slug,
            )
            # Build handoff context: conversation summary + delegation reason
            handoff_context = await self._build_handoff_context(conversation_id)
            delegate = get_agent(delegate_slug)
            delegate._composition_depth = self._composition_depth + 1

            # First message to delegate includes handoff context
            async for token in delegate.stream(
                user_input,
                handoff_context=handoff_context,
                conversation_id=conversation_id,
            ):
                yield token

            # Store delegation event in conversation
            await message_service.create(
                conversation_id=conversation_id,
                role="system",
                content=f"Delegated from {self.name} to {delegate.name}",
            )
            return

        # Normal chat flow
        async for token in super().chat(conversation_id, user_input):
            yield token

    async def _should_delegate(self, user_input: str) -> str | None:
        """Determine if input should be routed to a specialist. Returns slug or None.
        Can use keyword matching, classifier, or ask the AI itself."""
        for condition, slug in self.delegation_map.items():
            if condition.lower() in user_input.lower():
                return slug
        return None

    async def _build_handoff_context(self, conversation_id: str) -> str:
        """Summarize conversation so the delegate agent has full context."""
        history = await self._get_conversation_history(conversation_id)
        summary = f"Conversation handoff from {self.name}.\n"
        summary += f"Previous {len(history)} messages:\n"
        for msg in history[-5:]:  # Last 5 messages for delegate context
            summary += f"  {msg['role']}: {msg['content'][:200]}\n"
        return summary
```

**Database support:**

```sql
ALTER TABLE conversations ADD COLUMN delegated_from VARCHAR(100) NULL;
ALTER TABLE conversations ADD COLUMN delegation_chain JSONB DEFAULT '[]';
```

The `delegation_chain` tracks the full handoff history:
```json
[
  {"from": "general-assistant", "to": "procurement-specialist", "reason": "vendor question", "at": "2026-05-06T10:30:00Z"},
  {"from": "procurement-specialist", "to": "contract-analyst", "reason": "contract terms", "at": "2026-05-06T10:35:00Z"}
]
```

**When to use:** App has a generalist agent that users start conversations with, plus
specialist agents for specific domains. Example: general IT assistant delegates to
network specialist, security specialist, or procurement specialist based on the question.

**Return delegation:** A delegate can hand back by delegating to the original agent.
The conversation's `delegated_from` field shows who to return to.

#### 11c-8d. Fan-Out Pattern (Parallel Execution)

One agent dispatches work to multiple sub-agents in parallel, then merges their results.
The parent agent is an orchestrator -- it may or may not do its own AI work.

```python
class FanOutAgent(BatchAgent):
    """Dispatches input to multiple agents in parallel, merges results."""
    fan_out_slugs: list[str]  # agents to run in parallel
    fan_out_timeout: int = 300  # seconds per sub-agent

    async def invoke(self, input: str, **context_params) -> str:
        # Launch all sub-agents concurrently
        tasks = {}
        for slug in self.fan_out_slugs:
            tasks[slug] = asyncio.create_task(
                asyncio.wait_for(
                    self.invoke_agent(slug, input, **context_params),
                    timeout=self.fan_out_timeout,
                )
            )

        # Gather results (partial results on timeout/failure)
        results = {}
        for slug, task in tasks.items():
            try:
                results[slug] = {"status": "completed", "result": await task}
            except asyncio.TimeoutError:
                results[slug] = {"status": "timeout", "result": None}
            except Exception as e:
                results[slug] = {"status": "failed", "error": str(e), "result": None}

        # Merge results (subclass defines merge strategy)
        return await self.merge_results(input, results, **context_params)

    @abstractmethod
    async def merge_results(self, original_input: str, results: dict, **kwargs) -> str:
        """Combine sub-agent results into a single response.
        Override per app -- the merge strategy is domain-specific."""
        ...
```

**Example -- Full Portfolio Analysis Agent:**
```python
class FullAnalysisAgent(FanOutAgent):
    slug = "full-analysis"
    fan_out_slugs = ["risk-scorer", "cost-analyzer", "compliance-checker"]

    async def merge_results(self, input: str, results: dict, **kwargs) -> str:
        risk = json.loads(results["risk-scorer"]["result"]) if results["risk-scorer"]["status"] == "completed" else None
        cost = json.loads(results["cost-analyzer"]["result"]) if results["cost-analyzer"]["status"] == "completed" else None
        compliance = json.loads(results["compliance-checker"]["result"]) if results["compliance-checker"]["status"] == "completed" else None

        # Use AI to synthesize if at least 2 of 3 succeeded
        succeeded = sum(1 for r in results.values() if r["status"] == "completed")
        if succeeded >= 2:
            synthesis_prompt = self._build_synthesis_prompt(risk, cost, compliance)
            return await self._call_provider(synthesis_prompt)

        # Partial results fallback
        return json.dumps({
            "status": "partial",
            "available_results": {k: v for k, v in results.items() if v["status"] == "completed"},
            "failed_agents": [k for k, v in results.items() if v["status"] != "completed"],
        })
```

**When to use:** Multiple independent analyses need to run on the same data, then be
combined. Example: scoring an application from risk + cost + compliance + usage
perspectives simultaneously, then synthesizing a recommendation.

**Job tracking:** Fan-out batch agents create one parent job. Each sub-agent's result
is stored in `result_data.breakdown`. Total cost includes all parallel branches.

#### 11c-8e. Composition Patterns Summary

| Pattern | Type | Agents | Data Flow | Use Case |
|---------|------|--------|-----------|----------|
| **Independent** | Any | N standalone | No interaction | Most apps -- agents serve different features |
| **Pipeline** | Batch | N sequential | A → B → C | Multi-stage processing (extract → classify → score) |
| **Delegation** | Conversational | 1 generalist + N specialists | Generalist → specialist | Triage routing to domain experts |
| **Fan-out** | Batch | 1 orchestrator + N parallel | 1 → N → merge | Multi-perspective analysis |

Patterns can combine: a pipeline stage can be a fan-out agent. A delegate can be a
pipeline agent. Depth limit (default 5) prevents runaway nesting.

**Environment variables:**
```bash
AI_MAX_COMPOSITION_DEPTH=5        # Max agent-to-agent call depth
AI_FAN_OUT_TIMEOUT_SECONDS=300    # Max time per sub-agent in fan-out
```

**Implementation generates (only when composition patterns are used):**
- `invoke_agent()` method on BaseAgent (always generated for AI apps -- lightweight)
- PipelineAgent base class (when pipeline pattern declared)
- DelegatingAgent base class + delegation_chain column (when delegation pattern declared)
- FanOutAgent base class (when fan-out pattern declared)
- Composition error classes (CompositionDepthExceeded, CompositionCycleDetected, PipelineStepFailed)

---

## 12. Mock Services & Local Development

**What we need to know from the user:**
- (Mostly inferred -- user doesn't need to answer this directly)
- What external systems does the app integrate with? (detected from features)

**Decision rules:**
```
Auth needed?
  Yes -> ALWAYS include mock-oidc in docker-compose.yml
  No  -> Skip mock-oidc

Jira integration?
  Yes -> Include mock-jira (Jira REST API v2/v3)
  No  -> Skip mock-jira

Tempo integration (time tracking, worklogs)?
  Yes -> Include mock-tempo (requires mock-jira for shared seed data)
  No  -> Skip mock-tempo

GitHub integration or /ship-it CI/CD?
  Yes -> Include mock-github for local testing
  No  -> Skip mock-github

Structured logging / audit trail?
  Yes -> Include mock-cribl for log ingestion testing
  No  -> Skip mock-cribl

Other external integrations? (Salesforce, ServiceNow, Oracle, etc.)
  Yes -> Generate a custom mock service per integration using the mock-apisrvr pattern
  No  -> Skip custom mocks
```

**Mock service catalog (from mocksvcs repo):**

| Service | What It Mocks | Docker Port | When to Include |
|---------|--------------|-------------|-----------------|
| mock-oidc | OIDC Provider (Azure AD, Okta, Auth0, etc. - full OIDC flow, Python/FastAPI) | 3007 (host) → 10090 (container) | Always (when auth needed) |
| mock-github | GitHub REST API (repos, PRs, checks, actions) | 3006 | When app integrates with GitHub |
| mock-cribl | Cribl Stream HTTP Source (log ingestion) | 3005 | When app has structured logging |
| mock-jira | Jira Software REST API v2/v3 (issues, projects, users, transitions, role assignments) | 8443 | When app integrates with Jira |
| mock-tempo | Tempo Timesheets API v4 (worklogs, accounts, teams, plans) | 8444 | When app integrates with Tempo (shares seed data with mock-jira) |
| Custom mock | Any external API the app depends on | 9000+ | Per integration (auto-generated) |

**Pre-seeded test data (mock-oidc):**

| Subject | Email | Name | Use For |
|---------|-------|------|---------|
| mock-admin | admin@app.local | Mock Admin | Testing admin flows |
| mock-analyst | analyst@app.local | Mock Analyst | Testing read-only flows |
| mock-user | user@app.local | Mock User | Testing regular user flows |

Default OIDC client: `mock-oidc-client` / `mock-oidc-secret`

**mock-oidc architecture:**
- Python 3.12 + FastAPI
- Built-in internal/external URL split: discovery document returns browser-facing
  endpoints (authorization) with MOCK_OIDC_EXTERNAL_BASE_URL and server-to-server
  endpoints (token, userinfo, JWKS) with MOCK_OIDC_INTERNAL_BASE_URL
- Apps do NOT need OIDC_INTERNAL_URL or URL rewriting -- mock-oidc handles it natively
- Health check: GET /health (standard Python image, no distroless issues)
- Container port: 10090, host-mapped to 3007 (configurable)

**The decoupling pattern (environment-based service switching):**

All external service URLs are configured via environment variables. The application code
never branches on `NODE_ENV` or checks whether it's running locally vs production.
The same code path runs in both environments -- only the URL changes.

```
# .env (local development -- points to mock services in Docker)
OIDC_ISSUER_URL=http://localhost:3007
OIDC_CLIENT_ID=mock-oidc-client
OIDC_CLIENT_SECRET=mock-oidc-secret
JIRA_BASE_URL=http://localhost:8443
TEMPO_BASE_URL=http://localhost:8444
GITHUB_API_URL=http://localhost:3006

# .env.production (real services - examples for different OIDC providers)
# Azure AD / Entra ID
OIDC_ISSUER_URL=https://login.microsoftonline.com/{tenant_id}/v2.0
# Auth0
# OIDC_ISSUER_URL=https://{domain}.auth0.com/
# Okta
# OIDC_ISSUER_URL=https://{org}.okta.com/oauth2/default
# Google
# OIDC_ISSUER_URL=https://accounts.google.com
# Keycloak
# OIDC_ISSUER_URL=https://keycloak.example.com/realms/{realm}

OIDC_CLIENT_ID=<real-client-id>
OIDC_CLIENT_SECRET=<from-secrets-manager>
JIRA_BASE_URL=https://jira.company.com
TEMPO_BASE_URL=https://api.tempo.io
GITHUB_API_URL=https://api.github.com
```

**Service client abstraction:**

Every external dependency gets a client class/module that reads its base URL from
environment variables. No hardcoded URLs anywhere in the codebase.

```python
# Python pattern
class JiraClient:
    def __init__(self):
        self.base_url = os.getenv("JIRA_BASE_URL")  # mock or real -- code doesn't care
```

```typescript
// TypeScript pattern
const jiraClient = new JiraClient({
  baseUrl: process.env.JIRA_BASE_URL,  // mock or real -- code doesn't care
});
```

**Custom mock generation (for app-specific integrations):**

When the app integrates with an external API (Jira, Oracle EBS, Tempo, Salesforce, etc.),
generate a lightweight mock service using the mock-apisrvr pattern:

1. Create `mock_{service_name}/` directory with FastAPI app
2. Implement the specific endpoints the app actually calls (not the entire API)
3. Pre-seed with realistic test data matching the app's domain
4. Add to docker-compose.yml with health check
5. Add lifecycle scripts (start/restart/shutdown)

**Implementation generates:**
- mock-oidc service in docker-compose.yml (when auth needed)
- Custom mock services for each external integration
- Environment variables pointing to mock URLs in .env
- Environment variables pointing to real URLs in .env.example (commented, for production)
- Service client classes that read base URLs from environment

**Key principles:**
- Mock services run as Docker containers alongside the app -- `docker-compose up` starts everything
- The app code is identical in dev and production -- only .env values change
- Mock services use in-memory storage (data resets on container restart)
- Each mock has a health check endpoint for Docker readiness
- Pre-seeded test data lets developers test immediately without manual setup
- No `if (isDevelopment)` branches in application code -- ever
