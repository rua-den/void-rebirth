#!/usr/bin/env python3
"""Validate cutout geometry, exact variants, and sampled offline pose support.

Requires Pillow. This is not an engine/render or production-fidelity test.
"""
import argparse
import hashlib
import json
import math
from pathlib import Path

from PIL import Image


def require(condition, message):
    if not condition:
        raise ValueError(message)


def vec(a, name):
    require(isinstance(a, list) and len(a) == 2 and all(
        isinstance(v, (int, float)) and not isinstance(v, bool) and math.isfinite(v) for v in a), name)
    return a


def check_variant(path, spec):
    require(hashlib.sha256(path.read_bytes()).hexdigest() == spec["sha256"], f"{path}: SHA-256 mismatch")
    im = Image.open(path).convert("RGBA")
    require(list(im.size) == spec["size"], f"{path}: incorrect dimensions")
    return im


def supports(im, region):
    x, y, w, h = region
    points = []
    for iy in range(max(0, math.floor(y)), min(im.height, math.ceil(y + h))):
        xs = [ix for ix in range(max(0, math.floor(x)), min(im.width, math.ceil(x + w)))
              if im.getpixel((ix, iy))[3] >= 31]
        if xs:
            a, b = max(xs[0], x) - x, min(xs[-1] + 1, x + w) - x
            c, d = max(iy, y) - y, min(iy + 1, y + h) - y
            points.extend(((a, c), (a, d), (b, c), (b, d)))
    require(points, "Region has no visible support")
    return points


def rotate(x, y, angle):
    a = math.radians(angle)
    return x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a)


