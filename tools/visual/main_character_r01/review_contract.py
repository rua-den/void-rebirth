"""Exact source-pinned receipt checks; a real framebuffer is not art approval."""
TRIAL = ("sword", "slingshot", "wand", "gloves", "dagger")
RANK = ("saber", "hammer", "claws", "knuckle_dusters", "crossbow", "bow",
        "dual_blades", "rod", "spellbook", "curved_sword")
RANGED = {"slingshot","crossbow","bow","wand","rod","spellbook"}
WEAR = {"helmet","chest","pants","gloves","boots"}
GEAR = WEAR | {"weapon","necklace","ring"}
BODY = "res://game/presentation/characters/live/live_equipment_rig.gd"
POSE_STAGES = {"bare","partial","full-right","full-left","full-right-run","full-left-run",
               "cold-reload","chest-removed","all-wearables-removed"}
WORN = {stage: GEAR for stage in POSE_STAGES}
WORN.update(bare={"weapon"},partial={"weapon","chest"},
            **{"chest-removed":GEAR-{"chest"}, "all-wearables-removed":{"weapon"}})
NOT_OBSERVED_REASON = "No qualifying gait weight in natural ranged route"

def matrix():
    return [(f, 1) for f in TRIAL] + [(f, t) for t in (2, 3) for f in TRIAL + RANK]

def _nodes(observed, expected):
    assert len(observed)==len(expected)
    for row, part in zip(observed,expected):
        assert all(row.get(k)==v for k,v in part.items()), (row,part)

def _event(row, family, kind, allowed_actions):
    e=row["event"]
    assert e["family"]==family and e["type"]==kind and e["actor"]==row["actor_id"]
    assert e["generation"]==row["generation"] and e["attempt"]==row["attempt"]
    assert e["tick"]==row["tick"] and e["tick"]>0 and e["id"]>0 and e["sequence"]>0 and e["action"] in allowed_actions
    assert (e["damage"]>0 if kind=="attack_hit" else e["damage"]==0)

def _ranged_chronology(rows):
    # A first projectile contact cannot precede the first emitted release.
    # Same-tick collision is valid; different accepted flights need not share
    # a sequence or action ID.
    assert 0 < rows["actual-release"]["tick"] <= rows["actual-contact"]["tick"]

def _png(path, digest):
    import hashlib
    from PIL import Image
    assert hashlib.sha256(path.read_bytes()).hexdigest()==digest
    with Image.open(path) as image:
        assert image.format=="PNG" and image.size==(1920,1080) and image.mode in {"RGB","RGBA"}
        image.verify()
    with Image.open(path) as image:
        image.load() # Require decompressed pixel data, not merely valid IHDR/CRC.
        assert any(lo!=hi for lo,hi in image.convert("RGB").getextrema())

