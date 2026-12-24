"""Write one shard of the validated suite manifest: shard.py <index> <count> <output.json>.

Every suite lands in exactly one shard, so all shards together are the full check.
"""

from __future__ import annotations

import json
from pathlib import Path
import sys

import check


def split(suites: list[dict], count: int) -> list[list[dict]]:
    """Largest suites first, each into the shard with the fewest scripts so far."""
    shards: list[list[dict]] = [[] for _ in range(count)]
    load = [0] * count
    for suite in sorted(suites, key=lambda row: (-len(row["scripts"]), row["id"])):
        target = load.index(min(load))
        shards[target].append(suite)
        load[target] += len(suite["scripts"])
    return shards


def main() -> int:
    index, count, output = int(sys.argv[1]), int(sys.argv[2]), Path(sys.argv[3])
    if not 0 <= index < count:
        raise SystemExit("index must be in 0..count-1")
    check.load_suites(check.SUITES_MANIFEST, require_w1_entry=True)
    manifest = json.loads(check.SUITES_MANIFEST.read_text(encoding="utf-8"))
    shard = split(manifest["suites"], count)[index]
    output.write_text(json.dumps({**manifest, "suites": shard}, indent=2), encoding="utf-8")
    print(f"shard {index + 1}/{count}: {len(shard)} of {len(manifest['suites'])} suites")
    return 0


if __name__ == "__main__":
    sys.exit(main())
