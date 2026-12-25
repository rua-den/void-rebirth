"""Native earned-gear retry diagnostic: run after the canonical 20 campaign cells."""
from __future__ import annotations
import argparse
import json
import xml.etree.ElementTree as ET
from pathlib import Path
from check import ROOT, Run

PROBE = "tests/measure/V101_RANK/measure_refit.gd"

def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("output", type=Path, help="Fresh external or artifacts/ evidence directory")
    ap.add_argument("--engine")
    ap.add_argument("--seed", type=int, default=11)
    ap.add_argument("--area", type=int, choices=(4, 5, 6), default=4)
    ap.add_argument("--job", choices=("warrior", "archer", "wizard", "brawler", "assassin"), default="warrior")
    ap.add_argument("--level", type=int, help="Default: area entry level")
    args = ap.parse_args()
    out = args.output.resolve()
    if out.is_relative_to(ROOT) and not out.is_relative_to(ROOT / "artifacts"):
        ap.error("Use external output or artifacts/.")
    run = Run(out)
    try:
        run.preflight(args.engine)
        run.clean_import()
        run.env.update(CAMPAIGN_SEED=str(args.seed), CAMPAIGN_AREA=str(args.area),
                       CAMPAIGN_JOB=args.job, CAMPAIGN_LEVEL=str(args.level or (args.area * 10 - 10)))
        junit = out / "refit.xml"
        result = run.command("refit", [run.engine, "--headless", "--path", str(run.project), "-s",
            "addons/gut/gut_cmdln.gd", "-gconfig=", "-gtest=res://" + PROBE, "-gexit",
            "-gdisable_colors", "-gjunit_xml_file=" + str(junit)], 900)
        run.require_success(result)
        xml = ET.parse(junit).getroot()
        cases = xml.findall(".//testcase")
        if (len(cases) != 1 or cases[0].get("status") != "pass"
                or int(cases[0].get("assertions", "0")) <= 0):
            raise ValueError("No unique passing refit case")
        logs = run.text(result).splitlines()
        rows = [json.loads(line.split("REFIT_RESULT ", 1)[1]) for line in logs if "REFIT_RESULT {" in line]
        if len(rows) != 1 or rows[0]["status"] not in {"refit_played","not_needed_already_clear","no_legal_drop"}:
            raise ValueError("Missing unique supported ending")
        row = rows[0] | {"candidate_sha": run.report["head_sha"]}
        if (row["area"], row["job"], row["entry_level"], row["seed"]) != (
                args.area, args.job, args.level or (args.area * 10 - 10), args.seed):
            raise ValueError("Refit fixture did not match requested cell")
        if row["status"] == "refit_played" and (not row["worn_from_first"] or row["attempt_after"] <= row["attempt_before"]):
            raise ValueError("No witnessed equipment upgrade or new attempt")
        (out / "refit.json").write_text(json.dumps(row, indent=2)+"\n")
        print(json.dumps(row, ensure_ascii=False))
    finally:
        (out / "commands.json").write_text(json.dumps(run.report, indent=2)+"\n")

if __name__ == "__main__":
    main()
