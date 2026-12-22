#!/usr/bin/env python3
"""A stand-in for `security-pass.py scan`, for scripts/test-auto-scan-run.sh only (never named by a reference).

`security-pass.py after-save` starts it, instead of the real pass, when MAKE_IT_AUTOSCAN_TEST_STANDIN_PASS holds its
path: run as `<this file> <folder>`, no shell. It reads the folder it was given and writes a run folder the way `scan`
does (~/.cache/make-it-security/<project>/run-.../, each tool's own JSON shape, result.json by security-pass.py's own
collect()), then prints `result: <path>` last. No Docker, no network. What it reports is chosen by what is in the folder:
  bandit     B602 for each line holding shell=True (none on a line that holds nosec, any case: Bandit's own rule),
             B311 for each line holding random.random(, the hardcoded passwords B105 (a line starting
             `password = "`), B106 (`connect(password="`) and B107 (`def f(..., password="`), and an error (the
             file not read) for a file holding STANDIN_UNREADABLE   (.py files outside tests/; none: nothing to audit)
  semgrep    yaml.security.tls-verify-disabled for each line holding `verify: false`, and the secrets rule
             generic.secrets.security.detected-generic-secret for each line holding `secret_token: ` (every file
             is "scanned", but one holding STANDIN_SEMGREP_SKIPPED: left out of paths.scanned, nothing reported);
             K27.1: the PartialParsing errors semgrep 1.85.0 gave in the K26.5 rehearsal (kept verbatim in
             security-pass-fixtures/semgrep-partial-parsing.json), each for a file of the same name holding the same
             text at the same line (the scaffold's Dockerfile `ARG ...=`, watermark-check.sh's `review|block)`,
             worktree.sh's `* 100`), its paths made the file's; and a Timeout error (semgrep's shape, made here, not
             from the rehearsal) for a file holding STANDIN_SEMGREP_TIMEOUT
  npm-audit  GHSA-p6mc-m468-83gw (lodash, fixAvailable 4.17.21) for each package-lock.json that holds 4.17.15; K29.1:
             GHSA-xvch-5gv4-984h (minimist, fixAvailable 1.2.6) for one with a line holding minimist and 1.2.5
  trivy      a generic-api-key secret for each line holding API_KEY = " (the value goes only in Trivy's Match), and
             the vulnerability CVE-2024-22195 (Jinja2) for each requirements.txt that holds jinja2==3.1.2; K28: the
             vulnerability CVE-2026-0994 (protobuf) for each requirements.txt that holds protobuf==5.29.5, or a protobuf
             pin and STANDIN_TRIVY_STALE (a database that has not caught up); a requirements.txt with a protobuf pin is
             listed as a package target, with its Packages, as the pinned Trivy 0.68.2 lists a lock file (else, as before,
             only a file with a vulnerability is listed); each vulnerability's Title is the text of a top file
             standin-trivy-title when there is one. K29.1: Jinja2 matched in any case (its PkgName stays Jinja2);
             CVE-2026-3333 (zope.interface, a stand-in id) for zope.interface==5.4.0; a requirements.txt holding
             STANDIN_TRIVY_SKIPS is left out; with a top file standin-trivy-npm (k28.py NPM), CVE-2020-8203 (lodash,
             fixed in 4.17.19) for each package-lock.json or yarn.lock holding 4.17.15, CVE-2021-23337 (fixed in
             4.17.21) too for a yarn.lock, and CVE-2021-44906 (minimist) for a line holding minimist and 1.2.5
  pip-audit  K28.3: a report for each requirements.txt that holds a protobuf pin (its label the file), giving
             PYSEC-2026-1805 with the alias CVE-2026-0994 for protobuf==5.29.5 (the second rehearsal's save 3), and
             GHSA-aaaa-bbbb-cccc with the same alias as well when the file holds STANDIN_PIP_CHAIN (k28.py CHAIN); K29.1:
             also for one holding Jinja2==3.1.2 (written so: named jinja2, GHSA-h5c8-rqwp-cp95) or zope.interface==5.4.0
             (named zope-interface, PYSEC-2026-1111, a stand-in id); with no such file, nothing to audit
and by a file at the folder's top: standin-fails (exit 2, no result), standin-not-run (Semgrep NOT RUN), standin-dotdot
(the result path printed with a `..` in it), standin-trivy-not-run (Trivy NOT RUN), standin-trivy-exit-1 (K28.2 b: Trivy
exits 1 with a valid report that lists no file), standin-linkout (the run folder outside the cache, reached by a link in it),
standin-oddname (the run folder in the cache, but named report-..., not run-...).
K29: each semgrep finding carries extra.metadata.cwe and each bandit finding issue_cwe, as the real tools do (none for a
line holding STANDIN_NO_CWE); with a top file standin-shell-rules, semgrep also reports
python.lang.security.audit.subprocess-shell-true (CWE-78) on each shell=True line of a .py file, and bandit B404
(CWE-78) on each `import subprocess` line (the third rehearsal's save 4). K29.8: each semgrep finding's message is the
text of a top file standin-semgrep-message when there is one (semgrep builds its message from the matched code).
Each call is logged, one JSON line, to ~/standin-calls.log: the folder's real path and the result path printed.
"""
import importlib.util
import json
import os
import re
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
spec = importlib.util.spec_from_file_location("security_pass", os.path.join(ROOT, ".claude", "make-it", "scripts", "security-pass.py"))
sp = importlib.util.module_from_spec(spec)
spec.loader.exec_module(sp)
SKIP = {".git", ".venv", "node_modules", "__pycache__"}
PARTIAL = os.path.join(ROOT, "scripts", "security-pass-fixtures", "semgrep-partial-parsing.json")
CWE_NAMES = {"CWE-78": "Improper Neutralization of Special Elements used in an OS Command ('OS Command Injection')",
             "CWE-295": "Improper Certificate Validation", "CWE-798": "Use of Hard-coded Credentials"}
