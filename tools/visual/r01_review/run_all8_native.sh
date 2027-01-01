#!/usr/bin/env bash
# DRAFT NOT_RUN. Exact proof checkout + baseline. No dispatch before reviewed source pin.
set -euo pipefail
action="$1"; shift
base="$PWD/baseline"; proof="$PWD/candidate"; proofdir="$proof/tools/visual/r01_review"
out="$RUNNER_TEMP/r01-all8-proof"
mkdir -p "$out"; engine="$proof/.tools/godot/Godot_v4.8-stable_linux.x86_64"
ids=(grunt quarry_colossus hollow_warden mire_matron shieldbearer brute spitter swarmer)
dims="${DIMS:-1920x1080}"
prepare() {
  python "$proofdir/verify_all8_sources.py" "$base" "$proof" "$out/source-verification.json"
  packages=()
  if ! command -v ffmpeg >/dev/null || ! command -v ffprobe >/dev/null; then packages+=(ffmpeg); fi
  if ! command -v xvfb-run >/dev/null; then packages+=(xvfb); fi
  if ! command -v xauth >/dev/null; then packages+=(xauth); fi
  if (("${#packages[@]}">0)); then sudo apt-get update && sudo apt-get install -y --no-install-recommends "${packages[@]}"; fi
  for tool in ffmpeg ffprobe xvfb-run xauth; do command -v "$tool"; done
  (cd "$proof"; python tools/bootstrap/setup.py --engine)
  (cd "$base"; python tools/bootstrap/setup.py)
  test "$("$engine" --version)" = "4.8.stable.official.6b1d9928d"
  sha256sum "$engine" > "$out/engine-sha256.txt"
  mkdir -p "$base/tools/visual/r01_review"
  cp "$proofdir/check_all8_native.gd" "$proofdir/native-phase-contract.json" "$base/tools/visual/r01_review/"
}
import_both() {
  for arm in baseline candidate; do
    dir="$PWD/$arm"
    XDG_DATA_HOME="$RUNNER_TEMP/$arm-import-home" XDG_CONFIG_HOME="$RUNNER_TEMP/$arm-import-config" timeout 180 "$engine" --headless --editor --path "$dir" --import >"$out/$arm-import.log" 2>&1
    ! grep -E '^(SCRIPT ERROR|SHADER ERROR|ERROR):' "$out/$arm-import.log"
  done
}
run_one() {
  local arm="$1" mode="$2" profile="$3" dest="$4" seed="$5" spread="$6" limit="$7"
  mkdir -p "$dest"
  local suffix; suffix="$(python -c 'import secrets; print(secrets.token_hex(6))')"
  local userdata="$RUNNER_TEMP/r01-data-$suffix"
  mkdir -p "$userdata"
  printf '[application]\nconfig/custom_user_dir_name="void-rebirth-test-%s"\n' "$suffix" > "$PWD/$arm/override.cfg"
  local code=0
  VOID_R01_NATIVE_ARM="$arm" VOID_R01_NATIVE_MODE="$mode" VOID_R01_NATIVE_PROFILE="$profile" VOID_R01_NATIVE_OUT="$dest" VOID_R01_NATIVE_DIMS="$dims" VOID_R01_SEED="$seed" VOID_R01_SPREAD="$spread" XDG_DATA_HOME="$userdata" XDG_CONFIG_HOME="$userdata/config" XDG_CACHE_HOME="$userdata/cache" VOID_BOOTSTRAP_ISOLATED_USER="$userdata/void-rebirth-test-$suffix" \
  xvfb-run -a -s '-screen 0 2048x1200x24 +extension GLX' timeout "$limit" "$engine" --display-driver x11 --rendering-method gl_compatibility --rendering-driver opengl3 --audio-driver Dummy --resolution "$dims" --fixed-fps 30 --path "$PWD/$arm" --script tools/visual/r01_review/check_all8_native.gd > "$dest/run.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$dest/exit"
  if [[ "$code" != 0 ]]; then return 1; fi
  grep -q 'R01_ALL8_NATIVE PASS' "$dest/run.log" && ! grep -E '(^|[[:space:]])((SCRIPT |SHADER )?ERROR:|Parse Error:|Failed to load script)' "$dest/run.log"
}
pack_failure() {
 local dest="$1"
 # Preserve actual diagnostic files without treating partial proof as PASS.
 python - "$dest" <<'PY'
from pathlib import Path
import sys,zipfile
p=Path(sys.argv[1]);q=p/'bundles';q.mkdir(exist_ok=True)
for stale in q.glob('part-*.zip'):stale.unlink()
files=sorted(f for f in p.iterdir() if f.is_file())
groups=[[]];total=0
for f in files:
 if total+f.stat().st_size>26*1024*1024 and groups[-1]:groups.append([]);total=0
 groups[-1].append(f);total+=f.stat().st_size
for i,group in enumerate(groups):
 with zipfile.ZipFile(q/f'part-{i}.zip','w',zipfile.ZIP_DEFLATED) as z:
  for f in group:z.write(f,f.name)
(q/'failure-note.txt').write_text('PARTIAL_EVIDENCE_ONLY; no native PASS\nparts='+str(len(groups))+'\n')
print('R01_PARTIAL_EVIDENCE_ONLY',p,len(groups))
PY
}
package() {
  local dest="$1"
  if ! python "$proofdir/package_all8_actor.py" "$dest"; then pack_failure "$dest"; return 1; fi
}
case "$action" in
 test)
  prepare
  python - "$proofdir/test-gate-suites.json" "$out" <<'PY'
