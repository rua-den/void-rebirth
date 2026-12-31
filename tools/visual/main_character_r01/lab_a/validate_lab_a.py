"""Strict one-kit Lab A receipt validation. No runtime or compact-B admission."""
import hashlib
import json
from pathlib import Path
import sys

sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from review_contract import _png, _event

WEAR={"helmet","chest","pants","gloves","boots"}
BASE_STAGES={
    "bare","partial","full-right","full-left","full-right-run","full-left-run",
    "cold-reload","chest-removed","all-wearables-removed","boots-removed",
    "mixed-tier1-boots","full-right-reference-032","full-left-reference-032",
    "actual-idle","actual-run","actual-contact","actual-recovery",
}
STAGES=BASE_STAGES|{f"full-{side}-run-phase-{i:02d}" for side in ("left","right") for i in range(12)}
PARITY={"all_15_bones","all_17_mounts","actual_solved_pose","same_both_hands",
        "same_sprite_texture_region_offset_basis_filter","same_tip","same_trail_118_62"}

def digest(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()

def load_pinned(manifest,atlas,manifest_sha,atlas_sha,atlas_key):
    assert digest(manifest)==manifest_sha and digest(atlas)==atlas_sha
    data=json.loads(Path(manifest).read_text())
    assert data[atlas_key]==atlas_sha
    return data

def validate_pair(control,candidate,*,commit,tree,fit,guard,pins,mode):
    """Require exact stock-control parity and separate scoped Lab A proof."""
    import re, math
    assert __debug__ and mode in {"NATIVE","LOGIC_ONLY"}
    assert all(re.fullmatch(r"[0-9a-f]{40}",x) for x in (commit,tree))
    assert all(re.fullmatch(r"[0-9a-f]{64}",x) for x in pins.values())
    roots=[Path(control),Path(candidate)]
    tables=[]
    for root in roots:
        data=json.loads((root/"evidence.json").read_text())
        assert (data["source_commit"],data["source_tree"],data["family"],data["tier"],data["mode"])==(commit,tree,"sword",2,mode)
        rows={r["stage"]:r for r in data["rows"]}
        assert len(rows)==len(data["rows"])==41 and set(rows)==STAGES
        pngs=set()
        for stage,r in rows.items():
            assert r["kind"]==("ACTUAL_GAME" if stage.startswith("actual-") else "PRESENTATION_ONLY")
            if mode=="NATIVE":
                p=root/(stage+".png")
                _png(p,r["sha256"])
                pngs.add(p.name)
            else: assert "sha256" not in r
        assert pngs=={p.name for p in root.glob("*.png")}
        tables.append(rows)
    c,a=tables
    # These fixed-tick receipts explicitly promise byte-for-byte authority parity.
    auth_c=(roots[0]/"authority.json").read_bytes()
    auth_raw=(roots[1]/"authority.json").read_bytes()
    assert auth_c==auth_raw
    auth_a=json.loads(auth_raw)
    assert len(auth_a["receipts"])>=1 and auth_a["ticks"]
    ticks=auth_a["ticks"]
    assert [t[0] for t in ticks]==list(range(ticks[0][0],ticks[-1][0]+1))
    _event(a["actual-contact"],"sword","attack_hit",{"w1_sword_normal","w1_sword_active"})
    hit=a["actual-contact"]["event"]
    # SimEvent event_id must identify one actual emitted event in this attempt.
    matches=[(t[0],e) for t in ticks for e in t[2]
             if e[0]==hit["attempt"] and e[2]==hit["id"]]
    assert len(matches)==1
    tick,event=matches[0]
    assert tick==event[3]==hit["tick"] and event[4]=="attack_hit"
    assert event[5]==[hit["generation"],hit["actor"]] and event[6][1]>0
    assert event[8]==hit["damage"] and event[13]==hit["sequence"]
    assert event[15]==hit["action"] and event[16]==hit["family"]=="sword"
    assert a["actual-recovery"]["tick"]>a["actual-contact"]["tick"] and "event" not in a["actual-recovery"]
    assert a["full-right"]["equipment"]==a["cold-reload"]["equipment"]
    assert "boots" not in a["boots-removed"]["equipment"]
    assert a["mixed-tier1-boots"]["equipment"]["boots"]["tier"]==1
    assert set(a["all-wearables-removed"]["equipment"])=={"weapon"}
    assert a["full-right-reference-032"]["stock_display_scale"]==a["full-left-reference-032"]["stock_display_scale"]==1.6
    assert a["full-right-reference-032"]["reference_scale"]==a["full-left-reference-032"]["reference_scale"]==.32
    feet=planted=0
    issues=[]
    for stage in sorted(STAGES):
        stock,lab=c[stage],a[stage]
        assert all(stock[k]==lab[k] for k in ("kind","equipment","stock_pose","stock_height","stock_display_scale","motion")),stage
        if stage.startswith("actual-"): assert stock["tick"]==lab["tick"],stage
        if stage=="actual-contact": assert stock["event"]==lab["event"]
        assert stock["lab_a"]["scope"]=="STOCK_CONTROL_SAME_FIXTURE"
        l=lab["lab_a"]
        assert l["scope"]==("NATIVE_REVIEW_ONLY_STOCK_GEOMETRY" if mode=="NATIVE" else "LOGIC_ONLY_REVIEW_STOCK_GEOMETRY")
        assert l["stock_geometry"] and l["stock_body_hidden"] and l["candidate_visible"] and l["restored"]
        assert l["stock_height"]==lab["stock_height"] and l["stock_display_scale"]==lab["stock_display_scale"]
        assert set(l["parity"])==PARITY and all(v is True for v in l["parity"].values())
        assert all(l[k]==v for k,v in pins.items())
        actual=lab["equipment"]
        expected={s for s in WEAR if s in actual and actual[s]["tier"]==2}
        evidence=l["candidate"]
        assert set(evidence["active_slots"])==expected
        assert set(evidence["art_parts"])=={p["id"] for p in fit["parts"] if p["slot"] in expected}
        assert set(evidence["guard_parts"])=={p["id"] for p in guard["guard_parts"] if p["slot"] in expected}
        assert set(evidence["feet"])=={"l","r"}
        for side,f in evidence["feet"].items():
            assert type(f["cap_mask_enabled"]) is bool and f["cap_mask_enabled"]==("boots" in expected)
            if not f["cap_mask_enabled"]: continue
            feet+=1
            assert f["projected_heel_toe_overlap"]>0 and f["projected_contiguous_clothing_chain"] is True
            assert f["projected_boot_greave_overlap"]>0 or (f["projected_boot_lining_overlap"]>0 and f["projected_greave_lining_overlap"]>0)
            assert f["distal_stock_paint"].startswith("SUPPRESSED_BY_CLIPPED_FILL_AND_RIM")
            assert f["sole_max_y"]<=1e-6
            for role in ("heel","toe"):
                q=f[role]
                assert math.isfinite(q["sole_y"]) and abs(q["horizontal_registration"])<=1.0 and abs(q["vertical_correction"])<=2.0
                if q["planted"]:
                    planted+=1
                    assert abs(q["sole_y"])<=1 and q["support_x_error"] is not None and q["support_x_error"]<=2.0
                assert q["sole_y"]<=1e-6
            if f["projected_boot_greave_overlap"]==0:
                issues.append({"stage":stage,"side":side,"status":"LINING_BRIDGES_HARD_PLATES","native_visual":"REVIEW_REQUIRED"})
    assert feet>0 and planted>0
    return {"status":"STRUCTURAL_REVIEW_PASS","mode":mode,"stages":len(STAGES),"authority_ticks":len(ticks),
            "actual_reward_receipts":len(auth_a["receipts"]),"equipped_foot_instances":feet,"planted_plates":planted,
            "projected_clothing_bridge_cases":issues,
            "source_alpha":"PROJECTED_LOGICAL_PIXEL_DIAGNOSTIC_NOT_FRAMEBUFFER_MASK_PROOF",
            "native_visual":"PENDING_REVIEW","compact_B":"HOLD","runtime_admission":"NONE"}
