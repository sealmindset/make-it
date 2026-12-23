#!/usr/bin/env bash
# Regression test for .claude/make-it/sdd/scripts/sdd-gate.
# Exit 2 from the gate = it blocks the stop (run still armed); 0 = no-op.
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
GATE="$root/.claude/make-it/sdd/scripts/sdd-gate"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
export SDD_GATE_REGISTRY="$T/sdd-runs"
fail=0
expect() { # expect <label> <want-exit> <payload-json>
  printf '%s' "$3" | python3 "$GATE" >/dev/null 2>&1; got=$?
  if [ "$got" = "$2" ]; then echo "ok   $1"; else echo "FAIL $1 (want $2, got $got)"; fail=1; fi
}
arm() { mkdir -p "$1/.make-it/sdd"; printf 'RUN: plan=p.md tasks=2\n' > "$1/.make-it/sdd/progress.md"; }

git init -q "$T/repo" && arm "$T/repo"
L="$T/repo/.make-it/sdd/progress.md"
mkdir -p "$T/elsewhere"
: > "$T/empty-transcript.jsonl"

expect "armed ledger in session repo blocks" 2 "{\"cwd\":\"$T/repo\"}"
expect "session outside repo, nothing registered: no-op" 0 "{\"cwd\":\"$T/elsewhere\",\"transcript_path\":\"$T/empty-transcript.jsonl\"}"

out="$(python3 "$GATE" register "$L")"
case "$out" in *"$L"*) echo "ok   register prints the ledger path" ;; *) echo "FAIL register output: $out"; fail=1 ;; esac
python3 "$GATE" register "$L" >/dev/null
[ "$(grep -c . "$SDD_GATE_REGISTRY")" = 1 ] && echo "ok   register dedups" || { echo "FAIL register dedup"; fail=1; }

printf '{"tool_result":"sdd-gate: registered %s"}\n' "$L" > "$T/this-session.jsonl"
expect "registered + in this session's transcript blocks from any cwd" 2 "{\"cwd\":\"$T/elsewhere\",\"transcript_path\":\"$T/this-session.jsonl\"}"
expect "registered but another session's transcript: no-op" 0 "{\"cwd\":\"$T/elsewhere\",\"transcript_path\":\"$T/empty-transcript.jsonl\"}"
expect "registered, no transcript_path: no-op (fail open)" 0 "{\"cwd\":\"$T/elsewhere\"}"

printf 'STATUS: DONE\n' >> "$L"
expect "released run: no-op" 0 "{\"cwd\":\"$T/elsewhere\",\"transcript_path\":\"$T/this-session.jsonl\"}"

rm -rf "$T/repo/.make-it"
expect "deleted ledger: no-op" 0 "{\"cwd\":\"$T/elsewhere\",\"transcript_path\":\"$T/this-session.jsonl\"}"
grep -q . "$SDD_GATE_REGISTRY" && { echo "FAIL deleted ledger not pruned from registry"; fail=1; } || echo "ok   deleted ledger pruned from registry"

# E02-S4: ending the turn to wait for a background agent is not a stall. Fixture lines copy
# the transcript's real shapes: the Agent tool_result, then the completion notice (queued,
# then delivered).
ago() { python3 -c 'import datetime as d,sys; print((d.datetime.now(d.timezone.utc)-d.timedelta(minutes=int(sys.argv[1]))).strftime("%Y-%m-%dT%H:%M:%S.000Z"))' "$1"; }
RESULT='{"role":"user","content":[{"tool_use_id":"toolu_A","type":"tool_result","content":[{"type":"text","text":"Async agent launched successfully.\\nagentId: a1"}]}]}'
# the transcript also stores an untimestamped api-request-blob copy of the same result
launch() { printf '{"type":"user","timestamp":"%s","message":%s}\n{"type":"api-request-blob","message":%s}\n' "$(ago "$1")" "$RESULT" "$RESULT"; }
NOTE='<task-notification>\\n<task-id>a1</task-id>\\n<tool-use-id>toolu_A</tool-use-id>\\n<status>completed</status>\\n</task-notification>'
queued() { printf '{"type":"queue-operation","operation":"enqueue","timestamp":"%s","content":"%s"}\n' "$(ago 0)" "$NOTE"; }
delivered() { printf '{"type":"user","timestamp":"%s","message":{"role":"user","content":"%s"}}\n' "$(ago 0)" "$NOTE"; }
git init -q "$T/wait" && W="$T/wait/.make-it/sdd/progress.md"
wait_case() { # wait_case <label> <want-exit> <transcript lines...>
  arm "$T/wait"; printf '%s' "$3" > "$T/wait.jsonl"
  expect "$1" "$2" "{\"cwd\":\"$T/wait\",\"transcript_path\":\"$T/wait.jsonl\"}"
}
wait_case "background agent still running: no nudge" 0 "$(launch 5)"
grep -q "gate: nudged" "$W" && { echo "FAIL a wait counted toward the cap"; fail=1; } || echo "ok   a wait is not counted toward the cap"
wait_case "agent finished, notice queued but not delivered: no nudge" 0 "$(launch 5; queued)"
wait_case "agent's notice delivered, nothing else running: nudges" 2 "$(launch 5; queued; delivered)"
wait_case "agent launched past the wait window (stale): nudges" 2 "$(launch 180)"
wait_case "garbage transcript line: still nudges" 2 "$(launch 5 | cut -c1-40)"

