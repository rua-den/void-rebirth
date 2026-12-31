"""Run bounded F00 checks with fresh evidence; GUT is the only Godot test runner."""

from __future__ import annotations

import argparse
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import platform
import re
import shutil
import signal
import subprocess
import sys
import time
import uuid
import xml.etree.ElementTree as ET

from dependencies import LOCK, ROOT, discover_engine, sha256, verify_gut

NORMAL_SCRIPT = "tests/unit/F00/test_bootstrap.gd"
W1_ENTRY_SCRIPT = "tests/integration/V101_W1_ACTIONS/test_v101_base_entry.gd"
# The other parts of the split entry suite; the entry guard requires them to pass as well.
W1_ENTRY_PARTS = ("tests/integration/V101_W1_ACTIONS/test_v101_action_matrix.gd",
                  "tests/integration/V101_W1_ACTIONS/test_v101_live_weapon.gd")
W2_ENTRY_ACCEPTANCE = "W2-PRODUCT-ENTRY"
W2_PRODUCT_SAVE_DIR = "saves_v101/w2_reward_playtest"
LEGACY_SAVE_DIRS = ("saves", "saves_v101", "saves_v101/w2_playtest")
W2_STARTER_FAMILIES = ("sword", "slingshot", "wand", "gloves", "dagger")
EXPECTED_TESTS = {
    (NORMAL_SCRIPT, "test_f00_fixture_loads_bootstrap_title"),
    (NORMAL_SCRIPT, "test_compatibility_renderer_is_selected"),
}
FAILURE_SCRIPT = "tests/runner/negative/test_expected_failure.gd"
FAILURE_TEST = (FAILURE_SCRIPT, "test_intentional_failure_returns_nonzero")
SUITES_MANIFEST = ROOT / "tools" / "bootstrap" / "suites.json"
MISMATCH_MANIFEST = ROOT / "tests" / "runner" / "suites" / "mismatch.json"
REQUIRED_CASE_SUITE = "F07_CANONICAL"
REQUIRED_CASE_SCRIPT = "tests/scenarios/F07/test_canonical_conquest.gd"
OMITTED_CASE = "test_canonical_30_waves_with_boss_then_farm_cycle_1"
REMAINING_CASE = "test_short_run_conquest_wave_count_3_is_non_acceptance"
SUITE_ID = re.compile(r"^[A-Za-z0-9][A-Za-z0-9_-]*$")
SUITE_SCRIPT = re.compile(r"^tests/(?:[A-Za-z0-9_.-]+/)*[A-Za-z0-9_.-]+\.gd$")
INNER_CLASS = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")
TEST_NAME = re.compile(r"test_[A-Za-z0-9_]+")
ERROR_LINES = re.compile(r"^(?:SCRIPT ERROR:|ERROR:|Parse Error:)", re.MULTILINE)
ANSI_CODES = re.compile(r"\x1b\[[0-9;]*m")


class CheckFailure(Exception):
    def __init__(self, kind: str, message: str):
        super().__init__(message)
        self.kind = kind


def reject_duplicate_keys(pairs: list[tuple[str, object]]) -> dict:
    keys = [key for key, _ in pairs]
    if len(keys) != len(set(keys)):
        raise ValueError("duplicate object key")
    return dict(pairs)


