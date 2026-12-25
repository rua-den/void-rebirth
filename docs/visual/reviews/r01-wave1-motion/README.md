# VOID R01 enemy motion runtime — isolated owner playtest

Tested runtime commit: **6cddcf5a86db44fab4ce5505a1ba80a872dd7dcf**, source-only review 42afa70d536a7d36c39d8cc58b0b06f85aa00a7b. No merge to main. Stock Kane is preserved, including body, equipment and display scale; no Kane R01/R2 body substitution.

## Open it

- Desktop stock art is the default. Add `-- --r01-enemy-motion` to a normal desktop launch for the eight animated monster skins.
- Example game launch: `godot --path . -- --w2-reward-playtest --r01-enemy-motion`.
- The isolated Web Playtest export preset opts in via the `r01_enemy_motion` custom feature. `--stock-actor-art` is the overriding off switch.
- Runtime art is located under `assets/review/r01/motion/`; 8 atlases, 8 SpriteFrames, 8 candidate scenes, 4 shared prop textures and 3 gear JSON maps. The three JSON maps are explicitly included in every export preset. Exact raw masters and intermediate proof remain in export-excluded docs.

## Proof

[15-second natural 1× opening, MP4](natural-wave1-15s.mp4) | [actual walk](natural-walk.jpg) | [enemy contact against stock Kane](natural-contact.jpg) | [death/reward](natural-death.jpg).

The real main scene opens via the game's Pack, its existing Bronze Sword equip control, and Start Run. 450 real Godot captures at 30 fps, 1280×720, simulation speed 1×. This is a fixed-cadence capture, not a hardware FPS benchmark. Only the actual three Grunts spawn in Wave 1; Wave 2 begins on output frame 359 (~11.97s) and naturally continues. No artificial roster/spawn injection. Captured four different Grunt walk keys, confirmed contact pose and collapse; the targeted GUT additionally verifies load/contact/recovery, cancel and held death.

Separate [EnemyLayer test fixture](fixture-attack.png) uses real runtime EnemyView bindings and **injected presentation snapshots/resolved rows**, not live combat. [Idle](fixture-idle.png), [travel](fixture-walk.png), [start](fixture-prepare.png), [attack](fixture-attack.png), [enrage](fixture-enrage.png), [hurt](fixture-hurt.png), [death](fixture-death.png). 8/8 actual animated mounts, 200 assertions, 7 native 1920×1080 captures. It is intentionally not a substitute for a natural campaign run of all eight.

## Integration boundaries

All 45 existing clip names/durations retained. Displacement advances walk keys via the original stride cycle. Stock EnemyLayer/EnemyAnimator own event timing, hit feedback, cancellation, windup release, guard, corpse retention and pause/speed. Attack contact begins when the existing resolved hit or windup release starts the visual; a legacy hit-only enemy cannot show a pre-impact load that was never published. Typed action starts can hold the load key on an actor with no stock windup clip. No new damage events, combat engine, save writes, stats or balance changes. Body/gear share a frame key and flip once about the same feet pivot; behind-parent z-order fixes the missing cleaver over a real arena background. The taller boss poses use a stable visual bar anchor above their highest authored living key.

Skin-on and stock-off launch use the same test seed and original sword menu path. [Measured snapshot parity](parity.json): 447 identical **shared simulation ticks**, zero HP/position/roster/wave/speed mismatches; three sample tick IDs unique to each run due to display cadence; identical player-hurt ticks 325, 471, 590 and 878; both transitioned to Wave 2 on frame 359. Raw frame index equality is NOT claimed. The stock comparison used the identical game/runtime code at a849a273 with explicit art-off; final opt-in selection is 6cddcf5.

The code/asset review changes match 50/50 blob hashes from the exact remote commit. No paths under game application/domain/content changed. The base experiment had its review flag permanently on, which invalidated two assertions about *stock* silhouette sizes. Corrected by making the desktop switch genuinely opt-in and enabling the Web preset separately; no test expectations were weakened.

## Remaining limits

- The four authored walk poses are deliberately discrete; their ground contacts are approximate and not equivalent to production in-between animation. A held attack image does not prove exact weapon edge/collider overlap. Warden sword/Grunt cleaver grip fit remain provisional.
- Linux Godot 4.8 Standard / GL Compatibility / llvmpipe is the measured environment. Web export/browser acceptance and Windows/RTX A1000 performance are separate; not established by these tests.
- No claim that the seven non-Grunt enemies appeared in actual Wave 1. Their existing combat states were tested through the distinct projection fixture.
- Art is still the owner-facing R01 experiment, not a main release or human approval. Older monster-master rights/provenance concerns remain open.

## Local test receipt

All 11 selected canonical GUT suites passed: **285 testcases, 27,954 assertions**, including the 5 new R01 tests (231 assertions), V04 stock contract, and guarded Area/Warrior save/UI routes. Linux Godot 4.8.0 / GUT 9.7.1. See `regression.json` for the exact per-suite statuses. The full repository suite, target Windows and human production approval were not run.
