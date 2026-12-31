"""Synthetic diagnostic controls only; no measured data and no native dispatch."""
import copy
import csv
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
import validate as v


def write_json(path, value):
    path.write_text(json.dumps(value, sort_keys=True) + "\n", encoding="utf-8")


def synthetic_plan():
    roster = sorted(v.PROFILES)
    base = dict(schema_version=1, kind="synthetic", source_commit="a"*40, source_tree="b"*40,
                probe_sha256="c"*64, engine_sha256="d"*64, min_exact_ticks_per_profile=3, min_exact_samples_per_arm=10, campaign_id="e"*32, renderer_vendor="synthetic", renderer_api_version="synthetic", engine_version="4.8.stable.official.6b1d9928d", renderer="synthetic only",
                render_method="gl_compatibility", window=[1920,1080], fps_cap=60, vsync=0, cache=False,
                atlas_evidence={p: {"synthetic": True} for p in roster})
    base["cases"] = [dict(id=f"diagnostic-{speed}", area="area_01", wave=29, level=29,
                          strength_percent=50, seed=11, speed=speed, target_tick=50,
                          required_profiles=roster) for speed in (1,4)]
    return base


def write_receipt(d, plan, case, flags, ordinal, files):
    host={"os":"synthetic","arch":"synthetic","cpu":"synthetic","cpu_count":1}
    write_json(d/"run.json", dict(kind=plan["kind"], source_commit=plan["source_commit"],
        source_tree=plan["source_tree"], probe_sha256=plan["probe_sha256"], plan_sha256=v.digest_json(plan),
        fixture_sha256=v.digest_json(case), engine_version=plan["engine_version"], engine_sha256=plan["engine_sha256"], ordinal=ordinal,
        start_ns=10_000_000_000*case["speed"]+ordinal*1_000_000_000, finish_ns=10_000_000_000*case["speed"]+ordinal*1_000_000_000+500_000_000, exit_code=0, flags=flags, campaign_id=plan["campaign_id"], host=host, host_sha256=v.digest_json(host),
        files={name: v.sha256(d/name) for name in files}))


def synthetic_packet(root, plan):
    for case in plan["cases"]:
        directory=root/case["id"]; directory.mkdir()
        start=dict(area=case["area"], wave=case["wave"], level=case["level"], seed=11, time_scale=1,
                   profile={"last_character_id":"char_1","characters":{"char_1":{"run_seed":11,"level":case["level"],"earned_attribute_points":10,"attribute_allocations":{"str":5,"vit":5,"agi":0,"int":0}}}})
        for mode in ("stock", "r01"):
            d=directory/("fixed_"+mode); d.mkdir(); write_json(d/"start.json",start)
            (d/"ticks.jsonl").write_text("".join(json.dumps([i,[1,i+1,True,[[[1,index+1],p,"",[0,0],100,100,1,1] for index,p in enumerate(sorted(v.PROFILES))]],[],29,0,1,1])+"\n" for i in range(60)));write_json(d/"final.json",{"synthetic":True,"receipts":[{}]})
            write_json(d/"route.json",{"integrated":mode=="r01","completed":True,"failure":False,"start_wave":29,"tick":60,"reward_count":1})
            (d/"run.log").write_text("GRUNT_LIVE_RESULT PASS\n")
            write_receipt(d,plan,case,v.flags(case,mode,"fixed"),0 if mode=="stock" else 1,v.FIXED_FILES)
        for ordinal, name in enumerate(v.ORDER,2):
            mode="r01" if name.startswith("r01") else "stock"; d=directory/name; d.mkdir()
            write_json(d/"start.json",start); (d/"run.log").write_text("GRUNT_LIVE_RESULT PASS\n")
            rows=[]; observations=[]
            for frame,tick in enumerate(range(30,51)):
                profile_counts={p: dict(live=1,dying=0,atlas_live=int(mode=="r01"),atlas_dying=0,
                    windup=0,attack=0,guard=0,elite=0,enraged=0) for p in v.PROFILES}
                observations.append(dict(frame=frame,tick=tick,wave=29,profiles=profile_counts))
                row={key:0 for key in v.CSV_FIELDS};row.update(wall_us=10000,tick=tick,wave=29,live=33,grunt_live=1,
                    bound=int(mode=="r01"),mounted_live=int(mode=="r01"),drawn_live=int(mode=="r01"),draws=100,nodes=1000,
                    texture_bytes=1024,video_bytes=0,pipeline_us=120,steps=1)
                rows.append(row)
            with (d/"frames.csv").open("w",newline="") as f:
                w=csv.DictWriter(f,fieldnames=v.CSV_FIELDS);w.writeheader();w.writerows(rows)
            (d/"profiles.jsonl").write_text("".join(json.dumps(o)+"\n" for o in observations))
            write_json(d/"perf-meta.json",dict(start_tick=30,last_tick=50,target_tick=50,clarity=False,speed=case["speed"],
                integrated=mode=="r01",candidate=mode=="r01",frames=21,window="(1920, 1080)",renderer=plan["renderer"],
                fps_cap=60,vsync=0,arena_scale=0.6646,cache=False,mounted_total=int(mode=="r01"),reward_count=0,state=1,
                w24_instrumentation="exact-profile-v1",render_method="gl_compatibility",renderer_vendor="synthetic",renderer_api_version="synthetic",display="synthetic"))
            write_receipt(d,plan,case,v.flags(case,mode,"timed"),ordinal,v.TIMED_FILES)


