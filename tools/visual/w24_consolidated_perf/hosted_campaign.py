"""Dormant hosted final-main W24 evidence orchestration. Never auto-approve or retry."""
from __future__ import annotations
import argparse
import base64
from contextlib import contextmanager
import hashlib
import io
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import signal
import stat
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
import zipfile

import build_plan as b
import validate as v
import run

REPO="rua-den/void-rebirth"
QA_BRANCH="qa/w24-final-plan-prep"
APPROVAL_BRANCH="qa/w24-final-approvals"
API=f"https://api.github.com/repos/{REPO}/"
STAGE_WORKFLOW=".github/workflows/r01-part-atlas-evidence.yml"
GATE_SECONDS={"prep":1500,"plan":900}
LIMIT=350*1024*1024
EXECUTION_MAX_SECONDS=220*60
PREP_TO_RUN_DEADLINE_SECONDS=280*60

def put(path,data):
    path.write_text(json.dumps(data,indent=2,sort_keys=True)+"\n")
def require_keys(row,keys):
    v.require(isinstance(row,dict) and set(row)==set(keys),"unexpected or missing receipt fields")

class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self,*args,**kwargs): return None

def api_response(relative, *, missing=False, raw=False):
    v.require(not relative.startswith("/") and "://" not in relative,"non-repository API path")
    token=os.environ.get("GITHUB_TOKEN")
    v.require(bool(token),"missing runner read-only GitHub token")
    request=urllib.request.Request(API+relative,headers={"Authorization":"Bearer "+token,
      "Accept":"application/vnd.github+json","X-GitHub-Api-Version":"2022-11-28"})
    try:
        with urllib.request.build_opener(NoRedirect()).open(request,timeout=40) as r:
            return r.read(LIMIT+1) if raw else v.strict_loads(r.read().decode())
    except urllib.error.HTTPError as exc:
        if missing and exc.code==404: return None
        if raw and exc.code in (301,302,303,307,308):
            destination=exc.headers.get("Location","")
            parsed=urllib.parse.urlsplit(destination)
            h=parsed.hostname or ""
            v.require(parsed.scheme=="https" and parsed.username is None and parsed.password is None
               and (h.endswith(".blob.core.windows.net") or h.endswith(".actions.githubusercontent.com")
                    or h.endswith(".githubusercontent.com")),"unexpected artifact CDN redirect")
            # No credentials sent to the signed storage URL or any further redirect.
            with urllib.request.build_opener(NoRedirect()).open(urllib.request.Request(destination),timeout=120) as r:
                data=r.read(LIMIT+1);v.require(len(data)<=LIMIT,"oversized download");return data
        raise ValueError(f"owned-repo API request failed status {exc.code}") from None

def hosted_identity():
    v.require(os.environ.get("GITHUB_REPOSITORY")==REPO and os.environ.get("GITHUB_REF")=="refs/heads/"+QA_BRANCH
        and os.environ.get("GITHUB_EVENT_NAME")=="push" and os.environ.get("GITHUB_RUN_ATTEMPT")=="1",
        "not the authorized push branch attempt1")
    i=os.environ.get("GITHUB_RUN_ID","");v.require(i.isdigit() and int(i)>0,"missing run id")
    return int(i)

def launch_record(path):
    r=v.read(path)
    require_keys(r,["kind","source_commit","source_tree","stage_workflow_run_id","stage_reviews"])
    v.require(r["kind"]=="w24-hosted-explicit-launch-v1" and v.hexstr(r["source_commit"],40)
      and v.hexstr(r["source_tree"],40) and v.integer(r["stage_workflow_run_id"],1),"invalid explicit launch request")
    v.require(set(r["stage_reviews"])==v.PROFILES,"33 independent stage review attestations required")
    for review in r["stage_reviews"].values(): b.require_review(review)
    return r

@contextmanager
def no_repo_token():
    token=os.environ.pop("GITHUB_TOKEN",None)
    try: yield
    finally:
        if token is not None: os.environ["GITHUB_TOKEN"]=token

