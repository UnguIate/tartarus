"""Upload the GitHub-verified add-on ZIP once, or identify an interrupted submission."""
import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import re
import secrets
import sys
import tempfile
from urllib.error import HTTPError
from urllib.parse import urlsplit
from urllib.request import build_opener, HTTPRedirectHandler, Request
import zipfile


ROOT = Path(__file__).resolve().parents[1]
PROJECT = 1848425
DASHBOARD = f"https://authors.curseforge.com/#/projects/{PROJECT}/files"
STORE = "https://www.curseforge.com/wow/addons/tartarus-deck"
AUTHOR = "https://wow.curseforge.com/api"
TOC = "TartarusDeck/TartarusDeck.toc"
LIMIT = 4 * 1024 * 1024


class ReleaseError(Exception):
    pass


class NoRedirect(HTTPRedirectHandler):
    # Redirects may replay a POST or forward a custom credential header.
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def env_token():
    for name in ("CURSEFORGE_API_TOKEN", "CurseForgeAPI"):
        if value := os.environ.get(name, "").strip():
            return value
    path = ROOT / ".env"
    if path.is_file():
        for line in path.read_text(encoding="utf-8-sig").splitlines():
            key, sep, value = line.partition("=")
            if sep and key.strip() == "CurseForgeAPI":
                return value.strip().strip("\"'")
    return ""


def http_json(request):
    # Never echo response bodies or headers in a failure diagnostic.
    opener = build_opener(NoRedirect)
    with opener.open(request, timeout=45) as response:
        raw = response.read(LIMIT + 1)
    if len(raw) > LIMIT:
        raise ReleaseError("Unexpectedly large CurseForge response.")
    return json.loads(raw)


def multipart(blob, metadata, version):
    boundary = "tartarus-" + secrets.token_hex(24)
    divider = ("--" + boundary).encode()
    parts = (divider, b'Content-Disposition: form-data; name="metadata"',
             b"Content-Type: application/json; charset=utf-8", b"",
             json.dumps(metadata, ensure_ascii=False).encode(), divider,
             f'Content-Disposition: form-data; name="file"; filename="TartarusDeck-{version}.zip"'.encode("ascii"),
             b"Content-Type: application/zip", b"", blob, divider + b"--", b"")
    return b"\r\n".join(parts), "multipart/form-data; boundary=" + boundary


class CurseForge:
    def __init__(self, token, read_key=None):
        self.token = token
        self.read_key = read_key

    def author_request(self, path, data=None, content_type=None):
        if not self.token:
            raise ReleaseError("Set CURSEFORGE_API_TOKEN or the repository .env key CurseForgeAPI.")
        headers = {"X-Api-Token": self.token, "Accept": "application/json"}
        if content_type:
            headers["Content-Type"] = content_type
        return Request(AUTHOR + path, data=data, headers=headers)

    def game_version(self, interface):
        # The author API exposes game versions. Project authorization is exercised
        # by the fixed project-scoped upload, and file ownership during reconciliation.
        types = http_json(self.author_request("/game/version-types"))
        versions = http_json(self.author_request("/game/versions"))
        forever = {t["id"] for t in types if t.get("slug") == "wow-forever"}
        matches = [v for v in versions if v.get("gameVersionTypeID") in forever
                   and str(v.get("apiVersion")) == interface]
        if len(matches) != 1 or type(matches[0].get("id")) is not int:
            raise ReleaseError(f"Expected one WoW Forever game version for interface {interface}.")
        return matches[0]["id"], matches[0]["name"]

    def upload(self, blob, version, notes, game_id):
        metadata = {"changelog": notes, "changelogType": "markdown", "displayName": f"Tartarus Deck {version}",
                    "gameVersions": [game_id], "releaseType": "release"}
        data, content_type = multipart(blob, metadata, version)
        result = http_json(self.author_request(f"/projects/{PROJECT}/upload-file", data, content_type))
        file_id = result.get("id") if isinstance(result, dict) else None
        if type(file_id) is not int or file_id <= 0:
            raise ReleaseError("CurseForge did not return a valid file ID.")
        return file_id

    def verify_file(self, file_id, blob):
        # The storefront may hide pending moderation. The documented Core API
        # requires a separate key; never send the author's upload token to it.
        if self.read_key:
            request = Request(f"https://api.curseforge.com/v1/mods/{PROJECT}/files/{file_id}",
                              headers={"x-api-key": self.read_key})
            project_field = "modId"
        else:
            request = Request(f"https://www.curseforge.com/api/v1/mods/{PROJECT}/files/{file_id}",
                              headers={"Accept": "application/json"})
            project_field = "projectId"
        result = http_json(request)
        info = result.get("data") if isinstance(result, dict) else None
        if not isinstance(info, dict) or info.get("id") != file_id or info.get(project_field) != PROJECT:
            raise ReleaseError("CurseForge could not verify the file on this project. Check the file ID, "
                               "allow time for moderation, or supply CURSEFORGE_READ_API_KEY for the Core API.")
        if info.get("gameId", 1) != 1 or info.get("fileLength") != len(blob):
            raise ReleaseError("The CurseForge file has a different game or byte length.")
        hashes = {h.get("value", "").lower() for h in info.get("hashes", []) if h.get("algo") == 1}
        if hashes and hashes != {hashlib.sha1(blob).hexdigest()}:
            raise ReleaseError("The official CurseForge SHA-1 differs from the verified archive.")
        # Compare the actual distributed bytes with the SHA-256-verified asset.
        # A CDN URL by itself would not establish which project owns the file.
        url = info.get("downloadUrl") or ""
        parsed = urlsplit(url)
        if (parsed.scheme != "https" or parsed.netloc not in {"mediafilez.forgecdn.net", "edge.forgecdn.net",
                "media.forgecdn.net"} or not parsed.path.startswith(f"/files/{file_id // 1000}/{file_id % 1000}/")):
            filename = info.get("fileName") or ""
            if not re.fullmatch(r"TartarusDeck(?:-\d+\.\d+\.\d+)?\.zip", filename):
                raise ReleaseError("No official download URL for the verified CurseForge file.")
            url = f"https://mediafilez.forgecdn.net/files/{file_id // 1000}/{file_id % 1000}/{filename}"
        # edge normally redirects downloads to the mediafilez CDN.
        if url.startswith("https://edge.forgecdn.net/"):
            url = "https://mediafilez.forgecdn.net/" + url.removeprefix("https://edge.forgecdn.net/")
        with build_opener(NoRedirect).open(url, timeout=45) as remote:
            if remote.read(len(blob) + 1) != blob:
                raise ReleaseError("The distributed CurseForge bytes differ from the verified GitHub archive.")


