# W24 Frontier source-only candidate preparation

Owner-approved source recovery and preparation; base `51b0c5a590e4f8f003464e0db10768e561a4e17b`. Retire this isolated branch after OC integrates or supersedes the reviewed sources and derived intake. No shared registry, source rig, gameplay, fallback, or performance changes.

Each source PNG, generation receipt and .gdignore is copied as its already-archived Git blob, unchanged. Reviewed deterministic alpha threshold 32 / 8-connected segmentation accounts for all foreground pixels and excludes low-alpha haze. Original alpha and colors of retained pixels are identical. The per-profile manifests map exact unique visible host paths and stock local bounds to proposed cutouts; source anatomical pivots are NOT certified. Candidate images contain isolated original-alpha components only, with the left pillars and left glyph canonicalized into local orientation before host mirroring. Unmapped parts are retained as HOLD spares, not hidden/runtime registrations. No generated replacement or art invention.

|Exact profile|Source checkpoint|Components|Named proposals|Status|
|---|---|---:|---:|---|
|phaser|3a3fc56|22|22|HOLD native fit; embedded eye/horns vs live cues|
|rift_keeper|5947fea|19|17|HOLD maul split and embedded shield disc vs live cue|
|lesson_rift|47a765c|3|3|HOLD native root-facing/aperture/scale|
|herald_of_the_void|9b584ed|23|22|HOLD duplicate shard relief, shoulder and live core|
|encounter_rift|9f44290|3|3|HOLD native root-facing/aperture/scale|

Reproduce from repository root: Python 3 with Pillow, numpy, scipy.

```sh
python tools/visual/prepare_frontier_r01_candidates.py phaser rift_keeper lesson_rift herald_of_the_void encounter_rift
python -m unittest discover -s tools/visual -p test_prepare_frontier_r01_candidates.py -v
```

Actual local result: 3 tests passed; all 70 source components accounted, 67 visible named proposals, source digest negative case rejected, reconstructed original RGBA pixel values unchanged, zero packed rectangle overlap, mirrored-root mapping checked. See each frontier_manifest.json for digest, source pixels, host contract and explicit caveats; frontier_preview.jpg is a static cutout preview, not a Godot framebuffer.

Next: independent native fit/pivot adjustment, exact silhouette and live cues, stock fallback/restoration, genuine gameplay/phase/attack/death lifecycle, route and CI parity. Godot rendering, performance, and Windows device qualification: NOT_RUN. This packet does not advance the count of shipped atlases.
