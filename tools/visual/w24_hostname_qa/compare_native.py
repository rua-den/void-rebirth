"""Exact same-mode native before/after qualification for W24 host names.
Only the documented dynamic EnemyPart paths and their wrapper segments may change.
This is not an R01 atlas qualification or performance test.
"""
import argparse
import hashlib
import json
import re
import struct
from pathlib import Path

# Ordered painted-node paths, checked against the real rig inventory by address.
ALLOWED = {'briar_hart': ['Body/Pelvis/Torso/Head/BriarHartHornLeft', 'Body/Pelvis/Torso/Head/BriarHartHornRight'],
 'caster': ['Body/Pelvis/Torso/Neck/Head/CasterRune/CasterRuneLeft',
            'Body/Pelvis/Torso/Neck/Head/CasterRune/CasterRuneRight'],
 'charger': ['Body/Pelvis/Torso/Head/ChargerLance',
             'Body/Pelvis/Torso/Head/ChargerCore',
             'Body/Pelvis/Torso/ChargerPiston',
             'Body/Pelvis/Torso/ChargerPiston/ChargerPistonCap',
             'Body/Pelvis/Torso/ChargerPiston/ChargerPistonRim'],
 'encounter_rift': ['EncounterRiftArch/EncounterRiftPillarLeft',
                    'EncounterRiftArch/EncounterRiftPillarRight',
                    'EncounterRiftShard'],
 'herald_of_the_void': ['Body/Pelvis/Torso/Head/HeraldRune/HeraldRuneLeft',
                        'Body/Pelvis/Torso/Head/HeraldRune/HeraldRuneRight',
                        'Body/Pelvis/Torso/HeraldShard0',
                        'Body/Pelvis/Torso/HeraldShard1',
                        'Body/Pelvis/Torso/HeraldShard2',
                        'Body/Pelvis/Torso/HeraldShard3'],
 'lesson_rift': ['LessonRiftArch/LessonRiftPillarLeft',
                 'LessonRiftArch/LessonRiftPillarRight',
                 'LessonRiftShard'],
 'phaser': ['Body/Pelvis/Torso/PhaserShard0',
            'Body/Pelvis/Torso/PhaserShard1',
            'Body/Pelvis/Torso/PhaserShard2'],
 'rift_keeper': ['Body/Pelvis/Torso/Head/RiftKeeperArch/RiftKeeperPillarLeft',
                 'Body/Pelvis/Torso/Head/RiftKeeperArch/RiftKeeperPillarRight'],
 'weeping_stag': ['Body/Pelvis/Torso/Shoulders/Head/WeepingStagHornLeft',
                  'Body/Pelvis/Torso/Shoulders/Head/WeepingStagHornRight']}

COUNT = 165
CELLS = 4
SAMPLES = (0,25,46,60,65,70,84,88,104,105,112,118,134,149,158,164)
AUTO = re.compile(r"@Node2D@\d+\Z")
HEX = re.compile(r"[0-9a-f]{64}\Z")

def compare_pose(a, b, profile, old_to_new, new_to_old):
    assert a[:16] == b[:16] and a[17:] == b[17:], "non-path pose/clock/feet/guard drift"
    assert a[2] == b[2] == profile
    assert len(a[16]) == len(b[16]), "paint traversal count changed"
    assert len({x[0] for x in a[16]}) == len(a[16])
    assert len({x[0] for x in b[16]}) == len(b[16])
    changed = []
    for old, new in zip(a[16], b[16]):
        assert old[1:] == new[1:], (profile, old[0], new[0], "transform/order changed")
        if old[0] == new[0]:
            continue
        changed.append(new[0])
        parts_a, parts_b = old[0].split("/"), new[0].split("/")
        assert len(parts_a) == len(parts_b), "changed hierarchy depth"
        assert new[0] in ALLOWED[profile], ("unapproved named part", new[0])
        for i, (left, right) in enumerate(zip(parts_a, parts_b)):
            if left == right:
                continue
            assert AUTO.fullmatch(left), ("changed existing semantic joint", left, right)
            assert not AUTO.fullmatch(right), ("name is not stable", right)
            prefix_a, prefix_b = "/".join(parts_a[:i+1]), "/".join(parts_b[:i+1])
            assert old_to_new.setdefault(prefix_a,prefix_b) == prefix_b, "one old node mapped twice"
            assert new_to_old.setdefault(prefix_b,prefix_a) == prefix_a, "two old nodes aliased"
    assert changed == ALLOWED[profile], ("unexpected rename order/coverage", changed, ALLOWED[profile])

def rows(p):
    return [json.loads(line) for line in p.read_text().splitlines()]

def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()

def compare_mode(base, candidate, profile):
    a,b = rows(base/"motion.jsonl"),rows(candidate/"motion.jsonl")
    assert len(a)==len(b)==COUNT*CELLS
    maps = [({}, {}) for _ in range(CELLS)]
    for i, (left,right) in enumerate(zip(a,b)):
        frame, cell = divmod(i,CELLS)
        assert left[:3] == right[:3] == [frame,cell,profile]
        compare_pose(left,right,profile,*maps[cell])
    assert len({len(left) for left,_ in maps}) == 1
    old_regions,new_regions = rows(base/"regions.jsonl"),rows(candidate/"regions.jsonl")
    assert len(old_regions) == len(new_regions) == COUNT
    for i,(left,right) in enumerate(zip(old_regions,new_regions)):
        assert left == right and left[0]==i and len(left[1])==CELLS
        assert all(HEX.fullmatch(x) for x in left[1])
    png_names=[f"{i:05d}.png" for i in SAMPLES]
    assert sorted(p.name for p in base.glob("*.png"))==sorted(p.name for p in candidate.glob("*.png"))==png_names
    for name in png_names:
        x,y=(base/name).read_bytes(),(candidate/name).read_bytes()
        assert x[:8] == y[:8] == b"\x89PNG\r\n\x1a\n"
        assert struct.unpack(">II",x[16:24])==(1920,1080)
        assert x == y, ("full framebuffer PNG drift",name)
    return dict(motion_rows=len(a), matched_crop_hashes=COUNT*CELLS,
                matched_full_pngs=len(png_names), region_sha256=sha(base/"regions.jsonl"),
                maps=[dict(sorted(m[0].items())) for m in maps])

def main():
    p=argparse.ArgumentParser()
    p.add_argument("root",type=Path)
    p.add_argument("profile",choices=ALLOWED)
    args=p.parse_args()
    proof={mode:compare_mode(args.root/"baseline"/mode,args.root/"candidate"/mode,args.profile)
           for mode in ("stock","clarity")}
    print(json.dumps({"profile":args.profile,"verdict":"PASS_NAMING_ONLY","modes":proof},sort_keys=True))

if __name__=="__main__":
    main()