def current_source(repo,engine,launch):
    with no_repo_token(): i=b.check_source(repo,engine)
    qa_ref=api_response("git/ref/heads/"+QA_BRANCH)
    v.require(qa_ref["object"]["sha"]==os.environ.get("GITHUB_SHA"),"QA launch code branch changed; stop")
    v.require(i["source_commit"]==launch["source_commit"] and i["source_tree"]==launch["source_tree"],
      "final main differs from frozen launch")
    ref=api_response("git/ref/heads/main")
    v.require(ref["object"]["sha"]==i["source_commit"],"remote main advanced, stop")
    # QA workflow support code only: reviewed final main native runner and validator
    # must byte-match copies imported from this immutable QA source branch.
    for filename in ("run.py","validate.py"):
        v.require(v.sha256(Path(__file__).with_name(filename))==v.sha256(repo/"tools/visual/w24_consolidated_perf"/filename),
                  "reviewed runner/validator mismatch")
    return i

def safe_unpack(data,folder):
    v.require(len(data)<=LIMIT,"oversized compressed stage archive")
    with zipfile.ZipFile(io.BytesIO(data)) as z:
        infos=z.infolist();v.require(len(infos)<=100,"unexpected stage archive file count")
        total=0; seen=set()
        for i in infos:
            p=PurePosixPath(i.filename)
            v.require(not p.is_absolute() and not any(x in (".","..") for x in p.parts)
                      and "\\" not in i.filename and i.filename not in seen,"unsafe or duplicate ZIP path")
            seen.add(i.filename)
            mode=i.external_attr>>16
            v.require(stat.S_IFMT(mode) in (0,stat.S_IFREG,stat.S_IFDIR),"unsupported ZIP entry kind")
            total+=i.file_size;v.require(total<=LIMIT,"oversized uncompressed stage archive")
            dest=v.inside(folder,str(p))
            if i.is_dir(): dest.mkdir(parents=True,exist_ok=True)
            else:
                dest.parent.mkdir(parents=True,exist_ok=True)
                with z.open(i) as src,dest.open("xb") as dst: shutil.copyfileobj(src,dst)

def stage_download(launch,evidence,repo,identity):
    stage_id=launch["stage_workflow_run_id"]
    info=api_response(f"actions/runs/{stage_id}")
    v.require(info["id"]==stage_id and info["head_sha"]==identity["source_commit"]
        and info["status"]=="completed" and info["conclusion"]=="success"
        and info["path"].split("@")[0]==STAGE_WORKFLOW,"wrong exact final-main stage workflow run")
    receipt=evidence/"stage-workflow.json";put(receipt,info)
    artifacts=[]
    for page in range(1,6):
        response=api_response(f"actions/runs/{stage_id}/artifacts?per_page=100&page={page}")
        artifacts.extend(response["artifacts"])
        if len(response["artifacts"])<100: break
    v.require(len(artifacts)==response["total_count"],"artifact pagination incomplete")
    selected=[x for x in artifacts if re.fullmatch("r01-parts-[0-9]+",x["name"])]
    v.require(len(selected)==33 and len({x["id"] for x in selected})==33
                and len({x["name"] for x in selected})==33,"wrong exact 33 stage archives")
    stage={}; archives={}; (evidence/"stage-archives").mkdir()
    for a in selected:
        v.require(not a["expired"] and v.integer(a["id"],1),"expired or invalid stage archive")
        data=api_response(f"actions/artifacts/{a['id']}/zip",raw=True)
        sha=hashlib.sha256(data).hexdigest()
        v.require(a.get("digest")=="sha256:"+sha,"provider artifact archive digest missing/mismatch")
        (evidence/"stage-archives"/(a["name"]+".zip")).write_bytes(data)
        d=evidence/"stage"/a["name"];d.mkdir(parents=True)
        safe_unpack(data,d)
        v.require(v.inside(d,"source.txt").read_text().split()==[identity["source_commit"],identity["source_tree"]],"stage source mismatch")
        profile=v.jsonl(v.inside(d,"stock/motion.jsonl"))[0][2]
        v.require(profile in v.PROFILES and profile not in stage,"duplicate/wrong exact profile")
        stage[profile]=dict(directory=str(d.relative_to(evidence)),workflow_run_id=stage_id,
          workflow_receipt=receipt.name,workflow_receipt_sha256=v.sha256(receipt),**launch["stage_reviews"][profile])
        archives[profile]={"id":a["id"],"name":a["name"],"archive_sha256":sha,"provider_digest":a["digest"]}
    v.require(set(stage)==v.PROFILES,"incomplete staged roster")
    put(evidence/"stage-archives.json",archives)
    entries=b.stage_entries(repo,evidence,stage,identity)
    v.check_native_evidence(repo,dict(**identity,atlas_evidence=entries),evidence)
    return stage

