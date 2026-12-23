# Tier 2 Wand active VFX R02

**REVIEW_ONLY.** Separate, original event-bound presentation roles; held sprite contains no VFX. No runtime binding, skill, hit, trajectory, cost, durations, timers or gameplay changes. Each phase is a single quad at a time; multiple shape accents are baked into individual effect frames, not a new pool. Respect actual hit, release/terminal identity, cancel, reduced-effect and attempt reset exactly.

- wand_contact: attack_hit; actual scoped target contact, with the existing resolved lift. Only scoped, typed attack_hit with positive applied damage and correct origin family/action; no hit art on planned/exhausted/missed/cancelled/secondary rows; no duplicate launches or attack hits. Presentation-only frame windows (ms): [60, 120, 140].
- wand_flight: projectile_released; the visible forward tip is registered at e.to, the observed authoritative segment head; orient only to that sampled segment, no interpolation beyond it. Loop visual frames only while a flight with matching instance/index is admitted. Never spawn motion, infer velocity, expiry, retarget or hit. Stop immediately on terminal hit/miss or abort/clear. Presentation-only frame windows (ms): [50, 60, 50].
- wand_release: projectile_released; detached trajectory.origin plus existing FxLayer source lift, never a guessed hand position. Only emitted launch rows; one per actual impact_index; suppress on missing origin/foreign scope. Presentation-only frame windows (ms): [45, 95, 100].

R02 updates commit/tree metadata labels only; source frames, normalized pixels and atlas identical to R01.
