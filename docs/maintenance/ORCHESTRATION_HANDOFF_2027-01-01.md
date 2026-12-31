# Orchestration handoff, 2027-01-01 (local session)

The owner asked for this handoff and will continue in a new thread. All subagents from the old thread are finished or stopped.

## 1. Owner instructions (still in force)

- **Commit only. Do not push.** Nothing from this session is on the remote (checked with `git ls-remote` over HTTPS; remote `main` is `ad9e1855`).
- Playtesting on the owner's Windows machine is allowed.
- Reply to the owner in Vietnamese. Write repository docs in English.
- The main session is the orchestrator: delegate to subagents, then integrate.
- **Test cost (see section 2). Apply this before starting any new development.**

## 2. Test cost: stop rerunning the full gate for small changes

The owner's complaint: every lane reruns smoke and the full gate, so little time is left to build features. A two-line fix must not cost the same as a large feature. Full and smoke runs are for large features.

Measured on 2026-12-31 while up to four agents ran Godot at once, so the figures are inflated:

| Run | Time |
|---|---|
| `check.py` with **one** suite | 532 s of steps, of which the five negative controls were 405 s |
| `check.py` with 11 focused suites | 969 s |
| Full manifest, stopped by a suite timeout after 79 suites | 17.8 min |
| 13 more suites afterwards | about 7.4 min (about 40 suites still never ran) |
| Narrow red/green runs | 1.9 to 3.4 min |

Estimate, not measured: one complete local pass is about 30 minutes or more. Under the current lifecycle (developer full run, tester full run, review, and both invalidated by any new SHA), a two-line fix costs about an hour of machine time per round, and three fix rounds cost about three hours.

**Policy to apply (owner direction, 2027-01-01):**

1. **Every edit:** run only the affected GUT suite, directly through `addons/gut/gut_cmdln.gd` (arguments at `tools/bootstrap/check.py:278-280`) on an already imported project. No `check.py`, no negative controls, no smoke.
2. **Before committing a slice:** affected suites and their neighbours, once.
3. **Large feature, once, before integration into `main`:** full `check.py` including smoke. Developer and tester do not both run it.
4. **Negative controls:** only when the runner, CI or toolchain changes.
5. **Small fix after review:** rerun the failed tests only; the reviewer reads only the fix diff.
6. Do not run several heavy Godot jobs at once.

This conflicts with the wording in `docs/REVIEW_HANDOFF.md` (task lifecycle) and `.claude/skills/{develop,verify}/SKILL.md`. **Proposed first task (not done):** update them to the tiers above, and put the tier in each subagent assignment. Also propose a `check.py` flag that skips the negative controls (does not exist today).

## 3. Lanes

| Lane | Branch / SHA | State |
|---|---|---|
| Idle M2.1 five-slot roster | `task/idle-m21-roster`, HEAD still `ad9e1855` | **Uncommitted, not reviewed** |
| Compact armor preflight and pilot | `task/r01-compact-preflight` `b1db1cf4` | Waiting for owner decision |
| VFX Bolt Burst r01 vs r02 | `task/vfx-t3-crossbow-review` `ab3c1513` | Waiting for owner decision |
| Idle M1 Windows playtest | tested `ad9e1855` | Done, three minor defects open |

Worktrees are in `D:/stu/repo/void-rebirth-wt/`: `dev-idle-m21-roster`, `dev-r01-compact-preflight`, `dev-vfx-t3-crossbow-review`, `check-m1-playtest-ad9e185555c1`, `review-r01-compact-preflight-55c470dbfe9d`, `handoff-2027-01-01`. Evidence is in `D:/stu/void-rebirth-evidence/2026-12-31/`. Nothing was integrated.

### 3.1 Idle M2.1 (the developer was stopped before reporting)

