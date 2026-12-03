import hashlib
import io
import json
from pathlib import Path
import sys
import tempfile
import unittest
from concurrent.futures import ThreadPoolExecutor
from email import policy
from email.parser import BytesParser
from unittest.mock import Mock, patch
from urllib.error import HTTPError
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import curseforge_release as release


class Fake:
    def __init__(self):
        self.uploads = []
        self.checked = []
        self.failure = None

    def game_version(self, interface):
        assert interface == "16001"
        return 17053, "1.60.1"

    def upload(self, blob, version, notes, game_id):
        self.uploads.append((blob, version, notes, game_id))
        if self.failure:
            raise self.failure
        return 97531

    def verify_file(self, file_id, blob):
        self.checked.append((file_id, blob))
        if self.failure:
            raise self.failure


class JournalTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        folder = Path(self.tmp.name)
        self.state = folder / "state"
        archive = folder / "release.zip"
        with zipfile.ZipFile(archive, "w") as z:
            z.writestr(release.TOC, "## Title: Tartarus Deck\n## Interface: 16001\n## Version: 1.2.3\n")
        self.blob = archive.read_bytes()
        notes = folder / "notes.md"
        notes.write_text("Changed compass", encoding="utf-8")
        self.kw = dict(version="1.2.3", notes=notes, archive=archive, state_dir=self.state,
                       sha256=hashlib.sha256(self.blob).hexdigest())
        self.client = Fake()

    def test_preflight_has_no_side_effects(self):
        result = release.run(self.client, check_only=True, **self.kw)
        self.assertEqual(result["gameVersionId"], 17053)
        self.assertFalse(self.state.exists())
        self.assertFalse(self.client.uploads)

    def test_wrong_version_and_digest_rejected_before_state_creation(self):
        for change in ({"version": "9.8.7"}, {"sha256": "1" * 64}):
            with self.assertRaises(release.ReleaseError):
                release.run(self.client, **(self.kw | change))
        self.assertFalse(self.state.exists())
        self.assertFalse(self.client.uploads)

    def test_success_returns_same_receipt_without_resending(self):
        first = release.run(self.client, **self.kw)
        self.assertEqual(first["fileId"], 97531)
        self.assertEqual(self.client.uploads, [(self.blob, "1.2.3", "Changed compass", 17053)])
        self.assertEqual(release.run(Fake(), **self.kw), first)
        with self.assertRaisesRegex(release.ReleaseError, "already recorded"):
            release.run(self.client, file_id=77, **self.kw)

    def test_uncertain_request_requires_verified_existing_file(self):
        self.client.failure = TimeoutError()
        with self.assertRaisesRegex(release.ReleaseError, "unconfirmed"):
            release.run(self.client, **self.kw)
        with self.assertRaisesRegex(release.ReleaseError, "--curseforge-file-id"):
            release.run(self.client, **self.kw)
        self.client.failure = release.ReleaseError("mismatched bytes")
        with self.assertRaisesRegex(release.ReleaseError, "mismatched"):
            release.run(self.client, file_id=903, **self.kw)
        self.assertFalse(list(self.state.glob("*receipt*")))
        self.client.failure = None
        receipt = release.run(self.client, file_id=903, **self.kw)
        self.assertEqual(receipt["fileId"], 903)
        self.assertEqual(release.run(self.client, **self.kw), receipt)
        self.assertEqual(len(self.client.uploads), 1)

    def test_definite_http_rejections_allow_corrected_retry(self):
        for status in (400, 401, 403, 413, 415, 422):
            with self.subTest(status=status):
                self.client.failure = HTTPError(release.AUTHOR, status, "rejected", {}, io.BytesIO())
                with self.assertRaisesRegex(release.ReleaseError, f"rejected the upload .HTTP {status}"):
                    release.run(self.client, **self.kw)
                self.assertFalse(list(self.state.glob("*intent*")))
        self.client.failure = None
        self.assertEqual(release.run(self.client, **self.kw)["fileId"], 97531)

    def test_conflict_and_server_error_preserve_reservation(self):
        for status in (409, 429, 500, 503):
            with self.subTest(status=status):
                self.client.failure = HTTPError(release.AUTHOR, status, "uncertain", {}, io.BytesIO())
                kwargs = self.kw | {"state_dir": self.state / str(status)}
                with self.assertRaisesRegex(release.ReleaseError, "upload unconfirmed"):
                    release.run(self.client, **kwargs)
                with self.assertRaisesRegex(release.ReleaseError, "--curseforge-file-id"):
                    release.run(self.client, **kwargs)

    def test_changed_artifact_with_same_version_cannot_reuse_pending_record(self):
        self.client.failure = TimeoutError()
        with self.assertRaises(release.ReleaseError):
            release.run(self.client, **self.kw)
        with zipfile.ZipFile(self.kw["archive"], "a") as z:
            z.writestr("TartarusDeck/extras.lua", "return true")
        self.kw["sha256"] = hashlib.sha256(self.kw["archive"].read_bytes()).hexdigest()
        with self.assertRaisesRegex(release.ReleaseError, "different release"):
            release.run(self.client, **self.kw)
        self.assertEqual(len(self.client.uploads), 1)

    def test_malformed_journal_does_not_retry(self):
        self.state.mkdir()
        p = self.state / f"curseforge-{release.PROJECT}-1.2.3-intent.json"
        p.write_text("null", encoding="utf-8")
        with self.assertRaisesRegex(release.ReleaseError, "Cannot read release state"):
            release.run(self.client, **self.kw)
        self.assertFalse(self.client.uploads)

    def test_atomic_reservation_only_one_winner(self):
        p = self.state / "intent.json"
        with ThreadPoolExecutor(max_workers=6) as pool:
            results = list(pool.map(lambda n: release.write_once(p, {"worker": n}), range(12)))
        self.assertEqual(sum(results), 1)
        self.assertEqual(release.read_state(p)["worker"], results.index(True))

    def test_receipt_write_failure_does_not_repost(self):
        write = release.write_once
        def fail_receipt(path, record):
            if "fileId" in record:
                raise OSError("disk full")
            return write(path, record)
        with patch.object(release, "write_once", side_effect=fail_receipt), self.assertRaisesRegex(release.ReleaseError, "file 97531"):
            release.run(self.client, **self.kw)
        with self.assertRaisesRegex(release.ReleaseError, "--curseforge-file-id"):
            release.run(self.client, **self.kw)
        self.assertEqual(len(self.client.uploads), 1)


