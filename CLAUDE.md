# make-it

## What This Is

`/make-it` is a Claude Code skill that takes a first-time developer from an app idea to a fully working, deployed application through guided Q&A. No programming knowledge required.

## How It Works

The user types `/make-it` and answers questions about their idea in plain English. The skill handles everything else:

0. **Preflight** -- Verify machine readiness (Git, Docker, GitHub CLI, Claude Code, VS Code; enterprise extras if detected)
1. **Ideation** -- Conversational Q&A to understand the app idea
2. **Design** -- AI-driven technical decisions (invisible to user)
3. **Build** -- Code generation following the AI Vibe Coded Design Pattern Guide
4. **Ship** -- Handoff to `/ship-it` for deployment

## Key Principles

- The user NEVER needs to understand code, frameworks, or infrastructure
- All technical jargon is translated to plain language
- Questions are asked one at a time, conversationally
- The Design Pattern Guide is the architectural blueprint (enforced silently)
- The 14 Enterprise Prompts are the execution templates (filled in automatically)
- Build-verify is a silent quality gate: starts the app, tests auth/API/pages/permissions, fixes issues -- the user never sees broken output
- `/try-it` presents the verified app to the user for exploration (app is already working)
- `/ship-it` handles deployment (the user just types the command)
- The user never fixes code -- security scanner findings (if configured) and CI/CD automation issues are auto-remediated
- Every make-it run seals the project (`watermark.py seal`): a fingerprint of the code plus a chained history in `.make-it/ledger/`, shown to people in `MAKE-IT.md`, to CI by the `watermark` job (or `scripts/watermark-check.sh` in Jenkins and other CI systems), and to admins in the app. Code changed outside make-it fails the check until /resume-it rechecks and seals it. The seal attests, it does not prove; the organization's required GitHub check is the stronger tier (`watermark.md`, checks WM01-WM07). /wrap-it and the background hook never seal
- Security is found and fixed inside every build, not afterwards: build-verify's security step scans, then runs a deep code audit and fixes every confirmed Critical and High logic flaw (test first, independently re-checked) before handoff; a Critical finding it cannot fix holds hand-off, so the app is not shown as ready. /nemo-it is the attestation that the code was scanned; it is not where problems are meant to be found first
- After every save a make-it skill makes in a make-it app, a quick security check runs to its end before anything else (`auto-scan.md`): a simple problem is fixed in a side copy, checked and added right then, the rest goes on the to-do list, and the user is told, never asked. /make-it, /resume-it, /try-it, /argo-it, /deadcode-it and /git-it run it after their saves, /subagent-it and /dispatch-it once when they finish; /wrap-it's save, /retrofit-it's own saves and /fix-it's saves do not start it
- The user only verifies their app works the way they envision it

## An off-subject answer is "didn't run" — the right-question principle

**Core principle:** an answer that isn't about the question, or doesn't match the known right
answer, is "didn't run", never a verdict.

A check that works by asking (a model, a helper, a tool, a search, a script) has three results,
not two: passed, failed, didn't run. Only an answer to the question that was asked can be a pass
or a fail.

1. **Ask what you already know first.** Before the real question, send one with a known right
   answer through the same path, in the same form. A wrong or off-subject answer there means the
   check can't run yet: fix the path, and don't send the real question through it.
2. **Read the answer against the question before reading it for the result.** It didn't run when
   the answer is about something else, names a file or a thing that wasn't asked about, quotes
   text that isn't in what it was given, or is empty, cut off, refused, an error or a timeout.
3. **Say "didn't run", and stop there.** Report what was asked, the first line of what came back,
   and why it doesn't count. Never count it as a pass, a fail, or a sign of either. Never guess
   what the answer would have been.
4. **Then get a real answer.** Fix the path and ask again, or use a different kind of check. If
   neither works, the thing stays unchecked and the report says so.

Example: a real check came back with an off-subject answer (Juvenal). That says nothing about
the thing being checked. The result is "didn't run".

A confident answer to a different question is no answer to yours.

## /try-it

`/try-it` presents the user's app for exploration. When called after `/make-it`, the app is already running and verified by build-verify. When called standalone, it starts the app first.

0. **Context Discovery** -- Checks for hostile code first (X09); reads app-context, docker-compose, .env; checks if app is already running
1. **Startup** -- Starts containers if not already running; skips if build-verify left them up
2. **Smoke Test** -- Quick verification (health checks, login, pages, screenshots) as a safety net
3. **Fix (safety net)** -- If smoke test finds issues, diagnose and fix (should rarely happen)
4. **Report** -- Generates `TRY-IT-REPORT.md` with test results, screenshots, and access instructions
5. **Handoff** -- Tells user how to explore their app in the browser, stays available to fix issues they find

