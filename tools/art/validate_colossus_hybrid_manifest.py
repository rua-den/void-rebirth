#!/usr/bin/env python3
"""A03 P01: validate an offline *synthetic binding*, never register/publish art.

Usage: python tools/art/validate_colossus_hybrid_manifest.py MANIFEST --synthetic-fixture
See the adjacent unittest's fixture() for a complete text-only example. File paths are
relative to that manifest's directory; the rig always comes from this checkout. The
optional 2048 exception needs the same external test receipt digest on the CLI and in
the manifest. This tests evidence binding, NOT the authenticity of an owner's approval.

Strictly structural: checks declared metadata, exact pinned Godot bindings, geometry,
and byte digests. No generated pixels, PNG decode, real approval, visual/engine QA or
performance claim. Production mode is deliberately unavailable pending A1/A2 approval.
"""
import argparse
import hashlib
import json
import math
import re
import sys
from collections import Counter
from functools import lru_cache
from pathlib import Path

BASE = "64b6c861745ee860b4890f9016b7bb99973ae9d2"
SCENE = Path(__file__).resolve().parents[2] / "game/presentation/enemies/scenes/colossus.tscn"
SCENE_DIGEST = "db098725320ce801247e64b1935474504e1e4331c411fbb4acf77f7e03b277d2"
PAINTABLE = {
    "BackThigh", "BackCalf", "BackFoot", "FrontThigh", "FrontCalf", "FrontFoot",
    "Hips", "Torso", "ChestBlock", "Head", "Brow", "Jaw", "ShoulderRock", "ShoulderShard",
    "Beam0", "Beam1", "Beam2", "Beam3", "BackArm", "BackFore", "BackFist",
    "NearArm", "NearFore", "NearFist",
}
LOCKS = {
    "profile":"quarry_colossus", "visual":"quarry_colossus_hybrid_p01", "mode":"synthetic_fixture",
    "format":"RGBA8_sRGB_straight", "coordinates":"forward_x_down_y_distal_y_clockwise",
    "mirror":"rig_once", "bounds":"original_visible_silhouette", "hp_anchor":"original_enemy_view",
    "protected":"retain_all_unpainted_and_dynamic_channels",
    "provenance":{"origin":"synthetic", "rights":"test_only", "approval":"not_for_promotion", "base":BASE},
    "fallback":{"off":"existing_off_path", "on_invalid":"current_colossus_clarity", "default":"unchanged"},
}


def need(ok, msg):
    if not ok:
        raise ValueError(msg)


def fields(value, keys, label):
    need(type(value) is dict and set(value) == set(keys), f"{label}: missing or unexpected fields")


def sha(value):
    return type(value) is str and re.fullmatch("[0-9a-f]{64}", value) is not None


def integers(v, n):
    return type(v) is list and len(v) == n and all(type(x) is int for x in v)


def numbers(v, n):
    # Large ints (including those overflowing a float conversion) are not usable transforms.
    return type(v) is list and len(v) == n and all(
        type(x) in (int, float) and abs(x) <= sys.float_info.max and math.isfinite(x) for x in v)


def safe_path(p):
    # Do not resolve a symlink and then trust its target (including links on ancestors).
    p = Path(p).absolute()
    need(".." not in p.parts and not any(q.is_symlink() for q in (p, *p.parents)), "unsafe filesystem path")
    return p


def blob(folder, item):
    fields(item, ("file", "sha256"), "fixture evidence")
    token = item["file"]
    # Synthetic evidence is a direct, regular .fixture file. A PNG or runtime asset path
    # cannot masquerade as fixture evidence. Never follow absolute, URL, or nested paths.
    need(type(token) is str and re.fullmatch(r"[a-zA-Z0-9_-]{1,80}\.fixture", token),
         "invalid fixture path")
    p = safe_path(folder / token)
    need(p.is_file() and 0 < p.stat().st_size <= 1024 * 1024, "missing or oversized fixture evidence")
    need(sha(item["sha256"]) and hashlib.sha256(p.read_bytes()).hexdigest() == item["sha256"],
         "fixture digest mismatch")
    return p


@lru_cache(maxsize=1)
def surface_bindings():
    """Read authored mounts and sibling ordinals, including siblings that stay vector-only."""
    # Hash logical LF text, not the local checkout's autocrlf bytes.
    scene = SCENE.read_text(encoding="utf-8")
    need(hashlib.sha256(scene.encode()).hexdigest() == SCENE_DIGEST, "rig changed; review binding contract")
    counts = Counter()
    bindings = []
    for match in re.finditer(r'^\[node ([^\n]+)\]\n([^\[]*)', scene, re.MULTILINE):
        attrs = dict(re.findall(r'(\w+)="([^"]*)"', match[1]))
        parent = attrs.get("parent")
        if parent is None:
            continue
        order = counts[parent]
        counts[parent] += 1
        name = attrs["name"]
        if name in PAINTABLE:
            behind = "show_behind_parent = true" in match[2].splitlines()
            bindings.append((name, parent+"/"+name, order, behind))
    need(len(bindings) == len(PAINTABLE) and {x[0] for x in bindings} == PAINTABLE,
         "incomplete source rig")
    return tuple(bindings)


