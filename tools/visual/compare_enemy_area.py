"""Validate real authored area encounters with no combat/timing modifications.

Scout mode emits a deterministic clip plan from actual natural action/release/hit
and death events. Compare consumes paired fixed and native captures from that
plan. It never manufactures a step, action, target, HP value or fixture receipt.
"""
import argparse
import hashlib
import json
from pathlib import Path

# Golden fixture routes observed with the exact authored save path and seed11.
KNOWN = {'shieldbearer': {'action': 'v101_shieldbearer_attack',
                  'action_started': 803,
                  'actor': 3,
                  'area': 'area_03',
                  'completed_tick': 871,
                  'death_tick': 840,
                  'first_tick': 784,
                  'hashes': {'final.json': '8ed4b40facf71d31b7e3d0cc6ad6abb5ae059633f0d31f035f724d3101a7ad0c',
                             'start.json': '1d1bb68d374f73dc755aedd50cc20f1714c983657825bffc215cbad9e84ec133',
                             'ticks.jsonl': '275aa857375a4ad47da71bf2e134d0a366f9b5e1a10907928c6b96ae862448a4'},
                  'hit_tick': 823,
                  'last_tick': 870,
                  'level': 29,
                  'profile': 'shieldbearer',
                  'release_tick': 823,
                  'rewards': 10,
                  'wave': 6},
 'spitter': {'action': 'v101_spitter_attack',
             'action_started': 422,
             'actor': 3,
             'area': 'area_02',
             'completed_tick': 640,
             'death_tick': 513,
             'first_tick': 403,
             'hashes': {'final.json': '70d6e03e7b0506cfb4fd175b6f405a877931a4fe5f758f61b3db11bb03293e48',
                        'start.json': 'f98415ff284aaca23448a32ee3e3e296282d713b82fff54bd7407da0a54ed11c',
                        'ticks.jsonl': '5d13d15d845135348fe6e2f5444e6d44f86b6845ec9af1f0997b52a3bd82d8df'},
             'hit_tick': 470,
             'last_tick': 572,
             'level': 18,
             'profile': 'spitter',
             'release_tick': 452,
             'rewards': 5,
             'wave': 3}}


def read(folder, name):
    return json.loads((folder / name).read_text())


def rows(folder, name):
    return [json.loads(line) for line in (folder / name).read_text().splitlines()]


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def plan(folder, profile):
    ticks = rows(folder, "ticks.jsonl")
    route = read(folder, "route.json")
    seed = read(folder, "start.json")
    assert route["completed"] and not route["failure"] and route["tick"] == len(ticks)
    assert route["reward_count"] == len(read(folder, "final.json")["receipts"])
    kinds = {tuple(a[0]): a[1] for row in ticks for a in row[1][3]}
    events = [e for row in ticks for e in row[2]]
    for start in events:
        if start[4] != "action_started" or kinds.get(tuple(start[5])) != profile:
            continue
        actor = start[5]
        attack = [e for e in events if e[5] == actor and e[13] == start[13] and e[4] == "attack_hit"]
        death = next((e for e in events if e[5] == actor and e[4] == "actor_died"), None)
        if not attack or death is None or attack[0][3] >= death[3]:
            continue
        # Trace ticks are zero-based StepResult; framebuffer tick is post-step.
        clip_start = max(1, start[3] + 1 - 20)
        clip_end = min(route["tick"] - 1, death[3] + 1 + 58)
        assert clip_end >= death[3] + 1 + 20, "capture needs natural death settling"
        return dict(area=seed["area"], level=seed["level"], wave=seed["wave"],
                    profile=profile, actor=actor[1], action=start[15],
                    action_started=start[3], release_tick=start[20],
                    hit_tick=attack[0][3], death_tick=death[3],
                    first_tick=clip_start, last_tick=clip_end,
                    completed_tick=route["tick"], rewards=route["reward_count"],
                    hashes={f: sha(folder/f) for f in ("start.json", "ticks.jsonl", "final.json")})
    raise AssertionError("No naturally attacking and dying target in authored route: "+profile)


