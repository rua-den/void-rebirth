# Weapon silhouette lab: independent verification

- **Role:** independent tester and visual reviewer; not the implementer.
- **Base:** ecffbb13d73aef99c7f9f8da41375391f8331320.
- **Candidate:** 6303183213060bea5b617a3045e4195093a8d8d8 on feature/weapon-silhouette-lab.
- **Status:** REVIEW. **Technical: PASS for the presentation-lab checks. Visual: HOLD for the scythe carry.** Owner approval pending.
- **Environment:** independent detached sparse worktree containing all executable project files, assets, tests and tools. Isolated XDG user data. Linux x86-64, Godot 4.7.2.stable.official.ed1daf0bf, Python 3.12.16, GUT 9.7.1. Rendered on Xorg at 1920×1080 in OpenGL Compatibility (Mesa 25.0.7 llvmpipe). No performance conclusion.

## Scope and commands

The exact base-to-candidate diff contains four additions under game/presentation/characters/production_lab/weapon_silhouette/: MILO_HANDOFF.md, weapon_lab.gd, weapon_lab.tscn, and weapon_rig.gd. No tracked changes to shared body, armor, motion, timing, hitboxes, combat, or project config. The scythe reuses the single-hand staff idle/walk pose and adds no attacks, damage, hitboxes, or playable class. No tracked changes were made during the review. Godot-generated untracked .gd.uid/.import metadata explains the bootstrap result’s dirty=true; the tracked build inputs were unchanged and none of that metadata is in the evidence commit.

Commands below ran from the pinned worktree, with LAB=game/presentation/characters/production_lab and SCENE=res://$LAB/weapon_silhouette/weapon_lab.tscn.

| Execution | Exit and evidence |
|---|---|
| git diff --name-status BASE HEAD | 0; four additions, all scoped |
| godot --version; godot --headless --path . --editor --import --quit | 0, 0; pin matched, no parser/import errors |
| godot --path . --audio-driver Dummy --resolution 1920x1080 --position 0,0 "$SCENE" -- --capture | 0; four viewport PNGs, 1920×1080, each save returned OK |
| Same graphical scene without --capture; desktop keys M → B → S → B → S → M → Space → S | Input driver 0; three fresh framebuffer saves. Engine intentionally stopped by SIGTERM (143) after the checks. |
| godot --headless --path . --script res://$LAB/equipment_v08/equipment_smoke.gd | 0; 202 cases, 19,988 samples, zero failures |
| Same headless command for motion_v07/{smoke_test,cast_smoke,heroic_smoke,polish_smoke}.gd | 0 each; original 12,346 samples; cast 1,442; heroic slash pass; polish 2,484; zero failures |
| python3 tools/bootstrap/setup.py --gut-archive <pinned archive> | 0; archive checksum matched; 259 GUT files verified |
| python3 tools/bootstrap/check.py --godot /usr/local/bin/godot --output <isolated evidence directory> | 0; automation PASS, 430 tests across the normal bootstrap and 17 suites, zero failures; expected failure controls passed. The checker retains its own feature BLOCKED verdict because target Windows visual acceptance was not run. |

Two independent scratch probes ran with godot --headless --path . --script <probe.gd> (exit 0 each; the clearance probe reports intersections without gating its exit). They sampled the exact candidate clips and real marker transforms at 120 Hz in both facings. The clearance probe intersected the actual outer blade and pink pommel polygons against 48-point capsule/circle approximations of the rendered body. A separate rendered SceneTree driver loaded the unmodified lab, disabled processing, set _motion=true and _time=95.0/120.0, called _sample(), then froze and saved immediately after RenderingServer.frame_post_draw (exit 0). This is the dedicated walk-frame repro below.

## Acceptance and visual verdict

| Criterion | Result |
|---|---|
| Lab and framebuffer | **PASS.** The close and 0.32× rows show all three props on both sides without panel-edge clipping in the canonical captures. Action capture uses 0.32 s; the scythe panel shows **walk**, not an attack. |
| Mount and string | **PASS.** 1,442 pose/facing samples, zero failures. Maximum prop-origin offset 0.000 rig-local px against the intended markers. Bow endpoints remain on the tips and nock follows the draw hand at 0.28–0.36 s (maximum offset 0.0000191 rig-local px). Both gauntlet cuffs stay attached. |
| Mirror, motion and body-only | **PASS.** M reflects silhouettes; scythe vertex mirror error 0.000 rig-local px. B hides all props on both rows and restores them; the restored-left image is byte-identical to canonical left ready. Space advances the existing loops; S writes actual viewport PNGs. |
| Scythe blade and floor | **PASS, sampled.** No blade/body overlap in 572 idle/walk pose/facing samples. Lowest sampled scythe vertex remained 91.58 rig-local px above floor at walk 0.65 s. Main-hand grip remains centered. This is not continuous collision proof. |
| Scythe complete silhouette | **HOLD, must-fix before visual approval.** The pink **pommel**, not the blade, draws across the thigh in the carry. The geometry probe found overlap in 356/572 sampled poses/facings; peak was the right thigh at 0.7917 s of right-facing walk. The dedicated framebuffer visibly reproduces it. Adjust carry angle, pommel length, or layering without moving the hand anchor or editing the shared pose. Recheck both sides. |
| Native-scale readability | **Readable in this lab; owner approval pending.** Scythe has the clearest contour. Bow limbs and amber gloves read on gray; the thin string gets faint and the gloves rely more on color than shape. An arena-background review was not run. |

Windows/target GPU, performance, audio, combat integration, scythe attacks, two-handed IK, arena readability, and class approval were **NOT_RUN** or outside scope. No merge is authorized by this report.

## Actual Godot framebuffer evidence

- [Ready right](weapon_ready_right.png) · [Action right](weapon_action_right.png)
- [Ready left](weapon_ready_left.png) · [Action left](weapon_action_left.png)
- [Body only left](weapon_body_only_left.png) · [Restored left](weapon_restored_left.png) · [Live motion right](weapon_motion_live_right.png)
- [Walk at 0.7917 s: pommel crosses thigh](weapon_scythe_walk_overlap_right.png)

All eight files are original 1920×1080 viewport PNGs, not image-gen, mockups, or composited previews. The review branch is not marked VERIFIED.

### Framebuffer fingerprints (SHA-256)

    938bdbe9e37c8ebaded154d2908ba1cd1d86dbe38ec0340fec85c97a88784d1f  weapon_ready_right.png
    453940ca1bf578000028ee74fbad42ce2a17ef4929d31276c15dc0538c5a4f03  weapon_action_right.png
    7915f7f1d6d1dc86f4bc999381b43172cdce09a5321a9fb6aded091956669ee3  weapon_ready_left.png
    65037cce3ef7b9c15e90c059320f69d51f8ea17c12b31042bcb286e5e63e4204  weapon_action_left.png
    60274c57cda89846212b11fa4c3e6bd80692efbad04d74e529b921a0d31cbe21  weapon_scythe_walk_overlap_right.png
    d92115497adc955c25b7b2292d02a84be2d2b915dc0cdd05dd6f3e1d28eb89d1  weapon_body_only_left.png
    7915f7f1d6d1dc86f4bc999381b43172cdce09a5321a9fb6aded091956669ee3  weapon_restored_left.png
    65e6c12416ee8768653a98928494d3144b31ec50a64387fc3f0c684e223b5c3f  weapon_motion_live_right.png
