"""Verify originals and candidate atlases, against actual VOID enemy scene clips. Requires Pillow."""
import hashlib, json, pathlib, re, subprocess, sys, collections
from PIL import Image
p=pathlib.Path(__file__).resolve().parents[1]
repo=pathlib.Path(subprocess.check_output(['git','-C',str(p),'rev-parse','--show-toplevel'],text=True).strip())
def j(path):return json.loads(path.read_text())
def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def blob(path):
 d=path.read_bytes();return hashlib.sha1(b'blob '+str(len(d)).encode()+b'\0'+d).hexdigest()
counts=collections.Counter()
allraw=set()
for n in ['swarmer','grunt','brute','spitter','shieldbearer','hollow_warden','mire_matron','quarry_colossus']:
 folder=p/n;m=j(folder/'manifest.json');out=folder/'atlas.png'
 assert sha(out)==m['atlas_sha256'] and not m['missing']
 atlas=Image.open(out);assert atlas.mode=='RGBA'
 actual=(repo/m['stock_scene']).read_text();sizes={v[1]:float(v[2]) for v in re.finditer(r'\[sub_resource type="Animation" id="([^"]+)"\]\s+length = ([\d.]+)',actual)}
 clips={k:sizes.get(v,1.0) for k,v in re.findall(r'&"(\w+)": SubResource\("([^"]+)"\)',actual)}
 assert clips.keys()==m['clips'].keys()
 for k,seconds in clips.items():
  c=m['clips'][k];assert c['source_clip_seconds']==seconds and c['source_key_coverage'] and all(s in m['frames'] for s in c['source_keys'])
 counts['actor_clips']+=len(clips); seen=set()
 for state,frm in m['frames'].items():
  x,y,w,h=frm['cell']; pix=atlas.crop((x,y,x+w,y+h));ph=hashlib.sha256(pix.tobytes()).hexdigest();assert pix.getbbox() and ph not in seen;seen.add(ph)
  if frm['source']=='ImageGen':
   f=folder/frm['source_path'];assert sha(f)==frm['sha256_original_cell_or_source'] and blob(f)==frm['git_blob'];assert frm['git_blob'] not in allraw;allraw.add(frm['git_blob']);counts['new_monster_keys']+=1
   assert Image.open(f).mode=='RGBA'
  else:assert (repo/frm['source_path']).exists();counts['retained_monster_rests']+=1
 counts['monster_keys']+=len(m['frames'])
 assert all((folder/f).exists() for f in ('candidate.tscn','candidate_frames.tres','motion.mp4','poses.jpg'))
 if (folder/'gear.json').exists():
  cfg=j(folder/'gear.json')
  for dt in cfg['props'].values():
   assert set(dt['frames'])==set(m['frames']) and (folder/dt['sprite']).exists()
   counts['gear_anchors']+=len(dt['frames'])
pgear=p/'equipment'
for id,v in j(pgear/'manifest.json').items():
 raw=pgear/'source'/(id+'.png');assert sha(raw)==v['sha256_source'] and blob(raw)==v['source_blob'] and sha(pgear/(id+'.png'))==v['sha256_normalized'];counts['detachable_props']+=1
km=j(p/'kane/manifest.json');assert len(km['parts'])==13 and sha(p/'kane/atlas.png')==km['atlas_sha256']
for part,val in km['parts'].items():
 raw=(p/'kane' if val['source_type']=='ImageGen' else repo)/val['source_path'];assert sha(raw)==val['source_sha256'] and blob(raw)==val['source_blob'];assert val['joint_support'];counts['new_kane_parts']+=int(val['source_type']=='ImageGen')
expected={'actor_clips':45,'new_monster_keys':96,'retained_monster_rests':5,'monster_keys':101,'gear_anchors':51,'detachable_props':4,'new_kane_parts':12}
assert dict(counts)==expected,(counts,expected)
print('PASS',json.dumps(counts,sort_keys=True))
