"""Build a new, separate Studio distribution from an OC-approved offline evidence packet."""
import argparse
import base64
import hashlib
import io
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import sys
import tempfile

from PIL import Image, features, __version__ as PILLOW_VERSION

import build

GITHUB = 'https://github.com/rua-den/void-rebirth/'
VERIFIER = '64e5811fec0e3d69476bd1df8f8f718ef4a9b6746a9b46555c3b905a96800856'
FAILED = {'063911cb7ebd631fa509cf0742eadad7abfdd069',
          '57f913e94603f5ccecfb919ab4064849bb5f8a8c','18422224023'}
PROOF_FILES = {'.github/workflows/w215-ui-evidence.yml', 'tools/visual/test_w215_framebuffer.gd'}
FIXED_BASELINES = {'2027.01.02-v1':'17da1ad86a9838b9eee205bf82d21b12581238afcfb05dadde83ebb2c6d675f6',
                   '2027.01.02-v1.1':'75ea40c790b4c74c0e7fb68c884597b076d734aab0c0123af71fb4edeb89275f'}
STAGES = {
    '01-pack':('20','Pack'), '02-pack-pinned':('21','Pinned inspector'),
    '03-stash-pinned':('22','Stash pinned'), '04-stash':('22','Stash'),
    '05-skills':('24','Skills reference only; not Rank II/III acceptance'),
    '06-skill-loadout':('25','Skill Loadout reference only; not Rank II/III acceptance'),
    '06a-full-pack':('20','Full Pack'), '06b-full-pack-long-pinned':('21','Changes: pinned details'),
    '06c-full-pack-long-rolls':('21','Rolls: pinned details'), '07-weapon-tradeoff':('21','Changes: tradeoff with loss'),
    '08-weapon-family':('21','Changes: weapon family'), '09-rolls-long':('21','Rolls: long list'),
    '10-locked-worn':('20','Pack: locked/worn indicators, not lock transaction'),
    '11-stash-full':('22','Full Stash'), '12-merchant-offer':('17','Merchant: offer'),
    '13-merchant-refusal-refresh':('17','Merchant: refusal / refresh')}
MAT = [(dim,lang) for dim in ('1920x1080','1280x720') for lang in ('vi','en')]
REPO_SOURCES = {'game/presentation/screens/inventory/pack_popup.gd',
                'game/presentation/screens/bounty/bounty_screen.gd',
                'game/presentation/ui/shared/vietnamese.gd'}

def require(ok, msg):
    if not ok: raise ValueError(msg)

def sha(raw):
    return hashlib.sha256(raw).hexdigest()

def field(obj, key, pattern):
    v = obj.get(key)
    require(isinstance(v,str) and re.fullmatch(pattern,v), 'Invalid '+key)
    return v

def relative(name):
    require(isinstance(name,str) and re.fullmatch(r'[A-Za-z0-9_./-]+',name)
            and not name.startswith('/') and all(p not in ('.','..','') for p in name.split('/')),
            'Invalid relative path')
    return PurePosixPath(name)

def checked_file(folder, name):
    p=folder / relative(name)
    require(p.resolve().is_relative_to(folder.resolve()) and not p.is_symlink() and p.is_file(),
            'Missing/unsafe file '+name)
    return p

def file_receipt(folder, obj):
    path=checked_file(folder,obj['file'])
    require(path.stat().st_size>0 and sha(path.read_bytes())==field(obj,'sha256',r'[0-9a-f]{64}'),'Bad receipt: '+str(path))
    return path

def approval(path, expected, production):
    raw=path.read_bytes()
    require(sha(raw)==expected,'OC acceptance SHA-256 must match the independently supplied pin')
    a=json.loads(raw)
    require(a['schema']=='void-studio/oc-release-v1' and a['decision']=='ACCEPT','No OC acceptance')
    require(a.get('kind') in ('w12','art'),'Unknown release lane')
    require(field(a,'production',r'[0-9a-f]{40}')==production,'Published production SHA mismatch')
    identities=[field(a,k,r'[0-9a-f]{40}') for k in ('reviewed','proof')]
    identities+=[field(a,k,r'[1-9][0-9]*') for k in ('run_id','artifact_id')]
    require(not FAILED.intersection(identities+[production]),'Known HOLD source/proof/artifact')
    return a

def git(repo,*args):
    return subprocess.check_output(['git','-C',str(repo),*args])

