#!/usr/bin/env bash
# /restate-it (owner, 2026-12-18): before work starts, Claude says the request back in its own words -- Lauren Tan's
# "in your own words" habit -- checked by a script, confirmed by one pick, saved, and held to by later work.
# Contract these checks pin:
#   - The checker (restate-check.py) is run on sample restatements: a good one passes; a copied run of 8+ words, a
#     missing or empty part, shorthand and an abbreviation not spelled out each fail; a technical word is only a
#     "check:" line; an assumption marked "(changes what gets built)" is a "stop:" line; the one-line form, the
#     technical audience, and a file it can't read (exit 2, NOT CHECKED, never PASSED) behave as restate.md says.
#   - The eight labels are written once: the checker's --labels equal restate.md's list.
#   - Every builder brief template (test writer, implementer, the dispatch lane example) carries restate.md's
#     say-it-back block word for word; no reviewer template does.
#   - The skills are wired: /make-it's interview ends with the restatement (not the old feature-list echo) and the
#     plan is held to .make-it/intent.md; /resume-it, /retrofit-it, /debug-it, /resolve-it and /backlog-it say the
#     work back at the points restate.md names; a board lane that reads its card differently is held.
#   - The version is one number: /restate-it reads VERSION at run time (no number typed in the command), the README's
#     "**/restate-it X.Y.Z.**" line and the newest Version History entry equal VERSION, and the check fails on a copy
#     where they differ.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"; cd "$root"
t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT
python3 -I - "$root" "$t" <<'PY'
import os, re, subprocess, sys
root, tmp = sys.argv[1], sys.argv[2]
fail = 0
def ok(name, cond, detail=''):
    global fail
    print(('ok   ' if cond else 'FAIL ') + name + ('' if cond else f'\n     {str(detail)[-700:]}'))
    fail |= not cond
raw = lambda p: open(f'{root}/{p}', encoding='utf-8').read()
flat = lambda s: re.sub(r'\s+', ' ', s).strip()
CHECK = f'{root}/.claude/make-it/scripts/restate-check.py'
REF = '.claude/make-it/references/restate.md'
CMD = '.claude/commands/restate-it.md'

def put(name, text):
    p = f'{tmp}/{name}'
    open(p, 'w', encoding='utf-8').write(text)
    return p

def run(*args, stdin=None):
    r = subprocess.run([sys.executable, '-I', CHECK, *args], capture_output=True, text=True, input=stdin)
    return r.returncode, r.stdout + r.stderr

# --- the checker, run on samples ------------------------------------------------------------------
REQ = put('request.txt', "I'd like a page where my team can log the hours they spend on each customer project, "
          "so that at the end of the month I can see which projects ran over budget without chasing everyone "
          "for spreadsheets. Only managers should see the totals.\n")
GOOD = """**Why you want this.** At month end you want to know which projects cost more than planned, without asking people for their own files.
**What's wrong today.** Hours live in many separate spreadsheets, so you have to collect them by hand.
**What you asked for.** One screen where people on your team record time against a customer project.
**Limits.** Totals are visible to managers only.
**What I won't do.** Billing customers, or tracking anything other than hours.
**What I'm assuming.**
1. Each person sees and edits only their own entries.
2. A project's budget is a number of hours. (changes what gets built)
**How you'll know it's done.** You open one page on the first of the month and see each project marked over or under.
**What I'll change.** A new app with a time entry screen, a project list with budgets, and a managers' summary.
"""
good = put('good.md', GOOD)
rc, out = run('--request', REQ, '--restatement', good)
ok('a good restatement passes (exit 0, PASSED)', rc == 0 and out.rstrip().endswith('PASSED'), out)
ok('...and says it found all eight parts and no copied run', 'all eight parts are there' in out and 'own words' in out, out)
ok('an assumption marked "(changes what gets built)" is a stop: line, not a failure', 'stop:' in out and rc == 0, out)

copied = put('copied.md', GOOD.replace('One screen where people on your team record time against a customer project.',
                                       'A page where my team can log the hours they spend on each customer project.'))
rc, out = run('--request', REQ, '--restatement', copied)
ok('a run of 8+ words copied from the request fails and is quoted', rc == 1 and 'copied from the request' in out
   and 'my team can log the hours they spend on each customer project' in out, out)

