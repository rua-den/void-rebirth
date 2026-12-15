"""Summarize complete frame intervals in the overlap of both authoritative tick windows."""
import csv
import json
import math
from pathlib import Path
import statistics
import sys

root = Path(sys.argv[1])
keys = ("off", "on")
meta = {key: json.loads((root / f"meta-{key}.json").read_text()) for key in keys}
begin = max(value["first_tick"] for value in meta.values())
end = min(value["end_tick"] for value in meta.values())
assert begin < end
print(f"Common authoritative ticks: {begin}–{end}")
for key in keys:
    with (root / f"frames-{key}.csv").open(newline="") as file:
        rows = [{k: int(v) for k, v in row.items()} for row in csv.DictReader(file)]
    complete = [row for prev, row in zip(rows, rows[1:]) if prev["tick"] >= begin and row["tick"] <= end]
    assert complete
    ms = sorted(row["frame_us"] / 1000 for row in complete)
    print(json.dumps({
        "lane": key,
        "fps": len(ms) * 1000 / sum(ms),
        "p95_ms": ms[math.ceil(.95 * len(ms)) - 1],
        "draw_calls_per_frame": statistics.mean(row["draw_calls"] for row in complete),
        "enemies": statistics.mean(row["enemies"] for row in complete),
    }, sort_keys=True))
