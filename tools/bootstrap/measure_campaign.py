"""Measure natural campaign attempts; never edits the player's profile or fakes a clear."""
from __future__ import annotations

import argparse
import csv
import itertools
import json
import xml.etree.ElementTree as ET
from pathlib import Path

from check import ROOT, Run

PROBE = "tests/measure/V101_RANK/measure_campaign_end.gd"
JOBS = ("warrior", "archer", "wizard", "brawler", "assassin")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, help="New evidence directory (outside the repo or under artifacts/)")
    parser.add_argument("--engine", help="Optional path to the pinned Godot binary")
    parser.add_argument("--area", type=int, choices=(3, 4, 5, 6, 7, 8), default=4)
    parser.add_argument("--jobs", nargs="+", choices=JOBS, default=JOBS)
    parser.add_argument("--levels", nargs="+", type=int)
    parser.add_argument("--seeds", nargs="+", type=int, default=[11, 23])
    parser.add_argument("--gear", choices=("default", "cinder", "abbey"), default="default",
                        help="Compare Area05 Cinder-only or Area06 Abbey-only prior gear")
    args = parser.parse_args()
    output = args.output.resolve()
    if output.is_relative_to(ROOT) and not output.is_relative_to(ROOT / "artifacts"):
        parser.error("Use an output outside the project or below artifacts/.")
    if (args.gear == "cinder" and args.area != 5) or (args.gear == "abbey" and args.area != 6):
        parser.error("--gear cinder applies to Area05; --gear abbey applies to Area06.")
    if args.area == 3 and args.jobs != ["warrior"]:
        parser.error("The unpromoted Quarry comparison uses --jobs warrior.")
    levels = args.levels or ({3: [30], 4: [30, 40], 5: [40, 50], 6: [50, 60],
                              7: [60, 70], 8: [70, 80]}[args.area])
    if args.area >= 7 and any(not (args.area - 1) * 10 <= level <= 80 for level in levels):
        parser.error("Late campaign entry must meet the area gate and the Rank I cap.")
    run = Run(output)
    try:
        run.preflight(args.engine)
        run.clean_import()
        entries = []
        for job, level, seed in itertools.product(args.jobs, levels, args.seeds):
            name = f"area{args.area}-{job}-{level}-{seed}" + ("-" + args.gear if args.gear != "default" else "")
            run.env.update(CAMPAIGN_AREA=str(args.area), CAMPAIGN_JOB=job, CAMPAIGN_LEVEL=str(level),
                           CAMPAIGN_SEED=str(seed), CAMPAIGN_NAKED="0", CAMPAIGN_GEAR=args.gear)
            junit = output / (name + ".xml")
            if junit.exists():
                raise ValueError("duplicate case: " + name)
            record = run.command(name, [run.engine, "--headless", "--path", str(run.project), "-s",
                "addons/gut/gut_cmdln.gd", "-gconfig=", "-gtest=res://" + PROBE, "-gdisable_colors",
                "-gexit", "-gjunit_xml_file=" + str(junit)], 900)
            run.require_success(record)
            case = ET.parse(junit).getroot().findall(".//testcase")
            if len(case) != 1 or case[0].get("status") != "pass" or int(case[0].get("assertions", 0)) <= 0:
                raise ValueError(f"{name}: expected one passing, nonempty test")
            results = [json.loads(line.split("CAMPAIGN_END ", 1)[1]) for line in run.text(record).splitlines()
                       if "CAMPAIGN_END {" in line]
            if len(results) != 1 or results[0]["outcome"] not in ("death", "clear"):
                raise ValueError(f"{name}: no unique terminal event")
            row = results[0]
            (output / (name + ".json")).write_text(json.dumps(row, indent=2) + "\n", encoding="utf-8")
            if (row["area"], row["job"], row["entry_level"], row["seed"]) != (args.area, job, level, seed):
                raise ValueError(f"{name}: emitted fixture does not match the requested cell")
            entries.append({"sha": run.report["head_sha"], "dirty": run.report["dirty"], "area": args.area,
                            "job": job, "level": level, "seed": seed, "gear_variant": row["gear_variant"], "gear_set": row["gear_set"],
                            **{k: row[k] for k in ("attempt_id", "outcome", "wave", "ticks", "min_hp_pct",
                               "boss_ticks", "nonplayer_deaths", "kills_per_sim_min", "paid_kills", "item_offers",
                               "admitted", "end_level", "exp_reserve_x100", "duplicate_receipts", "loot_errors")},
                            "earned_xp_x100": row["earned_xp"],
                            "boss_seconds": round(row["boss_ticks"] / 60, 2) if row["boss_ticks"] >= 0 else "",
                            "paid_kills_per_sim_min": round(row["paid_kills"] * 3600 / row["ticks"], 2)})
            with (output / "summary.csv").open("w", newline="", encoding="utf-8") as stream:
                writer = csv.DictWriter(stream, entries[0].keys())
                writer.writeheader()
                writer.writerows(entries)
            print(name, row["outcome"], "wave", row["wave"], "ticks", row["ticks"], flush=True)
    finally:
        (output / "commands.json").write_text(json.dumps(run.report, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
