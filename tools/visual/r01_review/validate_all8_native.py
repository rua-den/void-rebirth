"""DRAFT NOT_RUN. Validate all actual stage/route receipts for one native resolution, compare both arms."""
import hashlib,json,sys,re,math
from pathlib import Path
from fractions import Fraction
OUT,DIMS,CONTRACT=Path(sys.argv[1]),sys.argv[2],Path(sys.argv[3]);W,H=map(int,DIMS.split('x'))
c=json.loads(CONTRACT.read_text());expected=c['arms'];sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest();sha_bytes=lambda b:hashlib.sha256(b).hexdigest()
read=lambda p:json.loads(p.read_text())
lines=lambda p:[json.loads(s) for s in p.read_text().splitlines()]
def verify_result(p,arm,mode,id=None):
 r=read(p/'result.json');assert r['passed'] and r['checks']>0 and r['arm']==arm and r['mode']==mode and r['dims']==[W,H]
 if id is not None:assert r['profile']==id
 assert r['display']=='X11' and r['render_method']=='gl_compatibility' and r['render_driver'].lower()=='opengl3'
 assert any(x in r['renderer'].lower() for x in ('llvmpipe','softpipe')) and r['engine']=='4.8-stable (official)' and r['engine_hash'].startswith('6b1d9928d')
 assert r['engine_major']==4 and r['engine_minor']==8 and r['engine_status']=='stable' and r['engine_build']=='official'
 assert abs(r['camera_scale']-.664601743*W/1920)<1e-7 and r['contract_sha256']==sha(CONTRACT)
 assert 'SCRIPT ERROR' not in (p/'run.log').read_text() and re.search('R01_ALL8_NATIVE PASS', (p/'run.log').read_text())
 return r
def idx(starts,phase):return max(i for i,x in enumerate(starts) if x<=phase)
def near(a,b,t=1e-4):
 if isinstance(a,list):return len(a)==len(b) and all(near(x,y,t) for x,y in zip(a,b))
 return abs(float(a)-float(b))<t
def observed(row,rec,clip,index,side):
 key=rec['clips'][clip]['keys'][index];want=rec['keys'][key]
 assert row['animation']==clip and row['frame']==index and row['page'].endswith('/'+row['id']+'/'+want['page']) and near(row['rect'],want['rect'])
 assert near(row['offset'],rec['offset']) and near(row['scale'],[-1 if side=='left' else 1,1])
 assert set(row['props'])==set(rec['props'])
 for name,d in rec['props'].items():
  q=row['props'][name];g=d['frames'][key]
  assert near(q['position'],g['position']) and near(q['angle'],g['angle_deg'],.001) and near(q['offset'],[-x for x in d['source_grip']]) and near(q['scale'],[d['native_scale']]*2)
  assert q['behind']==d['behind'] and q['texture'].endswith('/equipment/'+name+'.png')
def captures(p):
 rows=lines(p/'captures.jsonl');pack=read(p/'packaging.json')
 assert pack['pixel_receipts_verified'] and not pack['synthetic_test_only'] and len(rows)==pack['capture_count']
 assert len(rows)==len({r['name'] for r in rows})
 by={r['name']:r for r in rows};encoded=set()
 for v in pack['videos']:
  assert v['rate']==30 and v['frames']==len(v['source_pngs'])==len(v['decoded_rgb_sha256_by_frame']) and v['pixel_exact_rgb'] and sha(p/v['video'])==v['sha256']
  encoded.update(v['source_pngs']);assert all(s in by for s in v['source_pngs'])
 for r in rows:
  assert r['framebuffer_dimensions']==[W,H] and re.fullmatch('[a-f0-9]{64}',r['full_rgba_sha256'])
  x,y,w,h=r['crop_rect'];assert x>=0 and y>=0 and x+w<=W and y+h<=H
  if r['name'] not in encoded:assert sha(p/r['name'])==r['saved_png_sha256']
  if r['representative_full']:assert sha(p/r['representative_full'])==r['representative_full_png_sha256']
 return rows,pack
