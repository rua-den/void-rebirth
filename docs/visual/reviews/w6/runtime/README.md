# Cinder Steppe: native main-scene capture set

Godot 4.8 Standard (6b1d9928d), Linux GL Compatibility, Mesa llvmpipe. Stock actor presentation and native 1× simulation ticks: no R01 launch flag or Kane replacement. Each WebP decodes to exactly the same RGB pixels as its original PNG. The [manifest](manifest.csv) records both file hashes and the decoded pixel hash.

| Live view | 1280×720 | 1920×1080 | What to inspect |
|---|---|---|---|
| Picker | [720p](picker-1280x720.webp) | [1080p](picker-1920x1080.webp) | Cinder selected; actual favored Tier II items, level band, boss and next wave fit. |
| Ordinary wave 4 | [720p](ordinary-1280x720.webp) | [1080p](ordinary-1920x1080.webp) | Wind-laid ash, charred silhouettes, ember fissures and independently animated actors. |
| Coal Warden, wave 10 | [720p](miniboss-1280x720.webp) | [1080p](miniboss-1920x1080.webp) | Named crown plate without elite status; ash-strike circle around its actual target. |
| Ember Khan, phase I | [720p](phase1-1280x720.webp) | [1080p](phase1-1920x1080.webp) | War Charge bar and straight line warning; decorative cracks are jagged, without the warning edge. |
| Ember Khan, phase II | [720p](phase2-1280x720.webp) | [1080p](phase2-1920x1080.webp) | Four Ember Storm circles. Thin outlines remain legible across the boss; the fills stay on the ground. |

## Reproduce

From a cleanly imported checkout with the pinned Godot and a native window, run the following for each size (PowerShell users can set the equivalent isolated Godot user-data environment). The driver refuses an existing save directory. On Linux supply a fresh absolute data path containing the word `scratchpad`.

```sh
XDG_DATA_HOME="$(mktemp -d -t scratchpad-cinder-XXXXXX)" godot --path . --audio-driver Dummy \
  --rendering-driver opengl3 --resolution 1280x720 -s res://tools/visual/capture_campaign.gd -- "$PWD/artifacts/cinder-720"
```

Repeat at 1920×1080 with a new root and output path. The driver runs the real product menu and World selection. It **stages** the previously cleared maps and the wave checkpoints, forces one damage event past the phase threshold and keeps the player alive for the phase-II shot. Positions, attacks, HUD labels, warnings and sprites are emitted by the live simulation/presentation. Ordinary and miniboss frames are separate genuine encounters, not a lineup or a composited image. These captures are not an organic clear, physical GPU benchmark or Windows/human approval.

The distinct simulation-frame markers observed at both sizes were wave 10 tick 143 (Coal Warden), wave 21 tick 28 (War Charge), and wave 21 tick 228 (Ember Storm). Both native invocations reported all five views, exited 0 and emitted no script errors. Use [the natural campaign probe](../../../../../tests/measure/V101_RANK/measure_campaign_end.gd) for balance; it never applies injected damage, healing or wave skips.

This set was recaptured after selecting the measured 72,000 HP / P ATK 90 Ember Khan record (area_boss_content.gd SHA-256: 34495251aee8a5ebb63b239a8198bc5392aad1bfa31dee53d0f1d2fe1cb720a5). Both sizes again reported exactly the five required views and the same simulation markers. The manifest hashes these specific generated frames; incidental scene particles need not reproduce byte-for-byte between native runs.
