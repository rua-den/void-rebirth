"""Compare eight previously executed legal fixed Godot arms, no timed probe."""
import pathlib,json,sys,hashlib
pre,post=map(pathlib.Path,sys.argv[1:3])
out=[]
profiles={"phaser","rift_keeper","lesson_rift","herald_of_the_void","encounter_rift"}
for wave,n,reward in ((10,1038,16),(21,2739,1)):
 path=f"8-{wave}"
 dirs=[root/path/mode for root in (pre,post) for mode in ("stock","clarity")]
 expected=["start.json","ticks.jsonl","final.json","oracle.json"]+(["boss-state.jsonl"] if wave==21 else [])
 hashes={}
 for name in expected:
  raw=(dirs[0]/name).read_bytes()
  assert all((arm/name).read_bytes()==raw for arm in dirs),name
  hashes[name]=hashlib.sha256(raw).hexdigest()
 routes=[json.loads((arm/"route.json").read_text()) for arm in dirs]
 assert all(v["completed"] and not v["failure"] and v["tick"]==n and v["reward_count"]==reward for v in routes)
 assert [v["integrated"] for v in routes]==[False,True,False,True]
 witnesses={}; ev={}
 for line in (dirs[0]/"ticks.jsonl").open():
  row=json.loads(line)
  for a in row[1][3]:
   if a[1] in profiles:
    key=f"{a[1]}/{a[0][-1]}"
    d=witnesses.setdefault(key,{"profile":a[1],"actor":a[0],"snapshot_ticks":[],"positions":set()})
    d["snapshot_ticks"].append(row[1][1]);d["positions"].add(tuple(a[3]))
  for e in row[2]:
   if e[4] in ("actor_died","action_started"):
    ev.setdefault(tuple(e[5]),[]).append({"type":e[4],"event_tick":e[3],"resulting_snapshot_tick":row[1][1],"ability":e[15]})
 for key,d in witnesses.items():
  ticks=d.pop("snapshot_ticks"); d.update(first_snapshot_tick=ticks[0],last_snapshot_tick=ticks[-1],distinct_live_snapshots=len(set(ticks)),distinct_positions=len(d.pop("positions")))
  events=ev.get(tuple(d["actor"]),[]);d["deaths"]=[e for e in events if e["type"]=="actor_died"];d["first_action"]=next((e for e in events if e["type"]=="action_started"),None)
 if wave==10:
  v=witnesses["lesson_rift/15"];assert v["distinct_live_snapshots"]==9 and v["distinct_positions"]==1 and v["deaths"]==[] and v["first_snapshot_tick"]==338 and v["last_snapshot_tick"]==346
 else:
  for key,dt in (("encounter_rift/3",935),("encounter_rift/4",1250)):
   v=witnesses[key];assert v["first_snapshot_tick"]==794 and v["distinct_positions"]==1 and [e["resulting_snapshot_tick"] for e in v["deaths"]]==[dt]
 out.append({"fixture":path,"terminal_tick":n,"rewards":reward,"byte_equal_files":hashes,"arms":routes,"actual_witnesses":witnesses})
print(json.dumps({"base":"f001cdea1475bcb74ca1d6dbea77044452a03dc0","candidate":"1ded231c557f29c734d1acc71da629c0f237457f","mode":"fixed logical route; no timed benchmark","routes":out},indent=2,sort_keys=True))