IDENTITY_BRANCH = '''
	if args[1]=="host-identity":
		Engine.max_fps=60
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		var before:=game.snapshot().tick
		game.clock().set_process(false)
		main.set_process(false)
		hook.set_process(false)
		await RenderingServer.frame_post_draw
		var after:=game.snapshot().tick
		need(before==0 and after==0 and not game.clock().is_processing(),"identity only: zero ticks")
		need(Vector2i(root.get_visible_rect().size)==Vector2i(1920,1080),"actual 1080p viewport")
		var win:=DisplayServer.window_get_size()
		need(win==Vector2i(1920,1080),"actual 1080p window")
		write_json("identity.json",{"before":before,"after":after,"display":DisplayServer.get_name(),"renderer":RenderingServer.get_video_adapter_name(),"renderer_vendor":RenderingServer.get_video_adapter_vendor(),"renderer_api_version":RenderingServer.get_video_adapter_api_version(),"render_method":RenderingServer.get_current_rendering_method(),"window":[win.x,win.y],"fps_cap":Engine.max_fps,"vsync":DisplayServer.window_get_vsync_mode(),"cache":arena.static_environment_cache_active()})
	elif args[1]=="timed":
'''
def disposable_identity_script(project):
    original=project/v.PROBE
    src=original.read_text()
    needle='\tif args[1]=="timed":\n'
    v.require(src.count(needle)==1,"review identity patch no longer matches exact probe")
    p=original.with_name("host_identity_probe.gd")
    p.write_text(src.replace(needle,IDENTITY_BRANCH))
    return p.relative_to(project).as_posix(),v.sha256(p)

def native_leg(engine,project,d,case,mode,script,identity_only=False):
    d.mkdir(parents=True)
    env=os.environ.copy();env.pop("GITHUB_TOKEN",None)
    for key,sub in (("XDG_DATA_HOME","user-data"),("XDG_CONFIG_HOME","config"),("XDG_CACHE_HOME","cache")):
        path=d/sub;path.mkdir();env[key]=str(path)
    env["VOID_BOOTSTRAP_ISOLATED_USER"]=str(d/"user-data"/run.NAMESPACE)
    flags=v.flags(case,mode,"fixed")
    display=["--display-driver","x11","--rendering-method","gl_compatibility","--audio-driver","Dummy","--resolution","1920x1080"] if identity_only else ["--headless"]
    command=[str(engine),*display,"--path",str(project),"--script",script,"--",str(d),
             "host-identity" if identity_only else "fixed",str(case["wave"]),"16000",*flags]
    status=-1
    try:
        with (d/"run.log").open("w") as log:
            status=subprocess.run(command,env=env,stdout=log,stderr=subprocess.STDOUT,timeout=600,check=False).returncode
    finally:
        put(d/"execution.json",dict(exit_code=status,flags=flags,mode="identity" if identity_only else "fixed"))
    v.require(status==0 and "GRUNT_LIVE_RESULT PASS" in (d/"run.log").read_text()
       and not re.search(r"^(SCRIPT ERROR|SHADER ERROR|ERROR):",(d/"run.log").read_text(),re.M),"non-timed prep failed")
    return flags

def inventory(root):
    # Only evidence files needed for later review, not disposable player cache or saves.
    result={}
    for p in sorted(root.rglob("*")):
        rel=p.relative_to(root)
        if any(q in ("user-data","cache","config") for q in rel.parts) or p.name in ("prep-lock.json",): continue
        if p.is_file():
            v.require(not p.is_symlink(),"symlink prep evidence")
            result[rel.as_posix()]=v.sha256(p)
    return result

