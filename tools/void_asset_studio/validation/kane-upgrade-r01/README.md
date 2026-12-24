# Kane R01 / appearance audition

[Full-body ImageGen candidate](kane-candidate.png) · [1920×1080 Godot lineup](lineup.png) · [native receipt](lineup.json)

**Review only.** New bare Kane still and eight existing R01 enemies in an isolated Godot project. No changes to W2, main, original art, actor rig, mounts, animation, equipment, collisions, combat or saves. Nothing here is a playable skin.

## What to look at
The circle head, narrow graphite body, bent-arm silhouette and bare rounded shin ends carry over. Purple eyes still read at 96 px. The chest diamond is clear in the source but barely a point at native size; the rim is broader and the palms rounder than in the live reference. The raster is close to the original form, not an exact tracing or proof of skeletal fit. It has no weapon. The stock sword in the first comparison is independent gear on the unchanged live rig. Overall head diameter is about 27.2 px at a 96 px candidate height, vs. about 28.3 px in the live crop (different raster and edge thresholds). Do not stretch the candidate to compensate or substitute the still for the rig.

|Subject|Proposed visible height|
|---|---:|
|Kane R01|96 px|
|Swarmer|58 px|
|Grunt|78 px|
|Brute|132 px|
|Spitter|85 px|
|Shieldbearer|112 px|
|Hollow Warden|175 px|
|Mire Matron|135 px|
|Quarry Colossus|210 px|

All enemy scenes retain original 384×384 cells, original pivots and one shared atlas texture. Heights include accessories. Scale is uniform. These are proposed sizes on this 1080p audition board only.

## Source and checks
- Source base: `34a446a4369c406aebdc9b879ea1ec45d0405a98`. One normal ImageGen retry at 03:05 ICT on 2026-12-25, returned a true-alpha PNG, no alternate generator or drawn fallback. Exact brief and three project inputs: [previous prompt/record](../kane-scale-r01/IMAGEGEN_BRIEF.md). That previous quota failure remains historical.
- Candidate is the unmodified generated PNG: RGBA 1119×1406, SHA-256 `189c3e0dcbd730ec18a2fd53ce7efa5d4f0904f35d2abb5a9f731481f3b2fe2e`. Original full nonzero-alpha bounds (33,0)–(1083,1391) include faint edge noise; alpha >32 bounds (208,162)–(738,1322) define the display region. Nothing was repainted, warped, or trimmed out of the source.
- Isolated graphical Godot 4.8.stable.official.6b1d9928d, Linux X11 + Mesa llvmpipe, GL Compatibility. Actual import and render returned 0. The eight scene registrations, eight heights, single enemy atlas RID, candidate texture and output dimensions validated. Driver V-Sync warning only. Screenshot SHA-256 `24b2304429c87c9864511f069d1062e84982042ef6d57dc9cb2a4943e35b612c`.
- Reproduce with a graphical display: `python render.py --out <fresh-dir>` in this directory (Pillow + Godot 4.8 Standard). The project is staged in a temporary directory.
- Appearance/scale owner approval: pending. Animated rig/part fit, native W2 integration, real combat, device performance, Windows and iGPU testing: NOT RUN. Existing 15-bone/17-mount animation contract unchanged.
