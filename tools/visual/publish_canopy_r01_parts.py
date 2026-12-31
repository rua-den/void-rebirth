#!/usr/bin/env python3
"""Produce the selected exact Canopy candidate paint files on the existing named host mounts."""
from hashlib import sha256
import json
from pathlib import Path
from shutil import copyfile

ROOT=Path(__file__).resolve().parents[2]
SELECTION={"caster":("r02","bca4d7d113332429da89149404e0df76ee76155718f60de5e1b18e949661b074"),
           "briar_hart":("r01","9a1e6260bbb3b70b1d22bbf56de56b3f7e83127909a69713b0a9c327586ab841"),
           "weeping_stag":("r01","02c0bd6013e52bdf1c88345b7201e93204589a92ce4e157abc3dfbee4eac0964")}


def main():
    for profile,(revision,digest) in SELECTION.items():
        folder=ROOT/"docs/visual/art_candidates/enemy"/profile/revision
        layout=json.loads((folder/"layout.json").read_text())
        manifest=json.loads((folder/"fit_manifest.json").read_text())
        if (sha256((folder/"source.png").read_bytes()).hexdigest()!=digest or manifest["source_sha256"]!=digest
                or layout["source_sha256"]!=digest or manifest["profile"]!=profile or manifest["status"]!="REVIEW_ONLY"
                or manifest["source_scene"]!=layout["host_scene"]):
            raise ValueError(f"Unapproved or mismatched source revision: {profile}")
        preview=folder/"fit_preview.png"
        if sha256(preview.read_bytes()).hexdigest()!=manifest["preview_sha256"]:
            raise ValueError(f"Preview checksum mismatch: {profile}")
        if set(manifest["parts"])!={x["name"] for x in layout["components"] if not x["review_only"]}:
            raise ValueError(f"Mount roster mismatch: {profile}")
        dest=ROOT/"assets/characters"/f"{profile}_part_atlas"
        dest.mkdir(parents=True,exist_ok=True)
        copyfile(preview,dest/f"{profile}_parts.png")
        rows=",\n".join(f'"{name}": [{", ".join(map(str,values))}]' for name,values in manifest["parts"].items())
        w,h=manifest["atlas_size"]
        (dest/"manifest.tres").write_text(f'''[gd_resource type="Resource" format=3]

[ext_resource type="Script" path="res://game/presentation/enemies/rig/grunt_part_atlas_manifest.gd" id="1_manifest"]

[resource]
script = ExtResource("1_manifest")
version = 1
source_scene = "{manifest["source_scene"]}"
bake_scale = {manifest["bake_scale"]}
atlas_size = Vector2i({w}, {h})
parts = {{
{rows}
}}
''')
        print(profile,revision,sha256(preview.read_bytes()).hexdigest(),len(manifest["parts"]))


if __name__=="__main__":
    main()
