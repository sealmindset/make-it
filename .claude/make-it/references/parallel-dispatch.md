# Parallel Agent Dispatch Reference

Delegate independent problems to specialized subagents that run **concurrently**, each with an
isolated, purpose-built context. You craft exactly what each agent needs — they never inherit
your session history. This keeps each agent focused, prevents cross-contamination, and
preserves *your* context for coordination and integration.

**Core principle:** one agent per independent problem domain; let them work in parallel.

**Sibling — `/subagent-it`:** dispatch-it is for *independent problems run in parallel*; for an
*ordered implementation plan* (sequential, possibly dependent tasks), use Subagent-Driven
Development (`subagent-driven-development.md`) — one implementer at a time with review gates.

This is an agent-side technique (the `/dispatch-it` command exposes it directly; other skills
invoke it when they hit multiple independent problems). It is invisible to the vibe-coder.

---

## Mechanism (Claude Code)

- Dispatch = the **Agent/Task tool**. **Multiple Agent dispatches issued in a SINGLE response
  run concurrently; one dispatch per response runs sequentially.** That is the whole trick.
- Agents start **fresh** — they do NOT see your conversation. Everything they need (file paths,
  error text, test names, constraints, expected output) must be written INTO the prompt.
- For heavy, deterministic orchestration (many agents, pipelines, fan-out with barriers,
  loop-until-done), use the **Workflow tool** instead — but that is opt-in; default to direct
  parallel Agent dispatch.

---

## When to use

- 3+ failures with different root causes (different test files / subsystems / bugs)
- Multiple subsystems broken independently
- Each problem is understandable on its own, with no shared state between investigations

## When NOT to use

- **Related failures** — fixing one may fix the others; investigate the shared cause together
  first (use `/debug-it` on it). Parallel dispatch on a shared root cause just produces N
  conflicting fixes for one bug.
- **Need full-system context** to understand the problem.
- **Exploratory** — you don't yet know what's broken. Scout first, then dispatch.
- **Shared state / same files** — agents would collide (see Isolation).

```
Multiple failures?  --no-->  handle normally
        | yes
Independent?  --no (related)-->  single investigation (/debug-it on the shared cause)
        | yes
Would they edit the same files / shared state?
        |-- yes -->  isolate each agent in its own worktree (below), THEN dispatch in parallel
        |-- no  -->  dispatch in parallel directly
```

---

## Safety: isolate when agents write

This is the mitigation for the #1 dispatch failure mode — concurrent edits clobbering each
other or the working tree:

- **Read-only investigation** (diagnose, locate, propose) → agents can share the checkout safely.
- **Parallel edits** (agents change files) → give each agent its **own git worktree** so they
  cannot collide. Use the Agent tool's `isolation: "worktree"`, or pre-create worktrees with
  `scripts/worktree.sh new <branch>` (see `worktree-workflow.md`). Each worktree also gets
  isolated ports/DB so agents can even run the app independently.

---

## The pattern

1. **Identify independent domains.** Group failures by what's broken; confirm fixing one does
   not affect another. If unsure they're independent, they probably aren't — investigate first.
