#!/usr/bin/env python3
"""Create isolated Git worktrees only; no bootstrap, push or deletion."""
import argparse
import json
import re
import subprocess
from pathlib import Path


def git(root, *args):
    return subprocess.run(["git", "-C", str(root), *args], check=True,
                          capture_output=True, text=True).stdout.strip()


def create(repo, kind, task, sha):
    root = Path(git(repo, "rev-parse", "--show-toplevel")).resolve()
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_-]{0,63}", task):
        raise ValueError("Invalid task ID")
    if not re.fullmatch(r"[0-9a-f]{40}|[0-9a-f]{64}", sha):
        raise ValueError("Require exact full commit SHA")
    resolved = git(root, "rev-parse", "--verify", sha + "^{commit}")
    if resolved != sha or git(root, "status", "--porcelain"):
        raise ValueError("SHA mismatch or dirty checkout")
    base = root.parent / (root.name + "-wt")
    if base.is_symlink():
        raise ValueError("Worktree root cannot be a symlink")
    base.mkdir(exist_ok=True)
    detached = kind in ("check", "review")
    path = base / (f"{kind}-{task}-{sha[:12]}" if detached else f"{kind}-{task}")
    if path.exists() or path.is_symlink():
        raise ValueError("Worktree already exists; inspect and resume manually")
    branch = None if detached else f"task/{task}"
    if branch and git(root, "branch", "--list", branch):
        raise ValueError("Task branch exists; do not reuse implicitly")
    args = ["worktree", "add", "--detach", str(path), sha] if detached else ["worktree", "add", "-b", branch, str(path), sha]
    git(root, *args)
    if git(path, "rev-parse", "HEAD") != sha:
        raise ValueError("Unexpected worktree HEAD; inspect manually")
    return {"path": str(path), "branch": branch, "sha": sha, "bootstrap": "NOT_RUN"}


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("kind", choices=["dev", "art", "check", "review"])
    ap.add_argument("task")
    ap.add_argument("sha")
    ap.add_argument("--repo", type=Path, default=Path.cwd())
    a = ap.parse_args()
    try:
        print(json.dumps(create(a.repo, a.kind, a.task, a.sha)))
    except (ValueError, OSError, subprocess.CalledProcessError) as exc:
        ap.exit(1, f"BLOCKED: {exc}\n")
