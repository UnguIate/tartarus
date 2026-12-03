"""Publish a version from committed main. Repeat the same command to resume."""
import argparse
from contextlib import contextmanager
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
from tempfile import TemporaryDirectory
import time
from uuid import uuid4


ROOT = Path(__file__).resolve().parents[1]
REPO = "UnguIate/tartarus"
ADDON = "TartarusDeck.zip"
COMPANION = "TartarusDeckCompanion-Windows-x64.zip"
SETUP = "TartarusDeckCompanion-Setup-Windows-x64.exe"
SUMS = "SHA256SUMS.txt"
VERSION = r"(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)"
MANIFESTS = {
    "addon/TartarusDeck/TartarusDeck.toc": rb"(?m)^(## Version: )([0-9.]+)(\r?$)",
    "companion/Windows/TartarusDeckCompanion.csproj": rb"(<Version>)([0-9.]+)(</Version>)",
}


class ReleaseError(Exception):
    pass


def command(*args, env=None, check=True, data=None):
    result = subprocess.run(args, cwd=ROOT, input=data, capture_output=True, text=True,
                            encoding="utf-8", errors="replace", env=env)
    if check and result.returncode:
        raise ReleaseError(result.stderr.strip() or result.stdout.strip() or f"{args[0]} failed")
    return result


def git(*args):
    return command("git", *args).stdout.strip()


def github_environment():
    env = {**os.environ, "GH_REPO": REPO, "GH_HOST": "github.com", "GH_PROMPT_DISABLED": "1"}
    def can_publish():
        return command("gh", "api", f"repos/{REPO}", "--jq", ".permissions.push", env=env,
                       check=False).stdout.strip() == "true"
    if not can_publish():
        # The repository and the globally active GH CLI account can have different owners.
        account = REPO.split("/")[0]
        auth = command("git", "credential", "fill", check=False,
                       env={**env, "GCM_INTERACTIVE": "never", "GIT_TERMINAL_PROMPT": "0"},
                       data=f"protocol=https\nhost=github.com\nusername={account}\n\n")
        fields = dict(line.split("=", 1) for line in auth.stdout.splitlines() if "=" in line)
        if not fields.get("password"):
            raise ReleaseError(f"Sign in to GitHub CLI with write access to {REPO}.")
        env["GH_TOKEN"] = fields["password"]
        if not can_publish():
            raise ReleaseError(f"The GitHub account needs write access to {REPO}.")
    return env


@contextmanager
def release_lock(directory):
    # OS releases the lock after interruption; keep the inode for other waiters.
    directory.mkdir(parents=True, exist_ok=True)
    with (directory / "release.lock").open("a+b") as lock:
        lock.seek(0)
        try:
            if os.name == "nt":
                import msvcrt
                msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
            else:
                import fcntl
                fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except OSError as error:
            raise ReleaseError("Another release is running in this checkout.") from error
        yield


def version_tuple(version):
    return tuple(map(int, version.split(".")))


def bump(contents, pattern, version):
    matches = list(re.finditer(pattern, contents))
    if len(matches) != 1:
        raise ReleaseError("Expected a single version number in each manifest.")
    match = matches[0]
    return contents[:match.start(2)] + version.encode() + contents[match.end(2):], match[2].decode()