def compare(root, expected):
    stock, clarity = root/"stock", root/"clarity"
    actual = plan(stock, expected["profile"])
    assert actual == expected == plan(clarity, expected["profile"]), "route or actor drift"
    for filename in ("start.json","ticks.jsonl","final.json"):
        assert (stock/filename).read_bytes() == (clarity/filename).read_bytes()
    all_ticks = (stock/"ticks.jsonl").read_bytes().splitlines(keepends=True)
    n = expected["last_tick"]
    first = expected["first_tick"]
    actor = str(expected["actor"])
    a, b = root/"capture-stock", root/"capture-clarity"
    for folder in (a,b):
        assert (folder/"start.json").read_bytes() == (stock/"start.json").read_bytes()
        assert (folder/"ticks.jsonl").read_bytes() == b"".join(all_ticks[:n])
        info = read(folder,"capture.json")
        assert info["tick"]==n and info["physical"]==info["content"]=="(1920, 1080)"
        clocks = rows(folder,"contact-clock.jsonl")
        assert len(clocks)==n
        camera=info["camera_scale"]
        for i, row in enumerate(clocks, 1):
            tick, frame_count, dt, before, after, hero_before, hero_after, scale, pos = row
            assert tick==i and frame_count==1 and abs(dt-1/60)<1e-6
            assert -1e-6<=hero_after-hero_before<=1/60+1e-6
            assert abs(scale-camera)<1e-6
            for key,v in after.items():
                prev=before[key]
                delta=v[0]-prev[0]
                assert abs(delta-1/60)<1e-6 or ((prev[1] or v[1]) and abs(delta)<1e-6)
        start = expected["action_started"]
        release = expected["release_tick"]
        death = expected["death_tick"]
        assert actor in clocks[start][4] and actor in clocks[release][4]
        assert clocks[start][4][actor][6]==expected["profile"]
        assert any(actor in row[4] and row[4][actor][2] for row in clocks[start:death+1]), "attack pose never sampled"
        assert any(actor in row[4] and row[4][actor][3] for row in clocks[death:]), "death pose never sampled"
        if release > start:
            assert len(clocks[start][4][actor])>=8, "missing actual windup/guard observation"
            assert any(actor in row[4] and row[4][actor][7][0] for row in clocks[start:release]), "published windup was not visible"
        if expected["profile"]=="shieldbearer":
            assert any(actor in row[4] and row[4][actor][7][2] for row in clocks[first-1:death]), "guard arc never shown"
        assert sorted(int(p.stem) for p in folder.glob("0*.png"))==list(range(first,n+1))
    assert (a/"contact-clock.jsonl").read_bytes() == (b/"contact-clock.jsonl").read_bytes(), "presentation clock drift"
    assert any(sha(a/f"{tick:05d}.png")!=sha(b/f"{tick:05d}.png") for tick in range(first,n+1))
    for mode in ("stock","clarity"):
        for fps in (60,15):
            stream=read(root,f"{mode}-{fps}fps.json")["streams"][0]
            assert (stream["width"],stream["height"],int(stream["nb_frames"]),stream["avg_frame_rate"])==(1920,1080,n-first+1,f"{fps}/1")
    return dict(expected=expected, true_frames=n-first+1, motion_sha256=sha(a/"contact-clock.jsonl"))


