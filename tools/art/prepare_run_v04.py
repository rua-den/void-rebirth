#!/usr/bin/env python3
"""Extract the exact owner-supplied Run sheet. Requires Pillow, numpy, scipy."""
import argparse
import hashlib
import json
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import label, binary_dilation

HIP_X = [182, 180, 166, 180, 175, 177, 175, 165, 153, 179, 153, 172]
FIST = [(264,205),(255,224),(245,197),(275,175),(286,177),(267,205),(263,209),(250,220),(247,197),(271,179),(270,175),(256,194)]
BASELINE = [343,344,346]
CELL = 384
ROOT = (192,356)
EXPECTED = "00cdcb5fc8c10179a76fd115effc557247b2312ce9670b0d29f64cdbae75b7fd"
ATLAS_EXPECTED = "9c4ea0dd04a849c9587bd8e6cc55d4cd64ab0b591db6d4621919ab159bc9b6ff"

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def prepare(source, out):
    if sha(source) != EXPECTED:
        raise ValueError("Wrong source: use exact owner-corrected Run sheet")
    im = Image.open(source).convert("RGBA")
    if im.size != (1448,1086):
        raise ValueError("Unexpected sheet dimensions")
    out.mkdir(parents=True, exist_ok=True)
    atlas = Image.new("RGBA",(CELL*4,CELL*3))
    info = []
    for n, (hx, hand) in enumerate(zip(HIP_X,FIST)):
        row,col = divmod(n,4)
        a = np.array(im.crop((col*362,row*362,(col+1)*362,(row+1)*362)))
        lab,_ = label(a[:,:,3] >= 96)
        counts = np.bincount(lab.ravel())
        counts[0] = 0
        if not counts.max():
            raise ValueError("No character in cell")
        core = lab == counts.argmax()
        keep = binary_dilation(core,iterations=2) & (a[:,:,3]>=12)
        a[~keep] = 0
        sprite = Image.fromarray(a)
        dx,dy = ROOT[0]-hx,ROOT[1]-BASELINE[row]
        box = sprite.getbbox()
        if not box or box[0]+dx<0 or box[1]+dy<0 or box[2]+dx>CELL or box[3]+dy>CELL:
            raise ValueError(f"Frame {n+1} would clip")
        frame = Image.new("RGBA",(CELL,CELL))
        frame.paste(sprite,(dx,dy))
        atlas.paste(frame,(col*CELL,row*CELL))
        info.append({"index":n,"source_cell":[col,row],"rect":[col*CELL,row*CELL,CELL,CELL],"root":list(ROOT),"main_hand":[hand[0]+dx,hand[1]+dy],"grip_angle_deg":0,"weapon_layer":"foreground","ground_clearance":ROOT[1]-frame.getbbox()[3]})
    atlas_path = out/"run_atlas.png"
    atlas.save(atlas_path,optimize=True)
    actual = sha(atlas_path)
    if actual != ATLAS_EXPECTED:
        raise ValueError("Encoded PNG hash differs. Use the supplied exact asset bundle; do not silently change the pin.")
    manifest={"schema_version":1,"source_sha256":EXPECTED,"atlas_sha256":actual,"atlas_size":list(atlas.size),"cell_size":CELL,"root":list(ROOT),"logical_scale":1.0,"cycle_seconds":0.72,"fps":12/0.72,"frames":info,"notes":"Owner source row-major. Hand anchors manually estimated; grip angle is a placeholder, not production equipment approval. No other clip altered."}
    (out/"run_manifest.json").write_text(json.dumps(manifest,indent=2)+"\n",encoding="utf-8")
    print("Prepared exact RGBA atlas", actual)

if __name__ == "__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("source",type=Path)
    p.add_argument("out",type=Path)
    a=p.parse_args()
    prepare(a.source,a.out)
