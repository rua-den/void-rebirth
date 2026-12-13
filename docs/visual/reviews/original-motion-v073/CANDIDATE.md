# V0.7.3 Heroic Cast — developer candidate

Base: `991cf2bc31ba781261ee017a79ffc08aed69b248`, independent V0.7.2 review. Animation baseline: `590a825965087db38c28578e8e5d0424156fc84a`. Milo gave technical and iteration-level visual PASS for Slash, with a minor recovery note. Owner final approval remains pending. This is a separate reversible Cast candidate under the previously authorized three-clip polish; Slash remains exactly as reviewed and Run remains unchanged. No production lock or gameplay integration.

## Original pose changes

Only cast control poses change. All eight key timestamps, 0.72 s duration, endpoints, planted feet, body proportions, staff art, skeleton, grip and interpolation remain unchanged. Gather (0.110–0.200): a taller, calmer torso, staff held nearer the body while free hand rises separately. Lead (0.265): staff inclines forward as the casting arm opens. Release (0.317–0.350): free arm extends high/forward while staff grip stays lower; no VFX. Follow-through (0.390): off-arm begins a distinct return while staff settles more slowly. Recovery (0.490–0.720): hand retracts on its own path and returns to the original ready pose. Cast release here refers to the visual beat, not authoritative damage or casting time.

## Executed offline geometry

See [OFFLINE_CAST.json](OFFLINE_CAST.json) for dense 0.1 ms before/after staff polygon and pose metrics (7,201 samples per clip), preliminary variants, and gather-pose refinement. Selected the lowest sampled peak free-hand speed among 42 passing coarse gather variants, then dense rechecked. This is an authoring choice, not visual proof.

| Metric (logical pixels except speed) | V0.7.2 Cast | V0.7.3 Cast |
|---|---:|---:|
| Minimum wrist separation in 0.317–0.350 s | 0.47 | 131.67 |
| Minimum free-hand/staff clearance in release (9 px hand radius proxy) | -9.00 | 55.04 |
| Minimum free-hand/staff clearance across full clip | -9.00 | 4.52 |
| Minimum staff/head clearance | 30.98 | 34.82 |
| Peak staff tip speed (px/s) | 2606.02 | 1468.62 |
| Peak free-wrist speed (px/s) | 912.30 | 1144.70 |

No sampled modeled floor crossing or elbow reversal. Full existing geometry oracle: 50,800 samples, zero failures. The greater free-arm travel still entails a higher peak free-wrist speed; inspect near 0.221 (minimum hand/prop gap), 0.235–0.285 (lead/release), and 0.426 (free-hand recovery peak). Polygon distances are projected geometry, not a guarantee that forearm/staff silhouettes never overlap, or that the release feels forceful. No runtime rendered evidence yet.

## Verification

A/B lab compares exact archived V0.7.2 tracks to V0.7.3. Same renderer, shared clock, two scales, Body only toggle. Select Cast. Capture native 0.32x boards at 0.110, 0.200, 0.265, 0.320, 0.390, 0.490 and terminal 0.720, with and without staff. Record full one-shot at 1x and 0.25x both directions including terminal hold; no VFX. Inspect clear staff/free-hand roles, gather, release, recovery, actual shaft/arm/head overlaps, foot contact, grip and visual cadence. Verify unchanged Run and Slash, including prior Slash recovery note. Do not reauthor Slash.

```sh
godot --headless --path . --editor --import --quit
godot --headless --path . -s res://game/presentation/characters/production_lab/motion_v07/smoke_test.gd
godot --headless --path . -s res://game/presentation/characters/production_lab/motion_v07/polish_smoke.gd
godot --headless --path . -s res://game/presentation/characters/production_lab/motion_v07/heroic_smoke.gd
godot --headless --path . -s res://game/presentation/characters/production_lab/motion_v07/cast_smoke.gd
godot --path . res://game/presentation/characters/production_lab/motion_v07/polish_lab.tscn
```

Use pinned engine, canonical regressions and isolated checkout. Historical heroic smoke now verifies the old Cast parity against the frozen V0.7.2 checkpoint (because current Cast intentionally changed); all Slash assertions remain. New cast smoke checks current Run and Slash parity, Cast anchors/endpoints, actual staff geometry, both facings, release silhouette and controls. Original and polish smoke unchanged. Test exact implementation candidate and report errors, command logs, native screenshots, videos, technical and visual verdicts separately. Prior review is not a pass for the new candidate.

## Item speed and limits

See [proposed motion speed contract](../../MOTION_SPEED_CONTRACT.md). This is design-only: no stat, item, simulation, timing, movement, hitbox, or save changes. Author did not run pinned Godot, GDScript smoke, actual video or new regressions; NOT_RUN. Owner approval pending. No merge.
