# weeping_stag R01 source preparation — REVIEW_ONLY

The immutable source is byte-identical to archived commit `8578261f60634f06d7a30e8f566a226bbe3caf80`, SHA256 `02c0bd6013e52bdf1c88345b7201e93204589a92ce4e157abc3dfbee4eac0964`. This is a review-only candidate directory excluded by `.gdignore`; nothing is registered in the runtime atlas registry.

The actual 8-connected alpha≥32 foreground has exactly 23 isolated components; every source bounding box was checked and claimed once. All retained source alpha and color bytes are preserved before normal rotation/resampling; low alpha islands/fringe outside the identified foreground are discarded. No opaque normalization or repaint. Source bounds, exact existing mount paths, node-local proposed bounds, rotations and one-time local negative-scale correction are in `layout.json`; per-component pixel count and unscaled RGBA digest are in `fit_manifest.json`.

Reproduce from repository root using Python with Pillow, NumPy and SciPy:
```sh
python tools/visual/pack_canopy_r01_candidates.py weeping_stag
```
Two back-to-back runs produced identical review atlas and manifest. Preview atlas: 768×906, 23 proposed mounts, SHA256 `b9f889690185ca8d4da2bedfcf027b035affb4a09d148b1cfa293abad235609d`. No runtime texture or scene import is performed.

SOURCE_FIT_CANDIDATE: 23 source masks, full fictional sword on existing Steel registration like approved Warden; keep BladeFire, CoreGlow/phase effects and enrage-only horns independent. Crown and belt overlap needs native review; left antler preflip compensates negative mount scale.

Conditional superseded stock paint and live paint requirements are explicitly listed in the proposed layout. They are NOT applied in this commit. Actual Godot fit, motion, cue alignment, attack/death, owner/advisor art and native review, CI and runtime acceptance are pending. No runtime profile count change and no performance measurement.
