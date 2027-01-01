"""Build the self-contained VOID Studio from exact authorized local data. No network."""
import argparse,base64,collections,hashlib,html,io,json,re,subprocess,zipfile
from pathlib import Path
from PIL import Image
HERE=Path(__file__).resolve().parent
STUDIO=HERE.parent
APPROVED='bceec397bc58272a73fd61a4e83e4e9b4f217dcb'
LAYOUT='4fcf1fba723450a679251a7e783bae3783c65081'
PROOF='7e8da0db27f6551d8df331ea30a480fe9f0662a6'
VERSION='2027.01.02-v1'
EXPECTED_R01={'brute','grunt','hollow_warden','mire_matron','quarry_colossus','shieldbearer','spitter','swarmer'}
def digest(b):return hashlib.sha256(b).hexdigest()
def pack_json(v):return json.dumps(v,ensure_ascii=False,separators=(',',':'))
def read_json(p):return json.loads(p.read_bytes())
def uri(mime,b):return 'data:'+mime+';base64,'+base64.b64encode(b).decode()
def webp(im,limit=(300,300)):
 im=im.copy().convert('RGBA');im.thumbnail(limit,Image.Resampling.LANCZOS);b=io.BytesIO();im.save(b,'WEBP',quality=85,method=4);return uri('image/webp',b.getvalue())
def pathimage(repo,rel):
 p=repo/rel;raw=p.read_bytes()
 with Image.open(io.BytesIO(raw)) as im:
  return dict(path=rel,sha256=digest(raw),size=list(im.size),preview=webp(im))
def motion(repo,profile,head):
 base='assets/review/r01/motion/'+profile
 fr=repo/base/'candidate_frames.tres';at=repo/base/'atlas.png'
 raw=fr.read_bytes();a_raw=at.read_bytes();text=raw.decode()
 regions={}
 for block in re.split(r'(?=\[(?:sub_resource|resource)\b)',text):
  m=re.match(r'\[sub_resource type="AtlasTexture" id="([^"]+)"\]',block)
  if not m:continue
  r=re.search(r'region\s*=\s*Rect2\(([^)]+)\)',block);assert r,m.group(1)
  arr=[int(float(x.strip())) for x in r.group(1).split(',')];assert len(arr)==4
  regions[m.group(1)]=arr
 vals=text.split('animations = ',1)[1].strip()
 vals=re.sub(r'SubResource\("([^"]+)"\)',r'"\1"',vals).replace('&"','"')
 clips0=json.loads(vals)
 clips=[];cells={};pixels={};used=set()
 with Image.open(io.BytesIO(a_raw)) as atlas:
  atlas=atlas.convert('RGBA')
  for c in clips0:
   frames=[]
   for f in c['frames']:
    k=f['texture'];assert k in regions;used.add(k)
    x,y,w,h=regions[k];assert w>0 and h>0 and x>=0 and y>=0 and x+w<=atlas.width and y+h<=atlas.height
    if k not in cells:
     cell=atlas.crop((x,y,x+w,y+h));assert cell.getbbox(),(profile,k)
     pix=digest(w.to_bytes(4,'big')+h.to_bytes(4,'big')+cell.tobytes())
     pixels.setdefault(pix,webp(cell,(280,280)))
     cells[k]={'region':regions[k],'pixel_sha256':pix,'preview_id':pix}
    frames.append({'cell':k,'duration_multiplier':f['duration']})
   assert frames and c['speed']>0
   clips.append(dict(name=c['name'],speed=c['speed'],loop=c['loop'],frames=frames,unique_cells=len({f['cell'] for f in frames}),pixel_distinct=len({cells[f['cell']]['pixel_sha256'] for f in frames})))
  assert len({c['name'] for c in clips})==len(clips)
  shape=[atlas.width,atlas.height]
 gear=repo/base/'gear.json'
 return dict(source_sha=head,clip_file=base+'/candidate_frames.tres',clip_sha256=digest(raw),atlas_file=base+'/atlas.png',atlas_sha256=digest(a_raw),atlas_dimensions=shape,clips=clips,cells=cells,preview_frames=pixels,total_references=sum(len(c['frames']) for c in clips),unique_cells=len(used),pixel_distinct=len(pixels),gear_file=(base+'/gear.json') if gear.is_file() else None,gear_sha256=digest(gear.read_bytes()) if gear.is_file() else None,status='ARCHIVE initial R01 opt-in motion; polish refresh pending')
