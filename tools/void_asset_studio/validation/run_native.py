"""Import and exercise the shipped pack in a fresh, disposable Godot 4.8 project.
The separate project never scans or launches VOID. Repeated use never opens a game save.
Usage: python validation/run_native.py --out /path/to/evidence [--godot godot] [--preview]
"""
import argparse, re, hashlib, json, os, platform, shutil, subprocess, tempfile, time
from pathlib import Path
from PIL import Image

HERE = Path(__file__).resolve().parent
STUDIO = HERE.parent
REPO = STUDIO.parent.parent
BASE = STUDIO / 'library/void_r01'
def hashfile(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()

def audit():
    m = json.loads((BASE/'manifest.json').read_text())
    with Image.open(BASE/m['atlas']) as a:
        assert a.mode == 'RGBA' and a.size == (1536, 768) and hashfile(BASE/m['atlas']) == m['sha256']
        rows = []
        for i, e in enumerate(m['sprites']):
            x,y,w,h = e['rect']
            assert [x,y,w,h] == [i%4*384,i//4*384,384,384]
            tile = a.crop((x,y,x+w,y+h))
            b = tile.getchannel('A').getbbox()
            assert list(b) == e['bounds']
            margin = [b[0],b[1],w-b[2],h-b[3]]
            assert min(margin) >= 4
            px,py = e['pivot_px']
            assert 0 <= px < w and 0 <= py < h
            pixels = list(tile.getdata()) if not hasattr(tile,'get_flattened_data') else list(tile.get_flattened_data())
            key = sum(1 for r,g,bl,al in pixels if al >= 32 and r>190 and bl>190 and g<65)
            rows.append(dict(id=e['id'],bounds=list(b),padding=margin,pivot=e['pivot_px'],
                             bottom_minus_pivot=b[3]-py,visible_px=sum(p[3]>0 for p in pixels),
                             semitransparent_px=sum(0<p[3]<255 for p in pixels),
                             magenta_flag_px=key,scene_sha256=hashfile(BASE/(e['id']+'.tscn'))))
        assert len(rows)==8
    return dict(atlas_sha256=m['sha256'],input_sha256_declared_only=m['input_sha256'],cells=rows)

def stage(target):
    shutil.copytree(HERE/'native',target,dirs_exist_ok=True,ignore=shutil.ignore_patterns('*.uid','.godot'))
    shutil.copytree(BASE,target/'pack',ignore=shutil.ignore_patterns('*.import'))
    paths = ['assets/ui/theme/void_tokens.gd','game/presentation/characters/runtime/motion/motion.gd']
    paths += ['game/presentation/characters/runtime/rig/'+n+'.gd' for n in ('equipment_rig','original_rig','stickman')]
    paths += ['game/presentation/enemies/rig/'+n+'.gd' for n in ('enemy_rig','enemy_part','enemy_shape_batch','grunt_part_atlas','grunt_part_atlas_manifest')]
    paths += ['game/presentation/enemies/scenes/'+n+'.tscn' for n in ('swarmer','grunt','brute','spitter','shieldbearer','warden','matron','colossus')]
    # Resolve the actual live body transitive preloads and named GDScript types.
    # Stage copies only: no mutations to the live renderer, game project or saves.
    paths.append('game/presentation/characters/live/live_equipment_rig.gd')
    classes = {}
    for script in (REPO/'game').rglob('*.gd'):
        match = re.search(r'(?m)^class_name (\w+)',script.read_text(encoding='utf8'))
        if match:
            classes[match[1]] = script.relative_to(REPO).as_posix()
    seen = set()
    while paths:
        rel = paths.pop()
        if rel in seen:
            continue
        seen.add(rel)
        if rel.endswith('.gd'):
            body = '\n'.join(line.split('#')[0] for line in (REPO/rel).read_text(encoding='utf8').splitlines())
            paths.extend(src for src in re.findall(r'"res://([^"]+)"',body) if (REPO/src).is_file())
            paths.extend(classes[k] for k in set(re.findall(r'\b[A-Z]\w+', body)) if k in classes)
        dst=target/rel
        dst.parent.mkdir(parents=True,exist_ok=True)
        shutil.copy2(REPO/rel,dst)

def run():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--out',type=Path,required=True)
    p.add_argument('--godot',default='godot')
    p.add_argument('--preview',action='store_true',help='leave the isolated scene open until manually closed')
    args=p.parse_args()
    out=args.out.resolve()
    out.mkdir(parents=True,exist_ok=True)
    engine=subprocess.check_output([args.godot,'--version'],text=True).strip()
    if not engine.startswith('4.8.stable.') or 'mono' in engine.lower():
        p.error('Requires Godot 4.8 stable Standard, got '+engine)
    (out/'atlas_audit.json').write_text(json.dumps(audit(),indent=2)+'\n')
    with tempfile.TemporaryDirectory(prefix='VOID R01 review ') as t:
        target=Path(t)/'project'
        stage(target)
        env = os.environ.copy()
        env['VOID_STUDIO_EVIDENCE']='' if args.preview else str(out)
        env['GODOT_SILENCE_ROOT_WARNING']='1'
        base = [args.godot,'--path',str(target),'--audio-driver','Dummy']
        def invoke(extra,name):
            cmd=base+extra
            with open(out/(name+'.log'),'w',encoding='utf8') as log:
                proc=subprocess.Popen(cmd,env=env,stdout=log,stderr=subprocess.STDOUT)
                started=time.monotonic()
                peak=0
                while proc.poll() is None:
                    if not args.preview and time.monotonic()-started > 150:
                        proc.kill(); proc.wait()
                        raise TimeoutError(name+" exceeded 150s; see its log")
                    try:
                        for line in Path('/proc/%d/status'%proc.pid).read_text().splitlines():
                            if line.startswith('VmHWM:'):
                                peak=max(peak,int(line.split()[1])*1024)
                    except (FileNotFoundError,PermissionError,ProcessLookupError):
                        pass
                    time.sleep(.15)
            output=(out/(name+'.log')).read_text(errors='replace')
            if proc.returncode or any(s in output for s in ('SCRIPT ERROR:', 'ERROR:')):
                raise RuntimeError(name+' failed: '+output[-5000:])
            return peak or None
        invoke(['--headless','--import'],'import')
        invoke(['--rendering-method','gl_compatibility'],'visual')
        if not args.preview:
            for count in (30,60,100,200):
                fp=out/f'stress_{count}.json'
                peak=invoke(['--rendering-method','gl_compatibility','--','stress',str(count)],f'bench_{count}')
                bench=json.loads(fp.read_text())
                assert bench['scene_contract'] and bench['samples']==120 and bench['draw_calls_p50']>0
                bench.update(process_peak_rss_sampled_bytes=peak,platform=platform.system(),viewport=[1280,720])
                fp.write_text(json.dumps(bench,indent=2)+'\n')
            assert json.loads((out/'native.json').read_text())['scene_contract']
if __name__=='__main__':
    run()
