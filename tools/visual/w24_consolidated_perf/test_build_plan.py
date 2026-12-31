"""Synthetic unit tests only; never dispatch native runner or report measurements."""
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import build_plan as b
import validate as v

IDENTITY=dict(source_commit="a"*40,source_tree="b"*40,probe_sha256="c"*64,engine_sha256="d"*64,engine_version=v.ENGINE)
HOST={"os":"synthetic","arch":"synthetic","cpu":"synthetic","cpu_count":1}
REVIEW=dict(reviewed=True,reviewer="synthetic fixture",review_ref="synthetic only")

def put(path,data): path.write_text(json.dumps(data)+"\n")

class PlanPrepTests(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup)
        self.root=Path(self.tmp.name)
        self.case=next(c for c in b.cases() if c["id"]=="a08-w10")
    def pair(self,live=range(40,49)):
        c=self.case
        for mode in ("stock","r01"):
            d=self.root/f"fixed_{mode}";d.mkdir(exist_ok=True)
            put(d/"start.json",dict(area=c["area"],wave=c["wave"],level=c["level"],seed=11,time_scale=1,
                profile={"last_character_id":"test","characters":{"test":{"run_seed":11,"level":80,"earned_attribute_points":100,
                    "attribute_allocations":{"str":45,"vit":55,"agi":0,"int":0}}}}))
            rows=[]
            for i in range(1,121):
                ids=[p for p in c["required_profiles"] if p!="lesson_rift" or i in live]
                actors=[[[1,j+1],p,"",[0,0],100,100,1,1] for j,p in enumerate(ids)]
                rows.append([i-1,[1,i,True,actors],[],c["wave"],0,1,1])
            (d/"ticks.jsonl").write_text("".join(json.dumps(r)+"\n" for r in rows))
            put(d/"final.json",{"receipts":[{}]})
            put(d/"route.json",{"integrated":mode=="r01","completed":True,"failure":False,"start_wave":c["wave"],"tick":120,"reward_count":1})
            (d/"run.log").write_text("GRUNT_LIVE_RESULT PASS\n")
            put(d/"scout.json",dict(**IDENTITY,**REVIEW,host=HOST,host_sha256=v.digest_json(HOST),
                kind="native_fixed_scout",exit_code=0,flags=v.flags(c,mode,"fixed"),
                files={f:v.sha256(d/f) for f in v.FIXED_FILES}))
    def test_route_set_exact(self):
        defs=list(b.cases()); ids=[p for c in defs for p in c["required_profiles"]]
        self.assertEqual(len(defs),16);self.assertEqual(set(ids),v.PROFILES);self.assertEqual(len(ids),33)
        self.assertEqual(next(c for c in defs if c["id"]=="a04-w14")["strength_percent"],50)
        self.assertEqual(next(c for c in defs if c["id"]=="a06-w21")["strength_percent"],65)
    def test_short_rift_logically_available_not_performance(self):
        self.pair()
        p=b.scout_pair(self.root,self.case,IDENTITY,HOST)
        self.assertEqual(p["target_tick"],90)
        self.assertEqual(p["availability"]["lesson_rift"],dict(first=40,last=48,distinct=9))
    def test_shorter_than_three_refused(self):
        self.pair(range(40,42))
        with self.assertRaisesRegex(v.Invalid,"logical ticks"): b.scout_pair(self.root,self.case,IDENTITY,HOST)
    def test_post_target_id_refused(self):
        self.pair(range(100,110))
        with self.assertRaisesRegex(v.Invalid,"logical ticks"): b.scout_pair(self.root,self.case,IDENTITY,HOST)
    def test_rehashed_authority_mismatch_refused(self):
        self.pair()
        f=self.root/"fixed_r01"/"final.json";put(f,{"receipts":[{"changed":True}]})
        m=f.parent/"scout.json";a=v.read(m);a["files"][f.name]=v.sha256(f);put(m,a)
        with self.assertRaisesRegex(v.Invalid,"authority bytes differ"): b.scout_pair(self.root,self.case,IDENTITY,HOST)
    def test_wrong_source_refused(self):
        self.pair();f=self.root/"fixed_stock"/"scout.json";a=v.read(f);a["source_commit"]="0"*40;put(f,a)
        with self.assertRaisesRegex(v.Invalid,"identity mismatch"): b.scout_pair(self.root,self.case,IDENTITY,HOST)
    def test_missing33_refused_before_stage_read(self):
        with self.assertRaisesRegex(v.Invalid,"33 exact stage"): b.stage_entries(self.root,self.root,{},IDENTITY)
    def test_wrong_renderer_host_refused(self):
        f=self.root/"renderer.json";put(f,dict(**IDENTITY,host=HOST,host_sha256="x"))
        with self.assertRaisesRegex(v.Invalid,"host differs"): b.reviewed_renderer(self.root,dict(**REVIEW,receipt=f.name,sha256=v.sha256(f)),IDENTITY,HOST)
    def test_synthetic_intake_cannot_build_native_plan(self):
        with patch.object(b,"check_source") as check:
            with self.assertRaisesRegex(v.Invalid,"synthetic intake forbidden"):
                b.build(self.root,self.root,self.root,{"kind":"synthetic"})
            check.assert_not_called()
    def test_registry_blocks_before_engine(self):
        with patch.object(v,"check_registry",side_effect=v.Invalid("registry incomplete")),patch.object(b.subprocess,"check_output") as cmd:
            with self.assertRaisesRegex(v.Invalid,"registry incomplete"): b.check_source(self.root,self.root)
            cmd.assert_not_called()

    def frozen(self):
        binding=dict(cases=[{"id":"synthetic"}],atlas_evidence={},renderer={"renderer":"synthetic"},intake_sha256="e"*64,
                     host=HOST,archives={},scouts={})
        d=v.digest_json(binding)
        plan=dict(**IDENTITY,host=HOST,host_sha256=v.digest_json(HOST),reviewed_preflight_sha256=d,
            cases=binding["cases"],atlas_evidence=binding["atlas_evidence"],**binding["renderer"],
            min_exact_ticks_per_profile=3,min_exact_samples_per_arm=10)
        receipt=dict(host=HOST,host_sha256=v.digest_json(HOST),reviewed_preflight=binding,
                     reviewed_preflight_sha256=d,plan_sha256=v.digest_json(plan))
        return plan,receipt,binding

    def test_frozen_host_binding(self):
        plan,receipt,binding=self.frozen()
        b.require_frozen_preflight(plan,receipt,binding,IDENTITY,HOST)
        foreign={**HOST,"cpu":"foreign"}
        with self.assertRaisesRegex(v.Invalid,"host mismatch"):
            b.require_frozen_preflight(plan,receipt,binding,IDENTITY,foreign)

    def test_rehashed_plan_cannot_replace_preflight(self):
        plan,receipt,binding=self.frozen()
        changed={**binding,"intake_sha256":"f"*64}
        with self.assertRaisesRegex(v.Invalid,"preflight"):
            b.require_frozen_preflight(plan,receipt,changed,IDENTITY,HOST)

    def test_rehashed_plan_cannot_change_required_routes(self):
        plan,receipt,binding=self.frozen()
        plan["cases"]=[{"id":"different"}];receipt["plan_sha256"]=v.digest_json(plan)
        with self.assertRaisesRegex(v.Invalid,"route or stage"):
            b.require_frozen_preflight(plan,receipt,binding,IDENTITY,HOST)

    def test_archive_bytes_digest_mutation_rejected(self):
        d=self.root/"stage-archives";d.mkdir();records={}
        for idx,profile in enumerate(sorted(v.PROFILES)):
            name=f"r01-parts-{idx}";f=d/(name+".zip");f.write_bytes(profile.encode())
            sha=v.sha256(f);records[profile]=dict(id=idx+1,name=name,archive_sha256=sha,provider_digest="sha256:"+sha)
        r=self.root/"stage-archives.json";put(r,records);att=dict(receipt=r.name,sha256=v.sha256(r))
        self.assertEqual(len(b.archive_binding(self.root,att)["records"]),33)
        (d/"r01-parts-0.zip").write_bytes(b"tampered")
        with self.assertRaisesRegex(v.Invalid,"archive bytes mismatch"):b.archive_binding(self.root,att)

if __name__=="__main__": unittest.main()
