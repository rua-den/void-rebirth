"""Render the R01 Kane scale card in a fresh isolated Godot 4.8 Standard project.
Run with a graphical display and Pillow installed: python render.py --out <fresh-dir>.
Uses existing R01 scenes, staging helper and review board base, no W2 profile.
"""
import argparse,json,os,shutil,subprocess,sys,tempfile
from pathlib import Path
from PIL import Image
HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE.parent))
from run_native import stage
def main():
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument("--out",required=True,type=Path)
    ap.add_argument("--godot",default="godot");a=ap.parse_args()
    out=a.out.resolve();out.mkdir(parents=True,exist_ok=True)
    assert subprocess.check_output([a.godot,"--version"],text=True).startswith("4.8.stable.")
    im=Image.open(HERE/"kane-candidate.png"); assert im.mode=="RGBA" and im.size==(1119,1406)
    assert im.getchannel("A").point(lambda v:255 if v>32 else 0).getbbox()==(208,162,738,1322)
    with tempfile.TemporaryDirectory(prefix="kane-review-") as t:
        p=Path(t)/"project";stage(p)
        for name in ["lineup.gd","kane-candidate.png"]:shutil.copy2(HERE/name,p/name)
        f=p/"review.tscn";f.write_text(f.read_text().replace("res://review.gd","res://lineup.gd"))
        f=p/"project.godot";f.write_text(f.read_text().replace("viewport_width=1280","viewport_width=1920").replace("viewport_height=720","viewport_height=1080"))
        for name,flags in [("import",["--headless","--import"]),("render",["--rendering-method","gl_compatibility"])]:
            r=subprocess.run([a.godot,"--path",str(p),"--audio-driver","Dummy",*flags],env={**os.environ,"VOID_STUDIO_EVIDENCE":str(out),"GODOT_SILENCE_ROOT_WARNING":"1","XDG_DATA_HOME":t+"/userdata","XDG_CONFIG_HOME":t+"/config","XDG_CACHE_HOME":t+"/cache"},capture_output=True,text=True,timeout=150)
            log=r.stdout+r.stderr;(out/(name+".log")).write_text(log)
            if r.returncode or "ERROR:" in log:raise RuntimeError(log)
    m=json.loads((out/"lineup.json").read_text())
    assert m["scene_contract"] and m["texture_rids"]==1 and m["kane_texture_imported"]
    assert [e["height_px"] for e in m["targets"]]==[58,78,132,85,112,175,135,210]
    assert Image.open(out/"lineup.png").size==(1920,1080)
if __name__=="__main__":main()
