"""Compare actual non-timed authority route files from independently captured QA baselines."""
import collections,hashlib,json,pathlib,sys
base,candidate=map(pathlib.Path,sys.argv[1:3])
rows=[]
for name in ('6-14','6-21'):
 files=['start.json','ticks.jsonl','final.json']+(['boss-state.jsonl'] if name=='6-21' else [])
 hashes={}
 for file in files:
  content=(base/name/'stock'/file).read_bytes()
  assert all((root/name/mode/file).read_bytes()==content for root in (base,candidate) for mode in ('stock','clarity')),(name,file,'authority mismatch')
  hashes[file]=hashlib.sha256(content).hexdigest()
 result=json.loads((candidate/name/'stock/route.json').read_text());oracle=json.loads((candidate/name/'stock/oracle.json').read_text());assert oracle==json.loads((candidate/name/'clarity/oracle.json').read_text());assert result['completed'] and not result['failure']
 ids=set();first={};actions=[];death={};events=collections.Counter()
 for line in (candidate/name/'stock/ticks.jsonl').open():
  row=json.loads(line);tick=row[1][1]
  for actor in row[1][3]:
   if actor[1]=='charger':ids.add(actor[0][1]);first.setdefault(actor[0][1],tick)
  for event in row[2]:
   if event[5][1] in ids:
    events[event[4]]+=1
    if event[4]=='actor_died':death[event[5][1]]=tick
    if event[4]=='action_started':actions.append({'tick':tick,'actor':event[5][1],'kind':event[15],'event_payload':event})
 rows.append(dict(route=name,baseline='b5fbba2b59abd461237b8ea164515886e5186c32',candidate='daaefbd76a38d151c1f345bee540cb6b8ebc4016',candidate_successor='18f674130e7b843fe7030c55d6cb7bd643e7150a',transfer='Only matrix and FIT.md changed; actual fixed arms were run on initial candidate.',ticks=result['tick'],receipts=result['reward_count'],actual_fixed_arms=4,hashes=hashes,oracle=oracle,charger_spawn=first,charger_death=death,charger_actions=actions,charger_event_counts=dict(events)))
print(json.dumps(rows,sort_keys=True,indent=2))
