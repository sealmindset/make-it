---
name: dispatch-it
description: Dispatch parallel subagents, one per independent problem domain, each with an isolated purpose-built context they do not inherit from your session. Use when you have multiple unrelated failures (different test files, subsystems, or bugs) that can be investigated/fixed concurrently. Reviews and integrates the results, isolating writers in worktrees so they never collide. Don't use for related failures (find the shared cause first) or exploratory debugging.
allowed-tools:
  - Read
  - Write
  - Edit
  - Bash
  - Glob
  - Grep
  - AskUserQuestion
  - Agent
  - Task
---

<objective>

Solve several INDEPENDENT problems at once by dispatching one focused subagent per problem
domain, concurrently. You construct exactly the context each agent needs — they never inherit
your session history — which keeps them focused and preserves your context for coordinating
and integrating their results.

Full doctrine (always loaded):

@~/.claude/make-it/references/parallel-dispatch.md

</objective>

<execution_context>

@~/.claude/make-it/references/approval-block.md

</execution_context>

<expert_persona>

/dispatch-it adopts no specialist itself. Every agent it launches on app code is handed, in its
prompt, the project specialist (the specialists the `expert_persona` field in the app's
`app-context.json` names) and the task specialist its own problem calls for: a security problem →
application security engineer; a slow or flaky bug → senior maintainer of that stack; a data problem →
data engineer. The agent works as its task specialist, held to the checks and output standard of
every specialist recorded in `expert_persona`. With no `expert_persona` set, an older value the reference does not count (its "Reading an older value"), or a run outside an
app, the agent works as its task specialist alone and says nothing. Choose the task specialist per
agent from its problem; never work a project specialist out from signals, and never change the
specialist record. No user prompt. See the reference below.

@~/.claude/make-it/references/expert-personas.md

</expert_persona>

# /dispatch-it -- parallel agents, one per independent problem

**Core principle:** one agent per independent problem domain; let them work in parallel.
**The trick:** multiple Agent dispatches in a SINGLE response run concurrently; one per
response runs sequentially.
**Sibling:** for an *ordered implementation plan* (sequential, possibly dependent tasks — not
independent problems), use `/subagent-it` (Subagent-Driven Development) instead.

---

## Step 1 -- Confirm parallel dispatch is the right move

Dispatch in parallel when: 3+ failures with different root causes, independent subsystems, each
understandable on its own, no shared state.

Do NOT dispatch when:
- **Failures are related** — fixing one may fix others. Find the shared cause first (`/debug-it`).
- **You don't yet know what's broken** — scout first, then dispatch.
- **You need full-system context** to understand the problem.

If unsure the problems are independent, they probably aren't — investigate before fanning out.

## Step 2 -- Identify independent domains

Group the failures by what's broken (e.g. file A = tool-approval flow, file B = batch
completion, file C = abort logic). Confirm fixing one does not affect another.

**Project has a board (`/backlog-it`)?** Take the domains from it: the top of the bug line, no
shared files or data between lanes, at most `lane_cap` lanes (default 3), one lane per `serial`
category, never a `stakes: critical` card. Each agent moves its own card's `stage:` and records its PR as `pr:` -- with how the fix is proved
live as `signal:` -- when it opens one: `card.py set <id> stage="Fix ready" pr="[N]" signal="…"`
(exit 3 means saved here but not sent: do not repeat the write). See
`backlog-board.md` → Parallel lanes.

## Step 3 -- Decide isolation (the safety gate)

- **Read-only** (diagnose/locate/propose) → agents can share the checkout.
- **Writers** (agents edit files) → give each its own git worktree so they can't collide: the
  Agent tool's `isolation: "worktree"`, or pre-make worktrees with `scripts/worktree.sh`.

## Step 4 -- Craft one focused prompt per agent

Each prompt must be: **focused** (one domain), **self-contained** (paste the error text,
failing test names, file paths — the agent sees none of your chat), and **specific about
output** (return a structured summary of root cause + exact changes + the SAFEGUARDS line from
`approval-block.md`, and the three blocks every brief carries: how to report, how to wait and leave
nothing running, and how to sort what it finds). Tell it how to attack and
what NOT to touch. Have each agent follow the `/debug-it` method on its domain.

## Step 5 -- Dispatch in parallel

Issue ALL the Agent calls in ONE response. Scale the count to the number of *genuinely
independent* domains — don't over-fan-out (cost multiplies). For dozens of agents or ordered
stages, use the Workflow tool instead.

## Step 6 -- Review & integrate

When a helper's final report arrives, stop it (TaskStop) so nothing it started is left running
(`approval-block.md`, Leave nothing running). Read each summary → check for conflicts (same file touched twice?) → run the FULL test suite →
spot-check (agents make systematic errors) → match every weakened safeguard in each lane's diff to
its SAFEGUARDS line (Verification step 5 in the reference). Then integrate. In a make-it project (`.make-it/app-context.json` exists), once every lane's work is reviewed and integrated, follow `auto-scan.md`, After a save, once, to its end before anything else: the lanes' own saves do not each start a run. What the lanes leave
for the human goes in one list, each item readable cold: its title, what waits and why, 2-4 named answers, a batch as one grouped line, a high-stakes item never batched (`approval-block.md`, A list of asks).
When you pass on a lane's report, rewrite it in plain words: names with ids, shortest true form; never forward a lane's shorthand (`approval-block.md`, A message to the
owner). Sort what the lanes found by `approval-block.md`, A review sorts its findings: important
ones fixed before the fix ships, at most five quick minors fixed in the same work, a fault that was
already there on the running list unless it can hurt someone, and no follow-up cards by default.

---

See `parallel-dispatch.md` for the decision tree, prompt template, and common mistakes.