seven = put('seven.md', GOOD.replace('One screen where people on your team record time against a customer project.',
                                     'One screen where they spend on each customer project, every day.'))
rc7, out7 = run('--request', REQ, '--restatement', seven)
ok('a run of 7 copied words is allowed (the line is 8)', rc7 == 0, out7)
rc8, out8 = run('--request', REQ, '--restatement', seven, '--run', '6')
ok('...and --run sets the line (6 catches it)', rc8 == 1 and 'copied from the request' in out8, out8)

missing = put('missing.md', re.sub(r"\*\*What I won't do\.\*\*.*\n", '', GOOD))
rc, out = run('--request', REQ, '--restatement', missing)
ok('a missing part fails and is named', rc == 1 and 'missing part: "What I won\'t do"' in out, out)
empty = put('empty.md', GOOD.replace('**Limits.** Totals are visible to managers only.', '**Limits.**'))
rc, out = run('--request', REQ, '--restatement', empty)
ok('an empty part fails and is named', rc == 1 and 'empty part: "Limits"' in out, out)
curly = put('curly.md', GOOD.replace("What's wrong today", "What\u2019s wrong today"))
rc, out = run('--request', REQ, '--restatement', curly)
ok('a label with a curly apostrophe still counts', rc == 0, out)
n = iter(range(1, 9))
numbered = put('numbered.md', re.sub(r'^\*\*', lambda m: f'{next(n)}. **', GOOD, flags=re.M))
rc, out = run('--request', REQ, '--restatement', numbered)
ok('the parts written as a numbered list, as restate.md shows them, still count', rc == 0 and numbered and '1. **Why you want this.**' in open(numbered).read(), out)

for token, text in [('e.g.', 'for budgets, e.g. hours'), ('&', 'managers & leads'), ('->', 'entry -> total'),
                    ('w/', 'a list w/ budgets'), ('etc.', 'hours, notes, etc.')]:
    p = put('short.md', GOOD.replace('Totals are visible to managers only.', f'Totals are visible to managers only, {text}.'))
    rc, out = run('--request', REQ, '--restatement', p)
    ok(f'shorthand "{token}" fails', rc == 1 and f'shorthand "{token}"' in out, out)

abbr = put('abbr.md', GOOD.replace('Totals are visible to managers only.', 'Totals are visible to managers only, through SSO.'))
rc, out = run('--request', REQ, '--restatement', abbr)
ok('an abbreviation not spelled out fails', rc == 1 and 'abbreviation "SSO"' in out, out)
abbr_ok = put('abbr-ok.md', GOOD.replace('Totals are visible to managers only.', 'Totals are visible to managers only, through SSO (one company sign-in).'))
rc, out = run('--request', REQ, '--restatement', abbr_ok)
ok('...spelled out next to it, it passes', rc == 0, out)
code = put('code.md', GOOD.replace('Totals are visible to managers only.', 'Totals are visible to managers only; run `/try-it SSO` to see it.'))
rc, out = run('--request', REQ, '--restatement', code)
ok('...and one inside `code` is not read as one', rc == 0, out)
rc, out = run('--request', REQ, '--restatement', abbr, '--audience', 'technical')
ok('the technical audience skips the plain-English checks', rc == 0, out)

jar = put('jargon.md', GOOD.replace('A new app with', 'A new app (and its database schema) with'))
rc, out = run('--request', REQ, '--restatement', jar)
ok('a technical word is a check: line, not a failure', rc == 0 and 'check: "schema"' in out, out)

line = put('line.txt', 'In my words: you want month-end totals of time per customer project, seen by managers only.\n')
rc, out = run('--request', REQ, '--restatement', line, '--short')
ok('the one-line form passes', rc == 0, out)
nolead = put('nolead.txt', 'You want month-end totals of time per customer project, seen by managers only.\n')
rc, out = run('--request', REQ, '--restatement', nolead, '--short')
ok('...without "In my words:" it fails', rc == 1 and 'starts with "In my words:"' in out, out)
long_ = put('long.txt', 'In my words: ' + ' '.join(['word'] * 70) + '.\n')
rc, out = run('--request', REQ, '--restatement', long_, '--short')
ok('...over 60 words it fails', rc == 1 and 'keep it to 60 or fewer' in out, out)

