"""Build an unsigned Win64 source release candidate from exact committed inputs.

Python 3.12 stdlib only. Never export the developer checkout or install GUT into
the staged project. The runtime allowlist is applied before Godot imports.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import stat
import struct
import subprocess
import sys
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "bootstrap"))
from dependencies import LOCK, archive_for, discover_engine, install_engine, sha256

PIN = json.loads(Path(__file__).with_name("windows_templates.json").read_text(encoding="utf-8"))
PRESET = "Windows Desktop"
LAB = "game/presentation/characters/production_lab/"
CHARACTER_RUNTIME = "game/presentation/characters/runtime/"
LIVE_JSON = {
    CHARACTER_RUNTIME + "data/emberguard_fists.json",
    CHARACTER_RUNTIME + "data/library.json",
    CHARACTER_RUNTIME + "data/lock_overrides.json",
}
LOCKED_CHARACTER_RUNTIME = LIVE_JSON | {
    CHARACTER_RUNTIME + "motion/motion.gd",
    CHARACTER_RUNTIME + "rig/stickman.gd",
    CHARACTER_RUNTIME + "motion/motion_library.gd",
    CHARACTER_RUNTIME + "rig/original_rig.gd",
    CHARACTER_RUNTIME + "rig/equipment_rig.gd",
    CHARACTER_RUNTIME + "motion/locked_motion.gd",
}
# Runtime roots retain all authored asset formats and ordinary game resources,
# including dynamically loaded gear, portraits and legacy dependencies.
RESOURCE_EXT = {
    ".gd", ".uid", ".tscn", ".tres", ".res", ".gdshader", ".gdshaderinc",
    ".png", ".jpg", ".jpeg", ".svg", ".webp", ".wav", ".ogg", ".mp3",
    ".ttf", ".otf", ".import", ".json", ".tga", ".glb", ".csv",
}
# Only importer-backed asset types may gain an untracked generated sidecar.
# Raw JSON, scripts, scenes, documents and arbitrary files are not covered.
IMPORTER_ASSET_EXT = {
    ".png", ".jpg", ".jpeg", ".svg", ".webp", ".wav", ".ogg", ".mp3",
    ".ttf", ".otf", ".tga", ".glb", ".csv",
}
DEV_PREFIXES = ("game/presentation/debug/", "game/presentation/environment/preview/")
DEV_STEMS = {
    "game/presentation/arena/debug_arena",
    "game/presentation/arena/stickman_rig_preview",
    "game/presentation/fx/fx_preview",
}
APP_ICONS = {"assets/branding/kane.png", "assets/branding/kane.ico"}
REQUIRED = {"project.godot", "export_presets.cfg",
            "game/presentation/mvp/mvp_main.tscn"} | LOCKED_CHARACTER_RUNTIME | APP_ICONS
GODOT_ERROR = re.compile(r"(?m)^\s*(?:ERROR:|SCRIPT ERROR:|Parse Error:)")


def git(*args: str) -> str:
    return subprocess.check_output(["git", "-C", str(ROOT), *args], text=True).strip()


def source_name(name: str) -> str:
    """Map Godot export remap and compiled script names back to source names."""
    if name.endswith(".remap"):
        name = name[:-6]
    if name.endswith(".gdc"):
        name = name[:-4] + ".gd"
    return name


def runtime_path(name: str) -> bool:
    if name in APP_ICONS or name in {"project.godot", "export_presets.cfg"}:
        return True
    if not name.startswith(("game/", "assets/")):
        return False
    if name.startswith(LAB):
        return False
    if name.startswith(DEV_PREFIXES):
        return False
    if any(name == stem + ext for stem in DEV_STEMS
           for ext in (".gd", ".gd.uid", ".tscn", ".tscn.uid")):
        return False
    return PurePosixPath(name).suffix.lower() in RESOURCE_EXT


def safe_path(name: str) -> bool:
    p = PurePosixPath(name)
    return bool(name) and not p.is_absolute() and ".." not in p.parts and "\\" not in name and ":" not in name


def stage_source(archive: Path, stage: Path) -> dict[str, str]:
    selected: dict[str, str] = {}
    with zipfile.ZipFile(archive) as z:
        seen: set[str] = set()
        for entry in z.infolist():
            if entry.is_dir():
                continue
            name = entry.filename
            if not safe_path(name) or name in seen or stat.S_ISLNK(entry.external_attr >> 16):
                raise ValueError(f"Unexpected archive member: {name}")
            seen.add(name)
            if not runtime_path(name):
                continue
            data = z.read(entry)
            if data.startswith(b"version https://git-lfs.github.com/spec/v1"):
                raise ValueError(f"Unmaterialized LFS resource: {name}")
            target = stage / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(data)
            selected[name] = hashlib.sha256(data).hexdigest()
        missing = REQUIRED - selected.keys()
        if missing:
            raise ValueError(f"Missing runtime inputs: {sorted(missing)}")
        # Fail on an explicitly referenced existing source that the allowlist
        # removed. Dynamic loads are covered by the retained runtime roots and
        # the package/target-device QA, not by this lexical guard.
        references = re.compile(r'res://([a-zA-Z0-9_./-]+\.[a-zA-Z0-9_]+)')
        for name in selected:
            if PurePosixPath(name).suffix not in {".gd", ".tscn", ".tres", ".godot"}:
                continue
            for ref in references.findall((stage / name).read_text(encoding="utf-8")):
                if ref.startswith(LAB) or (ref in seen and ref not in selected):
                    raise ValueError(f"Excluded referenced input: {name} -> {ref}")
    return dict(sorted(selected.items()))


def run_logged(argv: list[str], log: Path, cwd: Path, timeout: int = 600,
               env: dict[str, str] | None = None) -> None:
    with log.open("w", encoding="utf-8") as out:
        out.write("COMMAND " + json.dumps(argv) + "\n")
        out.flush()
        result = subprocess.run(argv, cwd=cwd, stdout=out, stderr=subprocess.STDOUT,
                                timeout=timeout, env=env, check=False)
        out.write(f"\nEXIT {result.returncode}\n")
    if result.returncode or GODOT_ERROR.search(log.read_text(encoding="utf-8", errors="replace")):
        raise ValueError(f"Godot command failed or reported an error: {log}")


def export_template(supplied: str | None, dest: Path) -> tuple[Path, str]:
    if PIN["version"] != LOCK["godot"]["version"]:
        raise ValueError("Export template pin does not match the engine lock")
    archive = archive_for(PIN, LOCK["godot"]["release_url"] + PIN["archive"], supplied)
    with zipfile.ZipFile(archive) as z:
        matches = [e for e in z.infolist() if e.filename == PIN["member"] and not e.is_dir()]
        if len(matches) != 1:
            raise ValueError("Pinned archive does not contain exactly one Win64 release template")
        with z.open(matches[0]) as src, dest.open("wb") as out:
            shutil.copyfileobj(src, out)
    verify_pe(dest)
    return dest, sha256(archive)


def verify_pe(path: Path) -> None:
    """Check a real x86-64 Windows PE header, not just an .exe suffix."""
    with path.open("rb") as stream:
        if stream.read(2) != b"MZ":
            raise ValueError(f"Missing DOS header: {path}")
        stream.seek(0x3C)
        offset, = struct.unpack("<I", stream.read(4))
        stream.seek(offset)
        if stream.read(4) != b"PE\0\0" or stream.read(2) != b"\x64\x86":
            raise ValueError(f"Not a Win64 x86-64 PE: {path}")


def audit_zip(path: Path, selected: dict[str, str]) -> dict:
    with zipfile.ZipFile(path) as z:
        names: dict[str, zipfile.ZipInfo] = {}
        for entry in z.infolist():
            if entry.is_dir():
                continue
            name = entry.filename.removeprefix("res://")
            if not safe_path(name) or name in names:
                raise ValueError(f"Unexpected package audit entry: {entry.filename}")
            names[name] = entry
            if name in {"project.binary", "project.godot"} or name.startswith(".godot/"):
                continue
            if name.endswith(".import"):
                # Godot generates source-relative import metadata in the fresh
                # staging project even when that sidecar was not committed.
                # Require the exact selected source, not just a suffix/root match.
                source = name[:-len(".import")]
                if (PurePosixPath(source).suffix.lower() not in IMPORTER_ASSET_EXT
                        or source not in selected or not runtime_path(source)):
                    raise ValueError(f"Unapproved exported resource: {name}")
            elif source_name(name) not in selected:
                raise ValueError(f"Unapproved exported resource: {name}")
        for name in LIVE_JSON:
            if name not in names or hashlib.sha256(z.read(names[name])).hexdigest() != selected[name]:
                raise ValueError(f"Missing or changed live motion JSON: {name}")
        if not ({"project.binary", "project.godot"} & names.keys()):
            raise ValueError("No exported project configuration")
        return {"file_count": len(names), "live_motion_sha256": {p: selected[p] for p in sorted(LIVE_JSON)}}


def zip_payload(payload: Path, archive: Path) -> dict[str, str]:
    members: dict[str, str] = {}
    with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for path in sorted(payload.iterdir()):
            if not path.is_file():
                raise ValueError(f"Unexpected output directory: {path}")
            if path.name not in {"VOID-REBIRTH.exe", "VOID-REBIRTH.pck", "PLAY.txt"} and path.suffix.lower() != ".dll":
                raise ValueError(f"Unexpected distributable output: {path.name}")
            info = zipfile.ZipInfo(path.name, date_time=(1980, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o100644 << 16
            z.writestr(info, path.read_bytes(), compresslevel=9)
            members[path.name] = sha256(path)
    return members


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", help="Explicit Standard Godot console binary; must match the version pin")
    parser.add_argument("--templates-archive", help="Existing official TPZ; its SHA-256 must match")
    parser.add_argument("--check-only", action="store_true", help="Offline source allowlist check; no Godot or templates")
    args = parser.parse_args()
    try:
        if git("status", "--porcelain", "--untracked-files=no"):
            raise ValueError("Commit or revert tracked changes before packaging")
        commit = git("rev-parse", "HEAD")
        out = ROOT / "artifacts" / "release" / commit
        if not args.check_only and out.exists():
            raise ValueError(f"Output exists: {out}; preserve or move it before another build")
        # Fresh source from the exact commit, not the local editor/import cache.
        with tempfile.TemporaryDirectory(prefix="void-release-") as temp:
            work = Path(temp)
            src_archive, stage = work / "source.zip", work / "project"
            stage.mkdir()
            subprocess.run(["git", "-C", str(ROOT), "archive", "--format=zip",
                            "-o", str(src_archive), commit, "--", "project.godot",
                            "export_presets.cfg", "game", "assets"], check=True)
            selected = stage_source(src_archive, stage)
            if args.check_only:
                print(json.dumps({"source_sha": commit, "source_files": len(selected),
                                  "source_allowlist": "PASS", "runtime": "NOT_RUN",
                                  "live_motion_sha256": {p: selected[p] for p in sorted(LIVE_JSON)}}, indent=2))
                return 0
            out.mkdir(parents=True)
            receipt = {"source_sha": commit, "status": "INCOMPLETE", "source_files": selected,
                       "windows_runtime": "NOT_RUN", "target_fps_audio": "NOT_RUN",
                       "owner_art_and_merge": "PENDING"}
            receipt_path = out / "receipt.json"
            def save_receipt() -> None:
                receipt_path.write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
            save_receipt()
            engine = discover_engine(args.godot) if args.godot else str(install_engine())
            version = subprocess.check_output([engine, "--version"], text=True, timeout=10).strip()
            if version != LOCK["godot"]["version_output"]:
                raise ValueError(f"Wrong Godot version: {version}")
            template, template_archive_sha = export_template(args.templates_archive, work / "windows_release_x86_64.exe")
            receipt.update({"godot_version": version, "godot_binary_sha256": sha256(Path(engine)),
                            "template_archive_sha256": template_archive_sha,
                            "template_member_sha256": sha256(template), "preset_sha256": selected["export_presets.cfg"]})
            # Only the scratch preset gets the absolute custom template path.
            preset = stage / "export_presets.cfg"
            text = preset.read_text(encoding="utf-8")
            marker = 'custom_template/release=""'
            if text.count(marker) != 1:
                raise ValueError("Expected one blank custom release-template setting")
            preset.write_text(text.replace(marker, "custom_template/release=" + json.dumps(template.as_posix())),
                              encoding="utf-8")
            # Use unique editor data on Linux; never launch the Windows EXE here.
            env = os.environ.copy()
            for key in ("XDG_DATA_HOME", "XDG_CACHE_HOME", "XDG_CONFIG_HOME"):
                env[key] = str(work / key.lower())
            common = [engine, "--headless", "--path", str(stage)]
            run_logged(common + ["--editor", "--import"], out / "import.log", stage, env=env)
            payload = work / "payload"
            payload.mkdir()
            exe = payload / "VOID-REBIRTH.exe"
            run_logged(common + ["--export-release", PRESET, str(exe)], out / "export.log", stage, env=env)
            verify_pe(exe)
            pck = payload / "VOID-REBIRTH.pck"
            with pck.open("rb") as stream:
                if stream.read(4) != b"GDPC":
                    raise ValueError("Missing separate Godot resource pack header")
            audit = out / "resource-audit.zip"
            run_logged(common + ["--export-pack", PRESET, str(audit)], out / "audit.log", stage, env=env)
            receipt["same_preset_resource_zip"] = audit_zip(audit, selected)
            receipt["resource_audit_sha256"] = sha256(audit)
            (payload / "PLAY.txt").write_text(
                "VOID REBIRTH - unsigned Windows x64 release candidate\n"
                f"Source: {commit}\n"
                "Extract all files together and open VOID-REBIRTH.exe. Keep the .pck beside it.\n"
                "Use a separate Windows test account or back up existing saves before testing.\n"
                "Source/package/target-device QA are separate; this is not a signed V1 release.\n",
                encoding="utf-8")
            package = out / "VOID-REBIRTH-win64.zip"
            receipt["payload_sha256"] = zip_payload(payload, package)
            receipt["package_sha256"] = sha256(package)
            receipt["status"] = "EXPORT_AND_SAME_PRESET_AUDIT_PASS_WINDOWS_RUNTIME_NOT_RUN"
            save_receipt()
            print(json.dumps({"package": str(package), "sha256": receipt["package_sha256"],
                              "receipt": str(receipt_path), "windows_runtime": "NOT_RUN"}, indent=2))
            return 0
    except (OSError, ValueError, subprocess.SubprocessError, zipfile.BadZipFile, struct.error) as error:
        print(f"Release build failed: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