import json,sys,pathlib
p=pathlib.Path(sys.argv[1]);out=pathlib.Path(sys.argv[2]);d=json.loads(p.read_text())
for s in d['suites']:
 s['scripts']=[x for x in s['scripts'] if x!='tests/unit/V04/test_r01_smooth_registration.gd']
 if 'required_cases' in s:
  s['required_cases'].pop('tests/unit/V04/test_r01_smooth_registration.gd',None)
(out/'baseline-suites.json').write_text(json.dumps(d))
PY
  # Exact actual Godot GUT regression gate BEFORE any native capture. No
  # production scripts altered by these external suite lists.
  (cd "$base"; python tools/bootstrap/check.py --godot "$engine" --suites "$out/baseline-suites.json" --output "$out/baseline-gut")
  (cd "$proof"; python tools/bootstrap/check.py --godot "$engine" --suites "$proofdir/test-gate-suites.json" --output "$out/candidate-gut")
  ;;
 screen)
  prepare; import_both
  dims=1280x720
  spreads=('{"str":25,"vit":75}' '{"str":0,"vit":100}' '{"str":20,"agi":10,"vit":70}' '{"str":20,"agi":30,"vit":50}' '{"str":10,"agi":40,"vit":50}' '{"str":0,"agi":45,"vit":55}')
  found=0; attempt=0
  mkdir -p "$out/screen"
  for spread in "${spreads[@]}"; do
    for seed in 11 13 17 19; do
      attempt=$((attempt+1)); dest="$out/screen/attempt-$attempt"
      code=0
      run_one baseline screen-colossus quarry_colossus "$dest" "$seed" "$spread" 120 || code=1
      python - "$dest" "$seed" "$spread" "$code" "$out/screen/attempts.jsonl" <<'PY'
import json,hashlib,pathlib,sys,re
p=pathlib.Path(sys.argv[1]);result={'attempt':p.name,'seed':int(sys.argv[2]),'spread':json.loads(sys.argv[3]),'passed':sys.argv[4]=='0'}
log=p/'run.log';exit_file=p/'exit'
result['exit_code']=int(exit_file.read_text().strip()) if exit_file.exists() else None
result['run_log_sha256']=hashlib.sha256(log.read_bytes()).hexdigest() if log.exists() else None
result['unexpected_errors']=[l for l in log.read_text(errors='replace').splitlines() if re.search(r'(?:^|\s)(?:(?:SCRIPT |SHADER )?ERROR:|Parse Error:|Failed to load script)',l)] if log.exists() else ['missing run.log']
for n in ['route-ticks.jsonl','route-action-track.jsonl','route-visual.json','route-events-observed.json','route-final.json','route-contact-samples.json','result.json']:
 f=p/n
 if f.exists():
  result[n+'_sha256']=hashlib.sha256(f.read_bytes()).hexdigest()
  if n in ['route-visual.json','route-events-observed.json','result.json']:result[n]=json.loads(f.read_text())