# Authored, observed seed11 clear fixtures. Matron spends all earned points
# on VIT so the late five-offset attack naturally occurs before boss death.
BOSSES = {
    "hollow_warden": {
        "area":"area_01", "wave":30, "level":10, "strength":50, "ticks":404,
        "hashes":{
            "start.json":"13398ec20ad021b37605ebb16f610bba8ba9b2cd04cdf73621891784733db0a1",
            "ticks.jsonl":"ca1c8a79829f7e227df3a94d88f046e6bd55c389eed85f76d0a3d7c4bdeb6e49",
            "final.json":"1c94b7d55a6579cabcfe6881de6b3af9799420200a580d05986831d102d8f7bb",
        },
        "phases":[[1,False,0],[284,True,0]],
        "adds":{"grunt":6,"swarmer":4},
        "segments":[[1,16],[123,173],[264,324],[333,404]],
        "abilities":[],
    },
    "mire_matron": {
        "area":"area_02", "wave":21, "level":18, "strength":0, "ticks":953,
        "hashes":{
            "start.json":"276b89209484a15e7a95c43500e454d05f66c70aa1b9b17a30069e2deba82597",
            "ticks.jsonl":"87baada4504583b1129c1d9870ef9d296cb07be92e3ceed96ddb5ce86cf7a3e4",
            "final.json":"01f95bec617f382d340148784188afd8ba8270fbbdc48f198284087084213c4a",
        },
        "phases":[[1,False,1],[473,False,2],[713,False,3]],
        "adds":{"spitter":4},
        "segments":[[1,16],[281,365],[453,503],[582,666],[693,743],[822,907],[933,953]],
        "abilities":[["v101_mire_matron_lob",301,346,40,3],
                     ["v101_mire_matron_lob",601,646,40,3],
                     ["v101_mire_matron_lob_five",841,886,40,5]],
    },
    "quarry_colossus": {
        "area":"area_03", "wave":21, "level":29, "strength":50, "ticks":1129,
        "hashes":{
            "start.json":"b52de29318e42f589c3366afd270c2f15f5c7a49b162204ce3487e48ed873639",
            "ticks.jsonl":"9688bd996ccb6cdbb6be05c30ab45d03a94daa2f87f67bc1b4009263854dbe8f",
            "final.json":"b5de0660e4b2ce7aeeb6b3b90a910f840e2c16dcf34139cc70806163d5b4261e",
        },
        "phases":[[1,False,1],[589,False,2],[889,False,3]],
        "adds":{"shieldbearer":2},
        "segments":[[1,16],[343,443],[569,619],[703,803],[869,919],[1002,1129]],
        "abilities":[["v101_quarry_colossus_slam",362,422,110,0],
                     ["v101_quarry_colossus_slam",722,782,110,0],
                     ["v101_quarry_colossus_slam_wide",1021,1081,140,0]],
    },
}


# Seed 11, Lv80 Warrior. Each row is (terminal tick, receipts, primary targets,
# boss phase entry ticks). The observer reads the actual simulation snapshots.
RANK_ROUTES = {
    "4-10": (975, 20, "coal_warden", []),
    "4-14": (1313, 29, "splitter splitter_child cinder_bomber ash_caller", []),
    "4-21": (3141, 1, "ember_khan splitter splitter_child", [1, 1206]),
    "5-10": (1069, 18, "drowned_prior", []),
    "5-14": (1228, 24, "bell_ringer totem undertow", []),
    "5-21": (4066, 1, "abbess_of_tides totem", [1, 2152]),
    "6-10": (923, 16, "iron_bailiff", []),
    "6-14": (1336, 23, "charger riveter vent_keeper turret", []),
    "6-21": (4334, 1, "gearwright turret charger", [1, 1912]),
    "7-10": (1035, 16, "briar_hart caster", []),
    "7-21": (1186, 1, "weeping_stag caster", [1, 542, 870]),
    "8-10": (1038, 16, "rift_keeper lesson_rift phaser", []),
    "8-21": (2739, 1, "herald_of_the_void encounter_rift phaser caster", [1, 794, 2035]),
}


