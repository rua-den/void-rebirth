#!/usr/bin/env python3
"""Fit reviewed Frontier source cutouts to local host bounds; review artifacts ONLY."""
from argparse import ArgumentParser
from hashlib import sha256
import json
from pathlib import Path
from io import BytesIO
from PIL import Image

ROOT=Path(__file__).resolve().parents[2]
PROFILES=("phaser","rift_keeper","lesson_rift","herald_of_the_void","encounter_rift")
# Archive checkpoint: 238cddef565e70534d6bb0a910c9b961b11ae979.
# Left cutouts in the input atlas were already canonicalized by archive intake.
# Positive angles are counterclockwise, to align the long axis with local +Y.
ANGLES={
    "phaser":{"BackThigh":20,"FrontThigh":24,"BackCalf":15,"FrontCalf":10,
              "BackArm":-10,"BackFore":25,"FrontArm":20,"FrontFore":18},
    "rift_keeper":{"BackArm":-8,"BackFore":-10,"BackThigh":12,"FrontThigh":14,
                   "BackCalf":6,"FrontCalf":6,"ShieldArm":15},
    "herald_of_the_void":{"BackThigh":20,"FrontThigh":-15,"BackCalf":20,"FrontCalf":17,
                          "BackArm":-15,"BackFore":25,"NearArm":15,"NearFore":25},
}
# Fit initial local rectangles from actual stock host, not scene-space or new
# transforms; select small adjustments to maintain painted contact/silhouette.
BOUNDS={
    "phaser":{"Pelvis":[-10,-4,22,18],"BackThigh":[-5.5,-4.25,11,23.75],
              "FrontThigh":[-5.5,-4.25,11,23.75],"BackCalf":[-4.5,-3.5,9,23.5],
              "FrontCalf":[-4.5,-3.5,9,23.5],"BackArm":[-5.2,-3.6,10.4,23.8],
              "FrontArm":[-5.2,-3.6,10.4,23.8],"BackFore":[-4.3,-3.2,8.6,24],
              "FrontFore":[-4.3,-3.2,8.6,24],"Head":[-15,-18,24,22],
              "Torso":[-10,-32,32,33]},
    "rift_keeper":{"Slab":[-13,-39,34.03,73.92],"Torso":[-19,-40,36,43],
                   "Head":[-15,-18,31,28],"BackArm":[-6,-5,12,25.5],
                   "BackFore":[-6,-4.5,12,23.5],"Pauldron":[-12,-12,26,25],
                   "ShieldArm":[-6,-5,12,24],"Crest":[-10,-25,25,12]},
    "herald_of_the_void":{"Head":[-27,-26,47,38],"BackArm":[-16,-14,32,78],
                          "NearArm":[-16,-14,32,78],"Torso":[-54,-112,108,106],
                          "ShoulderRock":[-32,-30,58,52]},
}
LIVE={
    "phaser":["Eye"],
    "rift_keeper":["Eye","Haft","MaulHead"],
    "lesson_rift":[],
    "herald_of_the_void":["Eye","EyeB","CoreGlow"],
    "encounter_rift":[],
}
SUPPRESS={
    "phaser":["Horn","Jaw","Tooth","Brow","Ribs","Edge"],
    "rift_keeper":["Slit","Face","Edge","BandA","BandB","Boss"],
    "lesson_rift":[],
    "herald_of_the_void":["Brow","Jaw","ChestBlock","CrackA","CrackB","ShoulderShard",
                          "BackSeam0","BackSeam1","BackSeam2","NearSeam0","NearSeam1","NearSeam2"],
    "encounter_rift":[],
}
NOTES={
    "phaser":"Native Grunt joints and Eye stay live; integrated head horn and jaw replace duplicate stock paints, separate shoulder spikes/dorsal shard trio and small existing visual prop stay on their original mounts. Inspect head Eye overlap and phase/contact in native.",
    "rift_keeper":"Shield inset already painted in Slab; separate disk not duplicated. Eye, original Haft/MaulHead retained native by default. Optional maul split is visible review-only, must be independently accepted before choosing it. Shield guard cue, exact arch mounts and stock fallback remain.",
    "lesson_rift":"Root-only stationary three mounts, exact arch/pillar and shard bounds; left source canonicalized once at intake, hidden Body remains hidden, no limbs or locomotion. Actual thin aperture/scale/death/removal require native.",
    "herald_of_the_void":"Colossus host retained, separate four crystal shards/two glyph halves. Source torso crystal relief is painted surface, not extra joints. Keep native Eye/EyeB/CoreGlow, hidden scaffold, original damage/phase bounds. Spare shoulder held; no new joints. Inspect overlap and glyph orientation native.",
    "encounter_rift":"Root-only stationary three mounts, exact arch/pillar and shard bounds; left source canonicalized once at intake, hidden Body remains hidden, no limbs or locomotion. Original larger pink aperture and lifecycle remain distinct from Lesson Rift.",
}