def load_suites(path: Path, require_w1_entry: bool | None = None) -> list[dict]:
    """Strictly validate a suite manifest and return its suites.

    The default manifest must list every part of the split W1 entry suite; a partial manifest need not.
    """
    def invalid(message: str) -> CheckFailure:
        return CheckFailure("invalid_manifest", f"{path.name}: {message}")
    try:
        data = json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=reject_duplicate_keys)
    except (OSError, ValueError) as error:
        raise invalid(f"cannot read or parse JSON ({error})") from error
    if not isinstance(data, dict) or set(data) != {"schema_version", "suites"}:
        raise invalid('top level must be an object with exactly "schema_version" and "suites"')
    if type(data["schema_version"]) is not int or data["schema_version"] != 1:
        raise invalid("schema_version must be the integer 1")
    if not isinstance(data["suites"], list):
        raise invalid('"suites" must be a list')
    ids: set[str] = set()  # casefolded: evidence names must stay unique on case-insensitive filesystems
    seen_scripts: set[str] = set()
    for suite in data["suites"]:
        if not isinstance(suite, dict) or set(suite) not in ({"id", "scripts"}, {"id", "scripts", "required_cases"}):
            raise invalid('each suite needs "id" and "scripts", with optional "required_cases"')
        if not isinstance(suite["id"], str) or not SUITE_ID.fullmatch(suite["id"]):
            raise invalid(f"invalid suite id {suite['id']!r}")
        if suite["id"].casefold() in ids:
            raise invalid(f"duplicate suite id {suite['id']!r} (ids are compared case-insensitively)")
        ids.add(suite["id"].casefold())
        scripts = suite["scripts"]
        if not isinstance(scripts, list) or not scripts:
            raise invalid(f"suite {suite['id']} needs a non-empty scripts list")
        for script in scripts:
            if not isinstance(script, str) or not SUITE_SCRIPT.fullmatch(script) or ".." in script.split("/"):
                raise invalid(f"script {script!r} must be a relative tests/**/*.gd path")
            if script in seen_scripts:
                raise invalid(f"script {script!r} is listed more than once")
            seen_scripts.add(script)
        required_cases = suite.get("required_cases", {})
        if not isinstance(required_cases, dict):
            raise invalid(f"suite {suite['id']} required_cases must map JUnit class names to test names")
        for classname, cases in required_cases.items():
            if not any(classname == script or (classname.startswith(script + ".")
                       and INNER_CLASS.fullmatch(classname[len(script) + 1:])) for script in scripts):
                raise invalid(f"suite {suite['id']} required case class {classname!r} is outside the listed scripts")
            if (not isinstance(cases, list) or not cases
                    or any(not isinstance(case, str) or not TEST_NAME.fullmatch(case) for case in cases)
                    or len(set(cases)) != len(cases)):
                raise invalid(f"suite {suite['id']} class {classname!r} needs distinct test method names")
    if require_w1_entry is None:
        require_w1_entry = path.resolve() == SUITES_MANIFEST.resolve()
    if require_w1_entry:
        for script in (W1_ENTRY_SCRIPT, *W1_ENTRY_PARTS):
            if script not in seen_scripts:
                raise invalid(f"W1 entry script {script!r} is not registered")
    return data["suites"]


def git(*arguments: str) -> str:
    return subprocess.check_output(["git", "-C", str(ROOT), *arguments], text=True).strip()


