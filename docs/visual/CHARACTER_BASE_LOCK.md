# Character Base & Animation Contract — V0.8.1

Status (2026-12-15): integrated V1 body/motion design lock at `3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158`. Preserve the body/mount/motion contract; this is not final owner art or native release acceptance. [Authoring lock JSON](../../game/presentation/characters/production_lab/equipment_v08/character_lock.json) remains a reference. Runtime uses [promoted rig](../../game/presentation/characters/runtime/rig/), [motion](../../game/presentation/characters/runtime/motion/), [library](../../game/presentation/characters/runtime/data/library.json) and [overrides](../../game/presentation/characters/runtime/data/lock_overrides.json). Do not import lab into runtime or redesign body to fit new gear. V0.9.4 bounded stroke/rim and later live-only ink are documented adjustments; preserve proportions, fills, sole/grip envelope and mounts. Stock default; optional atlas is not a new body lock.

Canonical machine-readable contract: [character_lock.json](../../game/presentation/characters/production_lab/equipment_v08/character_lock.json). Future agents must not redesign the body to fit equipment or silently change locked fields. Keep the existing original V0.5 solver and V0.7.3 source library intact.

| Field | Lock |
|---|---|
| Body | Original articulated stickman, no external artwork or motion |
| Head, torso, near limbs | #17171C |
| Far limbs | #29292F; restrained depth cue, no recoloring on facing flip |
| Bare legs | Continuous dark rounded shin ends, no separate horizontal shoe bar or colored stripe. Preserve hidden heel/toe math. |
| Gear | Armor OFF by default, item artwork independent of body color and dimensions |
| Proportions | Head radius 40; torso 86; neck/head 41; arms 56/50; legs 76/76 logical px |
| Coordinates | +X forward, +Y down; mirror X, retain anatomical side IDs |
| Rig | 15 bones, eight legacy markers, 17 total equipment mounts; same parents and offsets |
| Equipment | Sword, staff, sword+shield, bow, paired gauntlets. Five provisional archetypes; class names and mechanics not final. |
| Motion | 39 individual clips + two drills; stable IDs, duration, loop, equipment, ready/dead endpoints |
| Animation stats | Neutral rate 1.0; 9 attack_speed, 2 cast_speed, 3 move_speed gaits, 27 fixed entries |

Use named mounts for weapons, head, chest, waist, shoulders, arms, legs, boots, back and VFX. No permanent clothing or shoe silhouette on naked body. Actual boot anchors remain at the ankle; bare rendering extends a round shin tip to the existing sole envelope at ankle X. Visual contact may differ from the old heel/toe drawing and requires native gait inspection. Equipment fitting shapes and their colors are not final item art.

Use get_animation_stats, sample_phase and motion_rate.gd for normalized presentation time; see [Motion speed contract](MOTION_SPEED_CONTRACT.md). Combat owns legal actions, damage and resolved timing. Movement phase derives from actual distance and authored stride when integrated. Fixed entries (including guard/channel, jump/dash, reactions, lifecycle and drills) are not automatically scaled by item rates. No damage event, class mechanics, stat stacking/caps/tick rounding or final balance is defined here.

V0.8.1 uses a validated overlay for cast_release, combo_3, heavy_slash; existing drills consume corrected source motion. Run, Heroic Slash I, Heroic Cast and all other sources unchanged. No timing/ID changes, no new states.

Remaining gates: exact-SHA engine verification, both-facing framebuffer palette and bare-foot contact, remaining visual findings, full owner action review, final class naming/gear art, actual gameplay/stat integration, target Windows. Owner-authorized design lock does not certify these. No main merge.

## V0.9.4 — owner-authorized bounded thickness revision (candidate)

The owner explicitly defers environment/map art to V2 and requests a 5–10% fuller character and slightly thicker outline, not a redesign. This narrow drawing revision supersedes only the V0.8.1 stroke widths in the current production equipment renderer and its live/weapon descendants; the original motion_v05/v07 baselines and source clips remain unchanged. The canonical JSON records the new candidate widths. Native visual acceptance remains pending.

- Shared body stroke multiplier 1.075: torso 22.575, neck/upper arm 16.125, forearm 15.05, thigh 19.35, shin 17.2 logical px. Head radius 40 and hand radius 9 unchanged. Bone lengths, 17 mounts, poses, color fills, gear transforms and animation clocks unchanged.
- Bare shin visual cap radius 8.6; shift only its draw centre up 0.6 logical px to preserve the original 8 px contact envelope. Hidden heel/toe and bare_tip() remain untouched. No shoe bar or stripe.
- Live-only rim remains #6B6078, added capsule diameter 3.3 logical px (+10% from 3.0). No new draw calls or nodes. The body width plus rim increase stays under 10% for the changed limb/torso strokes; no overall character scale change.
- Keep original floor from V0.9.2. V0.9.3 floor experiment is deferred with evidence, not shipped to V1.0. Review native gameplay, menu/HUD, original-pixel Warden fit, gear fit and labs before final owner lock. If not visually accepted, report rather than silently widen further.