def witness(folder):
    """Directory digest binds every path and every file byte; never a ZIP timestamp."""
    paths=sorted(folder.rglob('*'),key=lambda p:p.relative_to(folder).as_posix())
    require(not any(p.is_symlink() for p in paths),'Symlink in artifact')
    records=[[str(relative(p.relative_to(folder).as_posix())),sha(p.read_bytes())] for p in paths if p.is_file()]
    require(records,'Empty artifact')
    return sha(json.dumps(records,separators=(',',':')).encode())

def resize_source(raw, checksum, dims=None):
    require(sha(raw)==checksum,'PNG digest mismatch')
    with Image.open(io.BytesIO(raw)) as im:
        require(im.format=='PNG' and max(im.size)<=8192 and (not dims or im.size==dims),'Unexpected PNG dimensions/type')
        im=im.convert('RGB')
        require(any(a!=b for a,b in im.getextrema()),'Blank native image')
        im.thumbnail((768,432),Image.Resampling.LANCZOS)
    return im

def thumbnail(raw, checksum, dims=None):
    im=resize_source(raw,checksum,dims)
    b=io.BytesIO(); im.save(b,format='PNG',optimize=False,compress_level=6)
    return build.uri('image/png',b.getvalue())

def native_encoding():
    return dict(format='WebP',source_format='PNG',max_dimensions=[768,432],resize='LANCZOS',
                colorspace='RGB',lossless=False,quality=58,method=4,
                pillow_version=PILLOW_VERSION,libwebp_version=features.version('webp'))

def native_thumbnail(raw, checksum, dims=None):
    # A scaled lossy distribution preview, NOT raw evidence. The exact PNG
    # checksum/source path/dimensions/proof remain separately recorded.
    im=resize_source(raw,checksum,dims)
    codec=native_encoding()
    b=io.BytesIO(); im.save(b,format='WEBP',lossless=codec['lossless'],quality=codec['quality'],method=codec['method'])
    return build.uri('image/webp',b.getvalue()),list(im.size)

def evidence_sources(a, repo, root):
    # Production and verifier candidate must differ at most by Studio docs.
    # New gameplay interleavings are NOT transferable by chronology or a matching Pack file.
    for key in ('reviewed','production'):
        require(git(repo,'rev-parse','--verify',a[key]+'^{commit}').decode().strip()==a[key],'Unknown '+key)
    diffs=git(repo,'diff','--name-only','-z',a['reviewed'],a['production']).decode().split('\0')
    require(all(p.startswith('docs/studio/') for p in diffs if p),'Production differs from checked game tree')
    require(checked_file(root,'candidate.txt').read_text().strip()==a['proof'],'Wrong proof commit')
    def ls_tree(commit):
        return b''.join(line for line in git(repo,'ls-tree','-r',commit).splitlines(keepends=True)
                        if line.rstrip(b'\n').split(b'\t',1)[1].decode() not in PROOF_FILES)
    tree=checked_file(root,'production-tree.ls-tree').read_bytes()
    require(tree==ls_tree(a['reviewed']),'Artifact tree not reviewed candidate')
    lines=checked_file(root,'source-equality.txt').read_text().splitlines()
    require(lines[:2]==['reviewed='+a['reviewed'],'nonproof_tree_sha256='+sha(tree)],'Invalid source-equality header')
    sources={}
    for line in lines[2:]:
        digest,path=line.split('  ',1);relative(path)
        require(path not in sources and re.fullmatch('[0-9a-f]{64}',digest),'Duplicate/invalid source hash')
        if path not in PROOF_FILES:
            require(sha(git(repo,'show',a['production']+':'+path))==digest,'Production source mismatch: '+path)
        sources[path]=digest
    require(REPO_SOURCES|PROOF_FILES <= set(sources),'Missing required source files')
    return sources

