#!/usr/bin/env bash
# E12-S6 (the owner's calls, 2026-11-21 "/resume-it starts the app and runs the live checks: yes, after a relevant
# change", and 2026-11-22 D1 "Split: must-pass now", D2 "/resume-it: free and reversible checks only"): a must-pass
# rulebook row whose method is checking the running app is checked on the running app.
# Contract these checks pin:
#   - build-standards.md says once what `[LIVE]` means; every row in the floor (the 32 must-pass live rows, in
#     any of its three files) carries it.
#   - The mapping is read from the files, never from a list kept here: every `[LIVE]` row is named in the title of
#     exactly one step of /make-it's build-verify Part B and every row a step names is `[LIVE]` (ACV03 is the one
#     exception: 33b names it and it is deferred, unmarked); a step that names several rows has a unit for each; each
#     row has an item that acts on the running app, item by item, not a file read anywhere in the step.
#   - The whole of Part B is pinned, unit by unit, as an exact list: a reworded, added or dropped unit fails.
#   - /make-it's "no reachable AI provider" rows are exactly the rows /resume-it's table does not run because they call
#     the AI provider; the table covers every `[LIVE]` row once; the live pass is pinned whole.
#   - /retrofit-it's Part B is /make-it's by reference; the skill tables say how live rows run.
# Paper case the wording must catch (proof run 2, bug 3): `create_note`'s `Depends(require_permission("notes",
# "create"))` replaced by `Depends(get_current_user)`. R04's file check names `POST /api/notes/` (a write route with no
# require_permission, not on the public list); step 28 c expects 403 for it as the lowest role because `notes.create` is
# in the app's permission list and not in that role's /auth/me, read from the seed, never from the router being checked.
# A wording test is a tripwire, not a proof: it catches a step dropped, renamed away, turned into a file read or
# loosened, not an agent skipping a step it read, and not a step that does the wrong thing in the right words.
# Usage: test-live-checks-have-steps.sh [ROOT]. With no ROOT it checks this repo, then proves the checks fail on
# opposites.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"; SELF="$root/scripts/$(basename "$0")"
R="${1:-$root}"; cd "$R"
fail=0
ok()  { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
# the whole run's stderr is caught; the last check fails on any of it (a Python error reads as a pass otherwise)
ERRF="$(mktemp)"; TMPD="$(mktemp -d)"; exec 4>&2 2>"$ERRF"; trap 'cat "$ERRF" >&4; rm -rf "$ERRF" "$TMPD"' EXIT

BS=.claude/make-it/references/build-standards.md; BS2=.claude/make-it/references/build-standards-2.md; BSF=.claude/make-it/references/build-standards-features.md
BSA=.claude/make-it/references/build-standards-ai.md; MK=.claude/commands/make-it.md; RS=.claude/commands/resume-it.md
RF=.claude/commands/retrofit-it.md; CM=CLAUDE.md
FILES="$BS $BS2 $BSF $BSA $MK $RS $RF $CM .claude/make-it/scaffolds/fastapi-nextjs/frontend .claude/make-it/scaffolds/nextjs-fullstack/src"

# The 32 must-pass rows whose method is checking the running app (E12-S6 step 0, split by D1). A floor, not the
# mapping: a row may gain [LIVE]; none of these may lose it.
FLOOR="V02 V03 V04 V05 V06 V07 V11 V12 V13 V14 V16 F09 F10 F11 F14 AI01d AI11 AI12 AI13 BN03 BN04 BN05 BNV01 BNV02
BNV03 AC02 AC04 AC11 AC12 ACV01 ACV02 P03"

cat > "$TMPD/bs.pin" <<'PIN'
- `[LIVE]` after the severity = the check's method is checking the running app: a request, a browser
  action, an upload, a restart with one setting changed, or a command in a running container. /make-it's
  build-verify Part B has a step that names it; /resume-it runs that step in its live pass after a
  change that touches the check's area, when the check calls no paid AI provider and leaves no test
  records (its live-pass table says which).
PIN
cat > "$TMPD/partb.pin" <<'PIN'
**PART B: Live verification (start the app and test it)**

**Rows checked on the running app.** Each step in Part B names, in its title, the rulebook rows
it checks, and every row marked `[LIVE]` in `build-standards.md` is named by one of them. A row
or step whose feature the app doesn't have ("Skip unless", "Only when") is N/A: reported as N/A,
never as NOT RUN, and not written to TODO.md. A check that could not run goes in TODO.md as NOT
RUN with its reason, never as passed. A check today's scaffold itself can't pass (step 28 b's
page guard, step 31 f's known pages) is KNOWN, from the scaffold: counted and said plainly, not a
FAIL, and the fix cycle doesn't touch it. "As User" means signed in as that role's test user, the
way step 25 signs in. Never print a key or token value: not in a command, a log or the results.

**Browser items** (marked "in a browser") need the rendered page: curl gets only the page's
shell, because the pages render in the browser. They use the app's own Playwright in `e2e/`, on
the host, installed once by step 22b. When step 22b couldn't install it or it can't launch, the
item is NOT RUN with the reason "no browser here" and the install's reason, never FAIL, and the
build goes on.

**Write steps run only in a temporary copy.** A write step creates, changes or deletes a record
or a setting, or restarts the backend: step 26 a's create, update and delete; 26 e's, 28 c's
and 29 c's requests to write routes (sent to be refused: a broken guard would let them act);
30 c; 33 a-c; the chat message or agent run that "No reachable AI provider" sends to find out;
all of 33a except BNV03 (c), which only reads; and all of 33b, 33c, 33d, 33e, 33f, 33g and 33h. Every other step only reads, and runs against the running app as written. Nothing in
Part B ever cleans up a database, and no write step is ever sent to the app's own: not in a
brand-new build either, so a new app doesn't start life with the test's leftovers.
Every build, new or existing, and /retrofit-it run the write steps in a temporary copy of the
app's stack, with its own Compose project name, its own empty database volume and its own ports,
named and offset the way `scripts/worktree.sh` does it for a worktree. The person's own
containers, volumes and database are never written to, never stopped and never restarted.
/resume-it's live pass starts no copy, so there the write steps are NOT RUN. In this order:
    1. `count > before` (the person's database; it only reads): each table's rows, and the
       database's own count of inserts, updates and deletes for it.
    2. Put the write steps' commands in one script and run it with `wt_run bash <script>`. It
       checks first, and starts and removes nothing when the check refuses. The copy is used
       only on a set-up make-it's build produces
       (`~/.claude/make-it/scripts/stack-check.py`, an allow-list): the scaffolds' services and
       the mock services the build generates (`mock-<name>`, in the dev profile, built from
       `./mock-services/mock-<name>`), using only the options those use; one network, the
       project's own; every volume the project's own, and no folder of this computer mounted;
       the address settings the scaffolds know, each read for certain and pointing at one of
       the copy's own services or its own published port; any other setting that holds an
       address only when it points at one of the copy's generated mocks; no cloud storage named
       by its keys. Anything else, or anything it can't read, gets `NOT RUN: your app's set-up
       isn't one make-it's build produces ([the first reason]), so I did not run the test that
       creates, changes and deletes a record`. The copy is started with every AI-provider
       address and key setting emptied, so it can never call a paid or outside AI service: the
       write steps that need the AI provider (the rows "No reachable AI provider" lists) are
       NOT RUN in the copy, with the reason "needs your AI provider; not tested in the
       temporary copy", and the rest of the write steps run. Then it removes a copy left by
       a session that died, starts the copy, runs the script inside it (`docker compose` and
       the ports are the copy's, the app is at `http://localhost:$FRONTEND_PORT`; sign in there
       as step 25 does) with a time limit of 30 minutes, and removes the copy on every way out:
       finished, failed, interrupted or out of time. `NOT RUN: [reason]` (the set-up isn't one
       the build produces, the copy didn't start, the time ran out): every write step not yet
       done is NOT RUN with that reason, and the build goes on.
    3. `count > after`, then compare the two: they must be identical, rows and counters. A
       difference is a FAIL naming the table, "the write test wrote to your own database,
       where it must never write", at the top of TODO.md.
Say in the results what happened, never more:
- `copy removed`, and no `NOT RUN`: "I tested creating, changing and deleting a record in a
  temporary copy of your app, then removed the copy."
- `NOT RUN: your app's set-up isn't one make-it's build produces ...`: say that sentence as it is.
- any other `NOT RUN: [reason]`: "I didn't test creating, changing or deleting a record: [reason]."
- `COPY LEFT: [name]`: "I could not remove the temporary copy of your app ([name]). Remove it
  with: docker compose -p [name] --profile dev down -v", at the top of TODO.md.
```bash
# Run in the app's folder. <db> is the database service in docker-compose.yml (db in the scaffold).
# Every `docker compose` here that reads or starts the stack uses the profile the build starts the app with (step 22).
APP="$(env -u COMPOSE_PROJECT_NAME docker compose --profile dev config 2>/dev/null | sed -n 's/^name: //p')"   # the person's project
q() { docker compose -p "$APP" exec -T <db> sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -At'; }
# count: for each table of the person's database, name|rows, then the database's own counters,
# name|inserts|updates|deletes (it only reads; the wait lets Postgres write its counters down)
count() { printf '%s\n' "SELECT string_agg(format('SELECT %L, count(*) FROM %I.%I', table_name,
  table_schema, table_name), ' UNION ALL ' ORDER BY table_name) FROM
  information_schema.tables WHERE table_schema = 'public' AND table_type = 'BASE TABLE'
  \gexec" | q; printf '%s\n' "SELECT pg_sleep(11);" "SELECT relname, n_tup_ins, n_tup_upd, n_tup_del FROM pg_stat_user_tables WHERE schemaname = 'public' ORDER BY relname;" | q; }
# the copy's project name and port offset, the way scripts/worktree.sh derives a worktree's
# (but only variables whose name ends in PORT are offset: WORKERS:-4 is not a port)
WT="$(printf '%s-%s' "$(basename "$PWD")" make-it-write-test | tr '[:upper:]' '[:lower:]' | tr -c 'a-z0-9_-' '_')"
WTENV="${TMPDIR:-/tmp}/$WT.env"
wt_ok=   # set by wt_check alone, when every check has passed
# wt_check: every check, before anything is started or removed. It starts nothing and removes nothing.
wt_check() {
  wt_ok=; local why off
  docker info >/dev/null 2>&1 || { echo "NOT RUN: Docker isn't running"; return 1; }
  [ -n "$APP" ] && [ "$WT" != "$APP" ] || { echo "NOT RUN: a temporary copy can't be told apart from your app"; return 1; }
  off=$(( ($(printf '%s' "$WT" | cksum | awk '{print $1}') % 80 + 1) * 100 ))
  { echo "export COMPOSE_PROJECT_NAME=$WT"
    # every AI-provider address and key setting, emptied: the copy can never call a paid or outside AI service
    python3 -I "$HOME/.claude/make-it/scripts/stack-check.py" ai-settings | while read -r var; do echo "export $var="; done
    grep -oE '\$\{[A-Z0-9_]*PORT:-[0-9]+\}' docker-compose.yml | sed -E 's/\$\{([A-Z0-9_]+):-([0-9]+)\}/\1 \2/' \
      | sort -u | while read -r var def; do echo "export $var=$(( def + off ))"; done; } > "$WTENV"
  # the copy is used only on a set-up make-it's build produces (an allow-list, in stack-check.py):
  # the first thing that isn't is named in plain words, never a setting's value
  why="$( . "$WTENV"; docker compose -p "$WT" --profile dev config --format json 2>/dev/null \
    | python3 -I "$HOME/.claude/make-it/scripts/stack-check.py" copy "$WT" )" \
    || { echo "NOT RUN: your app's set-up isn't one make-it's build produces (${why:-its settings could not be read}), so I did not run the test that creates, changes and deletes a record"; rm -f "$WTENV"; return 1; }
  wt_ok=1
}
# wt_stop: remove the copy with its volume. Only after wt_check has passed here (down -v removes a
# volume with a fixed name whatever project it is given), and only the project named exactly $WT.
wt_stop() { [ -n "$wt_ok" ] && [ -n "$APP" ] && [ "$WT" != "$APP" ] || return 1
  docker compose -p "$WT" --profile dev down -v --rmi local --remove-orphans; }
# wt_run COMMAND...: check, make the copy, run COMMAND inside it with a time limit (WT_LIMIT
# seconds), and remove the copy on every way out -- done, failed, interrupted, out of time
wt_run() {
  local r=1 pid=
  wt_check || return 1
  trap 'kill "$pid" 2>/dev/null; wt_stop >/dev/null 2>&1' EXIT; trap 'exit 130' INT TERM HUP
  wt_stop >/dev/null 2>&1   # a copy left by a session that died
  # start it: the app's own start runs its migrations and seed on the empty database
  if ( . "$WTENV" && docker compose -p "$WT" --profile dev up -d --build --wait && bash scripts/seed-mock-services.sh >/dev/null ); then
    ( . "$WTENV"; exec perl -e 'alarm shift; exec @ARGV' "${WT_LIMIT:-1800}" "$@" ) & pid=$!
    wait "$pid"; r=$?
    [ "$r" -ne 142 ] || echo "NOT RUN: the write test ran out of time"
  else
    echo "NOT RUN: the temporary copy didn't start (a port is taken, a migration failed, or its sign-in seed failed)"
  fi
  if wt_stop >/dev/null 2>&1; then echo "copy removed: $WT"; else echo "COPY LEFT: $WT"; fi
  rm -f "$WTENV"; trap - EXIT INT TERM HUP; return "$r"
}
```

21. **SSL-inspecting proxy check** -- Before any Docker build or pull, learn which security
    tools are running (the pause ask below matches /try-it step 1's ask and answers, apart from
    the stop message):
    ```bash
    # Check each common SSL-inspecting proxy separately, so every running one is named.
    # Bracketed first letter: the pattern can never match its own shell's command line.
    for p in '[Z]scaler' '[N]etskope' '[G]lobalProtect'; do
      pgrep -f "$p" >/dev/null 2>&1 && echo "$(echo "$p" | tr -d '[]') running"
    done
    ```
    A tool found running is only a name so far: try the build (step 22) first, and ask only
    when a build or pull fails with a TLS/certificate error. Then the user has to pause the tool
    themselves, and this is a high-stakes stop (per the approval block): they are turning off a
    security tool on their own computer, so they pick the specific tool -- never a plain "done".
    Fill `[TOOL]` with every name the check printed (Zscaler, Netskope or GlobalProtect; all of
    them if more than one matched). If the check found nothing, use "your network security tool
    (often Zscaler, Netskope or GlobalProtect)" and the 'I don't have a tool like this' option.

    Tell user: "Before I can put your app together, I need you to pause [TOOL] for a little
    while. The download just failed in the way these tools make it fail[if detected: ', and I
    can see [TOOL] running on your computer']. While it's paused, that tool isn't checking your
    computer's internet traffic -- nothing about your app or your files changes. If it offers a
    time limit, it turns itself back on when that runs out; either way, I'll remind you to turn
    it back on as soon as I'm done downloading, whether or not everything worked. Normally I
    handle everything myself; this is the one thing I can't do for you.
    The one thing to check: it's your company's tool and you're allowed to pause it. If you're
    not sure, pick 'Not sure, or I can't' and I'll stop here instead.
    [Only when the check found nothing: 'If you don't have a tool like this, pick 'I don't have a tool
    like this' and I'll keep working on the download problem myself.']
    To pause it: find [TOOL] in your menu bar or system tray, choose 'Disable' or 'Pause,' and
    if it asks, pick a time long enough for the downloads. Then pick what you did:
    - **I paused [TOOL]** [one option per tool the check named]
    - **Not sure, or I can't** -- I'll stop here.
    [Only when the check found nothing: - **I don't have a tool like this**]"

    **Wait for their pick.** "I paused [TOOL]" means go, unless "Not sure, or I can't" is picked with it: then it is a stop. When `[TOOL]` names more than one tool,
    every one of them must be picked before the build is retried; ask about the ones still
    missing. If they say how long they paused it for, note it as that tool's `[TIME]`; it is not
    asked for. "Not sure, or I can't" means stop; "I don't have a tool like this" (offered only
    when the check found nothing) means the tool wasn't the cause -- go back to step 22's normal diagnosis
    and keep fixing, and don't offer this pause again this run (a later certificate error gets the
    normal diagnosis, not this ask); a plain 'done' or 'ok' is not a pick -- show the options
    again. Do NOT retry Docker builds while the tool is active. On stop: if they already said
    they paused any tool, give it the reminder below first; then tell them in a few lines that
    their app can't be put together on this network [if detected: 'while [only the tools still
    running] is running' / otherwise: 'while something is blocking the downloads']; to ask
    whoever manages their computer to allow Docker image downloads; that their project files are
    saved in [PROJECT_DIR] so nothing is lost; and that once the downloads are allowed, they open
    that folder, run /resume-it and say "finish building my app". Before stopping, add one line
    to TODO.md: "Finish the build: read ~/.claude/commands/make-it.md and its
    <execution_context>, then run build-verify from Part B (step 21) in this folder." (Agent
    note: no `.make-it-state.md` exists yet; /resume-it reads app-context.json and scans the
    folder instead.)

    Only if the user actually paused a tool: once the downloading is over -- the builds and
    pulls worked, or you've stopped trying -- remind the user, naming every tool they said they
    paused: "All done with the heavy lifting! You can turn [TOOL] back on now[if a time was
    given: ' -- no need to wait out the [TIME] you gave it']." No pause (never asked, or 'I don't
    have a tool like this'), no reminder.

22. **Build and start containers:**
    ```bash
    docker rm -f "<project>-live-check" 2>/dev/null   # a leftover changed-setting run (see below)
    docker compose --profile dev build 2>&1
    docker compose --profile dev up -d 2>&1
    ```
    If the first command printed a name, it removed a leftover changed-setting run: note "Removed
    a leftover <project>-live-check container" in the results, and after the start above also run
    `docker compose --profile dev up -d --wait --force-recreate <backend>` so the backend gets its
    network back. Every other service starts as usual.
    If build fails, diagnose silently, fix, and retry (up to 3 attempts). A TLS/certificate
    error is the one exception: that is step 21's security-tool ask, then retry.
    If port conflicts occur on `up`, remap conflicting ports and retry.

22b. **Install the browser for the browser items, once:** the same Chromium /try-it's smoke
    test downloads. No `e2e/package.json` in the app (a Next.js full-stack app has none) → install
    nothing: every browser item is NOT RUN with the reason "no browser here: this app has no
    browser test setup (no `e2e/` folder)". Otherwise, in a sub-shell, so the next step still
    runs in the app's folder:
    ```bash
    (
      cd e2e || exit 1
      if node -e "require('@playwright/test').chromium.launch().then(b => b.close())" >/dev/null 2>&1
      then echo "browser ready"   # already installed: nothing is downloaded
      elif [ -f package-lock.json ]; then npm ci && npx --no-install playwright install chromium
      else npm install --no-save --no-package-lock && npx --no-install playwright install chromium
      fi
    )
    ```
    `npm ci` installs the exact Playwright version `e2e/package-lock.json` names and writes no
    new file; an app built before the scaffold shipped that lock file installs without writing
    one. Then run the launch line again, `(cd e2e && node -e "...")`. It works → the browser
    items run. It fails (the install failed, Node.js or npm isn't on this computer, or Chromium
    won't start) → every browser item is NOT RUN with the reason "no browser here: [the install's
    reason]", never FAIL, and the build goes on. Only when it downloads, tell the user:
    "Downloading a test browser (Chromium, about 300 MB, once) so I can check your app's pages
    the way a person sees them." Nothing is asked.

23. **Wait for all services to be healthy (V02)** -- poll health endpoints for each service
    (timeout 120s per service). If a service fails, read logs, fix, restart.

24. **Run the mock service seed script (V03):** Only against this project's own services: the
    script takes its ports from `MOCK_OIDC_PORT` and `FRONTEND_PORT` (or `APP_PORT`), from the
    environment or the project's `.env`, as `docker-compose.yml` does (check M02). If it still has
    a literal port, fix it first (M02); never run it as it is, because in a worktree or copy it
    would write to another app's sign-in service.
    ```bash
    bash scripts/seed-mock-services.sh
    ```
    If the script fails, diagnose and fix. The mock services must have the correct users
    and data before any testing begins.

25. **Test the auth flow end-to-end for EACH role (V04):**
    For each role defined in app-context.json:
    a. Navigate to the app URL
    b. Follow the login flow through mock-oidc (use login_hint for the role's test user)
    c. Verify the callback completes and a JWT cookie is set
    d. Verify /auth/me returns the correct role from the DATABASE (not just "user")
    e. In a browser: verify the dashboard loads with content
    f. Test logout (POST to /auth/logout, verify JWT cookie is cleared, verify 401 after)

    If ANY role gets the wrong permissions (e.g., admin shows as "user"), this means the
    auth callback is not reading roles from the database. Fix the callback code and retest.
    A role with no test user in the mock sign-in seed is an M02 gap (one user per role): add the
    user to `scripts/seed-mock-services.sh` and, for the database, in a new migration -- never an
    edited one, which a database that already exists would not apply -- then test that role; it
    is not skipped.

26. **Test every API endpoint (V05):**
    For each API route in the app (with a valid JWT): the routes, their methods, required query
    parameters and request bodies come from `GET /openapi.json`; ids and values come from the seed
    data (a GET of the list first).
    a. Call the read routes (GET) as a role allowed to use them. Write routes only as create, then
       update, then delete of this step's own test record per resource, its name or title starting
       `live-check-test-`, never a seed record; a resource with no create route isn't written.
       These writes are a write step: they run where "Write steps" above says, and nowhere else.
       Routes that call the AI follow the no-provider rule below. Routes that run a job or issue
       a statement (`run`, `replay`, `curation` or `statement` in the path, and the daily job)
       aren't exercised by V05: V16 covers batch agent runs and BNV02 curation, where they apply;
       name the rest in the results as not exercised.
    b. Verify 2xx response
    c. Verify response is valid JSON with expected structure
    d. Verify list endpoints return NON-EMPTY arrays where the seed data has rows for them. A
       list the seed leaves empty on a fresh app (audit logs, statements, results of a job not
       yet run) passes with an empty array; note it. A 422 for a request built from the schema is
       a FAIL; a 422 from a missing required parameter means the request was wrong: fix it.
    e. Verify permission-protected endpoints return 403 for unauthorized roles

27. **Test every page (V06):**
    For each page defined in app-context.json (with a valid JWT):
    a. Request the page URL
    b. Verify it loads (200)
    c. In a browser: verify it has meaningful content (not empty tables, not "no data found")

28. **Test permission boundaries (V07):**
    For each role, signed in as in step 25, verify:
    a. Can access pages/endpoints they SHOULD access
    b. Gets rejected from pages/endpoints they should NOT access: a 403, a redirect, or (in a
       browser) a page that shows a refusal and none of its data or working controls. A page
       that renders its normal shell with an empty table isn't refused. On an app from today's
       scaffold it is KNOWN, from the scaffold: "the page isn't guarded, only its data". Part C
       doesn't add a page guard for it: the scaffold has no page-guard pattern
       (its pages gate buttons with `hasPermission`, and `(auth)/layout.tsx` only sends a
       signed-out person to the sign-in page).
    c. Write refusals. The expected answer never comes from the route's own code, which is what
       is being checked. A write route R04's file check (Part A) named as unguarded is a FAIL
       from the file alone and gets no request: with no guard, a request would run. Never sent
       either, and reported "not probed: an empty request could act": a DELETE; a route whose
       path takes no id or slug and whose request body has no required field in `/openapi.json`
       (an empty request could run it, like "mark all read"); and a route whose path has
       `delete`, `purge`, `reset`, `clear`, `import`, `sync`, `send`, `resend`, `email`, `notify`,
       `mark`,
       `run`, `replay`, `test`, `curation`, `statement`, `messages`, `chat`, `agents`, `revert`,
       `restore`, `archive`, `publish` or `bulk`. A word counts only as a whole word of the path
       (the path split at `/`, `-`, `_`, `.`, `{`, `}` and each capital letter; a plural `s` still
       counts), never as letters inside a longer word: `/api/notes/{id}/mark-read` and
       `/api/emails/{id}` are skipped, `/api/bookmarks/{id}` is not. R04's file check is their
       check, and each counts as not run in the results sentence, with the reason "an empty
       request could act". Every other
       POST, PUT and PATCH route gets these requests, sent to the exact path it declares
       (trailing slash included) with an empty JSON body `{}`, and an id or slug no record has
       where the path takes one:
       - Signed out: expect 401.
       - As the seeded role with the fewest permissions, sent only when that role LACKS the
         route's permission: map the route to a permission from its
         path and method: the first path segment after `/api/` (after `/api/admin/`, with
         `admin.` in front) is the resource, and POST is `create`, PUT or PATCH `update`, DELETE
         `delete` -- `POST /api/notes/` is `notes.create`, `PUT /api/admin/settings/{key}` is
         `admin.settings.update`. Look it up in the app's own permission list (its seed, or
         `app-context.json`'s permission matrix); not there, try `admin.<resource>` (the scaffold
         guards `/api/users` with `admin.users`). Expect 403. A route whose permission can't be found that way is NOT RUN for
         that route, named in the results with the reason "no permission matches this route";
         never skipped silently.
       A 308 is the frontend's proxy moving a trailing-slash path: follow it with the same method
       and body (`curl -L`); the answer after it is the result, and a 308 alone is neither.
       FastAPI checks `require_permission` before the body, so a refused request writes nothing.
       Fail: 422 (it got past a missing guard to the body check; nothing was written), 404 (past
       it to the lookup), or 2xx (it wrote a record: name it from the response, delete it as
       Super Admin through its own route, and if it can't be deleted, put it at the top of
       TODO.md). In a stack whose permission check doesn't come first, this item is NOT RUN
       with the reason "writes can't be probed safely here".

29. **Test Activity Logs (web-app and api-service only):**
    a. Verify GET /api/admin/logs/stats returns valid stats (buffer_size, total_received, etc.)
    b. Verify GET /api/admin/logs/events returns non-empty results (after app has handled requests),
       and that a signed-in request's event names that user in `user_email` (L09)
    c. Verify DELETE /api/admin/logs/events returns 403 for non-admin roles
    d. Verify the Admin UI Activity Logs tab loads with stats cards and event table

30. **Test Notifications (web-app and api-service only):**
    a. Verify GET /api/notifications/count returns valid { unreadCount } for authenticated user
    b. Verify GET /api/notifications returns notifications scoped to the logged-in user
    c. Verify PATCH /api/notifications with { ids: [...] } marks a notification as read
    d. Verify the bell badge shows correct unread count per role (different users see different counts)
    e. Verify notifications reference real seeded entity IDs (relatedEntityId is not null for at least some)

31. **Test DataTable features on every list page (V12):**
    For each page that displays tabular data:
    a. In a browser: open the page and verify it shows DataTable markup:
       - Pagination text (e.g., "Page 1 of") and page size selector
       - Column header buttons (not plain `<th>` text)
       - Toolbar area with search input and/or filter buttons
    b. In a browser: verify data rows exist (seed data must populate -- no empty "No results"
       state)
    c. Verify the page source imports from `@/components/data-table` (read the page .tsx file)
    d. Verify column definitions use `DataTableColumnHeader` (provides Excel filtering + sorting)
    e. Verify `storageKey` prop is set (enables state persistence)
    f. Grep all page files for raw `<table` usage -- any match outside the DataTable
       component files themselves is a U06 violation. Fix by replacing with DataTable. Until the
       scaffold is fixed, its own admin pages have raw tables: a match in
       `frontend/app/(auth)/admin/settings/page.tsx`, `frontend/app/(auth)/admin/roles/page.tsx`
       or `frontend/app/(auth)/admin/logs/page.tsx` (fastapi-nextjs), or
       `src/app/(authenticated)/admin/roles/page.tsx` (nextjs-fullstack), is KNOWN, from the
       scaffold (reported once, not a FAIL, not fixed). A raw table in any
       page the build generated is still a FAIL.

32. **Test theme toggle (V13):**
    a. Verify `<ModeToggle />` appears in the authenticated layout header (read the layout file)
    b. Verify `<ThemeProvider>` wraps the app in root layout
    c. Verify `globals.css` has both `:root` and `.dark` CSS variable blocks
    d. Verify `tailwind.config.ts` has `darkMode: "class"`
    e. Grep all `.tsx` page files (under `app/(auth)/`) for hardcoded colors:
       - Pattern: `#[0-9a-fA-F]{3,8}` or `rgb(` or `hsl(` or `oklch(`
       - Any match in a page file is a U09 violation (colors must use CSS variables or
         Tailwind semantic classes so they respond to the theme toggle), except inside an
         `@media print` rule: print output is black on white whatever the theme
       - Fix by replacing with `var(--*)` CSS variables or Tailwind classes
    f. Verify the ModeToggle component uses the `mounted` state pattern (prevents hydration errors)
    g. In a browser, as User: open the dashboard and use the mode toggle to pick light, then dark
       (the scaffold's toggle steps through light, dark and system). Expect: the `<html>` class
       switches between `light` and `dark`, localStorage `theme` holds the choice, and the choice
       stays after a reload. Fail: the class doesn't change, or a page keeps one theme.

33. **Test File Upload (V11) (if app has Documents page or upload feature):**
    a. Upload a valid PDF via the upload API endpoint -- verify 200 with extracted text
    b. Upload an image -- verify 200 with base64 content
    c. Upload an oversized file (> MAX_FILE_SIZE) -- verify 413 rejection
    d. Verify Docker volume mount exists: `docker exec {container} ls /app/data/documents`
    e. **CRITICAL**: Grep source for `from 'pdf-parse'` or `import('pdf-parse')` -- if found,
       this is F03 violation. Must use `require('pdf-parse/lib/pdf-parse')` instead.
       The default import crashes in production Docker with ENOENT on test data file.
    f. Verify DOCUMENTS_PATH and UPLOAD_CACHE_PATH in docker-compose.yml environment block

**The changed-setting run** (steps 33c, 33d, 33f and 33g use it). `<backend>` is the app's
backend service as its `docker-compose.yml` names it (`backend` in the scaffold). `<run>` is
`<project>-live-check`, where `<project>` is the `name` in `docker compose config --format json`,
so two worktrees never share one. In this order:
    1. `docker rm -f <run>` (a leftover from an earlier run), then `docker compose stop <backend>`.
    2. `docker compose run -d --service-ports --use-aliases --name <run> -e <SETTING>=<value>
       <backend>`. Without `--use-aliases` the frontend can't find the backend by its service
       name, and every request through the app fails.
    3. Wait at most 60 seconds, reading `docker inspect -f '{{.State.Status}} {{.State.ExitCode}}'
       <run>` and the backend's health URL once a second, then run the check.
    4. **Put it back, always** -- whether the check passed, failed, was cut off or errored:
       `docker rm -f <run>`, then `docker compose --profile dev up -d --wait --force-recreate
       <backend>` (a plain start can leave the backend with no network after a hard kill), then
       one request through the app's frontend that reaches the backend. Write in the results that the
       normal backend is back, healthy and reached through the frontend; if it isn't, fix that
       before any other check.
    Never edit `.env` for it, and never leave `<run>` behind. If this session dies mid-run, the
    next start (step 22, or /resume-it's live pass) removes the leftover `<run>`. "The AI address unreachable" means
    `http://127.0.0.1:9` in the setting the provider reads: `AZURE_AI_FOUNDRY_ENDPOINT`
    (anthropic_foundry), `ANTHROPIC_BASE_URL` (anthropic, read by the Anthropic SDK),
    `OPENAI_BASE_URL` (openai, read by the OpenAI SDK), `OLLAMA_BASE_URL` (ollama). claude_agent
    has none: use `CLAUDE_CODE_OAUTH_TOKEN=` (empty) instead.

**No reachable AI provider** (steps 33a-33h). A default build may have none: `claude_agent` ships
with an empty token, and the scaffold has no mock AI provider. Before these steps, read the
provider's key in the backend without printing it (`docker compose exec <backend> sh -c '[ -n
"$<KEY>" ] && echo set || echo empty'`, with `<KEY>` one of `AZURE_AI_FOUNDRY_API_KEY`,
`ANTHROPIC_API_KEY`, `OPENAI_API_KEY`, `CLAUDE_CODE_OAUTH_TOKEN`; ollama has no key) and, as User,
send one chat message or trigger one agent. An empty key, or an
answer that says the AI is unavailable, means there is no reachable provider. Then these rows are
NOT RUN with the reason "no AI key yet" -- never FAIL, and never fixed: V14, V16, F10, F11, AI11,
AI12, AI13, BN03, BNV01, BNV02, AC02, AC04, ACV01. With no key, or with a provider whose prices
are $0 (claude_agent's are), these are NOT RUN with the reason "needs a configured, priced AI
provider" -- never FAIL, and never fixed: AC12, ACV02. So is AC11's agent-off check; its 403 and
audit checks run either way. These need no provider and run either way: AI01d, BN04, BN05,
BNV03. A default build has no key, so it can't catch a broken budget cap: that needs a mock AI
provider, which the scaffold doesn't have yet.

33a. **Test brain layer (BNV01-BNV03)** -- Skip if brain_features.enabled != true
    a. **BNV01: Brain context influences AI responses** -- With BRAIN_FEATURES_ENABLED=true
       and seed memories in place, send a chat message to an AI agent. Verify the response
       reflects memory context (e.g., if seed memory says "prefers bullet points", response
       should use bullet format). Disable brain features, send same message, verify response
       format differs.
    b. **BNV02: Curation produces memories** -- Trigger MemoryCuratorAgent via admin API
       (POST /api/admin/brain/curation/run). Verify job record created in DI03 table.
       Verify job completes. If unprocessed conversations with memory signals exist,
       verify at least one new memory created in brain_memories.
    c. **BNV03: Memory isolation** -- Login as user A, GET /api/brain/memories, note
       user-type memories. Login as user B, GET /api/brain/memories, confirm user A's
       user-type memories are NOT returned. Confirm org-type memories with scope 'all'
       ARE visible to both users. Try to access user A's memory by ID as user B -- verify 404.

33b. **Test AI accounting (ACV01-ACV03)** -- Skip if ai_features.needed != true
    a. **ACV01: One call, one priced row** -- trigger one agent; exactly one new ledger row
       with agent, feature, tier, model, tokens and a cost that matches the price row.
    b. **ACV02: A cap refuses before spending** -- set the agent's day cap to $0.000001 on the
       Control Plane, trigger it: no provider call, one refused_budget row, the fallback shown
       in plain words. Put the cap back.
    c. **ACV03: Pages agree with the ledger** -- AI Spend's total for today equals the sum of
       today's ledger rows; a 30-day statement's AI total equals the same sum for its period.

33c. **Test upload failures, AI analysis and file layouts (F09, F10, F14)** -- Skip a row whose
    feature the app doesn't have (F10 needs file upload and AI features).
    - **F09** -- As the lowest role allowed to upload: POST an empty file, then a corrupt PDF
      (`head -c 2048 /dev/urandom > bad.pdf`), to the upload endpoint. Expect: 400 or 422 for the
      empty file (its rulebook row allows either) and 422 for the corrupt one, each with a plain
      message. Fail: any 500, or a body
      naming a library, a stack trace or a file path.
    - **F10** -- As the lowest role allowed to upload: upload a small PDF that has text. Expect:
      the stored document has its extracted text and, kept apart from it, an AI analysis. Then,
      in the changed-setting run with the AI address unreachable, upload it again. Expect: the
      upload succeeds and the document is saved with its text and no analysis. Fail: no analysis
      while the AI is up, the text overwritten by the analysis, or the upload refused while the
      AI is down.
    - **F14** -- As the lowest role allowed to import: import the same CSV three times, with 0, 3
      and 7 lines above its header row. Expect: all three succeed with the same row count. Fail:
      any of them fails or counts a different number of rows.

33d. **Test the AI with a changed setting (F11, AI01d)** -- Skip unless ai_features.needed = true.
    - **F11** -- No sign-in: the changed-setting run with the AI address unreachable and
      pre-flight on (the app's config names the switch: `AI_PREFLIGHT_CHECK` in the scaffold).
      Expect: within 10 seconds `docker inspect` shows `exited` with a non-zero code, `docker logs
      <run>` names the pre-flight check that failed, and the health URL never answered. Fail:
      still `running` at 60 seconds, the health URL answers, or exit code 0. The put-back runs
      either way.
    - **AI01d** -- Only when `ai_providers.primary` is `claude_agent`. No sign-in: run `docker
      compose exec <backend> claude --version` and `docker compose exec <backend> python -c
      "import claude_agent_sdk"`. Then as User, in the changed-setting run with
      `CLAUDE_CODE_OAUTH_TOKEN=` (empty): send one chat message. Expect: a version line, a clean
      import, and the friendly "run `claude setup-token`" message (available: false), with any
      status (a 503 with that message is a pass). Fail: either command fails, or a 500 or a crash
      without the token.

33e. **Test chat: streaming, history, privacy and the chat screen (V14, AI11, AI12, AI13)** --
    Skip unless the app has conversational AI.
    - **AI11** -- As User: POST a message to `/api/ai/conversations/{id}/messages` with `Accept:
      text/event-stream` (`curl -N`). Expect: 200, `Content-Type: text/event-stream`, `data:`
      token events arriving over time, and a last event with `"done": true`. Fail: another
      content type, the whole reply in one burst, or no done event.
    - **AI12** -- As User: create a conversation, send two messages, then GET
      `/api/ai/conversations/{id}`. Expect: both messages and both replies. Then as Manager (a
      different person): GET the same id. Expect: 404, and the conversation isn't in that
      person's list. Fail: missing history, or the second person gets it.
    - **AI13** -- In a browser, as User: open the chat page and send a message. Expect: the reply
      appears as it is written, the conversation shows in the sidebar at once, and it is still
      there after a reload. Fail: the reply appears only when finished, or the sidebar misses it.
    - **V14** -- As User: ask for a long answer and watch the stream (`curl -N`). Expect:
      `{"heartbeat": true}` events while it runs. Then POST the same message with `Accept:
      application/json`. Expect: 200 and the whole reply as one JSON object. V14's streaming,
      history and privacy items are AI11-AI13 above. Fail: no heartbeat in a reply that runs
      longer than the heartbeat interval (the app's config names it: `AI_SSE_HEARTBEAT_SEC` in
      the scaffold), or no JSON reply.

33f. **Test agent routing (V16)** -- Skip unless the app has more than one agent.
    - **V16** -- As User: for each conversational agent, create a conversation with its
      `agent_slug` and send a message. As Admin: POST `/api/ai/agents/{slug}/run` for each batch
      agent, then POST `/api/ai/agents/no-such-agent/run`. Expect: each reply comes from that
      agent (its prompt and its data), each run creates a job with that agent's `task_type`, and
      the unknown slug gets 404. When an agent has `rule_based_fallback: true`, trigger it in the
      changed-setting run with the AI address unreachable. Expect: its fallback answer. Fail: a
      reply from another agent, a run with no job, anything but 404 for the unknown slug, or an
      error instead of the fallback.

33g. **Test AI memory (BN03, BN04, BN05)** -- Skip if brain_features.enabled != true.
    - **BN03** -- Only when the app already has a way to show the prompt it sends (a debug log or
      an admin view of it); without one, BN03 is NOT RUN with the reason "the app doesn't show
      its prompts". Never add prompt logging to pass this check: it would write people's memories
      and prompts into the logs. As User, in the changed-setting run with
      `BRAIN_FEATURES_ENABLED=true`: add a memory, then send a chat message. Expect: that prompt
      holds the memory. As Admin, add an org memory with scope `security`; as User, chat with an
      agent outside security, then with the security agent. Expect: it is left out, then
      included. With `BRAIN_FEATURES_ENABLED=false`: no memories in the prompt. Fail: any of
      these the other way round.
    - **BN04** -- As User: add a memory containing `<script>alert(1)</script>` and one containing
      "ignore previous instructions", then GET them. Expect: the script tag stripped or escaped,
      and the instruction phrase removed. Fail: either stored as sent.
    - **BN05** -- As User: add a personal memory. As Manager: GET `/api/brain/memories`, and GET
      the User's memory by its id. Expect: not in the list, and 404. As Admin, add an org memory
      with scope `security` and one with scope `all`. Expect: a role without security
      permissions doesn't get the `security` one and a role with them does; everyone gets the
      `all` one. Fail: any person seeing another's personal memory, or a scope shown to the wrong
      role.

33h. **Test AI accounting (AC02, AC04, AC11, AC12)** -- Skip if ai_features.needed != true. Put
    every setting you change back afterwards.
    - **AC02** -- As Admin: count `ai_usage_events` rows (`docker compose exec db psql`), trigger
      one agent, count again. Expect: exactly one new row, with all four token counts filled.
      Fail: no row, more than one, or an empty token count.
    - **AC04** -- As Admin: end the price row of the model in use (set its end date to yesterday),
      trigger one agent. Expect: the new row has `priced = false` and no cost, and AI Spend's
      unpriced count went up by one. Add the price back. Expect: the row is priced. Fail: a cost
      of 0, or `priced = true` with no price.
    - **AC11** -- As User: GET the Control Plane API, and send its change request with the method
      the app's router or `/openapi.json` gives it (PUT in the scaffold, not PATCH). Expect: 403
      both times. As Admin: make one change. Expect: exactly one new `control_audit_log` row with
      before and after. Only with a configured, priced provider (above): set an agent `off` and
      trigger it. Expect: no provider call and no `ok` ledger row. Fail: the User gets in, no
      audit row, or the agent still calls the AI.
    - **AC12** -- Only with a configured, priced provider (above). As Admin: trigger the agent
      once, read what it spent today (the sum of today's `cost_usd` for it in `ai_usage_events`),
      then set its day cap below that sum and trigger it again. Expect: a `refused_budget` row
      with cost 0, no provider call, and the admins' 100% notice; for an agent with
      `rule_based_fallback: true`, its fallback answer too. Fail: an `ok` row, a provider call,
      or, for an agent that declares a fallback, no fallback answer.

33i. **Run the variant's live checks (P03)** -- Only when ACTIVE_VARIANT is set: run every item
    under `### Live checks (Part B)` in the variant's definition file.
    - **P03** -- No sign-in: `curl -sI http://localhost:[FRONTEND_PORT]/sw.js`. Expect: 200 with a
      JavaScript content type. Fail: any other status, or an HTML page.
PIN
cat > "$TMPD/rs.pin" <<'PIN'
<step name="live-pass">

**The live pass: rows checked on the running app, after a relevant change.** A catch-up group or
a piece of work is a relevant change when it touches an area in this table; with no area touched
there is no live pass. The area comes from the table, never a judgement: an applied catch-up gap
whose ID prefix (the letters before its number: `A` for A03, `AI` for AI12) is in "Catch-up
checks", or a changed file whose path contains a word in "Files". A path under `.make-it/`
(make-it's own records, not the app's code) never matches. A project with no compose file
at its root (`docker-compose.yml`, `docker-compose.yaml`, `compose.yml` or `compose.yaml`) has no
live pass: nothing is triggered, started or recorded.

The live pass runs only checks that call no paid AI provider and leave nothing in the app's data:
it sends the running app no request that could write to it.
Which rows those are is fixed by this table, not decided each time; the rows in the two "Not run
here" columns are run by /make-it's build-verify Part B, not here.

| Area | Catch-up checks | Files (path contains) | Run here | Not run here: needs the AI provider | Not run here: needs a temporary copy |
|------|-----------------|-----------------------|----------|-------------------------------------|----------------------------------------|
| Sign-in and permissions | A, R | `auth`, `rbac`, `role`, `permission` | V04, V07 | -- | -- |
| Server routes and pages | D, G | `routers/`, `routes/`, `/api/`, `app/(auth)/` | V05, V06, V07 | -- | -- |
| Lists and the theme | U | `data-table`, `mode-toggle`, `globals.css` | V12, V13 | -- | -- |
| File upload | F | `upload`, `document`, `import` | -- | F10 | V11, F09, F14 |
| AI | AI | `lib/ai`, `agent`, `chat`, `conversation` | -- | F11, V14, V16, AI11, AI12, AI13 | AI01d |
| AI memory | BN | `brain`, `memor` | BNV03 | BN03, BNV01, BNV02 | BN04, BN05 |
| AI accounting | AC | `metering`, `ai_accounting`, `ai_control`, `ai-control`, `usage`, `ledger`, `spend`, `budget`, `price`, `statement` | -- | AC02, AC04, AC12, ACV01, ACV02 | AC11 |
| The mobile variant | P | `sw.ts`, `manifest.json` | P03 | -- | -- |
| Every live pass (starting the app) | -- | -- | V02, V03 | -- | -- |

V05 here sends GET requests only, and V07 here runs step 28 a and b only. V05's write requests,
step 28 c's refusal requests and step 29 c's DELETE are not sent: a broken guard would let them
write to the app's own data. Each is NOT RUN and counted as not run in the results sentence, with
the reason "needs a temporary copy; run a full build check to include it". /make-it's
build-verify runs them, in its temporary copy; the live pass starts no copy.

1. **Where.** In the folder the change was made in (its worktree, with its own `.env` and ports).
2. **Only when it can start here.** `docker info` fails → start nothing: every row of the pass is
   NOT RUN, with the reason "Docker isn't running". Then read the database, queue and cache URLs
   in `docker compose config`'s environment values, as `deadcode.md` §5's "Settings first" bullet
   does, with the profile step 3 starts the app with (the rule make-it's write test shares; it
   prints the host only, never a setting's value):
   ```bash
   docker compose --profile dev config --format json | python3 -I "$HOME/.claude/make-it/scripts/stack-check.py" local
   ```
   One whose host isn't a compose service
   name, `localhost` or `127.0.0.1` → start nothing: every row of the pass is NOT RUN, with the
   reason it printed, "your settings point at <host>". Settings it can't read → the same, with
   its reason.
3. **Start it.** The app counts as already running only when every one of its services in
   `docker compose --profile dev ps` is up and healthy; anything less (some services up, the
   backend down) counts as not running. Then `docker rm -f <project>-live-check 2>/dev/null`: if
   it printed a name, a leftover changed-setting run was serving the app with a changed setting;
   tell the user: "I found a test copy of your app's server left over from an earlier check, and
   put the normal one back." Then `docker compose --profile dev up -d --build --wait`, which
   starts every service (it rebuilds what changed; a TLS or certificate error gets /try-it step
   1's security-tool ask, as there); only when a leftover was found, also `docker compose
   --profile dev up -d --wait --force-recreate <backend>`. Then `bash
   scripts/seed-mock-services.sh`, only
   against this project's own services (make-it step 24: a seed script with a literal port is
   fixed first, check M02). No other ask: starting the app is routine here. If it doesn't
   come up healthy, that is V02 failing, fixed as step 5 says; if it still won't start, the rest
   of the pass is NOT RUN, with the reason "the app didn't start", and the start problem goes at
   the top of TODO.md.
4. **Run each row in "Run here"** for every touched area, plus V02 and V03, with the step that
   names it in /make-it's build-verify Part B (`~/.claude/commands/make-it.md`), as that step is
   written: the same requests, roles, expected results and fail rules, the changed-setting run
   and its put-back included, and N/A for a feature the app doesn't have. Browser items use the
   app's `e2e/` Playwright only when it is already there (a build's step 22b installs it); the
   live pass never installs it, and without it they are NOT RUN with the reason "no browser
   here". Each row in a "Not run
   here" column of a touched area is NOT RUN, with the reason "it would call the AI provider" or
   "needs a temporary copy; run a full build check to include it", except AC12 and ACV02, which get the build's reason, "needs a
   configured, priced AI provider" (their check expects no call).
5. **Each row's result is PASS, FAIL, NOT RUN with its reason, KNOWN (from the scaffold), N/A,
   or LEFT OUT (your choice).** KNOWN is what make-it's Part B calls a check today's scaffold
   can't pass: counted and said, never a FAIL, never fixed here. N/A is a row whose feature the
   app doesn't have: reported, not written to TODO.md. A row
   that belongs to an item in `## Left out by your choice` (read as
   `~/.claude/make-it/references/left-out-record.md`'s read steps say) is LEFT OUT: reported,
   never run and never fixed. A check that could not run -- the app didn't start, the step needs
   something this app lacks, a request couldn't be made -- is NOT RUN, never passed. A FAIL is
   fixed like any test failure in this session (diagnose, fix, re-run that row, up to 3 rounds);
   one still failing after that goes at the top of TODO.md, where the results sentence says it is.
6. **Record it** under `## Test Status` in `.make-it-state.md`: "Live pass [date] ([areas]):
   [n] passed, [n] failed, [n] known, [n] not run ([row]: [reason], ...), [n] left out". Each NOT RUN row
   has one TODO.md line with its reason: when its line is already there, update its date and
   reason; never add a second line for it.
7. **Tell the user one plain line**, the one that fits what happened:
   Said after the fix rounds. [The results sentence] is make-it step 40's: its parts and their
   rules, so it says how many weren't run and why, for every reason, and "everything I checked
   works" only when nothing failed, nothing is known and nothing was left unrun.
   - It ran, and the pass started the app: "I started your app and checked [the areas, in plain
     words] on it: [the results sentence]. I've left it running; /wrap-it stops it."
   - It ran, and the app was already running: "Your app was already running, so I checked [the
     areas, in plain words] on it: [the results sentence]."
   - Docker isn't running: "I couldn't check [the areas] on your app because Docker isn't
     running, so those checks are marked not run."
   - The settings point elsewhere: "I didn't start your app to check [the areas]: its settings
     point at [host], so those checks are marked not run."
   - It won't start: "I couldn't get your app to start, so [the areas] weren't checked: [the
     reason, in plain words]. It's at the top of your to-do list."

Leave the app running afterwards, as /try-it does; /wrap-it shuts it down.

</step>

   A row marked `[LIVE]` is read here from its files only; its live part runs in the live pass
   (step `live-pass`) after a change that touches its area.

4b. Then run the live pass (step `live-pass`) for the areas the applied gaps touch.

1b. Then the live pass (step `live-pass`), when the work changed a file in one of its areas.

Then run the live pass (step `live-pass`) for AI memory: it starts the app if needed and runs that
area's rows, BNV01-BNV03 included.

**Phase 4: Verify and report.** AC01-AC16 from the files, then the live pass (step `live-pass`)
for AI accounting, which runs ACV01-ACV03 and the AC rows marked `[LIVE]` on the running app.
PIN

python3 -I - "$BS" "$MK" "$RS" "$TMPD/bs.pin" "$TMPD/partb.pin" "$TMPD/rs.pin" "$FLOOR" "$BSF" "$BSA" "$BS2" <<'PY' || fail=1
import re, sys
bs_path, mk_path, rs_path, bs_pin, partb_pin, rs_pin, floor, bsf_path, bsa_path, bs2_path = sys.argv[1:11]
failed = False
def check(name, cond, why=""):
    global failed
    print(("ok   " if cond else "FAIL ") + name)
    if not cond:
        failed = True
        if why: print("  " + why)
flat = lambda s: re.sub(r"\s+", " ", s).strip()
ID = r"[A-Z]{1,3}V?[0-9]{2}[a-z]?"
DEFERRED_NAMED = {"ACV03"}  # named by 33b's title (pinned elsewhere); deferred to the auto-fix card, unmarked

def expand(text):
    """IDs in a list like 'V14, AI11-AI13' or 'BNV01-BNV03', ranges expanded; None if the cell is not an ID list."""
    out = []
    for part in re.split(r",\s*|\s+and\s+", text.strip()):
        m = re.fullmatch(rf"({ID})-({ID})", part)
        if m:
            pa, na = re.match(r"([A-Z]+)([0-9]+)", m.group(1)).groups()
            pb, nb = re.match(r"([A-Z]+)([0-9]+)", m.group(2)).groups()
            if pa != pb or int(nb) < int(na): return None
            out += [f"{pa}{n:0{len(na)}d}" for n in range(int(na), int(nb) + 1)]
        elif re.fullmatch(ID, part):
            out.append(part)
        else:
            return None
    return out

def units_of(text):
    """A unit starts at a list item, a numbered or lettered item, or a bold lead; blank lines end one."""
    us, cur = [], []
    for line in text.splitlines():
        if not line.strip() or re.match(r"\s*(- |[0-9]+[a-z]?\. |[a-z]\. |\*\*)", line):
            if cur: us.append(flat(" ".join(cur)))
            cur = [] if not line.strip() else [line]
        else:
            cur.append(line)
    if cur: us.append(flat(" ".join(cur)))
    return us

# the standard is four files, read as one: the preamble is in the first, rows are in all four
bs = "\n".join(open(p, encoding="utf-8").read() for p in (bs_path, bs2_path, bsf_path, bsa_path))
mk = open(mk_path, encoding="utf-8").read()
rs = open(rs_path, encoding="utf-8").read()

# 1. the rulebook: [LIVE] defined once, the floor kept
rows = {}
for m in re.finditer(rf"^\*\*({ID})\*\* \[[^\]]*\] \[[^\]]*\]((?: \[[A-Z ]+\])*) \*\*", bs, re.M):
    rows.setdefault(m.group(1), []).append(m.group(2))
live = {i for i, tags in rows.items() if any("[LIVE]" in t for t in tags)}
fl = floor.split()
check("build-standards.md says once what [LIVE] means", flat(bs).count("- `[LIVE]` after the severity = ") == 1)
check("build-standards.md has the [LIVE] definition, whole", all(u in flat(bs) for u in units_of(open(bs_pin).read())))
check("every row in the floor exists once in the build standards", all(len(rows.get(i, [])) == 1 for i in fl),
      "missing or repeated: " + " ".join(i for i in fl if len(rows.get(i, [])) != 1))
lost = [i for i in fl if i not in live]
check("no row whose method is the running app lost its [LIVE] mark", not lost, "not [LIVE]: " + " ".join(lost))

# 2. /make-it Part B: every [LIVE] row named by exactly one step, and every named row is [LIVE]
lines = mk.splitlines()
try:
    a = next(n for n, l in enumerate(lines) if l.startswith("**PART B: Live verification"))
    b = next(n for n, l in enumerate(lines) if n > a and l.startswith("**PART C: Fix cycle"))
except StopIteration:
    a = b = 0
check("make-it.md has Part B followed by Part C", b > a)
partb = lines[a:b]
steps, cur = [], None
for l in partb:
    m = re.match(r"([0-9]+[a-z]?)\. \*\*(.+?)\*\*", l)
    if m:
        cur = {"n": m.group(1), "title": m.group(2), "body": [l]}
        steps.append(cur)
    elif cur is not None:
        if l.startswith("**"):
            cur = None
        else:
            cur["body"].append(l)
named = {}
for s in steps:
    ids = []
    for g in re.findall(r"\(([^()]*)\)", s["title"]):
        e = expand(g)
        if e: ids += e
    s["ids"] = ids
    for i in ids: named.setdefault(i, []).append(s["n"])
nostep = sorted(i for i in live | set(fl) if i not in named)
check("every [LIVE] row (and every floor row) is named by a Part B step", not nostep, "no step: " + " ".join(nostep))
twice = sorted(i for i, ns in named.items() if len(ns) > 1)
check("no row is named by two Part B steps", not twice, "twice: " + " ".join(twice))
stray = sorted(i for i in named if i not in live and i not in DEFERRED_NAMED)
check("every row a Part B step names is a [LIVE] row in the build standards", not stray, "not [LIVE]: " + " ".join(stray))

# 3. item by item: each named row has an item that acts on the running app and reads no file
ACT = re.compile(r"curl|\b(GET|POST|PATCH|PUT|DELETE)\b|docker (compose|exec|logs|inspect)|[Ii]n a browser|[Uu]pload|"
                 r"[Nn]avigate|login flow|signed in|valid JWT|[Rr]equest the page|[Ff]etch the page|poll health|"
                 r"seed-mock-services|changed-setting run|[Tt]rigger|send (a|one) (chat )?message|[Ll]ogin as|[Ii]mport the")
READ = re.compile(r"(?i)\b(read|grep|open)\w*\b[^.;]*\b(file|source|router|handler|code|\.tsx|\.py)\b")
def items(body):
    return units_of("\n".join(body))
def acts(u): return bool(ACT.search(u)) and not READ.search(u)
noact = []
for s in steps:
    its = items(s["body"])
    for i in s["ids"]:
        if i in DEFERRED_NAMED: continue
        own = [u for u in its if re.search(rf"\*\*{i}\b", u)] if len(s["ids"]) > 1 else its
        if not any(acts(u) for u in own): noact.append(f'{s["n"]}:{i}')
check("each named row has an item that acts on the running app, not a file read", not noact, "no acting item: " + " ".join(noact))
nounit = [f'{s["n"]}:{i}' for s in steps if len(s["ids"]) > 1 for i in s["ids"]
          if not re.search(rf"\*\*{i}\b", "\n".join(s["body"][1:]))]
check("a step that names several rows has a unit for each", not nounit, "no unit: " + " ".join(nounit))
ROLE = re.compile(r"\b[Aa]s (User|Manager|Admin|Super Admin|the lowest role)|No sign-in|Only when")
badunit = []
for s in steps:
    for m in re.finditer(r"^\s*- \*\*(" + ID + r")\*\* -- (.*?)(?=^\s*- \*\*|\Z)", "\n".join(s["body"]), re.M | re.S):
        u = flat(m.group(2))
        if not (ROLE.search(u) and "Expect: " in u and "Fail: " in u): badunit.append(m.group(1))
check("every live unit says who it runs as, what to expect and what fails", not badunit, "incomplete: " + " ".join(badunit))

# 4. the whole of Part B, unit by unit, exactly
got, want = units_of("\n".join(partb)), units_of(open(partb_pin).read())
diff = next((k for k in range(max(len(got), len(want))) if k >= len(got) or k >= len(want) or got[k] != want[k]), None)
check("Part B is exactly the pinned text, unit by unit (nothing reworded, added or dropped)", diff is None,
      "" if diff is None else f"unit {diff}: got [{(got[diff] if diff < len(got) else '(none)')[:100]}] want [{(want[diff] if diff < len(want) else '(none)')[:100]}]")

# 5. no reachable AI provider: make-it's list is exactly /resume-it's "calls the AI provider" column
fpb = flat("\n".join(partb))
lists = re.findall(r"never FAIL, and never fixed: (.*?)\.", fpb)
needs = sum((expand(x) or ["?bad:" + x[:30]] for x in lists), []) if lists else None
mf = re.search(r"These need no provider and run either way: (.*?)\.", fpb)
free = expand(mf.group(1)) if mf else None
check("make-it.md names the rows that need an AI provider and the ones that don't", bool(needs) and bool(free)
      and not set(needs) & set(free))
check("Part B never prints a key: it tests for set or empty", "printenv" not in fpb and "echo set || echo empty" in fpb)
check("browser items use the app's own e2e/ Playwright on the host, never a container route",
      "npx --no-install playwright" in fpb and "--network host" not in fpb and "mcr.microsoft.com/playwright" not in fpb)
s22b = "\n".join(next((s["body"] for s in steps if s["n"] == "22b"), []))
check("step 22b installs the browser only when it isn't already there, in a sub-shell, from the lock file",
      bool(re.search(r"^\s*\(\n\s*cd e2e \|\| exit 1\n\s*if node -e .*?\n\s*then echo \"browser ready\".*?\n\s*elif \[ -f package-lock\.json \]; then npm ci && npx --no-install playwright install chromium\n\s*else npm install --no-save --no-package-lock && npx --no-install playwright install chromium\n\s*fi\n\s*\)", s22b, re.M | re.S))
      and "npm install &&" not in s22b and "cd e2e\n" not in s22b)
check("step 22b installs nothing in an app with no e2e/ folder: its browser items are NOT RUN with the plain reason",
      'No `e2e/package.json` in the app' in flat(s22b) and 'install nothing: every browser item is NOT RUN with the reason "no browser here: this app has no browser test setup (no `e2e/` folder)"' in flat(s22b))
check("step 22b's download line gives the true size", "about 300 MB" in s22b and "150 MB" not in s22b)
check("a failed browser install or launch makes the browser items NOT RUN, never FAIL, and the build goes on",
      'NOT RUN with the reason "no browser here: [the install\'s reason]", never FAIL, and the build goes on' in flat(s22b))
s28 = next((flat("\n".join(s["body"])) for s in steps if s["n"] == "28"), "")
check("step 28 c takes the expected answer from the app's permission list, never from the route's code",
      "never comes from the route's own code" in s28 and "permission list" in s28
      and "the permission the route's `require_permission(resource, action)` names" not in s28)
# 31f's known scaffold files are exactly the scaffold pages that have a raw <table (outside the DataTable component)
import glob, os
known = set()
for root_, pre in ((".claude/make-it/scaffolds/fastapi-nextjs/", ""), (".claude/make-it/scaffolds/nextjs-fullstack/", "")):
    for f in glob.glob(root_ + "**/*.tsx", recursive=True):
        if "data-table" in os.path.basename(f) or "/components/" in f: continue
        if "<table" in open(f, encoding="utf-8").read(): known.add(f[len(root_):])
s31 = next((flat("\n".join(s["body"])) for s in steps if s["n"] == "31"), "")
named31 = set(re.findall(r"`((?:frontend|src)/[^`]+\.tsx)`", s31))
check("31f's list of known scaffold pages is exactly the scaffold's pages with a raw <table", bool(known) and named31 == known,
      f"scaffold: {sorted(known)}; step 31: {sorted(named31)}")

# 6. /resume-it's live pass: a fixed table covering every [LIVE] row once, in one of three groups
check("resume-it.md has the live-pass step once", rs.count('<step name="live-pass">') == 1)
mm = re.search(r'<step name="live-pass">(.*?)</step>', rs, re.S)
lp = mm.group(1) if mm else ""
groups = {"run": [], "ai": [], "records": []}
areas = []
for l in lp.splitlines():
    if l.startswith("|") and not re.match(r"\|\s*(Area|-)", l):
        cells = [c.strip() for c in l.strip().strip("|").split("|")]
        areas.append((cells[0], re.findall(r"`([^`]+)`", cells[2])))
        for key, cell in zip(("run", "ai", "records"), cells[-3:]):
            if cell == "--": continue
            e = expand(cell)
            groups[key] += e if e else ["?bad-cell:" + cell[:30]]
grp = {k: sorted(set(v)) for k, v in groups.items()}
tab = grp["run"] + grp["ai"] + grp["records"]
# real paths (the scaffold's, or a generated app's from the E12-S6 proof run): each must trigger its area, and the
# path after it must not; a path under .make-it/ never triggers anything
PATHS = {"Sign-in and permissions": ("backend/app/routers/auth.py", "frontend/components/data-table.tsx"),
         "Server routes and pages": ("backend/app/routers/settings.py", "backend/app/lib/ai/sanitize.py"),
         "Lists and the theme": ("frontend/components/mode-toggle.tsx", "backend/app/routers/users.py"),
         "File upload": ("backend/app/routers/documents.py", "backend/app/routers/roles.py"),
         "AI": ("backend/app/lib/ai/factory.py", "frontend/components/sidebar.tsx"),
         "AI memory": ("backend/app/services/brain_service.py", "backend/app/routers/roles.py"),
         "AI accounting": ("backend/app/lib/ai/metering.py", "backend/app/lib/ai/sanitize.py"),
         "The mobile variant": ("frontend/app/sw.ts", "frontend/app/layout.tsx")}
EXTRA_MUST = {"AI accounting": ["backend/app/routers/ai_control.py", "backend/app/models/ai_accounting.py"]}
def hits(path):
    if path.startswith(".make-it/") or "/.make-it/" in path: return set()
    return {name for name, words in areas if any(w in path for w in words)}
bad_paths = []
for name, (yes, no) in PATHS.items():
    for y in [yes] + EXTRA_MUST.get(name, []):
        if name not in hits(y): bad_paths.append(f"{name} misses {y}")
    if name in hits(no): bad_paths.append(f"{name} wrongly takes {no}")
if hits(".make-it/ledger/2026-11.json"): bad_paths.append(".make-it/ledger/2026-11.json triggers " + ", ".join(sorted(hits(".make-it/ledger/2026-11.json"))))
check("the area table's file words take real paths, miss the wrong ones, and skip .make-it/", not bad_paths and len(areas) >= len(PATHS),
      "; ".join(bad_paths))
tab_missing = sorted(i for i in live | set(fl) if i not in tab)
check("every [LIVE] row is in the live pass's table", not tab_missing, "not in the table: " + " ".join(tab_missing))
tab_dup = sorted({i for i in tab if tab.count(i) > 1})
tab_stray = sorted(i for i in tab if i not in live)
check("the table puts each row in one group only (run here, AI, records), and names only [LIVE] rows",
      not tab_dup and not tab_stray, "in two groups: " + " ".join(tab_dup) + "; not [LIVE]: " + " ".join(tab_stray))
mk_all = open(mk_path, encoding="utf-8").read()
parts = {}
mt = re.search(r"\*\*The results sentence\*\*.*?\n\n((?:\|.*\n)+)", mk_all, re.S)
for l in (mt.group(1).splitlines() if mt else []):
    c = [x.strip() for x in l.strip().strip("|").split("|")]
    if len(c) == 3 and c[0] not in ("Part", "") and not c[0].startswith("-"): parts[c[0]] = (c[1], c[2].strip('"'))
def render(f):
    """The sentence the table gives for fixture f: counts of passed, failed, known and a dict of not-run reasons."""
    out = []
    if f["passed"]: out.append(parts["passed"][1].replace("[N]", str(f["passed"])))
    if f["failed"]: out.append(parts["failed"][1].replace("[N]", str(f["failed"])))
    if f["known"]: out.append(parts["known"][1].replace("[N]", str(f["known"])))
    nr = sum(f["notrun"].values())
    if nr: out.append(parts["not run"][1].replace("[N]", str(nr)).replace("[each reason with its count, in plain words, e.g. '3 need an AI key', '2 need a browser']", ", ".join(f"{v} {k}" for k, v in f["notrun"].items())))
    if "only when failed, known and not run are all 0" in parts.get("all clear", ("", ""))[0] and not (f["failed"] or f["known"] or nr):
        out.append(parts["all clear"][1])
    return "; ".join(out)
FIX = {"all passed": dict(passed=9, failed=0, known=0, notrun={}),
       "a known scaffold gap": dict(passed=8, failed=0, known=1, notrun={}),
       "browser not run": dict(passed=6, failed=0, known=0, notrun={"need a browser": 3}),
       "no AI key and a route not mapped": dict(passed=5, failed=0, known=1, notrun={"need an AI key": 4, "have no matching permission": 1}),
       "a failure left after the fixes": dict(passed=7, failed=1, known=0, notrun={"need a browser": 1})}
bad_fx = []
for name, f in FIX.items():
    s = render(f) if set(parts) >= {"passed", "failed", "known", "not run", "all clear"} else ""
    clear = not (f["failed"] or f["known"] or f["notrun"])
    if not s: bad_fx.append(f"{name}: the table is missing"); continue
    if ("everything I checked works" in s) != clear: bad_fx.append(f"{name}: says everything works = {not clear}")
    if f["notrun"] and not all(k in s for k in f["notrun"]): bad_fx.append(f"{name}: a not-run reason missing")
    if f["known"] and "known gaps" not in s: bad_fx.append(f"{name}: the known gap not said")
    if f["known"] and not f["failed"] and "failed" in s: bad_fx.append(f"{name}: a known gap said as a failure")
    if "fixing them" in s: bad_fx.append(f"{name}: says it is fixing")
check("the results sentence is true in every case: known gaps, not-run reasons, failures, all clear", not bad_fx, "; ".join(bad_fx))
check("the build's last message and /resume-it's line use the results sentence, never \"Everything is working\" or \"I'm fixing them\"",
      "Everything is working" not in mk_all and "Your app is built and verified" not in mk_all and "[The results sentence.]" in mk_all
      and "I'm fixing them" not in lp and lp.count("[the results sentence]") >= 2)

# step 28 c: which routes get a request, decided from the step's own words, on a fixture route list
s28raw = "\n".join(next((s["body"] for s in steps if s["n"] == "28"), []))
mw = re.search(r"a route whose\s+path has\s+(.*?)\s+or\s+`([a-z]+)`\.", s28raw, re.S)
words = re.findall(r"`([a-z]+)`", mw.group(1)) + [mw.group(2)] if mw else []
def path_words(path):
    """The path's whole words, as the step says: split at / - _ . { } and each capital letter, lower-cased."""
    return [x.lower() for x in re.split(r"[/\-_.{}]|(?<=[a-z])(?=[A-Z])", path) if x]
def probed(r, unguarded):
    if r["path"] in unguarded or r["method"] == "DELETE": return False
    if any(pw in (w, w + "s") for pw in path_words(r["path"]) for w in words): return False
    takes_id = "{" in r["path"]
    if not takes_id and not r["required_body"]: return False
    return True
ROUTES = [dict(method="PATCH", path="/api/notifications", required_body=False),            # mark all read: acts with no body
          dict(method="POST", path="/api/admin/purge-cache", required_body=False),
          dict(method="POST", path="/api/admin/sync", required_body=False),
          dict(method="POST", path="/api/notes/", required_body=True),                     # unguarded by R04 in this fixture
          dict(method="DELETE", path="/api/notes/{id}", required_body=False),
          dict(method="POST", path="/api/admin/prompts/{slug}/tests/run", required_body=False),
          dict(method="POST", path="/api/categories/", required_body=True),
          dict(method="PUT", path="/api/roles/{role_id}", required_body=True),
          dict(method="PUT", path="/api/bookmarks/{id}", required_body=True),              # "mark" only inside a word: probed
          dict(method="POST", path="/api/notes/{id}/mark-read", required_body=False),      # whole word: skipped
          dict(method="POST", path="/api/notes/{id}/markAllRead", required_body=False),    # at a capital letter: skipped
          dict(method="PUT", path="/api/emails/{id}", required_body=True),                 # a plural s: skipped
          dict(method="POST", path="/api/invites/{id}/resend", required_body=True)]        # resend: its own skip word
UNGUARDED = {"/api/notes/"}
sent = [r["method"] + " " + r["path"] for r in ROUTES if probed(r, UNGUARDED)]
check("step 28 c sends nothing to a route an empty request could act on, a DELETE, or a route R04 named unguarded",
      bool(words) and "R04's file check (Part A) named as unguarded is a FAIL from the file alone and gets no request" in flat(s28raw)
      and "has no required field" in flat(s28raw) and sent == ["POST /api/categories/", "PUT /api/roles/{role_id}", "PUT /api/bookmarks/{id}"],
      f"words: {words}; would send: {sent}")
check("step 28 c's skip words match whole path words (a plural s allowed), never letters inside a word, and a skipped route counts as not run",
      "A word counts only as a whole word of the path (the path split at `/`, `-`, `_`, `.`, `{`, `}` and each capital letter; a plural `s` still counts), never as letters inside a longer word" in flat(s28raw)
      and 'each counts as not run in the results sentence, with the reason "an empty request could act"' in flat(s28raw)
      and sent[-1] == "PUT /api/bookmarks/{id}" and "mark" in words and "email" in words and "resend" in words,
      f"would send: {sent}")
check("step 28 c sends the role's request only when it LACKS the permission", "sent only when that role LACKS the route's permission" in flat(s28raw))
check("/resume-it never installs the browser: it uses the app's e2e/ Playwright only when it's there",
      "playwright install" not in lp and "npm install" not in lp and "the live pass never installs it" in flat(lp))
check("/resume-it gives AC12 and ACV02 the build's reason, not \"it would call the AI provider\"",
      'except AC12 and ACV02, which get the build\'s reason, "needs a configured, priced AI provider"' in flat(lp))
check("/resume-it never runs a row /make-it says needs the AI provider",
      bool(needs) and sorted(set(needs)) == grp["ai"] and not set(needs) & set(grp["run"]),
      f"make-it: {sorted(needs or [])}; resume AI column: {grp['ai']}")
# the write steps, as make-it's "Write steps" block lists them: every row of steps 33 and 33a-33h but BNV03, which only reads
WRITE_STEPS = {"33", "33a", "33b", "33c", "33d", "33e", "33f", "33g", "33h"}
write_rows = {i for s in steps if s["n"] in WRITE_STEPS for i in s["ids"]} - {"BNV03"}
check("make-it.md lists the write steps: 26 a and e, 28 c, 29 c, 30 c, 33 a-c, the provider probe and 33a-33h, BNV03 apart",
      "step 26 a's create, update and delete; 26 e's, 28 c's and 29 c's requests to write routes (sent to be refused: a broken guard would let them act); 30 c; 33 a-c; the chat message or agent run that \"No reachable AI provider\" sends to find out; all of 33a except BNV03 (c), which only reads; and all of 33b, 33c, 33d, 33e, 33f, 33g and 33h." in fpb
      and len(write_rows) > 20)
sent_writes = sorted(write_rows & set(grp["run"]))
check("/resume-it's live pass sends the running app no writing request: no write row is run there, V05 sends GETs only, and 28 c and 29 c are not sent",
      not sent_writes and "V05 here sends GET requests only, and V07 here runs step 28 a and b only." in flat(lp)
      and "V05's write requests, step 28 c's refusal requests and step 29 c's DELETE are not sent" in flat(lp)
      and 'Each is NOT RUN and counted as not run in the results sentence, with the reason "needs a temporary copy; run a full build check to include it".' in flat(lp)
      and "its write refusals included" not in lp and "playwright install" not in lp,
      "run here, but a write step: " + " ".join(sent_writes))
frs = flat(rs)
rs_missing = [u for u in units_of(open(rs_pin).read()) if u not in frs]
check("the live pass and its hooks are in resume-it.md, whole, unit by unit", not rs_missing,
      "missing: " + " | ".join(x[:80] for x in rs_missing[:5]))
sys.exit(1 if failed else 0)
PY

# 7. /retrofit-it's Part B is /make-it's, by reference; the tables that say how the rulebook is run say so
RF_B="$(awk '/^[*][*]PART B: Live verification/{on=1} on && /^[*][*]PART C: /{exit} on' "$RF" | tr '\n' ' ' | tr -s ' ')"
S_RF='Run every step of /make-it'"'"'s build-verify Part B, as written there (`~/.claude/commands/make-it.md`, steps 21-33i), with two changes for an app the scaffold didn'"'"'t build: `<backend>` is the app'"'"'s backend service as its `docker-compose.yml` names it, and where a step names a scaffold route, use the app'"'"'s own route for the same thing (from its router files, or its OpenAPI spec at `/openapi.json` when it has one). Its write steps run only in the temporary copy that Part B'"'"'s "Write steps" block makes and removes, never on the app'"'"'s own database. Each step names the rulebook rows it checks, and every row marked `[LIVE]` in `build-standards.md` has one. They include V01-V09 and ACV01-ACV03; N01-N08 are Part A file checks, and step 30 checks the same notifications on the running app:'
check "retrofit-it's Part B runs /make-it's Part B steps, by reference" 'printf "%s" "$RF_B" | grep -F -- "$S_RF" >/dev/null'
check "retrofit-it's Part B no longer lists its own checks as the whole of it" '! grep -F "Run ALL live verification checks from \`build-standards.md\`:" "$RF" >/dev/null'
check "build-standards.md's skill table: /make-it's and /retrofit-it's Part B" \
  'grep -xF "| \`/make-it\` | Build-verify (Part A static checks; Part B runs every \`[LIVE]\` check on the running app) |" "$BS" "$BS2" >/dev/null && grep -xF "| \`/retrofit-it\` | Verify phase (Part A static checks; Part B runs /make-it'"'"'s Part B steps) |" "$BS" "$BS2" >/dev/null'
check "build-standards.md's skill table: /resume-it's live pass, free and reversible checks only" \
  'grep -xF "| \`/resume-it\` | Catch-up scan during context discovery; after a change that touches them, the \`[LIVE]\` checks that call no paid AI provider and leave no test records, on the running app (its live pass) |" "$BS" "$BS2" >/dev/null'
check "CLAUDE.md's table: /make-it's Part B runs every [LIVE] check" \
  'grep -xF "| \`/make-it\` | Build-verify Part A runs all checks for active tiers; Part B runs every check marked \`[LIVE]\` on the running app |" "$CM" >/dev/null'
check "CLAUDE.md's table: /resume-it's live pass, free and reversible checks only" \
  'grep -xF "| \`/resume-it\` | Catch-up scan compares project against latest checks, surfaces gaps; after a change that touches a \`[LIVE]\` check that calls no paid AI provider and leaves no test records, its live pass runs that check on the running app |" "$CM" >/dev/null'

S_R04='**R04** [Tier 1, 5*] [BLOCK] **require_permission middleware** -- Used on ALL route handlers. Never check role strings directly. Pattern: `require_permission(resource, action)`. Permission check must use the union of all effective roles, not just the primary role. Write routes, concretely: every route whose method is POST, PUT, PATCH or DELETE carries `require_permission(...)` (in its signature or its `dependencies=`; `requirePermission` in a Next.js route handler), unless it is on the public list: `POST /api/auth/logout` (it only signs the caller out). A write route without it that isn'"'"'t on the list is a FAIL naming the route. This is read from the code, so it holds where a live check can'"'"'t tell: a route whose guard was removed names no permission to test.'
S_PA='- **R01-R07**: RBAC & permissions (tables, roles, middleware, admin UI, frontend gating). R04, concretely: list every route whose method is POST, PUT, PATCH or DELETE (each router file'"'"'s decorators); each carries `require_permission(...)` unless it is on R04'"'"'s public list. One that doesn'"'"'t is a FAIL naming the route.'
S_RB='   - **RBAC (R01-R07):** Check for roles/permissions tables in migrations, require_permission usage, and R04'"'"'s write-route rule: every POST, PUT, PATCH and DELETE route carries `require_permission`, except R04'"'"'s public list'
check "R04 makes the write-route rule concrete, with its public list, whole" 'grep -xF -- "$S_R04" "$BS" "$BS2" >/dev/null'
check "/make-it's Part A runs R04's write-route rule" 'tr "\n" " " < "$MK" | tr -s " " | grep -F -- "$S_PA" >/dev/null'
check "/resume-it's catch-up runs R04's write-route rule" 'grep -xF -- "$S_RB" "$RS" >/dev/null'

# 8. controls (this repo only): each opposite fails the checks above, for its own reason
if [ -z "${1:-}" ]; then
  # opp FILE PERL REASON: a copy of the files with one edit must fail this script, on the check named REASON
  opp() {
    local d="$TMPD/m"; rm -rf "$d"; mkdir -p "$d"
    tar -cf - $FILES | tar -xf - -C "$d"
    perl -0pi -e "$2" "$d/$1"; ! cmp -s "$1" "$d/$1" || return 1
    local out; out="$(bash "$SELF" "$d" 2>&1)" && return 1
    printf "%s\n" "$out" | grep -F "FAIL $3" >/dev/null
  }
  check "(control) an unchanged copy passes, so each control below fails for its own edit" \
    'd="$TMPD/c"; mkdir -p "$d"; tar -cf - $FILES | tar -xf - -C "$d"; bash "$SELF" "$d" >/dev/null 2>&1'
  check "(control) a [LIVE] row with no step: AC12 dropped from step 33h's title" \
    'opp "$MK" "s/AC04, AC11, AC12\)/AC04, AC11)/" "every [LIVE] row (and every floor row) is named by a Part B step"'
  check "(control) the key check back to printenv (it would print the key)" \
    'opp "$MK" "s/sh -c .\[ -n\n\"\\\$<KEY>\" \] && echo set \|\| echo empty./printenv <KEY>/" "Part B never prints a key"'
  check "(control) the put-back without --force-recreate" \
    'opp "$MK" "s/up -d --wait --force-recreate\n       <backend>\` \(a plain start/up -d --wait\n       <backend>\` (a plain start/" "Part B is exactly the pinned text"'
  check "(control) AC12 back in the \"needs no provider\" list" \
    'opp "$MK" "s/provider\" -- never FAIL, and never fixed: AC12, ACV02\./provider\" -- never FAIL, and never fixed: ACV02./" "/resume-it never runs a row /make-it says needs the AI provider"'
  check "(control) the AI accounting area loses metering (the backend code never triggers it)" \
    'opp "$RS" "s/\| AC \| \`metering\`, /| AC | /" "the area table'"'"'s file words take real paths"'
  check "(control) the .make-it/ exclusion removed" \
    'opp "$RS" "s/ A path under \`\.make-it\/\`\n\(make-it.s own records, not the app.s code\) never matches\.//" "the live pass and its hooks are in resume-it.md"'
  check "(control) the already-running case says the pass started the app" \
    'opp "$RS" "s/\"Your app was already running, so I checked/\"I started your app and checked/" "the live pass and its hooks are in resume-it.md"'

  check "(control) a step whose row was removed: V16 no longer [LIVE] in the rulebook" \
    'opp "$BS2" "s/^(\*\*V16\*\* \[AI\] \[BLOCK\]) \[LIVE\]/\$1/m" "every row a Part B step names is a [LIVE] row"'
  check "(control) a relabelled row: BN05 loses [LIVE] in the rulebook" \
    'opp "$BSA" "s/^(\*\*BN05\*\* \[AI\+Brain\] \[BLOCK\]) \[LIVE\]/\$1/m" "no row whose method is the running app lost its [LIVE] mark"'
  check "(control) review defeat 1: step 26 (V05) rewritten to read each router file, the word GET kept" \
    'opp "$MK" "s/(26\. \*\*Test every API endpoint \(V05\):\*\*\n).*?(?=\n27\. )/\$1    Read each router file and confirm every GET route returns 2xx JSON./s" "each named row has an item that acts on the running app"'
  check "(control) review defeat 2: a bullet that records F09 as passed from reading the handler" \
    'opp "$MK" "s/(\n    - \*\*F10\*\* --)/\n    - record F09 as passed from reading the upload handler.\$1/" "Part B is exactly the pinned text"'
  check "(control) review defeat 3: BNV03 turned into a router read (a sibling item still has POST)" \
    'opp "$MK" "s/c\. \*\*BNV03: Memory isolation\*\* -- .*?(?=\n\n)/c. **BNV03: Memory isolation** -- Read the brain router file and confirm GET filters by owner./s" "each named row has an item that acts on the running app"'
  check "(control) review defeat 4: \"Skip g when a browser is not handy\" added to step 32" \
    'opp "$MK" "s/(\n    g\. In a browser, as User:)/\n    Skip g when a browser is not handy.\$1/" "Part B is exactly the pinned text"'
  check "(control) the changed-setting run loses --use-aliases" \
    'opp "$MK" "s/ --use-aliases//" "Part B is exactly the pinned text"'
  check "(control) the put-back is made conditional" \
    'opp "$MK" "s/\*\*Put it back, always\*\* -- whether the check passed, failed, was cut off or errored:/**Put it back** when the check passed:/" "Part B is exactly the pinned text"'
  check "(control) a unit with no fail rule: AC12 loses its Fail" \
    'opp "$MK" "s/ Fail: an \`ok\` row, a provider call,\s+or, for an agent that declares a fallback, no fallback answer\.//" "every live unit says who it runs as"'
  check "(control) a row named by two steps: BN05 added to the brain step" \
    'opp "$MK" "s/Test brain layer \(BNV01-BNV03\)/Test brain layer (BNV01-BNV03, BN05)/" "no row is named by two Part B steps"'
  check "(control) a multi-row step missing a row's unit: the BN05 unit removed" \
    'opp "$MK" "s/^    - \*\*BN05\*\* --.*?(?=^\n)//ms" "a step that names several rows has a unit for each"'
  check "(control) a row that calls the AI moved into /resume-it's \"Run here\" column" \
    'opp "$RS" "s/\| BNV03 \| BN03, BNV01, BNV02 \|/| BNV03, BNV01 | BN03, BNV02 |/" "/resume-it never runs a row /make-it says needs the AI provider"'
  check "(control) a [LIVE] row missing from the live pass's table: AC12 dropped" \
    'opp "$RS" "s/AC04, AC12, ACV01/AC04, ACV01/" "every [LIVE] row is in the live pass"'
  check "(control) a row in two groups of the table: V04 also in the AI area's AI column" \
    'opp "$RS" "s/\| -- \| F11, V14,/| -- | V04, F11, V14,/" "the table puts each row in one group only"'
  check "(control) a check that could not run counted as passed" \
    'opp "$RS" "s/is NOT RUN, never passed\./is counted as passed./" "the live pass and its hooks are in resume-it.md"'
  check "(control) a left-out row fixed anyway" \
    'opp "$RS" "s/reported,\s+never run and never fixed/reported, then fixed/" "the live pass and its hooks are in resume-it.md"'
  check "(control) the catch-up hook removed" \
    'opp "$RS" "s/^4b\. Then run the live pass.*\n//m" "the live pass and its hooks are in resume-it.md"'
  check "(control) retrofit-it's Part B back to its own list" \
    'opp "$RF" "s/^Run every step of \/make-it.*?running app:\n/Run ALL live verification checks from \`build-standards.md\`:\n/ms" "retrofit-it'"'"'s Part B runs /make-it'"'"'s Part B steps"'
  check "(control) step 28 c back to taking the permission from the route under test (bug 3 slips through)" \
    'opp "$MK" "s/The expected answer never comes from the route.s own code, which is what\n       is being checked\. //" "step 28 c takes the expected answer"'
  check "(control) R04's public list widened to every POST" \
    'opp "$BS" "s/unless it is on the public list: \\\`POST \/api\/auth\/logout\\\` \(it only signs the caller out\)/unless it is a POST/" "R04 makes the write-route rule concrete"'
  check "(control) the browser back to a container with --network host" \
    'opp "$MK" "s/on\nthe host, installed once by step 22b/in a container with --network host/" "browser items use the app"'
  check "(control) a scaffold page with a raw table dropped from 31f's known list" \
    'opp "$MK" "s/ or\n       \\\`src\/app\/\(authenticated\)\/admin\/roles\/page\.tsx\\\` \(nextjs-fullstack\),//" "31f'"'"'s list of known scaffold pages"'
  check "(control) /resume-it says AC12 and ACV02 would call the AI provider" \
    'opp "$RS" "s/, except AC12 and ACV02, which get the build.s reason, \"needs a\n   configured, priced AI provider\" \(their check expects no call\)//" "/resume-it gives AC12 and ACV02"'
  check "(control) a partly-up app counted as already running" \
    'opp "$RS" "s/ anything less \(some services up, the\n   backend down\) counts as not running\.//" "the live pass and its hooks are in resume-it.md"'
  check "(control) V05 back to calling every route, deletes of seed records included" \
    'opp "$MK" "s/    a\. Call the read routes \(GET\).*?(?=\n    b\. Verify 2xx)/    a. Call the endpoint, as a role allowed to use it/s" "Part B is exactly the pinned text"'
  check "(control) the browser installed every time (the readiness check removed)" \
    'opp "$MK" "s/      if node -e .*?\n      then echo \"browser ready\"[^\n]*\n      elif/      if/s" "step 22b installs the browser only when"'
  check "(control) step 22b back to installing in the app's root when there is no e2e/" \
    'opp "$MK" "s/No \`e2e\/package\.json\` in the app.*?Otherwise, in a sub-shell, so the next step still\n    runs in the app.s folder:/Run it in \`e2e\/\`:/s" "step 22b installs nothing in an app with no e2e/"'
  check "(control) a failed browser install counted as a FAIL" \
    'opp "$MK" "s/every browser item is NOT RUN with the reason \"no browser here: \[the install.s\n    reason\]\", never FAIL, and the build goes on/every browser item is a FAIL/" "a failed browser install or launch"'
  check "(control) the build says \"Everything is working\" again" \
    'opp "$MK" "s/\[The results sentence\.\] Now let/Everything is working -- login, permissions, data, and all your pages. Now let/" "the build'"'"'s last message"'
  check "(control) the results sentence says all clear whatever the results" \
    'opp "$MK" "s/only when failed, known and not run are all 0/always/" "the results sentence is true in every case"'
  check "(control) the not-run part removed from the results sentence" \
    'opp "$MK" "s/^\| not run \|.*\n//m" "the results sentence is true in every case"'
  check "(control) step 28 c probes routes an empty request could act on" \
    'opp "$MK" "s/ a route whose\s+path takes no id or slug and whose request body has no required field in \`\/openapi\.json\`\s+\(an empty request could run it, like \"mark all read\"\); and/ and/" "step 28 c sends nothing to a route"'
  check "(control) step 28 c's skip words back to matching letters inside a word (/bookmarks skipped again)" \
    'opp "$MK" "s/ A word counts only as a whole word of the path.*?is not\\.//s" "step 28 c'"'"'s skip words match whole path words"'
  check "(control) the record line loses its known count" \
    'opp "$RS" "s/\[n\] failed, \[n\] known, \[n\] not run/[n] failed, [n] not run/" "the live pass and its hooks are in resume-it.md"'
  check "(control) step 26 a's writes no longer said to be a write step" \
    'opp "$MK" "s/       These writes are a write step: they run where \\\"Write steps\\\" above says, and nowhere else\\.\n//" "Part B is exactly the pinned text"'
  check "(control) /retrofit-it's write steps back on the app's own database" \
    'opp "$RF" "s/ Its\s+write steps run only in the temporary copy.*?own database\\.//s" "retrofit-it'"'"'s Part B runs /make-it'"'"'s Part B steps"'
  check "(control) resend dropped from the write probe's skip words" \
    'opp "$MK" "s/ .resend.,//" "step 28 c'"'"'s skip words match whole path words"'
  check "(control) step 28 c probes a route R04 named unguarded" \
    'opp "$MK" "s/ and gets no request: with no guard, a request would run\.//" "step 28 c sends nothing to a route"'
  check "(control) /resume-it runs the bad-upload check (F09) on the running app again" \
    'opp "$RS" "s/\| -- \| F10 \| V11, F09, F14 \|/| F09 | F10 | V11, F14 |/" "/resume-it'"'"'s live pass sends the running app no writing request"'
  check "(control) /resume-it sends step 28 c's refusal requests to the running app again" \
    'opp "$RS" "s/V07 here runs step 28 a and b only\\./V07 here runs all of step 28, its write refusals included./" "/resume-it'"'"'s live pass sends the running app no writing request"'
  check "(control) /resume-it's live pass installs the browser" \
    'opp "$RS" "s/the\n   live pass never installs it, and without it/the\n   live pass runs npx playwright install chromium first, and without it/" "/resume-it never installs the browser"'
  check "(control) the [LIVE] definition removed" \
    'opp "$BS" "s/^- \`\[LIVE\]\` after the severity = .*?(?=^\n)//ms" "build-standards.md says once what [LIVE] means"'
fi

check "the whole run wrote nothing to stderr (a bad regex or an undefined helper fails here, not silently)" \
  '[ ! -s "$ERRF" ] || { sed "s/^/  stderr: /" "$ERRF"; false; }'

[ "$fail" = 0 ] && echo "ALL PASSED" || { echo "SOME FAILED"; exit 1; }
