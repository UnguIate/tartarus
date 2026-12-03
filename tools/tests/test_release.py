import hashlib
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import release


class ReleaseChecks(unittest.TestCase):
    def setUp(self):
        scratch = tempfile.TemporaryDirectory()
        self.addCleanup(scratch.cleanup)
        self.directory = Path(scratch.name)
        self.version = "1.48.9"
        self.publisher = release.Publisher(self.version, "test-commit", self.directory, {})
        self.remote = None
        self.assets = {}
        self.uploads = []
        self.cf_calls = 0
        self.fail_publication_once = False
        self.files = {release.ADDON: b"tested add-on", release.COMPANION: b"tested x64", release.SETUP: b"tested setup"}
        self.patch("view", self.view)
        self.patch("gh", self.gh)
        self.patch("checked_run", lambda: "55")
        self.patch("latest_tag", lambda: "v1.48.1")
        self.patch("notes", lambda: "Fixed cooldown updates.")
        self.addCleanup(self.enter_patch(release, "command", self.cf).stop)

    @staticmethod
    def enter_patch(target, name, value):
        mock = patch.object(target, name, value)
        mock.start()
        return mock

    def patch(self, name, value):
        self.addCleanup(self.enter_patch(self.publisher, name, value).stop)

    def view(self):
        if self.remote is None:
            return None
        return {**self.remote, "assets": [
            {"name": name, "state": "uploaded", "digest": "sha256:" + hashlib.sha256(data).hexdigest()}
            for name, data in self.assets.items()
        ]}

    def gh(self, *args):
        def flag(name):
            return args[args.index(name) + 1]
        if args[:2] == ("run", "download"):
            self.assertEqual(args[2], "55")
            for name, data in self.files.items():
                if (name == release.ADDON) == (flag("--name") == "addon"):
                    (Path(flag("--dir")) / name).write_bytes(data)
        elif args[:2] == ("release", "create"):
            self.assertIsNone(self.remote)
            self.remote = {"body": Path(flag("--notes-file")).read_text(), "isDraft": True, "url": "test release"}
        elif args[:2] == ("release", "upload"):
            path = Path(args[-1])
            self.assertNotIn(path.name, self.assets)
            self.assets[path.name] = path.read_bytes()
            self.uploads.append(path.name)
            if self.fail_publication_once:
                self.fail_publication_once = False
                raise release.ReleaseError("network lost after GitHub stored asset")
        elif args[:2] == ("release", "edit"):
            if "--notes-file" in args:
                self.remote["body"] = Path(flag("--notes-file")).read_text()
            else:
                self.latest_flag = "--latest" in args
                for name, expected in self.files.items():
                    self.assertEqual(self.assets[name], expected)
                self.remote["isDraft"] = False
        elif args[:2] == ("release", "download"):
            (Path(flag("--dir")) / release.ADDON).write_bytes(self.assets[release.ADDON])
        else:
            self.fail(f"Unexpected GitHub operation {args}")

    def cf(self, *args):
        self.assertFalse(self.remote["isDraft"])
        self.assertEqual(self.assets[release.ADDON], Path(args[args.index("--archive")+1]).read_bytes())
        self.cf_calls += 1
        return SimpleNamespace(stdout=json.dumps({"projectId": 1848425, "fileId": 1234}))

    def test_checks_gate_publication(self):
        def broken():
            raise subprocess.CalledProcessError(1, "checks")
        self.patch("checked_run", broken)
        with self.assertRaises(subprocess.CalledProcessError):
            self.publisher.submit(None)
        self.assertIsNone(self.remote)
        self.assertEqual(self.cf_calls, 0)

    def test_interrupted_draft_resumes_and_completed_release_is_idempotent(self):
        self.fail_publication_once = True
        with self.assertRaises(release.ReleaseError):
            self.publisher.submit(None)
        self.assertTrue(self.remote["isDraft"])
        self.assertEqual(self.cf_calls, 0)
        self.assertEqual(self.publisher.submit(None), 1234)
        self.assertEqual(self.publisher.submit(None), 1234)
        self.assertEqual(self.uploads, [release.ADDON, release.COMPANION, release.SETUP, release.SUMS])
        self.assertEqual(self.cf_calls, 1)

    def test_missing_setup_stops_before_draft_creation(self):
        del self.files[release.SETUP]
        with self.assertRaisesRegex(release.ReleaseError, "missing TartarusDeckCompanion-Setup"):
            self.publisher.submit(None)
        self.assertIsNone(self.remote)
        self.assertEqual(self.cf_calls, 0)

    def test_portable_only_release_can_resume_its_original_receipt(self):
        del self.files[release.SETUP]
        self.publisher = release.Publisher("1.48.2", "old-commit", self.directory, {})
        self.patch("checked_run", lambda: "55")
        self.patch("gh", self.gh)
        hashes = self.publisher.tested_build()
        self.assertEqual(set(hashes), {release.ADDON, release.COMPANION, release.SUMS})
        self.assertEqual(self.publisher.tested_build(), hashes)

    def test_mismatched_draft_is_never_overwritten(self):
        self.fail_publication_once = True
        with self.assertRaises(release.ReleaseError):
            self.publisher.submit(None)
        self.assets[release.ADDON] = b"different build"
        with self.assertRaisesRegex(release.ReleaseError, "differs"):
            self.publisher.submit(None)
        self.assertEqual(self.assets[release.ADDON], b"different build")
        self.assertTrue(self.remote["isDraft"])
        self.assertEqual(self.cf_calls, 0)

    def test_competing_machine_cannot_duplicate_a_submission(self):
        self.publisher.publish_github(None, "different-machine")
        with self.assertRaisesRegex(release.ReleaseError, "originated elsewhere"):
            self.publisher.submit(None)
        self.assertEqual(self.cf_calls, 0)

    def test_foreign_draft_is_untouched_even_when_reconciling(self):
        self.remote = {"body": "Maintainer's draft", "isDraft": True, "url": "test"}
        for file_id in (None, 1234):
            with self.assertRaisesRegex(release.ReleaseError, "different publisher"):
                self.publisher.submit(file_id)
        self.assertTrue(self.remote["isDraft"])
        self.assertEqual(self.assets, {})
        self.assertEqual(self.cf_calls, 0)

    def test_swapped_published_file_cannot_reach_curseforge(self):
        (self.directory / "publisher-id").write_text("local")
        self.publisher.publish_github(None, "local")
        self.assets[release.SETUP] = b"replacement after release"
        with self.assertRaisesRegex(release.ReleaseError, "differs from the tested"):
            self.publisher.submit(None)
        self.assertEqual(self.cf_calls, 0)

    def test_finishing_older_draft_preserves_latest_downloads(self):
        self.patch("latest_tag", lambda: "v2.0.0")
        self.publisher.submit(None)
        self.assertFalse(self.latest_flag)

    def test_manifest_edit_is_narrow_and_rejects_ambiguous_versions(self):
        toc, pattern = next(iter(release.MANIFESTS.items()))
        self.assertTrue(toc.endswith(".toc"))
        before = b"## Interface: 16001\r\n## Version: 1.48.1\r\nMain.lua\r\n"
        updated, old = release.bump(before, pattern, self.version)
        self.assertEqual(updated, before.replace(old.encode(), self.version.encode()))
        with self.assertRaises(release.ReleaseError):
            release.bump(before + before, pattern, self.version)


