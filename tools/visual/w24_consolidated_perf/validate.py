"""W24 exact-roster qualification validator. This module never runs a benchmark."""
from __future__ import annotations
import argparse
import csv
import hashlib
import json
import math
from collections import defaultdict
from pathlib import Path
import re
from statistics import mean, median
import subprocess

PROFILES=frozenset('grunt swarmer brute spitter shieldbearer hollow_warden mire_matron quarry_colossus splitter splitter_child totem charger caster phaser cinder_bomber ash_caller coal_warden ember_khan bell_ringer undertow drowned_prior abbess_of_tides riveter vent_keeper turret iron_bailiff gearwright briar_hart weeping_stag rift_keeper lesson_rift herald_of_the_void encounter_rift'.split())
BASE=frozenset('grunt swarmer brute spitter shieldbearer hollow_warden mire_matron quarry_colossus'.split())
AREA_BOSSES=dict(zip((f'area_0{i}' for i in range(1,9)), 'hollow_warden mire_matron quarry_colossus ember_khan abbess_of_tides gearwright weeping_stag herald_of_the_void'.split()))
ALIASES={'quarry_colossus':'colossus','mire_matron':'matron','hollow_warden':'warden'}
PROBE='tools/visual/grunt_modular_lab/live_game_probe.gd'
ORDER=('stock1','r01_1','r01_2','stock2')
CSV_FIELDS='wall_us,tick,wave,live,grunt_live,dying,grunt_dying,bound,lod,max_detail,mounted_live,drawn_live,draws,nodes,texture_bytes,video_bytes,pipeline_us,steps,deferred_steps'.split(',')
COUNT_FIELDS='live dying atlas_live atlas_dying windup attack guard elite enraged'.split()
FIXED_FILES=('start.json','ticks.jsonl','final.json','route.json','run.log')
TIMED_FILES=('start.json','frames.csv','profiles.jsonl','perf-meta.json','run.log')
ENGINE='4.8.stable.official.6b1d9928d'

class Invalid(ValueError): pass

def require(ok, why):
    if not ok: raise Invalid(why)

def sha256(path): return hashlib.sha256(path.read_bytes()).hexdigest()
def digest_json(x): return hashlib.sha256(json.dumps(x,sort_keys=True,separators=(',',':'),allow_nan=False).encode()).hexdigest()
def hexstr(x,n): return isinstance(x,str) and re.fullmatch(f'[0-9a-f]{{{n}}}',x) is not None
def integer(x,low=0): return type(x) is int and x>=low
def serial(x): return type(x) is dict

def strict_loads(text):
    def pairs(items):
        out={}
        for k,v in items:
            require(k not in out,'duplicate JSON key: '+k);out[k]=v
        return out
    def bad(value): raise Invalid('non-finite JSON: '+value)
    return json.loads(text,object_pairs_hook=pairs,parse_constant=bad)

def inside(root, relative):
    require(isinstance(relative,str) and relative and '\\' not in relative, 'invalid artifact path')
    p=Path(relative);require(not p.is_absolute() and all(k not in ('..','.') for k in p.parts),'artifact escapes root: '+relative)
    root=root.resolve();current=root
    for part in p.parts:
        current=current/part;require(not current.is_symlink(),'symlink artifact: '+relative)
    require(current.resolve().is_relative_to(root),'artifact escapes root: '+relative)
    return current

def read(path): return strict_loads(path.read_text(encoding='utf-8'))
def jsonl(path):
    text=path.read_text(encoding='utf-8');require(text.endswith('\n') and text.strip(),'empty/truncated JSONL: '+str(path))
    return [strict_loads(row) for row in text.splitlines()]

def flags(case,mode,kind):
    return ['--enemy-clarity' if mode=='r01' else '--stock-actor-art',f'--area={case["area"]}',f'--level={case["level"]}',f'--strength-percent={case["strength_percent"]}']+(['--w24-exact-profile-evidence']+(['--r01-speed4'] if case['speed']==4 else []) if kind=='timed' else [])