def validate(manifest, folder, *, synthetic=False, size_exception=None):
    """Return surface count on structural pass; raise ValueError on rejected manifest."""
    need(synthetic is True, "production validation is not authorized; use --synthetic-fixture for fixtures")
    fields(manifest, set(LOCKS) | set("version source atlas page size_exception source_margin gutter parts".split()),
           "manifest")
    need(type(manifest["version"]) is int and manifest["version"] == 1, "unsupported version")
    for key, expected in LOCKS.items():
        need(manifest[key] == expected, f"invalid {key}")
    folder = safe_path(folder)
    need(folder.is_dir(), "invalid fixture directory")
    source, atlas = (blob(folder, manifest[k]) for k in ("source", "atlas"))
    need(not source.samefile(atlas), "source and atlas must be separate fixture evidence")
    page = manifest["page"]
    need(integers(page, 2) and page[0] == page[1], "invalid atlas page")
    receipt = manifest["size_exception"]
    need((page[0] == 1024 and receipt is None and size_exception is None)
         or (page[0] == 2048 and sha(receipt) and receipt == size_exception), "page size/exception mismatch")
    margin, gutter = manifest["source_margin"], manifest["gutter"]
    need(type(margin) is int and margin >= 4 and type(gutter) is int and gutter >= 2,
         "invalid transparent source margin or between-cell gutter")
    bindings, parts = surface_bindings(), manifest["parts"]
    need(type(parts) is list and len(parts) == len(bindings), "incomplete surface set")
    rects = []
    for row, (name, path, order, behind) in zip(parts, bindings):
        fields(row, "id mount order behind fallback rect trim untrimmed pivot scale".split(), name)
        need(row["id"] == name and row["mount"] == path and type(row["order"]) is int
             and row["order"] == order and row["behind"] is behind and row["fallback"] == "original_part",
             f"{name}: binding/order/depth/fallback mismatch")
        rect = row["rect"]
        need(integers(rect, 4), f"{name}: invalid rect")
        x,y,w,h = rect
        need(w > 2*margin and h > 2*margin and x >= gutter and y >= gutter and
             x+w+gutter <= page[0] and y+h+gutter <= page[1], f"{name}: rect outside usable page")
        need(all(x+w+gutter <= a or a+c+gutter <= x or y+h+gutter <= b or b+d+gutter <= y
                 for a,b,c,d in rects), f"{name}: cell overlaps or lacks pack gutter")
        rects.append(rect)
        trim, original = row["trim"], row["untrimmed"]
        need(integers(trim, 2) and integers(original, 2) and
             all(0 <= start and start+size <= span <= page[0] for start,size,span in zip(trim,(w,h),original)),
             f"{name}: invalid untrimmed cell or trim offset")
        pivot, scale = row["pivot"], row["scale"]
        need(numbers(pivot, 2) and 0 <= pivot[0] < w and 0 <= pivot[1] < h, f"{name}: invalid pivot")
        # Fixture staging guard, not registration for future painted art. Uniform scale
        # preserves authored aspect; each projected extent must be 1..page units. Divide
        # bounds first: multiplying arbitrary positive finite inputs can overflow.
        need(numbers(scale, 2) and scale[0] == scale[1] and
             all(1.0/span <= scale[0] <= page[0]/span for span in original),
             f"{name}: unsafe scale, stretch or extra mirror")
    return len(parts)


def unique_pairs(pairs):
    result = {}
    for key,value in pairs:
        need(key not in result, f"duplicate JSON key: {key}")
        result[key] = value
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("manifest", type=Path)
    parser.add_argument("--synthetic-fixture", action="store_true")
    parser.add_argument("--size-exception-sha256", help="external test receipt for declared 2048 fixture")
    args = parser.parse_args()
    try:
        path = safe_path(args.manifest)
        need(path.is_file() and path.stat().st_size <= 1024*1024, "invalid manifest file")
        m = json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=unique_pairs,
                       parse_constant=lambda _: need(False, "nonfinite JSON number"))
        count = validate(m, path.parent, synthetic=args.synthetic_fixture, size_exception=args.size_exception_sha256)
    except (ValueError, OSError, RecursionError) as exc:
        print(f"REJECTED: {exc}", file=sys.stderr)
        return 1
    print(f"SYNTHETIC STRUCTURE ONLY: {count} bindings; pixels, engine, rights and promotion NOT VERIFIED")
    return 0


if __name__ == "__main__":
    sys.exit(main())
