"""Freeze a candidate plan from reviewed actual final-main evidence; never launches gameplay."""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path
import platform
import re
import subprocess
import uuid

import validate as v

# Historical route hypotheses, qualified only on fresh fixed scouts at final main33.
# tuple: area, wave, level, strength %, required exact IDs
ROUTES = (
    (1,30,10,50,"hollow_warden grunt swarmer"),
    (2,21,18,0,"mire_matron spitter"),
    (3,21,29,50,"quarry_colossus shieldbearer"),
    (4,10,80,45,"coal_warden"),
    (4,14,80,50,"splitter splitter_child cinder_bomber ash_caller"),
    (4,21,80,45,"ember_khan"),
    (5,10,80,45,"drowned_prior"),
    (5,14,80,45,"bell_ringer totem undertow"),
    (5,21,80,45,"abbess_of_tides"),
    (6,10,80,45,"iron_bailiff"),
    (6,14,80,45,"brute charger riveter vent_keeper turret"),
    (6,21,80,65,"gearwright"),
    (7,10,80,45,"briar_hart caster"),
    (7,21,80,45,"weeping_stag"),
    (8,10,80,45,"rift_keeper lesson_rift phaser"),
    (8,21,80,45,"herald_of_the_void encounter_rift"),
)
TARGET_MARGIN=30
MINTICKS=3
MINARM=10
SAMPLE_FRAMES=(0,25,46,60,65,70,84,88,104,105,112,118,134,149,158,164)
IDENTITY=("source_commit","source_tree","probe_sha256","engine_sha256","engine_version")


def cases():
    for area,wave,level,strength,ids in ROUTES:
        yield dict(id=f"a{area:02}-w{wave:02}",area=f"area_{area:02}",wave=wave,
                   level=level,strength_percent=strength,seed=11,required_profiles=ids.split())


def host_identity():
    cpu=platform.processor()
    if Path("/proc/cpuinfo").is_file():
        cpu=next((x.split(":",1)[1].strip() for x in Path("/proc/cpuinfo").read_text().splitlines()
                  if x.startswith("model name") and ":" in x),cpu)
    h=dict(os=platform.platform(),arch=platform.machine(),cpu=cpu or "unknown",cpu_count=os.cpu_count() or 1)
    v.require(h["cpu"]!="unknown","host CPU unknown")
    return h


def check_source(repo,engine):
    v.check_registry(repo)
    sha=v.git(repo,"rev-parse","HEAD");tree=v.git(repo,"rev-parse","HEAD^{tree}")
    v.require(sha==v.git(repo,"rev-parse","refs/remotes/origin/main"),"checkout is not fetched final main")
    v.require(not v.git(repo,"status","--porcelain","--untracked-files=no"),"tracked checkout dirty")
    v.require(engine.is_file(),"engine missing")
    version=subprocess.check_output([str(engine),"--version"],text=True).strip()
    v.require(version==v.ENGINE,"wrong pinned engine")
    return dict(source_commit=sha,source_tree=tree,probe_sha256=v.sha256(repo/v.PROBE),
                engine_version=version,engine_sha256=v.sha256(engine))


def assert_identity(record,identity):
    for k in IDENTITY:
        v.require(record.get(k)==identity[k],"evidence identity mismatch: "+k)


def require_review(row):
    v.require(row.get("reviewed") is True and isinstance(row.get("reviewer"),str) and row["reviewer"].strip()
              and isinstance(row.get("review_ref"),str) and row["review_ref"].strip(),"independent review attestation required")


def stage_paths():
    root=["source.txt","metrics.json","stock.log","clarity.log"]
    for mode in ("stock","clarity"):
        root.extend(f"{mode}/{f}" for f in ("motion.jsonl","regions.jsonl","SHA256SUMS"))
        root.extend(f"{mode}/{n:05}.png" for n in SAMPLE_FRAMES)
    return root