def rank_plan(folder, key):
    end, rewards, roster, phases = RANK_ROUTES[key]
    area, wave = map(int, key.split("-"))
    start, route = read(folder, "start.json"), read(folder, "route.json")
    assert (start["area"], start["wave"], start["level"], start["seed"]) == (f"area_0{area}", wave, 80, 11)
    assert route["completed"] and not route["failure"] and route["tick"] == end
    assert route["reward_count"] == len(read(folder, "final.json")["receipts"]) == rewards
    # Find actors on this actual route, including children and summoned rifts.
    # Anchor clips at their first attack, heal pulse or portal appearance.
    actors, appearances, markers, deaths = {}, {}, {}, {}
    ticks = rows(folder, "ticks.jsonl")
    assert len(ticks) == end
    for i, (step, snap, events, *_) in enumerate(ticks, 1):
        assert step + 1 == snap[1] == i
        for ref, name, *_ in snap[3]:
            actors[ref[1]] = name
            appearances.setdefault(name, (i, ref[1]))
        for event in events:
            actor = event[5][1]
            name = actors.get(actor)
            # Totems pulse without playing an attack. The first target in
            # each route is an offensive actor whose attack pose is required.
            marker = "friendly_heal_pulse" if name == "totem" else "action_started"
            if event[4] == marker:
                markers.setdefault(name, (i, actor))
            elif event[4] == "actor_died":
                deaths[actor] = i
    targets = {}
    for name in roster.split():
        assert name in appearances, (key, "missing natural spawn", name)
        if name in ("lesson_rift", "encounter_rift"):
            tick, actor = appearances[name]
        else:
            assert name in markers, (key, "missing action", name)
            tick, actor = markers[name]
        targets[name] = [tick, actor]
    if phases:
        trace = rows(folder, "boss-state.jsonl")
        assert len(trace) == end
        entered = {}
        for tick, body, adds, _, phase, *_ in trace:
            if body:
                entered.setdefault(phase, tick)
        assert entered == dict(enumerate(phases, 1)), (key, entered)
        assert targets[roster.split()[0]][1] in deaths
    anchors = set(phases) | {t for t, _ in targets.values()}
    primary = targets[roster.split()[0]][1]
    assert primary in deaths, (key, "missing death")
    anchors.add(deaths[primary])
    if key == "5-14":
        # Keep the stationary totem's whole pulse/death transition in addition
        # to the Bell Ringer's attack and death, on their actual actor IDs.
        pulse, totem = targets["totem"]
        assert pulse < deaths[totem]
        anchors.add(deaths[totem])
    segments = []
    for tick in sorted(anchors):
        first, last = max(1, tick - 15), min(end, tick + 60)
        if segments and first <= segments[-1][1] + 1:
            segments[-1][1] = max(last, segments[-1][1])
        else:
            segments.append([first, last])
    return dict(actor=primary, targets=targets, expected=dict(
        ticks=end, segments=segments, phases=[[t] for t in phases],
        markers=sorted(anchors), abilities=[], rewards=rewards))


def boss_plan(folder, profile):
    if profile in RANK_ROUTES:
        return rank_plan(folder, profile)
    fixture = BOSSES[profile]
    start, route = read(folder,"start.json"), read(folder,"route.json")
    assert (start["area"],start["wave"],start["level"])==(fixture["area"],fixture["wave"],fixture["level"])
    assert route["completed"] and not route["failure"] and route["tick"]==fixture["ticks"]
    assert route["reward_count"]==len(read(folder,"final.json")["receipts"])==1
    for file,digest in fixture["hashes"].items():
        assert sha(folder/file)==digest, ("golden boss drift",profile,file)
    phase_rows=rows(folder,"boss-state.jsonl")
    assert len(phase_rows)==fixture["ticks"]
    phases=[]
    adds={}
    abilities=[]
    boss_id=None
    defense=set()
    for i,(tick,body,live_adds,enraged,phase,exposed,events) in enumerate(phase_rows,1):
        assert tick==i
        if not phases or (enraged,phase)!=tuple(phases[-1][1:]):
            phases.append([tick,enraged,phase])
        if body:
            assert len(body)==5, "read-only live defense observation required"
            boss_id=body[0][1]
            defense.add(tuple(body[3:]))
        for ref,kind in live_adds:
            adds[ref[1]]=kind
        abilities.extend(v[2:] for v in events if v[0]=="action_started")
    from collections import Counter
    assert phases==fixture["phases"]
    assert dict(Counter(adds.values()))==fixture["adds"]
    assert abilities==fixture["abilities"]
    if profile=="hollow_warden":
        ticks=rows(folder,"ticks.jsonl")
        hits=[e[3] for row in ticks for e in row[2]
              if e[4]=="attack_hit" and e[5][1]==boss_id]
        assert any(t<284 for t in hits) and any(t>=284 for t in hits)
    if profile=="quarry_colossus":
        assert {(4000,10000),(7000,10000),(0,12500)}<=defense, "shield wall/exposed never actually observed"
        assert sum(x[5]>0 for x in phase_rows)==289
    return dict(profile=profile,actor=boss_id,phase_sha=sha(folder/"boss-state.jsonl"),
                defense=sorted(map(list,defense)),expected=fixture)