rc, out = run('--request', f'{tmp}/no-such-file', '--restatement', good)
ok('a file it cannot read: exit 2, NOT CHECKED, never PASSED', rc == 2 and 'NOT CHECKED' in out and 'PASSED' not in out, out)
rc, out = run('--request', put('blank.txt', '  \n'), '--restatement', good)
ok('an empty request: exit 2, NOT CHECKED', rc == 2 and 'NOT CHECKED' in out, out)
rc, out = run('--request', '-', '--restatement', good, stdin=open(REQ).read())
ok('the request can come on standard input', rc == 0, out)
rc, out = run('--restatement', good)
ok('no request given: exit 2, NOT CHECKED', rc == 2 and 'NOT CHECKED' in out, out)

# --- the eight labels, written once -----------------------------------------------------------------
rc, out = run('--labels')
labels = out.strip().split('\n')
ref = raw(REF)
part = ref.split('## The eight parts', 1)[1].split('\n## ', 1)[0]
listed = re.findall(r'^\d\. \*\*(.+?)\.\*\*', part, re.M)
ok('restate.md lists the same eight labels as the checker, in the same order', labels == listed and len(labels) == 8, (labels, listed))
ok('the command and the reference name the three answers the same way',
   all(a in raw(CMD) and a in ref for a in ("That's it -- go", 'Close -- one fix', 'Not it -- start over')))

# --- every builder brief carries the block; no reviewer brief does ----------------------------------
m = re.search(r"Each builder brief template holds these lines:\n\n((?:[ \t]*>.*\n)+)", ref)
block = flat(re.sub(r'^[ \t]*> ?', '', m.group(1), flags=re.M)) if m else ''
ok('restate.md holds the builder block', block.startswith('Say it back first') and 'STATUS: RESTATED' in block, block)
for p in ('.claude/make-it/sdd/implementer-prompt.md', '.claude/make-it/sdd/test-writer-prompt.md',
          '.claude/make-it/references/parallel-dispatch.md'):
    ok(f'{os.path.basename(p)} carries the builder block word for word', block and block in flat(raw(p)))
for p in ('.claude/make-it/sdd/task-reviewer-prompt.md', '.claude/make-it/sdd/adversarial-reviewer-prompt.md'):
    ok(f'{os.path.basename(p)} (a reviewer) does not', 'STATUS: RESTATED' not in raw(p))
sdd = flat(raw('.claude/make-it/references/subagent-driven-development.md'))
ok('the SDD coordinator checks RESTATED before Go, re-briefs on a mismatch and never logs it',
   '**RESTATED:** every builder' in sdd and 'never ask the human' in sdd and 'Never written to the ledger' in sdd)

# --- the skills are wired ---------------------------------------------------------------------------
mk = raw('.claude/commands/make-it.md')
ok('/make-it loads restate.md', '@~/.claude/make-it/references/restate.md' in mk)
ok("/make-it's interview no longer ends with the feature-list echo", "Does this sound right? Anything you'd like to add or change?" not in mk)
ok("/make-it's interview ends with the full restatement and waits for \"That's it\"",
   "say it back in your own words (`restate.md`, the full form" in mk and 'Wait for "That\'s it" before proceeding' in mk)
ok('/make-it writes .make-it/intent.md next to app-context.json, and the plan is held to it',
   'Next to it, write `.make-it/intent.md`' in mk and 'hold the plan to the restatement' in mk)
ok("/make-it's gate after the interview needs the person's \"That's it\"", "person's \"That's it\" to the restatement" in flat(mk))
ok('/make-it\'s state file points to the record', 'Intent: .make-it/intent.md (confirmed [DATE])' in mk)
for c in ('resume-it', 'retrofit-it', 'backlog-it'):
    ok(f'/{c} loads restate.md', '@~/.claude/make-it/references/restate.md' in raw(f'.claude/commands/{c}.md'))
rs = raw('.claude/commands/resume-it.md')
ok('/resume-it opens with one line from the record and reads it', 'Picking up:' in rs and '.make-it/intent.md\n.make-it-state.md' in rs)
ok('/resume-it says a feature back (stop trigger 1) and a bug report back with no guessed cause',
   'a new feature is stop trigger 1' in rs and 'never a guessed cause' in rs)
