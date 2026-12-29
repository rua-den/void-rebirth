"""Compare two Godot enemy_clarity_probe captures with the standard library."""
import argparse
import hashlib
import json
from itertools import zip_longest
import sys
from pathlib import Path

if not __debug__:
    sys.exit("Run with assertions enabled")
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("stock", type=Path)
parser.add_argument("clarity", type=Path)
parser.add_argument("--quarter", action="store_true")
parser.add_argument("--brute-controls", action="store_true")
args = parser.parse_args()
stock, clarity = args.stock, args.clarity
stride = 4 if args.quarter else 1
count = 150 * stride
digest = hashlib.sha256()
n = 0
other = None
profiles = ["splitter_child", "charger", "splitter"] if args.brute_controls else ["grunt", "swarmer", "brute"]
with (stock / "motion.jsonl").open("rb") as stock_rows, (clarity / "motion.jsonl").open("rb") as new_rows:
    for left, right in zip_longest(stock_rows, new_rows):
        assert left is not None and left == right, ("motion, feet, flash, alpha or trace length differs", n)
        digest.update(left)
        r = json.loads(left)
        frame, i = divmod(n, 12)
        assert r[:3] == [frame, i, profiles[i // 4]]
        assert r[4] == (1 if i % 2 == 0 else -1)
        assert r[3] == r[4] * min(45, max(0, frame / stride - 15))
        assert r[16], "empty rig"
        if frame == 60 * stride:
            assert r[10] and r[5] == 45
        if frame == 84 * stride:
            assert r[11] > 0 and r[13] > 0
        assert r[12] == (frame >= 105 * stride)
        if frame == count - 1:
            assert r[14] == 0
        if i % 2:
            assert other[5:8] == r[5:8] and other[10:16] == r[10:16], "mirror gait drift"

        other = r
        n += 1
assert n == count * 12, ("wrong number of samples", n)

def read_hashes(folder):
    result = list(map(json.loads, (folder / "regions.jsonl").read_bytes().splitlines()))
    assert len(result) == count
    for tick, (frame, cells) in enumerate(result):
        assert tick == frame and len(cells) == 12 and all(len(c) == 64 for c in cells)
    return [cells for _, cells in result]

base, test = map(read_hashes, (stock, clarity))
changes = []
for i in range(12):
    changed = [tick for tick in range(count) if base[tick][i] != test[tick][i]]
    if not args.brute_controls:
        for start, stop in [(0, 15), (15, 60), (60, 84), (84, 105), (105, 120)]:
            assert any(start * stride <= t < stop * stride for t in changed), ("missing visual change", i, start)
        assert count - 1 not in changed, ("body visible after fade", i)
    else:
        assert not changed, ("unrelated rank/child control differs", i, changed)
    changes.append(len(changed))
print(json.dumps(dict(motion_sha256=digest.hexdigest(),
                      samples=n, changed_frames_per_cell=changes)))