class Run:
    def __init__(self, output: Path):
        self.output = output.resolve()
        self.output.mkdir(parents=True, exist_ok=False)
        self.project = self.output / "project"
        self.env = os.environ.copy()
        for name in ("XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "APPDATA", "LOCALAPPDATA"):
            folder = self.output / "userdata" / name.lower()
            folder.mkdir(parents=True)
            self.env[name] = str(folder)
        self.report = {
            "schema_version": 1,
            "started_utc": datetime.now(timezone.utc).isoformat(),
            "head_sha": git("rev-parse", "HEAD"),
            "dirty": bool(git("status", "--porcelain")),
            "platform": platform.platform(),
            "machine": platform.machine(),
            "python": sys.version,
            "commands": [],
            "acceptance": {},
        }
        self.engine = ""
        self.isolated_user_root: Path | None = None

    def command(self, label: str, argv: list[str], timeout: float) -> dict:
        started = time.monotonic()
        log_path = self.output / f"{label}.log"
        record = {"name": label, "argv": argv, "cwd": str(self.project if self.project.exists() else ROOT),
                  "timeout_seconds": timeout, "log": log_path.name, "timed_out": False}
        with log_path.open("w", encoding="utf-8") as log:
            process = subprocess.Popen(argv, cwd=record["cwd"], env=self.env, stdout=log,
                                       stderr=subprocess.STDOUT, start_new_session=os.name != "nt")
            try:
                process.wait(timeout=timeout)
            except subprocess.TimeoutExpired:
                record["timed_out"] = True
                if os.name == "nt":
                    subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"],
                                   stdout=log, stderr=subprocess.STDOUT, check=False, timeout=10)
                else:
                    os.killpg(process.pid, signal.SIGKILL)
                process.wait(timeout=10)
        record.update(exit_code=process.returncode, duration_seconds=round(time.monotonic() - started, 3))
        log_text = ANSI_CODES.sub("", log_path.read_text(encoding="utf-8", errors="replace"))
        record["diagnostic_errors"] = ERROR_LINES.findall(log_text)
        self.report["commands"].append(record)
        return record

    def text(self, record: dict) -> str:
        return (self.output / record["log"]).read_text(encoding="utf-8", errors="replace")

    def require_success(self, record: dict) -> None:
        if record["timed_out"]:
            raise CheckFailure("timeout", f"{record['name']} exceeded its deadline")
        if record["exit_code"] != 0 or record["diagnostic_errors"]:
            raise CheckFailure("command_failed", f"{record['name']} failed; inspect {record['log']}")

    def preflight(self, selected: str | None) -> None:
        try:
            self.engine = discover_engine(selected)
        except (OSError, ValueError) as error:
            raise CheckFailure("missing_engine", str(error)) from error
        version = self.command("engine-version", [self.engine, "--version"], LOCK["timeouts_seconds"]["version"])
        self.require_success(version)
        observed = self.text(version).strip()
        self.report["engine"] = {"executable": self.engine, "version": observed}
        if observed != LOCK["godot"]["version_output"]:
            raise CheckFailure("wrong_version", f"Expected {LOCK['godot']['version_output']}; received {observed!r}")
        try:
            self.report["gut"] = verify_gut()
        except (OSError, ValueError) as error:
            raise CheckFailure("dependency_mismatch", str(error)) from error

    def clean_import(self) -> None:
        # Never delete the developer's cache or share their user:// save path.
        shutil.copytree(ROOT, self.project, ignore=shutil.ignore_patterns(
            ".git", ".godot", ".tools", "artifacts", "__pycache__", "*.pyc"))
        if (self.project / ".godot").exists():
            raise CheckFailure("dirty_import", "Isolated project unexpectedly contains a generated cache")
        project_settings = self.project / "project.godot"
        settings_text = project_settings.read_text(encoding="utf-8")
        isolated_user_dir = "void-rebirth-test-" + uuid.uuid4().hex[:12]
        settings_text, replacements = re.subn(
            r'(?m)^config/custom_user_dir_name="[^"]+"$',
            f'config/custom_user_dir_name="{isolated_user_dir}"', settings_text)
        if replacements != 1 or not re.search(r"(?m)^config/use_custom_user_dir=true$", settings_text):
            raise CheckFailure("save_isolation", "Could not assign a unique user:// directory to the isolated test project")
        platform_name = platform.system()
        if platform_name == "Darwin":
            isolated_home = self.output / "userdata" / "home"
            isolated_home.mkdir()
            self.env["HOME"] = str(isolated_home)
            user_data = isolated_home / "Library" / "Application Support"
        else:
            user_data = Path(self.env["APPDATA" if platform_name == "Windows" else "XDG_DATA_HOME"])
        self.isolated_user_root = user_data / isolated_user_dir
        self.env["VOID_BOOTSTRAP_ISOLATED_USER"] = str(self.isolated_user_root)
        project_settings.write_text(settings_text, encoding="utf-8")
        self.report["isolated_user_data"] = isolated_user_dir
        self.report["clean_import_precondition"] = "isolated source copy; no .godot directory"
        record = self.command("clean-import", [self.engine, "--headless", "--editor", "--path",
                              str(self.project), "--import"], LOCK["timeouts_seconds"]["import"])
        self.require_success(record)
        self.report["acceptance"]["F00-AC01"] = "PASS"

    def gut(self, mode: str = "normal") -> None:
        script = {"normal": NORMAL_SCRIPT, "intentional-failure": FAILURE_SCRIPT,
                  "zero-tests": "tests/runner/zero/no_tests.gd"}[mode]
        xml_path = self.output / f"{mode}.xml"
        record = self.command(mode, [self.engine, "--headless", "--path", str(self.project),
            "-s", "addons/gut/gut_cmdln.gd", "-gconfig=", f"-gtest=res://{script}",
            "-gexit", "-gdisable_colors", f"-gjunit_xml_file={xml_path.as_posix()}"],
            LOCK["timeouts_seconds"]["tests"])
        if record["timed_out"]:
            raise CheckFailure("timeout", "GUT did not finish before its deadline")
        try:
            report = ET.parse(xml_path).getroot()
            cases = report.findall(".//testcase")
            declared_count = int(report.attrib["tests"])
        except (OSError, ET.ParseError, KeyError, ValueError) as error:
            raise CheckFailure("invalid_report", "GUT did not produce a fresh valid JUnit report") from error
        identities = [(case.get("classname"), case.get("name")) for case in cases]
        record["junit"] = {"file": xml_path.name, "declared_tests": declared_count,
                           "testcases": identities, "statuses": [case.get("status") for case in cases]}
        if declared_count != len(cases) or len(set(identities)) != len(cases):
            raise CheckFailure("invalid_report", "JUnit discovery count/identity mismatch")
        if declared_count == 0:
            raise CheckFailure("zero_tests", "GUT discovered zero tests")
        if mode == "intentional-failure":
            if identities == [FAILURE_TEST] and cases[0].get("status") == "fail" and \
                    cases[0].find("failure") is not None and record["exit_code"] != 0:
                raise CheckFailure("test_failure", "Expected intentional assertion failed; raw probe is nonzero")
            raise CheckFailure("control_mismatch", "Intentional failure did not fail in the expected way")
        if set(identities) != EXPECTED_TESTS:
            raise CheckFailure("discovery_mismatch", "The normal fixture did not execute exactly the two expected tests")
        for case in cases:
            if case.get("status") != "pass" or int(case.get("assertions", "0")) <= 0:
                raise CheckFailure("test_failure", "A testcase failed, was skipped, or executed no assertions")
        if any(report.findall(f".//{tag}") for tag in ("failure", "error", "skipped")):
            raise CheckFailure("test_failure", "JUnit contains a failed, errored or skipped testcase")
        self.require_success(record)

    def run_suites(self, manifest: Path, suites: list[dict], case_filter: str | None = None) -> None:
        self.report["suites_manifest"] = {"file": manifest.name, "suite_count": len(suites)}
        results = self.report.setdefault("suites", [])
        for suite in suites:
            name, scripts = suite["id"], suite["scripts"]
            for script in scripts:
                if not (self.project / script).is_file():
                    raise CheckFailure("suite_missing_script", f"Suite {name}: {script} does not exist")
            xml_path = self.output / f"suite-{name}.xml"
            if xml_path.exists() or (self.output / f"suite-{name}.log").exists():
                raise CheckFailure("evidence_collision", f"Suite {name}: evidence files already exist")
            argv = [self.engine, "--headless", "--path", str(self.project),
                "-s", "addons/gut/gut_cmdln.gd", "-gconfig=",
                "-gtest=" + ",".join(f"res://{script}" for script in scripts),
                "-gexit", "-gdisable_colors", f"-gjunit_xml_file={xml_path.as_posix()}"]
            if case_filter is not None:
                argv.append(f"-gunit_test_name={case_filter}")
            record = self.command(f"suite-{name}", argv, LOCK["timeouts_seconds"]["tests"])
            entry = {"id": name, "scripts": scripts, "log": record["log"], "junit": xml_path.name,
                     "exit_code": record["exit_code"]}
            results.append(entry)
            if record["timed_out"]:
                raise CheckFailure("timeout", f"Suite {name} did not finish before its deadline")
            try:
                report = ET.parse(xml_path).getroot()
                cases = report.findall(".//testcase")
                declared_count = int(report.attrib["tests"])
            except (OSError, ET.ParseError, KeyError, ValueError) as error:
                raise CheckFailure("invalid_report", f"Suite {name}: no fresh valid JUnit report") from error
            identities = [(case.get("classname"), case.get("name")) for case in cases]
            entry.update(declared_tests=declared_count, executed_tests=len(cases),
                         testcases=[list(identity) for identity in identities],
                         statuses=[case.get("status") for case in cases])
            if declared_count != len(cases) or len(set(identities)) != len(cases):
                raise CheckFailure("discovery_mismatch", f"Suite {name}: JUnit count/identity mismatch")
            if declared_count == 0:
                raise CheckFailure("zero_tests", f"Suite {name}: GUT discovered zero tests")
            # GUT reports an inner test class as "<script>.<InnerClass>"; map it back to its listed script.
            owners = {str(classname): next((script for script in scripts
                      if classname == script or (str(classname).startswith(script + ".") and
                      INNER_CLASS.fullmatch(str(classname)[len(script) + 1:]))), None)
                      for classname, _ in identities}
            unlisted = sorted(name_ for name_, owner in owners.items() if owner is None)
            if unlisted:
                raise CheckFailure("discovery_mismatch", f"Suite {name}: testcases from unlisted scripts {unlisted}")
            executed = set(owners.values())
            absent = [script for script in scripts if script not in executed]
            if absent:
                raise CheckFailure("suite_missing_script", f"Suite {name}: listed scripts produced no tests: {absent}")
            for case in cases:
                if case.get("status") != "pass" or int(case.get("assertions", "0")) <= 0:
                    raise CheckFailure("test_failure", f"Suite {name}: a testcase failed, was skipped, or asserted nothing")
            if any(report.findall(f".//{tag}") for tag in ("failure", "error", "skipped")):
                raise CheckFailure("test_failure", f"Suite {name}: JUnit contains a failed, errored or skipped testcase")
            self.require_success(record)
            required = {(classname, case) for classname, cases in suite.get("required_cases", {}).items()
                        for case in cases}
            missing = sorted(required.difference(identities))
            if missing:
                entry["missing_required_cases"] = missing
                raise CheckFailure("suite_missing_case", f"Suite {name}: required cases did not execute: {missing}")
            self.report["acceptance"][f"SUITE-{name}"] = "PASS"

    def smoke(self, rendered: bool = False) -> None:
        if rendered and platform.system() != "Windows":
            raise CheckFailure("unsupported_target", "Rendered acceptance must run on the target Windows laptop")
        argv = [self.engine, "--path", str(self.project)]
        if not rendered:
            argv.append("--headless")
        argv += ["res://tests/scenarios/F00/bootstrap_smoke.tscn", "--", f"--smoke-seconds={5 if rendered else 0.25}"]
        record = self.command("rendered-smoke" if rendered else "headless-smoke", argv,
                              LOCK["timeouts_seconds"]["smoke"])
        self.require_success(record)
        output = self.text(record)
        if "F00_SMOKE_READY\n" not in output or "F00_SMOKE_COMPLETE elapsed_seconds=" not in output:
            raise CheckFailure("missing_smoke_marker", "Scene did not report both startup and its own bounded exit")
        lines = [line.removeprefix("F00_ENVIRONMENT ") for line in output.splitlines()
                 if line.startswith("F00_ENVIRONMENT ")]
        if len(lines) != 1:
            raise CheckFailure("missing_environment", "Scene did not report one startup environment")
        environment = json.loads(lines[0])
        record["scene_environment"] = environment
        if environment["active_rendering_method"] != "gl_compatibility":
            raise CheckFailure("wrong_renderer", "Active renderer differs from the approved Compatibility pin")
        if rendered and environment["display_server"].lower() == "headless":
            raise CheckFailure("headless_display", "Rendered check used a headless display")
        self.report["acceptance"]["F00-AC04" if rendered else "F00-AC03"] = "BLOCKED" if rendered else "PASS"
        if rendered:
            self.report["visual_observation"] = "REQUIRED: attach human observation/screenshot and laptop/driver details"

    def mvp_smoke(self) -> None:
        record = self.command("mvp-launch-smoke", [self.engine, "--headless", "--path", str(self.project),
            "res://tests/scenarios/F14/mvp_launch_smoke.tscn"], LOCK["timeouts_seconds"]["smoke"])
        self.require_success(record)
        if "F14_MVP_LAUNCH_READY classes=warrior,mage area=area_01" not in self.text(record):
            raise CheckFailure("missing_mvp_smoke_marker", "Normal MVP menu did not report its bounded launch marker")
        self.report["acceptance"]["F14-AC01"] = "PASS"

    def w2_product_launch_smoke(self) -> None:
        # Run the configured entry without a scene, script, or game-mode argument.
        root = self.isolated_user_root
        if root is None or not root.resolve().is_relative_to(self.output / "userdata") or not re.fullmatch(
                r"void-rebirth-test-[0-9a-f]{12}", root.name):
            raise CheckFailure("save_isolation", "W2 product smoke requires the allocated test user directory")
        entry_suite = next((row for row in self.report.get("suites", []) if W1_ENTRY_SCRIPT in row["scripts"]), None)
        if entry_suite is None:
            # The established GUT guard independently attests the in-engine user:// path.
            self.report["acceptance"][W2_ENTRY_ACCEPTANCE] = "NOT_RUN"
            return
        entry_rows = [row for row in self.report["suites"]
                      if {W1_ENTRY_SCRIPT, *W1_ENTRY_PARTS}.intersection(row["scripts"])]
        if any(self.report["acceptance"].get(f"SUITE-{row['id']}") != "PASS" for row in entry_rows):
            raise CheckFailure("save_isolation", "The isolated W1 entry guard suite did not pass")
        suite_lines = (self.output / entry_suite["log"]).read_text(encoding="utf-8", errors="replace").splitlines()
        if f"W1_ISOLATED_USER_ROOT {root.as_posix()}" not in suite_lines:
            raise CheckFailure("save_isolation", "Godot did not confirm the exact scratch path used by the entry tests")

        def profile_hashes(directory: str) -> dict[str, str]:
            folder = root / directory
            if folder.is_symlink() or not folder.resolve().is_relative_to(root.resolve()):
                raise CheckFailure("save_isolation", f"Profile directory escapes the disposable root: {directory}")
            hashes = {}
            for path in sorted(folder.glob("profile*")):
                if path.is_symlink() or not path.is_file():
                    raise CheckFailure("save_isolation", f"Unexpected profile entry in {directory}: {path.name}")
                hashes[path.name] = sha256(path)
            return hashes

        if any(profile_hashes(directory) for directory in (*LEGACY_SAVE_DIRS, W2_PRODUCT_SAVE_DIR)):
            raise CheckFailure("save_isolation", "W2 product smoke requires fresh disposable profile directories")

        # Valid, distinguishable old envelopes. Different byte shapes for each
        # primary/backup expose a replacement, rotation, archive, or temp file.
        legacy_v1 = {"save_version": 1, "last_character_id": "", "characters": {}}
        legacy_v2 = {"save_version": 2, "profile_id": "smoke_legacy",
                     "next_character_counter": 1, "next_item_counter": 1, "last_character_id": "",
                     "characters": {}, "item_instances": {}, "shared_stash": [],
                     "settings": {"progression_units": "points_x100", "first_loot_policy": "w1_first_valid_pick_v1",
                                  "wallet_schema": "gold_cogs_u53_v1"}}
        for index, directory in enumerate(LEGACY_SAVE_DIRS):
            folder = root / directory
            folder.mkdir(parents=True, exist_ok=True)
            for copy, name in enumerate(("profile.json", "profile.json.bak"), start=1):
                with (folder / name).open("x", encoding="utf-8") as stream:
                    json.dump(legacy_v1 if directory == "saves" else legacy_v2, stream)
                    stream.write("\n" * (2 * index + copy))
        expected_legacy = {directory: profile_hashes(directory) for directory in LEGACY_SAVE_DIRS}

        record = self.command("w2-product-launch-smoke", [self.engine, "--headless", "--path",
            str(self.project), "--quit-after", "20"], LOCK["timeouts_seconds"]["smoke"])
        record["verified_isolated_user"] = {"witness_log": entry_suite["log"], "actual_user_root": root.as_posix()}
        legacy_after = {directory: profile_hashes(directory) for directory in LEGACY_SAVE_DIRS}
        record["v1_sentinel"] = {"before": expected_legacy["saves"], "after": legacy_after["saves"]}
        record["legacy_profile_sentinels"] = {"before": expected_legacy, "after": legacy_after}
        if legacy_after != expected_legacy:
            raise CheckFailure("save_isolation", "W2 product entry changed files in a retired save directory")
        self.require_success(record)
        if "[PLAYTEST][LIFECYCLE] profile_ready character=char_1" not in self.text(record).splitlines():
            raise CheckFailure("missing_v101_entry_marker", "Configured entry did not ready Base char_1")
        active = profile_hashes(W2_PRODUCT_SAVE_DIR)
        if "profile.json" not in active or active.keys() - {"profile.json", "profile.json.bak"}:
            raise CheckFailure("missing_v101_profile", "W2 product entry did not leave a clean rewarded profile")
        try:
            if set(active) != {"profile.json", "profile.json.bak"}:
                raise ValueError("first boot must preserve the initial backup")
            profiles = []
            for name in ("profile.json", "profile.json.bak"):
                path = root / W2_PRODUCT_SAVE_DIR / name
                profiles.append(json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=reject_duplicate_keys))
            # Only the clock changes when the fresh Base closes cleanly.
            for initial, candidate in zip((False, True), profiles, strict=True):
                clock = candidate.pop("offline_clock")
                stamp = clock["last_seen_utc"]
                if (type(stamp) is not int or type(clock["max_seen_utc"]) is not int
                        or clock["active"] is not initial or (stamp != 0 if initial else stamp <= 0)
                        or clock != {"last_seen_utc": stamp, "max_seen_utc": stamp, "active": initial,
                                     "last_grant_id": "", "recipient": ""}):
                    raise ValueError("unexpected initial or closed clock")
            profile = profiles[0]
            if any(candidate != profile for candidate in profiles[1:]):
                raise ValueError("first-boot save copies disagree")
            row = profile["characters"]["char_1"]
            items = profile["item_instances"]
            # V101-D101 writes v9; compatibility with older reads is tested separately.
            if type(profile["save_version"]) is not int or profile["save_version"] != 9:
                raise ValueError("first-boot Base profile must be written as save version 9")
            if (row["offline"] != {"version": 1, "windows": {}, "source": ""}
                    or row["rift"] != {"runs": 0, "best_floor": 0, "start": 0, "last_floor": 0, "pending": {}}):
                raise ValueError("unexpected first-boot Farm or Rift history")
            if (profile["last_character_id"], profile["next_character_counter"],
                    set(profile["characters"]), row["class_id"], row["rank_id"], row["level"], row["exp"],
                    row["exp_reserve"], row["attempt_counter"], row["equipment"], row["first_loot_state"]) != (
                    "char_1", 2, {"char_1"}, "base", "base", 1, 0, 0, 0, {}, "eligible"):
                raise ValueError("unexpected first-boot Base profile")
            if profile["settings"]["loop_schema"] != "loop_v1" or "loop" not in row or "collection" not in row:
                raise ValueError("first-boot Base profile lacks the v4 loop records")
            if row.get("known_capstones") != []:
                raise ValueError("first-boot Base must have an empty capstone knowledge record")
            inventory = [f"item_{index}" for index in range(1, len(W2_STARTER_FAMILIES) + 1)]
            if (row["inventory"] != inventory or set(items) != set(inventory)
                    or profile["next_item_counter"] != len(inventory) + 1):
                raise ValueError("expected exactly five unequipped Base starter instances")
            discovered = {}
            for item, family in zip(inventory, W2_STARTER_FAMILIES, strict=True):
                attack_stat = "magic_atk" if family == "wand" else "physical_atk"
                discovered[f"w2_trial_v2_{family}"] = {f"bronze/{attack_stat}/flat": [20, 20]}
                if items[item] != {"instance_id": item, "template_id": f"w2_trial_v2_{family}",
                                   "quality_id": "bronze", "roll_schema_version": 2,
                                   "enhancement": 0, "spent_cogs": 0, "locked": False,
                                   "main_stats": [{"stat_id": attack_stat, "kind": "flat", "value": 20}],
                                   "affixes": []}:
                    raise ValueError(f"starter {item} is not the canonical +20 Bronze {family} row")
            if row["economy"] != {"merchant": {"serial": 0, "cycles": 0, "tokens": 0, "offers": []},
                                  "filter": False, "kills": {}, "gear": discovered, "pin": "", "title": ""}:
                raise ValueError("unexpected first-boot economy or starter discovery")
        except (OSError, ValueError, KeyError, TypeError) as error:
            raise CheckFailure("missing_v101_profile", f"W2 product entry did not persist its Base: {error}") from error
        record["v101_initial_profile"] = {"primary_sha256": active["profile.json"],
                                          "reserved_directory": W2_PRODUCT_SAVE_DIR,
                                          "character_id": "char_1", "starter_instance_ids": inventory}
        self.report["acceptance"][W2_ENTRY_ACCEPTANCE] = "PASS"


    def timeout_probe(self) -> None:
        record = self.command("timeout-fixture", [self.engine, "--headless", "--path", str(self.project),
            "-s", "tests/runner/timeout/hang.gd"], LOCK["timeouts_seconds"]["timeout_control"])
        if record["timed_out"] and "F00_TIMEOUT_ARMED" in self.text(record):
            raise CheckFailure("timeout", "Armed timeout fixture was killed and reaped")
        raise CheckFailure("control_mismatch", "Timeout fixture did not arm and time out as expected")

    def w1_entry_registration_control(self) -> None:
        # Loads the default manifest itself, so a sharded run's control lane checks it too.
        suites = load_suites(SUITES_MANIFEST)
        for index, script in enumerate((W1_ENTRY_SCRIPT, *W1_ENTRY_PARTS)):
            reduced = []
            for suite in suites:
                scripts = [name for name in suite["scripts"] if name != script]
                if scripts:
                    required = {name: cases for name, cases in suite.get("required_cases", {}).items()
                                if name != script}
                    reduced.append({"id": suite["id"], "scripts": scripts, "required_cases": required})
            manifest = self.output / f"w1-entry-missing-{index}.json"
            manifest.write_text(json.dumps({"schema_version": 1, "suites": reduced}), encoding="utf-8")
            try:
                load_suites(manifest, require_w1_entry=True)
            except CheckFailure as error:
                if error.kind == "invalid_manifest" and script in str(error):
                    continue
            raise CheckFailure("control_mismatch", f"A manifest without {script} was not rejected")
        self.report["acceptance"]["W1-ENTRY-REGISTRATION"] = "PASS"

    def controls(self) -> None:
        self.w1_entry_registration_control()
        controls = [("intentional-failure", "test_failure", self.engine),
                    ("zero-tests", "zero_tests", self.engine),
                    ("timeout", "timeout", self.engine),
                    ("missing-engine", "missing_engine", str(self.output / "nonexistent-godot")),
                    ("wrong-engine", "wrong_version", sys.executable),
                    ("suite-mismatch", "suite_missing_script", self.engine),
                    ("suite-missing-case", "suite_missing_case", self.engine)]
        results = []
        for label, expected, engine in controls:
            child_output = self.output / f"control-{label}"
            probe = "preflight" if label.endswith("engine") else label
            record = self.command(f"control-{label}", [sys.executable, str(Path(__file__).resolve()),
                "--godot", engine, "--probe", probe, "--output", str(child_output)], 180)
            try:
                child = json.loads((child_output / "result.json").read_text(encoding="utf-8"))
            except (OSError, ValueError) as error:
                raise CheckFailure("control_mismatch", f"{label} did not produce failure evidence") from error
            if record["timed_out"] or record["exit_code"] == 0 or child.get("failure_kind") != expected:
                raise CheckFailure("control_mismatch", f"{label} did not reject the intended fault")
            if label == "suite-mismatch":
                ran = (child.get("suites") or [{}])[0]
                if ran.get("executed_tests") != 1 or ran.get("exit_code") != 0:
                    raise CheckFailure("control_mismatch", "suite-mismatch did not reach GUT; it proves nothing")
            if label == "suite-missing-case":
                ran = (child.get("suites") or [{}])[0]
                if (ran.get("testcases") != [[REQUIRED_CASE_SCRIPT, REMAINING_CASE]]
                        or ran.get("exit_code") != 0
                        or ran.get("missing_required_cases") != [[REQUIRED_CASE_SCRIPT, OMITTED_CASE]]):
                    raise CheckFailure("control_mismatch", "suite-missing-case did not execute only the passing sibling")
            results.append({"control": label, "detector_verdict": "PASS", "probe_exit": record["exit_code"],
                            "failure_kind": child["failure_kind"], "evidence": f"{child_output.name}/result.json"})
        self.report["negative_controls"] = results
        self.report["acceptance"]["F00-AC02"] = "PASS"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", help="Explicit engine path; invalid choices never fall back")
    parser.add_argument("--rendered", action="store_true", help="Target Windows smoke, followed by human observation")
    parser.add_argument("--output", help="New evidence directory; must not already exist")
    parser.add_argument("--probe", choices=["preflight", "intentional-failure", "zero-tests", "timeout",
                                            "suite-mismatch", "suite-missing-case"],
                        help="Diagnostic control; intentional faults must return nonzero")
    parser.add_argument("--suites", help="Alternate suite manifest (default tools/bootstrap/suites.json)")
    args = parser.parse_args()
    if args.suites and (args.rendered or args.probe):
        parser.error("--suites only applies to the default headless check")
    if args.rendered and args.probe:
        parser.error("--rendered and --probe cannot be combined")
    output = Path(args.output) if args.output else ROOT / "artifacts" / "bootstrap" / (
        datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ-") + uuid.uuid4().hex[:8])
    # Evidence beneath an arbitrary project subfolder would recursively copy itself.
    if output.resolve().is_relative_to(ROOT) and not output.resolve().is_relative_to(ROOT / "artifacts"):
        parser.error("Evidence inside the repository must be beneath artifacts/")
    try:
        run = Run(output)
    except (OSError, subprocess.SubprocessError) as error:
        print(f"Cannot create fresh evidence: {error}", file=sys.stderr)
        return 1
    run.report["mode"] = args.probe or ("rendered" if args.rendered else "headless-suite")
    exit_code = 0
    try:
        run.preflight(args.godot)
        if args.probe is None and not args.rendered:
            foundation = run.command("foundation-static", [sys.executable, str(ROOT / "tools/release/check_foundation.py")], 60)
            run.require_success(foundation)
            run.report["acceptance"]["FOUNDATION-STATIC"] = "PASS"
            release_policy = run.command("release-policy", [sys.executable, str(ROOT / "tools/release/test_build_windows.py")], 60)
            run.require_success(release_policy)
        manifest = MISMATCH_MANIFEST if args.probe == "suite-mismatch" else Path(args.suites or SUITES_MANIFEST)
        suite_probes = ("suite-mismatch", "suite-missing-case")
        suites = load_suites(manifest) if args.probe in (None, *suite_probes) and not args.rendered else []
        if args.probe != "preflight":
            run.clean_import()
            if args.probe == "timeout":
                run.timeout_probe()
            elif args.probe == "suite-mismatch":
                run.run_suites(manifest, suites)
                raise CheckFailure("control_mismatch", "Mismatched suite manifest was accepted")
            elif args.probe == "suite-missing-case":
                canonical = [suite for suite in suites if suite["id"] == REQUIRED_CASE_SUITE]
                run.run_suites(manifest, canonical, case_filter=REMAINING_CASE)
                raise CheckFailure("control_mismatch", "A suite without the required case was accepted")
            elif args.probe:
                run.gut(args.probe)
            elif args.rendered:
                run.smoke(rendered=True)
            else:
                run.gut()
                run.run_suites(manifest, suites)
                run.smoke()
                run.mvp_smoke()
                run.w2_product_launch_smoke()
                run.controls()
        run.report["automation_verdict"] = "PASS"
    except (CheckFailure, OSError, ValueError, subprocess.SubprocessError) as error:
        exit_code = 1
        run.report.update(automation_verdict="FAIL", failure_kind=getattr(error, "kind", "execution_error"),
                          failure_message=str(error))
    run.report["feature_verdict"] = "BLOCKED"
    run.report["acceptance"].setdefault("F00-AC04", "NOT_RUN")
    run.report["feature_blocker"] = "Target Windows visual evidence and independent criterion-level verification required"
    run.report["exit_code"] = exit_code
    (run.output / "result.json").write_text(json.dumps(run.report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"automation_verdict": run.report["automation_verdict"], "exit_code": exit_code,
                      "evidence": str(run.output / "result.json"),
                      "failure": run.report.get("failure_message"), "feature_verdict": "BLOCKED"}))
    return exit_code


if __name__ == "__main__":
    raise SystemExit(main())
