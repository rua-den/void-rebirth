# Tier 3 Sword active VFX R01

**REVIEW_ONLY.** Separate, original event-bound presentation roles; held sprite contains no VFX. No runtime binding, skill, hit, trajectory, cost, durations, timers or gameplay changes. Each phase is a single quad at a time; multiple shape accents are baked into individual effect frames, not a new pool. Respect actual hit, release/terminal identity, cancel, reduced-effect and attempt reset exactly.

- sword_contact: attack_hit; the confirmed stock SLASH apex e.to (resolved victim chest), NOT slash_center. Align the rightmost painted edge to this point; rotate only by the existing attacker-to-target bearing. Only scoped, typed attack_hit with positive applied damage and correct origin family/action; no hit art on planned/exhausted/missed/cancelled/secondary rows; no duplicate launches or attack hits. Presentation-only frame windows (ms): [45, 95, 100].
