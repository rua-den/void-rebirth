# W24 Frontier fitted source preparation — review only

Parent source-prep checkpoint `238cddef565e70534d6bb0a910c9b961b11ae979`. Preserve original sources and archive manifests/cutout bytes; `fit_frontier_r01_candidates.py` reuses those exact 70 isolated source pieces, verifies original PNG digest, cutout atlas decoded RGBA digest, each reconstructed component digest (with left mirroring reversed for provenance), named host path and frozen host inventory. No duplicate extraction. The resulting packed atlas is a proposed node-local fit, not an actual Godot screenshot.

| Profile | Default proposed mounts | Held components | Review-only fit PNG SHA256 |
| --- | ---: | --- | --- |
| Phaser | 22 | none | `2b90c5ec3a0c39d3fbaee64b6b4ac778c22d30a9f96907b512198c94732d63cc` |
| Rift Keeper | 17 | combined maul #4 and duplicate shield disc #18 | `81efe1fd01ac3036f9992d88e14c9e30c51fe85f99048f036a410dd1212a9694` |
| Lesson Rift | 3 | none | `b3819ec3a4add4be2ffcd47766055fea6c9c6e2cb16baa33e15625c0f6ffb683` |
| Herald of the Void | 22 | spare shoulder #22 | `3daed5f165502d239baf3fd280173cda3b28407445fc2b3420f9ac51d6c75007` |
| Encounter Rift | 3 | none | `f6f2c2d40e7a588d95b0efc3a34bdc0a0a5a45710bd2f492f3d8ee1483c55b39` |

Actual source masks and atlas remaining foreground values are unchanged before resampling. The explicit node-local proposed bounds and rotations reference the frozen exact mount contract; the prior left cutout preflip is reused exactly once, never doubled. Default 67 parts uniformly rasterized at 3 pixels per local unit in isolated alpha-gutter rectangles. Source proportions and baked details remain caveats requiring native review. Exact host transforms, original stock body and motion authority are unchanged because no runtime files are touched. Phaser Eye and all three dorsal shards, Keeper Eye and live shield guard, Herald Eye/EyeB/CoreGlow and hidden scaffold, Lesson/Encounter hidden body and root-only three parts are explicit fit constraints. Only duplicate static paint is proposed for suppression in the future exact atlas mode.

Rift Keeper's source maul component remains HOLD. The separate optional maul preview demonstrates a split at source-local row82, both pieces turned head-down to match existing Haft/MaulHead local registration; this preview is NOT in default atlas selection, and those two stock props remain native until separately accepted. Source duplicate shield disc and Herald spare shoulder remain stored, not added as extra painters.

Reproduce:

```sh
PYTHONDONTWRITEBYTECODE=1 python -m unittest discover -s tools/visual -p test_fit_frontier_r01_candidates.py -v
python tools/visual/fit_frontier_r01_candidates.py phaser rift_keeper lesson_rift herald_of_the_void encounter_rift
```

Four review-packer checks PASS: deterministic output, no rectangle overlap, exact proposed mount count, explicit live-paint/root constraints and held maul/disc. Two full runs produced identical preview/manifest hashes. All five cutout previews and optional maul visually inspected. Native Godot framebuffer, exact motion/cues/scale/facing/death and real Area08 route parity all **NOT_RUN** for this checkpoint. No runtime atlas, registry, CI matrix, gameplay or performance change. After OC merge gate, one product branch may promote the exact approved candidate files and require genuine native evidence/independent review.
