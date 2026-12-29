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


if __name__ == "__main__":
    if not __debug__:
        raise SystemExit("Run with assertions enabled")
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode",choices=("plan","compare"))
    parser.add_argument("root",type=Path)
    parser.add_argument("profile")
    parser.add_argument("--expected",type=Path)
    parser.add_argument("--known",action="store_true",help="require the recorded fixture, not a freshly invented baseline")
    args=parser.parse_args()
    if args.mode=="plan":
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