def stage_entries(repo,evidence,records,identity):
    v.require(isinstance(records,dict) and set(records)==v.PROFILES,"all 33 exact stage attestations required")
    entries={}; used=set()
    for profile,row in records.items():
        require_review(row)
        directory=row["directory"]
        d=v.inside(evidence,directory)
        v.require(d not in used,"shared stage evidence directory")
        used.add(d)
        # Retain the actual GitHub run metadata, not a manually invented run number.
        metadata=v.inside(evidence,row["workflow_receipt"])
        v.require(v.sha256(metadata)==row["workflow_receipt_sha256"],"workflow receipt digest mismatch")
        run=v.read(metadata)
        v.require(v.integer(run.get("id"),1) and run.get("head_sha")==identity["source_commit"]
            and run.get("status")=="completed" and run.get("conclusion")=="success"
            and str(run.get("path","")).split("@")[0].endswith("r01-part-atlas-evidence.yml"),
            "wrong final-main successful stage workflow receipt")
        v.require(row.get("workflow_run_id")==run["id"],"stage run identity mismatch")
        v.require(v.inside(d,"source.txt").read_text().split()==[identity["source_commit"],identity["source_tree"]],
                  "stage evidence not captured on final main")
        files={name:v.sha256(v.inside(d,name)) for name in stage_paths()}
        entries[profile]=dict(directory=directory,workflow_run_id=run["id"],reviewed=True,
                              atlas_files={name:v.sha256(v.inside(repo,name)) for name in v.atlas_paths(profile)},
                              files=files)
    return entries


def reviewed_renderer(evidence,record,identity,host):
    require_review(record)
    path=v.inside(evidence,record["receipt"])
    v.require(v.sha256(path)==record["sha256"],"renderer receipt digest mismatch")
    data=v.read(path);assert_identity(data,identity)
    v.require(data.get("host")==host and data.get("host_sha256")==v.digest_json(host),"renderer receipt host differs")
    v.require(isinstance(data.get("display"),str) and data["display"].lower()=="x11" and data.get("render_method")=="gl_compatibility"
              and data.get("window")==[1920,1080] and data.get("fps_cap")==60 and data.get("vsync")==0
              and type(data.get("cache")) is bool,"renderer receipt settings mismatch")
    fields=("renderer","renderer_vendor","renderer_api_version")
    v.require(all(isinstance(data.get(k),str) and data[k].strip() for k in fields),"missing actual native renderer")
    return {k:data[k] for k in (*fields,"window","fps_cap","vsync","cache","render_method")}


def scout(folder,case,mode,identity,host):
    meta=v.read(v.inside(folder,"scout.json"));assert_identity(meta,identity);require_review(meta)
    v.require(meta.get("kind")=="native_fixed_scout" and type(meta.get("exit_code")) is int and meta["exit_code"]==0
        and meta.get("host")==host and meta.get("host_sha256")==v.digest_json(host)
        and meta.get("flags")==v.flags(case,mode,"fixed"),"wrong fixed scout provenance")
    actual_required=set(v.FIXED_FILES)
    final_wave=30 if case["area"]=="area_01" else 21
    if case["wave"]==final_wave: actual_required.add("boss-state.jsonl")
    v.require(set(meta.get("files",{}))==actual_required,"scout artifact inventory mismatch")
    v.verify_hashes(folder,meta["files"],actual_required)
    log=(folder/"run.log").read_text()
    v.require("GRUNT_LIVE_RESULT PASS" in log and not re.search(r"^(SCRIPT ERROR|SHADER ERROR|ERROR):",log,re.M),
              "failed fixed scout")
    start=v.read(folder/"start.json");v.validate_start(start,case)
    route=v.read(folder/"route.json");terminal=route.get("tick")
    v.require(v.integer(terminal,TARGET_MARGIN+45) and route.get("start_wave")==case["wave"]
        and route.get("integrated") is (mode=="r01") and route.get("completed") is True
        and route.get("failure") is False,"fixed scout did not legally clear")
    target=terminal-TARGET_MARGIN
    rows=v.jsonl(folder/"ticks.jsonl")
    v.require(len(rows)==terminal,"fixed scout truncated")
    availability={p:set() for p in case["required_profiles"]}
    previous_wave=case["wave"]
    for i,row in enumerate(rows,1):
        v.require(isinstance(row,list) and len(row)==7 and row[0]==i-1 and row[1][1]==i
            and v.integer(row[3],previous_wave) and row[3]<=case["wave"]+1,"invalid scout tick/wave")
        previous_wave=row[3]
        for actor in row[1][3]:
            v.require(isinstance(actor,list) and len(actor)>=8,"malformed scout actor")
            if actor[7]==1:
                v.require(actor[1] in v.PROFILES and v.integer(actor[4],1),"unrecognized or dead scout enemy")
                if actor[1] in availability and 30<=i<=target: availability[actor[1]].add(i)
    for p,ticks in availability.items():
        v.require(len(ticks)>=MINTICKS,f"{case['id']}: {p} lacks >=3 live logical ticks in measured window")
    final=v.read(folder/"final.json")
    v.require(v.integer(route.get("reward_count"),1) and len(final.get("receipts",[]))==route["reward_count"],"fixed reward receipt mismatch")
    if "boss-state.jsonl" in actual_required:
        v.validate_boss_trace(v.jsonl(folder/"boss-state.jsonl"),rows,v.AREA_BOSSES[case["area"]])
    return terminal, target, {p:dict(first=min(t),last=max(t),distinct=len(t)) for p,t in availability.items()},meta


