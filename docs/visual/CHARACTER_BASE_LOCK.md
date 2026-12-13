# Character Base & Animation Contract — V0.8.1

Status: OWNER-AUTHORIZED DESIGN LOCK candidate; independent Godot verification and final visual acceptance pending. Not production integration or V1.0.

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