- Scope: M2.1 in `docs/superpowers/plans/2026-12-30-idle-production-plan.md`, approved 2026-12-31. No save-schema change.
- Changes: 9 tracked files (+142/-18) under `game/` plus `tools/bootstrap/suites.json`, and untracked `tests/{unit,integration}/V101_IDLE_M21/` (15 test functions). Tracked diff backup: `D:/stu/void-rebirth-evidence/2026-12-31/idle-m21-wip.patch` (does not contain the untracked tests).
- `V101_IDLE_M21` passed 15/15 in run `fix-1`.
- `V101_W2_ORDINARY_REWARD_PIPELINE` failed in `full-1` and `fix-1` (Tab focus did not reach `StartRun` with the new slot buttons) and passed 11/11 in `full-2`.
- `V101_LOOP_DIRECTOR_LIVE` hits the 120 s suite timeout on the base too, so M2.1 did not cause it on the evidence of `director-base`. Split into five parts, its 54 tests passed.
- **NOT_RUN:** a complete full pass on the final working tree (about 40 of 132 suites never ran), Tester, Reviewer, native UI check. Which M2.1 checkboxes are covered has not been confirmed: check them against the plan before committing.

### 3.2 Compact armor

The owner chose compact (83 px) on 2026-12-31. That covers measurement and design, not runtime code.

- 26.3% of poses the live game can show are out of reach for the compact shoulder with the stock wrist (most of them death).
- The rendered pilot recommends **not** approving compact as drawn: the R04 leg rule makes ready and contact look like a deep squat and run look like kneeling.
- In area_01 at 1920x1080 the idle figure is 80 px today and 66 px compact, not 83.
- `55c470db` was reviewed: two claim errors in `DESIGN.md`, fixed in `b1db1cf4`, **not re-reviewed**.
- Sheets: `docs/visual/reviews/main-character-r01/compact_b/pilot/` on that branch.

**Owner decision open:** (1) one more round with a new hip and knee rule that keeps feet on the stock path (proposal; the old orchestrator recommended this), or (2) armor at stock height.

### 3.3 VFX

Recommendation: keep r01. r02 is weaker at contact and fade, nearly invisible on fade with Reduced Effects, amber blends into the golems' cracks, and it has no flight frames. Stills only; no independent review. **Owner decision open:** keep r01, or ask for an amber revision with flight frames. The branch sits on top of `art/tier3-skill-reserve-2026-12-31` (`99b3e16b`).

### 3.4 M1 playtest

All M1 behaviours passed in a scripted run with injected input (not a human playtest). Open defects, to fix after M2.1 because they share files:

1. VI dashboard button reads "về trình đơn": caption key mismatch, probably `game/presentation/hud/simulation_dashboard.gd:127` against `game/presentation/ui/shared/vietnamese.gd:185`.
2. Dashboard "Character" shows `char_1` (`simulation_dashboard.gd:249`).
3. Kill streak label hidden behind the Auto farm panel (cosmetic; not checked whether it predates M1).

A QA save folder remains at `%APPDATA%/void-rebirth-m1-playtest-ad9e1855-r1/`; the owner can delete it.

## 4. Roadmap position

- W0 to W24 are on `main` (merged, which is not the same as every acceptance criterion met). W18 qualification and the W24 performance measurement are open. W25 exists only as a draft on `plan/w22-w25-roadmap`. No W26 to W29 milestones were found; "W29" and "W30" in enemy docs are combat waves.
- Next: M2.1 finish, M2.2, M3, M4 (fold W18 and performance debt into M4).
- Docs sync pending: `AGENTS.md` (still names `develop/v1.0.1`), `docs/maintenance/FINAL_STATUS.md`, `docs/ROADMAP.md` (M1 note sits on `docs/idle-m1-checkpoint`).

## 5. Environment notes

- `origin` uses SSH and this machine has no key. Fetch with `git -c url.https://github.com/.insteadOf=git@github.com: fetch --all`.
- `gh` is not installed. Main Character CI artifacts expire **2027-01-14** (IDs in `docs/maintenance/DOT_MAIN_CHARACTER_R01_HANDOFF_2026-12-31.md` on `work/main-character-r01`); the owner can download them from the web.
- The global hook `C:/GitHooks/commit-msg` removes every `Co-Authored-By` line, including the required `Co-Authored-By: Bifrost <bifrost@upheads.no>`. Do not bypass hooks; the owner can change the hook.
- Engine: `.tools/godot/Godot_v4.8-stable_win64_console.exe` in the main checkout. Copy `addons/gut/` into new worktrees.
- Isolate every Godot run with both a unique `override.cfg` user-dir name **and** a redirected `APPDATA`; `--import` can otherwise create folders under the real user directory. Some early runs on 2026-12-31 were not redirected.
- About 29 old worktrees are dirty and were not inspected. Do not delete them without the owner's approval.
