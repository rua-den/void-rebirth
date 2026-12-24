"""Stage the actual locked live rig and the original R01 pack, then render three same-ground lineups.

From tools/void_asset_studio/validation:
  python kane-scale-r01/run_scale.py --out /an/empty/directory
Use graphical Godot 4.8 Standard; no generation, gameplay, saves or runtime writes.
"""
import argparse, os, shutil, subprocess, sys, tempfile
from pathlib import Path
HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE.parent))
from run_native import stage
ap=argparse.ArgumentParser(description=__doc__)
ap.add_argument('--out',type=Path,required=True)
ap.add_argument('--godot',default='godot')
a=ap.parse_args()
out=a.out.resolve();out.mkdir(parents=True,exist_ok=True)
ver=subprocess.check_output([a.godot,'--version'],text=True).strip()
assert ver.startswith('4.8.stable.') and 'mono' not in ver.lower(),ver
with tempfile.TemporaryDirectory(prefix='VOID review ') as t:
    p=Path(t)/'project';stage(p)
    shutil.copy2(HERE/'scale_review.gd',p/'scale_review.gd')
    file=p/'review.tscn';file.write_text(file.read_text().replace('res://review.gd','res://scale_review.gd'))
    file=p/'project.godot';file.write_text(file.read_text().replace('viewport_width=1280','viewport_width=1920').replace('viewport_height=720','viewport_height=1080'))
    env={**os.environ,'VOID_STUDIO_EVIDENCE':str(out),'GODOT_SILENCE_ROOT_WARNING':'1'}
    for name,args in [('import',['--headless','--import']),('render',['--rendering-method','gl_compatibility'])]:
        r=subprocess.run([a.godot,'--path',str(p),'--audio-driver','Dummy',*args],env=env,capture_output=True,text=True,timeout=150)
        log=r.stdout+r.stderr;(out/(name+'.log')).write_text(log)
        if r.returncode!=0 or 'SCRIPT ERROR:' in log or 'ERROR:' in log: raise RuntimeError(log)
    import json
    from PIL import Image
    m=json.loads((out/'scale_lineup.json').read_text())
    assert m['scene_contract'] and m['texture_rids']==1 and len(m['targets'])==8
    assert Image.open(out/'scale_lineup.png').size==(1920,1080)
