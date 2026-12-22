# Tier 3 Dagger active VFX R01

**REVIEW_ONLY.** Separate, original event-bound presentation roles; held sprite contains no VFX. No runtime binding, skill, hit, trajectory, cost, durations, timers or gameplay changes. Each phase is a single quad at a time; multiple shape accents are baked into individual effect frames, not a new pool. Respect actual hit, release/terminal identity, cancel, reduced-effect and attempt reset exactly.

- dagger_contact: attack_hit; resolved target chest at each individually confirmed damage-bearing dagger contact index. Only scoped, typed attack_hit with positive applied damage and correct origin family/action; no hit art on planned/exhausted/missed/cancelled/secondary rows; no duplicate launches or attack hits. Presentation-only frame windows (ms): [40, 80, 80].
