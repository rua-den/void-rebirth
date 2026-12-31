"""Independently verify existing exact native stage artifact raw PNG and crop identity."""
import argparse,json,pathlib,sys,tempfile,zipfile
p=argparse.ArgumentParser(description=__doc__);p.add_argument('repo',type=pathlib.Path);p.add_argument('archive',type=pathlib.Path);a=p.parse_args();sys.path.insert(0,str(a.repo/'tools/visual/w24_consolidated_perf'));import validate as v
with tempfile.TemporaryDirectory(prefix='w24-canopy-native-recheck-') as td:
 root=pathlib.Path(td)
 with zipfile.ZipFile(a.archive) as z:
  profile=json.loads(z.read('stock/motion.jsonl').splitlines()[0])[2];assert profile in ('caster','briar_hart','weeping_stag');folder=root/profile;folder.mkdir()
  for name in z.namelist():
   if name.endswith('/'):continue
   f=folder/name;assert f.resolve().is_relative_to(folder.resolve());f.parent.mkdir(parents=True,exist_ok=True);f.write_bytes(z.read(name))
 sha,tree=(folder/'source.txt').read_text().split();assert (sha,tree)==('8ea31fc10cd91809ac2ebab9da09df3ef72b8e8b','348412d6a60ccb283a485b3cf29fc9e497639139');entry={'reviewed':True,'workflow_run_id':52934185375,'directory':profile,'atlas_files':{f:v.sha256(a.repo/f) for f in v.atlas_paths(profile)},'files':{str(f.relative_to(folder)):v.sha256(f) for f in folder.rglob('*') if f.is_file()}};v.check_native_evidence(a.repo,{'source_commit':sha,'source_tree':tree,'atlas_evidence':{profile:entry}},root);print(json.dumps({'profile':profile,'source_commit':sha,'source_tree':tree,'archive_sha256':v.sha256(a.archive),'native_pngs':sum(f.suffix=='.png' for f in folder.rglob('*')),'metrics':json.loads((folder/'metrics.json').read_text()),'status':'PASS'},indent=2))
