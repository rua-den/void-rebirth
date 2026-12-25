# Drowned Abbey · native Godot review

These are native frames from the main scene, not concept art. The player, mobs, simulation warnings and UI share the actual game path. Each lossless WebP must match the RGB bytes of its source Godot PNG; see the [file and pixel manifest](manifest.csv).

| Scene | 1280×720 | 1920×1080 | What to inspect |
|---|---|---|---|
| World picker | [720p](picker-1280x720.webp) | [1080p](picker-1920x1080.webp) | Selected Lv40–50 area, Abbess and actual Tideward Helm / Drowned Rosary targets. |
| Ordinary formation | [720p](ordinary-1280x720.webp) | [1080p](ordinary-1920x1080.webp) | A stationary Totem and a living ally within its green, plus-marked 120-unit ring; quiet decorative water lines. |
| Drowned Prior | [720p](miniboss-1280x720.webp) | [1080p](miniboss-1920x1080.webp) | Named miniboss, mitre and bronze bell; separate hostile bell warning on the ground. |
| Abbess phase I | [720p](phase1-1280x720.webp) | [1080p](phase1-1920x1080.webp) | Tide orb in flight, living summoned support, current boss health and name. |
| Abbess phase II | [720p](phase2-1280x720.webp) | [1080p](phase2-1920x1080.webp) | Full-width hostile yellow Tidal Wave strip, its HUD label and distinction from healing and background water. |

## Reproduce

Use Godot 4.8 Standard and an imported checkout. The capture refuses a reused save path, headless renderer, or any output other than a native window. On Linux, give every size a fresh isolated user-data directory:

```sh
XDG_DATA_HOME="$(mktemp -d -t scratchpad-abbey-XXXXXX)" godot --path . --audio-driver Dummy \
  --rendering-driver opengl3 --resolution 1280x720 -s res://tools/visual/capture_campaign.gd \
  -- "$PWD/artifacts/abbey-720" area_05
```

Repeat at 1920×1080 in a new scratchpad. The tool seeds qualifying prior clears and wave checkpoints, promotes the Archer in the normal product menu, then enters each encounter with the normal Start command. For the boss imagery only, it holds the player alive and deliberately crosses the 55% threshold after photographing phase I. It never fabricates a warning or draws an actor outside the renderer. This is evidence of readability and event-to-view behavior, not of a natural clear, frame rate or Windows/Android/human acceptance. The [natural full-campaign test](../../../../../tests/measure/V101_RANK/measure_campaign_end.gd) runs separately and does not heal the player, force damage or skip waves.

## Captured evidence

Both sizes use the same selected product and capture script as gameplay checkpoint `1662f8fcb4b01f630a59bc7b495af05dc0533dd2`. The actual immutable clean source used to launch the renderer was `f7b3bed60e07345c5c93ef34004425d986efe7bd`; only documentation differs. Area boss data SHA256: `12fbbe05b861369d76c34f0ea75087c712cba9dd4e0456a562a2ff0c2252e4d9`. Native backend: Godot 4.8 Standard, Linux Mesa llvmpipe Compatibility/OpenGL. Both runs ended with the required five-frame success marker. The named Prior bell was captured at wave 10 tick 293; wave 21 phase I shows the genuine projected Tide Orb after separating 96 world units from the Abbess, at tick 499; phase II's warned line at tick 819. Window text size, wind/ripple pixels and damage labels can differ between native renders; the manifest records these actual JPEG-free captures. Detached flight identity and terminal cleanup are covered separately by integration and Fx tests.
