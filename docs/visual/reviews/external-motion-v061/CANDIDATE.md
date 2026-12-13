# V0.6.1 — independent comparison clock fix

Role: Developer. Base `00656999881737841a4c1bd3982395b87cc839a2` (Milo's independent report). Status: REVIEW / runtime NOT_RUN. Narrow owner-authorized lab fix only.

## Prior evidence and scope
[Independent V0.6 review](../external-motion-v06/REVIEW.md) verified the actual Stableimage free demo import and fixed-length retarget in Godot 4.7.2: Walk 60 frames at 60 fps and Punch 120 frames at 60 fps; all five prepared source smoke runs passed; previous gameplay regression 428/428. However, the P1 comparison seam was a real defect: at the 1 s source wrap, the 0.72 s V0.5 Run was reset, producing 113.62/116.11 logical px ankle jumps. The demo contains Walk/Punch/Waving/Crouch, no Run. No license-restricted source, artwork or derived poses included.

## Fix
- Keep independently bounded reference and source times; advance both by the same elapsed interval and wrap each at its own period. Absolute scrub deliberately realigns from the source-local timestamp; relative stepping preserves reference phase. Stop both exactly at a one-shot end, replay both through either Space or Pause button. Loop scrub endpoint uses source phase zero for both imported panels.
- Label reference cadence explicitly; preserve authored V0.5 motion and source clip duration. No matching phase or speed-normalization mode is introduced. No edits to V0.5, converter, pinned vendor code, combat, assets, main or project settings.
- Avoid pinned runtime's post-entry autoplay setter by selecting manual playback before build, then use explicit play/pause/seek; set native loop mode to match the prepared clip. Warning elimination requires runtime confirmation.
- Extend smoke with actual lab instances and original synthetic 1-second loop / 2-second one-shot fixtures. All five speeds, source seam, multi-wrap, relative step, absolute scrub, pause, terminal clamp and button replay are tested, as well as actual reference ankle transforms. Existing real-source/native tests retained.

## Executed offline checks
Independent JavaScript reproduction of V0.5 gait and proposed clock arithmetic, not GDScript execution. Across the exact 0.999 -> 1.001 s seam, legacy ankle displacement right/left 113.0922 / 115.7044 logical px; independent clock displacement 0.4355 / 0.6739. These samples bracket the seam by 2 ms, unlike the review's exact discontinuity. 125 clock advancement cases across five periods and all five playback speeds; maximum arithmetic residual 1.332e-14 s. New synthetic smoke code has not run in Godot.

## Retest
Run existing V0.6 smoke both without a local source and with the exact already-licensed demo Walk/Punch preparations, then live lab. Record the synthetic clock checks and uninterrupted source wrap video; compare actual reference ankle positions across source seam at 1x and 0.25x; verify native/target source sync, final-frame hold, replay button and Space, and absence/presence of autoplay warnings. Rerun canonical regressions at the new commit. Prior test evidence does not verify this patch.

## Remaining
No Godot binary in author container: new runtime, smoke, warning check, video, canonical regressions and Windows NOT_RUN. External actual Run, foot planting after retarget, velocity continuity and weapon carry are still open. Keep V0.5 as working Run. The unarmed-source sword is only a socket demonstration, not a weapon carry or sword attack. The demo's license bars use in AI creations and standalone distribution; do not send source assets to AI or publish them. Do not buy the full pack without owner authorization and license review. Do not speed up Walk as Run. No production lock or merge.
