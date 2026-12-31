"""Explicit guarded W24 benchmark runner. Default is readiness-only, no game launch.

Linux native display is the initial documented path. No benchmark is dispatched
unless all 33 exact runtime mounts, native artifacts and final main verify.
"""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import tarfile
import tempfile
import time
import sys
import platform
import validate as v

NAMESPACE='void-rebirth-test-a03ca4e4a202'


def write_json(path,value):path.write_text(json.dumps(value,indent=2,sort_keys=True)+'\n',encoding='utf-8')


def run_leg(engine,project,d,plan,case,mode,kind,ordinal,host):
    d.mkdir();home=d/'user-data';home.mkdir();config=d/'config';config.mkdir();cache=d/'cache';cache.mkdir()
    env=os.environ.copy();env.update(XDG_DATA_HOME=str(home),XDG_CONFIG_HOME=str(config),XDG_CACHE_HOME=str(cache),
        VOID_BOOTSTRAP_ISOLATED_USER=str(home/NAMESPACE),VOID_W24_READY_PLAN_SHA256=v.digest_json(plan))
    flag=v.flags(case,mode,kind);limit=case['target_tick'] if kind=='timed' else max(16000,case['target_tick']+1)
    display=['--headless'] if kind=='fixed' else ['--display-driver','x11','--rendering-method','gl_compatibility','--audio-driver','Dummy','--resolution','1920x1080']
    command=[str(engine),*display,'--path',str(project),'--script',v.PROBE,'--',str(d),kind,str(case['wave']),str(limit),*flag]
    t0=time.monotonic_ns();rc=-1;error=None
    with (d/'run.log').open('w') as log:
        try:rc=subprocess.run(command,env=env,stdout=log,stderr=subprocess.STDOUT,timeout=600 if kind=='fixed' else 240,check=False).returncode
        except (OSError,subprocess.TimeoutExpired) as exc:error=str(exc)
    t1=time.monotonic_ns();expected=v.FIXED_FILES if kind=='fixed' else v.TIMED_FILES
    extra=['boss-state.jsonl'] if kind=='fixed' and (d/'boss-state.jsonl').is_file() else []
    record=dict(kind=plan['kind'],source_commit=plan['source_commit'],source_tree=plan['source_tree'],
        probe_sha256=plan['probe_sha256'],plan_sha256=v.digest_json(plan),fixture_sha256=v.digest_json(case),engine_version=plan['engine_version'],engine_sha256=plan['engine_sha256'],ordinal=ordinal,start_ns=t0,finish_ns=t1,exit_code=rc,flags=flag, campaign_id=plan['campaign_id'],host=host,host_sha256=v.digest_json(host),
        files={name:v.sha256(d/name) for name in (*expected,*extra) if (d/name).is_file()})
    if error:record['error']=error
    write_json(d/'run.json',record)
    return rc==0 and all(name in record['files'] for name in expected)


def prepare_project(repo,project,engine):
    archive=project.parent/'source.tar'
    with archive.open('wb') as f:
        subprocess.run(['git','-C',str(repo),'archive','--format=tar','HEAD'],stdout=f,check=True)
    project.mkdir()
    with tarfile.open(archive) as t:t.extractall(project,filter='data')
    archive.unlink()
    # Use the pinned test addon already installed by the project's setup tool.
    # Never copy the user's application save, editor cache, or untracked code.
    v.require((repo/'addons/gut').is_dir(),'install pinned GUT using repo bootstrap first')
    shutil.copytree(repo/'addons/gut',project/'addons/gut')
    cache=project/'.tools/cache';cache.mkdir(parents=True)
    shutil.copy2(repo/'.tools/cache/gut-v9.7.1.zip',cache/'gut-v9.7.1.zip')
    subprocess.run([sys.executable,'-c','import sys; sys.path.insert(0,"tools/bootstrap"); from dependencies import verify_gut; verify_gut()'],cwd=project,check=True)
    (project/'override.cfg').write_text('[application]\nconfig/custom_user_dir_name="'+NAMESPACE+'"\n')
    imported=project.parent/'import.log';home=project.parent/'import-home';home.mkdir()
    env=os.environ.copy();env['XDG_DATA_HOME']=str(home);env['XDG_CONFIG_HOME']=str(home);env['XDG_CACHE_HOME']=str(home)
    with imported.open('w') as f:subprocess.run([str(engine),'--headless','--editor','--path',str(project),'--import'],env=env,stdout=f,stderr=subprocess.STDOUT,timeout=180,check=True)
    import re
    v.require(not re.search(r'^(SCRIPT ERROR|SHADER ERROR|ERROR):',imported.read_text(),re.M),'clean isolated import failed')