class ProviderTests(unittest.TestCase):
    def test_multipart_contains_exact_bytes_and_metadata(self):
        blob = b"\x00\r\nzip\xac\x00"
        client = release.CurseForge("upload-key")
        with patch.object(release, "http_json", return_value={"id": 344}) as send:
            self.assertEqual(client.upload(blob, "1.2.3", "A café", 42), 344)
        request = send.call_args.args[0]
        self.assertEqual(request.full_url, f"{release.AUTHOR}/projects/{release.PROJECT}/upload-file")
        self.assertEqual(request.get_header("X-api-token"), "upload-key")
        message = BytesParser(policy=policy.default).parsebytes(
            ("Content-Type: " + request.get_header("Content-type") + "\r\n\r\n").encode() + request.data)
        parts = {p.get_param("name", header="content-disposition"): p for p in message.iter_parts()}
        self.assertEqual(parts["file"].get_payload(decode=True), blob)
        self.assertEqual(parts["file"].get_filename(), "TartarusDeck-1.2.3.zip")
        metadata = json.loads(parts["metadata"].get_payload(decode=True))
        self.assertEqual(metadata["gameVersions"], [42])
        self.assertEqual(metadata["changelog"], "A café")

    def test_filters_forever_flavor_and_interface(self):
        types = [{"id": 7, "slug": "wow-forever"}, {"id": 1, "slug": "wow-retail"}]
        versions = [{"id": 1, "name": "1.60.1", "apiVersion": "16001", "gameVersionTypeID": 1},
                    {"id": 2, "name": "1.60.1", "apiVersion": "16001", "gameVersionTypeID": 7}]
        with patch.object(release, "http_json", side_effect=[types, versions]):
            self.assertEqual(release.CurseForge("token").game_version("16001"), (2, "1.60.1"))
        with patch.object(release, "http_json", side_effect=[types, versions * 2]), self.assertRaises(release.ReleaseError):
            release.CurseForge("token").game_version("16001")

    def test_reconcile_requires_project_and_downloaded_bytes(self):
        data = b"release"
        file = {"modId": release.PROJECT, "gameId": 1, "fileLength": len(data), "id": 9985475,
                "fileName": "TartarusDeck.zip", "hashes": [{"algo": 1, "value": hashlib.sha1(data).hexdigest()}]}
        for alteration, payload, message in [({"modId": 22, "projectId": release.PROJECT}, data, "this project"), ({"id": 4}, data, "this project"),
                ({"hashes": [{"algo": 1, "value": "BAD"}]}, data, "SHA-1"), ({}, b"garbage", "bytes"),
                ({"fileLength": 0}, data, "length"), ({}, data, None)]:
            with self.subTest(alteration=alteration, message=message):
                opener = Mock()
                opener.open.return_value = io.BytesIO(payload)
                with patch.object(release, "http_json", return_value={"data": file | alteration}) as metadata, \
                        patch.object(release, "build_opener", return_value=opener):
                    client = release.CurseForge("author-secret", "studio-secret")
                    if message:
                        with self.assertRaisesRegex(release.ReleaseError, message):
                            client.verify_file(9985475, data)
                    else:
                        client.verify_file(9985475, data)
                        self.assertEqual(opener.open.call_args.args[0],
                                         "https://mediafilez.forgecdn.net/files/9985/475/TartarusDeck.zip")
                    req = metadata.call_args.args[0]
                    self.assertTrue(req.full_url.startswith("https://api.curseforge.com/"))
                    self.assertEqual(req.get_header("X-api-key"), "studio-secret")
                    self.assertNotIn("author-secret", repr(req.header_items()))

    def test_anonymous_storefront_reconciles_project_and_file(self):
        blob = b"zip fixture"
        file = {"id": 9987818, "projectId": release.PROJECT, "status": 4, "fileLength": len(blob),
                "fileName": "TartarusDeck-1.48.2.zip", "displayName": "Tartarus Deck 1.48.2",
                "gameVersions": ["1.60.1"], "releaseType": 1, "isCompatibleWithClient": True}
        client = release.CurseForge("author-secret")
        for change in ({}, {"projectId": 123, "modId": release.PROJECT}, {"id": 123}):
            with self.subTest(change=change), \
                    patch.object(release, "http_json", return_value={"data": file | change}) as metadata, \
                    patch.object(release, "build_opener") as opener:
                if change:
                    with self.assertRaisesRegex(release.ReleaseError, "this project"):
                        client.verify_file(9987818, blob)
                    opener.assert_not_called()
                else:
                    opener.return_value.open.return_value = io.BytesIO(blob)
                    client.verify_file(9987818, blob)
                    opener.return_value.open.assert_called_once_with(
                        "https://mediafilez.forgecdn.net/files/9987/818/TartarusDeck-1.48.2.zip", timeout=45)
                req = metadata.call_args.args[0]
                self.assertEqual(req.full_url, f"https://www.curseforge.com/api/v1/mods/{release.PROJECT}/files/9987818")
                self.assertEqual(dict(req.header_items()), {"Accept": "application/json"})

    def test_storefront_missing_pending_file_fails_closed(self):
        with patch.object(release, "http_json", return_value={"data": None}) as send:
            with self.assertRaisesRegex(release.ReleaseError, "allow time for moderation"):
                release.CurseForge("author-secret").verify_file(13, b"zip")
        self.assertNotIn("author-secret", repr(send.call_args.args[0].header_items()))


if __name__ == "__main__":
    unittest.main()
