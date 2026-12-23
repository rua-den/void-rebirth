# W2 owner playtest status · 21 December 2026

**Internal W2 checkpoint on local `dev`.** WP03b, WP05, WP07a and WP03 are integrated; the gate at `99c1d5d9579c41b473d0486e9c7bf231b1acdcb5` passed 66 suites and 1,574/1,574 tests. WP07a (pure Loop Director) and WP03 (frontal reduction, hold range) are not wired into the live game: the playable route remains Area 01 with v2 saves. Farm starts 180 ticks after boss victory and repeats after 120 ticks. Areas 02–03 are catalog entries only. WP07b owns Director delivery and WP11 owns persistence. See the [handoff](ORCHESTRATION_HANDOFF.md) for evidence and remaining work.

The historical W2 branch is [develop/v1.0.1](https://github.com/rua-den/void-rebirth/tree/develop/v1.0.1). The earlier consolidation checkpoint is `c22ca69b81e6ef7af81f325b8e9867ca9704decb`; the W2 presentation changes below build on [`a8828aae`](https://github.com/rua-den/void-rebirth/commit/a8828aae22b438f5be265db4411eba10cd1a3de2). Resolve its exact tip with `git rev-parse HEAD` and check the matching [Actions run](https://github.com/rua-den/void-rebirth/actions/workflows/bootstrap.yml?query=branch%3Adevelop%2Fv1.0.1) and export receipt before using a package. Public release, merging to main and W3 remain on hold.

## W2 baseline · 20 December 2026 — continuous-loop P0 closed

- **P0 stage gate: GO** at `50d728b898d9f79318f8421ef52ce41ddd6c254f`: canonical `check.py` exit 0 (63 suites, 1,428 GUT tests, 0 failures); fresh-context Reviewer GO with no code must-fix; gate-10 captures in [`docs/wiki/media/50d728b/`](../wiki/media/50d728b/README.md). Plan and per-WP status: [EXECUTION.md §13](../v1.0.1/continuous-loop/EXECUTION.md); agent-level detail and resume point: [ORCHESTRATION_HANDOFF.md](ORCHESTRATION_HANDOFF.md).
- **Delivered:** weapon active auto-casts when ready (sim-side, always on, per-family policy); Rank I skill-tree preview; attribute/family coefficients; reward batching; async wave-boundary save; HUD wallet + FPS; Rank I English strings; presentation spike and 4× catch-up fixes; UI refresh of Menu, HUD and enemies (lighter enemy drawing with crowd LOD); menu always fits the viewport. WP08 Windows export cold reopen and WP09 organic Lv.30 → Warden → Rank I commit both PASS.
- **Packaged build for owner play:** built from `20f2ea7554e4ec890c458f96937e3306eb6185e8` with `tools/release/build_windows.py`; ZIP sha256 `1f5218ea8d61c602b8e6ee6994ea598848826e89b5ecddcf2e1600ea3d3649e5`. Local copy `D:/stu/void-rebirth-final/20f2ea7/`. Normal launch reaches the W2 Base menu (smoke only).
- **Open / carried to P1:** reward transaction ~50–70 ms per kill at waves 11–14 (WP13, recorded waiver of WP03 acceptance); Pack fills to 30/30 and drops are lost, drops are Bronze Tier I weapons only, salvage only in the menu; organic Lv.30 took 218 min at 1× (D39 2–3 h needs more than Area 01); Rank I entry button enabled before the gate opens (confirm stays disabled); stale menu hint "equip a supplied Base trial weapon"; stage-gate follow-up S-4; WP12-N1.
- Physical Windows iGPU qualification remains with Milo and was NOT_RUN.
- Resume from [ORCHESTRATION_HANDOFF.md](ORCHESTRATION_HANDOFF.md) for Director and save dependencies, the separate WP03 branch and remaining owner decisions.

## Start on Windows

For the local candidate, record `git rev-parse HEAD` on `dev` and match it to the verification report and export receipt. After the owner pushes that revision, the following commands prepare a separate checkout. Check that the SHA matches before launching.

```powershell
git clone --branch dev --single-branch https://github.com/rua-den/void-rebirth.git D:/stu/void-w2-playtest
Set-Location D:/stu/void-w2-playtest
git rev-parse HEAD
python tools/bootstrap/setup.py --engine
$engine = '.\.tools\godot\Godot_v4.8-stable_win64.exe'
& $engine --headless --editor --path . --import
& $engine --path .
```

For a packaged playtest, extract the entire ZIP into its own folder and launch `VOID-REBIRTH.exe`. Use **Open Pack → Equip → Continue / Start**. W2 progress uses `user://saves_v101/w2_reward_playtest/`. An existing W1 profile remains separate in `user://saves_v101/`. A W1-only player starts with a fresh Base character in W2. See the [player guide](../wiki/README.md) for swaps, skills, saves and progression.

## Decisions that affect play

- The [latest W2 entries](../visual/reviews/w1-live-swap-windows/FINAL_W2_PLAN.md) use STR, AGI, VIT and INT. Gloves use STR. W2 trains the family on the accepted lethal action for 100% of the normal Character XP award, including reserve. W1 retains its separate 10% rule. A weapon swap cannot transfer airborne credit.
- Level 30 and a durable Foundation Boss clear (Quarry Colossus in Area 03; older Warden credit is kept) unlock one permanent Rank I choice. The resulting profession is a preview. W3 combat and new class skills remain outside this build.
- The W2 Pack shows icons, labels and read-model values for HP and both types of attack and defense. The combat HUD retains its HP bar and shows the other four stats.
- The live Base rig uses the [Wooden Slingshot R01 atlas](../../game/presentation/characters/gear/v101_w2_weapon_visuals.gd) for its held fork, elastic and pouch; the normal and active still use the original combat rules. The Pack uses the registered R01 icon for the trial Slingshot. The equipped Base menu preview still omits the R01 prop.
- A green headless suite is not a rendered sign-off. A cross-export is not Windows iGPU FPS or a cold save/reopen. The 2–3 h Lv30 target needs an elapsed, fresh 1× playthrough, not a sped-up simulation. Check evidence against the exact build before marking any of those gates complete.
- Repository consolidation added regression coverage and restored the editor-only atlas viewer, Wiki, design history and reference images. It leaves the single save and reward authorities intact.

## Evidence

See the [audit](BRANCH_AUDIT.md), [original inventory](BRANCH_INVENTORY.csv), [integration matrix](INTEGRATION_MATRIX.md), [validation report](VALIDATION_REPORT.md), [retirement log](CLEANUP_LOG.md) and [restore procedure](RECOVERY_GUIDE.md). The owner archive uses `build-<full SHA>/` for each build and `verified/` for exact CI and remote records. Numeric CI results apply to the stated revision only.