2. **Craft one focused task per agent** — specific scope (one file/subsystem), a clear goal,
   explicit constraints ("don't touch other code"), and a defined return ("summary of root
   cause + exactly what you changed").
3. **Dispatch in parallel** — issue ALL the Agent calls in ONE response. Each lane's first reply
   is `STATUS: RESTATED`, before it changes a file (`restate.md`, A builder's restatement). Check
   each against its prompt and the record, then answer `Go` to every lane that matches, in ONE
   response. A mismatch: correct that lane's prompt and send it back (the human is not asked); still
   a mismatch after two corrected prompts, stop that lane and say the work back to the human. A
   lane taken from a `/backlog-it` card is held instead (`backlog-board-3.md`, `dispatch`).
4. **Review & integrate** — when a helper's final report arrives, stop it (TaskStop) so nothing it
   started is left running (`approval-block.md`, Leave nothing running). Read each summary, check for conflicts (did two agents touch the
   same file?), run the FULL test suite, and spot-check (agents make systematic errors). What the
   lanes leave for the human goes in one list, each item readable cold: its title, what waits and why, 2-4 named answers, a batch as one grouped line, a high-stakes item never batched (`approval-block.md`, A list of asks) -- never a lane's ids or shorthand
   passed on as-is. When you pass on a lane's report, rewrite it in plain words: names with ids, shortest true form; never forward a lane's shorthand
   (`approval-block.md`, A message to the owner). Sort what the lanes found by `approval-block.md`,
   A review sorts its findings: important ones are fixed before the fix ships, at most five quick
   minors are fixed in the same work, and no lane's leftovers become follow-up cards.

---

## Agent prompt structure

Every dispatched prompt is:
1. **Focused** — one clear problem domain.
2. **Self-contained** — paste the error text, failing test names, and file paths. The agent has
   *none* of your context; reconstruct exactly what it needs and nothing more.
3. **Specific about output** — say what to return (a structured summary), and tell it *how* to
   attack and what NOT to touch.
4. **Specialist** — name the agent's task specialist and, under "Project specialist:", the
   specialists the app's `expert_persona` field names (leave it empty when there are none or the field holds an older value the reference does not
   count). The
   agent works as its task specialist, held to the checks and output standard of every specialist
   listed; with none listed, as its task specialist alone, saying nothing about it.

```
Fix the 3 failing tests in src/agents/agent-tool-abort.test.ts:
  1. "should abort tool with partial output capture" — expects 'interrupted at' in message
  2. "should handle mixed completed and aborted tools" — fast tool aborted instead of completed
  3. "should properly track pendingToolCount" — expects 3 results but gets 0

These look like timing/race issues. Your task:
  1. Read the test file; understand what each test verifies.
  2. Identify the root cause — timing, or a real bug?
  3. Fix by replacing arbitrary timeouts with event-based waiting, fixing abort bugs if found,
     or adjusting expectations if the behavior intentionally changed.
Do NOT just increase timeouts — find the real issue. Do NOT change unrelated code.
Say it back first (`restate.md`, A builder's restatement). Before you change any file, write in
your own words, under the eight labels from `restate.md`: why this task matters, what is wrong
now, what you were asked to do, its limits, what you will not do, what you are assuming, how you
will know it is done, and which files you will change. Reply with `STATUS: RESTATED` and that
text, and stop. Change nothing until the coordinator answers `Go`; a corrected brief means you
say it back again.
Return: root cause + the exact changes you made + SAFEGUARDS: "none", or every safeguard you
bypassed or weakened (--no-verify; a test skipped, deleted, or loosened; a hook, CI step, or
evaluator edited) — what, where, why.
Never plant a deliberate flaw in code, tests, a review, a report or a commit, not even to check
attention: practice items are made only by the coordinator's practice script, in chat
(human-in-the-loop rule 4).
Read the running list for the area you are working in; fix what is in your files; mark it fixed (`backlog-board.md`, The running list).
Report in plain simple English, in a few short lines: what happened, what it means for the owner, what
they must do (often nothing). No jargon where a plain word exists. Name every card or pull request by its
title with its id, never a bare id.
Wait for CI or long tests with a foreground command that has a time limit, not a background one.
Never give your final report while a background command you started is still running: stop each one
with TaskStop first.
Sort every finding (`approval-block.md`, A review sorts its findings): IMPORTANT -- the change does
not do what it says; it tells the person something untrue; or it can lose data, leak a secret, or send
something wrong: fixed before the fix ships. MINOR -- anything else wrong with the change: list at most
five, the quickest to fix; they are fixed in the same work if quick, and the rest are dropped, not
filed. ALREADY THERE -- a fault older than the change: a card only if it can lose data, leak a secret,
send something wrong, or tell the person something untrue; otherwise one line for that skill's running
list. File no follow-up cards: leftovers are fixed inside the work.
```

Every agent prompt ends with that **SAFEGUARDS** line (`approval-block.md`): disclosed is not
approved, but undisclosed is a rejected lane. It also carries the never-plant line under it.
Every agent prompt also carries the say-it-back block in the middle of the example (`restate.md`, A
builder's restatement): the lane's first reply is its restatement, before any change.
Every agent prompt also carries the three blocks from `approval-block.md` that end the example: how to
report (A message to the owner), how to wait and leave nothing running (Leave nothing running), and how
to sort what it finds (A review sorts its findings).

---

## Scale & cost

Fan out to the number of *genuinely independent* domains — no more. Parallel agents multiply
token cost, and over-fanning ("6 agents for 2 bugs") wastes it. If domains exceed a handful or
need ordering/barriers, switch to a Workflow. Always note if you capped or batched.

## Compose with /debug-it

Each dispatched agent should run the **/debug-it** method on its domain: reproduce against
ground truth → generate both hypothesis families (missing-step AND doing-too-much) → smallest
reversible fix → verify against the same repro. Dispatch is the fan-out; debug-it is the
per-domain rigor.

## Common mistakes

- **Too broad** ("fix all the tests") → focused scope per agent.
- **No context** ("fix the race condition") → paste errors + locations; the agent can't see your chat.
- **No constraints** → agent refactors everything; pin the blast radius.
- **Vague output** → demand a structured summary of root cause + changes.
- **Parallelizing writers without isolation** → conflicts; give each a worktree.
- **Dispatching related failures** → N conflicting fixes for one bug; find the shared cause first.

---

## Verification (after agents return)

1. Review each summary — understand what changed.
2. Check for conflicts — did agents edit the same code?
3. Run the full suite — verify all fixes work together.
4. Spot-check — agents can make systematic errors; don't trust blindly.
5. Safeguards — search each lane's diff for a test skipped, deleted, or loosened, a hook, CI step,
   or evaluator edited, or wider permissions for an agent, tool, or CI, and match each to that
   lane's SAFEGUARDS line (a change the lane's prompt explicitly asked for isn't a weakening). One
   on no line rejects the lane: undo it and re-run the lane once with the finding in its prompt;
   hidden again → the human. A disclosed one goes in your summary for the human.
