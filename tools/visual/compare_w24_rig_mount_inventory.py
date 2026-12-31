"""Prove that only the authorized dynamic mount names changed in the host inventory.

The old engine-generated names contain instance counters; use the ordered child
address as a correspondence, not a global regex removal of paths. All other
captured fields must be equal. The output records the observed full old/new
paths and the current source-independent paintable host map.
"""
import argparse
import json
from pathlib import Path

EXPECTED = {
    "charger": ["ChargerLance", "ChargerCore", "ChargerPiston", "ChargerPistonCap", "ChargerPistonRim"],
    "caster": ["CasterRune", "CasterRuneLeft", "CasterRuneRight"],
    "briar_hart": ["BriarHartHornLeft", "BriarHartHornRight"],
    "weeping_stag": ["WeepingStagHornLeft", "WeepingStagHornRight"],
    "phaser": ["PhaserShard0", "PhaserShard1", "PhaserShard2"],
    "rift_keeper": ["RiftKeeperArch", "RiftKeeperPillarLeft", "RiftKeeperPillarRight"],
    "herald_of_the_void": ["HeraldRune", "HeraldRuneLeft", "HeraldRuneRight", "HeraldShard0", "HeraldShard1", "HeraldShard2", "HeraldShard3"],
    "lesson_rift": ["LessonRiftArch", "LessonRiftPillarLeft", "LessonRiftPillarRight", "LessonRiftShard"],
    "encounter_rift": ["EncounterRiftArch", "EncounterRiftPillarLeft", "EncounterRiftPillarRight", "EncounterRiftShard"],
}
PATH_FIELDS = {"name", "path", "parent_path"}


def compare(before, after):
    assert before.keys() == after.keys() == EXPECTED.keys(), "wrong profile roster"
    result = {}
    for profile, old in before.items():
        new = after[profile]
        assert {k: v for k, v in old.items() if k != "nodes"} == {k: v for k, v in new.items() if k != "nodes"}, profile
        assert len(old["nodes"]) == len(new["nodes"]), profile
        old_to_new = {".": "."}
        observed = []
        paintable = []
        changed = []
        for a, b in zip(old["nodes"], new["nodes"]):
            # Ordered address comparison additionally fixes sibling order and exact correspondence.
            assert {k: v for k, v in a.items() if k not in PATH_FIELDS} == {k: v for k, v in b.items() if k not in PATH_FIELDS}, (profile, a["path"], b["path"])
            assert old_to_new[a["parent_path"]] == b["parent_path"], (profile, a["path"], "parent")
            if a["name"] != b["name"]:
                assert a["dynamic"] and a["name"].startswith("@Node2D@"), (profile, a["path"], "not an unnamed attachment")
                assert b["name"] in EXPECTED[profile], (profile, b["name"], "unexpected name")
                changed.append(b["name"])
                observed.append({"address": b["address"], "old_path": a["path"], "new_path": b["path"], "paintable": b.get("paintable", False)})
            assert b["path"] == (b["name"] if b["parent_path"] == "." else b["parent_path"] + "/" + b["name"]), (profile, b["path"])
            old_to_new[a["path"]] = b["path"]
            if b.get("paintable"):
                # Keep host geometry and bounds, not baked texture rectangles or simulated source art.
                keys = ("address", "path", "name", "parent_path", "dynamic", "shape", "visible", "visible_in_tree", "in_silhouette", "enrage_only", "tone_exempt", "local_transform", "host_transform", "bounds_points", "radius", "width")
                paintable.append({key: b[key] for key in keys})
        assert sorted(changed) == sorted(EXPECTED[profile]), (profile, changed)
        for item in observed:
            if item["paintable"]:
                key = item["new_path"].split("/")[-1]
                assert sum(p["name"] == key for p in paintable) == 1, (profile, key, "ambiguous paintable name")
        result[profile] = {"host_scene": new["host_scene"], "exact_profile": new["exact_profile"], "foot_nodes": new["foot_nodes"], "node_count": len(new["nodes"]), "rename_correspondence": observed, "paintable": paintable}
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    result = compare(json.loads(args.before.read_text())["profiles"], json.loads(args.after.read_text())["profiles"])
    record = {"schema_version": 1, "purpose": "Existing stock-rig local bounds and exact rename correspondence. No runtime atlas, no source pixel contours.", "baseline_sha": "e0368f3aee934efcdffacf80011b4897797efd73", "profiles": result}
    args.output.write_text(json.dumps(record, separators=(",", ":"), sort_keys=True) + "\n")
    print("W24 mount parity PASS", len(result), sum(r["node_count"] for r in result.values()), sum(len(r["rename_correspondence"]) for r in result.values()))


if __name__ == "__main__":
    main()
