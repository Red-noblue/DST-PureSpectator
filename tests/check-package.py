"""Check a development archive against the exact server files in this checkout."""
from pathlib import Path
from stat import S_ISLNK
from sys import argv
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1] / "server"
PREFIX = "PureSpectatorServer/"
FILES = {"camera.lua", "modinfo.lua", "modmain.lua", "panel.lua", "policy.lua"}


def check(path):
    remaining = {PREFIX + name for name in FILES}
    with ZipFile(path) as archive:
        seen = set()
        for entry in archive.infolist():
            name = entry.filename
            if name in seen or S_ISLNK(entry.external_attr >> 16):
                raise ValueError(f"duplicate or symlink: {name}")
            seen.add(name)
            if name == PREFIX and not entry.file_size:
                continue
            if name not in remaining:
                raise ValueError(f"unexpected archive entry: {name}")
            remaining.remove(name)
            source = (ROOT / name[len(PREFIX):]).read_bytes()
            if entry.file_size != len(source) or archive.read(entry) != source:
                raise ValueError(f"content differs from checkout: {name}")
    if remaining:
        raise ValueError(f"missing files: {sorted(remaining)}")


if __name__ == "__main__":
    if len(argv) != 2:
        raise SystemExit("Usage: python3 tests/check-package.py path/to/archive.zip")
    check(argv[1])
    print("PASS archive contains only the five matching server files")