class ValidatorTests(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup)
        self.root=Path(self.tmp.name);self.plan=synthetic_plan();synthetic_packet(self.root,self.plan)
    def compare(self): return v.compare_packet(self.plan,self.root,allow_synthetic=True)
    def bad(self):
        with self.assertRaises(v.Invalid): self.compare()
    def alter(self, rel, change):
        path=self.root/rel; data=json.loads(path.read_text());change(data);write_json(path,data)
        if path.name!="run.json":
            receipt=path.parent/"run.json"; row=json.loads(receipt.read_text());row["files"][path.name]=v.sha256(path);write_json(receipt,row)
    def test_valid_shape_is_diagnostic_only(self):
        out=self.compare();self.assertEqual(out["status"],"SYNTHETIC_DIAGNOSTIC_ONLY");self.assertFalse(out["certified"])
    def test_synthetic_without_opt_in_refused(self):
        with self.assertRaises(v.Invalid): v.compare_packet(self.plan,self.root)
    def test_24_gate(self):
        self.plan["atlas_evidence"].pop("charger");self.bad()
    def test_unknown_id_gate(self):
        self.plan["atlas_evidence"]["duplicate_fake"]=self.plan["atlas_evidence"].pop("caster");self.bad()
    def test_missing_arm(self):
        (self.root/"diagnostic-1/r01_2/run.json").unlink();self.bad()
    def test_mode_and_legacy_confusion(self):
        self.alter("diagnostic-1/r01_1/perf-meta.json",lambda d:d.update(integrated=False,clarity=True));self.bad()
    def test_source_receipt_mismatch(self):
        self.alter("diagnostic-1/r01_1/run.json",lambda d:d.update(source_commit="0"*40));self.bad()
    def test_duplicate_ordinal(self):
        self.alter("diagnostic-1/r01_2/run.json",lambda d:d.update(ordinal=3));self.bad()
    def test_stale_fixture(self):
        self.alter("diagnostic-1/stock1/start.json",lambda d:d.update(wave=28));self.bad()
    def test_partial_tick_interval(self):
        self.alter("diagnostic-1/stock1/perf-meta.json",lambda d:d.update(last_tick=49));self.bad()
    def test_actual_stock_nonzero_atlas(self):
        d=self.root/"diagnostic-1/stock1"; p=d/"profiles.jsonl";a=[json.loads(x) for x in p.read_text().splitlines()];a[0]["profiles"]["charger"]["atlas_live"]=1;p.write_text("".join(json.dumps(x)+"\n" for x in a));self.alter("diagnostic-1/stock1/run.json",lambda r:r["files"].update({"profiles.jsonl":v.sha256(p)}));self.bad()
    def test_mixed_machine(self):
        def change(r):
            r['host']['cpu']='different synthetic CPU';r['host_sha256']=v.digest_json(r['host'])
        self.alter("diagnostic-1/r01_1/run.json",change);self.bad()
    def test_one_exact_tick_is_insufficient(self):
        for name in v.ORDER:
            d=self.root/'diagnostic-4'/name
            with (d/'frames.csv').open() as f: rows=list(csv.DictReader(f))
            observations=[json.loads(x) for x in (d/'profiles.jsonl').read_text().splitlines()]
            even=name.startswith('stock');ticks=[tick for tick in range(30 if even else 31,50,2) for _ in range(2)]+[50]
            for index,(row,o,tick) in enumerate(zip(rows,observations,ticks)):
                row['tick']=str(tick);o['tick']=tick
                if index:row['steps']=str(tick-ticks[index-1])
            with (d/'frames.csv').open('w',newline='') as f:
                w=csv.DictWriter(f,fieldnames=v.CSV_FIELDS);w.writeheader();w.writerows(rows)
            (d/'profiles.jsonl').write_text(''.join(json.dumps(o)+'\n' for o in observations));self.alter(f'diagnostic-4/{name}/perf-meta.json',lambda m:m.update(start_tick=ticks[0]))
            self.alter(f'diagnostic-4/{name}/run.json',lambda r:r['files'].update({k:v.sha256(d/k) for k in ('frames.csv','profiles.jsonl')}))
        out=self.compare();self.assertEqual(out['cases']['diagnostic-4']['exact']['status'],'INSUFFICIENT_MATCHED_NATIVE_COHORTS')
    def alter_frame_pair(self, rel, change):
        d=self.root/rel
        with (d/'frames.csv').open() as f: rows=list(csv.DictReader(f))
        observations=[json.loads(x) for x in (d/'profiles.jsonl').read_text().splitlines()]
        change(rows,observations)
        with (d/'frames.csv').open('w',newline='') as f:
            w=csv.DictWriter(f,fieldnames=v.CSV_FIELDS);w.writeheader();w.writerows(rows)
        (d/'profiles.jsonl').write_text(''.join(json.dumps(o)+'\n' for o in observations))
        self.alter(rel+'/run.json',lambda r:r['files'].update({k:v.sha256(d/k) for k in ('frames.csv','profiles.jsonl')}))
    def test_steps_must_match_tick_delta(self):
        self.alter_frame_pair('diagnostic-1/stock1',lambda rows,_:rows[1].update(steps=0));self.bad()
    def test_accumulator_frame_cap(self):
        self.alter_frame_pair('diagnostic-1/stock1',lambda rows,_:rows[0].update(deferred_steps=6));self.bad()
    def test_sampled_wave_matches_fixed_authority(self):
        def mutate(rows,observations):
            rows[1]['wave']=30;observations[1]['wave']=30
        self.alter_frame_pair('diagnostic-1/stock1',mutate);self.bad()
    def test_wall_span_cannot_exceed_execution_receipt(self):
        self.alter_frame_pair('diagnostic-1/stock1',lambda rows,_:rows[1].update(wall_us=900000000));self.bad()
    def test_impossible_pipeline_span_rejected(self):
        self.alter_frame_pair('diagnostic-1/stock1',lambda rows,_:rows[0].update(pipeline_us=900000000));self.bad()
    def test_pipeline_after_warmup_cannot_exceed_frame_wall(self):
        self.alter_frame_pair('diagnostic-1/stock1',lambda rows,_:rows[1].update(pipeline_us=10001));self.bad()
    def test_live_profile_absent_from_paired_authority_tick(self):
        for mode in ('stock','r01'):
            d=self.root/('diagnostic-1/fixed_'+mode);p=d/'ticks.jsonl'
            rows=v.jsonl(p);rows[30][1][3]=[a for a in rows[30][1][3] if a[1]!='charger']
            p.write_text(''.join(json.dumps(x)+'\n' for x in rows))
            self.alter('diagnostic-1/fixed_'+mode+'/run.json',lambda r:r['files'].update({'ticks.jsonl':v.sha256(p)}))
        self.bad()
    def test_live_profile_count_must_match_paired_authority_tick(self):
        for mode in ('stock','r01'):
            d=self.root/('diagnostic-1/fixed_'+mode);p=d/'ticks.jsonl'
            rows=v.jsonl(p);actor=copy.deepcopy(next(a for a in rows[30][1][3] if a[1]=='charger'))
            actor[0]=[1,9999];rows[30][1][3].append(actor)
            p.write_text(''.join(json.dumps(x)+'\n' for x in rows))
            self.alter('diagnostic-1/fixed_'+mode+'/run.json',lambda r:r['files'].update({'ticks.jsonl':v.sha256(p)}))
        self.bad()
    def boss_fixed_case(self):
        case=dict(self.plan['cases'][0],wave=30)
        directory=self.root/'diagnostic-1'
        for ordinal,mode in enumerate(('stock','r01')):
            d=directory/('fixed_'+mode)
            start=v.read(d/'start.json');start['wave']=30;write_json(d/'start.json',start)
            route=v.read(d/'route.json');route['start_wave']=30;write_json(d/'route.json',route)
            ticks=v.jsonl(d/'ticks.jsonl');boss_rows=[]
            for i,row in enumerate(ticks,1):
                row[3]=30
                enemy=[a for a in row[1][3] if a[1]=='hollow_warden'][0]
                body=[enemy[0],enemy[4],enemy[5],0,10000]
                if i==60:
                    row[2].append([1,'char_1',1,i-1,'actor_died',enemy[0]])
                    row[1][3].remove(enemy);body=[]
                boss_rows.append([i,body,[[a[0],a[1]] for a in row[1][3] if a[1]!='hollow_warden'],False,1,0,[]])
            for name,rows in [('ticks.jsonl',ticks),('boss-state.jsonl',boss_rows)]:
                (d/name).write_text(''.join(json.dumps(x)+'\n' for x in rows))
            write_receipt(d,self.plan,case,v.flags(case,mode,'fixed'),ordinal,(*v.FIXED_FILES,'boss-state.jsonl'))
        return directory,case
    def test_boss_fixed_valid_schema(self):
        directory,case=self.boss_fixed_case()
        self.assertEqual(v.fixed_pair(directory,self.plan,case)[0]['status'],'FIXED_AUTHORITATIVE_PARITY')
    def test_boss_equal_empty_trace_rejected(self):
        directory,case=self.boss_fixed_case()
        for mode in ('stock','r01'):
            d=directory/('fixed_'+mode);(d/'boss-state.jsonl').write_text('')
            self.alter('diagnostic-1/fixed_'+mode+'/run.json',lambda r:r['files'].update({'boss-state.jsonl':v.sha256(d/'boss-state.jsonl')}))
        with self.assertRaises(v.Invalid):v.fixed_pair(directory,self.plan,case)
    def test_boss_equal_truncated_trace_rejected(self):
        directory,case=self.boss_fixed_case()
        for mode in ('stock','r01'):
            d=directory/('fixed_'+mode);p=d/'boss-state.jsonl';p.write_text(''.join(p.read_text().splitlines(keepends=True)[:-1]))
            self.alter('diagnostic-1/fixed_'+mode+'/run.json',lambda r:r['files'].update({'boss-state.jsonl':v.sha256(p)}))
        with self.assertRaises(v.Invalid):v.fixed_pair(directory,self.plan,case)
    def test_boss_equal_wrong_body_rejected(self):
        directory,case=self.boss_fixed_case()
        for mode in ('stock','r01'):
            d=directory/('fixed_'+mode);p=d/'boss-state.jsonl';rows=v.jsonl(p);rows[0][1][0]=[1,9999];p.write_text(''.join(json.dumps(x)+'\n' for x in rows))
            self.alter('diagnostic-1/fixed_'+mode+'/run.json',lambda r:r['files'].update({'boss-state.jsonl':v.sha256(p)}))
        with self.assertRaises(v.Invalid):v.fixed_pair(directory,self.plan,case)
    def test_timing_artifact_tampered(self):
        with (self.root/"diagnostic-1/stock1/frames.csv").open("a") as f:f.write("junk\n")
        self.bad()
    def test_zero_exact_cohorts_is_insufficient(self):
        d=self.root/"diagnostic-1/r01_1";p=d/"profiles.jsonl";a=[json.loads(x) for x in p.read_text().splitlines()]
        for o in a:o["profiles"]["charger"]["attack"]=1
        p.write_text("".join(json.dumps(x)+"\n" for x in a));self.alter("diagnostic-1/r01_1/run.json",lambda r:r["files"].update({"profiles.jsonl":v.sha256(p)}));out=self.compare();self.assertEqual(out["cases"]["diagnostic-1"]["exact"]["status"],"INSUFFICIENT_MATCHED_NATIVE_COHORTS")


if __name__=="__main__": unittest.main()