def validate_receipt(path, family, tier, mode="NATIVE", *, expected_commit, expected_tree,
                     registry, candidate_manifest=None, candidate_manifest_sha=None):
    """Compare evidence with separate, pinned actual Godot registry projection."""
    import json, math, re
    from pathlib import Path
    if not __debug__:
        raise RuntimeError("Receipt validation must not run with assertions disabled")
    root=Path(path)
    receipt=json.loads((root/"evidence.json").read_text())
    assert all(re.fullmatch("[0-9a-f]{40}",s) for s in (expected_commit,expected_tree))
    assert (receipt["source_commit"],receipt["source_tree"])==(expected_commit,expected_tree)
    assert (registry["source_commit"],registry["source_tree"])==(expected_commit,expected_tree)
    assert (family,tier) in matrix() and (receipt["family"],receipt["tier"],receipt["mode"])==(family,tier,mode)
    assert mode in {"NATIVE","LOGIC_ONLY"} and receipt["engine"].startswith("4.8-stable")
    assert set(registry["entries"])=={f"{f}-t{t}" for f,t in matrix()}
    expected=registry["entries"][f"{family}-t{tier}"]
    rows={r["stage"]:r for r in receipt["rows"]}
    stages=POSE_STAGES|{"actual-idle","actual-run","actual-contact"}
    if family in RANGED: stages.add("actual-release")
    assert set(rows)==stages and len(rows)==len(receipt["rows"])
    if family in RANGED: _ranged_chronology(rows)
    assert rows["full-right"]["equipment"]==rows["cold-reload"]["equipment"]
    full=rows["full-right"]["equipment"]
    assert set(full)==GEAR and len({r["item_instance_id"] for r in full.values()})==8
    live_id=rows["actual-idle"]["actor_id"]
    live_gen=rows["actual-idle"]["generation"]
    live_attempt=rows["actual-idle"]["attempt"]
    assert all(type(v) is int and v>0 for v in (live_id,live_gen,live_attempt))
    names=set()
    for stage,r in rows.items():
        is_pose=stage in POSE_STAGES
        if r["kind"]=="NOT_OBSERVED":
            assert family in RANGED and stage=="actual-run" and r["reason"]==NOT_OBSERVED_REASON
            assert type(r["tick"]) is int and r["tick"]>=600 and "sha256" not in r
            continue
        assert r["kind"]==("PRESENTATION_ONLY" if is_pose else "ACTUAL_GAME")
        assert r["body_script"]==BODY and r["facing"] in {-1,1} and r["motion"]
        assert isinstance(r["run_weight"],(int,float)) and math.isfinite(r["run_weight"]) and 0<=r["run_weight"]<=1
        if is_pose:
            assert r["facing"]==(-1 if stage.startswith("full-left") else 1)
            assert (r["run_weight"]>0.5 if stage.endswith("-run") else r["pose"]==0 and r["run_weight"]<0.3)
        else:
            assert (r["actor_id"],r["generation"],r["attempt"])==(live_id,live_gen,live_attempt)
            assert type(r["tick"]) is int and r["tick"]>=0
            if stage=="actual-idle": assert r["pose"]==0 and "event" not in r
            if stage=="actual-run": assert r["run_weight"]>0.5 and "event" not in r
            if stage=="actual-contact": _event(r,family,"attack_hit",expected["actions"])
            if stage=="actual-release": _event(r,family,"projectile_released",expected["actions"])
        slots=WORN[stage] if is_pose else GEAR
        assert set(r["equipment"])==slots
        for slot in slots:
            item=r["equipment"][slot]
            assert item==full[slot] and item["template_id"]==expected["templates"][slot]
            assert item["slot_id"]==slot and item["tier"]==tier and item["weapon_family"]==(family if slot=="weapon" else "")
        assert set(r["wear_nodes"])==slots&WEAR
        for slot in slots&WEAR:
            _nodes(r["wear_nodes"][slot],expected["wear_nodes"][slot])
        _nodes(r["weapon_nodes"],expected["weapon_nodes"])
        assert all(n["visible"] is True for n in r["weapon_nodes"])
        if candidate_manifest is None:
            assert "candidate" not in r
        else:
            c=r["candidate"]
            assert c["scope"]=="REVIEW_ONLY_TEMPORARY_MOUNT_OVERRIDE" and c["manifest_sha256"]==candidate_manifest_sha
            assert c["atlas_sha256"]==candidate_manifest["source_atlas_sha256"]
            want=[p for p in candidate_manifest["parts"] if p["slot"] in slots]
            assert len(c["mounts"])==len(want)
            for got,p in zip(c["mounts"],want):
                assert (got["id"],got["slot"],got["mount"])==(p["id"],p["slot"],p["mount"])
                assert got["region_pixels"]==p["region"] and got["visible"] is True
            assert c["restored"] is True
        if mode=="LOGIC_ONLY":
            assert "sha256" not in r
        else:
            p=root/(stage+".png")
            _png(p,r["sha256"])
            names.add(p.name)
    assert names=={p.name for p in root.glob("*.png")}
    return rows

if __name__=="__main__":
    for family,tier in matrix():
        print(family,tier)