def manifest(text):
    fields = dict(re.findall(r"^## (Interface|Version|Title):[ \t]*([^\r\n]+)", text, re.MULTILINE))
    if not fields.get("Version") or fields.get("Title", "").strip() != "Tartarus Deck" or not re.fullmatch(r"\d+", fields.get("Interface", "").strip()):
        raise ReleaseError("Expected the Tartarus Deck manifest with a numeric game interface.")
    return fields["Interface"].strip(), fields["Version"].strip()


def read_state(path):
    try:
        state = json.loads(path.read_text(encoding="utf-8"))
        if not isinstance(state, dict):
            raise ValueError("Expected a release record")
        return state
    except FileNotFoundError:
        return None
    except (ValueError, OSError) as exc:
        raise ReleaseError(f"Cannot read release state {path}. Preserve it and inspect it before proceeding.") from exc


def write_once(path, record):
    # fsync + a same-directory hard link publishes a complete, immutable record.
    # A concurrent publisher can never overwrite it or acquire the same intent.
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(mode="w", encoding="utf-8", dir=path.parent, delete=False) as tmp:
        temp = Path(tmp.name)
        try:
            json.dump(record, tmp, sort_keys=True)
            tmp.flush()
            os.fsync(tmp.fileno())
        except BaseException:
            tmp.close()
            temp.unlink(missing_ok=True)
            raise
    try:
        try:
            os.link(temp, path)
        except FileExistsError:
            return False
        if os.name != "nt":
            fd = os.open(path.parent, os.O_RDONLY)
            try:
                os.fsync(fd)
            finally:
                os.close(fd)
        return True
    finally:
        temp.unlink(missing_ok=True)


