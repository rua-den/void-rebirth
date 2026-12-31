#!/usr/bin/env python3
"""W24 review-only source segmentation. No Godot resource or registration writes."""
from argparse import ArgumentParser
from hashlib import sha256
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import label, find_objects

ROOT = Path(__file__).resolve().parents[2]
# IDs are exact scipy 8-connected labels at alpha >= 32, keyed to source SHA.
# Names are reviewed semantic candidates; None is an explicitly retained spare.
SPECS = {
    "phaser": ("164e26e765c60f8bfedd30c33ace0054a64f91cb3b5b1ba61beef9747417cb2e", (1536,1024),
        ("BackThigh","FrontThigh","FrontCalf","BackCalf","BackFoot","FrontFoot","Torso","BackFore","BackArm","Head","Pelvis","BackFist","FrontFore","FrontArm","Spike1","Spike0","Handle","Blade","PhaserShard2","Spike2","PhaserShard1","PhaserShard0")),
    "rift_keeper": ("d32a6e1bcf5912bd1fdb85b7df78ec6a23818692baa2004edd48ccac10ae86c7", (1402,1122),
        ("Slab","RiftKeeperPillarRight","RiftKeeperPillarLeft",None,"Head","Torso","BackArm","Pauldron","BackFore","Tabard","ShieldArm","BackThigh","FrontThigh","BackCalf","BackFoot","FrontCalf","Crest",None,"FrontFoot")),
    "lesson_rift": ("4f297ee28493043fcd7f8557fe6df9d4c34ebdc74d7c0c32e7b53c6df3ae33c4", (2172,724),
        ("LessonRiftPillarLeft","LessonRiftPillarRight","LessonRiftShard")),
    "herald_of_the_void": ("533fd97fdda9cb95640801a388c88890788c83619364e476f806e19cd4aa9f1d", (1402,1122),
        ("FrontThigh","BackCalf","FrontCalf","BackThigh","BackFoot","Torso","BackArm","Hips","Head","FrontFoot","BackFore","NearFore","BackFist","NearArm","NearFist","HeraldShard0","HeraldRuneLeft","HeraldShard1","HeraldShard2","HeraldShard3","HeraldRuneRight",None,"ShoulderRock")),
    "encounter_rift": ("ad7d87df5db8872641d4b14877d6bcdd620354aae14f568b4493bab88d110989", (1536,1024),
        ("EncounterRiftPillarLeft","EncounterRiftPillarRight","EncounterRiftShard")),
}
HOLD = {
    "phaser": "Head embeds horns/eye; maintain one authoritative live eye and avoid duplicate horn/thorn silhouettes. Tiny visual prop separate. Verify real grip, phased opacity and contact. All proposed mounts remain unaccepted.",
    "rift_keeper": "Combined maul component 4 remains source-only until independently split and fitted to separate Haft/MaulHead; disc component 18 excluded because Slab already contains an inset. Verify live Eye and separate shield cue, avoid duplicating Face/Edge/Bands/Boss. Guard scale/facing/lifecycle unverified.",
    "lesson_rift": "Flip only left source into mount-local orientation before mirrored host transform. Retain hidden body, narrow opening, distinct scale and live cues.",
    "herald_of_the_void": "Component 22 spare shoulder, no separate matching host mount. Torso includes crystal relief, verify four separate dorsal shards not visually duplicated; keep live CoreGlow/Eye and hidden scaffold. ShoulderRock proposed, no new painter. Glyph orientation and joint overlap require Godot capture.",
    "encounter_rift": "Flip only left source into mount-local orientation before mirrored host transform. Retain hidden body, open aperture, larger pink scale and live cues.",
}
FLIPS = {"RiftKeeperPillarLeft","LessonRiftPillarLeft","EncounterRiftPillarLeft","HeraldRuneLeft"}

def digest(data): return sha256(data).hexdigest()

