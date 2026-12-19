#!/usr/bin/env python3
"""restate-check.py -- check a restatement before anyone sees it (/restate-it, references/restate.md).

A restatement is Claude saying back, in its own words, what a person asked for. This checks the
parts a script can check:

  - own words: no run of --run words (default 8) copied from the person's request;
  - the eight parts are there and none is empty (the full form), or one short line (--short);
  - plain English for a reader who isn't technical (--audience plain, the default): no shorthand,
    and every abbreviation spelled out the first time it is used.

It also says, without failing, which technical words a reader who isn't technical may not know
("check:" lines: keep one only when the point needs it, explained in place), and whether an
assumption is marked "(changes what gets built)" -- a stop trigger ("stop:" line).

usage: restate-check.py --request FILE --restatement FILE [--short] [--audience plain|technical] [--run N]
       restate-check.py --labels            the eight labels, one per line (restate.md must match)
FILE may be "-" for standard input (one of the two at most).

exit 0 = passed (read the check: and stop: lines), 1 = failed (rewrite it and check again),
2 = not checked (a file could not be read, or the arguments are wrong). A check that could not run
is never reported as passed.

Standard library only. Run it with python3 -I.
"""
import argparse
import re
import sys

# The eight parts, in order. references/restate.md lists the same labels; scripts/test-restate-it.sh
# fails when the two differ.
LABELS = [
    "Why you want this",
    "What's wrong today",
    "What you asked for",
    "Limits",
    "What I won't do",
    "What I'm assuming",
    "How you'll know it's done",
    "What I'll change",
]
SHORT_LEAD = "In my words:"
SHORT_MAX_WORDS = 60
CHANGES_MARK = "(changes what gets built)"

# Shorthand a reader who isn't technical has to decode. Each is matched as written, case-insensitive.
SHORTHAND = [
    ("->", "an arrow: say it in words"),
    ("\u2192", "an arrow: say it in words"),
    ("=>", "an arrow: say it in words"),
    ("w/o", "write \"without\""),
    ("w/", "write \"with\""),
    ("b/c", "write \"because\""),
    ("e.g.", "write \"for example\""),
    ("i.e.", "write \"that is\""),
    ("etc.", "name the rest, or say \"and so on\""),
    (" & ", "write \"and\""),
    (" vs ", "write \"or\" or \"compared with\""),
    (" vs. ", "write \"or\" or \"compared with\""),
    ("approx.", "write \"about\""),
    ("tbd", "say what is still to be decided"),
    ("n/a", "say why it does not apply"),
    ("fyi", "drop it, or write it out"),
    ("asap", "say when"),
    ("aka", "write \"also called\""),
]
# Abbreviations everyone reads without a second thought.
ALLOWED_ABBREVIATIONS = {"OK", "AI", "ID", "PDF", "TV", "US", "UK", "USA", "AM", "PM"}
# Words a reader who isn't technical may not know. Not a failure: a "check:" line.
JARGON = [
    "api", "endpoint", "schema", "migration", "repo", "repository", "commit", "branch", "merge",
    "deploy", "frontend", "backend", "middleware", "payload", "refactor", "config", "env var",
    "environment variable", "stack trace", "regex", "worktree", "subagent", "orchestrator",
    "docker", "container", "kubernetes", "oauth", "oidc", "rbac", "crud", "sql", "json", "yaml",
    "npm", "pip", "dependency", "runtime", "query", "webhook", "token", "cli",
]


def words(text):
    """Lower-case words, punctuation dropped, apostrophes kept inside a word."""
    text = text.replace("\u2019", "'")
    return re.findall(r"[a-z0-9]+(?:'[a-z0-9]+)*", text.lower())


def copied_runs(request, restatement, n):
    """Every run of n or more words in the restatement that also appears in the request, merged."""
    req, res = words(request), words(restatement)
    if len(req) < n or len(res) < n:
        return []
    grams = {tuple(req[i:i + n]) for i in range(len(req) - n + 1)}
    hit = [False] * len(res)
    for i in range(len(res) - n + 1):
        if tuple(res[i:i + n]) in grams:
            for j in range(i, i + n):
                hit[j] = True
    runs, i = [], 0
    while i < len(res):
        if hit[i]:
            j = i
            while j < len(res) and hit[j]:
                j += 1
            runs.append(" ".join(res[i:j]))
            i = j
        else:
            i += 1
    return runs


def label_re(label):
    """A label that starts a line: after spaces, '#'s, a '-', '*' or '1.' list mark, and '**' bold."""
    lab = re.escape(label).replace("\\'", "'").replace("'", "['\u2019]")
    return re.compile(r"^[ \t]*(?:#+[ \t]*)?(?:[-*][ \t]+|\d+[.)][ \t]+)?(?:\*\*|__)?" + lab + r"(?![a-z])[.:]?(?:\*\*|__)?[.:]?",
                      re.IGNORECASE | re.MULTILINE)


def parts(text):
    """{label: its text} for every label found, the text running to the next label."""
    found = []
    for lab in LABELS:
        m = label_re(lab).search(text)
        if m:
            found.append((m.start(), m.end(), lab))
    found.sort()
    out = {}
    for k, (start, end, lab) in enumerate(found):
        stop = found[k + 1][0] if k + 1 < len(found) else len(text)
        out[lab] = text[end:stop].strip()
    return out