def prep(repo,engine,launch,root):
    v.require(not root.exists(),"refuse reuse of hosted evidence root")
    prep_start=time.monotonic_ns()
    root.mkdir(parents=True); evidence=root/"evidence";evidence.mkdir()
    identity=current_source(repo,engine,launch);host=b.host_identity()
    stage=stage_download(launch,evidence,repo,identity)
    scouts={}; renderer=None
    with tempfile.TemporaryDirectory(prefix="w24-hosted-prep-") as tmp:
        project=Path(tmp)/"project"
        with no_repo_token(): run.prepare_project(repo,project,engine)
        script,patched_sha=disposable_identity_script(project)
        for case in b.cases():
            cid=case["id"]
            for mode in ("stock","r01"):
                d=evidence/"scouts"/cid/("fixed_"+mode)
                flags=native_leg(engine,project,d,case,mode,v.PROBE)
                required=set(v.FIXED_FILES)
                if case["wave"]==(30 if case["area"]=="area_01" else 21):required.add("boss-state.jsonl")
                files={f:v.sha256(d/f) for f in required}
                put(d/"scout-unreviewed.json",dict(**identity,kind="native_fixed_scout",exit_code=0,
                    host=host,host_sha256=v.digest_json(host),files=files,flags=flags,reviewed=False))
            scouts[cid]=f"scouts/{cid}"
            # Same host and all 16 fixture arenas; no battle ticks in either art mode.
            for mode in ("stock","r01"):
                d=evidence/"identity"/cid/mode
                native_leg(engine,project,d,case,mode,script,True)
                row=v.read(d/"identity.json")
                v.require(type(row.get("before")) is int and type(row.get("after")) is int and row.pop("before")==row.pop("after")==0,"identity advanced gameplay")
                if renderer is None:renderer=row
                v.require(renderer==row,"renderer/settings/cache vary by area or art mode")
    put(evidence/"renderer-unreviewed.json",dict(**identity,host=host,host_sha256=v.digest_json(host),
        **renderer,identity_probe_sha256=patched_sha,reviewed=False))
    put(root/"intake-unreviewed.json",dict(kind="native_final_main_intake",stage_attestations=stage,
             scout_directories=scouts,stage_archive_attestation={
                 "receipt":"stage-archives.json","sha256":v.sha256(evidence/"stage-archives.json")}))
    put(root/"prep-lock.json",dict(run_id=hosted_identity(),attempt=1,**identity,host=host,host_sha256=v.digest_json(host),prep_start_monotonic_ns=prep_start,
        stage_workflow_run_id=launch["stage_workflow_run_id"],files=inventory(root),status="UNREVIEWED_PREP_NOT_MEASURED"))
    print("UNREVIEWED_PREP_NOT_MEASURED")

def validate_gate(row,phase,lock,plan_digest=None):
    required=["kind","phase","run_id","attempt","source_commit","source_tree","host_sha256","prep_lock_sha256","advisor_review_ref","qa_review_ref"]
    if phase=="plan":required.append("plan_sha256")
    require_keys(row,required)
    expected=dict(kind="w24-hosted-gate-v1",phase=phase,run_id=lock["run_id"],attempt=1,
       source_commit=lock["source_commit"],source_tree=lock["source_tree"],host_sha256=lock["host_sha256"],
       prep_lock_sha256=lock["prep_lock_sha256"])
    if phase=="plan":expected["plan_sha256"]=plan_digest
    v.require(all(type(row.get(k)) is type(x) and row[k]==x for k,x in expected.items()),"stale/mismatched run gate")
    v.require(all(isinstance(row[k],str) and row[k].strip() for k in ("advisor_review_ref","qa_review_ref")),"independent review refs missing")

def wait_gate(phase,lock,plan_digest=None):
    deadline=time.monotonic()+GATE_SECONDS[phase]
    path=f"docs/qa/w24/approvals/{lock['run_id']}-{phase}.json"
    while time.monotonic()<deadline:
        ref=api_response("git/ref/heads/"+urllib.parse.quote(APPROVAL_BRANCH,safe="/"),missing=True)
        if ref:
            sha=ref["object"]["sha"];v.require(v.hexstr(sha,40),"invalid approval branch ref")
            obj=api_response("contents/"+path+"?ref="+sha,missing=True)
            if obj:
                v.require(obj["type"]=="file" and obj["encoding"]=="base64" and obj["size"]<=8192,"invalid gate file")
                data=base64.b64decode(obj["content"].replace("\n",""),validate=True)
                row=v.strict_loads(data.decode());validate_gate(row,phase,lock,plan_digest)
                return dict(gate=row,approval_commit=sha,approval_blob=obj["sha"])
        time.sleep(15)
    raise ValueError("bounded approval wait expired; no execution")

