# Main character rendering decision: shared 2D rig, modular part atlas

**Decision:** Author future player skins as raster parts and equipment textures on the existing 2D rig. The rig is the stable base; the atlas is a replaceable visual implementation. Do not bake whole-character frames as the default and do not author everyday skin art by adding bespoke draw code. Keep the existing vector renderer as the baseline and fallback. This decision is for the art pipeline, **not** approval to change the V1 default, ship a skin, or move gameplay to the atlas branch.

## What stays fixed

- The motion solver, clip timings, normalized presentation clock, skeleton hierarchy, mirror convention and named hand/equipment mounts stay shared. Atlas regions do not define collision, hitboxes, combat reach, state or saved data.
- Asset contracts own the region rectangle, painted grip/pivot, axes, scale, intended layer and transparent padding. Default variations use the same registration; changed silhouettes are separately registered and checked. Never move a rig socket to compensate for a drifting generated image.
- Artist workflow: edit one reference PNG, keep guide marks and grids out, validate and pack offline using [the atlas lock kit](https://github.com/rua-den/void-rebirth/tree/feature/warrior-atlas-gear-lab/tools/visual/warrior_atlas_pilot/lock), then inspect from the normal game camera in Godot, both facings. Preview idle, run, attack/cast through recovery, and equipment changes using the same animations. No new GUI required to edit the raster source.
- Keep changing or reactive elements separate (bowstring, trails, particles, flash). A special illustrated pose can be an optional art swap, not a second clock or animation state machine. Keep the original stick silhouette and visual readability.

## Quality and release guardrails

Texture art is easier to iterate without changing code, not inherently sharper or faster. Vector and raster edges can both alias at game scale. Test the actual 1× viewport, camera zoom, subpixel rotation and dark backgrounds; use transparent padding and check texture filtering/mipmaps before changing colors or drawing thicker ink. Do not size-up all textures or enable expensive AA without measuring. See [Godot 2D antialiasing](https://docs.godotengine.org/en/latest/tutorials/2d/2d_antialiasing.html) and [CanvasItem texture filters](https://docs.godotengine.org/en/stable/classes/class_canvasitem.html).

League of Legends is not a reason to switch VOID REBIRTH to 3D: Riot's [Lee Sin art update](https://www.leagueoflegends.com/en-us/news/dev/dev-modernizing-the-monk/) describes a reusable 3D base mesh, rig and textures. The relevant principle is reusable movement and swappable art, not the same renderer.

As a V1 experiment, retain `--warrior-body-atlas` and `--grunt-part-atlas` independently opt-in; the Warrior flag does not change Mage. The [runtime A/B](REVIEW.md) supports prioritizing Grunt on rendering cost, not claiming a reliable Warrior FPS gain on its own. Measure real Win64 iGPU playback and 4× simulation throughput before a default change. If the atlas option fails, ship the stock renderer when it meets the release criteria; rolling back the skin path requires no save or gameplay migration.