def execute(repo,plan,evidence,results,engine):
    v.require(plan['kind']=='native','synthetic dispatch forbidden')
    v.readiness(repo,plan,evidence) # recheck immediately before staging
    v.require(os.name=='posix' and bool(os.environ.get('DISPLAY')),'documented native Linux X11 display required')
    engine=engine.resolve();v.require(engine.is_file() and v.sha256(engine)==plan['engine_sha256'] and subprocess.check_output([str(engine),'--version'],text=True).strip()==plan['engine_version'],'wrong Godot binary')
    v.require(not results.exists() and not results.resolve().is_relative_to(repo.resolve()),'results must be new and outside checkout')
    results.mkdir(parents=True);write_json(results/'plan.json',plan)
    cpu=platform.processor()
    if Path('/proc/cpuinfo').is_file():
        cpu=next((line.split(':',1)[1].strip() for line in Path('/proc/cpuinfo').read_text().splitlines() if line.startswith('model name') and ':' in line),cpu)
    host={'os':platform.platform(),'arch':platform.machine(),'cpu':cpu or 'unknown','cpu_count':os.cpu_count() or 1}
    v.require(host['cpu']!='unknown','host CPU identity unavailable')
    state={c['id']:{name:'NOT_RUN' for name in ('fixed_stock','fixed_r01',*v.ORDER)} for c in plan['cases']}
    write_json(results/'execution.json',state)
    with tempfile.TemporaryDirectory(prefix='w24-exact-perf-') as tmp:
        project=Path(tmp)/'project';prepare_project(repo,project,engine)
        for case in plan['cases']:
            # Recheck source digest before each case; never use a changed probe.
            v.require(v.sha256(project/v.PROBE)==plan['probe_sha256'],'staged probe changed')
            directory=results/case['id'];directory.mkdir()
            for ordinal,name in enumerate(('fixed_stock','fixed_r01',*v.ORDER)):
                mode='r01' if name.startswith('r01') or name=='fixed_r01' else 'stock';kind='fixed' if ordinal<2 else 'timed'
                if ordinal==2:v.fixed_pair(directory,plan,case) # no timed dispatch if real authoritative control diverged
                state[case['id']][name]='STARTED';write_json(results/'execution.json',state)
                ok=run_leg(engine,project,directory/name,plan,case,mode,kind,ordinal,host)
                state[case['id']][name]='EXIT_0_ARTIFACTS_PRESENT' if ok else 'FAILED';write_json(results/'execution.json',state)
                v.require(ok,'arm failed; retained failed and NOT_RUN receipts: '+case['id']+'/'+name)
    result=v.compare_packet(plan,results,repo=repo,evidence=evidence)
    write_json(results/'qualification.json',result);return result


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--repo',type=Path,required=True);p.add_argument('--plan',type=Path,required=True);p.add_argument('--evidence',type=Path,required=True);p.add_argument('--results',type=Path);p.add_argument('--engine',type=Path);p.add_argument('--execute',action='store_true');args=p.parse_args()
    try:
        plan=v.read(args.plan);ready=v.readiness(args.repo.resolve(),plan,args.evidence.resolve());print(json.dumps(ready))
        if args.execute:
            v.require(args.results is not None and args.engine is not None,'explicit execution requires --results and --engine')
            print(json.dumps(execute(args.repo.resolve(),plan,args.evidence.resolve(),args.results.resolve(),args.engine),indent=2))
    except (v.Invalid,ValueError,TypeError,OSError,KeyError,subprocess.SubprocessError) as e:p.exit(2,f'W24 BLOCKED: {e}\n')

if __name__=='__main__':main()
