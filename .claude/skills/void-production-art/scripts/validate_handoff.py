#!/usr/bin/env python3
"""Validate a normalized candidate file set; not visual/engine approval."""
import argparse
import json
import re
import tempfile
from pathlib import Path, PurePosixPath
from PIL import Image
from pack_asset import pack, digest, key, need

COMMON = set("manifest.json registration.json preview.png validation.json handoff.json README.md PROVENANCE.md prompt.md VALIDATION_REPORT.md".split())
OPTIONAL = {"source_registration.json", "style_review.md", "style_preview.png", "SHA256SUMS.txt"}
STATES = {"PASS", "FAIL", "BLOCKED", "NOT_RUN"}


def read(p):
    return json.loads(p.read_text(encoding="utf-8"))


def hexid(s, length):
    return isinstance(s, str) and re.fullmatch(r"[0-9a-f]{%d}" % length, s) is not None


def pixels(p):
    with Image.open(p) as im:
        need(im.format == "PNG" and getattr(im, "n_frames", 1) == 1, f"invalid PNG: {p.name}")
        im = im.convert("RGBA")
        return im.size, im.tobytes()


def validate(folder, publish=False, lock=None, reference_root=None, base_sha=None):
    folder = Path(folder)
    need(not folder.is_symlink() and folder.is_dir(), "expected real asset folder")
    folder = folder.resolve()
    for p in folder.rglob("*"):
        need(not p.is_symlink() and (p.is_file() or p.is_dir()), f"unsupported entry: {p.name}")
    paths = {p.relative_to(folder).as_posix() for p in folder.rglob("*") if p.is_file()}
    need(COMMON <= paths, f"missing files: {sorted(COMMON - paths)}")
    reg, manifest, meta, gates = (read(folder / n) for n in ("registration.json", "manifest.json", "handoff.json", "validation.json"))
    kind = reg.get("kind")
    need(kind in {"equipment", "icon", "vfx"}, "unsupported handoff schema")
    need(meta.get("schema_version") == 1 and key(meta.get("asset_id")) and meta["asset_id"] == reg.get("asset_id") and meta.get("kind") == kind, "handoff identity mismatch")
    need(isinstance(meta.get("revision"), str) and re.fullmatch(r"r[0-9]{2,6}", meta["revision"]), "invalid revision")
    for field in ("class_id", "family_id", "slot_id", "quality_id"):
        need(field in meta and (meta[field] is None or key(meta[field])), f"invalid {field}")
    tier = meta.get("tier")
    need("tier" in meta and (tier is None or type(tier) is int and tier > 0), "invalid tier")
    need(isinstance(meta.get("material_label"), str) and meta["material_label"].strip(), "material label required")
    need(meta.get("rights_status") in {"original_candidate", "authorized", "unresolved"}, "rights status required")
    need("base_sha" in meta and (meta["base_sha"] is None or hexid(meta["base_sha"], 40)), "invalid base SHA")
    if kind == "equipment":
        need(tier is not None and meta["slot_id"] is not None, "equipment tier and slot required")
        if meta["slot_id"] == "weapon":
            need(meta["family_id"] and meta["class_id"], "weapon family/class required")
        else:
            need(meta["family_id"] is None, "non-weapon cannot declare weapon family")
    if publish:
        need(reference_root is not None and hexid(base_sha, 40) and meta["base_sha"] == base_sha, "publish needs matching pinned base and reference root")
        reference_root = Path(reference_root).resolve(strict=True)
        lock = reference_root / "docs/v1.0.1/contracts/LOCK_V1.json"
        need(lock.is_file() and lock.resolve().is_relative_to(reference_root), "missing pinned lock")
        need(meta["rights_status"] in {"original_candidate", "authorized"}, "unresolved provenance")
    if lock is not None:
        vocab = read(Path(lock))
        c, f, s, q = (meta[x] for x in ("class_id", "family_id", "slot_id", "quality_id"))
        for value, allowed in ((c, vocab["class_ids"]), (s, vocab["equipment_slots"]), (q, vocab["quality_affix_counts"])):
            need(value is None or value in allowed, "unknown class/slot/quality in lock")
        if f is not None:
            families = vocab["trial_weapon_families"] if c == "base" else vocab["weapon_families"].get(c, [])
            need(s == "weapon" and f in families, "family/class mismatch")
        if c == "base" and tier is not None:
            need(tier == vocab["base_tier"], "Base tier mismatch")
    need(gates.get("structure") == "PASS", "structural gate not PASS")
    for name in ("godot_import", "rig_fit", "visual_approval", "runtime_integration"):
        need(gates.get(name) in STATES, f"missing/invalid gate: {name}")
        need(gates[name] not in {"FAIL", "BLOCKED"}, f"failed gate: {name}")
    style = meta.get("style", {})
    need(style.get("status") in {"PASS", "NOT_RUN"}, "style failure or missing review")
    if publish:
        need(style["status"] == "PASS", "publication requires style PASS")
    if style["status"] == "PASS":
        refs = style.get("references", [])
        need(hexid(meta["base_sha"], 40) and isinstance(refs, list) and {r.get("kind") for r in refs} >= {"gameplay", "rig_or_gear"}, "style needs pinned gameplay and rig/gear refs")
        need(len({r.get("path") for r in refs}) == len(refs), "duplicate style reference path")
        for r in refs:
            path = r.get("path", "")
            need(isinstance(path, str) and path.startswith(("assets/", "docs/visual/", "game/presentation/", "tools/visual/")) and ".." not in PurePosixPath(path).parts and "\\" not in path and hexid(r.get("sha256"), 64), "invalid style reference")
            if publish:
                image_path = (reference_root / path).resolve()
                need(image_path.is_relative_to(reference_root) and image_path.is_file() and digest(image_path) == r["sha256"], "missing or mismatched reference bytes")
                with Image.open(image_path) as im:
                    need(im.format in {"PNG", "JPEG", "WEBP"}, "style reference must be a real image")
                    im.verify()
        need(isinstance(style.get("notes"), str) and style["notes"].strip(), "style observations required")
        need({"style_review.md", "style_preview.png"} <= paths, "style evidence missing")
        pixels(folder / "style_preview.png")
    expected = set(COMMON)
    for part in reg["parts"]:
        pid = part.get("part_id")
        need(key(pid), "invalid part ID")
        name = "icon.png" if part.get("role") == "icon" else f"sprites/{pid}.png"
        need(part.get("file") == name, "noncanonical sprite path")
        expected.add(name)
    if kind != "icon":
        expected.add("atlas.png")
    if kind in {"equipment", "icon"}:
        need("icon.png" in expected, "inventory icon required")
    need(expected <= paths and paths <= expected | OPTIONAL, f"missing/unexpected files: {sorted(expected-paths)}, {sorted(paths-expected-OPTIONAL)}")
    for name in paths:
        need((folder / name).stat().st_size > 0, f"empty file: {name}")
    pixels(folder / "preview.png")
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp) / "repack"
        pack(folder / "registration.json", out)
        fresh = read(out / "manifest.json")
        if kind != "icon":
            need(pixels(folder / "atlas.png") == pixels(out / "atlas.png"), "atlas pixel mismatch")
            fresh["atlas_sha256"] = digest(folder / "atlas.png")
        need(manifest == fresh, "manifest differs from validated registration or file hashes")
    sums = folder / "SHA256SUMS.txt"
    hashes = "".join(f"{digest(folder/n)}  {n}\n" for n in sorted(paths - {sums.name}))
    if sums.exists():
        need(sums.read_text(encoding="utf-8") == hashes, "checksum mismatch; create a fresh revision")
    else:
        sums.write_text(hashes, encoding="utf-8")
    return sorted(paths | {sums.name})


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("folder", type=Path)
    ap.add_argument("--publish", action="store_true")
    ap.add_argument("--lock", type=Path, help="Optional vocabulary check for local candidates")
    ap.add_argument("--reference-root", type=Path, help="Pinned checkout or exact reference files mirrored by repository path")
    ap.add_argument("--base-sha")
    a = ap.parse_args()
    try:
        files = validate(a.folder, a.publish, a.lock, a.reference_root, a.base_sha)
        print(json.dumps({"file_set": "PASS", "files": files, "note": "Declared style/fit are not independently verified by this tool."}))
    except (ValueError, KeyError, TypeError, AttributeError, OSError) as exc:
        ap.exit(1, f"FAIL: {exc}\n")
