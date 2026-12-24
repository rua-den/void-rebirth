"""Build portable Godot 4 resources from verified Forge output."""
import hashlib
import json
import subprocess
import sys
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent
FORGE = ROOT / "vendor/generate2dsprite.py"
REV = "5375f7d274acc40ef20638d9bcc9777dc6eba599"
# Feet in local cell coordinates, reviewed against the actual R01 sheet.
ROSTER = {
    "swarmer": (128, 345), "grunt": (159, 356), "brute": (164, 356),
    "spitter": (171, 355), "shieldbearer": (145, 352),
    "hollow_warden": (156, 356), "mire_matron": (183, 356),
    "quarry_colossus": (181, 355)
}


def write_json(file, obj):
    file.write_text(json.dumps(obj, indent=2, ensure_ascii=False) + "\n", encoding="utf8")


def package(directory, atlas, meta, ids, pivots, fps=0, source="PNG"):
    size, cols, rows = (meta[k] for k in ("cell_size", "cols", "rows"))
    if len(ids) != cols * rows or len(ids) != len(meta["frames"]):
        raise ValueError("Wrong cell count")
    entries = []
    with Image.open(directory / atlas) as image:
        if image.size != (cols * size, rows * size) or image.mode != "RGBA":
            raise ValueError("Expected a matching RGBA atlas")
        for i, name in enumerate(ids):
            x, y = i % cols * size, i // cols * size
            alpha = image.getchannel("A").crop((x, y, x + size, y + size))
            bounds = alpha.getbbox()
            if not bounds or min(*bounds[:2], size-bounds[2], size-bounds[3]) < 4:
                raise ValueError(f"Cell {i+1} empty or too close to edge. Check grid and background.")
            px, py = pivots[name]
            entries.append(dict(id=name, rect=[x,y,size,size], pivot_px=[px,py], bounds=list(bounds)))
            if not fps:
                (directory / (name + ".tscn")).write_text(f'''[gd_scene load_steps=2 format=3]

[ext_resource type="Texture2D" path="{atlas}" id="1_art"]

[node name="{name}" type="Node2D"]

[node name="Art" type="Sprite2D" parent="."]
texture_filter = 2
texture = ExtResource("1_art")
centered = false
offset = Vector2({-px}, {-py})
region_enabled = true
region_rect = Rect2({x}, {y}, {size}, {size})
region_filter_clip_enabled = true
''', encoding="utf8")
    if fps:
        blocks = [f'[gd_resource type="SpriteFrames" format=3]\n',
                  f'[ext_resource type="Texture2D" path="{atlas}" id="1_art"]\n']
        frames = []
        for i, entry in enumerate(entries):
            rect = ", ".join(map(str, entry["rect"]))
            blocks.append(f'[sub_resource type="AtlasTexture" id="cell_{i}"]\natlas = ExtResource("1_art")\nregion = Rect2({rect})\nfilter_clip = true\n')
            frames.append('{"duration": 1.0, "texture": SubResource("cell_%d")}' % i)
        blocks.append('[resource]\nanimations = [{"frames": [' + ', '.join(frames) +
                      '], "loop": true, "name": &"preview", "speed": %d.0}]\n' % fps)
        (directory / "clip.tres").write_text("\n".join(blocks), encoding="utf8")
    data = dict(schema="void.studio.v1", source=source, forge=REV,
                input_sha256=meta["provenance"]["input_sha256"], atlas=atlas,
                sha256=hashlib.sha256((directory / atlas).read_bytes()).hexdigest(),
                columns=cols, rows=rows, cell=size, fps=fps, facing="+X",
                mirror="parent.scale.x", qa=meta["qa"]["status"], sprites=entries)
    write_json(directory / "manifest.json", data)
    return data


def process(directory, cfg):
    src = directory / "input.png"
    cols, rows, size = cfg["cols"], cfg["rows"], cfg["cell"]
    with Image.open(src) as image:
        if image.format != "PNG" or image.width*image.height > 4194304 or image.is_animated:
            raise ValueError("Use a still PNG up to 4 megapixels")
        if cfg["key"] == "alpha" and "A" not in image.getbands():
            raise ValueError("Select the background key for opaque PNGs")
        image.verify()
    output = directory / "forge"
    args = [sys.executable, str(FORGE), "process", "--target", "asset", "--mode", "sheet",
            "--input", str(src), "--output-dir", str(output), "--cols", str(cols),
            "--rows", str(rows), "--grid-rounding", "nearest", "--cell-size", str(size),
            "--anchor-mode", "feet", "--align", "feet", "--resampler", "lanczos",
            "--reject-edge-touch", "--trim-border", "0",
            "--shared-scale" if cfg["fps"] else "--no-shared-scale"]
    if cfg["key"] == "alpha":
        args += ["--background-mode", "native_alpha"]
    else:
        args += ["--background-mode", "chroma_key", "--key", cfg["key"],
                 "--key-quality", "soft", "--despill-radius", "2"]
    result = subprocess.run(args, capture_output=True, timeout=240)
    if result.returncode:
        raise ValueError((result.stderr or result.stdout).decode(errors="replace")[-550:])
    meta = json.loads((output / "pipeline-meta.json").read_bytes())
    if meta["qa"]["status"] == "fail":
        raise ValueError("Forge QA failed. Inspect the job folder.")
    ids = ["sprite_%02d" % (i+1) for i in range(cols*rows)]
    pivots = {n: [round(a) for a in f["output_anchor"]] for n,f in zip(ids,meta["frames"])}
    if cfg["fps"]:
        # AnimatedSprite2D uses a fixed origin across frames.
        baseline = max(y for x, y in pivots.values())
        pivots = {name: [size // 2, baseline] for name in ids}
    (directory / "atlas.png").write_bytes((output / "sheet-transparent.png").read_bytes())
    return package(directory, "atlas.png", meta, ids, pivots, cfg["fps"], cfg["source"])
