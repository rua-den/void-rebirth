"""Synthetic negative controls. Every dispatch and network source mock, not actual timing."""
import contextlib,copy,pathlib,tempfile,time,unittest,os
from unittest.mock import patch,Mock
import hosted_campaign as h,build_plan as b,validate as v
from test_build_plan import IDENTITY,HOST,REVIEW
from test_hosted_campaign import gate,LOCK

class ExtraQA(unittest.TestCase):
 def setUp(self):
  self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup);self.d=pathlib.Path(self.tmp.name)
  self.binding=dict(identity=IDENTITY,host=HOST,host_sha256=v.digest_json(HOST),intake_sha256="d"*64,
                    archives={},scouts={},renderer={"renderer":"synthetic"},cases=[{"id":"synthetic-case"}],atlas_evidence={})
  self.plan=dict(**IDENTITY,host=HOST,host_sha256=v.digest_json(HOST),reviewed_preflight_sha256=v.digest_json(self.binding),
       cases=self.binding["cases"],atlas_evidence=self.binding["atlas_evidence"],**self.binding["renderer"],
       min_exact_ticks_per_profile=3,min_exact_samples_per_arm=10)
  self.receipt=dict(host=HOST,host_sha256=v.digest_json(HOST),reviewed_preflight=self.binding,
       reviewed_preflight_sha256=v.digest_json(self.binding),plan_sha256=v.digest_json(self.plan))
  self.lock=dict(**LOCK,host=HOST);self.lock["host_sha256"]=v.digest_json(HOST);self.lock["prep_start_monotonic_ns"]=time.monotonic_ns()
  self.gate={**gate("prep"),**{k:self.lock[k] for k in ("run_id","source_commit","source_tree","host_sha256","prep_lock_sha256")}}
  h.put(self.d/"plan.json",self.plan);h.put(self.d/"plan-receipt.json",self.receipt)
 def rewrite(self,plan=None,receipt=None):
  if plan is not None:h.put(self.d/"plan.json",plan)
  if receipt is not None:h.put(self.d/"plan-receipt.json",receipt)
 def mocks(self,*,locks=None,identities=None,hosts=None,wait=None,binding=None,dispatch=None,review_error=None,ready_error=None):
  stack=contextlib.ExitStack();self.addCleanup(stack.close)
  source=stack.enter_context(patch.object(h,"current_source",side_effect=identities or [IDENTITY]*3))
  host=stack.enter_context(patch.object(b,"host_identity",side_effect=hosts or [HOST]*3))
  lock=stack.enter_context(patch.object(h,"lock_read",side_effect=locks or [self.lock]*2))
  wait=stack.enter_context(patch.object(h,"wait_gate",side_effect=wait or (lambda *a:{"gate":"synthetic mocked approval"})))
  review=stack.enter_context(patch.object(h,"verify_review_seals",side_effect=review_error,return_value={"synthetic":"reviewed"}))
  pre=stack.enter_context(patch.object(b,"reviewed_preflight",return_value=self.binding if binding is None else binding))
  ready=stack.enter_context(patch.object(v,"readiness",side_effect=ready_error))
  run=stack.enter_context(patch.object(h,"run_once_with_deadline",side_effect=dispatch or self.fake_complete))
  return source,host,lock,wait,review,pre,ready,run
 def fake_complete(self,*args):
  result=self.d/"results"
  for name in ("fixed_stock","fixed_r01",*v.ORDER):
   p=result/"synthetic-case"/name;p.mkdir(parents=True,exist_ok=True)
   h.put(p/"run.json",{"host":HOST,"host_sha256":v.digest_json(HOST),"plan_sha256":v.digest_json(self.plan)})
  h.put(result/"qualification.json",{"status":"SYNTHETIC MOCK ONLY"})
 def execute(self):h.execute_phase(self.d,self.d,{},self.d)
 def untouched(self,run):
  run.assert_not_called();self.assertFalse((self.d/"execution-once.json").exists())
 def test_frozen_foreign_host_rejected_before_wait(self):
  p=copy.deepcopy(self.plan);q=copy.deepcopy(self.receipt);foreign={**HOST,"cpu":"foreign"}
  p.update(host=foreign,host_sha256=v.digest_json(foreign));q.update(host=foreign,host_sha256=v.digest_json(foreign),plan_sha256=v.digest_json(p));self.rewrite(p,q)
  *_,wait,review,pre,ready,run=self.mocks()
  with self.assertRaisesRegex(v.Invalid,"planning host"):self.execute()
  wait.assert_not_called();self.untouched(run)
 def test_wrong_plan_digest_rejected(self):
  self.rewrite(receipt={**self.receipt,"plan_sha256":"f"*64});*_,run=self.mocks()
  with self.assertRaisesRegex(v.Invalid,"plan digest"):self.execute()
  self.untouched(run)
 def test_missing_or_mismatched_gate(self):
  *_,run=self.mocks(wait=ValueError("bounded approval wait expired"))
  with self.assertRaisesRegex(ValueError,"expired"):self.execute()
  self.untouched(run)
 def test_prep_lock_changed_during_wait(self):
  *_,run=self.mocks(locks=[self.lock,{**self.lock,"prep_lock_sha256":"f"*64}])
  with self.assertRaisesRegex(v.Invalid,"prep changed"):self.execute()
  self.untouched(run)
 def test_source_changed_during_wait(self):
  *_,run=self.mocks(identities=[IDENTITY,{**IDENTITY,"source_commit":"b"*40}])
  with self.assertRaisesRegex(v.Invalid,"source/engine/host/plan changed"):self.execute()
  self.untouched(run)
 def test_host_changed_during_wait(self):
  *_,run=self.mocks(hosts=[HOST,{**HOST,"cpu":"other"}])
  with self.assertRaisesRegex(v.Invalid,"source/engine/host/plan changed"):self.execute()
  self.untouched(run)
 def test_receipt_modified_during_wait(self):
  def mutate(*a):self.rewrite(receipt={**self.receipt,"extra":"tamper"});return {"gate":"mock"}
  *_,run=self.mocks(wait=mutate)
  with self.assertRaisesRegex(v.Invalid,"source/engine/host/plan changed"):self.execute()
  self.untouched(run)
 def test_rehashed_preflight_content_drift(self):
  *_,run=self.mocks(binding={**self.binding,"intake_sha256":"f"*64})
  with self.assertRaisesRegex(v.Invalid,"reviewed preflight"):self.execute()
  self.untouched(run)
 def test_rehashed_plan_changed_threshold(self):
  p={**self.plan,"min_exact_ticks_per_profile":2};q={**self.receipt,"plan_sha256":v.digest_json(p)};self.rewrite(p,q);*_,run=self.mocks()
  with self.assertRaisesRegex(v.Invalid,"coverage threshold"):self.execute()
  self.untouched(run)
 def test_preflight_source_changes_after_readiness(self):
  *_,run=self.mocks(identities=[IDENTITY,IDENTITY,{**IDENTITY,"source_tree":"d"*40}])
  with self.assertRaisesRegex(v.Invalid,"changed after preflight"):self.execute()
  self.untouched(run)
 def test_no_native_readiness_no_dispatch(self):
  *_,run=self.mocks(ready_error=v.Invalid("actual stage invalid"))
  with self.assertRaisesRegex(v.Invalid,"stage invalid"):self.execute()
  self.untouched(run)
 def test_expired_execution_budget_no_dispatch(self):
  self.lock["prep_start_monotonic_ns"]=max(1,time.monotonic_ns()-(h.PREP_TO_RUN_DEADLINE_SECONDS+1)*10**9)
  *_,run=self.mocks()
  with self.assertRaisesRegex(v.Invalid,"insufficient execution envelope"):self.execute()
  self.untouched(run)
 def test_once_only_mock_success(self):
  *_,run=self.mocks();self.execute()
  self.assertEqual(run.call_count,1)
  self.assertEqual(v.read(self.d/"execution-verification.json")["status"],"HOST_BOUND_RESULT_REVIEW_REQUIRED")
  self.assertEqual(v.read(self.d/"execution-verification.json")["actual_receipts"],6)
  with self.assertRaisesRegex(v.Invalid,"retry"):self.execute()
  self.assertEqual(run.call_count,1)
 def test_mock_foreign_result_receipt_invalidates(self):
  def corrupt(*a):
   self.fake_complete();p=self.d/"results"/"synthetic-case"/"stock1"/"run.json";r=v.read(p);r["host"]={**HOST,"cpu":"foreign"};r["host_sha256"]=v.digest_json(r["host"]);h.put(p,r)
  *_,run=self.mocks(dispatch=corrupt)
  with self.assertRaisesRegex(v.Invalid,"actual leg host"):self.execute()
  self.assertEqual(v.read(self.d/"execution-verification.json")["status"],"HOST_OR_RECEIPT_MISMATCH_INVALID");self.assertTrue((self.d/"execution-once.json").exists());self.assertEqual(run.call_count,1)
 def test_mock_result_plan_digest_mismatch_invalid(self):
  def corrupt(*a):
   self.fake_complete();p=self.d/"results"/"synthetic-case"/"stock1"/"run.json";r=v.read(p);r["plan_sha256"]="f"*64;h.put(p,r)
  *_,run=self.mocks(dispatch=corrupt)
  with self.assertRaisesRegex(v.Invalid,"actual leg host or plan"):self.execute()
  self.assertEqual(v.read(self.d/"execution-verification.json")["status"],"HOST_OR_RECEIPT_MISMATCH_INVALID");self.assertEqual(run.call_count,1)
 def test_partial_failure_keeps_marker_without_retry(self):
  *_,run=self.mocks(dispatch=ValueError("mocked deadline timeout"))
  with self.assertRaisesRegex(ValueError,"timeout"):self.execute()
  self.assertEqual(v.read(self.d/"execution-verification.json")["status"],"PARTIAL_OR_FAILED")
  with self.assertRaisesRegex(v.Invalid,"retry"):self.execute()
  self.assertEqual(run.call_count,1)
 def test_missing_leg_even_runner_return_zero_invalid(self):
  def corrupt(*a):self.fake_complete();(self.d/"results"/"synthetic-case"/"stock1"/"run.json").unlink()
  *_,run=self.mocks(dispatch=corrupt)
  with self.assertRaisesRegex(v.Invalid,"complete native leg"):self.execute()
  self.assertEqual(v.read(self.d/"execution-verification.json")["status"],"HOST_OR_RECEIPT_MISMATCH_INVALID")
 def seal_fixture(self):
  e=self.d/"evidence";e.mkdir()
  raw=dict(kind="native_final_main_intake",scout_directories={"synthetic-case":"scouts/synthetic-case"},stage_archive_attestation={"receipt":"synthetic.json","sha256":"f"*64})
  review=dict(reviewed=True,reviewer="Advisor + QA",review_ref=self.gate["advisor_review_ref"]+" | "+self.gate["qa_review_ref"])
  h.put(self.d/"prep-approval.json",{"gate":self.gate,"approval_commit":"a"*40,"approval_blob":"b"*40})
  h.put(self.d/"intake-unreviewed.json",raw)
  for mode in ("fixed_stock","fixed_r01"):
   d=e/"scouts"/"synthetic-case"/mode;d.mkdir(parents=True)
   r={"synthetic":"original","reviewed":False};h.put(d/"scout-unreviewed.json",r);h.put(d/"scout.json",{**r,**review})
  r={"synthetic":"renderer","reviewed":False};h.put(e/"renderer-unreviewed.json",r);h.put(e/"renderer-reviewed.json",{**r,**review})
  h.put(self.d/"intake-reviewed.json",{**raw,"renderer_attestation":{**review,"receipt":"renderer-reviewed.json","sha256":v.sha256(e/"renderer-reviewed.json")}})
  return e
 def test_real_seal_reconstruction_then_changed_scout(self):
  e=self.seal_fixture();h.verify_review_seals(self.d,self.lock)
  p=e/"scouts"/"synthetic-case"/"fixed_r01"/"scout.json";r=v.read(p);r["review_ref"]="rewritten";h.put(p,r)
  with self.assertRaisesRegex(v.Invalid,"reviewed scout differs"):h.verify_review_seals(self.d,self.lock)
 def test_real_seal_changed_renderer(self):
  e=self.seal_fixture();p=e/"renderer-reviewed.json";r=v.read(p);r["synthetic"]="changed";h.put(p,r)
  with self.assertRaisesRegex(v.Invalid,"reviewed renderer differs"):h.verify_review_seals(self.d,self.lock)
 def test_real_seal_changed_intake(self):
  self.seal_fixture();p=self.d/"intake-reviewed.json";r=v.read(p);r["stage_archive_attestation"]["sha256"]="a"*64;h.put(p,r)
  with self.assertRaisesRegex(v.Invalid,"reviewed intake differs"):h.verify_review_seals(self.d,self.lock)
 def test_real_seal_stale_gate(self):
  self.seal_fixture();p=self.d/"prep-approval.json";r=v.read(p);r["gate"]["run_id"]=999;h.put(p,r)
  with self.assertRaisesRegex(v.Invalid,"stale/mismatched run gate"):h.verify_review_seals(self.d,self.lock)
 def test_actual_lock_host_and_file_control(self):
  f=self.d/"witness";f.write_bytes(b"synthetic original")
  record=dict(**IDENTITY,run_id=123,attempt=1,host=HOST,host_sha256=v.digest_json(HOST),files={"witness":v.sha256(f)})
  h.put(self.d/"prep-lock.json",record)
  with patch.object(h,"hosted_identity",return_value=123):
   h.lock_read(self.d,IDENTITY,HOST)
   f.write_bytes(b"changed")
   with self.assertRaisesRegex(v.Invalid,"changed artifact"):h.lock_read(self.d,IDENTITY,HOST)
   with self.assertRaisesRegex(v.Invalid,"wrong prep host"):h.lock_read(self.d,IDENTITY,{**HOST,"cpu":"foreign"})
 def test_timeout_group_cleanup_and_token_erasure(self):
  process=Mock();process.pid=123;process.wait.side_effect=[h.subprocess.TimeoutExpired("mock",1),h.subprocess.TimeoutExpired("mock",15),0]
  def launch(*a,**kw):
   self.assertTrue(kw["start_new_session"]);self.assertNotIn("GITHUB_TOKEN",os.environ);return process
  with patch.dict(os.environ,{"GITHUB_TOKEN":"synthetic-not-secret"}),patch.object(h.subprocess,"Popen",side_effect=launch) as start,patch.object(h.os,"killpg") as kill:
   with self.assertRaisesRegex(ValueError,"no retry"):h.run_once_with_deadline(["SYNTHETIC MOCK"],self.d/"timeout.log",1)
   self.assertEqual(start.call_count,1);self.assertEqual(kill.call_args_list, [unittest.mock.call(123,h.signal.SIGTERM),unittest.mock.call(123,h.signal.SIGKILL)])
   self.assertEqual(os.environ.get("GITHUB_TOKEN"),"synthetic-not-secret")
if __name__=="__main__":unittest.main()