class VersionCommitChecks(unittest.TestCase):
    def setUp(self):
        scratch = tempfile.TemporaryDirectory()
        self.addCleanup(scratch.cleanup)
        home = Path(scratch.name)
        repo = home / "checkout"
        repo.mkdir()
        self.addCleanup(ReleaseChecks.enter_patch(release, "ROOT", repo).stop)
        release.git("init", "-b", "main")
        release.git("config", "user.name", "Release test")
        release.git("config", "user.email", "test@example.invalid")
        release.git("config", "commit.gpgsign", "false")
        release.git("config", "tag.gpgsign", "false")
        release.git("config", "core.autocrlf", "false")
        release.git("init", "--bare", str(home / "remote.git"))
        for name, data in zip(release.MANIFESTS, ["## Version: 1.0.0", "<Version>1.0.0</Version>"]):
            path = repo / name
            path.parent.mkdir(parents=True)
            path.write_bytes((data + "\n").encode())
        release.git("add", ".")
        release.git("commit", "-m", "Initial source")
        release.git("remote", "add", "origin", str(home / "remote.git"))
        release.git("push", "origin", "main")
        run_git = release.git
        def local_git(*args):
            if args[:2] == ("remote", "get-url"):
                return "https://github.com/UnguIate/tartarus.git"
            return run_git(*args)
        self.addCleanup(ReleaseChecks.enter_patch(release, "git", local_git).stop)

    def test_one_version_commit_and_one_pushed_tag_across_retries(self):
        sha = release.prepare_source("1.0.1")
        self.assertEqual(sha, release.git("rev-parse", "v1.0.1^{commit}"))
        self.assertEqual(sha, release.git("rev-parse", "origin/main"))
        self.assertEqual(sha, release.prepare_source("1.0.1"))
        self.assertEqual("2", release.git("rev-list", "--count", "HEAD"))
        for name in release.MANIFESTS:
            self.assertIn("1.0.1", release.git("show", f"v1.0.1:{name}"))

    def test_uncommitted_code_is_preserved(self):
        path = release.ROOT / "draft.lua"
        path.write_bytes(b"draft")
        original = release.git("rev-parse", "HEAD")
        with self.assertRaisesRegex(release.ReleaseError, "Commit the changes"):
            release.prepare_source("1.0.1")
        self.assertEqual(release.git("rev-parse", "HEAD"), original)
        self.assertEqual(path.read_bytes(), b"draft")
        self.assertFalse(release.git("tag", "--list"))
