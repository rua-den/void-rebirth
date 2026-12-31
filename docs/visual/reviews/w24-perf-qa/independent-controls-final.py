"""Independent synthetic-only negative controls. Never starts Godot or a timed capture."""
import argparse,csv,json,sys,tempfile
from pathlib import Path
from copy import deepcopy

def main():
 p=argparse.ArgumentParser();p.add_argument("module_dir",type=Path);p.add_argument("--repo",type=Path);args=p.parse_args()
 sys.path.insert(0,str(args.module_dir))
 import validate as v
 import test_validate as f
 def edit_json(path,fn):
  data=json.loads(path.read_text());fn(data);f.write_json(path,data)
  if path.name!="run.json":
   receipt=path.parent/"run.json";edit_json(receipt,lambda row:row["files"].update({path.name:v.sha256(path)}))
 def edit_csv(path,fn):
  with path.open(newline="") as file: rd=csv.DictReader(file);fields=rd.fieldnames;rows=list(rd)
  rows,fields=fn(rows,fields)
  with path.open("w",newline="") as file:wr=csv.DictWriter(file,fieldnames=fields);wr.writeheader();wr.writerows(rows)
  edit_json(path.parent/"run.json",lambda r:r["files"].update({path.name:v.sha256(path)}))
 def edit_jsonl(path,fn):
  rows=[json.loads(x) for x in path.read_text().splitlines()];fn(rows)
  path.write_text("".join(json.dumps(vv)+"\n" for vv in rows))
  edit_json(path.parent/"run.json",lambda r:r["files"].update({path.name:v.sha256(path)}))
 def timed(root,case="diagnostic-1",arm="r01_1",file="run.json"):return root/case/arm/file
 def receipt_mutate(change):return lambda root,plan:edit_json(timed(root),change)
 def meta_mutate(change):return lambda root,plan:edit_json(timed(root,file="perf-meta.json"),change)
 def obs_mutate(change):return lambda root,plan:edit_jsonl(timed(root,file="profiles.jsonl"),change)
 def csv_mutate(change):
  def mutate(root,plan):
   def cb(rows,fields):change(rows);return rows,fields
   edit_csv(timed(root,file="frames.csv"),cb)
  return mutate
 def mark_legacy(root,plan):edit_json(timed(root),lambda r:r["flags"].append("--r01-mounted"))
 def source_spoof(root,plan):edit_json(timed(root),lambda r:r.update(source_tree="f"*40))
 def overlap(root,plan):
  previous=json.loads(timed(root,arm="r01_1").read_text());d=json.loads(timed(root,arm="r01_2").read_text());start=previous["finish_ns"]-1
  edit_json(timed(root,arm="r01_2"),lambda row:row.update(start_ns=start,finish_ns=start+(d["finish_ns"]-d["start_ns"])))
 def log_diagnostic(root,plan):
  path=timed(root,file="run.log");path.write_text("GRUNT_LIVE_RESULT PASS\nSCRIPT ERROR: fabricated diagnostic\n")
  edit_json(path.parent/"run.json",lambda r:r["files"].update({path.name:v.sha256(path)}))
 def same_density_changed_composition(root,plan):
  def mutate(rows):
   for row in rows:
    row["profiles"].pop("charger");b=row["profiles"]["caster"]
    b.update(live=2,atlas_live=2)
  edit_jsonl(timed(root,file="profiles.jsonl"),mutate)
 def grouped_only(root,plan):
  for name in v.ORDER:
   odd=int(name.startswith("r01"))
   d=root/"diagnostic-4"/name
   def ticks(i):return 30+2*(i//2)+odd
   def mutate_csv(rows,fields):
    for i,row in enumerate(rows):
     row["tick"]=ticks(i)
     if i:row["steps"]=ticks(i)-ticks(i-1)
    return rows,fields
   def mutate_obs(rows):
    for i,row in enumerate(rows):row["tick"]=ticks(i)
   edit_csv(d/"frames.csv",mutate_csv);edit_jsonl(d/"profiles.jsonl",mutate_obs)
   edit_json(d/"perf-meta.json",lambda q:q.update(start_tick=30+odd,last_tick=50+odd))
 def one_tick_only(root,plan):
  for name in v.ORDER:
   odd=int(name.startswith("r01")); d=root/"diagnostic-4"/name
   def ticks(i):return 50 if i==20 else 30+2*(i//2)+odd
   def mutate_csv(rows,fields):
    for i,row in enumerate(rows):
     row["tick"]=ticks(i)
     if i:row["steps"]=ticks(i)-ticks(i-1)
    return rows,fields
   def mutate_obs(rows):
    for i,row in enumerate(rows):row["tick"]=ticks(i)
   edit_csv(d/"frames.csv",mutate_csv);edit_jsonl(d/"profiles.jsonl",mutate_obs)
   edit_json(d/"perf-meta.json",lambda q:q.update(start_tick=30+odd,last_tick=50))
 def rename_file(root,plan):
  path=timed(root,file="profiles.jsonl");source=root/"diagnostic-1"/"r01_2"/"profiles.jsonl"
  path.unlink();path.symlink_to(source)
  edit_json(path.parent/"run.json",lambda r:r["files"].update({path.name:v.sha256(path)}))
 def host_swap(root,plan):
  def mutate(r):
   r["host"]["cpu"]="different synthetic CPU";r["host_sha256"]=v.digest_json(r["host"])
  edit_json(timed(root),mutate)
 def cross_case_overlap(root,plan):
  # Keep all second-case arm order valid internally, but overlap case1.
  last=json.loads(timed(root,arm="stock2").read_text())["finish_ns"]
  start=json.loads(timed(root,case="diagnostic-4",arm="fixed_stock").read_text())["start_ns"]
  delta=last-1-start
  for name in ("fixed_stock","fixed_r01",*v.ORDER):
   edit_json(timed(root,case="diagnostic-4",arm=name),lambda r:r.update(start_ns=r["start_ns"]+delta,finish_ns=r["finish_ns"]+delta))
 def fixed_missing_profile(root,plan):
  for name in ("fixed_stock","fixed_r01"):
   def edit(rows):
    for row in rows:row[1][3]=[a for a in row[1][3] if a[1]!="charger"]
   edit_jsonl(timed(root,arm=name,file="ticks.jsonl"),edit)
 def boss_without_state_plan(plan):
  plan["cases"][0].update(area="area_02",wave=21)
 def plan_missing_speed(plan):plan["cases"].pop()
 def plan_duplicate_profiles(plan):plan["cases"][0]["required_profiles"].append(plan["cases"][0]["required_profiles"][0])
 def plan_dupe_case(plan):plan["cases"][1]["id"]=plan["cases"][0]["id"]
 tests=[
  ("wrong source tree",None,source_spoof,"invalid"),
  ("wrong probe hash",None,receipt_mutate(lambda r:r.update(probe_sha256="d"*64)),"invalid"),
  ("wrong fixture hash",None,receipt_mutate(lambda r:r.update(fixture_sha256="d"*64)),"invalid"),
  ("wrong plan hash",None,receipt_mutate(lambda r:r.update(plan_sha256="e"*64)),"invalid"),
  ("wrong receipt engine",None,receipt_mutate(lambda r:r.update(engine_version="4.8-other")),"invalid"),
  ("wrong engine binary digest",None,receipt_mutate(lambda r:r.update(engine_sha256="0"*64)),"invalid"),
  ("different campaign",None,receipt_mutate(lambda r:r.update(campaign_id="b"*32)),"invalid"),
  ("different host even with re-signed host hash",None,host_swap,"invalid"),
  ("cross-case chronology overlap",None,cross_case_overlap,"invalid"),
  ("legacy lab flag",None,mark_legacy,"invalid"),
  ("fake fixed-fps flag",None,receipt_mutate(lambda r:r["flags"].append("--fixed-fps=60")),"invalid"),
  ("ABBA overlap",None,overlap,"invalid"),
  ("zero duration",None,receipt_mutate(lambda r:r.update(finish_ns=r["start_ns"])),"invalid"),
  ("nonzero exit",None,receipt_mutate(lambda r:r.update(exit_code=1)),"invalid"),
  ("missing observed profile in R01",None,obs_mutate(lambda rows:[r["profiles"]["charger"].update(atlas_live=0) for r in rows]),"invalid"),
  ("unknown zero-density profile",None,obs_mutate(lambda rows:rows[0]["profiles"].update(phony=dict(rows[0]["profiles"]["charger"],live=0,atlas_live=0))),"invalid"),
  ("bool masquerading as count",None,obs_mutate(lambda rows:rows[0]["profiles"]["charger"].update(live=True)),"invalid"),
  ("atlas dying without dying view",None,obs_mutate(lambda rows:rows[0]["profiles"]["charger"].update(atlas_dying=1)),"invalid"),
  ("impossible persistent cue count",None,obs_mutate(lambda rows:rows[0]["profiles"]["charger"].update(attack=2)),"invalid"),
  ("duplicate observation frame",None,obs_mutate(lambda rows:rows[1].update(frame=rows[0]["frame"])),"invalid"),
  ("wrong observation tick",None,obs_mutate(lambda rows:rows[2].update(tick=rows[1]["tick"])),"invalid"),
  ("different renderer",None,meta_mutate(lambda m:m.update(renderer="different")),"invalid"),
  ("wrong cache bit",None,meta_mutate(lambda m:m.update(cache=True)),"invalid"),
  ("wrong GPU vendor",None,meta_mutate(lambda m:m.update(renderer_vendor="different")),"invalid"),
  ("wrong render API version",None,meta_mutate(lambda m:m.update(renderer_api_version="different")),"invalid"),
  ("target reached but app FAILED",None,meta_mutate(lambda m:m.update(state=3)),"invalid"),
  ("contradictory candidate flag",None,meta_mutate(lambda m:m.update(candidate=False)),"invalid"),
  ("nonfinite camera scale",None,meta_mutate(lambda m:m.update(arena_scale=float("nan"))),"invalid"),
  ("zero wall duration",None,csv_mutate(lambda rows:rows[0].update(wall_us="0")),"invalid"),
  ("negative pipeline duration",None,csv_mutate(lambda rows:rows[0].update(pipeline_us="-1")),"invalid"),
  ("nan wall duration",None,csv_mutate(lambda rows:rows[0].update(wall_us="NaN")),"invalid"),
  ("missing trailing sample",None,csv_mutate(lambda rows:rows.pop()),"invalid"),
  ("duplicate CSV observation tick not in sidecar",None,csv_mutate(lambda rows:rows[1].update(tick=rows[0]["tick"])),"invalid"),
  ("PASS with diagnostic error",None,log_diagnostic,"invalid"),
  ("profile substituted despite unchanged total density",None,same_density_changed_composition,"insufficient"),
  ("only grouped cohort overlap",None,grouped_only,"insufficient"),
  ("single exact tick despite all33 IDs",None,one_tick_only,"insufficient"),
  ("required actor absent from both fixed traces despite valid re-signed parity",None,fixed_missing_profile,"invalid"),
  ("boss without mandatory boss-state trace",boss_without_state_plan,None,"invalid"),
  ("missing speed coverage",plan_missing_speed,None,"invalid"),
  ("duplicate required profile",plan_duplicate_profiles,None,"invalid"),
  ("duplicate case ID",plan_dupe_case,None,"invalid"),
  ("symbolic link timing sidecar",None,rename_file,"invalid"),
 ]
 outcomes=[]
 for label,mutate_plan,mutate,expect in tests:
  with tempfile.TemporaryDirectory(prefix="w24-qa-synthetic-") as d:
   root=Path(d);plan=f.synthetic_plan()
   # For duplicate case, mutate only the comparison plan, since a duplicate ID
   # cannot be written as two distinct fixture directories.
   if mutate_plan and mutate_plan!=plan_dupe_case:mutate_plan(plan)
   f.synthetic_packet(root,plan)
   if mutate_plan==plan_dupe_case:mutate_plan(plan)
   if mutate:mutate(root,plan)
   try:
    result=v.compare_packet(plan,root,allow_synthetic=True)
    insufficient=any(c["exact"]["status"]=="INSUFFICIENT_MATCHED_NATIVE_COHORTS" for c in result["cases"].values())
    if result.get("certified",False):observed="WRONG_CERTIFIED"
    elif insufficient:observed="insufficient"
    else:observed="accepted"
    detail={"status":result.get("status"),"certified":result.get("certified"),"exact":{k:x["exact"]["status"] for k,x in result.get("cases",{}).items()}}
   except v.Invalid as e:observed="invalid";detail=str(e)
   except Exception as e:observed="unexpected_exception";detail=type(e).__name__+": "+str(e)
   # Semantic shape failures should be invalid; for grouped-only or missing
   # profile coverage reject or explicitly insufficient, never accepted.
   ok=(observed==expect or label=="profile substituted despite unchanged total density" and observed=="invalid")
   outcomes.append({"name":label,"expected":expect,"actual":observed,"ok":ok,"detail":detail})
 print(json.dumps(outcomes,sort_keys=True,indent=2))
 return 0 if all(r["ok"] for r in outcomes) else 1

if __name__=="__main__":
 raise SystemExit(main())
