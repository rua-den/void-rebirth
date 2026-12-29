"""Strict actual gameplay parity and matched-density native software-frame statistics."""
from __future__ import annotations
import argparse,csv,hashlib,json,math
from collections import defaultdict
from pathlib import Path
from statistics import median,mean

parser=argparse.ArgumentParser()
parser.add_argument("root",type=Path)
parser.add_argument("mode",choices=["parity","timed"])
args=parser.parse_args(); root=args.root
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
    for file in ["start.json","ticks.jsonl","final.json"]:
        assert sha(root/"a"/file)==sha(root/"d"/file),f"actual gameplay mismatch: {file}"
    a,d=read("a","route.json"),read("d","route.json")
    for field in ["start_wave","completed","tick","peak_grunts","peak_grunt_tick","peak_all_enemies","reward_count","failure"]:
        assert a[field]==d[field],field
    assert a["completed"] and not a["failure"] and a["reward_count"]>0 and a["peak_grunts"]>0
    assert d["mounted_total"]>0 and d["max_anchor_error"]<.001 and a["mounted_total"]==0
    # Expected route is the independently scouted legal seed/level, not a
    # synthetic enemy count. A changed result is evidence, not auto acceptance.
    assert (a["tick"],a["peak_grunts"],a["peak_grunt_tick"],a["peak_all_enemies"],a["reward_count"])==(1871,7,1217,10,35),a
    final=read("a","final.json")
    for name in ["capture-a","capture-d"]:
        c=read(name,"capture.json")
        assert c["tick"]==1217 and c["physical"]=="(1920, 1080)" and c["content"]=="(1920, 1080)",c
        assert c["counts"][0]>=7 and c["counts"][1]==7,c
        assert (c["counts"][4]>0)==name.endswith("-d"),c
        assert c["counts"][7]==(7 if name.endswith("-d") else 0) and c["counts"][8]==c["counts"][7],c
    # Separate actual same-tick viewport screenshots, no timing frame-read overhead.
    assert read("capture-a","capture.json")["counts"][:4]==read("capture-d","capture.json")["counts"][:4]
    result={"result":"ACTUAL_TYPED_WAVE_PARITY_PASS","hashes":{file:sha(root/"a"/file) for file in ["start.json","ticks.jsonl","final.json"]},
        "ticks":a["tick"],"peak_grunts":a["peak_grunts"],"peak_enemies":a["peak_all_enemies"],"peak_tick":a["peak_grunt_tick"],
        "reward_receipts":a["reward_count"],"xp_x100":sum(r["exp"] for r in final["receipts"]),"wallet":final["row"]["wallet"],
        "final_item_instances":len(final["item_instances"]),"actual_wave_events":final["progression"],
        "mounted_grunt_views":d["mounted_total"],"max_anchor_error":d["max_anchor_error"],"capture_tick":1217}
    (root/"GAMEPLAY-PARITY.json").write_text(json.dumps(result,indent=2)+"\n")
    print(json.dumps(result,indent=2))
else:
    data={}
    for name in ["a1","d1","d2","a2"]:
        meta=read(name,"perf-meta.json")
        assert meta["candidate"]==name.startswith("d") and meta["last_tick"]>=1400 and meta["target_tick"]==1400
        assert meta["window"]=="(1920, 1080)" and meta["fps_cap"]==60
        assert bool(meta["mounted_total"])==name.startswith("d")
        with (root/name/"frames.csv").open() as f:
            rows=[{k:int(v) for k,v in r.items()} for r in csv.DictReader(f)]
        assert len(rows)==meta["frames"] and len(rows)>10
        assert all(r["mounted_live"]==(r["grunt_live"] if name.startswith("d") else 0) and r["drawn_live"]==r["mounted_live"] for r in rows)
        data[name]=rows
    # Pair real sampled wave/tick-second/live-density cohorts. No matched
    # frames are fabricated or extrapolated. Include exact all real wall stats.
    start=max(min(r["tick"] for r in rows) for rows in data.values())
    stop=min(min(1400,max(r["tick"] for r in rows)) for rows in data.values())
    def key(r):
        return (r["wave"],r["tick"]//120,r["grunt_live"],r["live"],r["grunt_dying"],r["dying"])
    groups={}
    for name,rows in data.items():
        d=defaultdict(list)
        for r in rows:
            if start<=r["tick"]<=stop:
                d[key(r)].append(r)
        groups[name]=d
    matched=sorted(set.intersection(*(set(d) for d in groups.values())))
    eligible=[k for k in matched if k[2]>0 and all(len(d[k])>=2 for d in groups.values())]
    dense=[k for k in eligible if k[2]>=5]
    def summarize(keys):
        if not keys:
            return {"status":"INSUFFICIENT_MATCHED_NATIVE_COHORTS"}
        # Equal weight per common cohort; retain exact raw per-run stats and
        # all support counts. Ratios of p95 across actual strata, not hardware FPS.
        rows=[]
        for k in keys:
            A=[stats(groups[n][k]) for n in ("a1","a2")]
            D=[stats(groups[n][k]) for n in ("d1","d2")]
            rows.append({"key":{"wave":k[0],"tick_bin_120":k[1],"grunt_live":k[2],"live":k[3],"grunt_dying":k[4],"dying":k[5]},
                "a_frames":sum(v["frames"] for v in A),"d_frames":sum(v["frames"] for v in D),
                "a_p50_ms":mean(v["wall_ms"]["p50"] for v in A),"d_p50_ms":mean(v["wall_ms"]["p50"] for v in D),
                "a_p95_ms":mean(v["wall_ms"]["p95"] for v in A),"d_p95_ms":mean(v["wall_ms"]["p95"] for v in D),
                "a_draw_mean":mean(v["draw_mean"] for v in A),"d_draw_mean":mean(v["draw_mean"] for v in D),
                "a_pipeline_p95_ms":mean(v["pipeline_ms"]["p95"] for v in A),"d_pipeline_p95_ms":mean(v["pipeline_ms"]["p95"] for v in D)})
        return {"status":"MATCHED_NATIVE_SOFTWARE","cohorts":len(rows),"a_frames":sum(r["a_frames"] for r in rows),"d_frames":sum(r["d_frames"] for r in rows),
            "median_stratum_p50_delta_ms":median(r["d_p50_ms"]-r["a_p50_ms"] for r in rows),
            "median_stratum_p95_delta_ms":median(r["d_p95_ms"]-r["a_p95_ms"] for r in rows),
            "median_stratum_draw_delta":median(r["d_draw_mean"]-r["a_draw_mean"] for r in rows),"details":rows}
    result={"scope":"actual MvpMain full native software-rendered scene, no hardware FPS claim","common_tick_interval":[start,stop],
        "runs":{n:stats(r) for n,r in data.items()},"matched_grunts":summarize(eligible),"matched_dense_5plus_grunts":summarize(dense)}
    (root/"GAMEPLAY-PERF.json").write_text(json.dumps(result,indent=2)+"\n")
    print(json.dumps({**result,"matched_grunts":{k:v for k,v in result["matched_grunts"].items() if k!="details"},
        "matched_dense_5plus_grunts":{k:v for k,v in result["matched_dense_5plus_grunts"].items() if k!="details"}},indent=2))
