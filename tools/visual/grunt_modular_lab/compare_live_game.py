"""Strict actual gameplay parity and matched-density native software-frame statistics."""
from __future__ import annotations
import argparse,csv,hashlib,json,math
from collections import defaultdict
from pathlib import Path
from statistics import median,mean

parser=argparse.ArgumentParser()
parser.add_argument("root",type=Path)
parser.add_argument("mode",choices=["parity","timed"])
parser.add_argument("--speed",type=int,choices=[1,4],default=1)
parser.add_argument("--legacy-ad",action="store_true",help="Read archived A/D and ADDA artifacts")
args=parser.parse_args(); root=args.root
if not __debug__:
    parser.error("Validation requires Python assertions enabled")
if args.speed!=1 and (args.mode=="parity" or args.legacy_ad):
    parser.error("Only DEED timed runs support 4x")

# Fixed route recorded on 4f71c1e. A three-way match alone could hide a
# shared change in the seed, actor/event trace or actual awarded items.
baseline={
    "start.json":"a8e7813f00d93219f75da717112b9c25a9d83c650b14a5720e40254c42071e98",
    "ticks.jsonl":"31ec07abbc370b5e9caa93e26a6b73a2a0d17685bb87e5dca4536c9547da330f",
    "final.json":"3c07b520737dca624d61e24137f39d272092c9d769898f1d1497b60b4dbae0c6",
}

def read(name,path): return json.loads((root/name/path).read_text())
def sha(path): return hashlib.sha256(path.read_bytes()).hexdigest()
def percentile(values,p):
    ordered=sorted(values)
    return ordered[max(0,math.ceil(len(ordered)*p)-1)]
def stats(rows):
    wall=[r["wall_us"]/1000 for r in rows]; pipeline=[r["pipeline_us"]/1000 for r in rows]
    draws=[r["draws"] for r in rows]
    def memory(key):
        values=[r[key] for r in rows]
        return {"status":"MONITOR_AVAILABLE","peak_bytes":max(values)} if any(values) else {"status":"NOT_REPORTED_BY_RENDERER","peak_bytes":None}
    return dict(frames=len(rows),tick_span=[min(r["tick"] for r in rows),max(r["tick"] for r in rows)],
        wall_ms={"p50":percentile(wall,.50),"p95":percentile(wall,.95),"p99":percentile(wall,.99),"max":max(wall),"mean":mean(wall)},
        hitches={str(ms):sum(t>ms for t in wall) for ms in [16.7,33.3,50.0]},
        hitches_pct={str(ms):100*sum(t>ms for t in wall)/len(wall) for ms in [16.7,33.3,50.0]},
        draw_mean=mean(draws),draw_peak=max(draws),pipeline_ms={"p50":percentile(pipeline,.50),"p95":percentile(pipeline,.95),"max":max(pipeline)},
        total_steps=sum(r["steps"] for r in rows),deferred_steps=sum(r["deferred_steps"] for r in rows),
        peak_nodes=max(r["nodes"] for r in rows),peak_live=max(r["live"] for r in rows),peak_grunts=max(r["grunt_live"] for r in rows),
        peak_dying=max(r["dying"] for r in rows),peak_dying_grunts=max(r["grunt_dying"] for r in rows),
        lod_levels=sorted({r["lod"] for r in rows}),detail_levels=sorted({r["max_detail"] for r in rows}),
        texture_monitor=memory("texture_bytes"),video_monitor=memory("video_bytes"))

