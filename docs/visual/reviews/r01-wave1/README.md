# R01 first-wave playtest

[Watch the continuous 15-second opening](opening-15s-1x.mp4) · [Wave 1 only](wave1-sword-1x.mp4) · [Gameplay frame](wave1-sword.png) · [Eight runtime enemy views](eight-runtime-views.png) · [Tick and UI receipt](capture.log)

The linked captures were recorded on the original runtime branch, based on main `340e2dbf4e319b317678a2fdca4bea711e5fadf6`. The recorded runtime tree was `6344fb9bdb01170da091d9bc3131c82609887cad` (published code commit `e70d2ff97f722fca0879961d4f4d554fce1b4977`). R01 pixels are byte-identical to art commit `066786cc26df5bd5c211bb24a0294e0c2930ad5d`; the scale edition follows `34a446a4369c406aebdc9b879ea1ec45d0405a98`. Review branch owner: VOID OC.

On W5 staging, launch the optional R01 preview with `godot --path . -- --r01-actor-art`. The normal launch uses stock actor art. To audition while using the W2 reward playtest, pass both `--w2-reward-playtest` and `--r01-actor-art` after Godot's `--` separator. The explicit `--stock-actor-art` override takes precedence.

### What plays

- New isolated profile → Base / Kane → Pack → equip first Bronze Sword → Start → Ashen Outskirts, normal Conquest. No injected spawns, altered stats, speed changes, camera edits or montage. The real entry scene and normal controls were used. Wave 1 naturally spawns three Grunts, not the whole bestiary. Wave 2 naturally starts after about 11.7 seconds. The short cut ends at that boundary, while the 15-second cut continues through the opening seconds of Wave 2. The receipts show two simulation ticks each frame at 30 frames/s and time scale 1.
- **Kane:** original R01 face and chest pixels registered to the animated stock head/torso. Limbs and fitted separate gear are still the canonical rig, not frames fabricated from a single image. Native run registered `combat_idle`, `run`, `slash_1`, `hit`. Visual scale 0.32 logical-to-world for this audition, based on the prior 96 px neutral reference; live height varies with pose. Camera projection and output resize naturally affect screen pixels.
- **Enemies:** one original 384 px cell per ID, rendered on live EnemyView at its feet pivot. All eight follow authoritative positions, mirror, flash, fade, and retain combat feedback. Enemy body art has **no articulated walk, strike or death frames**: it slides rather than steps. Stock clip bookkeeping/guard/HP/FX stays present. Check the normal-camera video before approving.
- **Isolated renderer check:** eight actual EnemyView instances (not a composite of PNG files), 43/43 checks covering ID/rect, height, stock body hidden, both facings/unchanged pivot, one shared texture, fallback for unknown ID, PNG. Registered heights: Swarmer 58, Grunt 78, Brute 132, Spitter 85, Shieldbearer 112, Hollow Warden 175, Mire Matron 135, Quarry Colossus 210. Fixture does not feed into combat.
- The recorded experiment left domain, collision, damage, spawning, progression, saves and move timing intact. Architectural/performance qualification, the other seven enemies in naturally reached campaign combat, complete GUT/CI and physical Windows/iGPU were outside the recorded review.

### Reproduce

Godot 4.8.stable.official.6b1d9928d, Linux / native X11, GL Compatibility / llvmpipe. Use a fresh XDG_DATA_HOME to avoid changing your profile. Headless can import but cannot capture these visuals.

```sh
godot --headless --editor --import --path .
XDG_DATA_HOME="$(mktemp -d)" godot --path . --resolution 1280x720 --fixed-fps 30 \
  --write-movie /absolute/output/wave.avi --script res://tools/visual/r01_review/capture_wave.gd -- --r01-actor-art
VOID_R01_SHEET=/absolute/output/eight.png godot --path . --resolution 1280x720 \
  --audio-driver Dummy --script res://tools/visual/r01_review/check_enemy_views.gd -- --r01-actor-art
```

Movie Maker captured the actual 1920×1080 viewport one native frame at a time. The slower software renderer is **not** a 30 FPS hardware benchmark. Master bus muted before game startup; both H.264 downloads omit audio. Trim at the recorded start and wave boundary; no frame interpolation or game-speed retiming.
