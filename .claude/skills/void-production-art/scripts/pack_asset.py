#!/usr/bin/env python3
"""Validate registered RGBA cells and pack a candidate asset (requires Pillow)."""
import argparse
import hashlib
import json
import math
import re
import shutil
from pathlib import Path
from PIL import Image, ImageDraw

MOUNTS = set("main_hand off_hand shoulder_r shoulder_l head_slot back_slot vfx_body vfx_feet chest waist helmet_center forearm_r forearm_l leg_r leg_l boot_r boot_l".split())
LAYERS = set("far_gear body_underlay body near_gear weapon_front vfx_back vfx_front".split())
ROLES = {"equipment": "gear", "vfx": "vfx", "icon": "icon"}
MAX = 2048


def need(ok, msg):
    if not ok:
        raise ValueError(msg)


def key(s):
    return isinstance(s, str) and re.fullmatch(r"[a-z][a-z0-9_]*", s) is not None


def nums(v, n):
    return isinstance(v, list) and len(v) == n and all(type(x) in (int, float) and math.isfinite(x) for x in v)


def digest(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()


def dump(p, value):
    p.write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")


def pack(spec_path, out):
    spec = json.loads(spec_path.read_text(encoding="utf-8"))
    need(isinstance(spec, dict), "registration must be an object")
    need(spec.get("schema_version") == 1 and key(spec.get("asset_id")), "invalid asset identity/schema")
    kind = spec.get("kind")
    need(kind in ROLES, "invalid asset kind")
    need(spec.get("registration_status") in ("candidate", "approved"), "registration status required")
    for k in ("registration_basis", "provenance"):
        need(isinstance(spec.get(k), str) and spec[k].strip(), k + " required")
    need(not out.exists(), "output directory must not exist")
    root = spec_path.resolve().parent
    parts = spec.get("parts")
    need(isinstance(parts, list) and 0 < len(parts) <= 128, "invalid parts count")
    seen, cells, frames = set(), [], {}
    icon = None
    area = 0
    for p in parts:
        need(isinstance(p, dict), "part must be an object")
        pid, role = p.get("part_id"), p.get("role")
        need(key(pid) and pid not in seen, "invalid/duplicate part ID")
        seen.add(pid)
        need(role in (ROLES[kind], "icon"), pid + ": wrong role")
        need(not Path(p["file"]).is_absolute(), pid + ": expected relative file path")
        file = (root / p["file"]).resolve()
        need(file.is_relative_to(root) and file.is_file(), pid + ": invalid file path")
        size = p.get("size")
        need(isinstance(size, list) and len(size) == 2 and all(type(x) is int and 0 < x <= MAX for x in size), pid + ": invalid size")
        if role != "icon":
            area += size[0] * size[1]
            need(area <= MAX * MAX, "atlas cell area exceeds page budget; split package")
        with file.open("rb") as stream:
            header = stream.read(29)
        need(header[:8] == b"\x89PNG\r\n\x1a\n" and header[12:16] == b"IHDR" and header[24:26] == b"\x08\x06", pid + ": expected 8-bit RGBA PNG")
        with Image.open(file) as src:
            need(src.format == "PNG" and src.mode == "RGBA" and getattr(src, "n_frames", 1) == 1 and list(src.size) == size, pid + ": expected exact RGBA PNG size")
            im = src.copy()
        w, h = size
        alpha = im.getchannel("A")
        bbox = alpha.getbbox()
        pad = 8 if role == "icon" else 4
        need(bbox and bbox[0] >= pad and bbox[1] >= pad and bbox[2] <= w-pad and bbox[3] <= h-pad, pid + ": alpha/padding failure")
        row = dict(p, source_sha256=digest(file))
        if role == "icon":
            need(icon is None and size == [128, 128], "one 128x128 icon allowed")
            icon = (row, im)
            continue
        pivot = p.get("pivot_px")
        need(nums(pivot, 2) and 0 <= pivot[0] < w and 0 <= pivot[1] < h, pid + ": invalid pivot")
        need(p.get("mount_id") in MOUNTS, pid + ": unknown mount")
        need(p.get("layer_role") in LAYERS and p.get("mirror_policy") in ("rig_once", "none"), pid + ": invalid layer/mirror")
        need(nums([p.get("rotation_deg")], 1) and nums(p.get("scale"), 2) and all(x != 0 for x in p["scale"]), pid + ": invalid transform")
        if role == "gear":
            need(type(p.get("grip_required")) is bool, pid + ": declare grip_required")
        if p.get("grip_required", False):
            gx, gy = map(int, pivot)
            need(alpha.crop((max(0,gx-2),max(0,gy-2),min(w,gx+3),min(h,gy+3))).getextrema()[1] >= 64, pid + ": grip has no painted support")
        if role == "vfx":
            cue, index, duration = p.get("cue_key"), p.get("frame_index"), p.get("duration_ms")
            need(key(cue) and type(index) is int and index >= 0 and type(duration) is int and duration > 0, pid + ": invalid frame metadata")
            frames.setdefault(cue, []).append((index, size, pivot, p["mount_id"], p["scale"], p["rotation_deg"], p["layer_role"], p["mirror_policy"]))
        cells.append((row, im))
    for cue, seq in frames.items():
        need(sorted(r[0] for r in seq) == list(range(len(seq))), cue + ": frame indices must be unique and contiguous")
        need(all(r[1:] == seq[0][1:] for r in seq), cue + ": inconsistent frame registration")
    need(cells or (kind == "icon" and icon), "missing primary asset")
    x = y = shelf = 0
    used_w = used_h = 0
    for row, im in cells:
        w, h = im.size
        if x+w > MAX:
            x, y, shelf = 0, y+shelf, 0
        need(y+h <= MAX, "atlas exceeds one 2048x2048 page; split package")
        row["rect"] = [x,y,w,h]
        used_w, used_h = max(used_w,x+w), max(used_h,y+h)
        x, shelf = x+w, max(shelf,h)
    out.mkdir(parents=True)
    shutil.copyfile(spec_path, out/"source_registration.json")
    (out/"sprites").mkdir()
    rows = []
    atlas = Image.new("RGBA", (used_w,used_h)) if cells else None
    for row, im in cells:
        dest = "sprites/" + row["part_id"] + ".png"
        shutil.copyfile(root/row["file"], out/dest)
        row["file"] = dest
        row["atlas_path"] = "atlas.png"
        row["sha256"] = digest(out/dest)
        atlas.paste(im, tuple(row["rect"][:2]))
        rows.append(row)
    if atlas:
        atlas.save(out/"atlas.png")
    if icon:
        row, im = icon
        shutil.copyfile(root/row["file"], out/"icon.png")
        row["file"] = "icon.png"
        row["sha256"] = digest(out/"icon.png")
        rows.append(row)
    canvas = Image.new("RGBA", (max(160,used_w),max(160,used_h)+24), (35,32,42,255))
    if atlas:
        canvas.alpha_composite(atlas,(0,24))
    else:
        canvas.alpha_composite(icon[1],(0,24))
    draw = ImageDraw.Draw(canvas)
    draw.text((4,4),"OFFLINE - NOT GODOT",fill="white")
    for row,_ in cells:
        px,py = row["pivot_px"]
        rx,ry,_,_ = row["rect"]
        a,b = rx+px,24+ry+py
        draw.line((a-5,b,a+5,b),fill="yellow")
        draw.line((a,b-5,a,b+5),fill="yellow")
    canvas.save(out/"preview.png")
    manifest = {k:spec[k] for k in ("schema_version","asset_id","kind","registration_status","registration_basis","provenance")}
    manifest.update({"visual_key":spec["asset_id"],"status":"candidate_interchange","atlas_size":[used_w,used_h] if atlas else None,"atlas_sha256":digest(out/"atlas.png") if atlas else None,"parts":rows})
    dump(out/"manifest.json",manifest)
    by_id = {r["part_id"]: r["file"] for r in rows}
    registration = dict(spec, parts=[dict(p, file=by_id[p["part_id"]]) for p in parts])
    dump(out/"registration.json", registration)
    dump(out/"validation.json",{"structure":"PASS","godot_import":"NOT_RUN","rig_fit":"NOT_RUN","visual_approval":"NOT_RUN","runtime_integration":"NOT_RUN","rights_verified":False,"notes":"Geometry only; original registration and semantic grip require review. No extrusion applied; color space and alpha convention need visual/source review."})
    print("STRUCTURAL PASS; Godot fit and runtime NOT_RUN")


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("registration",type=Path)
    ap.add_argument("output",type=Path)
    args = ap.parse_args()
    try:
        pack(args.registration,args.output)
    except (ValueError, KeyError, TypeError, OSError) as exc:
        ap.exit(1,f"FAIL: {exc}\n")