def art_data(repo,head):
 path='docs/board/data.json';raw=(repo/path).read_bytes();en=json.loads(raw)['enemies']
 assert len(en)==33 and collections.Counter(x['role'] for x in en.values())=={'enemy':20,'boss':8,'miniboss':5}
 actual_r01={k for k,v in en.items() if 'r01' in v['forms']};assert actual_r01==EXPECTED_R01
 rsrc=(repo/'game/presentation/review/r01/r01_motion.gd').read_text()
 rg=re.search(r'const IDS:.*?=\s*\[(.*?)\]',rsrc,re.S);assert rg
 registered=set(re.findall(r'&"([^"]+)"',rg.group(1)));assert registered==actual_r01
 result=[]
 for k,v in sorted(en.items()):
  assert {'stock','clarity'}<=set(v['forms'])
  previews={f:pathimage(repo,'docs/board/img/enemies/'+k+'_'+f+'.png') for f in v['forms']}
  anim=motion(repo,k,head) if k in actual_r01 else None
  result.append(dict(id=k,role=v['role'],areas=sorted(v['stats']),forms=v['forms'],previews=previews,motion=anim,status=('R01 alternate registered; initial archived clip counts / polish pending' if anim else 'Stock + painted clarity modular rig; no R01 alternate (not missing art)'),source_sha=head))
 return dict(source_sha=head,profile_manifest=path,profile_manifest_sha256=digest(raw),motion_registry='game/presentation/review/r01/r01_motion.gd',motion_registry_sha256=digest(rsrc.encode()),profiles=result,summary={'profiles':33,'mob':20,'miniboss':5,'boss':8,'r01':8,'painted_only':25},note='Board stock/clarity stills are historical previews stored in the exact repository SHA; capture build not asserted. R01 body cells cropped from actual SpriteFrames atlas; attachment preview is body-only unless the board still already includes a prop. Registered animation source, not rendered play or visual acceptance. Current artist polish remains pending.')
