# Live locked player adapter — V0.9

Owner authorization: after the V0.9 independent combat PASS, use the approved original character in real gameplay, not merely the audition lab. This is a candidate on the lab branch, not V1.0 and not a main merge.

## Runtime composition

`ArenaView` and rendered `ClassPreview` instantiate `live_player_rig.gd`, a compatibility subclass of the existing StickmanRig/PlayerRig. It preserves the public event/clock/identity lifecycle and builds exactly one `live_equipment_rig.gd` child; it does not instantiate the old class scene behind the new one. Historical PlayerRig scenes and their editor/QA tests remain available. Headless class-menu fallback portraits remain the old baked images (no renderer); live menu uses the new body.

The new body extends the unchanged equipment_v08 renderer and uses its actual 15 bones, 17 mount IDs, palette, naked feet and original geometry. No imported art or motion. `live_motion_sampler.gd` loads the validated locked motion overlay and samples authored controls, then solves fixed-length IK once. Live selection: combat_idle / mage_idle, distance-driven run, slash_1 / cast, hit, death. Dash remains an unarmed preview; other catalog actions and proposed classes remain audition content. No gameplay root motion, hitbox, projectile or damage hook.

Existing PlayerRig presentation timers, pending-action policy, priority (death > hit > action > locomotion), pause and global 1/2/4x clock remain. Idle/run/action/hit use control-space blends with the existing fade envelopes; the resolved event starts the visual acknowledgment, not damage timing. Death blends into its authored terminal pose and hides the held weapon (no drop/physics). Hit keeps the class weapon; no gameplay item-speed modifiers yet. Full actor identity is validated before facing from the resolved target anchor. No target selection or simulation command comes from facing. Every completed snapshot still contributes gait distance before its resolved event.

The old display_scale API is retained. Logical authoring pixels are multiplied by 0.2 inside the adapter; arena display_scale 2 gives a 0.4 world factor before the existing shell fit. This is a compatibility size choice, not a change to the locked proportions. World stride is the actual 520 * 0.64 * 0.2 * display_scale, not the legacy scene stride. Menu fit includes sampled action envelope; verify actual rendering and silhouette contrast.

## Equipment mapping

Only committed GearDisplay entries drive equipment. Warrior carries sword; Mage carries staff even for the same shared item template. Use original checked sword/staff polygon geometry, default colors, and known catalog tier palettes. The single current armor slot selects a light kit or heavier fit parts from the existing mounts; no baked clothes or boot stripe, no automatically invented helmet slot. Bone Charm / Ember Sigil / Void Shard are small separate mounted fit shapes. Unequip restores default prop, bare body and no trinket. Detailed legacy tier silhouettes, cape/hair, and local weapon-glyph effects are retained in historical editor scenes but not ported to this simple body in this pass. Existing arena/audio/FX event projection is unchanged. Custom bow, shield, gauntlet and scythe are still audition items, not newly playable equipment.

## Verification

See [candidate](../../../../docs/visual/reviews/integration-v09-character/CANDIDATE.md). Author ran offline geometry and source/tree checks, not Godot. Run the canonical suite manifest, normal F14 launch, actual menu and arena capture, matched facade traces against verified V0.9, and all existing lab smokes. Owner must review the actual in-game scale, action acknowledgment, equipment readability, transition quality and boss HUD separately. No release tag or main merge.
