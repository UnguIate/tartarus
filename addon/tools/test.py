"""Build or read a release ZIP, then test the add-on files inside it."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory
from zipfile import ZipFile

from package import ROOT, build


def run(archive: Path | None, lua: str | None) -> None:
    with TemporaryDirectory(prefix="tartarus-deck-") as scratch:
        directory = Path(scratch)
        if archive is None:
            archive = directory / "TartarusDeck.zip"
            build(archive)
        with ZipFile(archive) as package:
            bad = package.testzip()
            if bad:
                raise ValueError(f"Corrupt ZIP member: {bad}")
            for info in package.infolist():
                path = Path(info.filename.replace("\\", "/"))
                if path.is_absolute() or ".." in path.parts or ":" in info.filename:
                    raise ValueError(f"Invalid ZIP member: {info.filename}")
            package.extractall(directory)
        shutil.copytree(ROOT / "tests", directory / "tests")
        previous = Path.cwd()
        try:
            os.chdir(directory)
            suites = sorted(Path("tests").glob("*.lua"))
            if not suites:
                raise RuntimeError("No Lua test suites found")
            if lua:
                subprocess.run([lua, "-e", 'assert(_VERSION == "Lua 5.1", "Lua 5.1 required")'], check=True)
            else:
                from lupa.lua51 import LuaRuntime
            for suite in suites:
                if lua:
                    subprocess.run([lua, suite.as_posix()], check=True)
                else:
                    vm = LuaRuntime()
                    vm.execute("assert(loadfile(...))()", suite.as_posix())
            print(f"{len(suites)} Lua 5.1 suites passed", flush=True)
            for audit in sorted(Path("tests").glob("*_art.py")):
                subprocess.run([sys.executable, str(audit)], check=True)
        finally:
            os.chdir(previous)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", type=Path, help="Test the supplied release ZIP instead of building one")
    parser.add_argument("--lua", help="Use a Lua 5.1 executable instead of the Python lupa package")
    options = parser.parse_args()
    run(options.archive.resolve() if options.archive else None, options.lua)

