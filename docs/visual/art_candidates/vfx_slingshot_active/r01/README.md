# Slingshot active visual cue pack R01

**REVIEW_ONLY.** Existing game feedback is procedural, not missing or broken. The proposed raster alternative changes no runtime. Keep the stock path until a separate approval and in-game visual review. This pack defines no skill, cue emitter, attack range or duration.

- **slingshot_release**: projectile_released; detached trajectory.origin plus existing FxLayer source lift, never a guessed hand position. Only emitted launch rows; one per actual impact_index; suppress on missing origin/foreign scope. Presentation frames [45, 95, 100] ms.
- **slingshot_flight**: projectile_released; the visible forward tip is registered at e.to, the observed authoritative segment head; orient only to that sampled segment, no interpolation beyond it. Loop visual frames only while a flight with matching instance/index is admitted. Never spawn motion, infer velocity, expiry, retarget or hit. Stop immediately on terminal hit/miss or abort/clear. Presentation frames [50, 60, 50] ms.
- **slingshot_contact**: attack_hit; published projectile_contact_point plus captured flight lift (not the original aim). Only scoped, typed attack_hit with positive applied damage and correct origin family/action; no hit art on planned/exhausted/missed/cancelled/secondary rows; no duplicate launches or attack hits. Presentation frames [40, 80, 80] ms.

Use the ordered registration indices. Hide the optional drawing when cues are omitted, reduced, or cancelled. Existing numbers, flash suppression, scope IDs and pool budgets remain authoritative. No static forecast tick is a trigger.