def prepare_source(version):
    tag = "v" + version
    for flag in ([], ["--push"]):
        urls = git("remote", "get-url", *flag, "--all", "origin").splitlines()
        if urls not in ([f"https://github.com/{REPO}.git"], [f"https://github.com/{REPO}"],
                        [f"git@github.com:{REPO}.git"]):
            raise ReleaseError(f"Expected origin to point only to github.com/{REPO}.")
    git("fetch", "--tags", "origin", "main")
    if git("branch", "--show-current") != "main":
        raise ReleaseError("Run the release from main.")
    existing = bool(git("tag", "--list", tag))
    if existing:
        sha = git("rev-parse", tag + "^{commit}")
        if command("git", "merge-base", "--is-ancestor", sha, "HEAD", check=False).returncode:
            raise ReleaseError(f"{tag} points outside main.")
        for name, pattern in MANIFESTS.items():
            if bump(git("show", f"{sha}:{name}").encode(), pattern, version)[1] != version:
                raise ReleaseError(f"{name} does not match {tag}.")
        if not git("ls-remote", "--refs", "origin", f"refs/tags/{tag}"):
            if sha != git("rev-parse", "HEAD"):
                raise ReleaseError("The local release tag is no longer at HEAD and has not been pushed.")
            git("push", "--atomic", "origin", "main", f"refs/tags/{tag}")
        return sha
    if command("git", "merge-base", "--is-ancestor", "origin/main", "HEAD", check=False).returncode:
        raise ReleaseError("Bring main up to date with origin/main before releasing.")
    previous_versions = [version_tuple(t[1:]) for t in git("tag", "--list", "v*").splitlines()
                         if re.fullmatch("v" + VERSION, t)]
    if previous_versions and version_tuple(version) <= max(previous_versions):
        raise ReleaseError("Choose a version newer than the latest release tag.")
    changes = {}
    olds = set()
    for name, pattern in MANIFESTS.items():
        original = subprocess.check_output(["git", "show", "HEAD:" + name], cwd=ROOT)
        updated, old = bump(original, pattern, version)
        if (ROOT / name).read_bytes().replace(b"\r\n", b"\n") not in (original, updated):
            raise ReleaseError(f"Commit your edits to {name} before releasing.")
        changes[name] = updated
        olds.add(old)
    if len(olds) != 1 or version_tuple(next(iter(olds))) > version_tuple(version):
        raise ReleaseError("The two source versions must agree and must not be newer than the release.")
    status = git("status", "--porcelain", "--untracked-files=normal", "--", ".",
                 *[f":(exclude){name}" for name in MANIFESTS])
    if status or git("diff", "--cached", "--name-only"):
        raise ReleaseError("Commit the changes you want to ship first. The release command pushes them for you.")
    for name, updated in changes.items():
        (ROOT / name).write_bytes(updated)
    if git("diff", "--name-only", "--", *MANIFESTS):
        git("commit", "--only", "-m", f"Release Tartarus Deck {version}", "--", *MANIFESTS)
    sha = git("rev-parse", "HEAD")
    git("tag", "-a", tag, "-m", f"Tartarus Deck {version}", sha)
    git("push", "--atomic", "origin", "main", f"refs/tags/{tag}")
    return sha


def digest(path):
    with path.open("rb") as source:
        return hashlib.file_digest(source, "sha256").hexdigest()


def asset_hashes(release):
    return {a["name"]: a.get("digest") for a in release["assets"] if a["state"] == "uploaded"}


