"""Create/remove isolated worktrees for Orchestrator role agents (standard library only).

Usage (from the main checkout):
  python .claude/skills/orchestrate/scripts/worktree.py dev    <task-id> <base-sha>
  python .claude/skills/orchestrate/scripts/worktree.py art    <task-id> <base-sha>
  python .claude/skills/orchestrate/scripts/worktree.py check  <task-id> <sha>
  python .claude/skills/orchestrate/scripts/worktree.py remove <path>

Prints one JSON line: {"path": ..., "branch": ..., "sha": ..., "engine": ...}.
"""

from __future__ import annotations

import json
from pathlib import Path
import subprocess
import sys

MAIN = Path(__file__).resolve().parents[4]
ROOT = MAIN.parent / f"{MAIN.name}-wt"
ENGINE = MAIN / ".tools" / "godot" / "Godot_v4.7.2-stable_win64_console.exe"
GUT_ARCHIVE = MAIN / ".tools" / "cache" / "gut-v9.7.1.zip"


def git(*args: str, cwd: Path = MAIN) -> str:
    return subprocess.run(["git", *args], cwd=cwd, check=True, capture_output=True, text=True).stdout.strip()


def install_gut(path: Path) -> None:
    if not GUT_ARCHIVE.is_file():
        raise SystemExit(f"Missing verified GUT archive {GUT_ARCHIVE}; run tools/bootstrap/setup.py in the main checkout")
    subprocess.run([sys.executable, "tools/bootstrap/setup.py", "--gut-archive", str(GUT_ARCHIVE)],
                   cwd=path, check=True, capture_output=True, text=True)


def create(kind: str, task: str, sha: str) -> dict:
    sha = git("rev-parse", "--verify", f"{sha}^{{commit}}")
    if kind == "check":
        path = ROOT / f"check-{task}-{sha[:7]}"
        git("worktree", "add", "--detach", str(path), sha)
        branch = None
    else:
        path = ROOT / f"{kind}-{task}"
        branch = f"task/{task}"
        if git("branch", "--list", branch):
            git("worktree", "add", str(path), branch)
        else:
            git("worktree", "add", "-b", branch, str(path), sha)
    install_gut(path)
    return {"path": str(path), "branch": branch, "sha": git("rev-parse", "HEAD", cwd=path),
            "engine": str(ENGINE), "engine_present": ENGINE.is_file()}


def remove(path: str) -> dict:
    target = Path(path).resolve()
    if ROOT.resolve() not in target.parents:
        raise SystemExit(f"Refusing to remove a path outside {ROOT}")
    git("worktree", "remove", "--force", str(target))
    return {"removed": str(target)}


def main(argv: list[str]) -> int:
    if len(argv) >= 2 and argv[0] == "remove":
        print(json.dumps(remove(argv[1])))
        return 0
    if len(argv) != 3 or argv[0] not in {"dev", "art", "check"}:
        print(__doc__, file=sys.stderr)
        return 2
    ROOT.mkdir(exist_ok=True)
    print(json.dumps(create(*argv)))
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
