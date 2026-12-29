"""Compare two Godot enemy_clarity_probe captures with the standard library."""
import hashlib
import json
import sys
from pathlib import Path

if len(sys.argv) != 3 or not __debug__:
    sys.exit("Use python compare_enemy_clarity.py STOCK_OUT CLARITY_OUT with assertions enabled")

stock, clarity = map(Path, sys.argv[1:])
trace = (stock / "motion.jsonl").read_bytes()
assert trace == (clarity / "motion.jsonl").read_bytes(), "motion, foot, tint flash or alpha drift"
rows = list(map(json.loads, trace.splitlines()))
assert len(rows) == 150 * 12
profiles = ["grunt", "swarmer", "brute"]
for n, r in enumerate(rows):
    frame, i = divmod(n, 12)
    assert r[:3] == [frame, i, profiles[i // 4]]
    assert r[4] == (1 if i % 2 == 0 else -1)
    assert r[3] == r[4] * min(45, max(0, frame - 15))
    assert r[16], "empty rig"
    if frame == 60:
        assert r[10] and r[5] == 45
    if frame == 84:
        assert r[11] > 0 and r[13] > 0
    assert r[12] == (frame >= 105)
    if frame == 149:
        assert r[14] == 0
    if i % 2:
        other = rows[n-1]
        assert other[5:8] == r[5:8] and other[10:16] == r[10:16], "mirror gait drift"

def read_hashes(folder):
    result = list(map(json.loads, (folder / "regions.jsonl").read_bytes().splitlines()))
    assert len(result) == 150
    for tick, (frame, cells) in enumerate(result):
        assert tick == frame and len(cells) == 12 and all(len(c) == 64 for c in cells)
    return [cells for _, cells in result]

base, test = map(read_hashes, (stock, clarity))
changes = []
for i in range(12):
    changed = [tick for tick in range(150) if base[tick][i] != test[tick][i]]
    if i < 8:
        for start, stop in [(0, 15), (15, 60), (60, 84), (84, 105), (105, 120)]:
            assert any(start <= t < stop for t in changed), ("missing visual change", i, start)
        assert 149 not in changed, ("body visible after fade", i)
    else:
        assert not changed, ("Brute control differs", i, changed)
    changes.append(len(changed))
print(json.dumps(dict(motion_sha256=hashlib.sha256(trace).hexdigest(),
                      samples=len(rows), changed_frames_per_cell=changes)))
