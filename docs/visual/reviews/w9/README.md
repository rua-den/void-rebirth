# Wave 9 native weapon and Skill Tree review

Godot 4.8.stable.official.6b1d9928d rendered the product scene at both window sizes from integrated revision `70f0d179715d74d9bcce24f3b358af6f442e8e02`. The renderer was OpenGL Compatibility on Linux with Xorg dummy and Mesa llvmpipe. The run is visual evidence under software rendering. Physical iGPU qualification was not run.

The capture driver opens a fresh disposable save, stages legal level 60 gear, then reloads it through the product scene. Each combat frame follows a real weapon-active contact in Cinder Steppe Farm with seed 11. The driver verifies the equipped family and tier and checks that the registered sprites are visible in the character's live rig. Both claw sprites must be present.

| Frame | 1280 × 720 | 1920 × 1080 |
|---|---|---|
| Tier II Saber · Crescent Slash | [720p](saber-t2-active-1280x720.webp) | [1080p](saber-t2-active-1920x1080.webp) |
| Tier III Saber · Crescent Slash | [720p](saber-t3-active-1280x720.webp) | [1080p](saber-t3-active-1920x1080.webp) |
| Tier II Hammer · Ground Slam | [720p](hammer-t2-active-1280x720.webp) | [1080p](hammer-t2-active-1920x1080.webp) |
| Tier III Hammer · Ground Slam | [720p](hammer-t3-active-1280x720.webp) | [1080p](hammer-t3-active-1920x1080.webp) |
| Tier II Claws · Pounce | [720p](claws-t2-active-1280x720.webp) | [1080p](claws-t2-active-1920x1080.webp) |
| Tier III Claws · Pounce | [720p](claws-t3-active-1280x720.webp) | [1080p](claws-t3-active-1920x1080.webp) |
| Maelstrom · available with one Skill Book | [720p](maelstrom-available-1280x720.webp) | [1080p](maelstrom-available-1920x1080.webp) |
| Maelstrom · after learning for 3 SP | [720p](maelstrom-learned-1280x720.webp) | [1080p](maelstrom-learned-1920x1080.webp) |

The Skill Tree records learned Maelstrom while Whirl stays in Slot 1. The additional file hashes and contact ticks identify the exact frames in this review. [Manifest](manifest.csv)

Run the capture script from a native display at least as large as the requested window. Use a new isolated data home containing `scratchpad` for each run.

```bash
export XDG_DATA_HOME="$(mktemp -d /tmp/void-scratchpad-w9-XXXXXX)"
godot --path . --resolution 1920x1080 --audio-driver Dummy \
  -s tools/visual/capture_w9_weapons.gd -- /absolute/path/to/frames
```
