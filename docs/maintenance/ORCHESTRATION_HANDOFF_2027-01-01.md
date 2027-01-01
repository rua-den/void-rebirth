# Orchestration handoff, 2027-01-01 11:40 (local session)

The owner will continue in a new thread. All subagents, gates and scheduled jobs from the old thread are finished. This replaces the earlier handoff of the same name (it is in git history).

## 1. Owner instructions (in force)

- Commit. Verify, then merge into local `main`. **Never push**: the owner pushes, and pushes only `main`, so anything that should go up must be in `main`.
- Reply to the owner in Vietnamese. Write repository docs in English.
- The main session is the orchestrator: delegate to subagents, then integrate. Decide open details with the Advisor agent; do not ask the owner for them.
- Test tiers (`docs/REVIEW_HANDOFF.md`): affected suites per edit, one full gate per large feature before `main`. A small fix reruns only what failed plus the affected suites.
- Usage limits: at 98% of the 5-hour limit, pause and resume after the reset. At 80% of the 7-day limit, stop.
- Playtesting on the owner's Windows machine is allowed.
- Not authorized: release, tags, art promotion, deleting branches or worktrees.

## 2. State

- Local `main` is clean and ahead of `origin/main` (`9622ab69`, the Rank II/III planning commit), which it fully contains. **The whole Rank II/III implementation is not on the remote yet.**
- **The goal is reached:** the game plays through Rank II (cap 150) and Rank III (cap 200), with 3 and 4 class slots, Tier IV and V gear, and weapon actives that evolve at mastery 40 and 80. Plan and delegated decisions V101-D88 to D105: `docs/v1.0.1/RANK_II_III_PLAN.md`.
- Also merged: idle M2.1 (five-slot roster), the three M1 playtest defects, save version 9 (keeps `profile.v8.json`).
- No new goal is set.

## 3. Verification

| Check | SHA | Result |
|---|---|---|
| Full gate (140 suite runs), smoke, 7 negative controls | `18473d90` | PASS |
| After the last review fix (shorter rank-up notice): `V101_RANK23_PLAY` 23/23, `V14` 57/57 | `1a092923` | PASS |

Commits after `1a092923` are merges and docs only. **NOT_RUN:** rendered gate (F00-AC04), owner playtest, iGPU, 1920x1080 for the newest screens. Evidence: `D:/stu/void-rebirth-evidence/2027-01-01/`.

## 4. Open for the owner

**Waiting for a decision (branches not merged)**

- Compact armor, `task/r01-compact-preflight` `b1db1cf4`: the rendered pilot recommends not approving compact as drawn. Either one more round with a new hip and knee rule that keeps feet on the stock path (recommended), or armor at stock height. The last doc fix was not re-reviewed. Sheets: `docs/visual/reviews/main-character-r01/compact_b/pilot/` on that branch.
- VFX Bolt Burst, `task/vfx-t3-crossbow-review` `ab3c1513`: keep r01 (recommended), or ask for an amber revision with flight frames. The branch sits on `art/tier3-skill-reserve-2026-12-31`, so merging it would also bring unapproved art.

**Balance and feel (kept as is)**

- With gear that only just meets Gear Score G3, Warrior and Assassin die at Rift floors 15 to 18, before the floor 20 that Rank III asks for.
- A freshly promoted Lv.80 character with no points placed dies in 5 to 8 seconds.
- Lv.80 to 150 takes about 19.5 hours in the simulation (17 to 22 by class).
- The Area 08 first-clear chest and merchant still give Tier III at Rank II and III.
- Loot, XP and damage text overlap in busy combat.
- Each new character's starters and first-salvage milestone give 25 Gold and 5 Cogs without combat.

## 5. Running it

- Playtest fixtures (mockup data): `godot --headless --path . -s tests/support/make_rank_fixture.gd -- lv80_ready` (also `lv79`, `lv149`, `lv150_ready`). It refuses to overwrite an existing save, so move the real save aside first.
- Engine: `.tools/godot/Godot_v4.8-stable_win64_console.exe`. Copy `addons/gut/` into new worktrees (as a folder, not loose files).
- Isolate test runs with a unique `override.cfg` user-dir name and a redirected `APPDATA`. Do not run several heavy Godot jobs at once.
- `V101_LOOP_DIRECTOR_LIVE` exceeds the 120 s suite timeout on this machine. Full gates use a split manifest (one suite per script): `D:/stu/void-rebirth-evidence/2027-01-01/rank23-polish-gate/suites_full.json`, passed with `check.py --suites`. A full gate takes about 40 to 60 minutes.
- `V101_LOOP_WARRIOR` `test_skill_command` compares a whole character dictionary, so a new snapshot field must be added to its expected value.
- The global hook `C:/GitHooks/commit-msg` removes `Co-Authored-By` lines, including the Bifrost one. Do not bypass hooks.
- Usage guard: `artifacts/orchestrator/limit_guard.py` (not in git), wired in `.claude/settings.local.json`. It works in new sessions; a scheduled resume job only lives while its session is open.
- `origin` uses SSH and this machine has no key; fetch over HTTPS.

## 6. Still open, outside the finished goal

- Roadmap: idle M2.2, M3, M4; W18 qualification and the W24 performance measurement. Confirm with the owner before starting.
- Docs sync: `AGENTS.md` still names `develop/v1.0.1` as the working branch; `docs/maintenance/FINAL_STATUS.md` and `docs/ROADMAP.md` are behind.
- Main Character CI artifacts expire **2027-01-14** (IDs in `docs/maintenance/DOT_MAIN_CHARACTER_R01_HANDOFF_2026-12-31.md` on `work/main-character-r01`).
- Review nits left: duplicated evolved-field list, stale `RANK_1_SLOTS`, unused `wide` field in the next-goal toast model.
- Old worktrees under `D:/stu/repo/void-rebirth-wt/` still hold uncommitted Godot-generated `.uid` and `.import` files (all those paths are tracked in `main`) and one tester `project.godot` rewrite. Nothing there needs committing. Four old `worktree-agent-*` branches from 2026-12-19 are not in `main`.
- A QA save folder remains at `%APPDATA%/void-rebirth-m1-playtest-ad9e1855-r1/`; the owner can delete it.
