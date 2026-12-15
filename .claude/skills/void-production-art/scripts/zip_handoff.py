#!/usr/bin/env python3
"""Optional explicit asset archive, never the default delivery or a Git asset."""
import argparse
import os
import tempfile
import zipfile
from pathlib import Path
from pack_asset import digest, need
from validate_handoff import validate


def archive(folder, destination):
    files = validate(folder)
    folder, destination = Path(folder).resolve(), Path(destination).resolve()
    need(destination.suffix.lower() == ".zip" and not destination.is_relative_to(folder) and not destination.exists(), "new ZIP outside asset folder required")
    destination.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(prefix=".asset-", suffix=".zip", dir=destination.parent)
    os.close(fd)
    try:
        expected = {f"{folder.name}/{n}": (folder / n).read_bytes() for n in files}
        with zipfile.ZipFile(tmp, "w", zipfile.ZIP_DEFLATED) as z:
            for n, data in expected.items():
                z.writestr(n, data)
        with zipfile.ZipFile(tmp) as z:
            need(len(z.namelist()) == len(expected) and set(z.namelist()) == set(expected) and z.testzip() is None and all(z.read(n) == data for n, data in expected.items()), "archive verification failed")
        os.link(tmp, destination)
    finally:
        Path(tmp).unlink(missing_ok=True)
    print(f"PASS: {len(files)} files; SHA-256 {digest(destination)}")


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("folder", type=Path)
    ap.add_argument("output", type=Path)
    a = ap.parse_args()
    try:
        archive(a.folder, a.output)
    except (ValueError, KeyError, TypeError, AttributeError, OSError, zipfile.BadZipFile) as exc:
        ap.exit(1, f"FAIL: {exc}\n")