if args.mode=="parity":
    a=read("a","route.json")
    final=read("a","final.json")
    assert a["start_wave"]==29 and a["completed"] and not a["failure"]
    assert (a["tick"],a["peak_grunts"],a["peak_grunt_tick"],a["peak_all_enemies"],a["reward_count"])==(1871,7,1217,10,35),a
    assert len(final["receipts"])==35
    dense=read("capture-a","capture.json")
    images={}
    mounts={}
    prefix=b"".join((root/"a"/"ticks.jsonl").read_bytes().splitlines(keepends=True)[:1217])
    for name in ("ad" if args.legacy_ad else "ade"):
        for file,digest in baseline.items():
            assert sha(root/name/file)==digest,(name,file)
        route=read(name,"route.json")
        for field in ["start_wave","completed","tick","peak_grunts","peak_grunt_tick","peak_all_enemies","reward_count","failure"]:
            assert a[field]==route[field],(name,field)
        assert route["mounted_total"]==(0 if name=="a" else 17) and route["max_anchor_error"]<.001,route
        mounts[name]={k:route[k] for k in ("mounted_total","max_anchor_error")}
        capture="capture-"+name
        c=read(capture,"capture.json")
        if not args.legacy_ad:
            assert route["clarity"]==c["clarity"]==(name=="e"),name
        assert sha(root/capture/"start.json")==baseline["start.json"],capture
        assert (root/capture/"ticks.jsonl").read_bytes()==prefix,capture
        assert c["tick"]==1217 and c["physical"]==c["content"]=="(1920, 1080)",c
        assert abs(c["camera_scale"]-.6646017)<1e-6,c
        counts=c["counts"]
        assert counts[:4]==dense["counts"][:4] and counts[1]==7 and counts[0]>=7,c
        assert counts[5:7]==dense["counts"][5:7],c
        assert (counts[4]>0)==(name!="a") and counts[7]==counts[8]==(0 if name=="a" else 7),c
        images[name]=sha(root/capture/"dense-gameplay.png")
    assert len(set(images.values()))==len(images),"identical native captures"
    result={"result":"ACTUAL_TYPED_WAVE_PARITY_PASS","hashes":baseline,"png_sha256":images,
        "ticks":a["tick"],"peak_grunts":a["peak_grunts"],"peak_enemies":a["peak_all_enemies"],"peak_tick":a["peak_grunt_tick"],
        "reward_receipts":a["reward_count"],"xp_x100":sum(r["exp"] for r in final["receipts"]),"wallet":final["row"]["wallet"],
        "final_item_instances":len(final["item_instances"]),"actual_wave_events":final["progression"],
        "mounts":mounts,"capture_tick":1217,"camera_scale":dense["camera_scale"]}
    (root/"GAMEPLAY-PARITY.json").write_text(json.dumps(result,indent=2)+"\n")
    print(json.dumps(result,indent=2))
