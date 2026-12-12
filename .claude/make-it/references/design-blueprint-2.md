# Design Pattern Blueprint Reference -- part 2 of 3

Continues `design-blueprint.md` (same folder), which says how the three files fit together. This file holds sections 11c to 12d.

---

## 11c. AI Interaction Architecture (Agent Classification & Context Assembly)

**What we need to know from the user:**
- What should AI help users do in this app? (e.g., analyze data, answer questions, classify items, generate reports)
- Should users be able to chat with AI, or does AI work behind the scenes?
- Are there different AI tasks? (e.g., a chat assistant AND a batch scorer)
- What app data should AI have access to when working? (e.g., vendor records, scan results, financial data)
- Should the app still work if AI is temporarily down?

**Decision rules -- AI interaction level:**
```
AI features needed?
  No  -> ai_interaction_level = "none", skip this section entirely
  Yes -> Classify by signals:

  User says "analyze", "scan", "score", "classify", "extract", "process", "enrich"
  (no "chat", "ask", "talk", "converse"):
    -> ai_interaction_level = "batch-only"
    -> Generates: BaseAgent scaffold, agent registry, context builders, job tracking
    -> DOES NOT generate: conversation tables, chat UI, SSE streaming

  User says "chat", "ask questions", "talk to", "assistant", "Q&A", "conversational":
    -> ai_interaction_level = "conversational"
    -> Generates: conversation tables, chat UI, SSE streaming, chat agent(s), context builders
    -> MAY ALSO generate: batch agents if background analysis features also mentioned

  User describes BOTH interactive chat AND background/batch processing:
    -> ai_interaction_level = "hybrid"
    -> Generates: EVERYTHING from both levels
    -> Agent registry declares both conversational and batch agents
```

**Interaction level summary:**

| Level | Name | When | What gets generated |
|-------|------|------|---------------------|
| `batch-only` | Single-Purpose Agents | Analysis, scoring, extraction -- no chat | BaseAgent, agent registry, context builders, job tracking |
| `conversational` | Multi-Turn Chat | User chats with AI, history preserved | Above + conversation tables, chat UI, SSE streaming |
| `hybrid` | Both | Chat for Q&A + batch agents for bulk work | Everything from both levels |

Record `ai_features.interaction_level` in app-context.json. This is orthogonal to `usage_level` -- a 5-prompt app can be hybrid if it has both chat and batch agents.

### 11c-1. Agent Registry

Every AI app declares its agents. Each agent represents a distinct AI behavior with its own
system prompt, model tier, and domain context.

**Agent schema (stored in app-context.json `ai_features.agents[]`):**

```json
{
  "slug": "security-architect",
  "name": "Security Architect",
  "type": "conversational",
  "prompt_key": "security_architect_system",
  "model_tier": "heavy",
  "description": "Multi-turn security analysis chat focused on repository vulnerabilities",
  "context_sources": ["repositories", "vulnerabilities", "security_findings", "architecture_reports"],
  "rule_based_fallback": false
}
```

| Field | Type | Description |
|-------|------|-------------|
| slug | string | Unique identifier. Used in `conversations.agent_slug` and batch routing |
| name | string | Display name shown in chat UI and job status page |
| type | "conversational" \| "batch" | Determines which infrastructure the agent uses |
| prompt_key | string | Matches a row slug in `managed_prompts` table (Section 10) |
| model_tier | "heavy" \| "standard" \| "light" | Maps to AI_MODEL_HEAVY/STANDARD/LIGHT env vars (Section 9) |
| description | string | What the agent does, shown in admin UI |
| context_sources | string[] | Domain data tables/APIs the agent's context builder queries |
| rule_based_fallback | boolean | Whether agent has deterministic fallback when AI unavailable |

**Backend registry module (`lib/ai/agents/registry.py` or `lib/ai/agents/__init__.py`):**

```python
AGENT_REGISTRY: dict[str, type[BaseAgent]] = {
    "security-architect": SecurityArchitectAgent,
    "vendor-enrichment": VendorEnrichmentAgent,
    "cost-analyzer": CostAnalyzerAgent,
}

def get_agent(slug: str) -> BaseAgent:
    agent_class = AGENT_REGISTRY.get(slug)
    if not agent_class:
        raise AgentNotFoundError(f"Unknown agent: {slug}")
    return agent_class()
```

Every agent in app-context.json MUST have a corresponding class in the registry. Every
agent's `prompt_key` MUST have a matching seeded row in `managed_prompts`.

### 11c-2. BaseAgent Abstract Class (Full Lifecycle)