# E02-S37: an interim notice ("is waiting on its own background work", status still completed)
# is not the agent reporting back; only its final notice is. Later notices for the same task may
# carry only <task-id>, which the launch result's agentId ties back to the launch.
notice() { # notice <tool-use-id or ""> <summary>
  tu=""; [ -n "$1" ] && tu="<tool-use-id>$1</tool-use-id>\\n"
  printf '{"type":"user","timestamp":"%s","message":{"role":"user","content":"<task-notification>\\n<task-id>a1</task-id>\\n%s<status>completed</status>\\n<summary>%s</summary>\\n</task-notification>"}}\n' "$(ago 0)" "$tu" "$2"
}
INTERIM='Agent \"impl\" is waiting on its own background work'
FINAL='Agent \"impl\" finished'
wait_case "interim notice: still waiting, no nudge" 0 "$(launch 5; notice toolu_A "$INTERIM")"
grep -q "gate: nudged" "$W" && { echo "FAIL an interim wait counted toward the cap"; fail=1; } || echo "ok   an interim wait is not counted toward the cap"
wait_case "interim, then task-id-only interim: still waiting" 0 "$(launch 5; notice toolu_A "$INTERIM"; notice "" "$INTERIM")"
wait_case "interim, then final notice: nudges" 2 "$(launch 5; notice toolu_A "$INTERIM"; notice toolu_A "$FINAL")"
wait_case "final notice carrying only task-id: nudges" 2 "$(launch 5; notice "" "$FINAL")"
wait_case "interim past the wait window (stale): nudges" 2 "$(launch 180; notice toolu_A "$INTERIM")"

# E02-S42: a SendMessage that resumes a finished agent starts it working again. Its tool_result is
# JSON (real shape); the resumed run's notice carries <task-id> = that agentId.
RESUMED='{\"success\":true,\"message\":\"Resuming agent a1\",\"resumedAgentId\":\"a1\",\"pin\":{\"id\":\"a1\"}}'
sent() { # sent <minutes-ago> <tool-use-id> <SendMessage result, quotes escaped>
  m='{"role":"user","content":[{"tool_use_id":"'"$2"'","type":"tool_result","content":[{"type":"text","text":"'"$3"'"}]}]}'
  printf '{"type":"user","timestamp":"%s","message":%s}\n{"type":"api-request-blob","message":%s}\n' "$(ago "$1")" "$m" "$m"
}
wait_case "resumed agent still running: no nudge" 0 "$(launch 30; notice toolu_A "$FINAL"; sent 5 toolu_S "$RESUMED")"
wait_case "resumed agent's final notice (task-id only): nudges" 2 "$(launch 30; notice toolu_A "$FINAL"; sent 5 toolu_S "$RESUMED"; notice "" "$FINAL")"
wait_case "resumed agent's interim notice: still waiting" 0 "$(launch 30; notice toolu_A "$FINAL"; sent 5 toolu_S "$RESUMED"; notice toolu_S "$INTERIM")"
wait_case "second resume after it finished: no nudge" 0 "$(launch 30; notice toolu_A "$FINAL"; sent 20 toolu_S "$RESUMED"; notice toolu_S "$FINAL"; sent 5 toolu_T "$RESUMED")"
wait_case "interim, resume, then final notice: nudges" 2 "$(launch 30; notice toolu_A "$INTERIM"; sent 5 toolu_S "$RESUMED"; notice toolu_S "$FINAL")"
wait_case "resume past the wait window (stale): nudges" 2 "$(launch 200; notice toolu_A "$FINAL"; sent 180 toolu_S "$RESUMED")"
# not a resume: a failed SendMessage, or one with no resumedAgentId (a running agent, another session)
wait_case "failed SendMessage: not counted" 2 "$(launch 30; notice toolu_A "$FINAL"; sent 5 toolu_S '{\"success\":false,\"message\":\"Agent a1 not found\",\"resumedAgentId\":\"a1\"}')"
wait_case "SendMessage without resumedAgentId: not counted" 2 "$(launch 30; notice toolu_A "$FINAL"; sent 5 toolu_S '{\"success\":true,\"message\":\"Message sent to a1\"}')"

