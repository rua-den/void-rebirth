# caster R01 source preparation — HOLD_MATERIAL

The immutable source is byte-identical to archived commit `c20f3a271426332d5cb23cab64f5bc5370191165`, SHA256 `fe728e950bd00ddbf21bfba139d796d9c008a8d46e7c5bb215fef3a6858406b9`. This is a review-only candidate directory excluded by `.gdignore`; nothing is registered in the runtime atlas registry.

The actual 8-connected alpha≥32 foreground has exactly 17 isolated components; every source bounding box was checked and claimed once. All retained source alpha and color bytes are preserved before normal rotation/resampling; low alpha islands/fringe outside the identified foreground are discarded. No opaque normalization or repaint. Source bounds, exact existing mount paths, node-local proposed bounds, rotations and one-time local negative-scale correction are in `layout.json`; per-component pixel count and unscaled RGBA digest are in `fit_manifest.json`.

Reproduce from repository root using Python with Pillow, NumPy and SciPy:
```sh
python tools/visual/pack_canopy_r01_candidates.py caster
```
Two back-to-back runs produced identical review atlas and manifest. Preview atlas: 768×122, 14 proposed mounts, SHA256 `77a717ad32be25da2e585d235eda209f235b32b17609765a1afc7fc20be46c5f`. No runtime texture or scene import is performed.

HOLD_MATERIAL: flat cel/vector treatment vs approved painted Spitter; source useful as identity reference, not shipping-ready. Gland already includes quills and spots; do not double-paint. Eye source recess requires native fit test; keep live Eye and MouthGlow.

Conditional superseded stock paint and live paint requirements are explicitly listed in the proposed layout. They are NOT applied in this commit. Actual Godot fit, motion, cue alignment, attack/death, owner/advisor art and native review, CI and runtime acceptance are pending. No runtime profile count change and no performance measurement.
