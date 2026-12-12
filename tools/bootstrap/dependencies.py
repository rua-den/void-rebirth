"""Pinned bootstrap downloads and verification; no third-party Python packages."""

from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import platform
import shutil
import urllib.request
import zipfile

ROOT = Path(__file__).resolve().parents[2]
LOCK = json.loads((Path(__file__).with_name("toolchain.json")).read_text(encoding="utf-8"))


def sha256(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def archive_for(spec: dict, url: str, supplied: str | None = None) -> Path:
    cache = ROOT / ".tools" / "cache" / spec["archive"]
    cache.parent.mkdir(parents=True, exist_ok=True)
    if supplied:
        source = Path(supplied).resolve()
        if sha256(source) != spec["sha256"]:
            raise ValueError(f"Archive checksum mismatch: {source}")
        if source != cache:
            shutil.copyfile(source, cache)
    if not cache.is_file():
        partial = cache.with_suffix(".download")
        request = urllib.request.Request(url, headers={"User-Agent": "void-rebirth-bootstrap"})
        try:
            with urllib.request.urlopen(request, timeout=60) as response, partial.open("wb") as out:
                shutil.copyfileobj(response, out)
            if sha256(partial) != spec["sha256"]:
                raise ValueError(f"Downloaded archive checksum mismatch: {url}")
            partial.replace(cache)
        finally:
            partial.unlink(missing_ok=True)
    if sha256(cache) != spec["sha256"]:
        raise ValueError(f"Cached archive checksum mismatch: {cache}")
    return cache


def gut_members(archive: zipfile.ZipFile) -> dict[str, zipfile.ZipInfo]:
    selected = {}
    for entry in archive.infolist():
        parts = PurePosixPath(entry.filename).parts
        if len(parts) < 4 or parts[1:3] != ("addons", "gut") or entry.is_dir():
            continue
        relative = PurePosixPath(*parts[3:])
        if relative.is_absolute() or ".." in relative.parts:
            raise ValueError("Unsafe GUT archive path")
        key = relative.as_posix()
        if key in selected:
            raise ValueError(f"Duplicate archive member: {key}")
        selected[key] = entry
    if len(selected) != LOCK["gut"]["file_count"]:
        raise ValueError("Unexpected GUT archive file count")
    return selected


def install_gut(supplied: str | None = None) -> None:
    pin = LOCK["gut"]
    path = archive_for(pin, pin["url"], supplied)
    destination = ROOT / "addons" / "gut"
    with zipfile.ZipFile(path) as archive:
        for relative, entry in gut_members(archive).items():
            target = destination / relative
            data = archive.read(entry)
            if target.exists() and target.read_bytes() != data:
                raise ValueError(f"Refusing to overwrite modified dependency: {target}")
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(data)
    verify_gut()


def verify_gut() -> dict:
    pin = LOCK["gut"]
    cache = ROOT / ".tools" / "cache" / pin["archive"]
    if not cache.is_file() or sha256(cache) != pin["sha256"]:
        raise ValueError("Pinned GUT archive missing or changed; run tools/bootstrap/setup.py")
    with zipfile.ZipFile(cache) as archive:
        members = gut_members(archive)
        for relative, entry in members.items():
            target = ROOT / "addons" / "gut" / relative
            if not target.is_file() or target.read_bytes() != archive.read(entry):
                raise ValueError(f"Pinned GUT file missing or modified: {relative}")
    return {"version": pin["version"], "commit": pin["commit"], "sha256": pin["sha256"],
            "verified_files": len(members)}


def engine_spec() -> dict:
    if platform.machine().lower() not in {"x86_64", "amd64"}:
        raise ValueError("Bootstrap supports x86_64 Linux/Windows only")
    if platform.system() not in LOCK["godot"]["platforms"]:
        raise ValueError("Bootstrap supports Linux/Windows only")
    return LOCK["godot"]["platforms"][platform.system()]


def installed_engine() -> Path:
    return ROOT / ".tools" / "godot" / engine_spec()["executable"]


def install_engine(supplied: str | None = None) -> Path:
    spec = engine_spec()
    path = archive_for(spec, LOCK["godot"]["release_url"] + spec["archive"], supplied)
    destination = ROOT / ".tools" / "godot"
    destination.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(path) as archive:
        for entry in archive.infolist():
            name = PurePosixPath(entry.filename)
            if entry.is_dir() or len(name.parts) != 1:
                raise ValueError("Unexpected engine archive layout")
            target = destination / name.name
            data = archive.read(entry)
            if target.exists() and target.read_bytes() != data:
                raise ValueError(f"Refusing to overwrite modified engine: {target}")
            target.write_bytes(data)
            if platform.system() == "Linux":
                target.chmod(0o755)
    result = installed_engine()
    if not result.is_file():
        raise ValueError(f"Engine archive does not contain {spec['executable']}")
    return result


def discover_engine(explicit: str | None) -> str:
    selected = explicit if explicit is not None else os.environ.get("GODOT_BIN")
    if selected is not None:
        found = shutil.which(selected)
        if not found:
            raise FileNotFoundError(f"Explicit Godot executable unavailable: {selected}")
        return str(Path(found).resolve())
    local = installed_engine()
    if local.is_file():
        return str(local)
    for name in ("godot", "godot4"):
        found = shutil.which(name)
        if found:
            return str(Path(found).resolve())
    raise FileNotFoundError("Godot unavailable; use --godot, GODOT_BIN, or setup.py --engine")
