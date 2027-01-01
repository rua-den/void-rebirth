"""Validate native proof artifacts only; no source/game edits or FPS qualification."""
from __future__ import annotations
import hashlib,json,math,pathlib,statistics,struct,sys

root=pathlib.Path(sys.argv[1])
dims=tuple(map(int,sys.argv[2].split("x")))
assert dims in {(1920,1080),(1280,720)}
def read(p): return json.loads(p.read_text())
def digest(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def png(p):
    b=p.read_bytes()
    assert b[:8]==b"\x89PNG\r\n\x1a\n" and b[12:16]==b"IHDR",p
    assert struct.unpack(">II",b[16:24])==dims,(p,"bad native dimensions")
    return hashlib.sha256(b).hexdigest()
def close(a,b): return math.isclose(a,b,abs_tol=1e-4)
def valid_run(p, mode, count):
    r=read(p/"result.json")
    assert r["passed"] and r["checks"]>0 and r["mode"]==mode and r["expected_idle_count"]==count
    assert tuple(r["dims"])==dims and r["display"].lower()=="x11",r
    assert ("llvmpipe" in r["renderer"].lower() or "softpipe" in r["renderer"].lower()) and r["renderer_vendor"] and r["renderer_api_version"],r
    assert r["render_method"]=="gl_compatibility" and r["render_driver"].lower()=="opengl3",r
    assert r["engine"]=="4.8-stable (official)" and r["engine_hash"].startswith("6b1d9928d") and (r["engine_major"],r["engine_minor"],r["engine_status"],r["engine_build"])==(4,8,"stable","official"),r
    assert close(r["camera_scale"],.664601743*dims[0]/1920),r
    return r
def sample_metrics(values):
    values=sorted(values)
    assert len(values)==60 and all(isinstance(x,int) and x>0 for x in values)
    return {"samples":len(values),"median_us":statistics.median(values),"p95_us":values[math.ceil(.95*len(values))-1],"p99_us":values[math.ceil(.99*len(values))-1]}
summary={"dims":dims,"unproven":["accelerated_native_clocks","natural_guard_exposure_path","native_corrupt_asset_fallback","shipping_linux_PCK_export","physical_hardware_qualification"],"trace_scope":"Selected deterministic actor snapshot fields (identity, position, HP/max HP, motion, combat stats, facing, effect timing), selected action/event fields (identities, amount/applied damage, action/impact timing, selected area radius/count), selected profile/rewards/items. Contact witness binds actor/event and actual projection row. Not all host state, complete trajectory/shape/cue geometry or full gameplay authority.","timing_scope":"Software CI GL wall interval incl scheduling/presentation, no PNG I/O in sampled window; not physical-device FPS","arms":{}}
for arm,count in (("baseline",2),("candidate",4)):
    p=root/arm/"stage";r=valid_run(p,"stage",count)
    trace=read(p/"stage-trace.json")
    perf=read(p/"software-frame-latency.json")
    assert len(trace)==146 and len(perf)==120
    images={f.name:png(f) for f in p.glob("*.png")}
    expected={f"{side}-idle-{i:03}.png" for side in ["left","right"] for i in range(72)}
    expected|={f"{side}-{name}.png" for side in ["left","right"] for name in ["painted","threshold","windup","contact","hurt","death"]}
    assert set(images)==expected,(set(images)-expected,expected-set(images))
    metrics={}
    for side in ["right","left"]:
        samples=[row for row in trace if row["side"]==side and "sample" in row]
        assert [row["sample"] for row in samples]==list(range(72))
        for i,row in enumerate(samples):
            assert close(row["t"],i/30)
            for j,(who,w,mid,offset) in enumerate((("grunt",256,(0,768),(-128,-202)),("quarry_colossus",512,(512,1536),(-256,-404)))):
                o=row["rows"][j]; frame=i//(18 if count==4 else 36)
                locs=[(0,0),mid,(w,0),mid] if count==4 else [(0,0),(w,0)]
                assert o["id"]==who and o["animation"]=="idle" and o["frame"]==frame
                assert o["rect"]==[*locs[frame],w,w]
                assert o["scale"]==([1,1] if side=="right" else [-1,1])
                assert o["position"]==samples[0]["rows"][j]["position"]
                assert tuple(o["offset"])==offset==tuple(samples[0]["rows"][j]["offset"])
                # Explicit phase clock progression, independent of SpriteFrames playback.
                assert close(o["clock"]-samples[0]["rows"][j]["clock"],i/30)
                if who=="grunt":
                    grips=[(12.834,-21.459),(17.5,-29.5),(19.947,-34.306),(17.5,-29.5)] if count==4 else [(12.834,-21.459),(19.947,-34.306)]
                    assert o["behind"] and all(close(a,b) for a,b in zip(o["grip"],grips[frame]))
                    assert o["prop_offset"]==[-110,-166] and close(o["prop_rotation"],0) and all(close(x,.1583333333) for x in o["prop_scale"])
                    assert o["prop_texture"].endswith("/equipment/grunt-cleaver.png")
        video=read(p/f"{side}-video.json")["streams"][0]
        assert (video["width"],video["height"],video["avg_frame_rate"],int(video["nb_frames"]))==(*dims,"30/1",72),video
        assert images[f"{side}-idle-000.png"]!=images[f"{side}-idle-036.png"]
        if count==4:
            assert len({images[f"{side}-idle-{i:03}.png"] for i in (0,18,36)})==3
        cue=next(row for row in trace if row["side"]==side and "windup" in row)
        assert cue["windup"]["animation"]=="windup" and cue["windup"]["rect"]==[0,1536,512,512]
        assert all(row["animation"]=="attack" and row["frame"]==1 for row in cue["contact"])
        assert all(row["animation"]=="hurt" and row["frame"]==1 for row in cue["hurt"])
        assert all(row["animation"]=="death" and row["frame"]==2 for row in cue["death"])
        assert cue["guard_before_death"] is True and cue["guard_after_death"] is False
        metrics[side]=sample_metrics([x["wall_us"] for x in perf if x["side"]==side])
    routes={}
    for mode in ["grunt-route","colossus-route"]:
        q=root/arm/mode;valid_run(q,mode,count);v=read(q/"route-visual.json");f=read(q/"route-final.json")
        assert v["seen_form"] and v["seen_contact"] and f["completed"] and f["duplicate_rewards"]==0 and f["rewards"]
        assert v["start_wave"]==(21 if mode=="colossus-route" else 11)
        assert v["seed"]==11
        if mode=="colossus-route":
            assert v["painted_above_half"] and {"painted","motion","contact"}<=set(v["pictures"])
        else:
            assert {"motion","contact"}<=set(v["pictures"])
        clip=read(q/"route-contact-samples.json")
        assert 8<=len(clip)<=30
        assert [x["tick"] for x in clip]==[clip[0]["tick"]+2*i for i in range(len(clip))]
        assert clip[0]["tick"]==v["pictures"]["contact"]
        assert set(x.name for x in q.glob("*.png"))=={f"route-{key}.png" for key in v["pictures"]}|{f"route-clip-{i:03}.png" for i in range(len(clip))}
        stream=read(q/"route-video.json")["streams"][0]
        assert (stream["width"],stream["height"],stream["avg_frame_rate"],int(stream["nb_frames"]))==(*dims,"30/1",len(clip))
        for x in q.glob("*.png"): png(x)
        rows=[json.loads(line) for line in (q/"route-ticks.jsonl").read_text().splitlines()]
        assert len(rows)==f["tick"] and [line[0] for line in rows]==list(range(f["tick"]))
        assert [line[1][1] for line in rows]==list(range(1,f["tick"]+1))
        assert all(line[5] is True for line in rows)
        witness=v["contact_witness"]
        assert witness["profile"]==v["profile"] and witness["kind"] in {"attack_hit","projectile_released"}
        assert witness["snapshot_tick"]==witness["processed_tick"]+1==v["pictures"]["contact"] and witness["event_tick"]==witness["processed_tick"]
        line=rows[witness["processed_tick"]]
        assert any(e[2]==witness["event_id"] and e[3]==witness["event_tick"] and e[4]==witness["kind"] and e[5]==witness["actor"] for e in line[2]),witness
        assert any(a[0]==witness["actor"] and a[1]==witness["profile"] for a in line[1][3]),witness
        assert any(x["actor"]==witness["actor"] and x["id"]==witness["profile"] and x["animation"]=="attack" and x["frame"]==1 for x in clip[0]["views"]),witness
        routes[mode]={"ticks":f["tick"],"reward_count":len(f["rewards"]),"trace_sha256":digest(q/"route-ticks.jsonl"),"final_sha256":digest(q/"route-final.json"),"visual":v}
    summary["arms"][arm]={"renderer":r["renderer"],"stage_native_images":len(images),"clip_frames_per_facing":72,"wall_latency":metrics,"actual_route":routes}
for mode in ["grunt-route","colossus-route"]:
    a=root/"baseline"/mode;b=root/"candidate"/mode
    for name in ["route-ticks.jsonl","route-final.json"]:
        assert (a/name).read_bytes()==(b/name).read_bytes(),(mode,name,"actual gameplay authority drift")
# Verify cross-arm starting positions and pivots independently of PNG hashes.
for side in ["left","right"]:
    starts=[]
    for arm in ["baseline","candidate"]:
        row=next(r for r in read(root/arm/"stage/stage-trace.json") if r["side"]==side and r.get("sample")==0)
        starts.append([(x["id"],x["position"],x["offset"],x["scale"]) for x in row["rows"]])
    assert starts[0]==starts[1],(side,starts)
# The candidate endpoints should render identically on the same software runner.
# This is a strong pixel check; failure requires review, not suppression.
for side in ["left","right"]:
    for i in [0,36]:
        a=root/"baseline/stage"/f"{side}-idle-{i:03}.png"
        b=root/"candidate/stage"/f"{side}-idle-{i:03}.png"
        assert digest(a)==digest(b),(side,i,"endpoint framebuffer drift")
summary["selected_authority_fields_byte_identical"]=True
summary["endpoint_framebuffers_byte_identical"]=True
(root/"proof-summary.json").write_text(json.dumps(summary,indent=2)+"\n")
print(json.dumps(summary,indent=2))
print("R01_IDLE_NATIVE_VALIDATION PASS")