def read_native(a,repo,root,verifier,index):
    require(witness(root)==a['artifact_tree_sha256'],'Artifact bytes differ from reviewed native package')
    src=evidence_sources(a,repo,root)
    require(sha(verifier.read_bytes())==VERIFIER,'Unreviewed native verifier script')
    # Run only the trusted, hash-pinned verifier, not a command from the manifest.
    proc=subprocess.run([sys.executable,'-I',str(verifier),str(root),a['proof']],capture_output=True,check=True)
    require(proc.stdout.startswith(b'64/64 native frame receipts, ') and not proc.stderr,'Incomplete native verification')
    require(sha(proc.stdout)==a['gates']['native']['sha256'],'Native verifier output differs from admitted receipt')
    refs=[]
    for dim,lang in MAT:
        folder=root/(dim+'-'+lang)
        for stage,(route,scope) in STAGES.items():
            p=checked_file(folder,stage+'.png'); raw=p.read_bytes(); digest=sha(raw)
            path=p.relative_to(root).as_posix()
            t,preview_dims=native_thumbnail(raw,digest,tuple(map(int,dim.split('x'))))
            refs.append(dict(id=index+len(refs),key='w12-'+lang+'-'+dim+'-'+stage,stage=stage,
                label=scope,scope=scope,route=route,source=lang.upper()+' • Native W1.2/W2 • '+dim,
                locale=lang.upper(),resolution=dim,version=a['proof'],sha256=digest,
                thumbnail_sha256=sha(base64.b64decode(t.split(',',1)[1])),thumbnail_size=preview_dims,path=path,thumb=t,
                url=GITHUB+'actions/runs/'+a['run_id']+'/artifacts/'+a['artifact_id'],
                production=a['production'],reviewed=a['reviewed'],artifact_id=a['artifact_id']))
    return refs,dict(verified_native=sha(proc.stdout),verifier_sha256=VERIFIER,
                     source_hashes=src,artifact_tree_sha256=a['artifact_tree_sha256'],preview_encoding=native_encoding())

def map_w12(data,refs):
    m=data['manifest']; data['refs'].extend(refs)
    for row in data['rows']:
        matches=[r['id'] for r in refs if r['route']==row['i']]
        if not matches: continue
        old=row['primary_reference_id']
        # Preserve the original route primary and always expose it. Distinct
        # current native primary is explicit; never relabel historical frames.
        row['native_primary_id']=matches[0]
        if old is None:row['primary_reference_id']=row['ref']=matches[0]
        row['reference_ids']=list(dict.fromkeys([row['primary_reference_id']]+matches+row['reference_ids']))
        row['previous_primary_id']=old
        row['evidence_note']=('Ảnh native đã duyệt theo stage ghi trên từng ảnh. '+
            ('Skills/Loadout chỉ là tham chiếu điều hướng, không chứng nhận Rank II/III. ' if row['i'] in ('24','25') else '')+
            'Cây Control cũ vẫn giữ nguyên nguồn và trạng thái, ảnh không cập nhật geometry.')
        m['evidence_route_mapping'][row['i']]={k:row[k] for k in
            ('primary_reference_id','reference_ids','context_reference_ids','evidence_note','context_evidence_note','previous_primary_id','native_primary_id')}
    m['captures'].extend({k:v for k,v in r.items() if k!='thumb'} for r in refs)
    m['evidence_count']=len(data['refs'])

def art_inventory(rows,profiles):
    ids=[x['id'] for x in rows]; expected={p['id']:p for p in profiles}
    require(len(ids)==len(expected)==33 and set(ids)==set(expected),'Need exact 33 unique source profiles')
    for row in rows:
        rid=row['id']; forms=['R0 stock','R0 painted']+(['R01 alternate'] if expected[rid].get('motion') else [])
        require(row['forms']==forms,'Wrong profile form classification: '+rid)
        require(row['runtime'] in ('pending','accepted'),'Invalid art state')
        if row['runtime']=='accepted':
            require(all(row.get(k) for k in ('source_files','frame','tested_form','observed_action')) and
                    row['tested_form'] in forms,'Incomplete runtime acceptance: '+rid)
        else:
            require(set(row)=={'id','forms','runtime'},'Pending art cannot claim measurements')
    return {x['id']:x for x in rows}

