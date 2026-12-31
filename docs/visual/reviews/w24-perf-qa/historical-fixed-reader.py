"""Read-only parser compatibility for genuine historical fixed route files.
Synthetic envelope only; never launches Godot and never certifies a timing run.
"""
import argparse,json,shutil,sys,tempfile,subprocess
from pathlib import Path

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('module_dir',type=Path);p.add_argument('historical_root',type=Path);args=p.parse_args()
 sys.path.insert(0,str(args.module_dir));import validate as v,test_validate as f
 results=[]
 for version in ('baseline','candidate'):
  for folder in sorted((args.historical_root/version).iterdir()):
   if not folder.is_dir() or not (folder/'stock/oracle.json').exists():continue
   area,wave=map(int,folder.name.split('-'));plan=f.synthetic_plan(); route=json.loads((folder/'stock/route.json').read_text());oracle=json.loads((folder/'stock/oracle.json').read_text())
   case=dict(id='historical-'+folder.name,area=f'area_{area:02d}',wave=wave,level=80,strength_percent=65 if (area,wave)==(6,21) else 45,seed=11,speed=1,target_tick=route['tick']-1,required_profiles=list(oracle['targets']))
   with tempfile.TemporaryDirectory(prefix='w24-historical-fixed-read-') as tmp:
    directory=Path(tmp);hashes={}
    for ordinal,(mode,source) in enumerate((('stock','stock'),('r01','clarity'))):
     d=directory/('fixed_'+mode);d.mkdir();fields=tuple(v.FIXED_FILES)+(('boss-state.jsonl',) if wave==21 else ())
     for name in fields:shutil.copyfile(folder/source/name,d/name)
     hashes[mode]={name:v.sha256(d/name) for name in fields}
     f.write_receipt(d,plan,case,v.flags(case,mode,'fixed'),ordinal,fields)
    result,_=v.fixed_pair(directory,plan,case)
    if result['ticks']!=route['tick'] or result['reward_count']!=route['reward_count']:raise AssertionError('unexpected route counts')
    results.append(dict(version=version,route=folder.name,kind='actual historical FIXED files; synthetic diagnostic wrapper',status=result['status'],ticks=result['ticks'],reward_count=result['reward_count'],observed_profiles=result['observed_profiles'],hashes=hashes))
 print(json.dumps(results,indent=2,sort_keys=True));return 0 if len(results)==12 else 1
if __name__=='__main__':raise SystemExit(main())