def boss_compare(root, profile):
    a,b=root/"stock",root/"clarity"
    oracle=boss_plan(a,profile)
    assert oracle==boss_plan(b,profile)
    files = ["start.json", "ticks.jsonl", "final.json"]
    if profile not in RANK_ROUTES or RANK_ROUTES[profile][3]:
        files.append("boss-state.jsonl")
    for name in files:
        assert (a/name).read_bytes()==(b/name).read_bytes(),("boss replay differs",name)
    fixture=oracle["expected"]
    full=fixture["ticks"]
    actor=str(oracle["actor"])
    actual_frames={i for first,last in fixture["segments"] for i in range(first,last+1)}
    for mode in ("stock","clarity"):
        folder=root/f"capture-{mode}"
        for name in files:
            assert (folder/name).read_bytes()==(a/name).read_bytes(),("native data drift",profile,mode,name)
        info=read(folder,"capture.json")
        assert info["tick"]==full and info["physical"]==info["content"]=="(1920, 1080)"
        clocks=rows(folder,"contact-clock.jsonl")
        assert len(clocks)==full
        for i,row in enumerate(clocks,1):
            tick,count,dt,before,after,hero_before,hero_after,scale,pos=row
            assert tick==i and count==1 and abs(dt-1/60)<1e-6
            assert -1e-6<=hero_after-hero_before<=1/60+1e-6
            for key,v in after.items():
                prev=before[key]
                delta=v[0]-prev[0]
                assert abs(delta-1/60)<1e-6 or ((prev[1] or v[1]) and abs(delta)<1e-6)
        assert any(actor in row[4] and row[4][actor][2] for row in clocks)
        for name, (tick, identity) in oracle.get("targets", {}).items():
            assert any(str(identity) in row[4] and row[4][str(identity)][6] == name
                       for row in clocks[tick-1:tick+2]), ("missing live view", name, tick)
        if profile=="hollow_warden":
            assert any(actor in row[4] and row[4][actor][8][1] and row[4][actor][8][0]>0 for row in clocks[283:])
        if profile=="quarry_colossus":
            assert any(actor in row[4] and row[4][actor][7][2] for row in clocks)
            assert any(actor in row[4] and not row[4][actor][7][2] for row in clocks[422:542])
        # At terminal conquest, presentation may remove the boss before the
        # screen result; staged rig fade is the separate death visual proof.
        assert {int(p.stem) for p in folder.glob("0*.png")}==actual_frames
        for index,(first,last) in enumerate(fixture["segments"]):
            for fps in (60,15):
                stream=read(root,f"{mode}-segment{index}-{fps}fps.json")["streams"][0]
                assert (stream["width"],stream["height"],int(stream["nb_frames"]),
                        stream["avg_frame_rate"])==(1920,1080,last-first+1,f"{fps}/1")
    ca,cb=root/"capture-stock",root/"capture-clarity"
    assert (ca/"contact-clock.jsonl").read_bytes()==(cb/"contact-clock.jsonl").read_bytes()
    assert any(sha(ca/f"{t:05d}.png")!=sha(cb/f"{t:05d}.png") for t in actual_frames)
    return dict(oracle=oracle, sampled_native_frames=len(actual_frames),
                motion_sha256=sha(ca/"contact-clock.jsonl"))


if __name__ == "__main__":
    if not __debug__:
        raise SystemExit("Run with assertions enabled")
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode",choices=("plan","compare","boss-plan","boss-compare"))
    parser.add_argument("root",type=Path)
    parser.add_argument("profile")
    parser.add_argument("--expected",type=Path)
    parser.add_argument("--known",action="store_true",help="require the recorded fixture, not a freshly invented baseline")
    args=parser.parse_args()
    if args.mode=="boss-plan":
        value=boss_plan(args.root,args.profile)
    elif args.mode=="boss-compare":
        value=boss_compare(args.root,args.profile)
    elif args.mode=="plan":
        value=plan(args.root,args.profile)
        if args.known:
            assert value==KNOWN[args.profile], "golden legal fixture drift"
    else:
        assert args.expected is not None
        expected=json.loads(args.expected.read_text())
        if args.known:
            assert expected==KNOWN[args.profile], "golden legal fixture drift"
        value=compare(args.root,expected)
    print(json.dumps(value, sort_keys=True))