def build_data(scene_pack,review,repo):
 rawpack=scene_pack.read_bytes();Z=zipfile.ZipFile(io.BytesIO(rawpack));assert Z.testzip() is None
 ix=json.loads(Z.read('interchange/index.json'))
 assert ix['source_baseline']==LAYOUT and len(ix['states'])==33
 assets={}
 for a in ix['assets']:
  raw=Z.read('interchange/'+a['file']);assert digest(raw)==a['sha256_payload']
  mime='image/svg+xml' if a['type']=='svg' else 'image/png';assets[a['id']]=dict(src=uri(mime,raw),width=a['width'],height=a['height'],sha256=a['sha256_payload'],source=a['source'])
 screens=[]
 for rec in ix['states']:
  raw=Z.read('interchange/'+rec['file']);s=json.loads(raw)
  s['digest']=digest(raw);s['status']='ARCHIVE ONLY · changed/pending slice' if s['lane']!='stable' else ('HISTORICAL BOARD MODAL · underlying scene omitted' if s['key'].startswith('00-away') else 'OBSERVED AS-IS BASELINE · source '+LAYOUT[:8])
  assert s['lang']=='vi' and len(s['nodes'])==rec['native_records']
  ids=set()
  for n in s['nodes']:
   assert n['id'] not in ids and (n['p']==-1 or n['p'] in ids)
   ids.add(n['id'])
   for k in ('texture','icon','gear','area_art'):
    if n.get(k):assert n[k] in assets
   for k in ('panel','surface','bar'):
    if (n.get(k) or {}).get('kind')=='nine':
     for _,__,aid in n[k]['tiles']:assert aid in assets
  screens.append(s)
 assert sum(s['lane']=='stable' for s in screens)==18
 assert all('ARCHIVE ONLY' in s['status'] for s in screens if s['lane']!='stable')
 rev=review.read_text();g=json.JSONDecoder().raw_decode(rev.split('const D=',1)[1])[0];refs=g['refs'];rows=g['rows']
 assert len(refs)==107 and len(rows)==33
 for i,r in enumerate(refs):
  src=r['source'];r['id']=i
  r['locale']='VI' if src.startswith('VI') or 'Board • VI' in src else 'EN' if src.startswith('EN') else 'unknown'
  m=re.search(r'(\d+)\s*[×x]\s*(\d+)',src);r['resolution']='x'.join(m.groups()) if m else 'unknown'
  assert len(r['sha256'])==64 and r['thumb'].startswith('data:image/')
 route_keys={s['key']:s for s in screens}
 for r in rows:
  r['states']=[name+'/'+loc for name,loc,*_ in r['layout'] if name+'/'+loc in route_keys]
  if r['i']=='08':r['states']=['00-away-rewards/vi']

 assert set(k for r in rows for k in r['states'])==set(route_keys)
 art=art_data(repo,APPROVED)
 fonts=[]
 for name,p in [('StudioOpen','/usr/share/fonts/truetype/open-sans/OpenSans-Semibold.ttf'),('StudioNoto','/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf')]:
  f=Path(p);fonts.append(dict(name=name,src=uri('font/ttf',f.read_bytes()),sha256=digest(f.read_bytes()),weight='600' if name=='StudioOpen' else '400'))
 pack_file=repo/'game/presentation/screens/inventory/pack_popup.gd'
 assert pack_file.is_file()
 # Source digest pinned by W1.1 R2 independent receipt; do not infer same snapshot SHA.
 pack_digest=digest(pack_file.read_bytes())
 assert pack_digest=='66d4c54a2e2bbfa4c7a3ab9a522c88c0c5869397ea1bbb41c3876656cebe78f7'
 manifest={'schema':'void-studio/baseline-v1','version':VERSION,'accepted_main':APPROVED,'master':[1920,1080],'compatibility_reference':[1280,720],'scope':'docs-only reference; no runtime acceptance','geometry_source':LAYOUT,'geometry_vi_status':'32 runtime Control states GUT 1/1 19 assertions; Away one historical board decomposition','geometry_en_status':'NOT_RUN valid fixture; failed old run excluded; do not fabricate','w1_1_pack_verified':{'proof_build_sha':PROOF,'published_main_sha':APPROVED,'pack_file_sha256':pack_digest,'proof_status':'36 native EN/VI × resolutions screenshots; code file equality checked; older geometry ARCHIVE ONLY'},'state_count':len(screens),'route_count':len(rows),'evidence_count':len(refs),'stable_states':18,'pending_states':15,'scene_pack_sha256':digest(rawpack),'review_html_sha256':digest(review.read_bytes()),'states':[dict(key=s['key'],locale=s['lang'],name=s['name'],source_sha=s['head'],raw_json_sha256=s['digest'],lane=s['lane'],status=s['status'],source_method=s['method'],source_controls=len(s['nodes'])) for s in screens],'captures':[{k:v for k,v in r.items() if k!='thumb'} for r in refs],'art_summary':art['summary'],'art_source':art['source_sha'],'art_profile_sha256':art['profile_manifest_sha256'],'art_motion_registry_sha256':art['motion_registry_sha256'],'history':[{'version':VERSION,'accepted_main':APPROVED,'geometry_baseline':LAYOUT,'proof_build':PROOF,'status':'First HTML LOCAL reference baseline; retain immutable manifest, export drafts separately'}]}
 return dict(manifest=manifest,screens=screens,assets=assets,rows=rows,refs=refs,art=art,fonts=fonts)
def embedded(path):
 txt=path.read_text();m=re.search(r'<script id="studio-data" type="application/json">(.*?)</script>',txt,re.S);assert m,'No Studio data payload';return json.loads(m.group(1))