def digest(data): return sha256(data).hexdigest()


def png_bytes(im):
    buf=BytesIO();im.save(buf,format="PNG",compress_level=9);return buf.getvalue()


def cut(atlas,entry):
    x,y,w,h=entry["cutout_rect_xywh"]
    if not (x>=0 and y>=0 and w>0 and h>0 and x+w<=atlas.width and y+h<=atlas.height):
        raise ValueError("Invalid archive cutout region")
    im=atlas.crop((x,y,x+w,y+h))
    original=im.transpose(Image.Transpose.FLIP_LEFT_RIGHT) if entry.get("flip_x_before_host",False) else im
    if digest(original.tobytes())!=entry["isolated_rgba_sha256"]:
        raise ValueError("Archive cutout bytes differ from exact source mask")
    return im


def fit(profile,root=ROOT,*,output=True):
    folder=root/"docs/visual/art_candidates/enemy"/profile/"r01"
    intake=json.loads((folder/"frontier_manifest.json").read_text())
    if intake["status"]!="HOLD_NATIVE_FIT" or intake["profile"]!=profile or not intake["not_runtime"] or digest((folder/"source.png").read_bytes())!=intake["source_sha256"]:
        raise ValueError("Unreviewed, wrong or changed source")
    contract_path=root/"docs/maintenance/W24_REMAINING_RIG_MOUNTS.json"
    if digest(contract_path.read_bytes())!=intake["contract_sha256"]:
        raise ValueError("Changed host contract")
    contract=json.loads(contract_path.read_text())["profiles"][profile]
    visible={p["name"]:p for p in contract["paintable"] if p["visible"] and p["visible_in_tree"]}
    if not set(LIVE[profile]+SUPPRESS[profile])<=set(visible):
        raise ValueError("Missing stock cue / duplicate paint")
    with Image.open(folder/"frontier_cutouts.png") as im:
        atlas=im.copy()
    if atlas.mode!="RGBA" or list(atlas.size)!=intake["cutout_atlas_size"] or digest(atlas.tobytes())!=intake["cutout_atlas_rgba_sha256"]:
        raise ValueError("Cutout sheet differs from reviewed archive")
    if len(intake["components"])!=intake["component_count"]:
        raise ValueError("Unaccounted archive cutout")
    width=768;gap=4;ppu=3
    if profile.endswith("_rift"):width=256
    x=y=gap;row_h=0;layers=[];parts={};registrations=[];held=[]
    optional={};optional_bytes=None
    for e in intake["components"]:
        im=cut(atlas,e)
        name=e["mount_proposal"]
        if name is None:
            held.append(e["component"])
            if profile=="rift_keeper" and e["component"]==4:
                # Component is one source prop. Split at its visible head/grip
                # seam, rotate to the native +Y head-down registration. This
                # optional proposal remains entirely outside default packing.
                split_y=82
                raw_parts=[("MaulHead",im.crop((0,0,im.width,split_y)),[-10,-7,20,14]),
                           ("Haft",im.crop((0,split_y,im.width,im.height)),[-3.0,-2,6.0,28.0])]
                preview=Image.new("RGBA",(128,128));ox=4
                for part,raw,bounds in raw_parts:
                    raw=raw.crop(raw.getbbox()).rotate(180)
                    w,h=(round(bounds[2]*ppu),round(bounds[3]*ppu))
                    pic=raw.resize((w,h),Image.Resampling.LANCZOS)
                    preview.paste(pic,(ox,4))
                    optional[part]={"status":"OPTIONAL_HOLD_NATIVE","source_component":4,"split_y":split_y,
                        "host_path":visible[part]["path"],"bounds":bounds,"preview_rect":[ox,4,w,h],
                        "source_split_rgba_sha256":digest(raw.tobytes())}
                    ox+=w+4
                optional_bytes=png_bytes(preview)
            continue
        if name in parts or name in LIVE[profile] or name in SUPPRESS[profile] or name not in visible or e["host_path"]!=visible[name]["path"]:
            raise ValueError("Ambiguous/forbidden proposed mount")
        if profile.endswith("_rift") and e["host_path"].startswith("Body"):
            raise ValueError("Root-only rift may not mount hidden limbs")
        angle=ANGLES.get(profile,{}).get(name,0)
        if angle:
            im=im.rotate(angle,Image.Resampling.BICUBIC,expand=True)
            im=im.crop(im.getbbox())
        bounds=BOUNDS.get(profile,{}).get(name,e["host_bounds_xywh"])
        left,top,w,h=bounds;wp,hp=round(w*ppu),round(h*ppu)
        if min(wp,hp)<=0 or wp+2*gap>width:
            raise ValueError("Invalid fitted rect")
        im=im.resize((wp,hp),Image.Resampling.LANCZOS)
        if x+wp+gap>width:
            x=gap;y+=row_h+gap;row_h=0
        layers.append((im,(x,y)));parts[name]=[x,y,wp,hp,left,top,w,h]
        registrations.append({"mount":name,"host_path":e["host_path"],"source_component":e["component"],
            "source_mask_sha256":e["isolated_rgba_sha256"],"already_canonical_left":bool(e.get("flip_x_before_host",False)),
            "rotation_ccw":angle,"stock_bounds":e["host_bounds_xywh"],"proposed_bounds":bounds})
        x+=wp+gap;row_h=max(row_h,hp)
    if len(parts)!=intake["proposed_mount_count"]:
        raise ValueError("Unexpected fitted mount count")
    height=y+row_h+gap
    preview=Image.new("RGBA",(width,height))
    for im,xy in layers:preview.paste(im,xy)
    encoded=png_bytes(preview)
    result={"status":"REVIEW_ONLY_NATIVE_REQUIRED","not_runtime":True,"profile":profile,"source_sha256":intake["source_sha256"],
        "archive_cutout_sha256":intake["cutout_atlas_rgba_sha256"],"source_scene":intake["host_scene"],
        "atlas_size":[width,height],"bake_scale":ppu,"parts":parts,"registrations":registrations,"preview_sha256":digest(encoded),
        "live_parts":LIVE[profile],"conditional_stock_paint":SUPPRESS[profile],"held_source_components":held,
        "optional_fit":optional,"optional_preview_sha256":digest(optional_bytes) if optional_bytes else None,
        "notes":NOTES[profile]}
    if output:
        (folder/"fit_preview.png").write_bytes(encoded)
        (folder/"fit_manifest.json").write_text(json.dumps(result,indent=2)+"\n")
        if optional_bytes is not None:(folder/"optional_maul_preview.png").write_bytes(optional_bytes)
    return result


if __name__=="__main__":
    p=ArgumentParser(description=__doc__)
    p.add_argument("profiles",nargs="+",choices=PROFILES)
    for n in p.parse_args().profiles:
        m=fit(n)
        print(n,len(m["parts"]),m["preview_sha256"],"held",m["held_source_components"])