def verify_stage(p,arm,id):
 verify_result(p,arm,'stage',id);rows,pack=captures(p)
 rec=expected[arm][id];cand=expected['candidate'][id]
 for side in ['left','right']:
  for clip in ['idle','walk']:
   starts=cand['clips'][clip]['phase_starts'];own=rec['clips'][clip]['phase_starts']
   sel=[r for r in rows if r['name'].startswith(f'{side}-{clip}-phase-')]
   assert len(sel)==len(starts)
   for i,r in enumerate(sel):
    m=r['metadata'];assert m['kind']=='exact-selector' and m['clip']==clip and m['index']==i and near(m['phase'],starts[i])
    observed(m['observed'],rec,clip,idx(own,starts[i]),side)
    if i==0:assert r['representative_full']
   count=round(rec['clips']['idle']['duration']*30) if clip=='idle' else 30
   play=[r for r in rows if r['name'].startswith(f'{side}-{clip}-play-')]
   assert len(play)==count
   for i,r in enumerate(play):
    m=r['metadata'];assert m['i']==i and m['kind']==('native-idle-30hz' if clip=='idle' else 'native-distance-stride-30hz')
    actual=m['observed']
    phase=(actual['clock']/rec['clips']['idle']['duration'])%1 if clip=='idle' else (actual['walk_distance']/m['cycle_length'])%1
    # Floating arithmetic tolerance only for phase receipt; exact selector index still validated.
    assert near(phase,m['phase']) or near(abs(phase-m['phase']),1)
    observed(actual,rec,clip,idx(own,m['phase']),side)
   v=next(x for x in pack['videos'] if x['video']==f'{side}-{clip}-play.mp4')
   assert v['frames']==count and v['source_crop_video']
  assert any(r['name']==side+'-painted.png' and r['representative_full'] for r in rows)
  assert any(r['name']==side+'-threshold.png' and r['representative_full'] for r in rows)
  assert any(r['name']==side+'-attack.png' and r['representative_full'] for r in rows)
  assert any(r['name']==side+'-death-terminal.png' for r in rows)
 cue=read(p/'cue-selector-trace.json');assert len(cue)==2
 for d in cue:
  side=d['side'];seq=[('attack',0)]+[('attack',i) for i in [1,1,1,2,2,2]]+[('hurt',1),('hurt',2)]
  if 'windup' in rec['clips']:seq += [('windup',i) for i in [0,0,1,1]]
  if 'enrage' in rec['clips']:seq += [('enrage',i) for i in [0,0,1,1]]
  ds=rec['clips']['death']['phase_starts'];seq += [('death',idx(ds,v)) for v in [0,.099999,.10,.309999,.31,.519999,.52,.999999]]
  assert len(seq)==len(d['rows'])
  for (clip,i),r in zip(seq,d['rows']):observed(r,rec,clip,i,side)
 perf=read(p/'software-frame-latency.json');assert len(perf)==120 and all(r['wall_us']>0 for r in perf)
 return {'actor':id,'captures':len(rows),'videos':len(pack['videos']),'software_wall_us_p50':sorted(r['wall_us'] for r in perf)[60]}
def same_action(a,b):
 return all(a.get(k)==b.get(k) for k in ('actor','action_sequence','action_def_id','delivery_kind','start_tick','release_tick','end_tick'))
def scope_owns(current,event,phase):
 return bool(current) and same_action(current,event) and current['action_instance_id']==event['action_sequence'] and current['phase']==phase
def unmasked(s):
 return not s['died'] and s['hurt_t']<=0 and (s['attack_t']<0 or not s['masked'])
def busy(s):return s['attack_t']>=0 or s['windup_t']>=0
def verify_record(trace,r):
 tick=r['processed_tick'];assert r['event_tick']==tick and 0<=tick<len(trace)
 rows=[e for e in trace[tick][2] if e[2]==r['event_id'] and e[3]==tick and e[4]==r['kind'] and e[5]==r['actor']]
 assert len(rows)==1
 e=rows[0]
 for field,index in [('typed',12),('action_sequence',13),('impact_index',14),('action_def_id',15),('action_category',17),('delivery_kind',18),('start_tick',19),('release_tick',20),('end_tick',21),('applied_damage',8),('target',6),('area_pulse_index',29)]:
  assert r[field]==e[index],(field,r[field],e[index])
 assert bool(r['mastery_secondary'])==bool(e[24]) and bool(r['frenzy_fork'])==bool(e[26]) and bool(r['projectile_continues'])==bool(e[27])
 assert r['burn']==(e[18]=='burn')
 assert r['identity_ok']==bool(r['typed'] and r['projected_typed'] and r['action_sequence']>0 and r['projected_action_instance_id']==r['action_sequence'] and r['projected_action_def_id']==r['action_def_id'])
 return e
