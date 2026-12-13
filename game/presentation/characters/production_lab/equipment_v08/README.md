# V0.8 Equipment and full-motion audition

Status: isolated preview candidate; owner approval and Godot verification pending. V0.7.3 stays the verified baseline. No files under motion_v05 or motion_v07 are changed. This lab loads all 33 original clips and two drills, plus six independent authored equipment trial clips.

## Five provisional visual loadouts

| Proposed archetype (not locked class mechanics) | Visual equipment | New preview clips |
|---|---|---|
| Warrior | Sword / main_hand | Existing Warrior actions |
| Mage | Staff / main_hand | Existing Mage actions |
| Guardian | Sword / main_hand + shield / off_hand | shield_ready, shield_bash |
| Ranger | Bow / off_hand; draw string follows main_hand during draw beat | bow_ready, bow_shot |
| Brawler | Paired gauntlets / both hand markers | fists_ready, fist_punch |

All five use the same original 15-bone rig. These labels are fit-test archetypes only, not final class names or gameplay rules. No damage, projectile, input/combat state or item-stat changes. Bow string deformation is visual only; no arrow is spawned. Shield is an off-hand prop; it does not grant defense or blocking. Gauntlets are separate hand-mounted shapes, not a new body. Three new loadout carries are shared locomotion variations. Original reaction/lifecycle clips and existing class clips use their authored gear, not a universal weapon override.

## Mount contract
The original eight markers are kept: main_hand, off_hand, shoulder_r/l, head_slot, back_slot, vfx_body, vfx_feet. Nine additional real Marker2D nodes in the V0.8 extension: chest (torso), waist (pelvis), helmet_center (head center), forearm_r/l, leg_r/l, boot_r/l. 17 mount IDs total, 15 bones unchanged; legacy get_slot_count() remains 8. Head_slot is the crown/top attachment, not the helmet center. Back_slot remains the mount for a cape/backpack proxy; cloth physics, cape art and layering are later work. Armor fit toggle displays original geometric proxies for chest, belt, helmet, bracers, thigh armor, boots and shoulders. These are fit tests, not a final costume or equipment mesh. Left/right are anatomical slots that mirror with facing. Parts are child nodes with independent art and depth; no new body texture.

## Lab
```sh
godot --headless --path . --editor --import --quit
godot --headless --path . -s res://game/presentation/characters/production_lab/equipment_v08/equipment_smoke.gd
godot --path . res://game/presentation/characters/production_lab/equipment_v08/equipment_lab.tscn
```
F6 in equipment_lab.tscn. Select all 41 entries, choose loadout for locomotion, Armor fit / Body only, Mirror, speed 0.25–4x, scrub, step and Replay. Close-up plus native 0.32x. The actual item-speed design remains [a proposal](../../../../../docs/visual/MOTION_SPEED_CONTRACT.md); lab speed is playback only. Test all 101 clip/loadout combinations (six locomotion choices x 12, 23 other baseline entries, six new entries), both facings. Original smokes and canonical regressions still apply. See [candidate](../../../../../docs/visual/reviews/equipment-v08/CANDIDATE.md).

## V0.8.1 character base lock candidate

Owner-authorized design: black body and head #17171C, subtle dark-graphite far limbs #29292F, facing-invariant color. Bare shin ends in a continuous rounded tip instead of the horizontal foot capsule. Original heel/toe support equations and ankle/boot anchors remain intact; the visible contact point is now vertically below the ankle and requires native gait review. Armor defaults OFF; boot is separate muted fit geometry, no permanent purple foot stripe. Five provisional weapon pairings, all 17 mounts, 15 bones and dimensions remain. See `character_lock.json` for the machine-readable palette, geometry, mount and 41-entry animation metadata contract.

`locked_motion.gd` applies only the three validated visual pose overrides in `lock_overrides.json` to the audition library. Mage/Warrior drills consume the corrected source tracks; all durations, endpoints, other motions and old source files remain unchanged. `motion_rate.gd` and `get_animation_stats/sample_phase` define independent attack/cast/move/fixed presentation timing channels (neutral 1.0). Actual item modifiers and combat timing are unchanged. Use the same lab and five old smokes plus `base_lock_smoke.gd`. See [candidate](../../../../../docs/visual/reviews/equipment-v081/CANDIDATE.md). Historical V0.8 evidence is not verification of the V0.8.1 renderer.
