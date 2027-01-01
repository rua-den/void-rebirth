"""Offline adapter contracts; invented fixture bytes are NEVER production evidence."""
import argparse, base64, copy, hashlib, io, json, os, pathlib, shutil, subprocess, sys, tempfile, unittest
from PIL import Image
HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / 'source'))
import refresh
import build

class RefreshGate(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.p = pathlib.Path(self.tmp.name)
        # Test the intake contract against immutable v1.1 even after current
        # index.html has advanced. No network; exact historical local Git blob.
        self.base=HERE.parent
        if build.embedded(self.base/'index.html')['manifest']['version']!='2027.01.02-v1.1':
            self.base=self.p/'baseline-v11';self.base.mkdir();(self.base/'baselines').mkdir()
            for path in ('index.html','manifest.json','baselines/2027.01.02-v1.json','baselines/2027.01.02-v1.1.json'):
                (self.base/path).write_bytes(refresh.git(HERE.parent,'show','d4895c81bc30b15bd4e5b28f41565c27e6169955:docs/studio/'+path))
        self.sha = '1'*40
        self.digest = lambda b: hashlib.sha256(b).hexdigest()

    def test_pin_status_and_superseded_proof(self):
        a = dict(schema='void-studio/oc-release-v1', decision='ACCEPT', kind='w12',
                 production=self.sha, reviewed='2'*40, proof='3'*40, artifact_id='100', run_id='101')
        p = self.p / 'approval.json'
        for k,v in [(None,None),('decision','HOLD'),('reviewed','063911cb7ebd631fa509cf0742eadad7abfdd069'),
                    ('artifact_id','18422224023'),('proof','57f913e94603f5ccecfb919ab4064849bb5f8a8c')]:
            b = a.copy()
            if k: b[k]=v
            p.write_text(json.dumps(b))
            if k:
                with self.assertRaises(ValueError): refresh.approval(p,self.digest(p.read_bytes()),self.sha)
            else:
                self.assertEqual(b,refresh.approval(p,self.digest(p.read_bytes()),self.sha))
                with self.assertRaises(ValueError): refresh.approval(p,'0'*64,self.sha)
                with self.assertRaises(ValueError): refresh.approval(p,self.digest(p.read_bytes()),'9'*40)

    def test_source_paths(self):
        for name in ('../other','/etc/passwd','folder/../x','a\\b',''):
            with self.assertRaises(ValueError): refresh.relative(name)

    def test_image_bytes(self):
        im=Image.new('RGB',(8,4),'red');im.putpixel((2,2),(1,2,3))
        b=io.BytesIO(); im.save(b,'PNG'); raw=b.getvalue(); sha=self.digest(raw)
        preview=refresh.thumbnail(raw,sha,(8,4))
        self.assertTrue(preview.startswith('data:image/'))
        self.assertEqual(preview, refresh.thumbnail(raw,sha,(8,4)))
        with self.assertRaises(ValueError):refresh.thumbnail(raw,'0'*64,(8,4))
        with self.assertRaises(ValueError):refresh.thumbnail(raw,sha,(4,8))
        webp,dims=refresh.native_thumbnail(raw,sha,(8,4))
        self.assertTrue(webp.startswith('data:image/webp;base64,'))
        self.assertEqual([8,4],dims)
        self.assertEqual((webp,dims),refresh.native_thumbnail(raw,sha,(8,4)))
        with Image.open(io.BytesIO(base64.b64decode(webp.split(',')[1]))) as encoded:
            self.assertEqual('WEBP',encoded.format)
            self.assertEqual((8,4),encoded.size)
        with self.assertRaises(ValueError):refresh.native_thumbnail(raw,'0'*64,(8,4))
        with self.assertRaises(ValueError):refresh.native_thumbnail(raw,sha,(4,8))

    def test_overlay_preserves_exact_geometry_and_routes(self):
        d=build.embedded(self.base/'index.html')
        before=copy.deepcopy(d['manifest'])
        rid=len(d['refs'])
        refs=[dict(id=rid+i,key='synthetic-'+stage,stage=stage,route=route,scope=scope,label=stage,
             source='Native fixture',resolution='1920x1080',locale='VI',sha256='a'*64,thumb='unrendered-test')
             for i,(stage,(route,scope)) in enumerate(refresh.STAGES.items())]
        art=copy.deepcopy(d['art'])
        refresh.map_w12(d,refs)
        self.assertEqual(d['manifest']['states'],before['states'])
        self.assertEqual(d['manifest']['geometry_en_status'],before['geometry_en_status'])
        self.assertEqual(art,d['art'])
        self.assertEqual(before['captures'],d['manifest']['captures'][:rid])
        rows={r['i']:r for r in d['rows']}
        for rid,row in rows.items():
            old=before['evidence_route_mapping'][rid]['primary_reference_id']
            if rid in {r['route'] for r in refs} and old is not None:
                self.assertEqual(old,row['primary_reference_id'])
                self.assertEqual(old,row['reference_ids'][0])
                self.assertNotEqual(old,row['native_primary_id'])
        for r in refs:
            self.assertIn(r['id'],rows[r['route']]['reference_ids'])
            self.assertFalse(any(r['id'] in x['reference_ids'] for x in rows.values() if x['i']!=r['route']))
        self.assertEqual(rows['23']['reference_ids'],before['evidence_route_mapping']['23']['reference_ids'])
        self.assertEqual(rows['28']['reference_ids'],before['evidence_route_mapping']['28']['reference_ids'])
        self.assertTrue(all('reference' in r['scope'] for r in refs if r['route'] in ('24','25')))

    def test_no_incomplete_or_future_art_claim(self):
        base=[dict(id='enemy'+str(i),motion=None) for i in range(33)]
        rec=[dict(id=x['id'],forms=['R0 stock','R0 painted'],runtime='pending') for x in base]
        self.assertEqual(33,len(refresh.art_inventory(rec,base)))
        for modified in (rec[:-1],rec[:-1]+[rec[0]],rec[:-1]+[{**rec[-1],'runtime':'ACCEPTED'}]):
            with self.assertRaises(ValueError):refresh.art_inventory(modified,base)


    def test_full_art_release_is_byte_reproducible_in_empty_temp_repo(self):
        # Synthetic non-game repository, 1 accepted form/pose, 32 pending.
        # No fake production record is written to the checkout or left after the test.
        d=build.embedded(self.base/'index.html')
        base=self.base; repo=self.p/'repo';repo.mkdir()
        subprocess.run(['git','init','-q',str(repo)],check=True)
        im=Image.new('RGB',(16,8),'navy');im.putpixel((2,4),(0,250,0))
        native=self.p/'images';native.mkdir()
        im.save(native/'test-still.png'); frame=(native/'test-still.png').read_bytes()
        (repo/'source.txt').write_bytes(b'fixture local only')
        subprocess.run(['git','-C',str(repo),'add','source.txt'],check=True)
        subprocess.run(['git','-C',str(repo),'-c','user.name=Fixture','-c','user.email=fixture@invalid','commit','-qm','test-only'],check=True)
        head=refresh.git(repo,'rev-parse','HEAD').decode().strip()
        def rec(n,raw):
            (self.p/n).write_bytes(raw);return dict(file=n,sha256=self.digest(raw))
        entries=[]
        for p in d['art']['profiles']:
            forms=['R0 stock','R0 painted']+(['R01 alternate'] if p['motion'] else [])
            row=dict(id=p['id'],forms=forms,runtime='pending')
            if not entries:
                row.update(runtime='accepted',tested_form=forms[0],observed_action='single fixture pose',
                           source_files=[dict(file='source.txt',sha256=self.digest(b'fixture local only'))],
                           frame=dict(file='test-still.png',sha256=self.digest(frame)))
            entries.append(row)
        cat=rec('catalog.json',json.dumps(dict(schema='void-studio/art-runtime-v1',production=head,
                             proof=head,profiles=entries)).encode())
        published=rec('main.txt',(head+'\trefs/heads/main\n').encode())
        pub=dict(**published,sha=head,ref='refs/heads/main')
        gates={gate:dict(**rec(gate+'.log',('fixture only '+gate).encode()),verdict='PASS',reviewed=head,proof=head)
               for gate in ('full','visual','native')}
        a=dict(schema='void-studio/oc-release-v1',decision='ACCEPT',kind='art',production=head,
               reviewed=head,proof=head,artifact_id='123',run_id='456',published=pub,gates=gates,
               parent_html_sha256=self.digest((base/'index.html').read_bytes()),
               parent_manifest_sha256=self.digest((base/'manifest.json').read_bytes()),
               version='2027.01.02-v1.2',artifact_tree_sha256=refresh.witness(native),catalog=cat)
        raw=json.dumps(a).encode();receipt=rec('test-approval.json',raw)
        args=argparse.Namespace(acceptance=self.p/receipt['file'],production_sha=head,oc_sha256=receipt['sha256'],
                                base=base,repo=repo,artifact=native,verifier=None,dest=self.p/'test-out')
        refresh.release(args)
        recv=build.embedded(args.dest/'index.html')
        self.assertEqual(recv['screens'],d['screens'])
        self.assertEqual(recv['refs'],d['refs'])
        self.assertEqual(1,sum(p['runtime_observation']['runtime']=='accepted' for p in recv['art']['profiles']))
        for f in (base/'baselines').glob('*.json'):
            self.assertEqual(f.read_bytes(),(args.dest/'baselines'/f.name).read_bytes())
        with self.assertRaises(ValueError):refresh.release(args)
        binary=(args.dest/'index.html').read_bytes()
        args.dest=self.p/'test-out-2';refresh.release(args)
        self.assertEqual(binary,(args.dest/'index.html').read_bytes())
        subprocess.run([sys.executable,str(HERE/'verify.py'),'--studio',str(args.dest)],check=True,stdout=subprocess.DEVNULL)
        with self.assertRaises(ValueError):
            (native/'test-still.png').write_bytes(b'changed')
            args.dest=self.p/'rejected-out';refresh.release(args)
        self.assertFalse(args.dest.exists())

    def test_64_image_dataset_and_draft_roundtrip_without_accepting_native(self):
        # Gallery-projection-only test; never calls a native verifier, never claims runtime QA.
        base=self.base; d=build.embedded(base/'index.html'); m=d['manifest']
        oldstates=copy.deepcopy(d['screens']); oldrefs=copy.deepcopy(d['refs'])
        im=Image.new('RGB',(768,432),'#441133');im.putpixel((1,0),(11,22,33))
        b=io.BytesIO();im.save(b,'PNG'); raw=b.getvalue(); h=self.digest(raw); thumb,preview_dims=refresh.native_thumbnail(raw,h,(768,432))
        th=self.digest(base64.b64decode(thumb.split(',')[1])); photos=[]
        for dim,lang in refresh.MAT:
            for stage,(route,scope) in refresh.STAGES.items():
                photos.append(dict(id=len(oldrefs)+len(photos),stage=stage,route=route,scope=scope,thumb=thumb,
                      label='Fixture '+scope,key='w12-'+lang+'-'+dim+'-'+stage,version='3'*40,reviewed='2'*40,
                      production='1'*40,artifact_id='123',source='Fixture '+dim,locale=lang.upper(),resolution=dim,
                      sha256=h,thumbnail_sha256=th,thumbnail_size=preview_dims,path=dim+'-'+lang+'/'+stage+'.png',url='#'))
        refresh.map_w12(d,photos)
        self.assertEqual(oldstates,d['screens']);self.assertEqual(oldrefs,d['refs'][:107])
        self.assertEqual(171,len(d['refs']))
        for route in ('17','20','21','22','24','25'):
            row=next(x for x in d['rows'] if x['i']==route)
            for dim,lang in refresh.MAT:
                self.assertTrue(any(r['route']==route and r['resolution']==dim and r['locale']==lang.upper()
                                    for r in photos if r['id'] in row['reference_ids']))
        version='2027.01.02-v1.2'
        m['version']=version;m['accepted_main']='1'*40;m['native_release']=dict(source_hashes={'fixture-file':'0'*64},preview_encoding=refresh.native_encoding())
        m['history'].append(dict(version=version,accepted_main='1'*40,proof_build='3'*40,geometry_baseline=m['geometry_source'],
                                status='SYNTHETIC TEST ONLY',parent_manifest_sha256=self.digest((base/'manifest.json').read_bytes())))
        stage=self.p/'synthetic';stage.mkdir();shutil.copytree(base/'baselines',stage/'baselines')
        build.output(d,stage/'index.html',stage/'manifest.json',prepared=True)
        shutil.copyfile(stage/'manifest.json',stage/'baselines'/(version+'.json'))
        subprocess.run([sys.executable,str(HERE/'verify.py'),'--studio',str(stage)],check=True,stdout=subprocess.DEVNULL)
        again=self.p/'again.html'
        build.output(build.embedded(stage/'index.html'),again,self.p/'again.json')
        self.assertEqual(again.read_bytes(),(stage/'index.html').read_bytes(),'Normal --reuse path must not downgrade native release')
        if os.environ.get('STUDIO_TEST_DOM'):
            subprocess.run(['node',str(HERE/'dom.test.cjs')],check=True,env={**os.environ,'STUDIO_DIR':str(stage)})

    def test_missing_or_red_gates(self):
        rec=dict(reviewed='2'*40,proof='3'*40,kind='w12',production='1'*40)
        checks={}
        for gate in ('native','full','visual'):
            val=gate.encode();(self.p/gate).write_bytes(val)
            checks[gate]=dict(verdict='PASS',file=gate,sha256=self.digest(val),reviewed=rec['reviewed'],proof=rec['proof'])
        checks['visual']['inspected_native_frames']=64
        checks['full'].update(suite='Full',tested_sha=rec['reviewed'],failed=0,errors=0,executed=1)
        rec['gates']=checks
        self.assertEqual(3,len(refresh.gates(rec,self.p)))
        for gate,key,bad in [('full','verdict','HOLD'),('full','suite','targeted'),('full','executed',0),
                             ('full','failed',1),('full','tested_sha','4'*40),('visual','inspected_native_frames',63),
                             ('visual','reviewed','5'*40),('native','sha256','0'*64)]:
            edited=copy.deepcopy(rec);edited['gates'][gate][key]=bad
            with self.assertRaises(ValueError):refresh.gates(edited,self.p)

if __name__=='__main__':unittest.main()
