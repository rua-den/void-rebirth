"""Run one explicitly chosen stock visual batch with a disposable user root per legal kit."""
import argparse
import os
import json
import hashlib
import re
from pathlib import Path
import subprocess
from review_contract import matrix, validate_receipt

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--engine", required=True, type=Path)
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--namespace", required=True)
    parser.add_argument("--mode", choices=["NATIVE","LOGIC_ONLY"], required=True)
    parser.add_argument("--shard", choices=["trial","tier2","tier3","all"], default="all")
    parser.add_argument("--commit", required=True)
    parser.add_argument("--tree", required=True)
    parser.add_argument("--family", choices=[f for f,t in matrix() if t==2])
    parser.add_argument("--candidate-manifest", type=Path)
    parser.add_argument("--candidate-atlas", type=Path)
    parser.add_argument("--manifest-sha256")
    parser.add_argument("--atlas-sha256")
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[3]
    assert re.fullmatch(r"void-rebirth-test-[0-9a-f]{12}",args.namespace)
    def git(*argv):
        return subprocess.check_output(["git","-C",str(root),*argv],text=True).strip()
    assert git("rev-parse","HEAD")==args.commit and git("rev-parse","HEAD^{tree}")==args.tree
    assert not git("status","--porcelain","--untracked-files=no"), "Tracked source must be clean"
    candidate_flags=(args.candidate_manifest,args.candidate_atlas,args.manifest_sha256,args.atlas_sha256)
    candidate=None
    if any(candidate_flags):
        assert all(candidate_flags) and args.shard=="tier2" and args.family in {"sword","saber","hammer"}
        assert hashlib.sha256(args.candidate_manifest.read_bytes()).hexdigest()==args.manifest_sha256
        assert hashlib.sha256(args.candidate_atlas.read_bytes()).hexdigest()==args.atlas_sha256
        candidate=json.loads(args.candidate_manifest.read_text())
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=False)
    engine = args.engine.resolve()
    version=subprocess.check_output([str(engine),"--version"],text=True).strip()
    assert version=="4.8.stable.official.6b1d9928d",version
    print(version)
    base_env=os.environ.copy()
    base_env.update(VOID_MC_SOURCE_COMMIT=args.commit,VOID_MC_SOURCE_TREE=args.tree)
    registry_file=out/"registry.json"
    subprocess.run([str(engine),"--headless","--path",str(root),"--script",
        "tools/visual/main_character_r01/registry_contract.gd","--",str(registry_file)],
        env={**base_env,"XDG_DATA_HOME":str(out/"registry-data"),"XDG_CONFIG_HOME":str(out/"registry-config"),"XDG_CACHE_HOME":str(out/"registry-cache")},check=True,timeout=60)
    registry=json.loads(registry_file.read_text())
    (out/"source.txt").write_text(args.commit+"\n"+args.tree+"\n"+version+"\n")
    failures = []
    for family, tier in matrix():
        if args.family and family!=args.family:
            continue
        if args.shard != "all" and args.shard != {1:"trial",2:"tier2",3:"tier3"}[tier]:
            continue
        case = out / f"{family}-t{tier}"
        case.mkdir()
        env = base_env.copy()
        env.update(XDG_DATA_HOME=str(case/"data"), XDG_CONFIG_HOME=str(case/"config"),
                   XDG_CACHE_HOME=str(case/"cache"),
                   VOID_BOOTSTRAP_ISOLATED_USER=str(case/"data"/args.namespace))
        if candidate is not None:
            env.update(VOID_MC_CANDIDATE_MANIFEST=str(args.candidate_manifest.resolve()),
                VOID_MC_CANDIDATE_ATLAS=str(args.candidate_atlas.resolve()),
                VOID_MC_EXPECTED_MANIFEST_SHA256=args.manifest_sha256,VOID_MC_EXPECTED_ATLAS_SHA256=args.atlas_sha256)
        script="capture_candidate.gd" if candidate is not None else "capture_kit.gd"
        cmd = [str(engine)]
        if args.mode == "LOGIC_ONLY":
            cmd += ["--headless"]
        else:
            cmd += ["--display-driver","x11","--rendering-method","gl_compatibility",
                    "--rendering-driver","opengl3","--audio-driver","Dummy","--resolution","1920x1080"]
        cmd += ["--path",str(root),"--script","tools/visual/main_character_r01/"+script,
                "--",str(case/"proof"),family,str(tier)]
        if args.mode == "LOGIC_ONLY":
            cmd += ["--logic-only"]
        try:
            with (case/"run.log").open("w") as log:
                subprocess.run(cmd, env=env, stdout=log, stderr=subprocess.STDOUT, check=True, timeout=150)
            log = (case/"run.log").read_text()
            assert "MAIN_CHARACTER_REVIEW_OK" in log and "SCRIPT ERROR" not in log and "\nERROR:" not in log
            validate_receipt(case/"proof",family,tier,args.mode,expected_commit=args.commit,expected_tree=args.tree,registry=registry,candidate_manifest=candidate,candidate_manifest_sha=args.manifest_sha256)
            print(f"{family} T{tier}: {args.mode} witness PASS",flush=True)
        except Exception as error:
            failures.append((family,tier,str(error)))
            print(f"{family} T{tier}: FAIL {error}",flush=True)
    if failures:
        raise SystemExit(f"Failed cases: {failures}")

if __name__ == "__main__":
    main()