with pathlib.Path(sys.argv[5]).open('a') as o:o.write(json.dumps(result)+'\n')
# Accept retry ONLY explicit clean no-witness/completion status with a
# complete result receipt. Any missing/invalid receipt, unexpected exit,
# timeout/error or mismatch aborts immediately; logs retained.
r=result.get('result.json',{})
clean=(result['exit_code']==4 and not result['passed'] and r.get('screen_fixture_miss') is True and r.get('passed') is False and 'R01_SCREEN_CLEAN_FIXTURE_MISS' in log.read_text())
success=(result['exit_code']==0 and result['passed'] and r.get('passed') is True and r.get('screen_fixture_miss') is False)
if result['unexpected_errors'] or not (clean or success) or not all((p/n).is_file() for n in ('route-ticks.jsonl','route-action-track.jsonl','route-final.json','route-visual.json','route-events-observed.json','route-contact-samples.json','result.json')):
 raise SystemExit('UNEXPECTED PROOF/HARNESS/ENGINE ERROR: stop screening; actual logs retained')
if clean:
 # Retain exact SHA of selected authority trace and actual action evidence;
 # clean rejected matrix attempt is not the final proof.
 (p/'route-ticks.jsonl').unlink()
PY
      if [[ "$code" == 0 ]]; then
        printf '%s\n' "$seed" > "$out/screen/fixture-seed"
        printf '%s\n' "$spread" > "$out/screen/fixture-spread"
        python "$proofdir/validate_all8_native.py" "$dest" 1280x720 "$proofdir/native-phase-contract.json" screen > "$out/screen/fixture-lock.json"
        python - "$out/screen/fixture-lock.json" "$seed" "$spread" "$GITHUB_OUTPUT" <<'PY'
import json,sys,pathlib
p=pathlib.Path(sys.argv[1]);d=json.loads(p.read_text())
assert d['route']['seed']==int(sys.argv[2]) and d['route']['spread']==json.loads(sys.argv[3])
with pathlib.Path(sys.argv[4]).open('a') as f:
 f.write('seed='+sys.argv[2]+'\nspread='+sys.argv[3]+'\nfixture_lock='+json.dumps(d,separators=(',',':'),sort_keys=True)+'\n')
PY
        found=1; break 2
      fi
    done
  done
  test "$found" = 1
  ;;
 native)
  prepare; import_both
  failed=0
  : "${COLOSSUS_SEED:?selected baseline witness required}" "${COLOSSUS_SPREAD:?selected baseline witness required}" "${COLOSSUS_FIXTURE_LOCK:?exact selected baseline receipt required}"
  printf '%s\n' "$COLOSSUS_FIXTURE_LOCK" > "$out/fixture-lock.json"
  for arm in baseline candidate; do
    for id in "${ids[@]}"; do
      dest="$out/$arm/stage/$id"
      run_one "$arm" stage "$id" "$dest" 11 '{"str":50,"vit":50}' 180 || failed=1
      package "$dest" || failed=1
    done
    for route in grunt-route colossus-route; do
      dest="$out/$arm/$route"
      if [[ "$route" == grunt-route ]]; then seed=11; spread='{"str":50,"vit":50}'; profile=grunt
      else seed="$COLOSSUS_SEED"; spread="$COLOSSUS_SPREAD"; profile=quarry_colossus; fi
      run_one "$arm" "$route" "$profile" "$dest" "$seed" "$spread" 240 || failed=1
      package "$dest" || failed=1
    done
  done
  python "$proofdir/validate_all8_native.py" "$out" "$dims" "$proofdir/native-phase-contract.json" "$out/fixture-lock.json" || failed=1
  if [[ "$failed" != 0 ]]; then exit 3; fi
  # Cross-resolution checks consume exact hashes of already verified authority
  # and actor-specific witness receipts, not screenshots' unrelated pixel hashes.
  python - "$out/comparison.json" "$GITHUB_OUTPUT" <<'PY'
from pathlib import Path
import json,hashlib,sys
d=json.loads(Path(sys.argv[1]).read_text());routes=d['routes']['candidate']
with Path(sys.argv[2]).open('a') as f:
 for id,r in routes.items():
  digest=hashlib.sha256(json.dumps(r,sort_keys=True,separators=(',',':')).encode()).hexdigest()
  f.write(f'{id}_route_digest={digest}\n')
PY
  ;;
 *) exit 2 ;;
esac