def validate_plan(plan,allow_synthetic=False):
    require(serial(plan) and plan.get('schema_version')==1,'unsupported plan schema')
    require(plan.get('kind')=='native' or (allow_synthetic and plan.get('kind')=='synthetic'),'synthetic or unknown packet requires diagnostic opt-in')
    for field,n in [('source_commit',40),('source_tree',40),('probe_sha256',64)]: require(hexstr(plan.get(field),n),'invalid '+field)
    require(plan.get('engine_version')==ENGINE,'wrong pinned Godot')
    require(hexstr(plan.get('engine_sha256'),64),'engine binary digest required')
    require(hexstr(plan.get('campaign_id'),32),'unique predeclared campaign ID required')
    require(all(isinstance(plan.get(k),str) and plan[k] for k in ('renderer_vendor','renderer_api_version')),'renderer vendor/API required')
    require(integer(plan.get('min_exact_ticks_per_profile'),3) and integer(plan.get('min_exact_samples_per_arm'),10),'predeclare minimum exact coverage (>=3 distinct ticks/profile and >=10 samples/arm)')
    require(isinstance(plan.get('renderer'),str) and plan['renderer'].strip(),'renderer missing')
    require(plan.get('render_method')=='gl_compatibility' and plan.get('window')==[1920,1080] and plan.get('fps_cap')==60 and plan.get('vsync')==0 and type(plan.get('cache')) is bool,'wrong presentation settings')
    require(serial(plan.get('atlas_evidence')) and set(plan['atlas_evidence'])==PROFILES,'all 33 exact R01 evidence IDs required')
    cases=plan.get('cases',[]);require(isinstance(cases,list) and bool(cases),'missing cases')
    seen=set();cover={1:set(),4:set()}
    for case in cases:
        require(serial(case) and isinstance(case.get('id'),str) and re.fullmatch('[a-zA-Z0-9_-]+',case['id']) and case['id'] not in seen,'duplicate or invalid case ID');seen.add(case['id'])
        require(isinstance(case.get('area'),str) and re.fullmatch('area_0[1-8]',case['area']),'wrong area')
        require(integer(case.get('wave'),1) and case['wave']<=(30 if case['area']=='area_01' else 21) and integer(case.get('level'),1) and case['level']<=80 and integer(case.get('strength_percent')) and case['strength_percent']<=100 and case.get('seed')==11,'illegal fixture')
        require(case.get('speed') in (1,4) and type(case.get('speed')) is int and integer(case.get('target_tick'),45),'invalid speed or interval')
        ids=case.get('required_profiles');require(isinstance(ids,list) and all(isinstance(x,str) for x in ids) and ids and len(ids)==len(set(ids)) and set(ids)<=PROFILES,'bad case required IDs')
        cover[case['speed']].update(ids)
    require(all(ids==PROFILES for ids in cover.values()),'predeclared cases must cover all 33 separately at 1x and 4x')


def git(repo,*args): return subprocess.check_output(['git','-C',str(repo),*args],text=True).strip()

def atlas_paths(profile):
    if profile=='grunt': return ['assets/enemies/clarity/grunt.png','assets/enemies/clarity/cleaver.png']
    stem=ALIASES.get(profile,profile);root=f'assets/characters/{stem}_part_atlas';return [f'{root}/{stem}_parts.png',f'{root}/manifest.tres']

def check_registry(repo):
    path=repo/'game/presentation/enemies/enemy_view.gd';source=path.read_text()
    match=re.search(r'const RANK_PART_ATLASES\s*:=\s*\{(.*?)\n\}',source,re.S);require(match is not None,'missing exact runtime registry')
    entries=re.findall(r'&"([a-z_]+)"\s*:\s*preload\("res://([^"\n]+)"\)',match.group(1))
    ids=[p for p,_ in entries];require(len(ids)==len(set(ids)) and set(ids)==PROFILES-BASE,f'actual runtime Part Atlas registry incomplete or extra: {len(set(ids))+len(BASE)}/33; missing {sorted(PROFILES-BASE-set(ids))}')
    for profile,script in entries:
        code=inside(repo,script).read_text();require(f'PartAtlas.new(&"{profile}"' in code,'wrong exact atlas wrapper: '+profile)
    require('GruntClarity.new()' in source and 'body.bind(_rig)' in source,'missing Grunt special bind')
    for p in BASE-{'grunt'}:
        stem=ALIASES.get(p,p);script=repo/f'game/presentation/enemies/rig/{stem}_part_atlas.gd';code=script.read_text();require(f'PartAtlas.new(&"{p}"' in code,'wrong base bind '+p)
        require(re.search(r'elif profile_id == &"'+p+r'":\s*\n\s*var atlas_enabled := .*PartAtlas.set_enabled',source) is not None or re.search(r'if profile_id == &"'+p+r'":\s*\n\s*var atlas_enabled := .*PartAtlas.set_enabled',source) is not None,'missing base dispatch '+p)
    for p in PROFILES:
        require(all(inside(repo,x).is_file() for x in atlas_paths(p)),'missing actual atlas files '+p)
    return PROFILES