def without_code(text):
    """The text with `code spans` and fenced blocks blanked: a command name is not an abbreviation."""
    text = re.sub(r"```.*?```", " ", text, flags=re.DOTALL)
    return re.sub(r"`[^`\n]*`", " ", text)


def shorthand_found(text):
    low = " " + without_code(text).lower().replace("\n", " ") + " "
    hits = []
    for s, fix in SHORTHAND:
        token = s.strip()
        if s != token:  # spaced forms (" & ", " vs ") are matched with their spaces
            found = s in low
        elif re.match(r"^[a-z/.]+$", token):
            found = re.search(r"(?<![a-z0-9])" + re.escape(token) + r"(?![a-z0-9])", low) is not None
        else:
            found = token in low
        if found:
            hits.append((token, fix))
    return hits


def unexplained_abbreviations(text):
    """Abbreviations (two or more capitals) whose first use is not spelled out next to it."""
    plain = without_code(text)
    seen, bad = set(), []
    for m in re.finditer(r"\b([A-Z][A-Z0-9]{1,})(s?)\b", plain):
        ab = m.group(1)
        if ab in ALLOWED_ABBREVIATIONS or ab in seen:
            continue
        seen.add(ab)
        after = plain[m.end():m.end() + 3]
        before = plain[max(0, m.start() - 1):m.start()]
        if after.lstrip().startswith("(") or (before == "(" and plain[m.end():m.end() + 1] == ")"):
            continue  # "SSO (single sign-on)" or "single sign-on (SSO)"
        bad.append(ab)
    return bad


def jargon_found(text):
    low = " " + without_code(text).lower() + " "
    return [j for j in JARGON if re.search(r"(?<![a-z])" + re.escape(j) + r"s?(?![a-z])", low)]


def read(path, stdin_used):
    if path == "-":
        if stdin_used[0]:
            raise OSError("only one of the two files can be standard input")
        stdin_used[0] = True
        return sys.stdin.read()
    with open(path, encoding="utf-8") as f:
        return f.read()


def main(argv):
    ap = argparse.ArgumentParser(add_help=True)
    ap.add_argument("--request")
    ap.add_argument("--restatement")
    ap.add_argument("--short", action="store_true")
    ap.add_argument("--audience", choices=["plain", "technical"], default="plain")
    ap.add_argument("--run", type=int, default=8)
    ap.add_argument("--labels", action="store_true")
    try:
        a = ap.parse_args(argv)
    except SystemExit as e:
        if e.code == 0:
            return 0
        print("NOT CHECKED: the arguments are wrong (see --help)")
        return 2
    if a.labels:
        print("\n".join(LABELS))
        return 0
    if not a.request or not a.restatement:
        print("NOT CHECKED: give both --request and --restatement")
        return 2
    if a.run < 3:
        print("NOT CHECKED: --run must be 3 or more")
        return 2
    used = [False]
    try:
        request = read(a.request, used)
    except (OSError, UnicodeDecodeError) as e:
        print(f"NOT CHECKED: the request could not be read ({e})")
        return 2
    try:
        text = read(a.restatement, used)
    except (OSError, UnicodeDecodeError) as e:
        print(f"NOT CHECKED: the restatement could not be read ({e})")
        return 2
    if not request.strip():
        print("NOT CHECKED: the request is empty, so there is nothing to compare against")
        return 2
    if not text.strip():
        print("FAIL the restatement is empty")
        print("FAILED (1)")
        return 1

    fails, notes = [], []

    runs = copied_runs(request, text, a.run)
    for r in runs:
        fails.append(f"copied from the request ({len(r.split())} words): \"{r}\" -- say it in your own words")
    if not runs:
        notes.append(f"ok   own words: no run of {a.run} or more words from the request")

    if a.short:
        body = text.strip()
        if not body.startswith(SHORT_LEAD):
            fails.append(f"the one-line form starts with \"{SHORT_LEAD}\"")
        n = len(words(body))
        if n > SHORT_MAX_WORDS:
            fails.append(f"the one-line form is {n} words; keep it to {SHORT_MAX_WORDS} or fewer, or use the full form")
        if "\n" in body:
            fails.append("the one-line form is one line")
    else:
        got = parts(text)
        missing = [lab for lab in LABELS if lab not in got]
        empty = [lab for lab in LABELS if lab in got and not got[lab]]
        for lab in missing:
            fails.append(f"missing part: \"{lab}\"")
        for lab in empty:
            fails.append(f"empty part: \"{lab}\"")
        if not missing and not empty:
            notes.append("ok   all eight parts are there")
        if CHANGES_MARK in got.get("What I'm assuming", ""):
            notes.append(f"stop: an assumption is marked {CHANGES_MARK}: wait for the person's pick")

    if a.audience == "plain":
        for token, fix in shorthand_found(text):
            fails.append(f"shorthand \"{token}\": {fix}")
        for ab in unexplained_abbreviations(text):
            fails.append(f"abbreviation \"{ab}\" is not spelled out the first time: write what it stands for next to it, or use plain words")
        for j in jargon_found(text):
            notes.append(f"check: \"{j}\" may be unfamiliar to someone who isn't technical: keep it only if the point needs it, and explain it in place")

    for line in notes:
        print(line)
    for line in fails:
        print(f"FAIL {line}")
    if fails:
        print(f"FAILED ({len(fails)})")
        return 1
    print("PASSED")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