def lock_read(root,identity,host):
    p=root/"prep-lock.json";r=v.read(p);b.assert_identity(r,identity)
    v.require(r["run_id"]==hosted_identity() and r["attempt"]==1 and r["host"]==host and r["host_sha256"]==v.digest_json(host),"wrong prep host/run")
    v.verify_hashes(root,r["files"],list(r["files"]))
    return {**r,"prep_lock_sha256":v.sha256(p)}

def plan_phase(repo,engine,launch,root):
    v.require(not (root/"plan.json").exists(),"refuse plan reuse")
    identity=current_source(repo,engine,launch);host=b.host_identity();lock=lock_read(root,identity,host)
    approval=wait_gate("prep",lock);v.require(lock_read(root,identity,host)==lock,"prep changed during wait");put(root/"prep-approval.json",approval);gate=approval["gate"]
    evidence=root/"evidence"
    intake=v.read(root/"intake-unreviewed.json")
    review=dict(reviewed=True,reviewer="Advisor + QA",review_ref=gate["advisor_review_ref"]+" | "+gate["qa_review_ref"])
    for cid in intake["scout_directories"]:
        for mode in ("fixed_stock","fixed_r01"):
            d=evidence/"scouts"/cid/mode
            put(d/"scout.json",{**v.read(d/"scout-unreviewed.json"),**review})
    renderer=evidence/"renderer-reviewed.json"
    put(renderer,{**v.read(evidence/"renderer-unreviewed.json"),**review})
    intake["renderer_attestation"]={**review,"receipt":renderer.name,"sha256":v.sha256(renderer)}
    put(root/"intake-reviewed.json",intake)
    with no_repo_token(): plan,receipt=b.build(repo,engine,evidence,intake)
    put(root/"plan.json",plan);put(root/"plan-receipt.json",receipt)

def verify_review_seals(root,lock):
    evidence=root/"evidence"
    approval=v.read(root/"prep-approval.json")
    gate=approval["gate"];validate_gate(gate,"prep",lock)
    v.require(v.hexstr(approval.get("approval_commit"),40) and v.hexstr(approval.get("approval_blob"),40),"missing prep gate Git identity")
    raw=v.read(root/"intake-unreviewed.json")
    intake=v.read(root/"intake-reviewed.json")
    review=dict(reviewed=True,reviewer="Advisor + QA",review_ref=gate["advisor_review_ref"]+" | "+gate["qa_review_ref"])
    for cid in raw["scout_directories"]:
        for mode in ("fixed_stock","fixed_r01"):
            d=v.inside(evidence,"scouts/"+cid+"/"+mode)
            v.require(v.read(v.inside(d,"scout.json"))=={**v.read(v.inside(d,"scout-unreviewed.json")),**review},
                "reviewed scout differs from locked original or gate")
    renderer=v.inside(evidence,"renderer-reviewed.json")
    v.require(v.read(renderer)=={**v.read(v.inside(evidence,"renderer-unreviewed.json")),**review},
        "reviewed renderer differs from locked original or gate")
    expected={**raw,"renderer_attestation":{**review,"receipt":renderer.name,"sha256":v.sha256(renderer)}}
    v.require(intake==expected,"reviewed intake differs from locked original or gate")
    return intake


def execution_budget(lock,now_ns=None):
    now_ns=time.monotonic_ns() if now_ns is None else now_ns
    start=lock.get("prep_start_monotonic_ns")
    v.require(v.integer(start,1) and v.integer(now_ns,start),"invalid same-host monotonic prep clock")
    remaining=PREP_TO_RUN_DEADLINE_SECONDS-(now_ns-start)/1e9
    v.require(remaining>=60,"insufficient execution envelope; leave reserve; NOT_RUN")
    return min(EXECUTION_MAX_SECONDS,int(remaining))


def run_once_with_deadline(command,log_path,timeout):
    """No retries. Kill entire child process group on timeout, retain logs."""
    with no_repo_token(),log_path.open("x") as log:
        process=subprocess.Popen(command,stdout=log,stderr=subprocess.STDOUT,start_new_session=True)
        try:
            code=process.wait(timeout=timeout)
        except subprocess.TimeoutExpired:
            try:os.killpg(process.pid,signal.SIGTERM)
            except ProcessLookupError:pass
            try:process.wait(timeout=15)
            except subprocess.TimeoutExpired:pass
            finally:
                try:os.killpg(process.pid,signal.SIGKILL)
                except ProcessLookupError:pass
                process.wait()
            raise ValueError("outer execution envelope expired, partial evidence retained; no retry") from None
        v.require(code==0,"unchanged runner failed; partial evidence retained; no retry")


