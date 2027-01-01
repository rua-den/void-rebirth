"""Static and provenance checks for generated self-contained Studio file."""
import base64,hashlib,io,json,re,sys,collections
from pathlib import Path
from xml.etree import ElementTree as ET
from PIL import Image
import argparse
source=Path(__file__).resolve().parent.parent
parser=argparse.ArgumentParser();parser.add_argument('--studio',type=Path,default=source)
p=parser.parse_args().studio
h=(p/'index.html').read_text()
m=re.search(r'<script id="studio-data" type="application/json">(.*?)</script>',h,re.S);assert m
d=json.loads(m.group(1))
manifest=json.loads((p/'manifest.json').read_text());assert manifest==d['manifest']
assert 'connect-src \'none\'' in h and 'frame-src \'none\'' in h
assert not re.search(r'<(?:script|img|link|iframe)[^>]+(?:src|href)\s*=\s*["\']https?://',h,re.I)
assert list(manifest['master'])==[1920,1080] and len(d['screens'])==33 and len(d['rows'])==33 and len(d['refs'])==(171 if 'native_release' in manifest else 107)
assert len(d['assets'])==71 and sum(len(s['nodes']) for s in d['screens'])==6524
assert len({s['key'] for s in d['screens']})==33 and sum(s['lane']=='stable' for s in d['screens'])==18
assert all(s['lang']=='vi' for s in d['screens']) and all('ARCHIVE ONLY' in s['status'] for s in d['screens'] if s['lane']!='stable')
assert all('ARCHIVE ONLY' in s['status'] for s in d['screens'] if s['key'].startswith(('11-','12-','12a-','12b-','13-','14-','15-combat','08-merchant','08a-merchant')))
assert set(keys for r in d['rows'] for keys in r['states'])=={s['key'] for s in d['screens']}
assert {r['i'] for r in d['rows'] if not r['states'] and not r['reference_ids']} >= {'29','33'}
assert manifest['accepted_main']==manifest['history'][-1]['accepted_main']
def image_data(src):
 pre,val=src.split(',',1);assert pre.startswith('data:image/') and pre.endswith(';base64');return pre,base64.b64decode(val,validate=True)
def decode(src):
 pre,raw=image_data(src)
 if pre=='data:image/svg+xml;base64':
  xml=ET.fromstring(raw);assert not re.search(br'<(?:script|foreignObject)\b|\son\w+\s*=|(?:href|src)\s*=\s*["\'](?!#)',raw,re.I)
 else:
  with Image.open(io.BytesIO(raw)) as im:im.verify()
 return raw
for id,a in d['assets'].items():
 raw=decode(a['src']);assert hashlib.sha256(raw).hexdigest()==a['sha256']
for r in d['refs']:assert len(r['sha256'])==64;decode(r['thumb'])
for s in d['screens']:
 ids=set()
 for r in s['nodes']:
  assert r['p']==-1 or r['p'] in ids;assert r['id'] not in ids;ids.add(r['id'])
 assert s['digest'] in {x['raw_json_sha256'] for x in manifest['states']}
art=d['art']['profiles'];assert len(art)==33 and len({a['id'] for a in art})==33
assert collections.Counter(a['role'] for a in art)=={'enemy':20,'boss':8,'miniboss':5};assert sum(bool(a['motion']) for a in art)==8
art_preview_count=0;motion_preview_count=0;refs=0;clips=0
for a in art:
 assert {'stock','clarity'}<=set(a['forms'])
 for v in a['previews'].values():decode(v['preview']);art_preview_count+=1
 if a['motion']:
  mo=a['motion'];cells=set();assert 'pending' in mo['status']
  for c in mo['clips']:
   clips+=1
   assert c['frames'] and c['speed']>0
   refs+=len(c['frames'])
   for f in c['frames']:
    assert f['cell'] in mo['cells'];cells.add(f['cell'])
    k=mo['cells'][f['cell']]['preview_id'];assert k in mo['preview_frames']
  assert len(cells)==mo['unique_cells'] and mo['pixel_distinct']==len(mo['preview_frames'])
  for src in mo['preview_frames'].values():decode(src);motion_preview_count+=1
 else:assert 'no R01 alternate' in a['status'] and 'not missing art' in a['status']