class Publisher:
    def __init__(self, version, sha, directory, env):
        self.version, self.tag, self.sha = version, "v" + version, sha
        self.directory, self.env = directory, env
        self.directory.mkdir(parents=True, exist_ok=True)
        # Receipts from the portable-only releases must remain resumable.
        self.companion_assets = (COMPANION, SETUP) if version_tuple(version) > (1, 48, 2) else (COMPANION,)
        self.downloads = (ADDON, *self.companion_assets)

    def gh(self, *args):
        return command("gh", *args, env=self.env).stdout.strip()

    def view(self):
        result = command("gh", "release", "view", self.tag, "--json", "isDraft,body,assets,url",
                         env=self.env, check=False)
        if result.returncode and result.stderr.strip().lower() == "release not found":
            return None
        if result.returncode:
            raise ReleaseError(result.stderr.strip())
        return json.loads(result.stdout)

    def latest_tag(self):
        result = command("gh", "api", f"repos/{REPO}/releases/latest", "--jq", ".tag_name",
                         env=self.env, check=False)
        if result.returncode and "HTTP 404" in result.stderr:
            return ""
        if result.returncode:
            raise ReleaseError(result.stderr.strip())
        return result.stdout.strip()

    def checked_run(self):
        # The tag push schedules this workflow. Always pin artifact downloads to its exact run.
        deadline = time.monotonic() + 120
        while True:
            runs = json.loads(self.gh("run", "list", "--workflow", "check.yml", "--commit", self.sha,
                                      "--branch", self.tag, "--event", "push", "--limit", "1",
                                      "--json", "databaseId,headSha,headBranch,status,conclusion"))
            if runs and runs[0]["headSha"] == self.sha and runs[0]["headBranch"] == self.tag:
                break
            if time.monotonic() >= deadline:
                raise ReleaseError("GitHub has not scheduled the tag checks yet. Repeat the same command.")
            time.sleep(4)
        run = str(runs[0]["databaseId"])
        print(f"Checking https://github.com/{REPO}/actions/runs/{run}", flush=True)
        if runs[0]["status"] == "completed" and runs[0]["conclusion"] in ("failure", "timed_out", "cancelled"):
            self.gh("run", "rerun", run, "--failed")
        subprocess.run(["gh", "run", "watch", run, "--exit-status", "--compact", "--interval", "8"],
                       cwd=ROOT, env=self.env, check=True)
        return run

    def notes(self):
        prev = command("git", "describe", "--tags", "--abbrev=0", "--match", "v[0-9]*",
                       self.sha + "^", check=False)
        commits = prev.stdout.strip() + ".." + self.sha if prev.returncode == 0 else self.sha
        subjects = git("log", "--no-merges", "--format=%s", commits).splitlines()
        return "\n".join("- " + s for s in subjects if s != f"Release Tartarus Deck {self.version}") or f"Tartarus Deck {self.version}"

    def tested_build(self):
        proof = self.directory / "tested.json"
        saved = json.loads(proof.read_text(encoding="utf8")) if proof.exists() else None
        if saved:
            if saved["commit"] != self.sha or set(saved["hashes"]) != {*self.downloads, SUMS}:
                raise ReleaseError("The saved test receipt belongs to a different release.")
            if all((self.directory / n).is_file() and digest(self.directory / n) == sha
                   for n, sha in saved["hashes"].items()):
                return saved["hashes"]
        run = saved["run"] if saved else self.checked_run()
        for artifact, names in (("addon", (ADDON,)), ("companion", self.companion_assets)):
            with TemporaryDirectory(dir=self.directory) as temp:
                self.gh("run", "download", run, "--name", artifact, "--dir", temp)
                for name in names:
                    if not (Path(temp) / name).is_file():
                        raise ReleaseError(f"The tested workflow artifact is missing {name}.")
                    (Path(temp) / name).replace(self.directory / name)
        hashes = {name: digest(self.directory / name) for name in self.downloads}
        (self.directory / SUMS).write_text("".join(f"{sha}  {name}\n" for name, sha in hashes.items()),
                                           encoding="utf8", newline="\n")
        hashes[SUMS] = digest(self.directory / SUMS)
        record = {"commit": self.sha, "run": run, "hashes": hashes}
        if saved and record != saved:
            raise ReleaseError("Downloaded artifacts differ from the successful test run's receipt.")
        pending = proof.with_suffix(".tmp")
        pending.write_text(json.dumps(record) + "\n", encoding="utf8")
        pending.replace(proof)
        return hashes

    def publish_github(self, release, publisher_id):
        hashes = self.tested_build()
        if release is None:
            notes = self.directory / "github-notes.md"
            notes.write_text(self.notes() + f"\n\n<!-- tartarus-publisher:{publisher_id} -->\n", encoding="utf8")
            self.gh("release", "create", self.tag, "--draft", "--verify-tag", "--title",
                    f"Tartarus Deck {self.version}", "--notes-file", str(notes))
            release = self.view()
        existing = asset_hashes(release)
        for name, sha in hashes.items():
            if name in existing and existing[name] != "sha256:" + sha:
                raise ReleaseError(f"Existing release asset {name} differs from the tested artifact.")
            if name not in existing:
                self.gh("release", "upload", self.tag, str(self.directory / name))
        expected = {n: "sha256:" + h for n, h in hashes.items()}
        if asset_hashes(self.view()) != expected:
            raise ReleaseError("GitHub's release digests differ from the tested files.")
        latest = self.latest_tag()
        newer = re.fullmatch("v" + VERSION, latest) and version_tuple(latest[1:]) > version_tuple(self.version)
        self.gh("release", "edit", self.tag, "--draft=false", "--latest=false" if newer else "--latest")
        release = self.view()
        if not release or release["isDraft"] or asset_hashes(release) != expected:
            raise ReleaseError("GitHub has not confirmed publication of all tested files.")
        return release

    def submit(self, file_id):
        owner_file = self.directory / "publisher-id"
        if not owner_file.exists():
            owner_file.write_text(str(uuid4()), encoding="ascii")
        publisher_id = owner_file.read_text(encoding="ascii").strip()
        release = self.view()
        ownership = f"<!-- tartarus-publisher:{publisher_id} -->"
        if release and release["isDraft"] and ownership not in release["body"]:
            raise ReleaseError("A different publisher owns this draft. Resume from the checkout that created it.")
        if release is None or release["isDraft"]:
            release = self.publish_github(release, publisher_id)
        hashes = asset_hashes(release)
        if not all(re.fullmatch(r"sha256:[0-9a-f]{64}", hashes.get(n) or "") for n in (*self.downloads, SUMS)):
            raise ReleaseError("GitHub release is missing the verified downloads or checksums.")
        if ownership in release["body"]:
            proof = self.directory / "tested.json"
            if not proof.is_file():
                raise ReleaseError("The original test receipt is missing. Restore the release state directory.")
            tested = json.loads(proof.read_text(encoding="utf8"))
            if tested["commit"] != self.sha or {n: "sha256:" + h for n, h in tested["hashes"].items()} != hashes:
                raise ReleaseError("The published release differs from the tested files. Inspect it before continuing.")
        print(f"GitHub release: {release['url']}", flush=True)
        recorded = re.search(r"<!-- tartarus-curseforge:(\d+):([0-9a-f]{64}) -->", release["body"])
        sha = hashes[ADDON][7:]
        if recorded:
            if recorded[2] != sha or (file_id and str(file_id) != recorded[1]):
                raise ReleaseError("The CurseForge receipt conflicts with this release.")
            return int(recorded[1])
        if ownership not in release["body"] and not file_id:
            raise ReleaseError("This release originated elsewhere. Resume on its publishing computer or "
                               "supply the existing official file ID with --curseforge-file-id.")
        addon = self.directory / ADDON
        self.gh("release", "download", self.tag, "--pattern", ADDON, "--dir", str(self.directory), "--clobber")
        if digest(addon) != sha:
            raise ReleaseError("Downloaded add-on failed GitHub SHA-256 verification.")
        notes = self.directory / "curseforge-notes.md"
        notes.write_text(release["body"].partition("<!-- tartarus-publisher:")[0].strip(), encoding="utf8")
        args = ["--archive", str(addon), "--version", self.version, "--sha256", sha, "--notes", str(notes),
                "--state-dir", str(self.directory)]
        if file_id:
            args.extend(["--file-id", str(file_id)])
        result = json.loads(command(sys.executable, "tools/curseforge_release.py", *args).stdout)
        file_id = result["fileId"]
        if type(file_id) is not int or file_id <= 0 or result["projectId"] != 1848425:
            raise ReleaseError("Invalid CurseForge submission receipt.")
        receipt = f"<!-- tartarus-curseforge:{file_id}:{sha} -->"
        # Re-read the description so unrelated edits since the upload are preserved.
        body = self.view()["body"]
        final = self.directory / "published-notes.md"
        final.write_text(body.rstrip() + "\n\n" + receipt + "\n", encoding="utf8")
        self.gh("release", "edit", self.tag, "--notes-file", str(final))
        if receipt not in self.view()["body"]:
            raise ReleaseError("The upload succeeded. Repeat this command to finish recording its receipt.")
        return file_id


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("version", help="Three-part release number, for example 1.48.3")
    parser.add_argument("--curseforge-file-id", type=int, help="Reconcile an existing upload after a lost response")
    args = parser.parse_args()
    if not re.fullmatch(VERSION, args.version) or any(n > 65534 for n in version_tuple(args.version)):
        parser.error("Use three version components from 0 to 65534 with no leading zeros.")
    if args.curseforge_file_id is not None and args.curseforge_file_id < 1:
        parser.error("The CurseForge file ID must be a positive integer.")
    directory = Path(git("rev-parse", "--path-format=absolute", "--git-common-dir")) / "tartarus-releases"
    with release_lock(directory):
        env = github_environment()
        command(sys.executable, "tools/curseforge_release.py", "--check-only")
        sha = prepare_source(args.version)
        publisher = Publisher(args.version, sha, directory / args.version, env)
        file_id = publisher.submit(args.curseforge_file_id)
        print(f"CurseForge submission: https://authors.curseforge.com/#/projects/1848425/files/{file_id}")


if __name__ == "__main__":
    try:
        main()
    except (ReleaseError, OSError, subprocess.CalledProcessError, ValueError) as exc:
        sys.exit(f"Release stopped: {exc}")
