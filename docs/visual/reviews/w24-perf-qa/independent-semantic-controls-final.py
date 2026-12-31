"""Independent diagnostic-only RED/GREEN checks; never runs Godot or benchmarks."""
import argparse,csv,json,sys,tempfile
from pathlib import Path

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument("module_dir",type=Path);args=p.parse_args()
 sys.path.insert(0,str(args.module_dir))
 import validate as v,test_validate as f
 def sign(path):
  rpath=path.parent/'run.json';r=json.loads(rpath.read_text());r['files'][path.name]=v.sha256(path);f.write_json(rpath,r)
 def change_csv(path,fn):
  with path.open(newline='') as fd:r=csv.DictReader(fd);cols=r.fieldnames;rows=list(r)
  fn(rows)
  with path.open('w',newline='') as fd:w=csv.DictWriter(fd,fieldnames=cols);w.writeheader();w.writerows(rows)
  sign(path)
 def change_jsonl(path,fn):
  rows=[json.loads(x) for x in path.read_text().splitlines()]
  fn(rows);path.write_text(''.join(json.dumps(r)+'\n' for r in rows));sign(path)
 def sample(root,field,value,row=1):
  change_csv(root/'diagnostic-1/r01_1/frames.csv',lambda rows:rows[row].update({field:value}))
 def rewave(root):
  for arm in v.ORDER:
   base=root/'diagnostic-1'/arm
   change_csv(base/'frames.csv',lambda rows:[row.update(wave=30) for row in rows])
   change_jsonl(base/'profiles.jsonl',lambda rows:[row.update(wave=30) for row in rows])
 def wrong_live(root):
  for mode in ('stock','r01'):
   def mutate(rows):
    row=rows[30];row[1][3]=[a for a in row[1][3] if a[1]!='charger']
    row[5]=sum(a[7]==1 for a in row[1][3]);row[6]=sum(a[7]==1 and a[1]=='grunt' for a in row[1][3])
   change_jsonl(root/'diagnostic-1'/('fixed_'+mode)/'ticks.jsonl',mutate)
 def wrong_live_count(root):
  from copy import deepcopy
  for mode in ('stock','r01'):
   def mutate(rows):
    row=rows[30];actor=deepcopy(next(a for a in row[1][3] if a[1]=='charger'));actor[0]=[1,9999];row[1][3].append(actor)
    row[5]=sum(a[7]==1 for a in row[1][3]);row[6]=sum(a[7]==1 and a[1]=='grunt' for a in row[1][3])
   change_jsonl(root/'diagnostic-1'/('fixed_'+mode)/'ticks.jsonl',mutate)
 def fixed_boss(root,plan,truncate):
  case=plan['cases'][0]
  for ordinal,mode in enumerate(('stock','r01')):
   leg=root/case['id']/('fixed_'+mode)
   meta=json.loads((leg/'route.json').read_text());meta['start_wave']=21;f.write_json(leg/'route.json',meta)
   rows=[json.loads(x) for x in (leg/'ticks.jsonl').read_text().splitlines()]
   for r in rows:r[3]=21
   (leg/'ticks.jsonl').write_text(''.join(json.dumps(r)+'\n' for r in rows))
   (leg/'boss-state.jsonl').write_text('[1,[],[],false,1,0,[]]\n' if truncate else '')
   f.write_receipt(leg,plan,case,v.flags(case,mode,'fixed'),ordinal,(*v.FIXED_FILES,'boss-state.jsonl'))
  return v.fixed_pair(root/case['id'],plan,case)[0]
 tests=[('zero steps while tick advances',lambda root:sample(root,'steps',0)),
        ('steps beyond accumulator cap',lambda root:sample(root,'steps',999,0)),
        ('wall interval exceeds whole run',lambda root:sample(root,'wall_us',999999999999)),
        ('pipeline sum exceeds whole arm receipt',lambda root:sample(root,'pipeline_us',999999999999)),
        ('pipeline exceeds second measured frame but within arm receipt',lambda root:sample(root,'pipeline_us',10001)),
        ('all four arms wrong authoritative wave',rewave),
        ('same-tick fixed live roster mismatch',wrong_live),
        ('same live IDs but incorrect authoritative per-ID count',wrong_live_count)]
 out=[]
 for label,mutate in tests:
  with tempfile.TemporaryDirectory(prefix='w24-semantic-negative-') as d:
   root=Path(d);plan=f.synthetic_plan();f.synthetic_packet(root,plan);mutate(root)
   try:
    result=v.compare_packet(plan,root,allow_synthetic=True)
    actual='UNDETECTED';detail=result['cases']['diagnostic-1']['exact']['status']
   except v.Invalid as e:actual='REJECTED';detail=str(e)
   out.append(dict(name=label,actual=actual,detail=detail))
 for truncate in (False,True):
  with tempfile.TemporaryDirectory(prefix='w24-boss-negative-') as d:
   root=Path(d);plan=f.synthetic_plan();plan['cases'][0].update(area='area_02',wave=21);f.synthetic_packet(root,plan)
   try:actual='UNDETECTED';detail=fixed_boss(root,plan,truncate)['status']
   except v.Invalid as e:actual='REJECTED';detail=str(e)
   out.append(dict(name='identically truncated boss state' if truncate else 'identically empty boss state',actual=actual,detail=detail))
 print(json.dumps(out,indent=2,sort_keys=True))
 return 0 if all(x['actual']=='REJECTED' for x in out) else 1

if __name__=='__main__':
 raise SystemExit(main())
