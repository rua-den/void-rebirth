#!/usr/bin/env python3
"""Review-only deterministic Canopy candidate packing; never writes runtime assets."""
from argparse import ArgumentParser
from hashlib import sha256
import json
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import find_objects, label

ROOT = Path(__file__).resolve().parents[2]
CANDIDATES = ROOT / "docs/visual/art_candidates/enemy"
PROFILES = ("caster", "briar_hart", "weeping_stag")


def pack(profile, revision="r01"):
    if revision not in ("r01", "r02") or (revision == "r02" and profile != "caster"):
        raise ValueError("Unknown exact source revision")
    folder = CANDIDATES / profile / revision
    layout = json.loads((folder / "layout.json").read_text())
    source = folder / "source.png"
    if layout["profile"] != profile or sha256(source.read_bytes()).hexdigest() != layout["source_sha256"]:
        raise ValueError("Source identity mismatch")
    with Image.open(source) as im:
        if im.mode != "RGBA" or list(im.size) != layout["source_size"]:
            raise ValueError("Source dimensions/alpha mismatch")
        data = np.asarray(im)
    # Actual 8-connected foreground segmentation. All threshold-32 components
    # must be claimed exactly once by the reviewed source layout.
    labels, count = label(data[:, :, 3] >= layout["alpha_threshold"], structure=np.ones((3,3), dtype=np.uint8))
    roster = {}
    for component_id, slices in enumerate(find_objects(labels), 1):
        if slices is None:
            continue
        sy, sx = slices
        box = (sx.start, sy.start, sx.stop, sy.stop)
        roster[box] = component_id
    expected = {tuple(c["source_bounds"]) for c in layout["components"]}
    if count != len(expected) or set(roster) != expected or len(layout["components"]) != count:
        raise ValueError("Unexpected foreground topology / omitted piece")
    names = set()
    atlas_width, gap, ppu = (layout[k] for k in ("atlas_width","gutter","pixels_per_unit"))
    x = y = gap
    row_height = 0
    layers = []
    entries = {}
    component_evidence = []
    for c in layout["components"]:
        name, source_box = c["name"], tuple(c["source_bounds"])
        if name in names:
            raise ValueError("Duplicate mount identity")
        names.add(name)
        sx, sy, ex, ey = source_box
        region = data[sy:ey,sx:ex].copy()
        mask = labels[sy:ey,sx:ex] == roster[source_box]
        region[~mask] = 0
        isolated = Image.fromarray(region, "RGBA")
        # Preserve every retained original alpha value. Do not make opaque or
        # pass through the colored low-alpha islands outside the component.
        component_evidence.append({"mount":name,"source_bounds":source_box,
            "foreground_pixels":int(mask.sum()),"isolated_rgba_sha256":sha256(isolated.tobytes()).hexdigest(),
            "review_only":c["review_only"]})
        if c["review_only"]:
            continue
        if "crop" in c:
            a,b,d,e=c["crop"]
            if not (sx<=a<d<=ex and sy<=b<e<=ey):
                raise ValueError(f"Invalid subcrop: {name}")
            isolated=isolated.crop((a-sx,b-sy,d-sx,e-sy))
            isolated=isolated.crop(isolated.getbbox())
        if c["flip_x"]:
            isolated=isolated.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        if c["rotation_ccw"]:
            isolated=isolated.rotate(c["rotation_ccw"],Image.Resampling.BICUBIC,expand=True)
            isolated=isolated.crop(isolated.getbbox())
        left,top,w,h=c["bounds"]
        w_px,h_px=round(w*ppu),round(h*ppu)
        if min(w_px,h_px)<=0 or w_px+2*gap>atlas_width:
            raise ValueError(f"Invalid proposed registration: {name}")
        isolated=isolated.resize((w_px,h_px),Image.Resampling.LANCZOS)
        if x+w_px+gap>atlas_width:
            x=gap
            y+=row_height+gap
            row_height=0
        layers.append((isolated,(x,y)))
        entries[name]=[x,y,w_px,h_px,left,top,w,h]
        x+=w_px+gap
        row_height=max(row_height,h_px)
    h=y+row_height+gap
    atlas=Image.new("RGBA",(atlas_width,h))
    for part,point in layers:
        atlas.paste(part,point)
    preview=folder/"fit_preview.png"
    atlas.save(preview,optimize=False,compress_level=9)
    manifest={"status":layout["status"],"not_runtime":True,"profile":profile,"source_sha256":layout["source_sha256"],
        "source_component_count":count,"packed_count":len(entries),"atlas_size":[atlas_width,h],"bake_scale":ppu,
        "source_scene":layout["host_scene"],"parts":entries,"alpha_threshold":layout["alpha_threshold"],
        "components":component_evidence,"preview_sha256":sha256(preview.read_bytes()).hexdigest()}
    (folder/"fit_manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
    print(profile,manifest["status"],count,"isolated",len(entries),"proposed mounts",manifest["preview_sha256"])


def main():
    p=ArgumentParser(description=__doc__)
    p.add_argument("profiles",nargs="*",choices=PROFILES)
    p.add_argument("--caster-revision", choices=("r01","r02"), default="r01")
    args=p.parse_args()
    for profile in args.profiles or PROFILES:
        pack(profile, args.caster_revision if profile == "caster" else "r01")


if __name__=="__main__":
    main()
