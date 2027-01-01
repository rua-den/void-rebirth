"""DRAFT NOT_RUN. Fail closed until exact reviewed runtime tree and allowlist pinned."""
import hashlib,json,os,subprocess,sys
from pathlib import Path
base,proof,receipt=map(Path,sys.argv[1:])
directory=proof/'tools/visual/r01_review'
pin=json.loads((directory/'native-source-pin.json').read_text())
assert all(pin[k] for k in ('reviewed_candidate_commit','reviewed_candidate_tree','approved_production_changed_paths')), 'PENDING REVIEWED RUNTIME TREE: refuse native'
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
assert sha(directory/'native-phase-contract.json')==pin['phase_contract_sha256']
contract=json.loads((directory/'native-phase-contract.json').read_text())
assert contract['source_stage_receipt_sha256']==pin['staged_source_receipt_sha256']
def git(repo,*args):return subprocess.check_output(['git','-C',str(repo),*args])
def rev(repo,ref):return git(repo,'rev-parse',ref).decode().strip()
def tree(repo,ref):
 raw=git(repo,'ls-tree','-r','-z',ref)
 return {e.split(b'\t',1)[1].decode():e for e in raw.split(b'\0') if e}
assert rev(base,'HEAD')==pin['baseline_commit']==contract['base_sha']
assert rev(base,'HEAD^{tree}')==pin['baseline_tree']==contract['baseline_tree']
assert rev(proof,'HEAD')==os.environ['PROOF_SHA']
commit=pin['reviewed_candidate_commit']
assert rev(proof,commit)==commit and rev(proof,commit+'^{tree}')==pin['reviewed_candidate_tree']
original=tree(base,'HEAD');reviewed=tree(proof,commit);current=tree(proof,'HEAD')
# All exact reviewed production bytes, not just the art path hash.
overlay={'tools/visual/r01_review/'+n for n in ['check_all8_native.gd','native-phase-contract.json','native-source-pin.json','verify_all8_sources.py','package_all8_actor.py','validate_all8_native.py','run_all8_native.sh','test-gate-suites.json']}|{'.github/workflows/r01-all8-native-proof.yml'}
optional={'tools/visual/r01_review/check_all8_native.gd.uid'}
assert overlay<=current.keys() and not (overlay|optional)&reviewed.keys()
assert {p:v for p,v in current.items() if p not in overlay|optional}==reviewed, 'proof overlay differs from reviewed production tree'
changed={p for p in original.keys()|reviewed.keys() if original.get(p)!=reviewed.get(p)}
assert changed==set(pin['approved_production_changed_paths']), (sorted(changed),pin['approved_production_changed_paths'])
assert not any(p.startswith(('game/domain/','game/content/','game/presentation/enemies/','game/presentation/arena/')) or p=='project.godot' for p in changed)
for id,b in contract['arms']['baseline'].items():
 path=Path('assets/review/r01/motion')/id/'atlas.png'
 assert sha(base/path)==b['original_sha256']==sha(proof/path)
 c=contract['arms']['candidate'][id]
 assert sha(proof/path.with_name('motion_extra.png'))==c['supplemental_sha256']
result={'base':rev(base,'HEAD'),'reviewed_candidate_commit':commit,'reviewed_candidate_tree':rev(proof,commit+'^{tree}'),'proof_commit':rev(proof,'HEAD'),'approved_changed_paths':sorted(changed),'overlay':{p:sha(proof/p) for p in sorted((overlay|optional)&current.keys())},'phase_contract_sha256':pin['phase_contract_sha256'],'staged_receipt_sha256':pin['staged_source_receipt_sha256'],'production_tree_verified':True}
receipt.parent.mkdir(parents=True,exist_ok=True)
receipt.write_text(json.dumps(result,indent=2)+'\n')
print('R01_ALL8_SOURCE_PIN PASS',result['proof_commit'])