# E02-S130: Claude Code's own list of running work (`background_tasks` in the hook input) is a wait
# too, up to two hours per entry, and the transcript rule above stays beside it. Also: a dropped task
# is settled, not complete. The shell and subagent entries are real captures, ids included.
SHELL_TASK='{"id": "beh517e35", "type": "shell", "status": "running", "description": "Run sleep 40 in background", "command": "sleep 40"}'
AGENT_TASK='{"id": "ac15d86b36bc7c250", "type": "subagent", "status": "running", "description": "Probe helper", "agent_type": "general-purpose"}'
git init -q "$T/list" && mkdir -p "$T/list/.make-it/sdd"
G="$T/list/.make-it/sdd/progress.md"; ERR="$T/gate-stderr"
RUN2='RUN: plan=p.md tasks=2'
since() { python3 -c 'import datetime as d,sys; print((d.datetime.now(d.timezone.utc)-d.timedelta(minutes=int(sys.argv[1]))).isoformat(timespec="seconds"))' "$1"; }
ledger() { printf '%s\n' "$@" > "$G"; } # ledger <line...>: the whole ledger, written afresh
stop() { # stop <label> <want-exit> <background_tasks JSON, "" = no such key> [transcript lines]; keeps stderr in $ERR
  key=""; [ -n "$3" ] && key=",\"background_tasks\":$3"
  printf '%s\n' "${4:-}" > "$T/list.jsonl"
  printf '%s' "{\"cwd\":\"$T/list\",\"transcript_path\":\"$T/list.jsonl\"$key}" | python3 "$GATE" >/dev/null 2>"$ERR"; got=$?
  if [ "$got" = "$2" ]; then echo "ok   $1"; else echo "FAIL $1 (want $2, got $got)"; fail=1; fi
}
lines() { # lines <label> <want-count> <pattern>: how many ledger lines match
  n="$(grep -c -- "$3" "$G")"
  if [ "$n" = "$2" ]; then echo "ok   $1"; else echo "FAIL $1 (want $2 lines, got $n)"; fail=1; fi
}
said() { # said <label> <text>: the last stop's message holds this text
  if [ "$(grep -cF -- "$2" "$ERR")" = 1 ]; then echo "ok   $1"; else echo "FAIL $1 (got: $(cut -c1-100 "$ERR"))"; fail=1; fi
}

ledger "$RUN2"
TZ=XYZ5 stop "B1 running background command: no nudge" 0 "[$SHELL_TASK]"
lines "B1 its first-seen line is written once" 1 '^gate: waiting on beh517e35 since '
python3 - "$G" <<'PY' && echo "ok   B1 first-seen time is now, in UTC, to the second" || { echo "FAIL B1 first-seen time is not now in UTC, to the second"; fail=1; }
import datetime as d, re, sys
m = re.search(r"^gate: waiting on beh517e35 since (\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\+00:00)$", open(sys.argv[1]).read(), re.M)
sys.exit(not (m and abs(d.datetime.now(d.timezone.utc) - d.datetime.fromisoformat(m.group(1))) < d.timedelta(minutes=5)))
PY
stop "B1 second stop, same command: no nudge" 0 "[$SHELL_TASK]"
lines "B1 second stop adds no second first-seen line" 1 '^gate: waiting on beh517e35 since '
lines "B1 neither stop is written as a nudge" 0 '^gate: nudged'

ledger "$RUN2"
stop "B2 running helper: no nudge" 0 "[$AGENT_TASK]"
lines "B2 the helper's first-seen line is written" 1 '^gate: waiting on ac15d86b36bc7c250 since '
ledger "$RUN2"
stop "B2 running entry of a type never seen before: no nudge" 0 '[{"id": "mon1", "type": "monitor", "status": "running"}]'