def eligible_projected_event(e,row,actor):
 # Reproduce the actual CombatVisualProjection.resolved_events inclusion
 # filters using the raw authority inputs, not receipt-record assertions.
 kind=e[4]
 if e[5]!=actor or actor[1]<=0 or e[0]!=row[6] or e[1]!=row[7] or actor[0]!=row[1][0] or e[3]!=row[0]:return False
 if kind not in ('action_started','action_cancelled','attack_hit','projectile_released'):return False
 if not e[12] and kind!='attack_hit':return False
 if e[6][0]!=actor[0] or e[6][1]<=0:return False
 if kind=='projectile_released':
  t=e[32]
  if not (e[18]=='projectile' and e[13]>0 and e[3]==e[20] and t['origin'] is not None and t['endpoint'] is not None and all(math.isfinite(v) for v in t['origin']+t['endpoint']) and type(t['arrival_tick']) is int and type(t['expiry_tick']) is int and min(t['arrival_tick'],t['expiry_tick'])>e[20]):return False
  if t['contact_policy']=='first_eligible_contact' and not (t['travel_float'] and t['travel_ticks_exact'] is not None and math.isfinite(t['travel_ticks_exact']) and t['travel_ticks_exact']>0):return False
 return True
def ownership_evidence(trace,action_track,obs,witness,rec,id):
 # Preserve and independently verify every projected target action event that
 # the actual arena consumed, not just the first hit that happens to coincide
 # with a visible attack. Raw selected authority event fields match each row.
 track={(x['tick'],tuple(x['actor'])):x for x in action_track}
 assert len(track)==len(action_track)
 all_releases={}
 for x in action_track:
  indices=[r['row_index'] for r in x['records']]
  assert indices==sorted(indices) and len(set(indices))==len(indices)
  for r in x['records']:
   assert r['processed_tick']==x['tick'] and r['actor']==x['actor'];verify_record(trace,r)
   if r['kind'] in ('attack_hit','projectile_released'):
    key=(r['processed_tick'],tuple(r['actor']),r['event_id'])
    assert key not in all_releases
    all_releases[key]=r
 observed_keys={(x['event']['processed_tick'],tuple(x['event']['actor']),x['event']['event_id']) for x in obs}
 assert len(observed_keys)==len(obs) and observed_keys==set(all_releases),'retain every projected target release row'
 for x in obs:
  r=x['event'];key=(r['processed_tick'],tuple(r['actor']),r['event_id'])
  assert all_releases[key]==r
  assert x['records']==track[(r['processed_tick'],tuple(r['actor']))]['records']
  assert x['pre']==track[(r['processed_tick'],tuple(r['actor']))]['pre']
  assert x['applied']==track[(r['processed_tick'],tuple(r['actor']))]['applied']
  assert x['advanced']==track[(r['processed_tick'],tuple(r['actor']))]['advanced']
  assert x['current']==track[(r['processed_tick'],tuple(r['actor']))]['current']
  if not x['qualifying']:assert x['reason'] and not x['ownership']
 tick=witness['processed_tick'];actor=witness['actor']
 matches=[x for x in obs if x['qualifying'] and x['event']['actor']==actor and x['event']['event_id']==witness['event_id'] and x['event']['processed_tick']==tick]
 assert len(matches)==1
 z=matches[0];r=z['event'];owner=z['owner'];st=owner['start'];pr=z['pre'];ap=z['applied'];ad=z['advanced'];cur=z['current']
 assert all(witness[k]==v for k,v in r.items()) and witness['ownership']==z['ownership']
 assert z['reason']=='' and not owner['overlap'] and not owner['cancelled'] and not owner['consumed'] and not owner['ambiguous']
 assert same_action(st,r) and st['kind']=='action_started' and st['identity_ok'] and st['processed_tick']==st['start_tick']
 verify_record(trace,st)
 st_track=track[(st['processed_tick'],tuple(st['actor']))]
 assert st in st_track['records'] and owner['start_pre']==st_track['pre'] and owner['start_applied']==st_track['applied'] and owner['start_current']==st_track['current']
 assert not busy(owner['start_pre']),'overlapping attack/windup at selected action start'
 # Compare raw projected sequence and receipt sequence over the whole cue-
 # owning start/release window. No omitted start/cancel/hit/release can
 # be concealed by changing a receipt and its observation together.
 window=[]
 for t in range(st['processed_tick'],tick+1):
  raw=[(e[2],e[4]) for e in trace[t][2] if eligible_projected_event(e,trace[t],actor)]
  records=track.get((t,tuple(actor)),{}).get('records',[])
  assert raw==[(e['event_id'],e['kind']) for e in records],('missing/extra projected authority row',t,raw)
  window.extend((t,eid,kind) for eid,kind in raw)
 assert window==[(st['processed_tick'],st['event_id'],'action_started'),(tick,r['event_id'],r['kind'])],'competing action in selected cue ownership window'
 assert scope_owns(owner['start_current'],st,'windup') or scope_owns(owner['start_current'],st,'recovery')
 assert r['identity_ok'] and r['projected_delivery_kind']==r['delivery_kind'] and r['release_tick']==tick
 assert not any(r[k] for k in ['burn','mastery_secondary','frenzy_fork','projectile_continues']) and max(r['impact_index'],r['projected_impact_index'])<=0 and max(r['area_pulse_index'],r['projected_area_pulse_index'])<0
 assert [e for e in z['records'] if e['kind'] in ('attack_hit','projectile_released')]==[r]
 assert not any(e['kind']=='action_cancelled' for e in z['records'])
 assert all(unmasked(s) for s in (pr,ap,ad)) and ad['animation']=='attack' and ad['frame']==1
 assert scope_owns(cur,r,'recovery')
 if r['kind']=='attack_hit':assert r['delivery_kind']!='projectile' and r['applied_damage']>0 and r['projected_applied_damage']>0
 else:assert r['kind']=='projectile_released' and r['delivery_kind']=='projectile'
 mode=z['ownership'];natural=owner['natural']
 if mode in ('event_released_owned_windup','owned_natural_timer_release'):
  assert scope_owns(owner['start_current'],st,'windup') and owner['start_applied']['windup_t']>=0 and owner['start_applied']['attack_t']<0 and unmasked(owner['start_applied'])
 if mode=='event_started_attack':
  assert not busy(pr) and r['kind']=='attack_hit' and ap['windup_t']<0 and near(ap['attack_t'],0)
 elif mode=='event_released_owned_windup':
  assert pr['windup_t']>=0 and pr['attack_t']<0 and ap['windup_t']<0 and near(ap['attack_t'],.14)
 elif mode=='owned_natural_timer_release':
  assert natural and natural['tick']==tick-1 and same_action(natural['start'],r) and natural['no_competing_rows']
  n=track[(natural['tick'],tuple(actor))]
  assert n['records']==[] and n['natural']==natural and n['applied']==natural['before'] and n['advanced']==natural['after'] and n['current']==natural['current']
  assert scope_owns(natural['current'],r,'windup') and natural['current']['next_release_tick']==tick
  assert natural['before']['windup_t']>=0 and natural['before']['attack_t']<0 and natural['after']['windup_t']<0 and 0<=natural['after']['attack_t']<.55
  assert unmasked(natural['before']) and unmasked(natural['after'])
  assert pr['windup_t']<0 and near(pr['attack_t'],natural['after']['attack_t']) and near(ap['attack_t'],pr['attack_t'])
 else:raise AssertionError('unrecognised cue ownership '+str(mode))
 assert z['hp']>0 and (id!='quarry_colossus' or z['hp']*2<=z['max_hp'])
 snapshot=trace[tick][1][3]
 a=next(e for e in snapshot if e[0]==actor)
 assert a[4]==z['hp'] and a[5]==z['max_hp']
 row=z['observed'];observed(row,rec,'attack',1,'left' if row['scale'][0]<0 else 'right')
 # Exact cross-arm ownership digest comprises event, source start, scheduler
 # identity, all relevant timers/mask and natural transition. Presentation idle
 # frame differs by design, so exclude unrelated pre-attack art frame number.
 slim=lambda x:{k:v for k,v in x.items() if k not in ('animation','frame')}
 evidence={'owner':mode,'start':st,'start_current':owner['start_current'],'start_pre':slim(owner['start_pre']),'start_applied':slim(owner['start_applied']),
  'current':cur,'release':r,'pre':slim(pr),'applied':slim(ap),'advanced':ad,'natural':({**natural,'before':slim(natural['before']),'after':slim(natural['after'])} if natural else {})}
 return sha_bytes(json.dumps(evidence,sort_keys=True,separators=(',',':')).encode())