def scout_pair(root,case,identity,host):
    a=scout(v.inside(root,"fixed_stock"),case,"stock",identity,host)
    b=scout(v.inside(root,"fixed_r01"),case,"r01",identity,host)
    v.require(a[:3]==b[:3],"stock/R01 scout terminal or live-window divergence")
    for f in set(a[3]["files"])-{"route.json","run.log"}:
        v.require(a[3]["files"][f]==b[3]["files"][f],"fixed scout authority bytes differ: "+f)
    return dict(terminal=a[0],target_tick=a[1],availability=a[2],scout_receipts={
        m:v.sha256(root/m/"scout.json") for m in ("fixed_stock","fixed_r01")})


def archive_binding(evidence,attestation):
    """Lock actual provider archives as well as their unpacked stage digests."""
    receipt=v.inside(evidence,attestation["receipt"])
    digest=v.sha256(receipt)
    v.require(digest==attestation["sha256"],"stage archive receipt digest mismatch")
    records=v.read(receipt)
    v.require(isinstance(records,dict) and set(records)==v.PROFILES,"all33 provider archive receipts required")
    ids=set();names=set()
    for profile,r in records.items():
        name=r["name"];sha=r["archive_sha256"]
        v.require(v.integer(r["id"],1) and r["id"] not in ids and isinstance(name,str)
            and re.fullmatch(r"r01-parts-[0-9]+",name) is not None and name not in names
            and v.hexstr(sha,64) and r["provider_digest"]=="sha256:"+sha,"bad or duplicate stage archive receipt")
        ids.add(r["id"]);names.add(name)
        v.require(v.sha256(v.inside(evidence,"stage-archives/"+name+".zip"))==sha,"stage archive bytes mismatch "+profile)
    return dict(receipt_sha256=digest,records=records)


def reviewed_preflight(repo,evidence,intake,identity,host):
    v.require(intake.get("kind")=="native_final_main_intake","synthetic intake forbidden")
    renderer=reviewed_renderer(evidence,intake["renderer_attestation"],identity,host)
    stage=stage_entries(repo,evidence,intake["stage_attestations"],identity)
    archives=archive_binding(evidence,intake["stage_archive_attestation"])
    v.require(all(Path(row["directory"]).name==archives["records"][profile]["name"] for profile,row in stage.items()),"stage archive/profile directory mismatch")
    definitions=list(cases())
    v.require(set(intake["scout_directories"])=={c["id"] for c in definitions},"wrong scout route set")
    pairs={};planned=[];seen_scouts=set()
    for c in definitions:
        directory=v.inside(evidence,intake["scout_directories"][c["id"]])
        v.require(directory not in seen_scouts,"shared scout directory")
        seen_scouts.add(directory)
        pair=scout_pair(directory,c,identity,host)
        pairs[c["id"]]=pair
        for speed in (1,4):
            planned.append({**c,"id":f"{c['id']}-{speed}x","speed":speed,"target_tick":pair["target_tick"]})
    # Include every reviewed metadata reference and canonical content, explicit
    # archive bytes, actual native staged file maps, actual scout receipts (which
    # themselves bind raw fixed logs/on-disk inputs), renderer receipt and host.
    binding=dict(identity=identity,host=host,host_sha256=v.digest_json(host),
        intake_sha256=v.digest_json(intake),renderer_attestation=intake["renderer_attestation"],
        archives=archives,stage_attestations=intake["stage_attestations"],atlas_evidence=stage,
        scouts=pairs,renderer=renderer,cases=planned)
    return binding