def apply_art(data, a, packet, repo, root):
    raw=file_receipt(packet,a['catalog']).read_bytes()
    cat=json.loads(raw)
    require(cat['schema']=='void-studio/art-runtime-v1' and cat['production']==a['production']
            and cat['proof']==a['proof'],'Wrong art manifest/source')
    require(witness(root)==a['artifact_tree_sha256'],'Unverified art archive')
    inventory=art_inventory(cat['profiles'],data['art']['profiles'])
    summaries=[]
    for p in data['art']['profiles']:
        rec=inventory[p['id']]
        verified=dict(rec)
        if rec['runtime']=='accepted':
            frame=file_receipt(root,rec['frame']).read_bytes()
            for src in rec['source_files']:
                path=str(relative(src['file']));require(sha(git(repo,'show',a['production']+':'+path))==src['sha256'],'Art source hash mismatch')
            verified['thumb']=thumbnail(frame,rec['frame']['sha256'])
        p['runtime_observation']=verified
        summaries.append(dict(rec))
    require(any(r['runtime']=='accepted' for r in summaries),'No accepted art observation')
    data['art']['note']+=' Source stills and clip scrubber remain archived; accepted pictures below describe only the specified form/action.'
    data['manifest']['art_runtime_catalog']=dict(production=a['production'],proof=a['proof'],profiles=summaries,
                                                 catalog_sha256=sha(raw))
    return dict(catalog_sha256=sha(raw),artifact_tree_sha256=a['artifact_tree_sha256'])

def gates(a, packet, repo=None):
    receipts={}
    if a['kind']=='w12':
        full=a['gates']['full']
        tested=field(full,'tested_sha',r'[0-9a-f]{40}')
        if tested not in (a['reviewed'],a['proof'],a['production']):
            # CI may exercise the synthetic merge of the proof PR. Accept only
            # an explicitly reviewed exact-tree identity, never assume equality.
            merge=full.get('synthetic_merge',{})
            require(repo is not None and merge.get('sha')==tested and merge.get('proof')==a['proof']
                    and merge.get('reviewed')==a['reviewed'],'Unpinned Full merge source')
            expected=field(merge,'tree',r'[0-9a-f]{40}')
            file_receipt(packet,merge['review_receipt'])
            patch=file_receipt(packet,merge['proof_patch'])
            with tempfile.TemporaryDirectory() as tmp:
                env={**os.environ,'GIT_INDEX_FILE':str(Path(tmp)/'index')}
                def git_check(*args):
                    return subprocess.check_output(['git','-C',str(repo),*args],env=env)
                git_check('read-tree',a['reviewed'])
                git_check('apply','--cached',str(patch.resolve()))
                delta=git_check('diff','--cached','--name-only','-z',a['reviewed']).decode().strip('\0').split('\0')
                require(set(delta)==PROOF_FILES,'Full proof-only patch touches nonproof files')
                require(git_check('write-tree').decode().strip()==expected,'Full proof tree reconstruction mismatch')
            for commit in (tested,a['proof']):
                q=subprocess.run(['git','-C',str(repo),'cat-file','-e',commit+'^{commit}'],capture_output=True)
                if q.returncode==0:
                    require(git(repo,'rev-parse',commit+'^{tree}').decode().strip()==expected,'Local CI tree mismatch')
        require(a['gates']['full'].get('suite')=='Full' and a['gates']['full'].get('failed')==0
                and a['gates']['full'].get('errors')==0 and a['gates']['full'].get('executed',0)>0,
                'Missing clean Full suite (targeted/bootstrap is not Full)')
    for gate in ('native','full','visual'):
        info=a['gates'][gate]
        require(info['verdict']=='PASS' and info['reviewed']==a['reviewed'] and info['proof']==a['proof'],
                'Missing or stale '+gate+' acceptance')
        if gate=='visual' and a['kind']=='w12':require(info.get('inspected_native_frames')==64,'Need visual review of all 64')
        receipts[gate]=sha(file_receipt(packet,info).read_bytes())
    return receipts