## /retrofit-it

`/retrofit-it` takes an existing application (not built by /make-it) and upgrades it with production-ready foundations. Instead of asking interview questions, it reverse-engineers the codebase first, then asks targeted clarifying questions only when the code is ambiguous. Foundations include OIDC auth, database-driven RBAC, database-backed application settings, Docker Compose, mock services, and security hardening.

0. **Preflight** -- Same machine readiness checks as /make-it
1. **Discovery** -- Reverse-engineer the app (stack, architecture, features, auth, data model, integrations)
2. **Gap Analysis** -- Compare what exists vs /make-it standards, calculate a retrofit risk score
3. **Clarification** -- Ask targeted questions about ambiguities (NOT a full interview -- max 3-5 questions)
4. **Plan** -- Present the retrofit plan with risk assessment, get user approval
5. **Retrofit** -- Execute changes (single-pass if risk score <= 35, phased with user verification if higher)
6. **Verify** -- Build-verify identical to /make-it, plus preservation checks (existing features still work); a missing AI-safety control in code the app already had is logged for /fix-it, not added
7. **Ship** -- Hand off to /ship-it

### Risk Score System

Each gap is weighted by change type: Add (1), Enhance (2), Wrap (3), Restructure (4), Replace (5), Rewrite (8). Total score determines strategy:
- 0-15: Low risk, single-pass
- 16-35: Medium risk, single-pass with extra verification
- 36-60: High risk, phased retrofit (user verifies between phases)
- 61+: Very high risk, phased + migration recommendation

### Key Principles