assert clips==45 and refs==130 and art_preview_count==74 and motion_preview_count==101
ids=re.findall(r'\bid="([^"]+)"',h.split('<script id="studio-data"')[0]);assert len(ids)==len(set(ids)), 'duplicate DOM id'
print('STATIC_PASS',len(ids),'unique DOM ids',len(d['screens']),'geometry states',len(d['refs']),'actual reference images decoded',len(d['assets']),'original assets digest checked',art_preview_count,'enemy stills',motion_preview_count,'motion cells',clips,'clips',refs,'frame references','SHA',hashlib.sha256((p/'index.html').read_bytes()).hexdigest())
# Distribution/license gate: standalone HTML exposes both complete font notices,
# not just an OS path, a Web link or metadata inaccessible without JS.
import html as html_module
notice_ids={'openSansLicense':'Open-Sans.txt','notoSansLicense':'Noto-Sans.txt'}
for nid,name in notice_ids.items():
 found=re.search(r'<pre id="'+nid+r'"[^>]*>(.*?)</pre>',h,re.S)
 assert found, 'Missing readable offline font notice: '+nid
 assert html_module.unescape(found.group(1))==(source/'licenses'/name).read_text(),nid
open_notice=(source/'licenses/Open-Sans.txt').read_text()
noto_notice=(source/'licenses/Noto-Sans.txt').read_text()
assert 'Digitized data copyright (c) 2010-2011, Google Corporation.' in open_notice
assert (source/'licenses/Apache-2.0.txt').read_text() in open_notice
assert '2010,2012-2020, Google Inc.' in noto_notice and '2015-2020, Google LLC.' in noto_notice
assert (source/'licenses/OFL-1.1.txt').read_text() in noto_notice
# Verify the full distribution texts against the exact retained OS license source.
debian_noto=(source/'licenses/Noto-Sans-debian.txt').read_text()
section=debian_noto.rsplit('\nLicense: OFL-1.1\n',1)[1].split('\nLicense: GPL-3+',1)[0]
normalized='SIL OPEN FONT LICENSE, Version 1.1\n\n'+'\n'.join('' if line.strip()=='.' else line.removeprefix(' ') for line in section.splitlines()).strip()+'\n'
assert normalized==(source/'licenses/OFL-1.1.txt').read_text()
system_apache=Path('/usr/share/common-licenses/Apache-2.0')
if system_apache.is_file():assert system_apache.read_bytes()==(source/'licenses/Apache-2.0.txt').read_bytes()
system_open=Path('/usr/share/doc/fonts-open-sans/copyright')
if system_open.is_file():assert system_open.read_bytes()==(source/'licenses/Open-Sans-debian.txt').read_bytes()
system_noto=Path('/usr/share/doc/fonts-noto-core/copyright')
if system_noto.is_file():assert system_noto.read_bytes()==(source/'licenses/Noto-Sans-debian.txt').read_bytes()
assert 'END OF TERMS AND CONDITIONS' in open_notice and 'TERMINATION' in noto_notice and 'DISCLAIMER' in noto_notice
# Versioned distribution correction must not silently change any source baseline or photo.
old=json.loads((p/'baselines/2027.01.02-v1.json').read_text())
assert manifest['version']==manifest['history'][-1]['version']
assert (p/'baselines'/(manifest['version']+'.json')).read_bytes()==(p/'manifest.json').read_bytes()
assert hashlib.sha256((p/'baselines/2027.01.02-v1.json').read_bytes()).hexdigest()=='17da1ad86a9838b9eee205bf82d21b12581238afcfb05dadde83ebb2c6d675f6'
assert hashlib.sha256((p/'baselines/2027.01.02-v1.1.json').read_bytes()).hexdigest()=='75ea40c790b4c74c0e7fb68c884597b076d734aab0c0123af71fb4edeb89275f'
assert manifest['captures'][:107]==old['captures']
for k in ['states','geometry_source','scene_pack_sha256','review_html_sha256','art_source','art_profile_sha256','art_motion_registry_sha256','w1_1_pack_verified']:
 assert manifest[k]==old[k],k
prior=json.loads((p/'baselines/2027.01.02-v1.1.json').read_bytes())
assert manifest['history'][:2]==prior['history']
previous=None
for h in manifest['history']:
 raw=(p/'baselines'/(h['version']+'.json')).read_bytes()
 if 'parent_manifest_sha256' in h:assert hashlib.sha256(previous).hexdigest()==h['parent_manifest_sha256']
 previous=raw