def verify_route(p,arm,id,screen=False):
 mode='screen-colossus' if screen else ('grunt-route' if id=='grunt' else 'colossus-route')
 verify_result(p,arm,mode,id)
 if not screen:rows,pack=captures(p)
 trace=lines(p/'route-ticks.jsonl');assert trace
 for i,r in enumerate(trace):assert r[0]==i and r[1][1]==i+1 and r[5] is True
 vis=read(p/'route-visual.json');final=read(p/'route-final.json');assert vis['seen_form'] and vis['seen_contact'] and final['completed'] and final['rewards'] and final['duplicate_rewards']==0
 if id=='quarry_colossus':assert vis['painted_above_half']
 witness=vis['contact_witness'];assert witness['profile']==id and witness['snapshot_tick']==witness['processed_tick']+1 and witness['processed_tick']==witness['event_tick']
 assert witness['kind'] in ['attack_hit','projectile_released']
 tick=witness['processed_tick'];ev=trace[tick][2]
 assert any(e[2]==witness['event_id'] and e[3]==tick and e[4]==witness['kind'] and e[5]==witness['actor'] for e in ev)
 obs=read(p/'route-events-observed.json');action_track=lines(p/'route-action-track.jsonl')
 ownership_sha=ownership_evidence(trace,action_track,obs,witness,expected[arm][id],id)
 samples=read(p/'route-contact-samples.json')
 assert 8<=len(samples)<=30
 if not screen:
  assert any(r['name']=='route-contact.png' and r['crop_rect']==[0,0,W,H] for r in rows)
  v=next(v for v in pack['videos'] if v['video']=='route-clip.mp4')
  assert len(samples)==v['frames'] and not v['source_crop_video']
 assert all(r['tick']==witness['snapshot_tick']+2*i for i,r in enumerate(samples))
 return {'seed':vis['seed'],'spread':vis['spread'],'witness':witness,'ownership_sha256':ownership_sha,'trace_sha256':sha(p/'route-ticks.jsonl'),'final_sha256':sha(p/'route-final.json')}
