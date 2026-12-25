# Owner playtest status · 25 December 2026

[Wave 5](../v1.0.1/W5_PLAYTEST.md) adds 18 class skills, critical hits, weapon effects and a kill streak counter to the historical checkpoints below. This checkout includes an optional [R01 visual trial](../visual/reviews/r01-wave1/README.md). Stock actors remain the default. Launch with `-- --r01-actor-art` to preview Kane and eight enemy skins. The enemy skins use still poses. Sound and effects preferences are stored separately from character progress.

| Revision | Scope |
|---|---|
| [`main` at `340e2dbf`](https://github.com/rua-den/void-rebirth/commit/340e2dbf4e319b317678a2fdca4bea711e5fadf6) | Base and Rank I combat in Areas 01–03, Warrior and Brawler class skills, skill respec, and the merged combat effects and impact feedback. |
| [`plan/w5-staging` at `663b6f49`](https://github.com/rua-den/void-rebirth/commit/663b6f4946877a2dfc23cea36d56e859cfa83832) | Staged sound preferences and a Reduced Effects option, with full effects enabled by default. The staged VFX updates also move damage numbers above health bars and dim player ground effects during enemy warnings. |
| [Wave 5 plan](https://github.com/rua-den/void-rebirth/blob/663b6f4946877a2dfc23cea36d56e859cfa83832/docs/v1.0.1/W3_WAVE5_PLAN.md) | The planned gameplay work covers 18 class skills for Wizard, Archer and Assassin, critical hits, weapon-active effects and a kill streak display. Those gameplay features are pending at the recorded staging revision. |

The [bootstrap run for `340e2dbf`](https://github.com/rua-den/void-rebirth/actions/runs/51620124637) completed successfully. The physical Windows iGPU check and fresh human 1× pacing run need their own evidence for the build under test. Public release remains on hold.

## Live play in Wave 5

- **Progression.** Clear the Hollow Warden in Area 01 and continue through Areas 02–03. Level 30 plus a durable Quarry Colossus clear unlocks one permanent Rank I profession choice. Earlier saves with durable Warden Foundation credit retain that credit.
- **Rank I.** All five professions can fight in Areas 01–03 and spend eligible points on live skills where available. Warrior has seven live class-skill definitions and Brawler has four. Use **Skill Tree** to learn and rank up live skills and assign up to two class actives. The skill respec costs Gold and refunds spent skill points. Archer and Wizard each have seven live skills. Assassin has four. Level 31 unlocks the first active choices, level 40 opens passives and level 50 opens advanced actives subject to branch investment.
- **Loot and the Pack.** With a full Pack, eligible drops wait on the arena floor. Click a drop or use **Pick Up All** to take what fits. Salvage is available during a run. Bronze salvages in one click, and higher qualities ask for confirmation. The floor has its own capacity, and a return to the menu clears it.
- **Saves.** F5 and standalone launch use `user://saves_v101/w2_reward_playtest/`. The W1 profile remains in `user://saves_v101/`. Back up the playtest save folder before switching revisions. An older build can archive a profile that already has learned Rank I skills. See the [save recovery notes in the handoff](ORCHESTRATION_HANDOFF.md#w3-wave-3-integrated-2026-12-24-start-here).

## Start on Windows

Use the exact playtest revision you intend to verify. These commands prepare a separate checkout of the current main branch.

```powershell
git clone https://github.com/rua-den/void-rebirth.git D:/stu/void-owner-playtest
Set-Location D:/stu/void-owner-playtest
git switch --detach origin/main
git rev-parse HEAD
python tools/bootstrap/setup.py --engine
$engine = '.\.tools\godot\Godot_v4.8-stable_win64.exe'
& $engine --headless --editor --path . --import
& $engine --path .
```

For a packaged build, check the source SHA on the export receipt and extract the entire ZIP into its own folder before launching `VOID-REBIRTH.exe`. On a new profile, use **Open Pack → Equip → Start**.

## Historical W2 baseline · 20 December 2026

- **P0 stage gate: GO** at `50d728b898d9f79318f8421ef52ce41ddd6c254f`: canonical `check.py` exit 0 (63 suites, 1,428 GUT tests, 0 failures); fresh-context Reviewer GO with no code must-fix; gate-10 captures in [`docs/wiki/media/50d728b/`](../wiki/media/50d728b/README.md). Plan and per-WP status: [EXECUTION.md §13](../v1.0.1/continuous-loop/EXECUTION.md); agent-level detail and resume point: [ORCHESTRATION_HANDOFF.md](ORCHESTRATION_HANDOFF.md).
- **Delivered:** weapon active auto-casts when ready (sim-side, always on, per-family policy); Rank I skill-tree preview; attribute/family coefficients; reward batching; async wave-boundary save; HUD wallet + FPS; Rank I English strings; presentation spike and 4× catch-up fixes; UI refresh of Menu, HUD and enemies (lighter enemy drawing with crowd LOD); menu always fits the viewport. WP08 Windows export cold reopen and WP09 organic Lv.30 → Warden → Rank I commit both PASS.
- **Packaged build for owner play:** built from `20f2ea7554e4ec890c458f96937e3306eb6185e8` with `tools/release/build_windows.py`; ZIP sha256 `1f5218ea8d61c602b8e6ee6994ea598848826e89b5ecddcf2e1600ea3d3649e5`. Local copy `D:/stu/void-rebirth-final/20f2ea7/`. Normal launch reaches the W2 Base menu (smoke only).
- **Findings carried to P1 at that checkpoint:** reward transaction ~50–70 ms per kill at waves 11–14 (WP13, recorded waiver of WP03 acceptance); Pack fills to 30/30 and drops are lost, drops are Bronze Tier I weapons only, salvage only in the menu; organic Lv.30 took 218 min at 1× (D39 2–3 h needs more than Area 01); Rank I entry button enabled before the gate opens (confirm stays disabled); stale menu hint "equip a supplied Base trial weapon"; stage-gate follow-up S-4; WP12-N1.
- Physical Windows iGPU qualification was NOT_RUN at this checkpoint.
- Resume from [ORCHESTRATION_HANDOFF.md](ORCHESTRATION_HANDOFF.md) for Director and save dependencies, the separate WP03 branch and remaining owner decisions.

## Evidence

See the [audit](BRANCH_AUDIT.md), [original inventory](BRANCH_INVENTORY.csv), [integration matrix](INTEGRATION_MATRIX.md), [validation report](VALIDATION_REPORT.md), [retirement log](CLEANUP_LOG.md) and [restore procedure](RECOVERY_GUIDE.md). The owner archive uses `build-<full SHA>/` for each build and `verified/` for exact CI and remote records. Numeric CI results apply to the stated revision only.
