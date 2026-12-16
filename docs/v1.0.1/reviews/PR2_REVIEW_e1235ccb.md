# VOID REBIRTH · V1.0.1 architecture and integration review

16 December 2026 · [Draft PR #2](https://github.com/rua-den/void-rebirth/pull/2) · W1.06 in progress

**Continue development on W1. Hold integration into main.** Protect saved profiles first. Make one Base character playable with Sword and Wand before adding more families. Keep the existing host, stat calculator, HP owner and presentation boundary.

| Revision | Verified identity |
| --- | --- |
| main | `c0d821a9e68c5aa139d44d89172f379a9fd39b25` |
| feature/v101-w1-battle-equipment | `e1235ccbdba41a9475f718ad2b9e0e0334622ac3` |
| CI merge checkout | `35f5cd05521906f493942a974e6b46b7448c8cbc` |
| Identical PR and CI tree | `d9780f37e602c50a899b9b6b37d0f8b7ca10d843` |

## Handoff for the next review

The [previous review](PR2_REVIEW_811af363.md) and [developer follow-up](PR2_FIX_F01_F03.md) cover F01–F03 and the initial G01–G03 work. This review adds two P1 findings at the revision above. Treat the remaining integration steps separately from the reproduced defects.

- **PR2-F04 / G01–G02** — protect both valid v2 save files when the application binds the wrong validator.
- **PR2-F05 / G03** — unify typed target eligibility and action reach to prevent an idle character from repeatedly selecting an unreachable target.

Run the [standalone regression probe](e1235ccb/void_w1_regression_probe.gd) at the current candidate SHA and record both outcomes. After the fixes, expect exit 0, both saves preserved and four near-target hits in each case. Also verify real v2 initialization separately. The probe accepts a safe rejection before any file mutation. It lives under the ignored docs directory and runs only when invoked explicitly.

## Two reproducible integration failures

### PR2-F04 · P1 · An incompatible validator can remove both valid v2 save candidates

[Facade setup](<https://github.com/rua-den/void-rebirth/blob/e1235ccbdba41a9475f718ad2b9e0e0334622ac3/game/application/composition/mvp_game.gd#L76>) · [V1 validator](<https://github.com/rua-den/void-rebirth/blob/e1235ccbdba41a9475f718ad2b9e0e0334622ac3/game/application/composition/mvp_game.gd#L808>) · [Classification](<https://github.com/rua-den/void-rebirth/blob/e1235ccbdba41a9475f718ad2b9e0e0334622ac3/game/persistence/profile_save_store.gd#L282>) · [Quarantine](<https://github.com/rua-den/void-rebirth/blob/e1235ccbdba41a9475f718ad2b9e0e0334622ac3/game/persistence/profile_save_store.gd#L223>)

1. In an isolated v2 store, save a profile with two Base characters. Select char_1 in the first write and char_2 in the second. Both primary and backup are valid. Direct v2 load returns char_2.
2. Pass the v2 store to `MvpGame.new(store)` and call `initialize()`. The facade installs the V1 roster validator. It rejects valid Base IDs. The store classifies both files as corrupt and moves both to the same destination. The backup replaces the quarantined primary.
3. The first initialization fails. Reopening with a fresh v2 store reports `new_profile`. Only `profile.corrupt.json` remains. Its decoded selection is char_1, so the newer snapshot was lost. The normal V1 path does not enable this combination today.

**Smallest safe change.** Check the profile version and select the compatible validator before any file read or rotation. Reject unsupported composition without modifying files. Treat a validator mismatch separately from malformed bytes. Preserve each quarantine candidate independently. Test both a supported v2 load and an incompatible facade with two distinct valid snapshots, including an inventory of ID strings.

### PR2-F05 · P1 · Auto Battle can stay locked on an unreachable target

[Host query](<https://github.com/rua-den/void-rebirth/blob/e1235ccbdba41a9475f718ad2b9e0e0334622ac3/game/application/simulation/simulation_host.gd#L265>) · [Selection](<https://github.com/rua-den/void-rebirth/blob/e1235ccbdba41a9475f718ad2b9e0e0334622ac3/game/domain/combat/targeting/target_selector.gd#L19>) · [Action start](<https://github.com/rua-den/void-rebirth/blob/e1235ccbdba41a9475f718ad2b9e0e0334622ac3/game/domain/combat/actions/action_scheduler.gd#L307>) · [Delivery](<https://github.com/rua-den/void-rebirth/blob/e1235ccbdba41a9475f718ad2b9e0e0334622ac3/game/domain/combat/actions/action_delivery.gd#L141>)

The existing Mage controller selects a stationary target at distance 95 with radius 10 for a typed Wand with range 90. Selection adds radius, while action start checks center distance. A second stationary target appears at 60 after the first tick. Sticky selection retains the first target.

| First target radius | Next 120 ticks with closer target | HP of closer target |
| --- | --- | --- |
| 0, control | 4 hits, 0 range rejections | 1,000 → 660 |
| 10 | 0 hits, 120 range rejections | 1,000 → 1,000 |

**Smallest safe change.** Use one typed range rule for target eligibility, approach, start and release. Preserve V1 radius semantics and the separate projectile endpoint rule. Test just inside, at and outside the boundary with a nonzero target radius. Keep the sticky-target test above.

## W1 integration order

| Sequence | Scope and evidence | Exit condition |
| --- | --- | --- |
| 1 · Profile and equipment | [MvpGame](<https://github.com/rua-den/void-rebirth/blob/e1235ccbdba41a9475f718ad2b9e0e0334622ac3/game/application/composition/mvp_game.gd#L321>) still allows running and paused equipment edits. [Checkpoint composition](<https://github.com/rua-den/void-rebirth/blob/e1235ccbdba41a9475f718ad2b9e0e0334622ac3/game/application/composition/v101_loadout_transaction.gd#L118>) requires a current actor, but the menu has none after session stop. | Own selected ID, revision and safe boundary in the application. For menu edits, validate the staged profile and derived stats, checkpoint, publish once and spawn from it. Reconcile a live actor only at a permitted boundary. Prove 8 slots, swap, stash, stale command and failed-save rollback through real commands. |
| 2 · One real encounter | [CombatSession](<https://github.com/rua-den/void-rebirth/blob/e1235ccbdba41a9475f718ad2b9e0e0334622ac3/game/application/composition/combat_session.gd#L45>) still defaults to V1. [SpawnService](<https://github.com/rua-den/void-rebirth/blob/e1235ccbdba41a9475f718ad2b9e0e0334622ac3/game/application/spawning/spawn_service.gd#L280>) creates a legacy fixture. First grunt succeeded in V1 and returned `host_rejected` in a typed attempt because a bound normal action was missing. | Bind valid player and enemy stats and action definitions before registration. Exercise a real spawn, Sword and Wand, one active and one passive per family, cancel, death, retry and the two-target regression. Keep one scheduler. |
| 3 · Wave, rewards and level | Existing [wave scaling](<https://github.com/rua-den/void-rebirth/blob/e1235ccbdba41a9475f718ad2b9e0e0334622ac3/game/application/conquest/conquest_director.gd#L328>) returned `invalid_payload` on a typed actor. The [enrage setter](<https://github.com/rua-den/void-rebirth/blob/e1235ccbdba41a9475f718ad2b9e0e0334622ac3/game/application/simulation/simulation_host.gd#L225>) returned false. [Level reconciliation](<https://github.com/rua-den/void-rebirth/blob/e1235ccbdba41a9475f718ad2b9e0e0334622ac3/game/domain/progression/leveling/leveling_service.gd#L119>) returned `stat_contract_mismatch`. These are direct API probes of the integration gap. | Use typed inputs for wave scaling and level changes. Check returned results. Preserve boss behavior on the intended path. Attribute mastery to the original action family. Verify exactly one kill claim, EXP and item grant after retry and reload. Leave final progression tuning to W2. |
| 4 · Presentation and parity | [Projection](<https://github.com/rua-den/void-rebirth/blob/e1235ccbdba41a9475f718ad2b9e0e0334622ac3/game/application/projection/combat_visual_projection.gd#L55>) dropped start and projectile release. The host emitted damage 85 with 60 applied. The projected hit retained only 85. | Project scoped action, release, cancel, miss, applied damage and timing. Use a seeded normal-launch scenario at 30/60/120 FPS × 1/2/4 simulation speed. Compare equal logical ticks, HP, ordered events, rewards, items and claims. Render never creates damage. |

**Parallel work.** One integrator owns shared facade, host and event files. Save and targeting regressions can be written independently. Art can check Sword and Wand fit on the existing rig. All five R02 registrations are candidates under `docs/visual`. Bow belongs to Rank I. Base uses Slingshot. Keep W2 to the other three trial families and the level 30 boss transition, then W3 to five professions, fifteen families and level 80. W4 covers presentation and usable screens. W5 covers native qualification.

## Keep growth under control

- The PR changes 193 paths, including 142 art candidate files and 34 production scripts. Production GDScript under `game/` grows from 203 to 225 files. SimulationHost grows from 397 to 536 nonblank lines. MvpGame already has 721 and V101ProfileItems has 303. Keep profile transactions and content binding outside the host. Avoid a broad rewrite.
- The scan of 70 domain scripts found a pre-existing [WaveSchedule → SpawnRequest.make_id](<https://github.com/rua-den/void-rebirth/blob/e1235ccbdba41a9475f718ad2b9e0e0334622ac3/game/domain/waves/conquest/wave_schedule.gd#L54>) dependency on the application layer. Move only the pure ID formatter into a shared domain contract when touching that path. Preserve existing IDs and guard named class references in CI.
- [ActionDelivery](<https://github.com/rua-den/void-rebirth/blob/e1235ccbdba41a9475f718ad2b9e0e0334622ac3/game/domain/combat/actions/action_delivery.gd#L17>) retained 120, 1,200 and 3,600 sequence entries after 1, 10 and 30 simulated minutes. The host reported zero legacy hit keys throughout. This measures retained entries, not FPS or memory consumption. Report typed counters and bound retention by proven lifetimes before infinite farm. Preserve duplicate rejection and out-of-order releases.
- [Cancel windows](<https://github.com/rua-den/void-rebirth/blob/e1235ccbdba41a9475f718ad2b9e0e0334622ac3/game/domain/combat/actions/action_scheduler.gd#L105>) use ceiling on both endpoints. With the pilot Sword, attack speed multipliers 1.0, 1.5 and 2.0 gave first legal offsets 5, 10 and none. At 2.0 both one-tick windows collapse. Decide whether a legal window must survive quantization, then test that rule. This is distinct from simulation speed.

## Evidence and limits

[CI run 45](https://github.com/rua-den/void-rebirth/actions/runs/49690677275) · [Artifact 16950283647](https://github.com/rua-den/void-rebirth/actions/runs/49690677275/artifacts/16950283647) · [W1 acceptance](https://github.com/rua-den/void-rebirth/blob/e1235ccbdba41a9475f718ad2b9e0e0334622ac3/docs/v1.0.1/W1_PACKET.md)

- Inspected result.json, 33 JUnit reports and both commit trees. Linux Godot 4.7.2, GUT 9.7.1. Canonical bootstrap exit 0, 822 passed, zero skipped or failed. W1 has 21 stats, 22 items, 38 actions and 10 persistence tests. Prior F01–F03 fixes have passing focused regressions. The nine-way test uses a seedless host fixture. Feature verdict remains BLOCKED.
- Independent local probes used 122 source scripts verified against Git blob hashes in a scratch Godot project. Default facade initialized a V1 profile, started a run and advanced 160 ticks. Full local GUT, graphical scene launch, real seeded v2 game loop, native Windows iGPU/RTX, rig fit and power-loss durability were not tested.
- In four isolated Linux runs, terminated the test writer process after temp write, temp verification, primary rotation and final promotion. A new process recovered the exact old profile for the first three and the exact new profile for the fourth. The fixture moved a rolled item from stash to char_2 and added a reward claim. This tests the store separately from the facade.
- Run the accompanying probe against an imported checkout with disposable user data. It creates a fresh random v2 subdirectory and leaves the synthetic evidence there. On this SHA the expected diagnostic exit is 1 with two failures. Exit 2 means invalid setup. Require the final marker and no engine errors.

```bash
godot --headless --path . --script docs/v1.0.1/reviews/e1235ccb/void_w1_regression_probe.gd
# PROBE END failures=2 invalid_setup=false
```

Rerun the two regressions, then the registered integration suites and canonical bootstrap on the proposed merge SHA. Keep public release approval separate. This handoff adds only review evidence under `docs/v1.0.1/reviews/`. Gameplay, automated suites and runtime assets are unchanged.