# These exact capture keys identify the visible route, not every screen/state
# in a proof batch. In particular a Pack run is not Enhance or combat-Pack proof.
# Primary review IDs from original corpus are immutable.
DIRECT_VARIANTS={
 '01':['wiki-menu-lv30-1280x720','wiki-01-base-menu','wiki-07-base-menu-equipped'],
 '05':['wiki-rank1-choice-1280x720','wiki-rank1-choice-1920x1080'],
 '06':['wiki-rank1-committed-1280x720'],
 '20':['r2-06a-full-pack','r2-01-pack','01-pack','pack','wiki-02-pack-popup-6x5'],
 '21':['r2-06b-full-pack-long-pinned','r2-06c-full-pack-long-rolls','r2-02-pack-pinned','02-pack-pinned','pack-compare','wiki-03-pack-item-compare'],
 '22':['r2-03-stash-pinned','r2-04-stash','03-stash-pinned','04-stash','wiki-05-pack-stash-store'],
 '24':['r2-05-skills','05-skills'],
 '25':['r2-06-skill-loadout','06-skill-loadout'],
 '26':['battle-start','battle-03','battle-08','battle-14','battle-22','battle-29','wiki-run-hud-4x-1280x720','wiki-08-battle-early','wiki-09-battle-skill-cooldown','wiki-10-battle-wave-progress'],
 '27':['boss-start','boss-03','boss-06','boss-09','boss-12','boss-15'],
 '28':['wiki-11-battle-pack-weapon-swap'],
}
# Explicitly contextual; always separated from route evidence. Remaining captures
# live only in the global evidence atlas unless directly mapped above.
CONTEXT_VARIANTS={
 '23':['r2-02-pack-pinned','r2-06b-full-pack-long-pinned'],
 '32':['battle-start','battle-03','battle-08','battle-22','battle-29'],
}
ROUTE_NOTES={
 '20':'Pack lưới/trang bị: R2 06a & 01 là Pack; ảnh wiki 30 ô chỉ là lịch sử, không chứng minh current 50 ô.',
 '21':'Inspector pinned/Rolls/compare có ảnh riêng; không khẳng định mọi giao dịch hoặc W1.2/W1.3 từ ảnh R2.',
 '22':'Ảnh Stash thường/pinned, không khẳng định mọi điều kiện đầy kho hoặc chuyển thất bại.',
 '23':'Ảnh chính chỉ chứng minh modal phân giải (Salvage) lịch sử. Chưa có ảnh riêng cho Enhance, khóa hoặc giao dịch bị từ chối; cây Control Enhance cũng là archive.',
 '24':'Ảnh Skills là build đã ghi; không khẳng định Base read-only hoặc mọi Rank bằng cùng ảnh.',
 '25':'Ảnh Skill Loadout riêng; không coi Pack hay inventory là bằng chứng cho mọi hành động reset/apply.',
 '26':'Ảnh HUD combat thường và các thời điểm riêng; không gắn Pack trong trận/boss làm bằng chứng cho trạng thái HUD khác.',
 '27':'Chỉ ảnh boss được ghi cho nhóm này. Các timestamp không chứng minh mọi ngưỡng Enrage hoặc thay đổi thanh boss mới.',
 '28':'Chỉ ảnh mở Pack trong trận / đổi vũ khí trong trận; không phải Pack ở sảnh, Stash, hoặc Skills. Ảnh lưu trữ không xác nhận latest W1.',
 '32':'Ảnh chính battle-14 chỉ là một thời điểm; không đủ chứng minh đồng thời HP thấp, cooldown, cảnh báo và loot.',
}
CONTEXT_NOTES={
 '23':'R2 ảnh inspector Pack cung cấp bối cảnh giao diện vật phẩm chung, KHÔNG phải bằng chứng của Enhance, lock, Salvage, hoặc lỗi giao dịch.',
 '32':'Ảnh combat thường khác chỉ là bối cảnh HUD, KHÔNG phải chứng cứ riêng của HP thấp, thông báo, cooldown hoặc nhặt đồ đồng thời.',
}
REVIEW_VERSION='2027.01.02-v1.1'
def apply_distribution_review(data):
 refs=data['refs'];rows=data['rows'];m=data['manifest']
 def ids_for(keys):
  return [r['id'] for k in keys for r in refs if r['key']==k]
 for r in rows:
  rid=r['i'];primary=r['ref']
  direct=([primary] if primary is not None else [])+ids_for(DIRECT_VARIANTS.get(rid,[]))
  direct=list(dict.fromkeys(direct));context=[i for i in dict.fromkeys(ids_for(CONTEXT_VARIANTS.get(rid,[]))) if i not in direct]
  r['primary_reference_id']=primary;r['reference_ids']=direct;r['context_reference_ids']=context
  r['evidence_note']=ROUTE_NOTES.get(rid,'Ảnh ghi nhận một phần luồng; không suy ra mọi biến thể hoặc main mới.' if direct else 'Chưa có ảnh riêng đã xác định cho luồng này; các ảnh khác nằm ở atlas chung.')
  r['context_evidence_note']=CONTEXT_NOTES.get(rid,'Các ảnh bối cảnh không phải bằng chứng riêng cho luồng.')
 m['version']=REVIEW_VERSION
 m['distribution_revision']='P2 review correction: readable complete font licenses and route-scoped primary/variant/context evidence. Original game, state records, captures, art and digests unchanged.'
 if not any(h['version']==REVIEW_VERSION for h in m['history']):
  m['history'].append({'version':REVIEW_VERSION,'accepted_main':m['accepted_main'],'geometry_baseline':m['geometry_source'],'proof_build':m['w1_1_pack_verified']['proof_build_sha'],'status':'Distribution and association correction only; immutable original v1 manifest retained; source SHA and draft baseline digests unchanged'})
 m['evidence_route_mapping']={r['i']:{k:r[k] for k in ('primary_reference_id','reference_ids','context_reference_ids','evidence_note','context_evidence_note')} for r in rows}
 m['font_notices']=[]
 for f,name,lic in [('StudioOpen','Open-Sans.txt','Apache-2.0'),('StudioNoto','Noto-Sans.txt','OFL-1.1')]:
  font=next(x for x in data['fonts'] if x['name']==f)
  m['font_notices'].append(dict(embedded_font=f,font_sha256=font['sha256'],license=lic,notice_file=name,notice_sha256=digest((STUDIO/'licenses'/name).read_bytes())))
 return data

