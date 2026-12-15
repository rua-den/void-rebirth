# V0.7 Original Motion Library — developer candidate

Base: `2a9d14379bbc6ede6fe2bb44a1a442a3d7d5bd4a`. Status: REVIEW; engine and visual verification NOT_RUN. Owner clarified the third-party animation pack is a reference only and requested a full first-pass motion set for our own stickman, including running, jumping, sword and magic. No third-party motion, imported/retargeted poses, source art or plugin code is used by this library. Every new key pose, gait parameter, and staff is independently authored using the project's V0.5 solver. V0.6 external-motion executable files and MIT runtime are retired from the active branch tree; historical evidence, exact pinned commits and their license notices remain in history, and local ignore guards remain. No history rewrite, redistribution, purchase, game implementation or main merge.

## Implemented

- 33 individual original clips plus two explicit preview drills; see [library README](../../../../game/presentation/characters/production_lab/motion_v07/README.md) for inventory.
- Original pose tracks with monotone cubic interpolation; three independently parameterized gaits (walk 0.96 s, run 0.64 s, sprint 0.56 s), alternating support, rolling sole, lifted swing, larger arm swing and forward lean. Existing 15-bone/eight-slot V0.5 renderer and IK untouched. Pelvis shift and jump rise are preview-only. Run-start and stop share the exact run phase-zero control pose. Knockdown/get-up and death/dead-hold match endpoints.
- Original sword/staff equipment layers at the wrist with separate carry for shared locomotion and class-specific poses. No actual cast projectiles, sword hits, armor, AI-generated art, root movement or VFX masking defects.
- Single original audition lab, close-up and 0.32x, selectable clips/drills, speed, pause, mirror, gear, joints, belt, scrub, step and replay. No third-party data required from a clean checkout.
- Runtime smoke includes all clips/drills, both directions, all three locomotion gear modes, actual bone/socket and weapon polygon checks, loop and one-shot behavior, selected transition endpoints, jump apex and lab control wiring.

## Executed developer checks

Pure JavaScript evaluation of the original control data, interpolation, gait and equivalent fixed-length pose equations at 1 ms intervals, including locomotion equipment variants and the two drills: **50,800 samples**, maximum hip-to-ankle reach 142.498 logical px vs 152 px, maximum sampled body/sole envelope Y 0.0, maximum segment-length residual 4.27e-14 px, no sampled modeled weapon endpoint/shaft envelope crossing the floor. See [OFFLINE_GEOMETRY.json](OFFLINE_GEOMETRY.json). Initial failing sword poses and fallen arm floor overlap were corrected before the final run. The offline oracle models weapon envelope endpoints, not every rendered polygon vertex or pixel; actual polygon smoke is required. Mathematical checks do not establish foot/world lock in transitions, silhouette, impact, animation smoothness or visual approval. Node CLI I/O and GDScript execution have not been run by the developer.

## Required Milo verification

1. Exact candidate SHA and pinned Godot clean import, original library smoke; verify 33 clips/2 drills, no external runtime/assets required. Capture commands, exit codes, failures and regression results. Run the unchanged V0.5 smoke and canonical gameplay regressions.
2. Screen-record every individual clip at 1x with close and game scales; loop clips at least ten loops, one-shots from start through terminal hold/replay. Inspect both facings and all gear choices; prioritize Walk/Run/Sprint, Jump, Slash I/II/III, Combo, Cast and Channel. Compare run against unchanged V0.5 at comparable size, no VFX.
3. Record Warrior Run→Combo→Run and Mage ready→channel→cast→ready at 1x, .25x, 2x, 4x. Judge attack force, weight, blade/staff overlap, actual foot behavior, timing, velocity at joins, and state readability. Explicitly report technical and visual outcomes separately; no approval by the tester on behalf of the owner.
4. Retain prior V0.6 evidence as historical only. Do not download vendor motion, modify implementation, implement additional mechanics, or merge. Push review/evidence only.

## Open issues and limits
No developer Godot render/compile/runtime or regressions executed. New clips are first-pass authored prototypes; none has independent visual acceptance. The final lying pose, airborne visual path, arm and weapon overlaps, velocity/foot behavior at transitions, fast-action readability, weapon families and target Windows remain unverified. No locomotion/attack/cast state-machine gameplay integration, hit timing or actual jump/dash/guard mechanics are approved by this candidate. Original library should be polished in small visual iterations before production lock.