def assert_result_hosts(result,plan,host,*,complete):
    expected={(c["id"],leg) for c in plan["cases"] for leg in ("fixed_stock","fixed_r01",*v.ORDER)}
    seen=set()
    for path in result.glob("*/*/run.json"):
        key=tuple(path.relative_to(result).parts[:2])
        v.require(key in expected and key not in seen,"unexpected actual run receipt")
        seen.add(key)
        r=v.read(path)
        v.require(r.get("host")==host and r.get("host_sha256")==v.digest_json(host)
            and r.get("plan_sha256")==v.digest_json(plan),"actual leg host or plan differs from frozen preflight")
    if complete:v.require(seen==expected and (result/"qualification.json").is_file(),"complete native leg receipts absent")
    return len(seen)


def execute_phase(repo,engine,launch,root):
    v.require(not (root/"execution-once.json").exists(),"refuse execution retry")
    identity=current_source(repo,engine,launch);host=b.host_identity();lock=lock_read(root,identity,host)
    file=root/"plan.json"; plan=v.read(file);digest=v.digest_json(plan)
    receipt=v.read(root/"plan-receipt.json")
    v.require(plan.get("host")==host==receipt.get("host")
        and plan.get("host_sha256")==lock["host_sha256"]==receipt.get("host_sha256")
        and receipt.get("plan_sha256")==digest,"frozen planning host/plan digest mismatch")
    approval=wait_gate("plan",lock,digest);v.require(lock_read(root,identity,host)==lock,"prep changed during plan wait");put(root/"plan-approval.json",approval)
    v.require(current_source(repo,engine,launch)==identity and b.host_identity()==host
        and v.digest_json(v.read(file))==digest and v.read(root/"plan-receipt.json")==receipt,
        "source/engine/host/plan changed before dispatch")
    evidence=root/"evidence";intake=verify_review_seals(root,lock)
    binding=b.reviewed_preflight(repo,evidence,intake,identity,host)
    b.require_frozen_preflight(plan,receipt,binding,identity,host)
    v.readiness(repo,plan,evidence)
    v.require(current_source(repo,engine,launch)==identity and b.host_identity()==host
        and v.digest_json(v.read(file))==digest,"source/engine/host/plan changed after preflight")
    timeout=execution_budget(lock)
    marker=root/"execution-once.json"
    with marker.open("x") as f:json.dump({"status":"AUTHORIZED_SINGLE_EXECUTION","plan_sha256":digest,
        "host_sha256":v.digest_json(host),"outer_timeout_seconds":timeout},f)
    result=root/"results";completed=False
    try:
        run_once_with_deadline([sys.executable,str(repo/"tools/visual/w24_consolidated_perf/run.py"),"--repo",str(repo),
           "--plan",str(file),"--evidence",str(evidence),"--results",str(result),
           "--engine",str(engine),"--execute"],root/"hosted-runner.log",timeout)
        completed=True
    finally:
        try:n=assert_result_hosts(result,plan,host,complete=completed)
        except Exception:
            put(root/"execution-verification.json",{"status":"HOST_OR_RECEIPT_MISMATCH_INVALID","plan_sha256":digest})
            raise
        put(root/"execution-verification.json",{"status":"HOST_BOUND_RESULT_REVIEW_REQUIRED" if completed else "PARTIAL_OR_FAILED",
            "actual_receipts":n,"plan_sha256":digest,"host_sha256":v.digest_json(host)})


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("phase",choices=("prep","plan","execute"))
    for name in ("repo","engine","launch","root"):p.add_argument("--"+name,type=Path,required=True)
    args=p.parse_args()
    try:
        hosted_identity()
        launch=launch_record(args.launch)
        {"prep":prep,"plan":plan_phase,"execute":execute_phase}[args.phase](args.repo.resolve(),args.engine.resolve(),launch,args.root.resolve())
    except Exception as exc:
        # Do not print authenticated signed links or token-containing exception bodies.
        print("W24 BLOCKED:",type(exc).__name__, str(exc).split("?")[0][:300],file=sys.stderr)
        sys.exit(2)

if __name__=="__main__": main()