def output(data,target,manifest,*,prepared=False):
 # Never downgrade a versioned native/art release when rebuilding embedded data.
 if not prepared and data['manifest']['version'] in (VERSION,REVIEW_VERSION):
  data=apply_distribution_review(data)
 template=(HERE/'template.html').read_text()
 payload=pack_json(data).replace('<','\\u003c').replace('>','\\u003e').replace('&','\\u0026')
 text=template.replace('/*STUDIO_DATA*/{}',payload).replace('/*STUDIO_MODEL*/',(HERE/'model.js').read_text()).replace('/*STUDIO_VIEW*/',(HERE/'view.js').read_text())
 for marker,notice in [('/*OPEN_SANS_NOTICE*/','Open-Sans.txt'),('/*NOTO_SANS_NOTICE*/','Noto-Sans.txt')]:
  assert text.count(marker)==1
  text=text.replace(marker,html.escape((STUDIO/'licenses'/notice).read_text()))
 assert text.count('id="studio-data"')==1
 target.write_text(text,encoding='utf-8');manifest.write_text(json.dumps(data['manifest'],ensure_ascii=False,indent=2)+'\n')
 print('STUDIO_BUILT',target.name,target.stat().st_size,digest(target.read_bytes()),'screens',len(data['screens']),'refs',len(data['refs']),'enemies',len(data['art']['profiles']))
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--repo',type=Path,default=STUDIO.parent.parent);p.add_argument('--scene-pack',type=Path);p.add_argument('--review',type=Path);p.add_argument('--reuse',type=Path);p.add_argument('--output',type=Path,default=STUDIO/'index.html');p.add_argument('--manifest',type=Path,default=STUDIO/'manifest.json');args=p.parse_args()
 if args.reuse:
  data=embedded(args.reuse)
 else:
  if not args.scene_pack or not args.review:p.error('--scene-pack and --review are required unless --reuse is used')
  head=subprocess.check_output(['git','-C',str(args.repo),'rev-parse','HEAD'],text=True).strip();assert head==APPROVED,(head,APPROVED)
  data=build_data(args.scene_pack,args.review,args.repo)
 output(data,args.output,args.manifest)