def release(o):
    a=approval(o.acceptance,o.oc_sha256,o.production_sha)
    packet=o.acceptance.parent; repo=o.repo
    require(git(repo,'rev-parse','--verify',a['production']+'^{commit}').decode().strip()==a['production'],'Missing published source commit')
    # OC supplies an independently checked published-main receipt and exact SHA; no remote lookups.
    require(a['published']['ref']=='refs/heads/main' and a['published']['sha']==a['production'],'Not published main')
    pub=file_receipt(packet,a['published']).read_text().splitlines()
    require(pub==[a['production']+'\trefs/heads/main'], 'Published receipt is not an exact git ls-remote main row')
    checks=gates(a,packet,repo)
    base=o.base; m0=(base/'manifest.json').read_bytes()
    require(sha(m0)==a['parent_manifest_sha256'] and sha((base/'index.html').read_bytes())==a['parent_html_sha256'],'Unpinned parent Studio')
    data=build.embedded(base/'index.html');m=data['manifest']; require(m==json.loads(m0),'Embedded parent manifest mismatch')
    version=field(a,'version',r'[0-9]{4}\.[0-9]{2}\.[0-9]{2}-v1\.[1-9][0-9]*')
    require(int(version.split('-v1.')[1])==int(m['version'].split('-v1.')[1])+1,'Revision must increase by one')
    records={}
    for h in m['history']:
        v=field(h,'version',r'[0-9]{4}\.[0-9]{2}\.[0-9]{2}-v1(?:\.[1-9][0-9]*)?')
        require(v not in records,'Duplicate history')
        if 'parent_manifest_sha256' in h:
            require(records and sha(next(reversed(records.values())))==h['parent_manifest_sha256'],'Broken history chain')
        records[v]=checked_file(base/'baselines',v+'.json').read_bytes()
    require(all(sha(records[k])==v for k,v in FIXED_BASELINES.items()) and records[m['version']]==m0,'Immutable baseline corrupted')
    require(set(base.joinpath('baselines').glob('*.json'))=={base/'baselines'/(k+'.json') for k in records},'Unindexed historical baseline')
    require(version not in records and not o.dest.exists() and o.dest.parent.is_dir() and not o.dest.resolve().is_relative_to(base.resolve()),'Fresh staging output outside baseline required')
    if a['kind']=='w12':
        require('native_release' not in m and o.verifier is not None,'W12 already consumed or verifier missing')
        refs,summary=read_native(a,repo,o.artifact,o.verifier,len(data['refs']))
        map_w12(data,refs)
        summary.update(production=a['production'],proof=a['proof'],run_id=a['run_id'],artifact_id=a['artifact_id'],
                       full_tested_sha=a['gates']['full']['tested_sha'],full_executed=a['gates']['full']['executed'],
                       visual_frames=a['gates']['visual']['inspected_native_frames'],
                       accepted_gates=checks,supporting_receipts=[
                           dict(file=r['file'],sha256=sha(file_receipt(packet,r).read_bytes()))
                           for r in a.get('supporting_receipts',[])])
        if 'synthetic_merge' in a['gates']['full']:
            summary['full_proof_tree']=a['gates']['full']['synthetic_merge']['tree']
        m['native_release']=summary
    else:
        require('art_runtime_catalog' not in m,'Art intake already applied')
        summary=apply_art(data,a,packet,repo,o.artifact)
    m['version']=version;m['accepted_main']=a['production']
    m['distribution_revision']=('Evidence-only refresh; previous source geometry and draft compatibility preserved. '
                                'No screenshot or partial form/action observation substitutes for semantic layout or complete gameplay QA.')
    m['history'].append(dict(version=version,accepted_main=a['production'],proof_build=a['proof'],
        geometry_baseline=m['geometry_source'],status=('Verified native W1.2/W2 photography only; Skills reference; geometry unchanged.' if a['kind']=='w12' else 'Accepted art catalog by form and action only; source clips archived.'),
        receipt_sha256=checks,acceptance_sha256=o.oc_sha256,parent_manifest_sha256=sha(m0),
        artifact_id=a['artifact_id'],run_id=a['run_id'],reviewed=a['reviewed']))
    with tempfile.TemporaryDirectory(dir=o.dest.parent) as tmp:
        stage=Path(tmp)/'release';stage.mkdir();(stage/'baselines').mkdir()
        for v,raw in records.items():(stage/'baselines'/(v+'.json')).write_bytes(raw)
        build.output(data,stage/'index.html',stage/'manifest.json',prepared=True)
        shutil.copyfile(stage/'manifest.json',stage/'baselines'/(version+'.json'))
        require(build.embedded(stage/'index.html')['manifest']==m,'Build altered refresh')
        require(not o.dest.exists(),'Output appeared during build')
        os.rename(stage,o.dest)

if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--fingerprint-artifact',type=Path,help='Only hash raw directory bytes; never certifies it')
    for name in ['acceptance','repo','base','artifact','verifier','dest']: cli.add_argument('--'+name,type=Path)
    cli.add_argument('--production-sha');cli.add_argument('--oc-sha256')
    args=cli.parse_args()
    if args.fingerprint_artifact:
        print(witness(args.fingerprint_artifact))
    else:
        if not all((args.acceptance,args.repo,args.base,args.artifact,args.dest,args.production_sha,args.oc_sha256)):
            cli.error('Need acceptance, external OC pin, production SHA, repo, base, artifact and new dest')
        release(args)