ledger "$RUN2"
stop "B3 empty list: nudges" 2 '[]'

for status in '"status": "completed"' '"status": "failed"' '"status": ""' '"other": 1' '"status": null' '"status": true' '"status": ["running"]'; do
  ledger "$RUN2"
  stop "B4 entry with $status: nudges" 2 "[{\"id\": \"beh517e35\", \"type\": \"shell\", $status}]"
  lines "B4 entry with $status: no first-seen line" 0 '^gate: waiting on'
done
ledger "$RUN2"
stop "B4 finished entry beside a running one: no nudge" 0 "[{\"id\": \"done1\", \"type\": \"shell\", \"status\": \"completed\"}, $SHELL_TASK]"
lines "B4 only the running one gets a first-seen line" 1 '^gate: waiting on'

ledger "$RUN2" "gate: waiting on beh517e35 since $(since 180)"
stop "B5 first seen 3 hours ago: nudges" 2 "[$SHELL_TASK]"
lines "B5 that nudge is written down" 1 '^gate: nudged'
lines "B5 the clock is not restarted" 1 '^gate: waiting on'
ledger "$RUN2" "gate: waiting on beh517e35 since $(since 5)"
stop "B5 first seen 5 minutes ago: no nudge" 0 "[$SHELL_TASK]"
lines "B5 no second line for an entry already seen" 1 '^gate: waiting on'
ledger "$RUN2" "gate: waiting on beh517e35 since $(since 180)"
stop "B5 one entry past two hours, one new: no nudge" 0 "[$SHELL_TASK, $AGENT_TASK]"
lines "B5 the new entry gets its line" 1 '^gate: waiting on ac15d86b36bc7c250 since '
lines "B5 the old entry gets no second line" 1 '^gate: waiting on beh517e35 since '
ledger "$RUN2"
stop "B5 two new entries: no nudge" 0 "[$SHELL_TASK, $AGENT_TASK]"
lines "B5 two new entries: a line, so a clock, each" 2 '^gate: waiting on'
ledger "$RUN2" "gate: waiting on beh517e35 since garbage"
stop "B5 first-seen time can't be read: nudges" 2 "[$SHELL_TASK]"

ledger "$RUN2"
stop "B6 no list, launched agent not back: no nudge" 0 "" "$(launch 5)"
ledger "$RUN2"
stop "B6 no list, nothing pending: nudges" 2 ""

ledger "$RUN2"
stop "B7 empty list, launched agent not back: no nudge" 0 '[]' "$(launch 5)"
ledger "$RUN2" "gate: waiting on beh517e35 since $(since 180)"
stop "B7 listed entry past two hours, launched agent not back: no nudge" 0 "[$SHELL_TASK]" "$(launch 5)"
ledger "$RUN2"
stop "B7 listed entry and launched agent both running: no nudge" 0 "[$SHELL_TASK]" "$(launch 5)"
lines "B7 the listed entry's clock starts even so" 1 '^gate: waiting on beh517e35 since '

for bad in '"running"' 7 null '{"id": "beh517e35", "status": "running"}' '["running"]' '[7]' '[null]' '[["running"]]'; do
  ledger "$RUN2"
  stop "B8 list is $bad: nudges" 2 "$bad"
done
ledger "$RUN2"
stop "B8 bad list, launched agent not back: no nudge" 0 '"running"' "$(launch 5)"
for id in '' '"id": "",' '"id": 7,' '"id": null,' '"id": ["a"],'; do
  ledger "$RUN2"
  stop "B8 running entry with ${id:-no id}: no nudge" 0 "[{$id \"type\": \"shell\", \"status\": \"running\"}]"
  lines "B8 running entry with ${id:-no id}: recorded as unknown" 1 '^gate: waiting on unknown since '
done
ledger "$RUN2"
stop "B8 two running entries without a usable id: no nudge" 0 '[{"status": "running"}, {"id": 7, "status": "running"}]'
lines "B8 they share one line" 1 '^gate: waiting on'
ledger "$RUN2" "gate: waiting on unknown since $(since 180)"
stop "B8 the shared clock is past two hours: nudges" 2 '[{"status": "running"}]'

