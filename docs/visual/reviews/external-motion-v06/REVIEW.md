# VOID REBIRTH — V0.6 external motion verification

**Candidate:** 03b7ce0002a5c2bca3c567f6f1208e82ecef396e. **Control:** authored V0.5 f417f718f2a5add70829ddf6a989cccc40ede09b. Independent Tester, pinned Godot 4.7.2, Linux Compatibility/X11. No implementation edits.

**PASS as an import/retarget experiment on the actual publisher demo. FAIL as a clean V0.5 comparison harness. External Run and production motion acceptance: NOT_RUN.**

## Source and scope

Downloaded only the [publisher’s free demo](https://stableimage.itch.io/2d-modular-stickman-animation-pack-50-animation). ZIP 84,889 B, SHA-256 8578c3586bbc6919bf7e792f09f7681cb8e697ee0214e1724defee58568d665f. Animation.json SHA-256 ddfae50e7184240b94710c754572c94d7c841cb40274aea300f3f2984ea6e61e. Under stickman/action_pack_1/: stick_man_punch, stick_man_walk, stick_man_waving and stick_man_crouch. **No Run** in the ZIP. The full catalog is not the demo. The archive readme permits project use and modifications, but bars standalone distribution and use in AI creations. This is deterministic local engine verification, not asset generation; no archive, art, derived poses or new assets are published. Normal three-way evaluation footage was delivered privately.

The candidate adds 16 paths (isolated lab, converter, vendored runtime, docs). Existing rig, V0.5 gait, main-scene code, gameplay, hitboxes, saves and settings are unchanged. Local source is ignored. No plugin activation. The lab's raw-PNG/JSON loading is not a proven export contract.

## Executed checks

- **Stableimage Walk:** default 13-layer map and native atlas accepted. 60 frames at 60 fps / 1.000 s; 258 smoke poses, zero failures. Godot captured ten continuous source cycles at 1×, ten mirrored at 0.25×; close and 0.32×. The right panel is the existing procedural body following the native clip, not just the same sprite duplicated. They share limb timing and heel roll, but arm overlap and boot/stride shape differ. Walk is not a Run and should not be sped up as a substitute.
- **Stableimage Punch:** 120 frames at 60 fps / 2.000 s; 498 samples, zero failures. At 0.80 s native and target both show a legible extended punch at game size; target proportions/torso change the silhouette. Captured normal and mirrored slow one-shot. Terminal hold and Space replay pass. This is not evidence for a sword attack, hitbox, or a locomotion transition.
- **Upstream examples:** pinned AATTAAI Walk fast, Punch and Push with Kick passed with 178 / 498 / 498 samples. Godot rendered both panels for all three. These are not Stableimage Run. Fresh clone without prepared source passed 16 synthetic samples and correctly labeled real source NOT_RUN. Godot emits autoplay-after-scene-entry warnings during native builds; explicit play and seek worked. Five speeds, 60 Hz step, seek/pause, mirror and one-shot replay were checked separately.
- **Contact/equipment:** Walk lowest modeled sole was ~0.0028 px below the guide and peak simultaneous clearance ~5.78 px. One estimated/calibrated floor is not planted-foot lock or world movement. Loop positions meet, but 1 ms one-sided differences change speed by ~100–135 logical px/s at heel/toe endpoints. The wrist/grip matches exactly and mirrors (tip residual <0.00013 px), but the forearm points the mounted sword down by the shin during the unarmed-source gait (min tip clearance ~7.86 px). This proves the attachment, not a usable weapon carry or body-overlap clearance.

## P1: preview reference has a false Run seam

The left V0.5 reference inherits the wrapped source time: external_lab.gd wraps by the source duration and then samples old Run at that value modulo 0.72 s. At the demo's 1.000 s seam the left panel jumps from V0.5 phase ~0.280 s to zero. Exact pose difference: **116.11 logical px at the left ankle, 113.62 at the right ankle** (~37/36 px at 0.32×). This is a comparison clock defect, not a regression in actual V0.5. Drive the reference from an independent continuous clock; label native cadence separately from an optional matched-phase comparison. Do not change gameplay speed for the lab.

**Next:** keep V0.5 as the working Run. Try one licensed actual Run, on the same rig and floor at matched visible size, before buying/adopting a catalog. Check motion/velocity and feet before cosmetics. The earlier Run↔strike join and broader combat, export, native Windows testing and owner approval remain NOT_RUN here. No merge or asset purchase.