BANDIT_CWE = {"B602": 78, "B404": 78, "B311": 330, "B105": 259, "B106": 259, "B107": 259}  # bandit 1.8's issue_cwe.id
SHELL_MSG = ("Found 'subprocess' function 'run' with 'shell=True'. This is dangerous because this call will spawn the command "
             "using a shell process. Doing so propagates current shell settings and variables, which makes it much easier "
             "for a malicious actor to execute commands. Use 'shell=False' instead.")


def semgrep_errors(files):
    """K27.1: the rehearsal's own PartialParsing errors, each for the file it would be given for, and a Timeout."""
    out = []
    probe = json.load(open(PARTIAL, encoding="utf-8"))["errors"]
    for f, ls in sorted(files.items()):
        for e in probe:
            n, text = e["spans"][0]["start"]["line"], e["message"].split("`")[1].split("\n")[0]
            if os.path.basename(f) == os.path.basename(e["path"]) and n <= len(ls) and text in ls[n - 1]:
                out.append(json.loads(json.dumps(e).replace(json.dumps(e["path"])[1:-1], f)))
                break
        if any("STANDIN_SEMGREP_TIMEOUT" in l for l in ls):
            out.append({"code": 3, "level": "warn", "message": f"Timeout when running probe-bash on {f}:\n ", "path": f,
                        "rule_id": "probe-bash", "type": "Timeout"})
    return out


def log(folder, result):
    with open(os.path.expanduser("~/standin-calls.log"), "a", encoding="utf-8") as f:
        f.write(json.dumps({"folder": os.path.realpath(folder), "result": result}) + "\n")


def put(run_dir, name, obj, code=0, err=""):
    for ext, body in ((".json", None if obj is None else json.dumps(obj)), (".err", err), (".exit", f"{code}\n")):
        if body is not None:
            with open(os.path.join(run_dir, name + ext), "w", encoding="utf-8") as f:
                f.write(body)