Section 11b defines the BaseAgent safety pipeline (sanitize -> validate -> mask). This section
defines the complete lifecycle including context assembly, streaming, and batch job tracking.

**Python reference implementation:**

```python
from abc import ABC, abstractmethod

class BaseAgent(ABC):
    slug: str
    prompt_key: str
    model_tier: str
    rule_based_fallback: bool = False

    # --- Core methods (all agents) ---

    async def invoke(self, user_input: str, **context_params) -> str:
        """Single-purpose call with full safety pipeline."""
        # 1. Sanitize input (Section 11b)
        sanitized = sanitize_prompt_input(user_input)

        # 2. Validate prompt size
        if len(sanitized) > settings.AI_MAX_PROMPT_CHARS:
            raise PromptTooLargeError()

        # 3. Mask PII if applicable
        masked, mappings = mask_pii(sanitized)

        # 4. Assemble full prompt
        system_prompt = await self.get_system_prompt()
        context = await self.build_context(**context_params)
        full_prompt = self._assemble_prompt(system_prompt, context, masked)

        # 5. Call AI provider (with fallback)
        try:
            provider = get_ai_provider()
            result = await provider.complete(full_prompt, tier=self.model_tier)
        except AIProviderError:
            if self.rule_based_fallback:
                return await self.fallback(user_input, **context_params)
            raise

        # 6. Unmask PII in response
        unmasked = unmask_pii(result, mappings)

        # 7. Validate output
        return self.validate_output(unmasked)

    async def stream(self, user_input: str, **context_params) -> AsyncIterator[str]:
        """Streaming variant for conversational agents. Same pipeline, yields tokens."""
        # Same steps 1-4 as invoke()
        # Step 5 uses provider.stream() instead of provider.complete()
        # Steps 6-7 applied to accumulated response after stream completes
        ...

    async def get_system_prompt(self) -> str:
        """Load from managed_prompts DB with code fallback (Section 10)."""
        prompt = await prompt_service.get_active_prompt(self.prompt_key)
        if not prompt:
            return self._default_system_prompt()  # Code fallback
        return prompt.content

    @abstractmethod
    async def build_context(self, **kwargs) -> str:
        """Domain-specific data gathering. Subclasses override."""
        ...

    async def fallback(self, user_input: str, **kwargs) -> str:
        """Rule-based response when AI unavailable. Override per agent."""
        raise NotImplementedError("No fallback configured")

    # --- Batch agent methods (optional, used by type="batch" agents) ---

    async def create_job(self, user_id: str, params: dict) -> Job:
        """Create a job status record (DI03 table)."""
        return await job_service.create(
            task_type=f"ai_agent:{self.slug}",
            created_by=user_id,
            total_items=params.get("total_items", 1),
        )

    async def complete_job(self, job_id: str, result: dict):
        """Mark job completed with AI-specific metadata."""
        await job_service.complete(job_id, result_data={
            "agent_slug": self.slug,
            "model_used": self._last_model,
            "total_input_tokens": self._usage.total_input_tokens,
            "total_output_tokens": self._usage.total_output_tokens,
            "cost_usd": self._usage.total_cost_usd,
            **result,
        })

    async def fail_job(self, job_id: str, error: str):
        """Mark job failed."""
        await job_service.fail(job_id, error_message=error)
```

**Conversational agents** extend BaseAgent and add conversation history assembly:

```python
class ConversationalAgent(BaseAgent):
    async def chat(self, conversation_id: str, user_input: str) -> AsyncIterator[str]:
        """Multi-turn chat with history."""
        history = await self._get_conversation_history(conversation_id)
        context_params = {"conversation_history": history}
        async for token in self.stream(user_input, **context_params):
            yield token

    async def _get_conversation_history(self, conversation_id: str) -> list[dict]:
        """Fetch last N messages from conversation_messages table."""
        messages = await message_service.get_recent(
            conversation_id, limit=settings.AI_MAX_HISTORY_TURNS
        )
        return [{"role": m.role, "content": m.content} for m in messages]
```

**Batch agents** extend BaseAgent and add job lifecycle:

```python
class BatchAgent(BaseAgent):
    async def run_batch(self, user_id: str, items: list, **params) -> str:
        """Process multiple items with job tracking (DI03 pattern)."""
        job = await self.create_job(user_id, {"total_items": len(items)})
        try:
            results = []
            for i, item in enumerate(items):
                result = await self.invoke(item, **params)
                results.append(result)
                await job_service.update_progress(job.id, processed=i + 1)
            await self.complete_job(job.id, {"results": results})
            return job.id
        except Exception as e:
            await self.fail_job(job.id, str(e))
            raise
```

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
