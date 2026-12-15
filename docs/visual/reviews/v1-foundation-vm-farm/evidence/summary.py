import csv,json,math,statistics,sys
from pathlib import Path

root=Path(sys.argv[1])
summary={}
for k in ("on","off"):
    with (root/f"frames-{k}.csv").open(newline="") as f:
        a=[{k:int(v) for k,v in row.items()} for row in csv.DictReader(f)]
    m=json.loads((root/f"meta-{k}.json").read_text())
    d=sorted(x["frame_us"]/1000 for x in a)
    n=len(d)
    sample_s=sum(d)/1000
    assert n>0 and abs(sample_s-a[-1]["elapsed_us"]/1e6)<.001
    perc=lambda p:round(d[math.ceil(p*n)-1],3)
    series=lambda field:[x[field] for x in a]
    whole=m["reason"]=="duration" and sample_s>=m["requested_seconds"]-.05
    row={
        "meta":m,"frames":n,"sample_s":round(sample_s,4),"measured_full_window":whole,
        "fps":round(n/sample_s,3),"p50_ms":perc(.5),"p95_ms":perc(.95),"p99_ms":perc(.99),"max_ms":round(d[-1],3),
        "hitches_gt_33_333ms":sum(t>33.333 for t in d),
        "steps_s":round((m["end_tick"]-m["first_tick"])/sample_s,3),
        "farm_cycle_min_max":[min(series("cycle")),max(series("cycle"))],
        "enemies_min_mean_max":[min(series("enemies")),round(statistics.mean(series("enemies")),2),max(series("enemies"))],
        "draw_calls_mean_peak":[round(statistics.mean(series("draw_calls")),2),max(series("draw_calls"))],
        "nodes_first_last_peak":[a[0]["nodes"],a[-1]["nodes"],max(series("nodes"))],
        "pipeline_mean_peak_ms":[round(statistics.mean(series("pipeline_us"))/1000,3),round(max(series("pipeline_us"))/1000,3)],
        "contact_queue_peak":max(series("contact_queue")),"contact_fallback_delta":m["fallback_end"]-m["fallback_begin"],
        "unfocused_frames":n-sum(series("focused")),
        "client_sizes":sorted({(x["window_x"],x["window_y"]) for x in a}),
    }
    summary[k]=row
    print("FARM_METRIC "+json.dumps(row,separators=(",",":")))
(root/"summary.json").write_text(json.dumps(summary,indent=2)+"\n")
assert all(x["measured_full_window"] for x in summary.values())