ok('/retrofit-it says the upgrade back before its plan', 'say it back in your own words, before the plan' in raw('.claude/commands/retrofit-it.md'))
for c in ('debug-it', 'resolve-it'):
    ok(f'/{c} says a person\'s report back before looking for a cause', 'restate.md`, A bug report' in flat(raw(f'.claude/commands/{c}.md')))
# the /backlog-it reference is three files, read as one, in order
bb = ''.join(raw(f'.claude/make-it/references/{n}') for n in ('backlog-board.md', 'backlog-board-2.md', 'backlog-board-3.md'))
ok('/backlog-it: a card records the day it was confirmed', 'restated:  YYYY-MM-DD' in bb)
ok('/backlog-it: clarify-first says the card back in full (the one-sentence reflect is gone)',
   'Reflect the understanding back' not in bb and '**Say it back in your own words** (`restate.md`): a new card is stop trigger 1' in bb)
ok('/backlog-it: a capture carries its reading, and the first question asks if it is right',
   '## In my words (not confirmed yet)' in bb and "The first question is always the restatement's" in flat(bb))
ok('/backlog-it: start leads with the card said back, and the old preamble paragraph is gone',
   '**Say the card back first**' in bb and 'Before you start: if anything about this is ambiguous' not in bb)
ok('/backlog-it: a lane that reads its card differently is held, under dispatch, groom --dispatch and plan',
   '**A mismatch holds the lane**' in bb and '`groom --dispatch`, and for each wave of a `plan`' in bb)
ok('the installers describe /restate-it', 'restate-it)' in raw('install.sh') and '"restate-it"' in raw('install.ps1'))

# --- one version ----------------------------------------------------------------------------------
V = raw('VERSION').strip()
cmd = raw(CMD)
ok('/restate-it reads the version at run time and says it first', 'cat ~/.claude/make-it/VERSION' in cmd
   and "The run's first line is `/restate-it <version>`" in cmd)
ok('/restate-it help opens with the version line, how to update and where changes are listed',
   '**/restate-it <version>.** Update with `/make-it update`.' in cmd and 'Version History' in cmd)
ok('/restate-it has no version number typed into it', not re.search(r'\b\d+\.\d+\.\d+\b', cmd), re.findall(r'\b\d+\.\d+\.\d+\b', cmd))

def version_drift(readme, ver):
    """Why the README and VERSION disagree, or '' when they agree."""
    sec = readme.split('## How /restate-it Works\n', 1)
    if len(sec) < 2:
        return 'no "How /restate-it Works" section'
    first = next((l for l in sec[1].split('\n') if l.strip()), '')
    if not first.startswith(f'**/restate-it {ver}.**'):
        return f'the section opens with "{first[:40]}", not "**/restate-it {ver}.**"'
    hist = readme.split('## Version History\n', 1)
    newest = re.search(r'^### v(\S+) --(?: (\d{4}-\d{2}-\d{2}) --)?', hist[1], re.M) if len(hist) == 2 else None
    if not newest or newest.group(1) != ver:
        return f'the newest Version History entry is {newest.group(1) if newest else "missing"}, not {ver}'
    if not newest.group(2):
        return f'the newest Version History entry (v{ver}) has no date: "### v{ver} -- YYYY-MM-DD -- <title>"'
    return ''
readme = raw('README.md')
why = version_drift(readme, V)
ok(f'the README\'s /restate-it line and newest Version History entry equal VERSION ({V})', not why, why)
ok('...and the check fails when the version line drifts', version_drift(readme.replace(f'**/restate-it {V}.**', '**/restate-it 0.0.1.**'), V) != '')
ok('...and when the history does', version_drift(readme.replace(f'### v{V} --', '### v0.0.1 --', 1), V) != '')
ok('...and when the newest entry has no date', version_drift(re.sub(rf'^### v{re.escape(V)} -- \d{{4}}-\d{{2}}-\d{{2}} --', f'### v{V} --', readme, count=1, flags=re.M), V) != '')
ok('the release script dates each Version History entry', '### v{ver} -- {datetime.date.today()} -- {head}' in raw('scripts/release-day.sh'))
ok('the release script moves the version line with VERSION', '**/{m.group(1)} {ver}.**' in raw('scripts/release-day.sh'))

sys.exit(1 if fail else 0)
PY
