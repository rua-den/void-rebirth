#!/usr/bin/env python3
"""Pack and byte-verify one asset folder; not a structural or visual validator."""
import argparse
import hashlib
import os
from pathlib import Path
import tempfile
import zipfile


COMMON = ("README.md", "PROVENANCE.md", "prompt.md", "VALIDATION_REPORT.md")


def sha(data):
    return hashlib.sha256(data).hexdigest()


def pack(folder, destination, required):
    folder = Path(folder).resolve(strict=True)
    destination = Path(destination).resolve()
    if not folder.is_dir() or destination.suffix.lower() != ".zip":
        raise ValueError("expected asset folder and .zip destination")
    if destination.is_relative_to(folder) or destination.exists():
        raise ValueError("destination must be new and outside asset folder")
    for item in folder.rglob("*"):
        if item.is_symlink() or not (item.is_file() or item.is_dir()):
            raise ValueError(f"unsupported entry: {item}")
    for name in (*COMMON, *required):
        p = (folder / name).resolve()
        if not p.is_relative_to(folder) or not p.is_file() or not p.stat().st_size:
            raise ValueError(f"missing/empty required file: {name}")
    files = sorted(p for p in folder.rglob("*") if p.is_file() and p != folder / "SHA256SUMS.txt")
    hashes = {p.relative_to(folder).as_posix(): sha(p.read_bytes()) for p in files}
    sums = folder / "SHA256SUMS.txt"
    sums.write_text("".join(f"{h}  {n}\n" for n, h in sorted(hashes.items())), encoding="utf-8")
    hashes[sums.name] = sha(sums.read_bytes())
    destination.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(prefix=".asset-", suffix=".zip", dir=destination.parent)
    os.close(fd)
    try:
        with zipfile.ZipFile(tmp, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
            for name in sorted(hashes):
                z.write(folder / name, f"{folder.name}/{name}")
        with zipfile.ZipFile(tmp) as z:
            expected = {f"{folder.name}/{n}": h for n, h in hashes.items()}
            if len(z.namelist()) != len(expected) or set(z.namelist()) != set(expected) or z.testzip() is not None:
                raise ValueError("archive member/CRC verification failed")
            for name, digest in expected.items():
                if sha(z.read(name)) != digest:
                    raise ValueError(f"archive hash mismatch: {name}")
        if destination.exists():
            raise ValueError("destination appeared during packing")
        os.link(tmp, destination)
    finally:
        Path(tmp).unlink(missing_ok=True)
    print(f"PASS: {len(hashes)} files; {destination}; SHA-256 {sha(destination.read_bytes())}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder")
    parser.add_argument("output")
    parser.add_argument("--require", action="append", default=[])
    args = parser.parse_args()
    try:
        pack(args.folder, args.output, args.require)
    except (OSError, ValueError, zipfile.BadZipFile) as exc:
        parser.exit(1, f"FAIL: {exc}\n")