else:
    data={}
    control,test=("a","d") if args.legacy_ad else ("d","e")
    order=[control+"1",test+"1",test+"2",control+"2"]
    reference=read(order[0],"perf-meta.json")
    for name in order:
        meta=read(name,"perf-meta.json")
        candidate=name[0]!="a"
        assert meta["candidate"]==candidate and meta["last_tick"]>=1400 and meta["target_tick"]==1400,meta
        assert meta["window"]=="(1920, 1080)" and meta["fps_cap"]==60,meta
        assert bool(meta["mounted_total"])==candidate,meta
        assert abs(meta["arena_scale"]-.6646017)<1e-6 and meta["vsync"]==0,meta
        if not args.legacy_ad:
            assert meta["clarity"]==(name[0]=="e") and meta["speed"]==args.speed,meta
        assert sha(root/name/"start.json")==baseline["start.json"],name
        for field in ("renderer","cache","vsync"):
            assert meta[field]==reference[field],(name,field)
        with (root/name/"frames.csv").open() as f:
            rows=[{k:int(v) for k,v in r.items()} for r in csv.DictReader(f)]
        assert len(rows)==meta["frames"] and len(rows)>10
        assert rows[0]["tick"]>=30 and rows[-1]["tick"]==meta["last_tick"]
        assert all(r["mounted_live"]==(r["grunt_live"] if candidate else 0) and r["drawn_live"]==r["mounted_live"] for r in rows)
        data[name]=rows
    # Pair real sampled wave/120-tick/live-density cohorts. No matched
    # frames are fabricated or extrapolated. Include exact all real wall stats.
    start=max(min(r["tick"] for r in rows) for rows in data.values())
    stop=min(min(1400,max(r["tick"] for r in rows)) for rows in data.values())
    def key(r):
        return (r["wave"],r["tick"]//120,r["grunt_live"],r["live"],r["grunt_dying"],r["dying"])
    groups={}
    exact={}
    for name,rows in data.items():
        d=defaultdict(list)
        # Retain the strict four-run intersection independently. Real frame
        # clocks often skip different ticks, particularly at 4x speed.
        exact[name]=defaultdict(list)
        for r in rows:
            if start<=r["tick"]<=stop:
                d[key(r)].append(r)
                if r["grunt_live"]>0:
                    exact[name][(r["tick"],*key(r))].append(r)
        groups[name]=d
    common=sorted(set.intersection(*(set(d) for d in exact.values())))
    exact_result={"cohorts":len(common),"ticks":sorted({k[0] for k in common})}
    if common:
        exact_result["pooled"]={v:stats([r for i in ("1","2") for k in common for r in exact[v+i][k]]) for v in (control,test)}
    matched=sorted(set.intersection(*(set(d) for d in groups.values())))
    eligible=[k for k in matched if k[2]>0 and all(len(d[k])>=2 for d in groups.values())]
    dense=[k for k in eligible if k[2]>=5]
    def summarize(keys):
        if not keys:
            return {"status":"INSUFFICIENT_MATCHED_NATIVE_COHORTS"}
        # Give each stratum one vote in the median. Also report the raw
        # distributions with all eligible frames, weighted by actual counts.
        details=[]
        for k in keys:
            entry={"key":dict(zip(("wave","tick_bin_120","grunt_live","live","grunt_dying","dying"),k))}
            for variant in (control,test):
                pair=[stats(groups[variant+i][k]) for i in ("1","2")]
                entry[variant+"_frames"]=sum(v["frames"] for v in pair)
                for q in ("p50","p95","p99"):
                    entry[variant+"_"+q+"_ms"]=mean(v["wall_ms"][q] for v in pair)
                entry[variant+"_draw_mean"]=mean(v["draw_mean"] for v in pair)
                entry[variant+"_pipeline_p95_ms"]=mean(v["pipeline_ms"]["p95"] for v in pair)
            details.append(entry)
        def delta(metric):
            return median(r[test+"_"+metric]-r[control+"_"+metric] for r in details)
        pooled={v:stats([r for i in ("1","2") for k in keys for r in groups[v+i][k]]) for v in (control,test)}
        return {"status":"MATCHED_NATIVE_SOFTWARE","cohorts":len(keys),"pooled":pooled,
            "median_stratum_p50_delta_ms":delta("p50_ms"),"median_stratum_p95_delta_ms":delta("p95_ms"),
            "median_stratum_p99_delta_ms":delta("p99_ms"),"median_stratum_draw_delta":delta("draw_mean"),"details":details}
    result={"scope":"actual MvpMain full native software-rendered scene, no hardware FPS claim","common_tick_interval":[start,stop],
        "renderer":reference["renderer"],"speed":args.speed,"order":order,"delta":test+" minus "+control,
        "exact_tick_grunts":exact_result,"runs":{n:stats(r) for n,r in data.items()},
        "all_frames":{v:stats(data[v+"1"]+data[v+"2"]) for v in (control,test)},
        "matched_grunts":summarize(eligible),"matched_dense_5plus_grunts":summarize(dense)}
    (root/"GAMEPLAY-PERF.json").write_text(json.dumps(result,indent=2)+"\n")
    print(json.dumps({**result,"matched_grunts":{k:v for k,v in result["matched_grunts"].items() if k!="details"},
        "matched_dense_5plus_grunts":{k:v for k,v in result["matched_dense_5plus_grunts"].items() if k!="details"}},indent=2))
