"""Validate prepared campaign measurements for one clean revision, including deaths."""
import argparse
import csv
import itertools
import json
import re
from collections import Counter
from pathlib import Path
from statistics import median

JOBS = ("warrior", "archer", "wizard", "brawler", "assassin")
AREAS = (4, 5, 6, 7, 8)
GEAR = {30: "t1", 40: "cinder", 50: "abbey", 60: "rust_t3", 70: "rust_t3", 80: "rust_t3"}


def audit(sha, rows, areas=AREAS):
    if not re.fullmatch("[0-9a-f]{40}", sha):
        raise ValueError("Supply a full commit SHA")
    expected = {(a, j, level, s) for a, j, s in itertools.product(areas, JOBS, (11, 23))
                for level in (10 * (a - 1), 10 * a)}
    seen, issues = set(), []
    counts = {a: Counter() for a in areas}
    bosses = {a: [] for a in areas}
    for row in rows:
        a, level, seed, wave, ticks, boss, dup, errors = (
            int(row[k]) for k in ("area", "level", "seed", "wave", "ticks", "boss_ticks",
                                  "duplicate_receipts", "loot_errors"))
        key = a, row["job"], level, seed
        if row["dirty"] != "False" or row["sha"] != sha or row["gear_variant"] != "default":
            raise ValueError(f"Different build or gear policy at {key}")
        if key not in expected or key in seen:
            raise ValueError(f"Unexpected or repeated cell {key}")
        if row["gear_set"] != GEAR[level]:
            raise ValueError(f"Wrong prior gear at {key}")
        outcome = row["outcome"]
        if outcome not in ("clear", "death", "tick_limit", "unexpected_stop"):
            raise ValueError(f"Unknown outcome at {key}")
        if not (1 <= wave <= 21 and ticks > 0 and -1 <= boss <= ticks):
            raise ValueError(f"Invalid wave or timing at {key}")
        if outcome == "clear":
            if wave != 21 or boss <= 0:
                raise ValueError(f"Unverified clear at {key}")
            bosses[a].append(boss / 60)
        if dup or errors or outcome in ("tick_limit", "unexpected_stop"):
            issues.append(dict(cell=key, outcome=outcome, duplicates=dup, loot_errors=errors))
        counts[a][outcome] += 1
        seen.add(key)
    missing = sorted(expected - seen)
    summary = {}
    for a, values in bosses.items():
        summary[a] = dict(attempts=counts[a].total(), outcomes=dict(counts[a]),
                          clear_boss_median_seconds=round(median(values), 2) if values else None)
        if a in (7, 8):
            high = 160 if a == 7 else 180
            summary[a]["outside_proposed_boss_range"] = sum(not 120 <= t <= high for t in values)
    return dict(sha=sha, expected=len(expected), observed=len(seen), missing=missing, issues=issues,
                areas=summary, matrix_valid=not missing and not issues)


def read(paths):
    for path in paths:
        with path.open(newline="", encoding="utf-8") as stream:
            yield from csv.DictReader(stream)


def compare(reference, candidate):
    """Compare matched clears only. Keep every other outcome in the two reports."""
    def key(row):
        return int(row["area"]), row["job"], int(row["level"]), int(row["seed"])

    old = {key(r): r for r in reference}
    new = {key(r): r for r in candidate}
    slowdowns, new_deaths = {}, []
    for cell in sorted(old.keys() & new.keys()):
        before, after = old[cell], new[cell]
        if before["outcome"] != "clear":
            continue
        if after["outcome"] == "death":
            new_deaths.append(cell)
        if after["outcome"] == "clear":
            delta = int(after["ticks"]) / int(before["ticks"]) - 1
            slowdowns.setdefault(cell[0], []).append(delta)
    changes = {}
    for area, deltas in slowdowns.items():
        change = median(deltas)
        changes[area] = dict(pairs=len(deltas), percent=round(change * 100, 2),
                             investigate=abs(change) > 0.15 + 1e-12)
    return dict(new_deaths=new_deaths, paired_median_change=changes)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("sha")
    parser.add_argument("csv", nargs="+", type=Path)
    parser.add_argument("--areas", nargs="+", type=int, choices=AREAS, default=AREAS)
    parser.add_argument("--baseline", help="Full SHA for a separate comparison matrix")
    parser.add_argument("--reference", nargs="+", type=Path)
    args = parser.parse_args()
    if bool(args.baseline) != bool(args.reference):
        parser.error("Pair --baseline with --reference")
    try:
        areas = sorted(set(args.areas))
        rows = list(read(args.csv))
        result = audit(args.sha, rows, areas)
        if args.reference:
            prior = list(read(args.reference))
            result["baseline"] = audit(args.baseline, prior, areas)
            result["comparison"] = compare(prior, rows)
    except (ValueError, OSError, KeyError, TypeError) as exc:
        parser.error(str(exc))
    print(json.dumps(result, indent=2))
    return 0 if result["matrix_valid"] and result.get("baseline", {}).get("matrix_valid", True) else 1


if __name__ == "__main__":
    raise SystemExit(main())