ledger "$RUN2"
stop "B9 id holding a STATUS line: no nudge" 0 '[{"id": "x\nSTATUS: DONE", "status": "running"}]'
lines "B9 the id is written with _ for every other character" 1 '^gate: waiting on x_STATUS__DONE since '
lines "B9 no STATUS line reaches the ledger" 0 '^STATUS:'
lines "B9 no second RUN line reaches the ledger" 1 '^RUN:'
stop "B9 the run is still armed: an empty list nudges" 2 '[]'
ledger "$RUN2"
stop "B9 id holding a RUN line: no nudge" 0 '[{"id": "x\nRUN: plan=q.md tasks=9", "status": "running"}]'
lines "B9 that id is written on one line" 1 '^gate: waiting on x_RUN__plan_q.md_tasks_9 since '
lines "B9 it adds no RUN line" 1 '^RUN:'
ledger "$RUN2"
stop "B9 id with an accented letter: no nudge" 0 '[{"id": "\u00e9.-_9Z", "status": "running"}]'
lines "B9 only plain letters, digits, _ . - are kept" 1 '^gate: waiting on _\.-_9Z since '
A64="$(printf 'a%.0s' {1..64})"
ledger "$RUN2"
stop "B9 id of 70 characters: no nudge" 0 "[{\"id\": \"${A64}bbbbbb\", \"status\": \"running\"}]"
lines "B9 it is cut to 64" 1 "^gate: waiting on $A64 since "

ledger "$RUN2"
stop "B10 first nudge" 2 '[]'
stop "B10 second nudge" 2 '[]'
stop "B10 then a wait: no nudge" 0 "[$SHELL_TASK]"
lines "B10 the wait added no nudge line" 2 '^gate: nudged'
stop "B10 after the wait: nudges" 2 '[]'
said "B10 that is nudge 3 of 3" 'Nudge 3/3'
stop "B10 then the cap releases" 0 '[]'

unchanged() { # unchanged <label> <ledger line...>: a stop with a running entry passes and writes nothing
  label="$1"; shift; ledger "$@"; cp "$G" "$T/before.md"
  stop "$label: no nudge" 0 "[$SHELL_TASK]"
  if cmp -s "$G" "$T/before.md"; then echo "ok   $label: ledger untouched"; else echo "FAIL $label: ledger changed"; fail=1; fi
}
unchanged "B11 released run" "$RUN2" 'STATUS: DONE'
unchanged "B11 no RUN line" 'Task 1: complete (a)'
unchanged "B11 cap already reached" "$RUN2" 'gate: nudged 2026-12-23T09:00:00' 'gate: nudged 2026-12-23T09:01:00' 'gate: nudged 2026-12-23T09:02:00'

ledger 'RUN: plan=p.md tasks=3' 'Task 1: complete (a)' 'RUN: plan=p.md tasks=6' 'Task 1: complete (carried over)' 'Task 2: dropped (owner 2026-12-13)'
stop "B12 plan changed, one task dropped: nudges" 2 '[]'
said "B12 the dropped task is neither counted nor next" '1/5 checkpoints complete; next is Task 3.'
ledger 'RUN: plan=p.md tasks=3' 'Task 1: complete (a)' 'Task 2: dropped (b)' 'Task 3: complete (c)'
stop "B12 every task complete or dropped: nudges" 2 '[]'
said "B12 only the real tasks are counted" 'all 2 checkpoints complete but the run is still open.'
ledger "$RUN2"
stop "B12 no dropped line: nudges" 2 '[]'
said "B12 no dropped line: reads as before" '0/2 checkpoints complete; next is Task 1.'

# Rulings R1 to R4: a mixed list, a damaged first-seen time, a dropped task and the cap.
ledger "$RUN2"
stop "R1 running entry among items that are not objects: no nudge" 0 "[\"running\", 7, null, [\"running\"], $SHELL_TASK, null]"
lines "R1 the running entry gets its first-seen line" 1 '^gate: waiting on beh517e35 since '
lines "R1 the other items get none" 1 '^gate: waiting on'

# five minutes ago but no offset; TZ=UTC0 so that reading it as UTC or as local time are both caught
NO_OFFSET="$(since 5)"; NO_OFFSET="${NO_OFFSET%+00:00}"
ledger "$RUN2" "gate: waiting on beh517e35 since $NO_OFFSET"
TZ=UTC0 stop "R2 first-seen time with no offset: nudges" 2 "[$SHELL_TASK]"
ledger "$RUN2" "gate: waiting on beh517e35 since $(since -60)"
stop "R2 first-seen time an hour in the future: nudges" 2 "[$SHELL_TASK]"

