"""Verify actual stock comparisons; structural/evidence integrity is not art approval."""
from __future__ import annotations
import argparse
import hashlib
import json
import math
from pathlib import Path
from statistics import median

HERE = Path(__file__).resolve().parent
spec = json.loads((HERE / "registration-template.json").read_text())
parser = argparse.ArgumentParser()
parser.add_argument("root", type=Path)
parser.add_argument("--bench", action="store_true")
args = parser.parse_args()
root = args.root

def read(directory, name):
    return json.loads((root / directory / name).read_text())

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def relative(a, b):
    """a^-1 b for [basis_x, basis_y, origin] in 2D."""
    det = a[0]*a[3] - a[2]*a[1]
    assert abs(det)>1e-7
    def inv(x,y):
        return [(a[3]*x-a[2]*y)/det, (-a[1]*x+a[0]*y)/det]
    return inv(*b[:2])+inv(*b[2:4])+inv(b[4]-a[4],b[5]-a[5])

if args.bench:
    report = []
    for name in ("a1","d1","d2","a2"):
        data=read(name,"bench.json")
        assert data["atlas"] is False and data["full_candidate"] == name.startswith("d")
        for run in data["runs"]:
            samples=run["samples"]
            assert len(samples)==150 and all(len(s)==4 for s in samples)
            d=[s[2] for s in samples]
            assert min(d)>=0
            cpu=sorted(s[0] for s in samples)
            wall=sorted(s[1] for s in samples)
            report.append(dict(run=name,backend="Compatibility software runner",
                 actors=run["actors"],draw_mean=sum(d)/len(d),draw_peak=max(d),
                 cpu_pose_p50_us=median(cpu),cpu_pose_p95_us=cpu[math.ceil(.95*len(cpu))-1],
                 wall_p50_us=median(wall),wall_p95_us=wall[math.ceil(.95*len(wall))-1],
                 node_peak=max(s[3] for s in samples)))
    assert any(row["draw_mean"]>0 for row in report if row["actors"]==20), "renderer counters absent"
    (root/"BENCH-SUMMARY.json").write_text(json.dumps(report,indent=2)+"\n")
    print("BENCH_REPORT: views only, raw CPU presentation work and native frame interval, NO physical GPU/FPS claim")
    print(json.dumps(report,indent=2))
    raise SystemExit(0)

summary = {"scope":"stock technical controls and actual supplied R01 technical parity; visual acceptance HOLD","modes":[]}
for a,b,n in [("a","b",810),("a-slow","b-slow",3240)]:
    A, B = root/a/"trace.json", root/b/"trace.json"
    assert sha(A)==sha(B),f"{a}/{b}: exact trace mismatch"
    trace=json.loads(A.read_text()); assert len(trace)==n
    rest={}
    peak_delta=0.0
    for row in trace:
        joints={p[0]:p[1] for p in row[-1]}
        for group in spec["groups"]:
            anchor = joints[group["anchor"]]
            for path in group["stock_replaces"]:
                key=(row[1],group["key"],path)
                rf=relative(anchor,joints[path])
                first=rest.setdefault(key,rf)
                delta=max(abs(x-y) for x,y in zip(first,rf))
                peak_delta=max(delta,peak_delta)
                assert delta < .001, f"{group['key']}: relative transform changed {path} delta {delta}"
    assert len({row[3] for row in trace})==2, "both facings"
    assert any(row[11] for row in trace) and any(row[12]>0 for row in trace) and any(row[13] for row in trace)
    summary["modes"].append(dict(a=a,b=b,samples=n,trace_sha256=sha(A),max_group_relative_delta=peak_delta))
A=read("a","trace.json")
C=read("c","trace.json")
assert len(A)==len(C)==810
hidden=set(spec["prop"]["stock_replaces"])
for i,(a,c) in enumerate(zip(A,C)):
    assert a[:-1]==c[:-1],f"partial prop changed stock simulation-independent pose/anchor at sample {i}"
    assert len(a[-1])==len(c[-1])
    for j,k in zip(a[-1],c[-1]):
        if j[0] in hidden:
            assert j[:2]==k[:2] and j[3:]==k[3:] and k[2] is False
        else:
            assert j==k
summary["partial_prop"]={"samples":810,"stock_drawables_hidden":sorted(hidden),
    "candidate":read("c","partial-prop.json"),"status":"complete existing prop only; body remains stock"}
summary["stock_registration"]=read("a","registration-stock.json")
assert summary["stock_registration"]["entries"]==544 and summary["stock_registration"]["drawable_parts"]==26
covered=[p for g in spec["groups"] for p in g["stock_replaces"]]+spec["prop"]["stock_replaces"]
actual=[p["path"] for p in summary["stock_registration"]["parts"] if p["shape"]!=0]
assert len(set(covered))==len(covered)==26 and set(actual)==set(covered)
summary["mounted"]=[]
for a,d,n in [("a","d",810),("a-slow","d-slow",3240)]:
    assert sha(root/a/"trace.json")==sha(root/d/"trace.json"), f"{d} stock trace differs"
    trace=read(d,"mounted-trace.json")
    assert len(trace)==n
    assert all(v[2]["parts"]==17 and v[2]["stock_hidden"] for v in trace)
    for _,_,probe in trace:
        assert len(probe["mounts"])==17
        for key,xf,tint,offset in probe["mounts"]:
            assert offset==([0.0,-8.0] if key=="cape_back" else [0.0,0.0]),"unexpected art-only offset"
    max_error=max(v[2]["anchor_error"] for v in trace)
    assert max_error<.001
    native_draw_counts=[v[2]["draw_count_last_frame"] for v in trace]
    assert set(native_draw_counts)<= {0,17}, "unexpected region draws"
    if any(native_draw_counts): assert native_draw_counts[6:]==[17]*(n-6)
    overlaps=[{"frame":v[0],"actor":v[1],"groups":v[2]["hp_hull_possible"]} for v in trace if v[2]["hp_hull_possible"]]
    summary["mounted"].append(dict(a=a,d=d,samples=n,trace_sha256=sha(root/d/"trace.json"),
        max_anchor_error=max_error,native_draw_counts=sorted(set(native_draw_counts)),
        max_flash=max(v[2]["flash"] for v in trace),min_alpha=min(v[2]["alpha"] for v in trace),
        possible_hp_hull_overlaps=overlaps))
    assert max(v[2]["flash"] for v in trace)>0.5 and min(v[2]["alpha"] for v in trace)==0
(root/"TRACE-SUMMARY.json").write_text(json.dumps(summary,indent=2)+"\n")
print("TRACE_PARITY_PASS:",[(r["samples"],r["trace_sha256"],r["max_group_relative_delta"]) for r in summary["modes"]])
print("PARTIAL_PROP_810_PASS: three stock drawables hidden; all existing joints/feet/HP/events unchanged")
print("R01_MOUNTED_TECHNICAL_PASS_ONLY:",[(r["samples"],r["max_anchor_error"],len(r["possible_hp_hull_overlaps"])) for r in summary["mounted"]])
print("R01_VISUAL_HOLD: actual screenshots/animation and owner approval required.")