if 'native_release' in manifest:
 if p==source:
  import hashlib
  # The actual OC-approved published receipt is immutable in the repository;
  # staged synthetic fixture verification deliberately does not consult it.
  receipt=p/'receipts/2027.01.02-v1.2-oc.json'
  raw=receipt.read_bytes()
  h=next(x for x in manifest['history'] if x.get('artifact_id')=='18422849802')
  assert hashlib.sha256(raw).hexdigest()==h['acceptance_sha256']
  assert json.loads(raw)['production']=='b61838c686585b3e646e9a664f2c9786f5b95939'
 sys.path.insert(0,str(source/'source'))
 from refresh import STAGES, MAT, FAILED
 photos=d['refs'][107:]
 codec=manifest['native_release']['preview_encoding']
 assert codec['format']=='WebP' and codec['source_format']=='PNG' and codec['max_dimensions']==[768,432]
 assert codec['resize']=='LANCZOS' and codec['colorspace']=='RGB' and codec['lossless'] is False
 assert codec['quality']==58 and codec['method']==4 and codec['pillow_version'] and codec['libwebp_version']
 if 'art_runtime_catalog' not in manifest: assert (p/'index.html').stat().st_size<11_900_000
 for row in d['rows']:
  prev=prior['evidence_route_mapping'][row['i']]['primary_reference_id']
  if prev is not None: assert row['primary_reference_id']==prev
  if 'native_primary_id' in row:assert row['native_primary_id'] in row['reference_ids']
 assert {(r['resolution'],r['locale'].lower(),r['stage']) for r in photos}=={(wh,lang,st) for wh,lang in MAT for st in STAGES}
 for i,r in enumerate(photos,107):
  assert r['id']==i and (r['route'],r['scope'])==STAGES[r['stage']]
  assert not FAILED.intersection({r['version'],r['production'],r['reviewed'],r['artifact_id']})
  assert r['thumb'].startswith('data:image/webp;base64,')
  raw_thumb=decode(r['thumb']); assert hashlib.sha256(raw_thumb).hexdigest()==r['thumbnail_sha256']
  with Image.open(io.BytesIO(raw_thumb)) as preview:
   assert preview.format=='WEBP' and list(preview.size)==r['thumbnail_size']==[768,432]
  assert manifest['captures'][i]=={k:v for k,v in r.items() if k!='thumb'}
  assert [row['i'] for row in d['rows'] if i in row['reference_ids']]==[r['route']]
 print('NATIVE_REFRESH_PASS 64 scoped native thumbnails checked; historical layout intact')
if 'art_runtime_catalog' in manifest:
 sys.path.insert(0,str(source/'source'))
 from refresh import art_inventory
 registered=art_inventory(manifest['art_runtime_catalog']['profiles'],d['art']['profiles'])
 for row in d['art']['profiles']:
  obs=row['runtime_observation']; assert registered[row['id']]=={k:v for k,v in obs.items() if k!='thumb'}
  if obs['runtime']=='accepted':decode(obs['thumb'])
 print('ART_RUNTIME_CATALOG_PASS exact 33; scoped accepted/pending status; archived scrubber intact')
# Explicit evidence mapping (primary & related variant), broad corpus remains global only.
routes={r['i']:r for r in d['rows']}
for r in d['rows']:
 assert r.get('primary_reference_id')==r['ref']
 assert not set(r['reference_ids']) & set(r['context_reference_ids'])
 if r['ref'] is not None:assert r['reference_ids'][0]==r['ref']
 for i in r['reference_ids']+r['context_reference_ids']:assert 0<=i<len(d['refs'])
assert [d['refs'][i]['key'] for i in routes['23']['reference_ids']]==['wiki-04-pack-salvage-confirm']
assert {d['refs'][i]['key'] for i in routes['28']['reference_ids']}=={'battle-pack','wiki-11-battle-pack-weapon-swap'}
assert all('boss-' in d['refs'][i]['key'] for i in routes['27']['reference_ids'])
assert not routes['30']['reference_ids'] and not routes['33']['reference_ids']
assert manifest['evidence_route_mapping']['23']['primary_reference_id']==97
assert len(manifest['font_notices'])==2
for f in manifest['font_notices']:
 assert hashlib.sha256((source/'licenses'/f['notice_file']).read_bytes()).hexdigest()==f['notice_sha256']
print('DISTRIBUTION_AND_ROUTE_PROVENANCE_PASS full readable offline licenses and explicit route evidence, previous immutable baseline unchanged')