def prepare(profile, root=ROOT, *, output=True):
    sha, size, names = SPECS[profile]
    folder = root / "docs/visual/art_candidates/enemy" / profile / "r01"
    source = folder / "source.png"
    raw = source.read_bytes()
    if digest(raw) != sha:
        raise ValueError("source digest mismatch")
    with Image.open(source) as im:
        if im.mode != "RGBA" or im.size != size:
            raise ValueError("source mode/size mismatch")
        a = np.array(im)
    alpha = a[:,:,3]
    labels, count = label(alpha >= 32, structure=np.ones((3,3),dtype=np.uint8))
    if count != len(names):
        raise ValueError("unexpected 8-connected topology")
    contract_path = root/"docs/maintenance/W24_REMAINING_RIG_MOUNTS.json"
    contract = json.loads(contract_path.read_text())["profiles"][profile]
    mounts = {}
    for m in contract["paintable"]:
        if m["visible"] and m["visible_in_tree"]:
            if m["name"] in mounts: raise ValueError("ambiguous host name")
            mounts[m["name"]] = m
    if len(set(n for n in names if n is not None)) != sum(n is not None for n in names):
        raise ValueError("duplicate proposed mount")
    parts = []; images = []
    for i, ((ys,xs), name) in enumerate(zip(find_objects(labels),names),1):
        # Keep only exact original pixels in this isolated alpha-connected component;
        # remove all subthreshold haze and unrelated pixels, never flatten alpha.
        mask = (labels[ys,xs] == i)
        region = a[ys,xs].copy()
        region[~mask] = 0
        if mask.sum() != np.count_nonzero(region[:,:,3]):
            raise ValueError("unexpected color/alpha isolation")
        im = Image.fromarray(region,"RGBA")
        entry = {"component":i,"source_rect_xyxy":[xs.start,ys.start,xs.stop,ys.stop],
            "pixels_retained":int(mask.sum()),"isolated_rgba_sha256":digest(region.tobytes()),
            "mount_proposal":name,"review_only":True}
        if name is not None:
            m = mounts[name]
            pts = np.array(m["bounds_points"])
            lo, hi = pts.min(axis=0),pts.max(axis=0)
            # Target local rest bounds only, NOT certified anatomical source pivots.
            entry.update({"host_path":m["path"],"mount_local_transform":m["local_transform"],
                "host_bounds_xywh":[round(float(v),5) for v in (*lo,*(hi-lo))],
                "host_pivot_in_bounds":[round(float(v),5) for v in -lo/(hi-lo)],
                "flip_x_before_host":name in FLIPS,
                "source_pivot_certified":False})
            if name in FLIPS: im=im.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        parts.append(entry);images.append(im)
    if sum(p["pixels_retained"] for p in parts) != int((alpha>=32).sum()):
        raise ValueError("unaccounted foreground")
    # Native-resolution cutouts packed without scaling, deterministic rows, 8px gutters.
    W=2048; gap=8;x=y=gap; row=0; tiles=[]
    for p,im in zip(parts,images):
        if x+im.width+gap>W: x=gap;y+=row+gap;row=0
        p["cutout_rect_xywh"]=[x,y,im.width,im.height]
        tiles.append((im,(x,y)));x+=im.width+gap;row=max(row,im.height)
    atlas=Image.new("RGBA",(W,y+row+gap))
    for im,xy in tiles: atlas.paste(im,xy)
    result={"status":"HOLD_NATIVE_FIT","not_runtime":True,"profile":profile,
        "source_sha256":sha,"source_size":list(size),"source_bytes":len(raw),
        "contract_sha256":digest(contract_path.read_bytes()),"host_scene":contract["host_scene"],
        "alpha_threshold":32,"excluded_low_alpha_pixels":int(((alpha>0)&(alpha<32)).sum()),
        "component_count":count,"proposed_mount_count":sum(n is not None for n in names),
        "cutout_atlas_size":list(atlas.size),"cutout_atlas_rgba_sha256":digest(atlas.tobytes()),
        "required_fit_review":HOLD[profile],"components":parts}
    if output:
        # Only review artifact, outside registered assets; .gdignore in source directory.
        atlas.save(folder/"frontier_cutouts.png",compress_level=9)
        (folder/"frontier_manifest.json").write_text(json.dumps(result,indent=2)+"\n")
        # Human-facing preview: labeled isolated parts, canonicalized orientation, not Godot.
        contact=Image.new("RGB",(960,180*((count+4)//5)), "#262d36")
        d=ImageDraw.Draw(contact)
        for j,(p,im) in enumerate(zip(parts,images)):
            im=im.copy(); im.thumbnail((176,140),Image.Resampling.LANCZOS)
            dx=(j%5)*192;dy=(j//5)*180
            contact.paste(im,(dx+(192-im.width)//2,dy+3),im)
            d.text((dx+5,dy+146),f'{p["component"]:02}: {p["mount_proposal"] or "HOLD spare"}',fill="white")
            d.text((dx+5,dy+160),str(p["source_rect_xyxy"]),fill="#c9c9c9")
        contact.save(folder/"frontier_preview.jpg",quality=85,subsampling=0)
    return result

if __name__ == "__main__":
    parser=ArgumentParser(description=__doc__)
    parser.add_argument("profiles",nargs="*",choices=tuple(SPECS))
    args=parser.parse_args()
    for n in args.profiles or SPECS:
        r=prepare(n)
        print(n,r["component_count"],r["proposed_mount_count"],r["cutout_atlas_rgba_sha256"])
