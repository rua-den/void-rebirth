"""Narrow static dependency checks for V1 (not a GDScript parser or runtime test)."""
from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path

from build_windows import ROOT, LAB, runtime_path

REF = re.compile(r"res://([a-zA-Z0-9_./-]+\.[a-zA-Z0-9_]+)")
ENGINE_SIDE_EFFECT = re.compile(r"\b(?:Input|DisplayServer|RenderingServer|FileAccess|DirAccess|SceneTree|Node2D|OS)\s*\.")
HOST_ACCESS = re.compile(r"\bSimulationHost\b|\.host\s*\(")
# Named global classes are a direct dependency even without a res:// import.
# Keep this bounded to V1's actual presentation/platform seam (not a full parser).
OUTWARD_CLASS_ACCESS = re.compile(
    r"\b(?:ArenaView|MvpMain|CombatPresentationBridge|PlayerRig|StickmanRig|"
    r"EnemyView|EnemyLayer|FxLayer|AudioDirector|DesktopInputAdapter|"
    r"PlaytestPerformanceSampler)\b"
)
CODE_TEXT = re.compile(r""" "(?:\\.|[^"\\])*" | '(?:\\.|[^'\\])*' | \#.*$ """, re.X)
MOVED = tuple(LAB + p for p in (
    "motion_v05/motion.gd", "motion_v05/stickman.gd",
    "motion_v07/motion_library.gd", "motion_v07/original_rig.gd",
    "equipment_v08/equipment_rig.gd", "equipment_v08/locked_motion.gd",
    "motion_v07/library.json", "equipment_v08/lock_overrides.json",
))


def inspect_source(name: str, source: str) -> list[str]:
    """Return direct forbidden edges; authored content dependencies remain legal."""
    errors: list[str] = []
    shipping = runtime_path(name)
    for line_number, line in enumerate(source.splitlines(), 1):
        if line.lstrip().startswith("#"):
            continue
        if shipping:
            code = CODE_TEXT.sub("", line)
            for ref in REF.findall(line):
                if ref.startswith((LAB, "tests/", "tools/")):
                    errors.append(f"{name}:{line_number}: runtime reference to {ref}")
                elif name.startswith(("game/domain/", "game/application/", "game/controllers/")) and ref.startswith(("game/presentation/", "game/platform/")):
                    errors.append(f"{name}:{line_number}: forbidden outward dependency {ref}")
                elif name.startswith("game/domain/") and ref.startswith(("game/application/", "game/controllers/", "game/persistence/")):
                    errors.append(f"{name}:{line_number}: domain dependency on {ref}")
            if name.startswith("game/domain/") and ENGINE_SIDE_EFFECT.search(code):
                errors.append(f"{name}:{line_number}: engine side effect in domain")
            if name.startswith("game/controllers/") and HOST_ACCESS.search(code):
                errors.append(f"{name}:{line_number}: controller receives mutable host")
            if name.startswith("game/presentation/") and HOST_ACCESS.search(code):
                errors.append(f"{name}:{line_number}: view reaches simulation host")
            if name.startswith(("game/domain/", "game/application/", "game/controllers/")) and OUTWARD_CLASS_ACCESS.search(code):
                errors.append(f"{name}:{line_number}: inner layer references presentation/platform class")
            if name.startswith("game/domain/") and HOST_ACCESS.search(code):
                errors.append(f"{name}:{line_number}: domain reaches simulation host")
        # Lab and test code may use lab assets, but must follow the promoted files.
        if name != "tools/release/check_foundation.py" and any(path in line for path in MOVED):
            errors.append(f"{name}:{line_number}: stale promoted runtime path")
    return errors


def main() -> int:
    tracked = subprocess.check_output(["git", "-C", str(ROOT), "ls-files", "-z", "--", "game", "assets", "tests", "tools", "project.godot"]).decode("utf-8").split("\0")
    errors: list[str] = []
    count = 0
    for name in tracked:
        if not name or Path(name).suffix not in {".gd", ".tscn", ".tres", ".godot", ".mjs", ".py"}:
            continue
        # The release policy tests deliberately name excluded lab fixtures.
        if name in {"tools/release/check_foundation.py", "tools/release/test_build_windows.py"}:
            continue
        path = ROOT / name
        if not path.is_file():
            errors.append(f"{name}: tracked file missing")
            continue
        count += 1
        errors.extend(inspect_source(name, path.read_text(encoding="utf-8")))
    if errors:
        print("\n".join(errors), file=sys.stderr)
        return 1
    print(f"FOUNDATION_STATIC_PASS: {count} tracked executable/resource text files")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
