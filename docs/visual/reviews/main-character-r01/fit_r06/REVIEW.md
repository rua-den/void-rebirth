# Main character R06 — targeted knee and upper-arm closure

**Review-only art polish; no runtime approval.** OC identified R05 proximal shin outline during run 0.053/0.107/0.373/0.427s, hollow knee/greave mouth and bare upper-arm/empty chest side cup during slash_1 0.225s. Owner requested continued quality work. R06 is one bounded source-only pass. Preserve approved R05 articulated heel/cuff and toe, 83px neutral compact silhouette, original source, same actual headless pose references, and conditional boot-off restoration. No new ImageGen, runtime code, animation/rig/authority, sockets, equipment slots, item mechanics, performance, or main changes.

## Exact evidence / source

- R05 checkpoint `fcb4ac1062162c4932fba46292b8949f0c76a0f7`, unchanged 13 source pieces→15 fitted plates based on approved source `33b79c217416afe870c0530634fa6c9128cbd467`, original ImageGen SHA256 `b32a0a001f955af99255da9d4ffcefd4fba65bf985695e4f5644cb7ab881b326`.
- Exact previous fitted atlas `../fit_r05/armor_r05_fitted_parts.png`, SHA256 `23f3e412e5a45ff2d3992dd3c9093c7474f7d44c5e2d185bd41eb5adf92e473a`; projected pose JSON SHA256 `7bdf7e95afed66d8fefbfcb2d240d5d3103476480b59ccf4331c8836debee557`. Actual pinned Godot headless original solved 30 rows stored in R05: 12 run phases of 0.64s clip, extra 0.2s, idle/slash, both facings. 15 bones / 17 original mounts. A and B use exact same R05 artist-space projection and original weapon basis/pivot/region/mount. No extra new pose extraction or runtime test required here; original R05 solve retained.
- R06 new `armor_r06_guard_overlays.png` is a **separate** 768×768 RGBA source-derived atlas. Nine overlay components only, no edits to R05 atlas or original ImageGen file. 4 matte padded linings from actual prior cuisse dark leather texture with canonical stock limb alpha fitted to corresponding projected segment; 4 closed protective planes cut from actual existing greave/bracer surfaces; one small existing chest-cutout shoulder backing from approved shoulder outer plate. All base components retained. Exact source polygons, texture sample boxes, regions, slots, pivots, logical dimensions and deterministic projected transform/ordering rules in `fit_manifest.json.guard_parts` and `guard_transform_formula`; no new stock socket or runtime registry.
- Chest owns arm linings, upper guards, side armhole closure; boots own shin linings and separate knee guards in addition to previous greave/heel/toe. Pants unchanged; gloves/hand still separately existing. Padded source shape physical overlay covers old purple rim; underlying body source **not** erased or globally made transparent. Source body original cap mask from R05 remains Y≥86 only on equipped boots. New shin lining has a rounded distal garment overlap Y86–93 beneath greave/boot, and stops at Y≥94, no extra cap exposed; upper lining uses existing upper-arm silhouette. New guards track existing projected segment directions, knee cap along bisector of adjacent thigh/shin, chest closure attached to actual torso aperture with existing chest transform. No rigid stretchy boot.

## Results

All measurements are logical-resolution raster projection alpha coverage. A is exact R05 previous art; B adds only R06 overlays. Sums across 30 pose/facing rows ×2 limb sides (not unique pixels across time).

| A/B measure | R05 A | R06 B |
|---|---:|---:|
| Whole masked shin outside actual wearable union (alpha32) | 7,514 | **0** |
| Proximal shin outside wearable union (alpha32) | 3,802 | **0** |
| Proximal shin outside opaque wearable union (alpha180) | 4,350 | **0** |
| Upper arm outside wearable union (alpha32) | 83,100 | **0** |
| Upper arm outside opaque wearable union (alpha180) | 83,814 | **0** |

- All 30 drawable heights at 0.32× match A/B exactly; neutral83px, run0.2 80px, slash0.225 78px. Same projected floor, pose, weapon and body; no claim unchanged hit reach compared to true original body (R04 projection materially changed reach).
- All **60** foot instances exact R05 boot hard-plate transform notes, sole maxY and heel/toe overlap metric; retained all 26 supported poses ground Y0, 34 lifted feet above floor, zero original foot-cap exposure outside garments, zero new lining/knee pixels below floor. Exact R05 toe flex preserved up to27.84°, source heel/toe unchanged.
- Closed knee plate geometrically overlaps cuisse at 12–257 and greave at 358–429 alpha32 pixels. Upper guard overlaps shoulder 43–169 pixels; may have zero geometric overlap with bracer at bends (0–28), but fitted leather lining covers underlying upper arm. This does not prove full physical interpenetration or animation continuity in native renderer. The side chest aperture visibly covered in slash with chest-bound source backing. Articulated seams remain.
- Both owned slots disabled (boots + chest): **30/30 A/B entire rendered images byte-identical** using the same source limbs, other gear and weapon. Independent screenshot panels show chest-off and boots-off separately. No new body source edit; bare arms/legs return exactly when overlays removed.
- Visual check: targeted exposed shin/upper-arm coverage and open knee/shoulder cup are substantially improved at the previously flagged samples. Uncovered **other** body portions (hands, head, occasional portions of thigh/forearm/rim outside target) remain intentionally unchanged. Some overlapping guard edges/padded silhouettes are visible on enlarged view; not an all-body armor fit certification.

## Owner review files

- `flagged-joint-closeup.png`: R05 vs R06 exact flagged run phases and slash, both facings.
- `comparison-idle.png`, `comparison-run.png`, `comparison-slash_1.png`: full character enlarged and at .32× both directions.
- `run-cycle-right.png`, `run-cycle-left.png`: all 12 run cycle phases, A versus B, same floor.
- `slot-off-proof.png`: equipped, boots off and chest off visual proof.
- `fit_run.log`, `fit_manifest.json`: exact source-derived overlay registrations and result table. `fit_r06.py.txt`: reproducible offline review fit. Copy into temporary .py then provide exact stock checkout root, R05 review folder, R06 output folder. Existing R05 references read-only.
- All results are **offline composited visual review only**. No R06 native framebuffer, game animation, all-family equip, performance, or gameplay cue/hitbox tests. Earlier native stock/R02 campaign does not validate R06. Native R06 HOLD; no production admission. Source R06 compact artist-space visual review does not imply native proportions or actual independent slot integration.

## Decision

Ready for OC/owner visual review of this specific polish. R05 foot evidence retained. Do not modify original body or commit to game runtime based on offline fit metrics. Any native lab using the exact metadata must independently validate baseline geometry, layers, slot off behavior, foot support, visible pose/weapon alignment and actual gameplay authority. No further polishing or new generation in this pass.
