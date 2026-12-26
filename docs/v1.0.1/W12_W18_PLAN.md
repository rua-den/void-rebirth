# VOID REBIRTH · W12–W18 delivery plan

**Design baseline · 2026-12-26** · [main 755fddb4](https://github.com/rua-den/void-rebirth/commit/755fddb4e3dd56ba3a8cf812d7513ebcc034bb83) · [Main and branch audit](roadmap/MAIN_AUDIT.md)

Players should be able to read an incoming strike, choose a response through their build, understand a defeat and pick a useful next run. At level 80 they can keep farming a chosen source, improve an item or attempt the next Rift checkpoint. Each choice needs a visible consequence and a way back.

**Status.** W11 and the cycling speed control reached main. Seven proposed delivery waves remain. This document grants no runtime, balance, art promotion, migration, branch deletion or release authority. The coordinator owns `plan/w12-w18-campaign` until documentation integration. Follow the [recovery procedure](../maintenance/RECOVERY_GUIDE.md) for any later retirement.

## Delivery order

| Wave | Player outcome | Main dependency | Completion evidence |
|---|---|---|---|
| [W12 · Enemy motion and first run](roadmap/W12.md) | Read eight enemy sets, equip the first weapon unaided, compare the full cost of switching gear | Reconcile motion source at de795479. Keep Kane and gameplay timing intact | Natural and staged captures separated, eight fallback cases, first-run observations |
| [W13 · Pale Canopy](roadmap/W13_W14.md) | Level 60–70. Read a Caster and find safety during Lament | Gearwright clear, v6 pilot, safe-zone reachability | 21 waves, Weeping Stag, first clear, Farm, rematch, second book credit |
| [W14 · Void Threshold](roadmap/W13_W14.md) | Level 70–80. Counter a Phaser and survive a shrinking arena | Stag clear and new area projections | 21 more waves, Herald, reload and third book credit |
| [W15 · Weapons and builds](roadmap/W15.md) | Three family choices per class and two meaningful active slots | Both frontier loot sources and deterministic compiler | 15 families, 65 functional nodes, tactics and balance evidence |
| [W16 · Equipment economy](roadmap/W16.md) | Choose between keeping, enhancing, salvaging and hunting a drop | Complete family pool and validated item graph | Quote, debit, exact rolls, discovery and recovery survive reboot |
| [W17 · Repeat play](roadmap/W17.md) | Farm for a target, reclaim time away and pursue a Rift record | Herald clear for Rift, measured Farm samples for offline, v7 economy | Clock and replay tests, deterministic floor traces, no duplicate rewards |
| [W18 · Qualification](roadmap/W18.md) | Reliable progression from clean profile through late game on the intended machine | Frozen integrated candidate and matching export | Exact-head review, CI, device measurements and outstanding limitations |

The [original implementation plan](IMPLEMENTATION_PLAN.md) used W0–W5 for broad milestones. The [continuous loop](CONTINUOUS_LOOP_PLAN.md) used P0–P5 for systems. This sequence continues the shipped [W6–W8 campaign](W6_W8_PLAN.md), [W9](W9_PLAN.md), [W10](W10_PLAN.md) and [W11](W11_PLAN.md) numbering. P2 and P3 are partially delivered. P4 and P5 still require work. Preserve earlier records.

## Count only content players can use

| Measure | Starting point | Proposed exit |
|---|---|---|
| Campaign | Six playable maps, 30 + 5 × 21 = 135 numbered waves | Eight maps, 177 waves including eight bosses. Infinite repeats excluded. |
| Equipment | Five trial families plus Saber, Hammer and Claws | Add Bow, Crossbow, Rod, Spellbook, Knuckle Dusters, Curved Sword and Dual Blades. Every family must drop, equip, act and reload. |
| Class skills | 25 actives, 10 learned passives, 4 effective cores, 5 live upgrades | 30 actives, 15 passives, 5 cores and 15 upgrades. Of the 21 gaps, one is a free core. All icons already exist. |
| Enemy art | Eight optional stills on main, animated version on a separate branch | Eight qualified motion bindings with stock fallback. Later area-specific enemies require separate coverage. |

Count a wave as delivered only after its gameplay, live presentation and recovery checks pass on the integrated tree. Keep a separate line for owner-device qualification. If a subsystem remains optional, state who can see it and how.

## Shared decisions for the seven deliveries

These are proposed revisions to [loop sequencing](continuous-loop/EXECUTION.md). Preserve existing approved constraints. Record a decision before changing a locked rule. Use one integration owner for each schema and one writer for each reward. The UI reads the result of the transaction. A victory animation, scene restart or menu visit cannot independently grant anything.

| Delivery | Proposed reader and writer contract | Boundary to prove |
|---|---|---|
| W12 | Keep v5, including v2 and v4 imports | Swapping art flags changes no saved bytes or combat results |
| W13 | Introduce v6 for the frontier and book entitlement | Migrate a v5 Gearwright clear with the book spent and another unspent. Both gain exactly one new credit on Stag clear |
| W14 | Extend v6 with the eighth area under the same row grammar | Accept legitimate seven-row predecessors. Reject a Herald clear without Stag. Never infer a book from a retry |
| W15 | Keep v6. Expand registered content only as each bundle ships | Validate old IDs, new capstones and off-class items. Draft tactics remain session-only |
| W16 | Introduce v7 for equipment, discovery, economy and tactics | Empty prior rules retain their preset. Apply the W15 validator before committing edits. Verify exact balance and inventory after interrupted writes |
| W17 | Introduce v8 for Farm history, settlement and Rift | A replayed claim or floor result cannot credit the same transaction twice |
| W18 | Freeze the accepted format | Rehearse clean install, supported upgrades, recovery and interrupted shutdown using copies |

Never accept v3 by assuming it resembles v2. Validate source versions before supplying defaults. Each candidate reads supported predecessors and its own output. Reverse compatibility is unproven. Before an upgrade preserve an untouched pre-upgrade copy. Roll back with the matching binary and profile together. No older build should overwrite an unknown profile.

For the first balance pass hold book fragments, extra EXT-12 payouts and EXT-17 Rift Gold outside the baseline. Three unique boss credits already cover the proposed class capstones. Keep Farm and rematch repeat rewards separate from first clears. Evaluate any extra sink or source with a new ledger showing income, spend, time to the next upgrade and remaining balance at each frontier.

## Execution and review

1. **First checkpoint.** Pin main and the W12 motion donor. Reproduce a Grunt contact and a Matron windup with identical inputs on stock and candidate. Compare hit ticks, source identity, camera, foot anchors and fallback after a missing frame. Stop expansion on a changed hit or unreadable release. Keep stock available until the promotion decision.
2. **Parallel work.** Presentation owns motion and HUD. Combat owns cues, encounter data and replay. Progression owns profiles, unlocks and transactions. QA freezes fixtures before implementation and independently compares results. Do not let two slices extend one codec independently. Design the next area in parallel, then qualify it against the preceding merged build.
3. **Player check.** Observe five fresh players without prompting. Record time to first equip, first fight, speed reset and first recovery after defeat. Target at least four unaided successes on each task within two minutes of its becoming available. After a boss loss ask what hit them and which change they would try. Record confusion verbatim with consent. Separate first-time and repeat observations. This is a usability pilot, insufficient to infer retention.
4. **Replay value.** In a second session record voluntary return, chosen target, path taken, time to a useful drop and whether the player changed their build. Report invited, returned and completed counts separately. Compare matched progression checkpoints before tuning. If players cannot identify a useful next action, test source hints before increasing rewards.
5. **Integration ledger.** For every packet record base, candidate, changed scope, fixture versions, commands, seed, expected and observed results, failed runs, reviewer, PR, integrated SHA and remaining holds. Push the plan first and checkpoint each reviewed slice. Rerun affected checks after a base change. A merged document closes planning only. A green branch with no integrated proof stays pending.

Start W12 with the [audit](roadmap/MAIN_AUDIT.md) and source inventory. Move each delivery through proposed, in progress, candidate, integrated and qualified in order. Keep deferred art, unavailable hardware and release decisions visible even when the code passes.
