#!/usr/bin/env python3
"""Deterministically pack the archived Charger R01 cutouts on existing mount geometry."""
from hashlib import sha256
import json
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
CANDIDATE = ROOT / "docs/visual/art_candidates/enemy/charger/r01"
OUTPUT = ROOT / "assets/characters/charger_part_atlas"


def main():
    source = CANDIDATE / "source.png"
    layout = json.loads((CANDIDATE / "layout.json").read_text())
    if sha256(source.read_bytes()).hexdigest() != layout["source_sha256"]:
        raise ValueError("Charger original source digest mismatch")
    with Image.open(source) as original:
        if original.mode != "RGBA" or list(original.size) != layout["source_size"]:
            raise ValueError("Unexpected original size or mode")
        scale = layout["pixels_per_unit"]
        width = layout["atlas_width"]
        gutter = layout["gutter"]
        tile_w = original.width // layout["grid"][0]
        tile_h = original.height // layout["grid"][1]
        alpha_map = [0 if v < layout["alpha_floor"] else v for v in range(256)]
        x = y = gutter
        height = 0
        layers = []
        manifest = []
        used = set()
        for name, row in layout["mounts"].items():
            cell_r, cell_c = row["cell"]
            if (cell_r, cell_c) in used:
                raise ValueError(f"Duplicate source region {name}")
            used.add((cell_r, cell_c))
            rect = (cell_c*tile_w, cell_r*tile_h, (cell_c+1)*tile_w, (cell_r+1)*tile_h)
            crop = row.get("crop", rect)
            if not (rect[0] <= crop[0] < crop[2] <= rect[2] and rect[1] <= crop[1] < crop[3] <= rect[3]):
                raise ValueError(f"Out-of-cell crop for {name}")
            part = original.crop(crop)
            part.putalpha(part.getchannel("A").point(alpha_map))
            bounds = part.getbbox()
            if bounds is None:
                raise ValueError(f"Empty source cutout {name}")
            part = part.crop(bounds)
            if row["rotation_ccw"]:
                part = part.rotate(row["rotation_ccw"], Image.Resampling.BICUBIC, expand=True)
                part = part.crop(part.getbbox())
            left, top, world_w, world_h = row["bounds"]
            w, h = (round(world_w*scale), round(world_h*scale))
            part = part.resize((w,h), Image.Resampling.LANCZOS)
            if x+w+gutter > width:
                x = gutter
                y += height+gutter
                height = 0
            layers.append((part, (x,y)))
            values = [x,y,w,h,left,top,world_w,world_h]
            manifest.append(f'"{name}": [{", ".join(map(str, values))}]')
            x += w+gutter
            height = max(height,h)
        atlas_h = y+height+gutter
        atlas = Image.new("RGBA", (width,atlas_h))
        for part, point in layers:
            atlas.paste(part, point)
        OUTPUT.mkdir(parents=True, exist_ok=True)
        atlas.save(OUTPUT/"charger_parts.png", optimize=False, compress_level=9)
        rows = ",\n".join(manifest)
        (OUTPUT/"manifest.tres").write_text(f'''[gd_resource type="Resource" format=3]

[ext_resource type="Script" path="res://game/presentation/enemies/rig/grunt_part_atlas_manifest.gd" id="1_manifest"]

[resource]
script = ExtResource("1_manifest")
version = 1
source_scene = "{layout["scene"]}"
bake_scale = {scale}
atlas_size = Vector2i({width}, {atlas_h})
parts = {{
{rows}
}}
''')
        print(f"Charger {len(layers)} independent mounts {width}x{atlas_h}")


if __name__ == "__main__":
    main()