def verify_hashes(folder,files,required):
    require(serial(files) and set(required)<=set(files),'missing declared file digests')
    for key,digest in files.items():
        path=inside(folder,key);require(hexstr(digest,64) and path.is_file() and sha256(path)==digest,'missing or changed artifact '+key)


def check_native_evidence(repo,plan,evidence):
    try:
        from PIL import Image
    except ImportError as exc:
        raise Invalid('Pillow required for native PNG decode and crop digest checks') from exc
    # Native stage artifacts are separate from measured gameplay. Exact final source
    # and verified stage proof are required before any timed leg can be planned.
    used=set()
    for profile,entry in plan['atlas_evidence'].items():
        require(serial(entry) and entry.get('reviewed') is True and integer(entry.get('workflow_run_id'),1),'missing independently reviewed native evidence '+profile)
        require(entry.get('atlas_files')=={p:sha256(inside(repo,p)) for p in atlas_paths(profile)},'atlas source digest mismatch '+profile)
        folder=inside(evidence,entry.get('directory'));require(folder.is_dir() and folder not in used,'missing, duplicate native profile evidence '+profile);used.add(folder)
        req=['source.txt','metrics.json','stock.log','clarity.log','stock/motion.jsonl','clarity/motion.jsonl','stock/regions.jsonl','clarity/regions.jsonl','stock/SHA256SUMS','clarity/SHA256SUMS']
        verify_hashes(folder,entry.get('files'),req)
        require((folder/'source.txt').read_text().split()==[plan['source_commit'],plan['source_tree']],'staged source/tree mismatch '+profile)
        logs=[(folder/f'{mode}.log').read_text() for mode in ('stock','clarity')]
        require(all('ENEMY_CLARITY_NATIVE PASS' in log and f'clarity={str(i==1).lower()}' in log and not re.search(r'^(SCRIPT ERROR|SHADER ERROR|ERROR):',log,re.M) for i,log in enumerate(logs)),'staged mode or failure '+profile)
        a,b=folder/'stock/motion.jsonl',folder/'clarity/motion.jsonl';require(a.read_bytes()==b.read_bytes(),'staged motion mismatch '+profile)
        rows=jsonl(a);require(len(rows)==660 and all(isinstance(r,list) and r[:3]==[i//4,i%4,profile] for i,r in enumerate(rows)),'staged wrong exact profile/count '+profile)
        metrics=read(folder/'metrics.json');changes=metrics.get('changed_frames_per_cell',[])
        require(metrics.get('samples')==660 and metrics.get('motion_sha256')==sha256(a) and len(changes)==4 and all(integer(x,1) and x<165 for x in changes),'staged metrics mismatch '+profile)
        regions=[jsonl(folder/f'{mode}/regions.jsonl') for mode in ('stock','clarity')]
        require(all(len(rs)==165 and all(r[0]==i and len(r[1])==4 and all(hexstr(h,64) for h in r[1]) for i,r in enumerate(rs)) for rs in regions),'staged region count '+profile)
        for index in range(4):
            diffs=[i for i in range(165) if regions[0][i][1][index]!=regions[1][i][1][index]]
            require(len(diffs)==changes[index] and 164 not in diffs and all(any(s<=t<e for t in diffs) for s,e in [(0,15),(15,60),(60,84),(84,105),(105,120)]),'staged visible change missing '+profile)
        for mode_index,mode in enumerate(('stock','clarity')):
            lines=(folder/f'{mode}/SHA256SUMS').read_text().splitlines();require(len(lines)==16,'native PNG witness count '+profile)
            names=set()
            for line in lines:
                digest,name=line.split(maxsplit=1);name=name.lstrip('*');require(name.endswith('.png') and '/' not in name and name not in names,'bad native PNG witness '+profile);names.add(name)
                file=inside(folder,f'{mode}/{name}');require(entry['files'].get(f'{mode}/{name}')==digest and sha256(file)==digest,'native PNG digest mismatch '+profile)
                expected_frames={0,25,46,60,65,70,84,88,104,105,112,118,134,149,158,164}
                require(re.fullmatch('[0-9]{5}\\.png',name) is not None and int(name[:5]) in expected_frames,'wrong native sample frame '+profile)
                frame=int(name[:5])
                with Image.open(file) as image:
                    require(image.format=='PNG' and image.size==(1920,1080) and image.mode in ('RGB','RGBA'),'non-native PNG '+profile)
                    image.verify() # complete PNG structure and checksums
                with Image.open(file) as image:
                    image.load()
                    edges=(230,675,1120,1505,1920)
                    for i,(left,right) in enumerate(zip(edges,edges[1:])):
                        crop=hashlib.sha256(image.crop((left,100,right,1080)).tobytes()).hexdigest()
                        require(crop==regions[mode_index][frame][1][i],'native sampled region bytes mismatch '+profile)
            require(names=={f'{frame:05d}.png' for frame in expected_frames},'wrong native frame inventory '+profile)


def readiness(repo,plan,evidence):
    validate_plan(plan)
    require(plan['kind']=='native','no synthetic benchmark dispatch')
    repo=Path(repo).resolve();evidence=Path(evidence).resolve()
    check_registry(repo) # current 24/33 must reject even an asserted 33-evidence plan
    require(git(repo,'rev-parse','HEAD')==plan['source_commit'] and git(repo,'rev-parse','HEAD^{tree}')==plan['source_tree'],'checkout mismatch')
    require(git(repo,'rev-parse','refs/remotes/origin/main')==plan['source_commit'],'not fetched final main')
    require(not git(repo,'status','--porcelain','--untracked-files=no'),'dirty tracked checkout')
    require(sha256(repo/PROBE)==plan['probe_sha256'],'probe digest mismatch')
    check_native_evidence(repo,plan,evidence)
    return {'status':'READY_FOR_EXPLICIT_NATIVE_DISPATCH','source_commit':plan['source_commit'],'profiles':33,'measured':False}


def validate_start(start,case):
    for field,value in [('area',case['area']),('wave',case['wave']),('level',case['level']),('seed',case['seed']),('time_scale',1)]:require(start.get(field)==value,'fixture start mismatch '+field)
    profile=start['profile'];row=profile['characters'][profile['last_character_id']];points=row['earned_attribute_points'];require(integer(points) and row['level']==case['level'] and row['run_seed']==case['seed'],'selected fixture mismatch')
    a=row['attribute_allocations'];require(a=={'str':points*case['strength_percent']//100,'vit':points*(100-case['strength_percent'])//100,'agi':0,'int':0},'fixture allocation mismatch')


def receipt(d,plan,case,mode,kind,ordinal,previous):
    r=read(d/'run.json');require(r.get('kind')==plan['kind'],'arm kind mismatch')
    host=r.get('host');require(r.get('campaign_id')==plan['campaign_id'] and serial(host) and set(host)=={'os','arch','cpu','cpu_count'} and all(isinstance(host[k],str) and host[k] for k in ('os','arch','cpu')) and integer(host['cpu_count'],1) and r.get('host_sha256')==digest_json(host),'missing or mismatched same-runner host identity')
    for k in ('source_commit','source_tree','probe_sha256','engine_version','engine_sha256'):require(r.get(k)==plan[k],'arm '+k+' mismatch')
    require(r.get('plan_sha256')==digest_json(plan) and r.get('fixture_sha256')==digest_json(case),'arm plan or fixture digest mismatch')
    require(type(r.get('ordinal')) is int and r['ordinal']==ordinal and integer(r.get('start_ns')) and integer(r.get('finish_ns'),1) and r['finish_ns']>r['start_ns']>=previous,'wrong execution chronology/order')
    require(type(r.get('exit_code')) is int and r['exit_code']==0 and r.get('flags')==flags(case,mode,kind),'wrong flags or failed execution')
    expected=set(FIXED_FILES if kind=='fixed' else TIMED_FILES)
    if kind=='fixed' and case['wave']==(30 if case['area']=='area_01' else 21):expected.add('boss-state.jsonl')
    require(set(r.get('files',{}))==expected,'unreviewed/missing artifact fields, including actual boss trace')
    verify_hashes(d,r['files'],expected)
    require('GRUNT_LIVE_RESULT PASS' in (d/'run.log').read_text() and not re.search(r'^(SCRIPT ERROR|SHADER ERROR|ERROR):',(d/'run.log').read_text(),re.M),'failed Godot evidence')
    validate_start(read(d/'start.json'),case)
    return r


def ref_shape(value):
    return isinstance(value,list) and len(value)==2 and all(integer(x,1) for x in value)


def validate_boss_trace(boss_rows,ticks,boss_id):
    require(len(boss_rows)==len(ticks),'fixed boss trace count mismatch')
    seen=None;died=False;previous_phase=0
    for tick,(trace,row) in enumerate(zip(boss_rows,ticks),1):
        require(isinstance(trace,list) and len(trace)==7 and type(trace[0]) is int and trace[0]==tick,'fixed boss trace tick/schema mismatch')
        _,body,adds,enraged,phase,exposed,events=trace
        require(isinstance(body,list) and isinstance(adds,list) and type(enraged) is bool and integer(phase,previous_phase) and integer(exposed) and isinstance(events,list),'invalid fixed boss state fields')
        previous_phase=phase
        actors=[a for a in row[1][3] if a[7]==1]
        exact=[a for a in actors if a[1]==boss_id]
        require(len(exact)<=1 and bool(body)==bool(exact),'fixed boss body missing or unexpected')
        if body:
            a=exact[0]
            require(not died and len(body)==5 and ref_shape(body[0]) and body[:3]==[a[0],a[4],a[5]] and integer(body[1],1) and integer(body[2],body[1]) and integer(body[3]) and body[3]<=10000 and integer(body[4]),'fixed boss body/ref/HP/defense mismatch')
            require(seen is None or body[0]==seen,'fixed boss identity changed')
            seen=body[0]
        require(adds==[[a[0],a[1]] for a in actors if a[1]!=boss_id],'fixed boss adds differ from authoritative snapshot')
        for e in events:
            require(isinstance(e,list) and len(e)==7 and isinstance(e[0],str) and ref_shape(e[1]) and isinstance(e[2],str) and integer(e[3]) and integer(e[4],e[3]) and type(e[5]) in (int,float) and math.isfinite(e[5]) and e[5]>=0 and integer(e[6]),'invalid fixed boss area event')
            require(any(isinstance(ev,list) and len(ev)>15 and ev[4]==e[0] and ev[5]==e[1] and ev[15]==e[2] for ev in row[2]),'fixed boss area event absent from authoritative step')
        if seen is not None and any(isinstance(ev,list) and len(ev)>5 and ev[4]=='actor_died' and ev[5]==seen for ev in row[2]):
            require(not body,'fixed boss death retains live body');died=True
    require(seen is not None and died and not boss_rows[-1][1],'expected fixed boss never observed and defeated: '+boss_id)


def fixed_pair(directory,plan,case,previous=0,host=None):
    records=[]
    for ordinal,mode in enumerate(('stock','r01')):
        d=inside(directory,'fixed_'+mode);r=receipt(d,plan,case,mode,'fixed',ordinal,previous);previous=r['finish_ns']
        if host is None:host=r['host_sha256']
        require(host==r['host_sha256'],'fixed host mismatch')
        route=read(d/'route.json');require(route.get('integrated') is (mode=='r01') and route.get('completed') is True and route.get('failure') is False and route.get('start_wave')==case['wave'] and integer(route.get('tick'),case['target_tick']+1),'fixed route failed or target not in legal encounter')
        rows=jsonl(d/'ticks.jsonl');require(len(rows)==route['tick'] and all(isinstance(x,list) and len(x)==7 and x[0]==i and isinstance(x[1],list) and x[1][1]==i+1 for i,x in enumerate(rows)),'fixed authoritative trace incomplete')
        observed=set();wave_by_tick={};live_by_tick={}
        for row in rows:
            require(integer(row[3],case['wave']) and row[3]<=case['wave']+1 and (not wave_by_tick or row[3]>=wave_by_tick[row[1][1]-1]),'invalid fixed wave envelope')
            wave_by_tick[row[1][1]]=row[3]
            tick_live={};live_by_tick[row[1][1]]=tick_live
            require(isinstance(row[2],list),'fixed step event list missing')
            require(isinstance(row[1][3],list),'fixed actor snapshot missing')
            for actor in row[1][3]:
                require(isinstance(actor,list) and len(actor)>=8,'invalid fixed actor row')
                if actor[7]==1:
                    require(actor[1] in PROFILES,'unexpected fixed enemy '+str(actor[1]))
                    observed.add(actor[1])
                    require(integer(actor[4],1),'dead actor incorrectly included in fixed live snapshot')
                    tick_live[actor[1]]=tick_live.get(actor[1],0)+1
        require(set(case['required_profiles'])<=observed,'required profiles not observed in real fixed route')
        if 'boss-state.jsonl' in r['files']:
            validate_boss_trace(jsonl(d/'boss-state.jsonl'),rows,AREA_BOSSES[case['area']])
        final=read(d/'final.json');require(len(final.get('receipts',[]))==route.get('reward_count'),'fixed reward receipt mismatch')
        records.append((r,route))
    f0,f1=records;require(set(f0[0]['files'])==set(f1[0]['files']),'fixed boss evidence missing')
    compare_files=set(f0[0]['files'])-{'route.json','run.log'}
    for name in compare_files:require(f0[0]['files'][name]==f1[0]['files'][name],'fixed authoritative mismatch '+name)
    return {'status':'FIXED_AUTHORITATIVE_PARITY','observed_profiles':sorted(observed),'ticks':f0[1]['tick'],'reward_count':f0[1]['reward_count'],'start_sha256':f0[0]['files']['start.json'],'host_sha256':host,'wave_by_tick':wave_by_tick,'live_by_tick':live_by_tick},previous


def timed_arm(directory,plan,case,name,ordinal,previous,start_hash,host,wave_by_tick,live_by_tick,observed_profiles):
    mode='r01' if name.startswith('r01') else 'stock';enhanced=mode=='r01'
    d=inside(directory,name);r=receipt(d,plan,case,mode,'timed',ordinal,previous)
    require(r['files']['start.json']==start_hash,'timed start differs from paired fixed fixture')
    require(r['host_sha256']==host,'timed host differs from fixed campaign')
    meta=read(d/'perf-meta.json')
    require(meta.get('integrated') is enhanced and meta.get('candidate') is enhanced and meta.get('clarity') is False,'wrong integrated mode or legacy lab flag')
    checks={'speed':case['speed'],'target_tick':case['target_tick'],'window':'(1920, 1080)','renderer':plan['renderer'],'fps_cap':60,'vsync':0,'cache':plan['cache'],'w24_instrumentation':'exact-profile-v1','render_method':plan['render_method'],'renderer_vendor':plan['renderer_vendor'],'renderer_api_version':plan['renderer_api_version']}
    for k,value in checks.items():require(type(meta.get(k)) is type(value) and meta[k]==value,'timed metadata mismatch '+k)
    require(isinstance(meta.get('display'),str) and meta['display']!='headless' and (plan['kind']=='synthetic' or meta['display']!='synthetic'),'not native display')
    require(type(meta.get('arena_scale')) in (int,float) and math.isfinite(meta['arena_scale']) and meta['arena_scale']>0,'bad camera scale')
    require(meta.get('state')==1 and type(meta.get('state')) is int,'timed run must remain RUNNING through target')
    require(integer(meta.get('frames'),11) and integer(meta.get('start_tick'),30) and integer(meta.get('last_tick'),case['target_tick']),'timed interval incomplete')
    rows=[]
    with (d/'frames.csv').open(newline='') as f:
        reader=csv.DictReader(f);require(reader.fieldnames==CSV_FIELDS,'CSV header mismatch')
        for row in reader:
            require(set(row)==set(CSV_FIELDS) and all(isinstance(x,str) and re.fullmatch('[0-9]+',x) for x in row.values()),'malformed or negative timing row')
            rows.append({k:int(value) for k,value in row.items()})
    obs=jsonl(d/'profiles.jsonl');require(len(rows)==len(obs)==meta['frames'],'timed sample count mismatch')
    require(rows[0]['tick']==meta['start_tick'] and rows[-1]['tick']==meta['last_tick'] and rows[-2]['tick']<case['target_tick'],'timed start/end mismatch or extra post-target samples')
    elapsed_ns=r['finish_ns']-r['start_ns']
    require(sum(row['wall_us'] for row in rows)*1000<=elapsed_ns,'sample wall interval exceeds execution receipt')
    require(sum(row['pipeline_us'] for row in rows)*1000<=elapsed_ns,'sample synchronous pipeline exceeds execution receipt')
    last=None;terminal_tick=max(wave_by_tick)
    for i,(row,o) in enumerate(zip(rows,obs)):
        require(row['tick']>=30 and row['wall_us']>0,'invalid timed row')
        require(row['tick']<terminal_tick and wave_by_tick.get(row['tick'])==row['wave'],'timed tick/wave outside legal fixed route')
        require(row['steps']+row['deferred_steps']<=5*case['speed'],'timed frame exceeds accumulator step cap')
        if last is not None:
            require(row['tick']-last==row['steps'],'delivered steps do not match adjacent tick advancement')
            require(row['pipeline_us']<=row['wall_us'],'synchronous pipeline exceeds elapsed frame')
        last=row['tick']
        require(o.get('frame')==i and o.get('tick')==row['tick'] and o.get('wave')==row['wave'],'profile sample order/tick mismatch')
        profiles=o.get('profiles');require(serial(profiles) and set(profiles)<=PROFILES,'unexpected profile IDs')
        for p,c in profiles.items():
            require(serial(c) and set(c)==set(COUNT_FIELDS) and all(integer(x) for x in c.values()) and c['live']+c['dying']>0,'bad profile counters '+p)
            require(c['atlas_live']==(c['live'] if enhanced else 0) and c['atlas_dying']==(c['dying'] if enhanced else 0),'profile actual atlas binding mismatch '+p)
            require(all(c[k]<=c['live']+c['dying'] for k in ('windup','attack','guard','elite','enraged')),'impossible profile cue count '+p)
        require({p:c['live'] for p,c in profiles.items() if c['live']}==live_by_tick[row['tick']],'timed live profile composition differs from fixed snapshot')
        require({p for p,c in profiles.items() if c['dying']}<=observed_profiles,'dying profile never observed on paired fixed route')
        require(sum(v['live'] for v in profiles.values())==row['live'] and sum(v['dying'] for v in profiles.values())==row['dying'],'profile density mismatch')
        g=profiles.get('grunt',{'live':0,'dying':0});require(g['live']==row['grunt_live'] and g['dying']==row['grunt_dying'],'grunt density mismatch')
        require(row['mounted_live']==(row['grunt_live'] if enhanced else 0) and row['drawn_live']==row['mounted_live'],'grunt mounted/drawn mismatch')
        row['profiles']=profiles
    return rows,meta,r['finish_ns']


def quantile(xs,p):return sorted(xs)[max(0,math.ceil(len(xs)*p)-1)]
def stats(rows):
    wall=[r['wall_us']/1000 for r in rows];pipeline=[r['pipeline_us']/1000 for r in rows]
    def summary(x):return {**{f'p{int(p*100)}':quantile(x,p) for p in (.50,.95,.99)},'max':max(x),'mean':mean(x)}
    def monitor(k):return {'status':'MONITOR_AVAILABLE','peak_bytes':max(r[k] for r in rows)} if any(r[k] for r in rows) else {'status':'NOT_REPORTED','peak_bytes':None}
    return {'frames':len(rows),'tick_span':[rows[0]['tick'],rows[-1]['tick']],'wall_ms':summary(wall),'pipeline_ms':summary(pipeline),
        'hitches':{str(ms):sum(v>ms for v in wall) for ms in (16.7,33.3,50.0)},'draw_mean':mean(r['draws'] for r in rows),'draw_peak':max(r['draws'] for r in rows),
        'peak_nodes':max(r['nodes'] for r in rows),'texture_monitor':monitor('texture_bytes'),'video_monitor':monitor('video_bytes'),'delivered_steps':sum(r['steps'] for r in rows),'deferred_steps':sum(r['deferred_steps'] for r in rows)}


def cohorts(data,case,exact,plan):
    start=max(rows[0]['tick'] for rows in data.values());end=min(case['target_tick'],*(rows[-1]['tick'] for rows in data.values()))
    require(end>=start and end-start>=10,'insufficient common timed interval')
    def key(row):
        # Atlas counts differ by arm; cohort identity is gameplay population and actual cues.
        counts=tuple((p,tuple(c[k] for k in COUNT_FIELDS if k not in ('atlas_live','atlas_dying'))) for p,c in sorted(row['profiles'].items()))
        return (row['tick'] if exact else row['tick']//120,row['wave'],counts,row['lod'],row['max_detail'])
    groups={}
    for name,rows in data.items():
        group=defaultdict(list)
        for r in rows:
            if start<=r['tick']<=end and (r['live']+r['dying']>0):group[key(r)].append(r)
        groups[name]=group
    common=set.intersection(*(set(x) for x in groups.values()));common={k for k in common if all(len(x[k])>=(1 if exact else 2) for x in groups.values())}
    any_covered={p for k in common for p,_ in k[2]}
    distinct_ticks={p:len({k[0] for k in common if any(p==found for found,_ in k[2])}) for p in any_covered} if exact else {}
    arm_counts={n:sum(len(g[k]) for k in common) for n,g in groups.items()}
    covered={p for p in any_covered if distinct_ticks.get(p,0)>=plan['min_exact_ticks_per_profile']} if exact else any_covered
    if exact and any(n<plan['min_exact_samples_per_arm'] for n in arm_counts.values()):covered=set()
    required=set(case['required_profiles']);missing=sorted(required-covered)
    result={'status':'INSUFFICIENT_MATCHED_NATIVE_COHORTS' if not common or missing else ('MATCHED_EXACT_TICK_COHORTS' if exact else 'GROUPED_EXPLORATORY_ONLY'),'cohorts':len(common),'covered_profiles':sorted(covered),'missing_required_profiles':missing,'common_interval':[start,end],'observed_profiles':sorted(any_covered),'distinct_exact_ticks_per_profile':distinct_ticks,'matched_samples_per_arm':arm_counts}
    if common:
        # One vote per stratum; keep actual sample-weighted totals separately.
        ordered=sorted(common); pooled={name:stats(sorted([r for k in ordered for r in group[k]],key=lambda r:r['tick'])) for name,group in groups.items()}
        deltas=[]
        for k in ordered:
            s=[stats(groups[n][k]) for n in ORDER]
            deltas.append({f'p{q}':mean(s[i]['wall_ms'][f'p{q}'] for i in (1,2))-mean(s[i]['wall_ms'][f'p{q}'] for i in (0,3)) for q in (50,95,99)})
        result['arms']=pooled;result['median_stratum_delta_ms']={k:median(d[k] for d in deltas) for k in ('p50','p95','p99')}
    return result


def compare_packet(plan,root,*,allow_synthetic=False,repo=None,evidence=None):
    try:
        validate_plan(plan,allow_synthetic)
        if plan['kind']=='native':
            require(repo is not None and evidence is not None,'native packet requires verified checkout and staged evidence');readiness(repo,plan,evidence)
        results={};coverage={1:set(),4:set()};previous=0;host=None
        for case in plan['cases']:
            directory=inside(Path(root),case['id']);fixed,previous=fixed_pair(directory,plan,case,previous,host);host=fixed['host_sha256']
            wave_by_tick=fixed.pop('wave_by_tick');live_by_tick=fixed.pop('live_by_tick')
            data={}; metas=[]
            for ordinal,name in enumerate(ORDER,2):
                rows,meta,previous=timed_arm(directory,plan,case,name,ordinal,previous,fixed['start_sha256'],host,wave_by_tick,live_by_tick,set(fixed['observed_profiles']));data[name]=rows;metas.append(meta)
            require(all(m['arena_scale']==metas[0]['arena_scale'] and m['display']==metas[0]['display'] for m in metas),'timed camera/display differs')
            exact=cohorts(data,case,True,plan);grouped=cohorts(data,case,False,plan)
            coverage[case['speed']].update(exact['covered_profiles'])
            results[case['id']]={'fixed':fixed,'speed':case['speed'],'order':list(ORDER),'runs':{n:stats(r) for n,r in data.items()},'exact':exact,'grouped':grouped}
        missing={str(speed):sorted(PROFILES-ids) for speed,ids in coverage.items()};full=not any(missing.values()) and all(r['exact']['status']=='MATCHED_EXACT_TICK_COHORTS' for r in results.values())
        status='SYNTHETIC_DIAGNOSTIC_ONLY' if plan['kind']=='synthetic' else ('NATIVE_MATCHED_EVIDENCE_REVIEW_REQUIRED' if full else 'INSUFFICIENT_MATCHED_NATIVE_COHORTS')
        return {'status':status,'certified':False,'kind':plan['kind'],'source_commit':plan['source_commit'],'renderer':plan['renderer'],'host_sha256':host,'campaign_id':plan['campaign_id'],'exact_coverage_missing':missing,'cases':results}
    except (KeyError,TypeError,ValueError,OSError,subprocess.SubprocessError,IndexError,AttributeError) as error:
        if isinstance(error,Invalid):raise
        raise Invalid('malformed/missing evidence: '+str(error)) from error


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('mode',choices=['readiness','compare']);p.add_argument('--repo',type=Path);p.add_argument('--plan',type=Path,required=True);p.add_argument('--evidence',type=Path);p.add_argument('--results',type=Path);p.add_argument('--allow-synthetic',action='store_true');args=p.parse_args()
    try:
        plan=read(args.plan)
        if args.mode=='readiness':
            require(args.repo is not None and args.evidence is not None and not args.allow_synthetic,'readiness requires native checkout and evidence');result=readiness(args.repo,plan,args.evidence)
        else:
            require(args.results is not None,'compare requires --results');result=compare_packet(plan,args.results,repo=args.repo,evidence=args.evidence,allow_synthetic=args.allow_synthetic)
        print(json.dumps(result,indent=2,sort_keys=True))
    except (Invalid,ValueError,TypeError,OSError,KeyError,subprocess.SubprocessError) as e:
        p.exit(2,f'W24 BLOCKED: {e}\n')

if __name__=='__main__':main()
