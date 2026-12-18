# Warrior animation atlas viewer

Editor-only scene: `res://tools/visual/warrior_atlas_pilot/viewer.tscn`. Open it in Godot 4.7.2 and press **F6**. F5 still starts the game. The viewer remains outside the export allowlist.

- Scroll or press +/-: zoom about the pointer or view center, from 30% to 375%. Drag left/middle mouse over the grid to pan. Reset view restores the original framing.
- Pick a motion, pause/play, scrub, change rate, mirror, or show the rig sockets. The pose sampler and gear pivots are the existing lab rig; neither zoom nor pan changes animation data.
- Drop **one local PNG** into the desktop window. Choose **Full gear atlas** for a 1024×384 packed sheet or the correct slot for a lock-sized cell. Use [Atlas Lock 01](lock/README.md) and the [tier-up prompt](lock/TIER_UP_PROMPT.md) before generating or registering art.
- Viewer validates PNG header, size, transparency margins, silhouette drift, grip coverage and the bowstring corridor before preview. Rejected files leave current art unchanged. Preview changes stay in memory and never overwrite repository files. A correct-looking grip still needs visual review.

## Verify

```sh
godot --headless --path . res://tools/visual/warrior_atlas_pilot/viewer.tscn -- --self-test
godot --path . --audio-driver Dummy --resolution 1280x720 --fixed-fps 30 res://tools/visual/warrior_atlas_pilot/viewer.tscn -- --self-test --record-dir /absolute/output
```

The smoke exercises the GUI zoom/pan handlers, zoom pivot, reset, playhead, mirror, full sheet and single-cell loads, and rejection of an invalid file size. For the OS-level drag action the window signal is wired and the handler is exercised; manually test Explorer drag/drop on Windows separately. Captured on native Godot Compatibility / Linux software renderer; capture is not a performance result.

The game remains a 1920×1080 logical 16:9 canvas. The viewer works as a scaled window at 1280×720 or 1920×1080; no production quality preset, shipping resolution, or V1 gate is changed by this tool.