def fixture_digest(r):return sha_bytes(json.dumps(r,sort_keys=True,separators=(',',':')).encode())
if len(sys.argv)==5 and sys.argv[4]=='screen':
 assert DIMS=='1280x720'
 route=verify_route(OUT,'baseline','quarry_colossus',screen=True)
 print(json.dumps({'route':route,'sha256':fixture_digest(route)},sort_keys=True,separators=(',',':')))
 sys.exit(0)
assert len(sys.argv)==5,'missing locked baseline fixture'
screen=read(Path(sys.argv[4]))
assert fixture_digest(screen['route'])==screen['sha256'],'invalid screen fixture digest'
report={'dims':DIMS,'stage':{},'routes':{},'screen_fixture':screen}
for arm in ['baseline','candidate']:
 report['stage'][arm]=[verify_stage(OUT/arm/'stage'/id,arm,id) for id in expected[arm]]
 report['routes'][arm]={id:verify_route(OUT/arm/mode,arm,id) for id,mode in [('grunt','grunt-route'),('quarry_colossus','colossus-route')]}
assert report['routes']['candidate']==report['routes']['baseline'],'selected authority trace/accepted event/fixture parity'
for arm in ('baseline','candidate'):
 assert report['routes'][arm]['quarry_colossus']==screen['route'],'exact screened contact witness/authority/final/ownership mismatch'
report['status']='NATIVE_STAGE_AND_SELECTED_LEGAL_ROUTE_PASS; owner appearance/performance physical qualification NOT_RUN'
(OUT/'comparison.json').write_text(json.dumps(report,indent=2)+'\n')
print('R01_ALL8_COMPARE PASS',DIMS)