def run(client, *, archive=None, version=None, sha256=None, notes=None, state_dir=None,
        file_id=None, check_only=False):
    if check_only and all(arg is None for arg in (archive, version, sha256, notes, state_dir)):
        interface, _ = manifest((ROOT / "addon" / TOC).read_text(encoding="utf-8-sig"))
        game_id, name = client.game_version(interface)
        return {"projectId": PROJECT, "gameVersionId": game_id, "gameVersion": name}
    if not all((archive, version, sha256, notes, state_dir)):
        raise ReleaseError("Supply --archive, --version, --sha256, --notes and --state-dir together.")
    if not re.fullmatch(r"\d+\.\d+\.\d+", version) or not re.fullmatch(r"[0-9a-fA-F]{64}", sha256):
        raise ReleaseError("Expected a numeric release version and GitHub SHA-256.")
    if file_id is not None and (type(file_id) is not int or file_id <= 0):
        raise ReleaseError("Expected a positive CurseForge file ID.")
    blob = archive.read_bytes()
    digest = hashlib.sha256(blob).hexdigest()
    if digest != sha256.lower():
        raise ReleaseError("The archive SHA-256 differs from GitHub.")
    with zipfile.ZipFile(io.BytesIO(blob)) as z:
        if z.namelist().count(TOC) != 1:
            raise ReleaseError("Expected one Tartarus Deck manifest in the ZIP.")
        interface, packaged = manifest(z.read(TOC).decode("utf-8-sig"))
    if packaged != version:
        raise ReleaseError(f"The add-on manifest version {packaged} differs from requested {version}.")
    entry = {"projectId": PROJECT, "version": version, "sha256": digest}
    prefix = Path(state_dir) / f"curseforge-{PROJECT}-{version}"
    intent, receipt = Path(str(prefix) + "-intent.json"), Path(str(prefix) + "-receipt.json")
    recorded = read_state(receipt)
    reserved = read_state(intent)
    for record in (reserved, recorded):
        if record is not None and any(record.get(k) != v for k, v in entry.items()):
            raise ReleaseError("A different release already uses this version or its journal is invalid.")
    if recorded is not None:
        if type(recorded.get("fileId")) is not int or recorded["fileId"] <= 0:
            raise ReleaseError("The recorded CurseForge file ID is invalid.")
        if file_id is not None and file_id != recorded["fileId"]:
            raise ReleaseError("Another CurseForge file ID is already recorded for this version.")
        return recorded
    recover = (f"Check {DASHBOARD} for Tartarus Deck {version}. Re-run the release command with --curseforge-file-id ID for the existing "
               "file. Keep the state directory. If no file is visible, confirm its status with CurseForge "
               "support before manually uploading this exact ZIP and recording its ID.")
    if reserved is not None and file_id is None and not check_only:
        raise ReleaseError("An upload may already exist. " + recover)
    changelog = notes.read_text(encoding="utf-8-sig").strip()
    if not changelog:
        raise ReleaseError("CurseForge release notes are empty.")
    if file_id is not None:
        client.verify_file(file_id, blob)
        if not write_once(intent, entry):
            owner = read_state(intent) or {}
            if any(owner.get(k) != v for k, v in entry.items()):
                raise ReleaseError("Another release already reserved this version.")
    else:
        game_id, name = client.game_version(interface)
        if check_only:
            return {**entry, "gameVersionId": game_id, "gameVersion": name, "pending": reserved is not None}
        attempt = {**entry, "attempt": secrets.token_hex(16)}
        if not write_once(intent, attempt):
            raise ReleaseError("Another process already reserved this upload. " + recover)
        try:
            file_id = client.upload(blob, version, changelog, game_id)
        except HTTPError as exc:
            with exc:
                if exc.code in {400, 401, 403, 413, 415, 422} and read_state(intent) == attempt:
                    intent.unlink()
                    raise ReleaseError(f"CurseForge rejected the upload (HTTP {exc.code}). "
                                       "Correct the request or credentials and rerun the release command.") from exc
                raise ReleaseError(f"CurseForge upload unconfirmed (HTTP {exc.code}). " + recover) from exc
        except Exception as exc:
            raise ReleaseError(f"CurseForge upload unconfirmed ({type(exc).__name__}). " + recover) from exc
    result = {**entry, "fileId": file_id, "url": f"{STORE}/files/{file_id}"}
    try:
        if not write_once(receipt, result) and read_state(receipt) != result:
            raise ReleaseError("Concurrent release recorded a different file. Inspect the journal.")
    except OSError as exc:
        raise ReleaseError(f"CurseForge file {file_id} is known but its receipt could not be saved. "
                           f"Fix the journal storage, then rerun with --curseforge-file-id {file_id}.") from exc
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", type=Path)
    parser.add_argument("--version")
    parser.add_argument("--sha256", help="SHA-256 read from the published GitHub release asset")
    parser.add_argument("--notes", type=Path)
    parser.add_argument("--state-dir", type=Path, help="Persistent local directory on a hard-link-capable volume")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--file-id", type=int, help="Verify and record an existing official file")
    mode.add_argument("--check-only", action="store_true", help="Validate without uploads or journal changes")
    args = parser.parse_args()
    try:
        result = run(CurseForge(env_token(), os.getenv("CURSEFORGE_READ_API_KEY")), **vars(args))
        print(json.dumps(result), flush=True)
    except (ReleaseError, OSError, ValueError, KeyError, zipfile.BadZipFile) as exc:
        print(f"CurseForge: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