def main(argv):
    if len(argv) != 1 or not os.path.isdir(argv[0]):
        log(argv[0] if argv else "", None)
        print("stand-in: no such folder", file=sys.stderr)
        return 2
    folder = argv[0]
    has = lambda name: os.path.exists(os.path.join(folder, name))
    if has("standin-fails"):
        log(folder, None)
        print("stand-in: the pass failed", file=sys.stderr)
        return 2
    files = {}
    for top, dirs, names in os.walk(folder):
        dirs[:] = sorted(d for d in dirs if d not in SKIP)
        for n in sorted(names):
            p = os.path.join(top, n)
            if n != ".git" and os.path.isfile(p) and not os.path.islink(p):
                with open(p, encoding="utf-8", errors="replace") as f:
                    files[os.path.relpath(p, folder)] = f.read().split("\n")
    run_dir = sp.new_run(folder)
    shown = os.path.join(run_dir, "result.json")
    if has("standin-linkout"):  # the run folder lives outside the cache; a link inside the cache points at it
        os.makedirs(os.path.expanduser("~/outside"), exist_ok=True)
        os.rmdir(run_dir)
        real = tempfile.mkdtemp(prefix="run-", dir=os.path.expanduser("~/outside"))
        os.symlink(real, run_dir)
        run_dir = real
    if has("standin-oddname"):  # in the cache, beside the run folders, but not named as one
        odd = os.path.join(os.path.dirname(run_dir), "report-" + os.path.basename(run_dir))
        os.rename(run_dir, odd)
        run_dir, shown = odd, os.path.join(odd, "result.json")
    if has("standin-dotdot"):
        proj = os.path.dirname(shown.rsplit(os.sep, 1)[0])
        shown = os.path.join(proj, "..", os.path.basename(proj), os.path.basename(os.path.dirname(shown)), "result.json")
    lines = lambda pred: [(f, i + 1, l) for f, ls in files.items() for i, l in enumerate(ls) if pred(f, l)]
    if has("standin-not-run"):
        put(run_dir, "semgrep", None, 125, "docker: Cannot connect to the Docker daemon. Is the docker daemon running?\n")
    else:
        seen = {f: ls for f, ls in files.items() if not any("STANDIN_SEMGREP_SKIPPED" in l for l in ls)}
        message = "\n".join(files["standin-semgrep-message"]) if "standin-semgrep-message" in files else None  # K29.8
        rules = [("yaml.security.tls-verify-disabled", "TLS verification is turned off", "CWE-295", lambda f, l: "verify: false" in l),
                 ("generic.secrets.security.detected-generic-secret", "A secret is written in a file", "CWE-798", lambda f, l: "secret_token: " in l)]
        if has("standin-shell-rules"):  # K29.5: the third rehearsal's save 4: the rule, with a message in semgrep's form
            rules.append(("python.lang.security.audit.subprocess-shell-true", SHELL_MSG, "CWE-78", lambda f, l: f.endswith(".py") and "shell=True" in l))
        put(run_dir, "semgrep", {"errors": semgrep_errors(seen), "paths": {"scanned": sorted(seen)}, "results": [
            {"check_id": rule, "path": f, "start": {"line": n}, "end": {"line": n},
             "extra": {"message": message or msg, "severity": "WARNING",
                       "metadata": {} if "STANDIN_NO_CWE" in l else {"cwe": [f"{cwe}: {CWE_NAMES[cwe]}"]}}}
            for rule, msg, cwe, hit in rules for f, n, l in lines(lambda f, l: f in seen and hit(f, l))]})
    py = sorted(f for f in files if f.endswith(".py") and "tests" not in f.split(os.sep)[:-1])
    unread = [f for f in py if any("STANDIN_UNREADABLE" in l for l in files[f])]
    py = [f for f in py if f not in unread]
    if py or unread:
        found = [("B602", "subprocess_popen_with_shell_equals_true", "HIGH", f, n) for f, n, l in lines(
            lambda f, l: f in py and "shell=True" in l and "nosec" not in l.lower())]
        found += [("B311", "blacklist", "LOW", f, n) for f, n, l in lines(lambda f, l: f in py and "random.random(" in l)]
        if has("standin-shell-rules"):  # K29.5: bandit's B404 on each import of subprocess
            found += [("B404", "blacklist", "LOW", f, n) for f, n, l in lines(lambda f, l: f in py and l.strip() == "import subprocess")]
        for tid, name, hit in (("B105", "hardcoded_password_string", lambda l: re.match(r'\s*password = "', l)),
                               ("B106", "hardcoded_password_funcarg", lambda l: 'connect(password="' in l),
                               ("B107", "hardcoded_password_default", lambda l: re.match(r'\s*def \w+\(.*password="', l))):
            found += [(tid, name, "LOW", f, n) for f, n, l in lines(lambda f, l: f in py and hit(l))]
        metrics = {"./" + f: {"loc": max(1, len(files[f]))} for f in py}
        metrics["_totals"] = {"loc": sum(m["loc"] for m in metrics.values())}
        put(run_dir, "bandit", {"errors": [{"filename": "./" + f, "reason": "syntax error while parsing AST from file"} for f in unread],
                                "metrics": metrics, "results": [
            dict({"filename": "./" + f, "test_id": tid, "test_name": name, "issue_severity": sev, "line_number": n,
                  "line_range": [n], "issue_text": "issue text built from the code"},
                 **({} if "STANDIN_NO_CWE" in files[f][n - 1] else {"issue_cwe": {"id": BANDIT_CWE[tid], "link": "https://cwe.mitre.org/"}}))
            for tid, name, sev, f, n in sorted(found, key=lambda x: (x[3], x[4]))]}, 1 if found else 0)
    else:
        with open(os.path.join(run_dir, "bandit.none"), "w") as f:
            f.write(sp.NOTHING["bandit"] + "\n")
    locks = sorted(f for f in files if os.path.basename(f) == "package-lock.json")
    for k, lock in enumerate(locks, 1):
        vulns = {}
        if any("4.17.15" in l for l in files[lock]):
            vulns["lodash"] = {"name": "lodash", "severity": "high", "via": [{"source": 1094499, "name": "lodash", "title": "Prototype Pollution in lodash",
                               "url": "https://github.com/advisories/GHSA-p6mc-m468-83gw", "severity": "high"}],
                               "fixAvailable": {"name": "lodash", "version": "4.17.21", "isSemVerMajor": False}}
        if any("minimist" in l and "1.2.5" in l for l in files[lock]):
            vulns["minimist"] = {"name": "minimist", "severity": "critical", "via": [{"source": 1096302, "name": "minimist",
                                 "title": "Prototype Pollution in minimist", "url": "https://github.com/advisories/GHSA-xvch-5gv4-984h",
                                 "severity": "critical"}], "fixAvailable": {"name": "minimist", "version": "1.2.6", "isSemVerMajor": False}}
        put(run_dir, f"npm-audit--{k}", {"auditReportVersion": 2, "vulnerabilities": vulns, "metadata": {
            "vulnerabilities": {"total": len(vulns)}, "dependencies": {"total": 1}}}, 1 if vulns else 0)
        with open(os.path.join(run_dir, f"npm-audit--{k}.label"), "w") as f:
            f.write(json.dumps(lock) + "\n")
    if not locks:
        with open(os.path.join(run_dir, "npm-audit.none"), "w") as f:
            f.write(sp.NOTHING["npm-audit"] + "\n")
    pins = lambda f: [l.split("==", 1)[1].split()[0] for l in files[f] if l.startswith("protobuf==")]
    audited = lambda f: pins(f) or any(l.startswith(("Jinja2==", "zope.interface==")) for l in files[f])
    reqs = sorted(f for f in files if os.path.basename(f) == "requirements.txt" and audited(f))
    for k, req in enumerate(reqs, 1):
        chain = any("STANDIN_PIP_CHAIN" in l for l in files[req])  # k28.py CHAIN: two records sharing an alias
        deps = [{"name": "protobuf", "version": v, "vulns": ([
            {"id": "PYSEC-2026-1805", "fix_versions": ["5.29.6"], "aliases": ["CVE-2026-0994"],
             "description": "protobuf: a recursion limit bypass in the Python implementation"}]
            + ([{"id": "GHSA-aaaa-bbbb-cccc", "fix_versions": ["5.29.6"], "aliases": ["CVE-2026-0994"], "description": "second record"}]
               if chain else [])) if v == "5.29.5" else []} for v in pins(req)]
        if any(l.startswith("Jinja2==3.1.2") for l in files[req]):  # pip-audit names it as PEP 503 does
            deps.append({"name": "jinja2", "version": "3.1.2", "vulns": [{"id": "GHSA-h5c8-rqwp-cp95", "fix_versions": ["3.1.3"],
                         "aliases": ["CVE-2024-22195"], "description": "Jinja vulnerable to HTML attribute injection"}]})
        if any(l.startswith("zope.interface==5.4.0") for l in files[req]):
            deps.append({"name": "zope-interface", "version": "5.4.0", "vulns": [{"id": "PYSEC-2026-1111", "fix_versions": ["5.4.1"],
                         "aliases": ["CVE-2026-2222"], "description": "zope.interface: a stand-in advisory"}]})
        put(run_dir, f"pip-audit--{k}", {"dependencies": deps, "fixes": []}, 1 if any(d["vulns"] for d in deps) else 0)
        with open(os.path.join(run_dir, f"pip-audit--{k}.label"), "w") as f:
            f.write(json.dumps(req) + "\n")
    if not reqs:
        with open(os.path.join(run_dir, "pip-audit.none"), "w") as f:
            f.write(sp.NOTHING["pip-audit"] + "\n")
    secrets = {}
    for f, n, l in lines(lambda f, l: re.search(r'API_KEY = "', l)):
        secrets.setdefault(f, []).append({"RuleID": "generic-api-key", "Category": "general", "Severity": "CRITICAL",
                                          "Title": "Generic API Key", "StartLine": n, "EndLine": n, "Match": l})
    title = "\n".join(files["standin-trivy-title"]) if "standin-trivy-title" in files else None
    vulns = []
    for f in sorted(files):
        if has("standin-trivy-npm") and os.path.basename(f) in ("package-lock.json", "yarn.lock"):  # k28.py NPM
            found = [{"VulnerabilityID": "CVE-2020-8203", "PkgName": "lodash", "InstalledVersion": "4.17.15", "FixedVersion": "4.17.19",
                      "Severity": "HIGH", "Title": "nodejs-lodash: prototype pollution in zipObjectDeep function",
                      "References": ["https://github.com/advisories/GHSA-p6mc-m468-83gw"]}] if any("4.17.15" in l for l in files[f]) else []
            if f.endswith("yarn.lock") and found:
                found.append({"VulnerabilityID": "CVE-2021-23337", "PkgName": "lodash", "InstalledVersion": "4.17.15",
                              "FixedVersion": "4.17.21", "Severity": "HIGH", "Title": "nodejs-lodash: command injection via template"})
            if any("minimist" in l and "1.2.5" in l for l in files[f]):
                found.append({"VulnerabilityID": "CVE-2021-44906", "PkgName": "minimist", "InstalledVersion": "1.2.5",
                              "FixedVersion": "1.2.6", "Severity": "CRITICAL", "Title": "minimist: prototype pollution"})
            if found:
                vulns.append({"Target": f, "Class": "lang-pkgs", "Type": "yarn" if f.endswith("yarn.lock") else "npm", "Vulnerabilities": found})
            continue
        if os.path.basename(f) != "requirements.txt" or any("STANDIN_TRIVY_SKIPS" in l for l in files[f]):
            continue
        found = [{"VulnerabilityID": "CVE-2024-22195", "PkgName": "Jinja2", "InstalledVersion": "3.1.2", "FixedVersion": "3.1.3",
                  "Severity": "MEDIUM", "Title": title or "jinja2: HTML attribute injection"}] if any("jinja2==3.1.2" in l.lower() for l in files[f]) else []
        found += [{"VulnerabilityID": "CVE-2026-3333", "PkgName": "zope.interface", "InstalledVersion": "5.4.0", "FixedVersion": "5.4.1",
                   "Severity": "MEDIUM", "Title": "zope.interface: a stand-in advisory"}] if any(l.startswith("zope.interface==5.4.0") for l in files[f]) else []
        found += [{"VulnerabilityID": "CVE-2026-0994", "PkgName": "protobuf", "InstalledVersion": v, "FixedVersion": "5.29.6",
                   "Severity": "HIGH", "Title": title or "protobuf: recursion limit bypass"}
                  for v in pins(f) if v == "5.29.5" or any("STANDIN_TRIVY_STALE" in l for l in files[f])]
        if pins(f):
            vulns.append({"Target": f, "Class": "lang-pkgs", "Type": "pip", "Packages": [
                {"Name": "protobuf", "Version": v} for v in pins(f)], "Vulnerabilities": found})
        elif found:
            vulns.append({"Target": f, "Class": "lang-pkgs", "Type": "pip", "Vulnerabilities": found})
    if has("standin-trivy-not-run"):
        put(run_dir, "trivy", None, 1, "FATAL\tfatal error: scan error: unable to initialize a scan service\n")
    elif has("standin-trivy-exit-1"):  # k27.py y2a: a valid report, and the exit status of an error
        put(run_dir, "trivy", {"SchemaVersion": 2, "ArtifactName": "/src", "Results": []}, 1,
            "FATAL\tfatal error: scan error: a scan of part of the folder failed\n")
    else:
        put(run_dir, "trivy", {"SchemaVersion": 2, "ArtifactName": "/src", "Results": vulns + [
            {"Target": f, "Class": "secret", "Secrets": s} for f, s in sorted(secrets.items())]})
    with open(os.path.join(run_dir, "result.json"), "w") as f:
        json.dump({"project": os.path.realpath(folder), "run_dir": run_dir, "scanners": sp.collect(run_dir)}, f, indent=1)
    log(folder, shown)
    print(f"result: {shown}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
