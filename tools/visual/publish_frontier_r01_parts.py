#!/usr/bin/env python3
"""Produce the five exact source-fitted Frontier atlases without changing host rigs."""
from hashlib import sha256
import json
from pathlib import Path
from shutil import copyfile

ROOT=Path(__file__).resolve().parents[2]
SELECTION={
    "phaser":("164e26e765c60f8bfedd30c33ace0054a64f91cb3b5b1ba61beef9747417cb2e","2b90c5ec3a0c39d3fbaee64b6b4ac778c22d30a9f96907b512198c94732d63cc",22),
    "rift_keeper":("d32a6e1bcf5912bd1fdb85b7df78ec6a23818692baa2004edd48ccac10ae86c7","81efe1fd01ac3036f9992d88e14c9e30c51fe85f99048f036a410dd1212a9694",17),
    "lesson_rift":("4f297ee28493043fcd7f8557fe6df9d4c34ebdc74d7c0c32e7b53c6df3ae33c4","b3819ec3a4add4be2ffcd47766055fea6c9c6e2cb16baa33e15625c0f6ffb683",3),
    "herald_of_the_void":("533fd97fdda9cb95640801a388c88890788c83619364e476f806e19cd4aa9f1d","3daed5f165502d239baf3fd280173cda3b28407445fc2b3420f9ac51d6c75007",22),
    "encounter_rift":("ad7d87df5db8872641d4b14877d6bcdd620354aae14f568b4493bab88d110989","f6f2c2d40e7a588d95b0efc3a34bdc0a0a5a45710bd2f492f3d8ee1483c55b39",3),
}


def main():
    for profile,(source_sha,atlas_sha,count) in SELECTION.items():
        folder=ROOT/"docs/visual/art_candidates/enemy"/profile/"r01"
        m=json.loads((folder/"fit_manifest.json").read_text())
        preview=folder/"fit_preview.png"
        if (m["profile"]!=profile or m["status"]!="REVIEW_ONLY_NATIVE_REQUIRED"
                or m["source_sha256"]!=source_sha or sha256((folder/"source.png").read_bytes()).hexdigest()!=source_sha
                or m["preview_sha256"]!=atlas_sha or sha256(preview.read_bytes()).hexdigest()!=atlas_sha
                or len(m["parts"])!=count or set(m["parts"])!={p["mount"] for p in m["registrations"]}
                or set(m["parts"])&set(m["live_parts"]+m["conditional_stock_paint"])):
            raise ValueError(f"Wrong source/mount revision: {profile}")
        if profile.endswith("_rift") and any(r["host_path"].startswith("Body") for r in m["registrations"]):
            raise ValueError("Stationary portals cannot mount the hidden body")
        if profile=="rift_keeper" and set(m["parts"])&{"Haft","MaulHead","Boss"}:
            raise ValueError("Optional maul/disc remain held")
        dest=ROOT/"assets/characters"/f"{profile}_part_atlas"
        dest.mkdir(parents=True,exist_ok=True)
        copyfile(preview,dest/f"{profile}_parts.png")
        rows=",\n".join(f'"{name}": [{", ".join(map(str,values))}]' for name,values in m["parts"].items())
        w,h=m["atlas_size"]
        (dest/"manifest.tres").write_text(f'''[gd_resource type="Resource" format=3]

[ext_resource type="Script" path="res://game/presentation/enemies/rig/grunt_part_atlas_manifest.gd" id="1_manifest"]

[resource]
script = ExtResource("1_manifest")
version = 1
source_scene = "{m["source_scene"]}"
bake_scale = {m["bake_scale"]}
atlas_size = Vector2i({w}, {h})
parts = {{
{rows}
}}
''')
        print(profile,len(m["parts"]),atlas_sha)


if __name__=="__main__":
    main()
