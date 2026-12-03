"""Build the Tartarus Deck addon ZIP, including its profile-link markers."""
import argparse
import os
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo


ROOT = Path(__file__).resolve().parents[1]
ADDON = ROOT / "TartarusDeck"
MARKERS = ("TartarusDeckLinkA", "TartarusDeckLinkB", "TartarusDeckLinkPulse")


def build(destination: Path) -> None:
    manifest = (ADDON / "TartarusDeck.toc").read_text(encoding="utf-8-sig").splitlines()
    modules = [line.strip() for line in manifest if line.strip() and not line.startswith("#")]
    files = {p.relative_to(ADDON).as_posix(): p for p in ADDON.rglob("*") if p.is_file()}
    required = {"TartarusDeck.toc", "Bindings.xml", "MinimapIcon.tga", "FantasyCorner.tga", "RoundButtonMask.tga", "RoundButtonRing.tga",
                "CompassFaces.tga", "CompassPointers.tga", "CompassArrowheads.tga", "PanelOrnaments.tga", "PanelMotifs.tga", "PanelMotifsColour.tga", *modules}
    unloaded = {name for name in files if name.lower().endswith(".lua")} - set(modules)
    if unloaded:
        raise ValueError(f"Lua files absent from the addon manifest: {sorted(unloaded)}")
    missing = required.difference(files)
    if missing:
        raise ValueError(f"Missing runtime files: {sorted(missing)}")
    for name, path in files.items():
        if path.suffix.lower() not in {".toc", ".lua", ".xml", ".tga", ".blp"}:
            raise ValueError(f"Unexpected runtime file: {name}")
        if path.suffix.lower() == ".xml":
            ET.parse(path)
    package = {f"{ADDON.name}/{name}": path for name, path in files.items()}
    interface = next(line for line in manifest if line.startswith("## Interface:"))
    marker_tags = {interface, "## DefaultState: disabled", "## LoadOnDemand: 1", f"## Group: {ADDON.name}"}
    for marker in MARKERS:
        folder = ROOT / marker
        toc = folder / f"{marker}.toc"
        if not toc.is_file() or set(folder.iterdir()) != {toc}:
            raise ValueError(f"The {marker} folder must contain only its TOC.")
        lines = toc.read_text(encoding="utf-8-sig").splitlines()
        if not marker_tags.issubset(lines) or any(line.strip() and not line.startswith("#") for line in lines):
            raise ValueError(f"Invalid profile-link marker manifest: {toc.name}")
        package[f"{marker}/{toc.name}"] = toc
    destination = destination.resolve()
    addon_dirs = {ROOT / name for name in (ADDON.name, *MARKERS)}
    if destination.suffix.lower() != ".zip" or addon_dirs.intersection(destination.parents):
        raise ValueError("Choose a .zip destination outside the addon directories.")
    destination.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=destination.parent, suffix=".zip", delete=False) as f:
        temp = Path(f.name)
    try:
        with ZipFile(temp, "w") as archive:
            for name, path in sorted(package.items()):
                info = ZipInfo(name, (1980, 1, 1, 0, 0, 0))
                info.create_system = 3
                info.external_attr = 0o100644 << 16
                archive.writestr(info, path.read_bytes(), compress_type=ZIP_DEFLATED, compresslevel=9)
        with ZipFile(temp) as archive:
            for name, path in package.items():
                if archive.read(name) != path.read_bytes():
                    raise ValueError(f"Package verification failed: {name}")
        os.replace(temp, destination)
    finally:
        temp.unlink(missing_ok=True)
    print(f"{destination} ({len(files)} runtime files and {len(MARKERS)} profile-link manifests)")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=ROOT / "TartarusDeck.zip")
    build(parser.parse_args().output)