def require_frozen_preflight(plan,receipt,binding,identity,host):
    for k in IDENTITY:
        v.require(plan.get(k)==identity[k],"frozen plan source identity mismatch "+k)
    host_digest=v.digest_json(host)
    v.require(plan.get("host")==host and plan.get("host_sha256")==host_digest
        and receipt.get("host")==host and receipt.get("host_sha256")==host_digest,
        "frozen planning host mismatch")
    digest=v.digest_json(binding)
    v.require(plan.get("reviewed_preflight_sha256")==digest and receipt.get("reviewed_preflight_sha256")==digest
        and receipt.get("reviewed_preflight")==binding,"reviewed preflight digest/content mismatch")
    v.require(plan.get("cases")==binding["cases"] and plan.get("atlas_evidence")==binding["atlas_evidence"],
        "plan route or stage data differs from reviewed preflight")
    v.require(all(plan.get(k)==val for k,val in binding["renderer"].items()),"plan renderer differs from reviewed preflight")
    v.require(plan.get("min_exact_ticks_per_profile")==MINTICKS and plan.get("min_exact_samples_per_arm")==MINARM,
        "frozen coverage threshold changed")
    v.require(receipt.get("plan_sha256")==v.digest_json(plan),"plan digest mismatch")


def build(repo,engine,evidence,intake):
    v.require(intake.get("kind")=="native_final_main_intake","synthetic intake forbidden")
    identity=check_source(repo,engine)
    host=host_identity()
    reviewed=reviewed_preflight(repo,evidence,intake,identity,host)
    digest=v.digest_json(reviewed)
    plan=dict(schema_version=1,kind="native",campaign_id=uuid.uuid4().hex,**identity,**reviewed["renderer"],
              host=host,host_sha256=v.digest_json(host),reviewed_preflight_sha256=digest,
              min_exact_ticks_per_profile=MINTICKS,min_exact_samples_per_arm=MINARM,
              atlas_evidence=reviewed["atlas_evidence"],cases=reviewed["cases"])
    # The same existing full final-main stage reader is the last fail-closed gate.
    v.readiness(repo,plan,evidence)
    receipt=dict(status="PLAN_FROZEN_NOT_MEASURED",plan_sha256=v.digest_json(plan),host=host,host_sha256=v.digest_json(host),
                 reviewed_preflight_sha256=digest,reviewed_preflight=reviewed,
                 cases=reviewed["scouts"],stage_attestations=intake["stage_attestations"],renderer_attestation=intake["renderer_attestation"],
                 warning="Logical availability is not exact matched frame coverage. A short Lesson Rift at 4x can fail the unchanged >=3-tick and >=10-sample thresholds.")
    require_frozen_preflight(plan,receipt,reviewed,identity,host)
    return plan, receipt


def main():
    p=argparse.ArgumentParser(description=__doc__)
    for key in ("repo","engine","evidence","intake","output"): p.add_argument("--"+key,type=Path,required=True)
    a=p.parse_args()
    try:
        v.require(not a.output.exists() and not a.output.resolve().is_relative_to(a.repo.resolve()),"output must be new and outside checkout")
        plan,receipt=build(a.repo.resolve(),a.engine.resolve(),a.evidence.resolve(),v.read(a.intake))
        a.output.mkdir()
        for name,data in (("plan.json",plan),("plan-receipt.json",receipt)):
            (a.output/name).write_text(json.dumps(data,indent=2,sort_keys=True)+"\n")
        print(receipt["status"],len(plan["cases"]),"cases; no gameplay launch")
    except (v.Invalid,ValueError,TypeError,OSError,KeyError,subprocess.SubprocessError) as exc:
        p.exit(2,f"W24 PLAN BLOCKED: {exc}\n")

if __name__=="__main__": main()
