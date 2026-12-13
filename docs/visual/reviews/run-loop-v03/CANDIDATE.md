# Run-only V0.3 trial — developer candidate

Base: 28125be9191d0825b14d0af56df4d252963e5090. Owner authorization: improve Run first; do not expand states or replace concept. No change to any other clip, artwork, bone hierarchy, slots, gameplay, engine pin, or main.

## Change
The V0.2 loop rotated five poses and projected all frames onto the floor. The owner rejected the result as stiff/zombie-like. This candidate is an in-place running trial with two alternating 0.22 s support intervals and two 0.14 s flight intervals in a 0.72 s cycle. Thirty-seven baked samples (including matching loop endpoints) use two-link leg IK with the knee forward, a smooth ankle recovery trajectory, authored vertical pelvis motion, contralateral arm swing with restrained amplitude, and stable head orientation. The run-only contact contract is in core_motion.json. During flight the projection only prevents penetration; other clips retain their previous policy.

The lab shows moving belt marks at a *preview-only* 350 logical px/s, synchronized with actual clip time, mirror, pause and playback speed. A stance ankle moves backward in actor space as the belt moves backward; it is not a stationary world-space foot lock. This is not a simulation speed or gameplay change.

## Executed offline checks (author, not Godot)
Exact committed WebP and profile input checked; 721 samples at 1 kHz on the authored 37-key loop using forward kinematics and visible alpha support. Max declared stance foot gap 0.000 logical px; maximum pre-projection correction 0.1864; maximum virtual belt ankle deviation 0.0819; peak flight 10.0374; stage support height 311.1714 and half-width 147.5443. Maximum sampled leg reach was 95.29% of summed segment lengths. Loop endpoints match. Offline contact sheet and looping assembly inspected, but no subjective motion approval claimed. This is a mathematical/asset reconstruction, not an engine frame capture. The changed repository validator and expanded smoke have not yet been executed in Godot; optional exact RGBA variant was not exercised.

## Required independent retest
1. Pin exact candidate SHA; run Pillow validator, clean Godot import and full existing smoke. Inspect actual stance, mirrored foot, two flight phases and belt synchronization at normal and 0.25x playback; capture the actual 98 px-scale and close-up Run only.
2. Compare V0.2 Run and candidate at matched scale against owner turnaround/action pose. Evaluate weight, push-off, swing recovery, stride silhouette, cadence, visible seams, foot sliding relative to belt, and at least ten consecutive loop boundaries. Do not approve based on numeric checks.
3. Run canonical gameplay regressions; verify unchanged other clips and asset hashes. Report results at the exact SHA. Do not regenerate concept art or implement additional animations until owner accepts this Run.

Status: REVIEW, engine import/smoke/render, optional RGBA, full regressions and owner acceptance NOT_RUN. Existing front-body cutout and visible seams remain known limits; no production lock.
