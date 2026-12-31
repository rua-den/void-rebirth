"""One bounded exact source-pinned stock-height Lab A pair, not a product feature."""
import argparse
import hashlib
import json
import os
import re
from pathlib import Path
import subprocess
from validate_lab_a import load_pinned,validate_pair

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--engine",type=Path,required=True)
    p.add_argument("--out",type=Path,required=True)
    p.add_argument("--commit",required=True)
    p.add_argument("--tree",required=True)
    p.add_argument("--namespace",required=True)
    p.add_argument("--mode",choices=["NATIVE","LOGIC_ONLY"],required=True)
    p.add_argument("--manifest-sha",required=True)
    p.add_argument("--atlas-sha",required=True)
    p.add_argument("--guard-manifest-sha",required=True)
    p.add_argument("--guard-atlas-sha",required=True)
    a=p.parse_args()
    assert re.fullmatch("void-rebirth-test-[0-9a-f]{12}",a.namespace)
    root=Path(__file__).resolve().parents[4]
    def git(*args):
        return subprocess.check_output(["git","-C",str(root),*args],text=True).strip()
    assert git("rev-parse","HEAD")==a.commit and git("rev-parse","HEAD^{tree}")==a.tree
    assert not git("status","--porcelain","--untracked-files=no")
    engine=a.engine.resolve()
    version=subprocess.check_output([str(engine),"--version"],text=True).strip()
    assert version=="4.8.stable.official.6b1d9928d"
    r05=root/"docs/visual/reviews/main-character-r01/fit_r05"
    r06=root/"docs/visual/reviews/main-character-r01/fit_r06"
    manifest=r05/"fit_manifest.json"
    atlas=r05/"armor_r05_fitted_parts.png"
    guard_manifest=r06/"fit_manifest.json"
    guard_atlas=r06/"armor_r06_guard_overlays.png"
    fit=load_pinned(manifest,atlas,a.manifest_sha,a.atlas_sha,"R05_atlas_sha256")
    guard=load_pinned(guard_manifest,guard_atlas,a.guard_manifest_sha,a.guard_atlas_sha,"R06_guard_atlas_sha256")
    assert guard["R05_source_atlas_sha256"]==a.atlas_sha
    pins={"manifest_sha":a.manifest_sha,"atlas_sha":a.atlas_sha,
          "guard_manifest_sha":a.guard_manifest_sha,"guard_atlas_sha":a.guard_atlas_sha}
    out=a.out.resolve()
    out.mkdir(parents=True,exist_ok=False)
    (out/"source.txt").write_text(a.commit+"\n"+a.tree+"\n"+version+"\n")
    (out/"source-pins.json").write_text(json.dumps(pins,indent=2)+"\n")
    base=os.environ.copy()
    base.update(VOID_MC_SOURCE_COMMIT=a.commit,VOID_MC_SOURCE_TREE=a.tree,
                VOID_MC_LAB_A_MANIFEST=str(manifest),VOID_MC_LAB_A_ATLAS=str(atlas),
                VOID_MC_LAB_A_MANIFEST_SHA=a.manifest_sha,VOID_MC_LAB_A_ATLAS_SHA=a.atlas_sha,
                VOID_MC_LAB_A_GUARD_MANIFEST=str(guard_manifest),VOID_MC_LAB_A_GUARD_ATLAS=str(guard_atlas),
                VOID_MC_LAB_A_GUARD_MANIFEST_SHA=a.guard_manifest_sha,VOID_MC_LAB_A_GUARD_ATLAS_SHA=a.guard_atlas_sha,
                VOID_MC_LAB_A_LOCAL_DIAGNOSTIC="0")
    results={}
    for arm in ("control","candidate"):
        case=out/arm
        case.mkdir()
        env={**base,"VOID_MC_LAB_A_CONTROL_ONLY":"1" if arm=="control" else "0",
             "XDG_DATA_HOME":str(case/"data"),"XDG_CONFIG_HOME":str(case/"config"),"XDG_CACHE_HOME":str(case/"cache"),
             "VOID_BOOTSTRAP_ISOLATED_USER":str(case/"data"/a.namespace)}
        flags=["--headless"] if a.mode=="LOGIC_ONLY" else ["--display-driver","x11","--rendering-method","gl_compatibility",
                "--rendering-driver","opengl3","--audio-driver","Dummy","--resolution","1920x1080"]
        cmd=[str(engine),*flags,"--path",str(root),"--script","tools/visual/main_character_r01/lab_a/capture_lab_a.gd","--",str(case/"proof"),"sword","2"]
        if a.mode=="LOGIC_ONLY": cmd.append("--logic-only")
        try:
            with (case/"run.log").open("w") as f:
                subprocess.run(cmd,env=env,stdout=f,stderr=subprocess.STDOUT,check=True,timeout=300)
            log=(case/"run.log").read_text()
            assert "MAIN_CHARACTER_REVIEW_OK" in log and not any(x in log for x in ("SCRIPT ERROR","SHADER ERROR","\nERROR:"))
            results[arm]={"status":"COMPLETE"}
        except Exception as exc:
            results[arm]={"status":"FAIL","reason":repr(exc)}
    try:
        assert all(r["status"]=="COMPLETE" for r in results.values())
        report=validate_pair(out/"control/proof",out/"candidate/proof",commit=a.commit,tree=a.tree,
                              fit=fit,guard=guard,pins=pins,mode=a.mode)
        report["arms"]=results
    except Exception as exc:
        report={"status":"HOLD","reason":repr(exc),"arms":results,"mode":a.mode}
    (out/"lab-a-summary.json").write_text(json.dumps(report,indent=2)+"\n")
    print(json.dumps(report,indent=2))
    if report["status"]!="STRUCTURAL_REVIEW_PASS":
        raise SystemExit(2)

if __name__=="__main__":
    main()