- Reverse-engineer first, ask questions second
- Never break existing functionality (the #1 rule)
- Preserve the user's design intent -- add foundations UNDER existing design
- Existing code is additive (keep tests, CI, custom components)
- Auth wrapping preferred over replacement, unless wrapping costs more
- Settings management added after auth + RBAC (depends on permission gating)
- Stack migration is a last resort (only if framework is incompatible or EOL)
- Generates app-context.json for /resume-it and /ship-it compatibility

## /resume-it

`/resume-it` picks up where `/make-it` left off. The user runs it from within the project directory.

0. **Context Discovery** -- Reads `.make-it-state.md`, `CHANGELOG.md`, `TODO.md`, `CLAUDE.md`, git log, security scanner findings
1. **Security Scanner Remediation** -- Auto-fixes scan findings, and the Critical and High findings of a deep code audit of whatever changed since the last one (invisible to user unless behavior changes)
2. **Greet + Suggest** -- Shows project status and suggests actionable next steps
3. **Work** -- Helps with new features, TODO items, or anything the user describes
4. **Readiness Check** -- Standup-style "what's done / what's blocked / what's next" assessment. Scans `app-context.json` and codebase to detect required infrastructure, env vars, tickets, and approvals. Generates a shareable `NEXT-STEPS.md` checklist.
5. **Test** -- Scaffolds test infrastructure (pytest, Playwright) if needed, generates and runs tests
6. **Ship** -- Handoff to `/ship-it` when ready

## /argo-it

`/argo-it` deploys a Docker Compose app to Kubernetes via Argo CD. Universal skill -- works with any K8s cluster, any container registry, any ingress controller. The user runs it from any project that has a docker-compose.yml.

0. **Detect** -- Read docker-compose.yml + any existing K8s manifests to auto-detect conventions (registry, ingress controller, storage class, secret naming, namespace)
1. **Setup** -- Only ask what couldn't be detected (typically 3-4 questions: namespace, hostname, deploy branch)
2. **Generate** -- Create `env/dev/` and `env/prod/` Kustomize manifests using detected patterns
3. **CI Workflow** -- Generate build-and-push workflow (GitHub Actions, GitLab CI, Jenkins, or Azure DevOps)
4. **Onboarding** -- Generate `ONBOARDING-K8S.md` with manual steps (secrets, Argo config) + local K8s testing instructions
5. **Deploy** -- Offer 4 options: send it (deploys to the hostname), try it on a local Kubernetes first (Rancher Desktop/minikube/kind), show the files first, or not now; a redeploy asks you to pick "Update {hostname}", then a secret check runs before anything is sent

### Key Principles

- **Detect-first**: Reads existing manifests to extract conventions before asking questions
- Follows Kustomize + Argo CD GitOps pattern (no Helm, no Kompose)
- Generates manifests for multi-service apps (one Deployment per app service)
- Skips databases and mock services (handled separately in K8s)
- Never hardcodes secrets -- always K8s Secret references
- Never applies K8s resources directly -- Argo CD handles that via GitOps
- Supports multiple registries (ghcr.io, ECR, ACR, Docker Hub), ingress controllers (nginx, Traefik, ALB, Istio), and storage classes
- Local K8s testing via `kubectl apply -k env/dev/` on Rancher Desktop, minikube, or kind

## /threats-it

`/threats-it` (threat feed to a verified, organisation-specific assessment) now lives in its own private repository: github.com/sealmindset/threats-it (ask its owner for access, then `gh repo clone sealmindset/threats-it` and run its `install.sh`, or `install.ps1` on Windows). make-it no longer ships it.

## /issue-it

`/issue-it` (works the issues people open on a GitHub repo up to an open pull request; a newly watched repo starts in full permission, where a session has no limits on this computer and low-risk pull requests (a document change someone asked for) merge with no person reading them; `/issue-it set <owner/repo> permission restricted` makes every change wait at an open pull request) lives in its own public repository: github.com/sealmindset/issue-it. `/make-it update` and make-it's installers install it when it is missing and bring it up to date when it is there, with /issue-it's own installer and its own check, always the newest on its main branch; installing turns nothing on. By hand: `curl -fsSL https://raw.githubusercontent.com/sealmindset/issue-it/main/install.sh | bash`. make-it carries no copy of it. When it is installed, make-it turns it on for the project's own repo, once per project, at the first of these points after the repo is on GitHub with a commit: /resume-it at session start, the final hand-off of /make-it and /retrofit-it, or a save to GitHub that make-it's own skills make. It tells the person that, from now on, new issues from them (and anyone they add) and their new comments on issues and pull requests those people opened are picked up, and gives /issue-it's full-permission warning with the one command that restricts the repo, and its warning that the repo's own checks run a session's code with their secrets; it asks one question only on a repo they do not own. The rule lives in one place, `git-operations.md`, Watch the repo's issues (/issue-it); the skills that send work to GitHub point to it. Not installed: it says once per project how to get it, and that once it is installed make-it turns it on by itself; a save never installs it. The wiring is matched to /issue-it 0.15.0 (commit `ebfe80f`, recorded in `scripts/issue-it-matched.txt`); `scripts/test-issue-it-drift.sh` fails when a command, flag or warning it names is gone from /issue-it, or when what a new watch starts with has changed there, and CI also checks both against /issue-it's main. It cannot see a new side effect of a command make-it runs: that still takes a person reading /issue-it's changelog.

## /wrap-it

`/wrap-it` cleanly wraps up a work session. The user runs it when they're done for the day.

0. **Discover** -- Check what's running (containers), what's changed (git status), read state files
1. **Save** -- Commit uncommitted changes locally (never a file that may hold a password or key; the user can take the save back), update TODO.md, CHANGELOG.md, and .make-it-state.md
2. **Shutdown** -- `docker compose down` (preserves data volumes for fast restart), check for orphaned ports
3. **Report** -- Summary of what was saved, what was shut down, and top 3 items for next session

### Key Principles

- Never destroys data volumes (`docker compose down` without `-v`)
- Never pushes to remote -- local commits only
- Never kills processes -- only reports orphaned ports
- Never starts new work -- the user said they're done
- Always updates .make-it-state.md so /resume-it picks up seamlessly

### State Breadcrumb

`/make-it` writes `.make-it-state.md` at the end of the build phase. `/resume-it` and `/wrap-it` read and update this file each session. It tracks what was built, what's pending, test status, and suggested next steps.

## /deadcode-it

`/deadcode-it` is code-upkeep hygiene: it finds and removes dead code across the whole project (JS/TS and Python, any repo). Evidence, grading, cadence and log format live in `references/deadcode.md`.

0. **Preconditions** -- On a branch, not on an earlier cleanup; uncommitted changes → ask to save or leave them, never undone; earlier cleanups never block (the report mentions them); kept and in-use decisions read from the log on every local branch
1. **Baseline** -- Tests and build must pass first (gates); existing lint/type/format findings are recorded and only may not grow (ratchet). Checks run against the code as it is now: Docker apps are rebuilt (`docker compose up -d --build --wait`) before every check, and only if their settings point at this machine; a red gate → stop, nothing changed. Green → a fresh `chore/deadcode-<date>` branch
2. **Evidence** -- knip, depcheck, ts-prune, tsc, eslint / ruff, vulture, deptry run on the host in parallel; a tool that can't run is reported, never read as "nothing found"
3. **Review + grade** -- AI search proves each candidate (string/path forms, dynamic and run-time loading, framework conventions, CI/scripts, config- or platform-loaded deps, `__init__.py` re-exports); SAFE / CAUTION / DANGER; the grading subagents are pinned to Fable (Opus fallback), never Sonnet/Haiku
4. **Delete SAFE** -- One category per batch, verify after each, commit green batches; red → roll back, split; the culprit is logged in use and never offered
5. **CAUTION ask** -- One multi-select ask in plain words; unpicked items are kept for good, a dismissed ask decides nothing
6. **Log + report** -- `docs/DELETION_LOG.md` (what, why safe, verification, commit), CHANGELOG line, plain-English summary. Keep = fast-forward into a feature branch, or /ship-it from the default branch; drop = switch back and rename the branch `...-dropped`

### Key Principles

- Never deletes DANGER items (configs, entry points, framework-convention files and exports, public APIs, migrations) or the keep-list (scaffold-owned files, user-kept items, generated code, untracked files, code changed in the last 14 days)
- Delete only -- no refactors, renames or dedupes in a cleanup batch
- Never weakens a check to make it pass; never deletes a branch; never pushes
- Wired in through build-standards Q14, a tool-free upkeep reminder (no kept cleanup on the current branch, or 30+ days and 20+ commits since the last, or a cleanup waiting to be kept or dropped): /resume-it turns it into a suggestion; nothing else runs the tools

## /restate-it

`/restate-it` says the work back in its own words before it starts -- Lauren Tan's "in your own words" habit. It carries the suite's VERSION (its help and the README's "How /restate-it Works" open with `**/restate-it X.Y.Z.**`; `scripts/release-day.sh` moves that line with VERSION). The rules are `references/restate.md`; the checker is `scripts/restate-check.py`; `scripts/test-restate-it.sh` pins both and the wiring.

- **Eight parts**: why you want this, what's wrong today, what you asked for, limits, what I won't do, what I'm assuming, how you'll know it's done, what I'll change. Plain English for someone who isn't technical; no run of 8+ words copied from the request (the checker rejects it)
- **Three forms**: skip, one line (`In my words: ...`), or full and wait. Full only on a checkable stop trigger: new work, an assumption marked `(changes what gets built)`, a high-stakes signal, or a conflict with the record
- **One pick**: That's it -- go / Close -- one fix / Not it -- start over. A gate, never put off; it approves no action
- **The record**: `.make-it/intent.md` in a make-it app (`.make-it-state.md` points to it); `## In my words` and `restated:` on a board card. Later work is held to it
- **Wired in**: /make-it's interview end and its plan; /resume-it (one line at session start, features and bug reports); /retrofit-it before its plan; /debug-it and /resolve-it before a cause is sought; /backlog-it clarify-first, capture, `start`, and every dispatch lane (a mismatch holds the lane); every builder subagent replies `STATUS: RESTATED` before changing a file, and the coordinator checks it and re-briefs on a mismatch

## /resolve-it

`/resolve-it` takes a problem from a person's report, an alert or failed job, or a backlog card to the person's outcome observed on the live system, then prevents a silent repeat. The contract is `references/resolve-it.md`; its agents' templates are in `resolve-it/`.

1. **Intake** -- the outcome as one checkable sentence from the person's side; card found or filed; autonomy stated
2. **Evidence** -- investigator agent, read-only, from the project's own evidence sources
3. **Patterns** -- matched against the shared library before theorizing
4. **Root cause** -- `/debug-it`
5. **Today's outcome** -- writer agent drafts the update and workaround; the owner sends
6. **Variations, then fix** -- the variations table, then test-first through the project's gates
7. **Adversarial review** -- the SDD adversarial reviewer, rounds until ship
8. **Ship and verify** -- the outcome observed live; not true means a stacked cause: back to 2
9. **Prevent** -- detection for silent failures, refusals for easy mistakes, a card per manual unblock
10. **Record** -- card, incident report, memory and doctrine, pattern library

### Key Principles

- Done means the person's outcome is observed on the live system, counts reconciled -- never green tests alone
- Autonomy propose / project (default) / end-to-end; `end-to-end` removes stops, never gates
- Never: a write while investigating, a message to a person outside the team, a printed secret, an undisclosed bypass, a manual unblock without a card
- The pattern library is project-agnostic; learned patterns live in `~/.claude/resolve-it/patterns/`

## Explaining a card (`/backlog-it info`, and `/btw`)

Asked what a board card is about -- `/backlog-it info <card>`, or a `/btw` side question -- answer in plain English under three headings: **The problem**, **Impact if it's not fixed** (Who it hits, The wider risk, How far it reaches), and **Why it's being fixed this way** (each choice and its reason, in the order the work runs; "no fix chosen yet" when none is). Keep it to about one screen, for quick understanding: no history of the card (how it was found, review rounds, dated calls) and no status unless asked. The full shape is `info` in `backlog-board-2.md`. `/btw` can't read files: answer only from what this session has already read, and if it hasn't read the card, say so and suggest `/backlog-it info <id>`.

## File Structure

```
.claude/
  commands/
    make-it.md                    # Main skill -- idea to working app
    try-it.md                     # Try skill -- spin up, test, explore in browser
    resume-it.md                  # Resume skill -- continue, test, fix, ship
    wrap-it.md                    # Wrap-up skill -- save progress, shut down, prep for next session
    argo-it.md                    # Argo CD skill -- generate K8s manifests, deploy via GitOps
    retrofit-it.md                # Retrofit skill -- upgrade existing app with production foundations
    deadcode-it.md                # Dead-code skill -- prove unused, delete in verified batches, deletion log
    resolve-it.md                 # Incident skill -- report to verified outcome, stacked causes, prevention, four records
  make-it/
    references/
      prerequisites.md             # Preflight checks (from Vibe Code Quick Start)
      design-blueprint.md         # Extracted from AI Vibe Coded Design Pattern Guide (with -2.md to -5.md: five files, read as one)
      prompt-templates.md          # The 14 prompts (auto-filled from user answers) (with -2.md to -4.md: four files, read as one)
      ship-it-guide.md            # /ship-it integration reference (with -2.md, two files read as one)
      guardrails.md               # Tiered guardrail system (Tier 0-5) (with -2.md, two files read as one)
      build-standards.md          # Shared verification checklist (single source of truth), part 1 of 4: core checks
      build-standards-2.md        # Part 2: mock services, settings, security, tests, code quality, build record, live checks
      build-standards-features.md # Part 3: activity logs, notifications, uploads, data integration, PWA, fix-cycle table
      build-standards-ai.md       # Part 4: AI features, AI memory, AI accounting
      build-verify-security.md   # Automatic security scan during build-verify Part D
      fix-strategies.md          # 12 fix strategies for auto-remediation (AUTO/SEMI-AUTO/MANUAL)
      auto-scan.md               # The automatic security check after a save (the fixed steps are security-pass.py after-save)
      muddy-water.md             # Settle, filter, verify -- the section every project's CLAUDE.md carries (S11)
      human-in-the-loop.md       # Keep the human able to notice -- the anti-approval-fatigue section (S12)
      right-question.md          # An off-subject answer is "didn't run" -- the right-question section (S16)
      approval-block.md          # How skills ask (tiers, decision-ready asks) + the agents' SAFEGUARDS disclosure line
      skill-triggers.md          # Which make-it skill, when -- the section that lets Claude reach for the skills on its own (S14)
      hostile-code.md            # X09: check for code that attacks the computer running it, before anything runs; a stop, never a fix
      deadcode.md                # Dead code: keep-list, evidence tools, SAFE/CAUTION/DANGER, cadence, deletion log, Q14 reminder
      resolve-it.md              # /resolve-it contract: outcome, autonomy, rails, phases, variations, records, pattern format
      watermark.md               # The build record and its check: what make-it writes, what GitHub verifies, the managed hook (WM01-WM04)
      ai-accounting.md           # AI cost, value and the model ladder: ledger, prices, Control Plane, spend pages, statements (AC01-AC16)
    resolve-it/
      investigator-prompt.md      # read-only evidence agent template
      writer-prompt.md            # plain-English drafts template (never sent by the agent)
      patterns/                   # shipped seed root-cause patterns (generic)
    watermark/                    # Security file list per scaffold, for the build record's check (watermark.md)
    security-audit/               # Vendored cloudflare/security-audit-skill (MIT, pinned commit, unmodified): /nemo-it's deep code audit; /fix-it reads its findings
    templates/
      app-context.md              # Template for tracking user answers -> technical decisions
    variants/
      registry.md               # Maps variant names -> definition files (read by make-it.md)
      _template.md              # Template for creating new variants
      mobile.md                 # PWA mobile variant (first implementation)
    scaffolds/
      fastapi-nextjs/             # Pre-built scaffold for FastAPI + Next.js web apps
        backend/                  # FastAPI app (auth, RBAC, models, routers, schemas, Alembic)
        frontend/                 # Next.js app (pages, components, lib, Tailwind, oklch theme)
        mock-services/mock-oidc/  # Complete mock OIDC provider (copied as-is, never regenerated)
        scripts/                  # seed-mock-services.sh template
        docker-compose.yml        # Multi-service orchestration template
        .env.example              # Environment variable documentation
        .gitignore                # Standard Python + Node.js + Docker ignores
        README.md                 # Scaffold documentation (placeholders, architecture, patterns)
      overlays/
        pwa/                      # PWA scaffold overlay (mobile variant)
          frontend/components/    # install-prompt, offline-indicator, pull-to-refresh
          frontend/lib/           # pwa.ts, use-online-status.ts
          frontend/app/           # sw.ts (service worker), offline/page.tsx
          frontend/public/        # manifest.json, icons/
```

## Scaffolds

Scaffolds are pre-built, battle-tested code foundations with `[BRACKET_PLACEHOLDERS]` for app-specific values. They encode every lesson learned from real builds so the same bugs never recur.

### fastapi-nextjs (98 files)
The primary scaffold for web applications. The Build phase copies it into the project, replaces placeholders, then generates domain-specific code on top. Provides:
- **Auth**: Complete OIDC flow (login → mock-oidc → callback → JWT cookie → /me → logout)
- **RBAC**: 5 tables (roles, permissions, role_permissions, user_roles, users), multi-role support via user_roles junction table, require_permission middleware with union semantics, admin UI with multi-role assignment
- **Frontend**: Same-origin proxy, flat AuthMe, DataTable with Excel-like filtering, sidebar, breadcrumbs, quick search, mode toggle, oklch theming
- **Docker**: Compose with health checks (127.0.0.1), entrypoint.sh for migrations, mock-oidc on dev profile
- **Mock-oidc**: Copied as-is. RSA signing, internal/external URL split, user picker, admin API
- **Activity Logs**: LogStore circular buffer, request logging middleware, REST API, admin UI page with stats/filters/auto-refresh
- **AI Prompt Management**: 6 database tables, ~25 API routes, 4 admin UI pages ("AI Instructions"), 5 reusable components (prompt-card, prompt-editor with guided mode/safety zones, safety-indicator, variable-pill, version-timeline). Card-based registry, guided editing for non-technical users, version timeline with one-click restore, "Try It" testing, "Where Used" breadcrumbs
- **Trailing-slash wrapper**: ASGI middleware that prevents Docker hostname leaks in FastAPI redirects
- **Test infrastructure**: pytest conftest with SQLite UUID compat, auth bypass fixtures, health tests, Playwright e2e scaffolding

What the scaffold does NOT provide (generated fresh per app):
- Domain models, migrations, and seed data
- Domain API routes and schemas
- Domain frontend pages
- Dashboard widgets
- External integration mock services
- Terraform infrastructure

## Variants (Plugin System)

Variants extend the standard /make-it flow with different design patterns, scaffold overlays, and guardrail checks. They are activated by CLI argument: `/make-it <variant-name>`.

### How Variants Work

- `/make-it` (no argument) = standard web-app (unchanged)
- `/make-it mobile` = web-app + PWA overlay (service workers, manifest, responsive-first)
- `/make-it <name>` = looks up variant in `variants/registry.md`, loads its definition file

A variant is always layered ON TOP of a base project type. It augments each phase (Ideation, Design, Build, Build-Verify) — it never replaces them. The variant is recorded in `app-context.json` as `"variant": "mobile"` so downstream skills (/resume-it, /try-it, /ship-it) are aware.

### Available Variants

| Variant | Command | Description |
|---------|---------|-------------|
| mobile (PWA) | `/make-it mobile` | Progressive Web App with offline support, install prompt, responsive-first layouts. Uses Serwist for service worker. Adds 8 guardrail checks (P01-P08). |

### Creating a New Variant

1. Copy `variants/_template.md` to `variants/<your-variant>.md`
2. Fill in all sections (metadata, ideation additions, design additions, scaffold overlay, guardrails, build-verify)
3. Create overlay files in `scaffolds/overlays/<name>/` if the variant needs new frontend files
4. Add a row to `variants/registry.md`
5. Add check IDs to `build-standards.md`

### Architecture

- **Registry**: `variants/registry.md` — maps variant names to definition files
- **Definitions**: `variants/<name>.md` — complete spec for a variant (questions, decisions, overlay, checks)
- **Overlays**: `scaffolds/overlays/<name>/` — files copied on top of the base scaffold during Build
- **Guardrail checks**: `[Tier N+variant_name]` format in build-standards.md (e.g., `[Tier 1+mobile]`)
- **App-context**: `variant` and `variant_config` fields track the active variant and its configuration

## Source Documents

- `AC-Vibe Code Developed Quick Start` -- Prerequisites and machine setup
- `AC-AI Vibe Coded Design Pattern Guide` -- The architectural blueprint
- `AC-Prompts for Building Enterprise Applications` -- The 14 execution prompts
- `ship-it RFC` -- The CI/CD deployment skill

## Tiered Guardrails

Guardrails are split into tiers. Tier 0 is mandatory for ALL project types. Higher tiers activate based on what's being built. See `guardrails.md` for the complete reference.

### Tier 0: Universal (every project)
- Ideation confirmed, Design documented in app-context.json, Build-verified before handoff
- `CLAUDE.md` opens with the canary (instruction-drift check) -- new projects at Build, existing ones via check S13
- `CLAUDE.md` carries the settle-filter-verify (muddy-water) principle -- new projects at Build, existing ones via check S11
- `CLAUDE.md` carries the keep-the-human-able-to-notice principle (against approval fatigue) -- new projects at Build, existing ones via check S12
- `CLAUDE.md` carries the right-question principle (an off-subject answer is "didn't run") -- new projects at Build, existing ones via check S16
- `CLAUDE.md` carries the which-skill-when section, so Claude reaches for the right skill without being asked and never starts a deploy on its own -- new projects at Build, existing ones via check S14
- CHANGELOG.md and TODO.md from day one
- No secrets in committed files, no hardcoded config values
- Input validation at system boundaries, sensitive data masked in output
- Latest stable dependencies, separation of concerns, environment-based config
- Git initialized with proper .gitignore
- Checked for hostile code before anything runs (X09): a match stops the run and only the user can clear it

### Tier 1: Web Application
- OIDC authentication, database-driven RBAC, 4 system roles, permission matrix
- Standard UI components (Breadcrumbs, DataTable, QuickSearch, ModeToggle)
- Docker Compose with mock services, seed data, system fonts only
- Scaffold foundation + domain-specific code generation

### Tier 2: IDE Extension
- Extension manifest complete, activation events scoped, SecretStorage for tokens
- Provider pattern (TreeView, DiagnosticCollection), graceful degradation
- Build produces bundled output, packaging exclusion file

### Tier 3: CLI Tool
- Argument parser, --help/--version, exit codes, structured output option

### Tier 4: Library / Package
- Package manifest, type declarations, explicit public API, no circular deps

### Tier 5: API Service
- Health check endpoint, OpenAPI spec, structured logging, consistent error format

## Standards Enforced (Tier 1: Web App)

Web applications additionally follow:
- OIDC authentication (provider chosen during Design: Azure AD, Auth0, Okta, Google, GitHub, Keycloak, etc.)
- Auth roles from application database (NOT OIDC provider claims)
- Logout via POST to backend API (NOT GET links)
- Database-driven RBAC with 5 tables (roles, permissions, role_permissions, user_roles, users.primary_role_id FK)
- Multi-role model: users can have multiple effective roles via user_roles junction table; permissions are the union across all roles
- Page-level CRUD permissions (resource.action format, auto-generated per page)
- 4 system roles (Super Admin, Admin, Manager, User) seeded in migration
- Custom roles with dynamic permission sets via admin UI permission matrix
- User provisioning from OIDC directory only (no email invites)
- require_permission(resource, action) middleware on all route handlers (never role string checks)
- M.A.C.H. architecture principles
- System fonts only (no external font CDNs -- safe behind SSL-inspecting proxies)
- Mock services for local development (mock-oidc + per-integration mocks)
- Mock service seed script (scripts/seed-mock-services.sh)
- Service client endpoints verified against mock API contracts
- Database seed data matching mock-oidc users (oidc_subject alignment)
- Environment-based service switching (no code branching for dev vs prod)
- Input validation on all endpoints
- Parameterized database queries
- Security headers before production
- Terraform generated as DevOps handoff artifact (user never applies)

## Deployment Lifecycle

The user's world is simple: describe, verify, say "ready." Everything else is automated.

```
/make-it -> Build new app in Docker sandbox, push to GitHub
/retrofit-it -> Upgrade existing app with production foundations (OIDC, RBAC, Docker, etc.)
/resume-it -> Iterate (security scanner auto-fixes, user verifies idea works)
/wrap-it -> Save progress, shut down app, prep state for next session
/argo-it -> Generate K8s manifests from Docker Compose, merge to deploy branch for Argo CD
/ship-it -> Hand off to CI/CD
  CI/CD Automation -> Scan, auto-remediate, send back for verification
  /try-it -> User verifies app still works
  /ship-it -> Recheck, deploy to dev
  User confirms prod-ready -> Production checks -> Deploy to prod
```

See `ship-it-guide.md` for the full lifecycle, CI/CD automation contract, and security scanner integration.

## Shared Build Standards

`build-standards.md` is the **single source of truth** for what a compliant application looks like. All three skills reference it:

| Skill | How it uses build-standards.md |
|-------|-------------------------------|
| `/make-it` | Build-verify Part A runs all checks for active tiers; Part B runs every check marked `[LIVE]` on the running app |
| `/retrofit-it` | Verify phase runs all checks + retrofit-specific preservation checks |
| `/resume-it` | Catch-up scan compares project against latest checks, surfaces gaps; after a change that touches a `[LIVE]` check that calls no paid AI provider and leaves no test records, its live pass runs that check on the running app |

Each check has an ID (S01, A01, R01, etc.), a tier, and a severity:
- `[BLOCK]` -- must pass before handoff
- `[FIX]` -- auto-fix if failing
- `[WARN]` -- note in TODO.md

When build-standards.md is updated with new checks, `/resume-it` automatically detects the gap on the next run and suggests the missing patterns. This eliminates drift between skills.

## Build Quality

The build process has six layers:
1. **Foundation** -- Scaffold provides pre-verified auth, RBAC, Docker, and UI components (these patterns were debugged once and never regenerated)
2. **Prevention** -- Prompts and build instructions encode lessons learned (API contract verification, seed data alignment, Alembic syntax rules)
3. **Detection** -- Build-verify silently starts the app and tests auth flow, API endpoints, page content, and permission boundaries before the user sees anything
4. **Security Hardening** -- Build-verify Part D runs an automatic security scan (static analysis, dependency audit, AI safety checks) and auto-fixes findings in a self-healing loop (up to 3 cycles) before the user ever sees the app. It then runs a deep code audit (`quick` profile; the whole app on the first build, only what changed after that) and fixes every confirmed Critical and High logic flaw -- failing test first, smallest fix, a fresh agent's re-check, one commit each (check V17). For scanner findings only mechanical AUTO-class fixes are applied silently; remaining findings go to TODO.md. A Critical finding still open holds hand-off: the app is not shown as ready until it is fixed. This logic is fully internalized in /make-it (via `build-verify-security.md` + `fix-strategies.md`) -- no separate skill installation required. Standalone /nemo-it is the GRC attestation that the code was scanned for AI-safety and security problems (report only); with /fix-it it also serves teams needing interactive triage or deeper analysis (OWASP ZAP, SQLMap, behavioral AI testing, and a multi-agent deep code audit whose Critical and High findings /fix-it fixes without asking on a `fix-it/<date>` branch -- test first, independently re-checked, never merged by the skill). After the build, every save a make-it skill makes is followed by a quick scan of what was saved (`auto-scan.md`; the fixed steps are `security-pass.py after-save`): a simple finding is fixed, checked and added at once, anything else goes to TODO.md, and before a ship the build's security pass runs again (at /resume-it's hand-off to /ship-it; before each /argo-it ask to send it only looks, and fixes nothing) and a Critical finding it finds still open holds the send (one whose fix is outside the app's code, or in a left-out item or the go-live record, is told and does not hold; for a password or key in that record, /resume-it waits until it is taken out or the person says to go on); while a build is held, the app's own checks, where it has them, refuse `git push`.
5. **Demo** -- /try-it presents the verified app to the user; its fix cycle is a safety net, not the primary quality mechanism
6. **Catch-up** -- /resume-it scans existing projects against the latest build-standards.md and applies any new patterns
