"""Independent comparison of already-recorded actual fixed Canopy logical routes; no timing."""
import collections,hashlib,json,pathlib,sys
base,candidate=map(pathlib.Path,sys.argv[1:3]);rows=[]
for route in ('7-10','7-21'):
 files=['start.json','ticks.jsonl','final.json','oracle.json']+(['boss-state.jsonl'] if route=='7-21' else []);hashes={}
 for name in files:
  raw=(base/route/'stock'/name).read_bytes();assert all((root/route/mode/name).read_bytes()==raw for root in (base,candidate) for mode in ('stock','clarity'));hashes[name]=hashlib.sha256(raw).hexdigest()
 m=json.loads((candidate/route/'stock/route.json').read_text());assert m['completed'] and not m['failure'];oracle=json.loads((candidate/route/'stock/oracle.json').read_text());names={'caster','briar_hart','weeping_stag'};ids={};first={};deaths={};actions={};events=collections.defaultdict(collections.Counter);fan=collections.Counter()
 for line in (candidate/route/'stock/ticks.jsonl').open():
  row=json.loads(line);tick=row[1][1]
  for a in row[1][3]:
   if a[1] in names:ids[a[0][1]]=a[1];first.setdefault(a[0][1],{'profile':a[1],'tick':tick})
  for e in row[2]:
   a=e[5][1]
   if a in ids:
    events[ids[a]][e[4]]+=1
    if e[4]=='actor_died':deaths[a]={'profile':ids[a],'tick':tick}
    if e[4]=='action_started':actions.setdefault(a,{'profile':ids[a],'tick':tick,'ability':e[15],'timing':e[19:22]})
    if e[4]=='projectile_released' and e[15]=='v101_weeping_stag_volley':fan[tick]+=1
 rows.append(dict(route=route,base='51b0c5a590e4f8f003464e0db10768e561a4e17b',candidate='8ea31fc10cd91809ac2ebab9da09df3ef72b8e8b',ticks=m['tick'],receipts=m['reward_count'],hashes=hashes,oracle=oracle,spawn=first,deaths=deaths,first_actions=actions,event_types={k:dict(v) for k,v in events.items()},real_stag_fan_release_counts=dict(fan),fixed_arms=4))
print(json.dumps(rows,indent=2,sort_keys=True))
