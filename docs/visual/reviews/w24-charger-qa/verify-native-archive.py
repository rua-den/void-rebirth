"""Verify a genuine previously captured candidate native artifact archive. No Godot launch or timing."""
import argparse,hashlib,json,pathlib,sys,tempfile,zipfile
p=argparse.ArgumentParser(description=__doc__);p.add_argument('repo',type=pathlib.Path);p.add_argument('archive',type=pathlib.Path);args=p.parse_args();sys.path.insert(0,str(args.repo/'tools/visual/w24_consolidated_perf'));import validate as v
with tempfile.TemporaryDirectory(prefix='w24-charger-native-proof-') as td:
 root=pathlib.Path(td);folder=root/'charger';folder.mkdir()
 with zipfile.ZipFile(args.archive) as z:
  for name in z.namelist():
   if name.endswith('/'):continue
   path=folder/name;assert path.resolve().is_relative_to(folder.resolve());path.parent.mkdir(parents=True,exist_ok=True);path.write_bytes(z.read(name))
 sha,tree=(folder/'source.txt').read_text().split();assert (sha,tree)==('18f674130e7b843fe7030c55d6cb7bd643e7150a','5b62ff4a322451ec289924fa32f76afc1d23d559')
 entry={'reviewed':True,'workflow_run_id':52931220105,'directory':'charger','atlas_files':{f:v.sha256(args.repo/f) for f in v.atlas_paths('charger')},'files':{str(f.relative_to(folder)):v.sha256(f) for f in folder.rglob('*') if f.is_file()}}
 v.check_native_evidence(args.repo,{'source_commit':sha,'source_tree':tree,'atlas_evidence':{'charger':entry}},root)
 print(json.dumps({'source_commit':sha,'source_tree':tree,'archive_sha256':v.sha256(args.archive),'native_pngs':sum(f.suffix=='.png' for f in folder.rglob('*')),'metrics':json.loads((folder/'metrics.json').read_text()),'status':'native exact PNG/crop/stock-R01 motion proof PASS'},indent=2))
