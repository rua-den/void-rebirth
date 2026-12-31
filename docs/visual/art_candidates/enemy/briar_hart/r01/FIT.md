# briar_hart R01 source preparation — REVIEW_ONLY

The immutable source is byte-identical to archived commit `8a4cf96131f8bcee94fd901acfc3c1e8849ad331`, SHA256 `9a1e6260bbb3b70b1d22bbf56de56b3f7e83127909a69713b0a9c327586ab841`. This is a review-only candidate directory excluded by `.gdignore`; nothing is registered in the runtime atlas registry.

The actual 8-connected alpha≥32 foreground has exactly 20 isolated components; every source bounding box was checked and claimed once. All retained source alpha and color bytes are preserved before normal rotation/resampling; low alpha islands/fringe outside the identified foreground are discarded. No opaque normalization or repaint. Source bounds, exact existing mount paths, node-local proposed bounds, rotations and one-time local negative-scale correction are in `layout.json`; per-component pixel count and unscaled RGBA digest are in `fit_manifest.json`.

Reproduce from repository root using Python with Pillow, NumPy and SciPy:
```sh
python tools/visual/pack_canopy_r01_candidates.py briar_hart
```
Two back-to-back runs produced identical review atlas and manifest. Preview atlas: 768×629, 20 proposed mounts, SHA256 `75c11fd69eddf960b8fb9d4b30ca8d3e2fa466d8aa246605c12346856bd409cb`. No runtime texture or scene import is performed.

SOURCE_FIT_CANDIDATE: twenty separately masked components, source crown flipped for negative local X on left; separate five sac mounts retain original pulse and jaw. Keep MawGlow and eyes live; native overlap check required.

Conditional superseded stock paint and live paint requirements are explicitly listed in the proposed layout. They are NOT applied in this commit. Actual Godot fit, motion, cue alignment, attack/death, owner/advisor art and native review, CI and runtime acceptance are pending. No runtime profile count change and no performance measurement.
