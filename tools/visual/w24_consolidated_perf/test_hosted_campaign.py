"""Synthetic safety checks only; no native runner/network/workflow launch."""
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import zipfile

import hosted_campaign as h
import validate as v

LOCK=dict(run_id=123,source_commit="a"*40,source_tree="b"*40,host_sha256="c"*64,prep_lock_sha256="d"*64)
def gate(phase):
    r=dict(kind="w24-hosted-gate-v1",phase=phase,attempt=1,**LOCK,advisor_review_ref="synthetic-advisor",qa_review_ref="synthetic-qa")
    if phase=="plan":r["plan_sha256"]="e"*64
    return r

class HostedSafetyTests(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup);self.root=Path(self.tmp.name)
    def test_exact_gates(self):
        h.validate_gate(gate("prep"),"prep",LOCK)
        h.validate_gate(gate("plan"),"plan",LOCK,"e"*64)
    def test_stale_run_or_wrong_attempt_rejected(self):
        for change in ({"run_id":122},{"attempt":2},{"attempt":True},{"source_commit":"x"*40},{"host_sha256":"x"*64},{"prep_lock_sha256":"x"*64}):
            with self.subTest(change=change),self.assertRaises(v.Invalid):
                h.validate_gate({**gate("prep"),**change},"prep",LOCK)
    def test_wrong_plan_digest_refused(self):
        with self.assertRaises(v.Invalid):h.validate_gate(gate("plan"),"plan",LOCK,"f"*64)
    def test_gate_no_extra_shell_commands(self):
        with self.assertRaises(v.Invalid):h.validate_gate({**gate("prep"),"shell":"echo nope"},"prep",LOCK)
    def test_timeout_never_executes(self):
        with patch.object(h.time,"monotonic",side_effect=[0,9999]),patch.object(h,"api_response") as api:
            with self.assertRaisesRegex(ValueError,"expired"):h.wait_gate("prep",LOCK)
            api.assert_not_called()
    def archive(self,entries):
        stream=io.BytesIO()
        with zipfile.ZipFile(stream,"w") as z:
            for n,t in entries:z.writestr(n,t)
        return stream.getvalue()
    def test_safe_zip_reads_expected_bytes(self):
        h.safe_unpack(self.archive([("source.txt","test"),("stock/motion.jsonl","test2")]),self.root)
        self.assertEqual((self.root/"source.txt").read_text(),"test")
        self.assertEqual((self.root/"stock/motion.jsonl").read_text(),"test2")
    def test_zip_parent_absolute_and_windows_escapes(self):
        for name in ("../oops","/oops","a\\..\\oops"):
            with self.subTest(name=name),self.assertRaises(v.Invalid):
                h.safe_unpack(self.archive([(name,"bad")]),self.root)
    def test_zip_symlink_rejected(self):
        stream=io.BytesIO()
        with zipfile.ZipFile(stream,"w") as z:
            info=zipfile.ZipInfo("link");info.create_system=3;info.external_attr=(0o120777<<16);z.writestr(info,"/etc/passwd")
        with self.assertRaises(v.Invalid):h.safe_unpack(stream.getvalue(),self.root)
    def test_non_push_and_retry_blocked(self):
        for change in ({"GITHUB_RUN_ATTEMPT":"2"},{"GITHUB_EVENT_NAME":"workflow_dispatch"},{"GITHUB_REF":"refs/heads/main"}):
            values=dict(GITHUB_REPOSITORY=h.REPO,GITHUB_REF="refs/heads/"+h.QA_BRANCH,GITHUB_EVENT_NAME="push",GITHUB_RUN_ATTEMPT="1",GITHUB_RUN_ID="123")
            with patch.dict(h.os.environ,{**values,**change},clear=True),self.assertRaises(v.Invalid):h.hosted_identity()
    def test_identity_patch_only_disposable_copy(self):
        original=self.root/v.PROBE;original.parent.mkdir(parents=True);original.write_text('\tif args[1]=="timed":\n\t\tpass\n')
        before=original.read_bytes();result,sha=h.disposable_identity_script(self.root)
        self.assertEqual(original.read_bytes(),before)
        changed=(self.root/result).read_text()
        self.assertIn("before==0 and after==0",changed);self.assertIn("static_environment_cache_active()",changed)
        self.assertEqual(v.sha256(self.root/result),sha)
    def test_once_marker_blocks_before_network_and_runner(self):
        (self.root/"execution-once.json").write_text("{}")
        with patch.object(h,"current_source") as source:
            with self.assertRaisesRegex(v.Invalid,"retry"):h.execute_phase(self.root,self.root,{},self.root)
            source.assert_not_called()

    def test_outer_timeout_envelope_reserves_time(self):
        lock={"prep_start_monotonic_ns":100}
        self.assertEqual(h.execution_budget(lock,100),220*60)
        self.assertEqual(h.execution_budget(lock,100+(280*60-120)*10**9),120)
        with self.assertRaisesRegex(v.Invalid,"insufficient execution envelope"):
            h.execution_budget(lock,100+280*60*10**9)

    def test_outer_timeout_terminates_group_without_retry(self):
        from unittest.mock import Mock
        process=Mock();process.pid=123;process.wait.side_effect=[h.subprocess.TimeoutExpired("synthetic",1),
            h.subprocess.TimeoutExpired("synthetic",15),0]
        with patch.object(h.subprocess,"Popen",return_value=process) as start,patch.object(h.os,"killpg") as kill:
            with self.assertRaisesRegex(ValueError,"outer execution envelope expired"):
                h.run_once_with_deadline(["synthetic"],self.root/"run.log",1)
            self.assertEqual(start.call_count,1)
            self.assertEqual(kill.call_count,2)

    def test_foreign_actual_leg_host_invalid(self):
        host={"os":"synthetic","arch":"synthetic","cpu":"local","cpu_count":1}
        plan={"cases":[{"id":"case"}],"host":host,"host_sha256":v.digest_json(host)}
        d=self.root/"case"/"stock1";d.mkdir(parents=True)
        other={**host,"cpu":"foreign"}
        h.put(d/"run.json",{"host":other,"host_sha256":v.digest_json(other),"plan_sha256":v.digest_json(plan)})
        with self.assertRaisesRegex(v.Invalid,"actual leg host"):
            h.assert_result_hosts(self.root,plan,host,complete=False)

    def test_complete_native_result_requires_all_receipts(self):
        host={"os":"synthetic","arch":"synthetic","cpu":"local","cpu_count":1}
        plan={"cases":[{"id":"case"}],"host":host}
        with self.assertRaisesRegex(v.Invalid,"complete native leg"):
            h.assert_result_hosts(self.root,plan,host,complete=True)

if __name__=="__main__":unittest.main()