ledger 'RUN: plan=p.md tasks=3' 'gate: nudged 2026-12-23T09:00:00' 'gate: nudged 2026-12-23T09:01:00' 'Task 2: dropped (x)'
stop "R3 two nudges, then a dropped task: nudges" 2 '[]'
said "R3 the dropped task resets the nudge count" 'Nudge 1/3'

ledger 'RUN: plan=p.md tasks=3' 'Task 1: complete (a)' 'Task 1: dropped (b)'
stop "R4 task complete, then dropped: nudges" 2 '[]'
said "R4 complete, then dropped: counted once, as complete" '1/3 checkpoints complete; next is Task 2.'
ledger 'RUN: plan=p.md tasks=3' 'Task 1: dropped (b)' 'Task 1: complete (a)'
stop "R4 task dropped, then complete: nudges" 2 '[]'
said "R4 dropped, then complete: counted once, as complete" '1/3 checkpoints complete; next is Task 2.'

# After the review. R5: a ledger whose last line has no line ending keeps that line whole when the
# gate writes to it. Gaps 1 to 3: the order of entries, which lines count, the two-hour limit.
unfinished() { printf '%s' "$(printf '%s\n' "$@")" > "$G"; } # like ledger, no line ending after the last line
exact() { # exact <label> <text>: one ledger line is exactly this text
  n="$(grep -c -x -F -- "$2" "$G")"
  if [ "$n" = 1 ]; then echo "ok   $1"; else echo "FAIL $1 (want 1 line, got $n)"; fail=1; fi
}
unfinished "$RUN2" 'STATUS: AWAITING_HUMAN q' 'RUN: resume'
stop "R5 unfinished resume line, running entry: no nudge" 0 "[$SHELL_TASK]"
exact "R5 the resume line survives a first-seen line" 'RUN: resume'
lines "R5 the first-seen line stands on its own" 1 '^gate: waiting on'
stop "R5 the run is still armed: an empty list nudges" 2 '[]'
unfinished "$RUN2" 'STATUS: AWAITING_HUMAN q' 'RUN: resume'
stop "R5 unfinished resume line, empty list: nudges" 2 '[]'
exact "R5 the resume line survives a nudge line" 'RUN: resume'
lines "R5 the nudge line stands on its own" 1 '^gate: nudged'
stop "R5 the next stop nudges too" 2 '[]'
said "R5 that is nudge 2 of 3" 'Nudge 2/3'
unfinished "$RUN2" 'Task 1: complete (a)'
stop "R5 unfinished task line, running entry: no nudge" 0 "[$SHELL_TASK]"
stop "R5 unfinished task line, second stop: no nudge" 0 "[$SHELL_TASK]"
exact "R5 the task line survives" 'Task 1: complete (a)'
lines "R5 one first-seen line in all, joined to another line or not" 1 'gate: waiting on beh517e35 since '

ledger "$RUN2" "gate: waiting on beh517e35 since $(since 180)"
stop "gap1 new entry listed before one past two hours: no nudge" 0 "[$AGENT_TASK, $SHELL_TASK]"

ledger 'RUN: plan=p.md tasks=3' 'Task 3: complete (old)' 'RUN: plan=p.md tasks=3'
stop "gap2 task complete before the newest plan line: nudges" 2 '[]'
said "gap2 a line before the newest plan line is not counted" '0/3 checkpoints complete; next is Task 1.'
ledger 'RUN: plan=p.md tasks=3' 'Task 9: dropped (x)'
stop "gap2 dropped number outside the run: nudges" 2 '[]'
said "gap2 a dropped number outside the run changes nothing" '0/3 checkpoints complete; next is Task 1.'

ledger "$RUN2" "gate: waiting on beh517e35 since $(since 115)"
stop "gap3 first seen 115 minutes ago: no nudge" 0 "[$SHELL_TASK]"
ledger "$RUN2" "gate: waiting on beh517e35 since $(since 125)"
stop "gap3 first seen 125 minutes ago: nudges" 2 "[$SHELL_TASK]"

expect "garbage stdin: no-op (fail open)" 0 "not json"
[ "$fail" = 0 ] && echo "ALL PASSED" || { echo "SOME FAILED"; exit 1; }