def validate_motion(data, motion, image, profile_image):
    parts = data["parts"]
    root = data["root"]
    joints = {root["id"]: root["joint"], **{n: p["joint"] for n, p in parts.items()}}
    order = data["part_order"]
    parents = {n: parts[n]["parent"] for n in order}
    scale = image.width / data["atlas_size"][0]
    profile = data["profile_head"]
    support = {n: supports(image, [v * scale for v in p["rect"]]) for n, p in parts.items()}
    profile_support = supports(profile_image, [0, 0, *profile["size"]])
    max_h = max_w = max_run_gap = 0.0
    max_run_lock = max_run_projection = max_flight = 0.0
    count = 0
    clips = motion["clips"]
    require(set(clips) == {"idle", "run", "attack", "dash", "hit", "death"}, "Missing clips")
    for name, clip in clips.items():
        frames = clip["frames"]
        require(len(frames) >= 2 and frames[0]["t"] == 0, f"{name}: invalid first key")
        require(clip["loops"] == (name != "death"), f"{name}: loop mode")
        for i, f in enumerate(frames):
            require(math.isfinite(f["t"]), f"{name}: invalid time")
            vec(f["p"], f"{name}: translation")
            require(set(f["r"]).issubset(joints) and all(math.isfinite(x) for x in f["r"].values()), f"{name}: unknown/nonfinite rotation")
            if i:
                prev = frames[i - 1]
                require(f["t"] > prev["t"], f"{name}: non-increasing times")
                require(all(abs(f["r"].get(j, 0) - prev["r"].get(j, 0)) <= 180 for j in joints), f"{name}: long rotation")
        if clip["loops"]:
            require(frames[0]["p"] == frames[-1]["p"] and frames[0]["r"] == frames[-1]["r"], f"{name}: loop seam")
        duration = frames[-1]["t"]
        contact = clip.get("contact") if name == "run" else None
        if contact:
            require(abs(contact["cycle_seconds"] - duration) < 1e-9, "Run contact cycle mismatch")
            require(0 < contact["stance_seconds"] < duration / 2 and contact["preview_speed"] > 0, "Invalid run contact contract")
        sample_rate = 1000 if contact else 60
        for n in range(math.ceil(duration * sample_rate) + 1):
            t = min(n / sample_rate, duration)
            a, b = next((a, b) for a, b in zip(frames, frames[1:]) if t <= b["t"] + 1e-9)
            u = (t - a["t"]) / (b["t"] - a["t"])
            rotations = {j: a["r"].get(j, 0) * (1-u) + b["r"].get(j, 0)*u for j in joints}
            x, y = [a["p"][i]*(1-u)+b["p"][i]*u+root["joint"][i]-root["ground"][i] for i in range(2)]
            transforms = {root["id"]: (x, y, rotations[root["id"]])}
            points, feet = [], []
            foot_parts = {}
            for id in order:
                p = parts[id]
                pa = parents[id]
                px, py, pr = transforms[pa]
                dx, dy = rotate(joints[id][0]-joints[pa][0], joints[id][1]-joints[pa][1], pr)
                bx, by, br = transforms[id] = (px+dx, py+dy, pr+rotations[id])
                is_profile_head = clip["profile"] and id == "head"
                hull = profile_support if is_profile_head else support[id]
                if is_profile_head:
                    sx, sy = [profile["logical_size"][i]/profile["size"][i] for i in range(2)]
                    pvx, pvy = profile["pivot"]
                else:
                    sx = sy = 1/scale
                    pvx, pvy = p["pivot"]
                flip = clip["profile"] and p["profile_flip_h"]
                width = p["rect"][2]
                if flip:
                    pvx = width-pvx
                for vx, vy in hull:
                    vx, vy = vx*sx, vy*sy
                    if flip:
                        vx = width-vx
                    ox, oy = rotate(vx-pvx, vy-pvy, br)
                    point = bx+ox, by+oy
                    points.append(point)
                    if id.startswith("foot_"):
                        feet.append(point)
                        foot_parts.setdefault(id, []).append(point)
            bottom, top = max(p[1] for p in points), min(p[1] for p in points)
            projected_height = bottom-top
            count += 1
            if contact:
                half = duration / 2
                run_t = t % duration
                if duration - run_t < 1e-9:
                    run_t = 0
                if abs(run_t - half) < 1e-9:
                    run_t = half
                phase = run_t % half
                if phase <= contact["stance_seconds"] + 1e-9:
                    side = "r" if run_t < half else "l"
                    foot = "foot_" + side
                    max_run_gap = max(max_run_gap, bottom-max(p[1] for p in foot_parts[foot]))
                    max_run_projection = max(max_run_projection, abs(bottom))
                    expected_x = contact["touchdown_ankle_x"][side] - contact["preview_speed"] * phase
                    max_run_lock = max(max_run_lock, abs(transforms[foot][0] - expected_x))
                else:
                    max_flight = max(max_flight, -min(bottom, 0))
                    projected_height -= min(bottom, 0)
                    if 0.255 < phase < 0.32:
                        require(bottom < -2.0, f"Missing authored run flight at {t}")
            elif name == "run":
                max_run_gap = max(max_run_gap, bottom-max(p[1] for p in feet))
            max_h = max(max_h, projected_height)
            max_w = max(max_w, max(abs(p[0]) for p in points))
    require(max_run_gap <= 0.15, f"Run foot support gap {max_run_gap}")
    if clips["run"].get("contact"):
        require(max_run_lock <= 0.3, f"Virtual belt ankle drift {max_run_lock}")
        require(7.0 <= max_flight <= 14.0, f"Unexpected flight envelope {max_flight}")
        print(f"RUN CONTACT: ankle drift={max_run_lock:.4f}, pre-projection support correction={max_run_projection:.4f}, flight peak={max_flight:.4f}; logical px, offline only.")
    require(max_h*1.75 <= 592 and max_w*1.75 <= 502, "1.75x close-up exceeds stage safe envelope")
    print(f"OFFLINE POSE PASS: {count} samples, height={max_h:.2f}, half-width={max_w:.2f}, run foot gap={max_run_gap:.6f}. Not Godot execution.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("layout", type=Path)
    parser.add_argument("atlas", type=Path)
    parser.add_argument("--motion", type=Path)
    args = parser.parse_args()
    data = json.loads(args.layout.read_text(encoding="utf-8"))
    parts = data["parts"]
    logical = data["atlas_size"]
    version = data.get("schema_version", 1)
    image = check_variant(args.atlas, data["variants"][args.atlas.name]) if version == 2 else Image.open(args.atlas).convert("RGBA")
    scale = image.width/logical[0]
    require(abs(image.height/logical[1]-scale) < 0.01, "Incorrect atlas aspect")
    require(parts, "No parts")
    regions = []
    for name, part in parts.items():
        x, y, w, h = part["rect"]
        px, py = vec(part["pivot"], f"{name}: pivot")
        vec(part["joint"], f"{name}: joint")
        require(all(isinstance(v, int) for v in (x, y, w, h)) and x >= 0 and y >= 0 and w > 0 and h > 0 and x+w <= logical[0] and y+h <= logical[1], f"{name}: region")
        require(0 <= px < w and 0 <= py < h, f"{name}: pivot outside")
        for ox, oy, ow, oh in regions:
            require(x+w <= ox or ox+ow <= x or y+h <= oy or oy+oh <= y, f"{name}: overlapping regions")
        regions.append((x,y,w,h))
        crop = image.crop((round(x*scale),round(y*scale),round((x+w)*scale),round((y+h)*scale)))
        lo, hi = crop.getchannel("A").getextrema()
        require(lo == 0 and hi > 0, f"{name}: transparent/visible pixels")
        require(image.getpixel((min(image.width-1, round((x+px)*scale)),min(image.height-1, round((y+py)*scale))))[3] >= 31, f"{name}: pivot not covered")
    if version == 2:
        root = data["root"]
        vec(root["joint"], "root joint")
        vec(root["ground"], "neutral ground")
        order = data["part_order"]
        require(len(order) == len(parts) and set(order) == set(parts), "Invalid part order")
        seen = {root["id"]}
        for name in order:
            part = parts[name]
            require(part["parent"] in seen and isinstance(part["layer"], int) and isinstance(part["profile_layer"], int) and isinstance(part["profile_flip_h"], bool), f"{name}: parent/layers")
            seen.add(name)
        for name, slot in data["slots"].items():
            require(slot["parent"] in seen or slot["parent"] == "rig", f"{name}: unknown parent")
            vec(slot["offset"], f"{name}: offset")
        require(data["slots"]["vfx_feet"] == {"parent": "rig", "offset": [0,0]}, "Unstable ground origin")
        profile = data["profile_head"]
        profile_image = check_variant(args.atlas.parent / profile["file"], profile)
        lo, hi = profile_image.getchannel("A").getextrema()
        require(lo == 0 and hi > 0, "Profile alpha")
        motion_path = args.motion or args.layout.with_name("core_motion.json")
        validate_motion(data, json.loads(motion_path.read_text(encoding="utf-8")), image, profile_image)
    print(f"STRUCTURAL PASS: {len(parts)} parts; atlas {image.width}x{image.height}; no engine/visual verdict")


if __name__ == "__main__":
    main()
