# Milo — V0.9.1 live presentation fix verification

**REVIEW / new runtime NOT_RUN.** Owner approved fixing all four findings from the V0.9 live review. ChatGPT implemented; Milo independently tests and reviews. Do not edit implementation/test expectations, add gameplay, reverse merge or declare V1.0.

- Branch: `feature/production-character-lab`
- Exact new implementation candidate: `0ae4f393413dc452b25586441e0276be4af791e4`
- Base: `b2bb1e9c3f9823eed9d9aae3a0e5cf74df7b0cd3` (independent report and evidence for implementation `7f1c8ee2f3b61541cea985bbe04f73c0ebc053eb`, 704/704 historical PASS)
- Main must remain `029915647a2eb513ce675f76816e5087f088eeca`.
- Read [V0.9.1 candidate](reviews/integration-v091/CANDIDATE.md), [V0.9 live independent review](reviews/integration-v09-character/INDEPENDENT_REVIEW.md), [canonical workflow](../REVIEW_HANDOFF.md).
- Test exact candidate or docs-only descendant after confirming implementation parity. Preserve prior evidence. Author verified the 11-path diff allowlist only; no Godot binary or target Windows GPU in author environment. All new runtime tests NOT_RUN.

## Required closure

1. **V09-LIVE-01:** controlled two-cue right→left and left→right at 0.17 s for Warrior/Mage; active action/hurt direction, actual socket transforms, elapsed time and pose unchanged while queued. Newest pending cue owns its direction, only apply on promotion/immediate action start; expire at existing TTL without a flip, clear on death/retry, reject stale actor/generation; movement snapshots cannot mirror active action/hurt, and pause freezes the pending timer. Reproduce seed-1 natural 4× Mage wave 8 / tick 5714 and inspect surrounding native frames. Verify active and new action transitions, and preserve gait distance and event/FX timing.
2. **V09-LIVE-02:** subtle live-only rim under original body fills, no color/proportions/bare foot/gear lock changes. Native normal menu (both cards and hero) and arena at 1×/4×, both facings; review against dark floor and any rim artifact or new foot stripe. Actual normal and defeated HUD must show a neutral still from the locked rig (correct class weapon, no continuous animation/update), not baked armored art. Headless fallback remains separate.
3. **Warden P2:** verify actual wave-30 pre-reveal/reveal, boss and health bar not under HUD; raised blade and enrage if reproducible. Check conservative fit against actual visual extent, native legibility, no unnecessary jump on reveal and ordinary waves/boss-free farm return to prior fit. Arena camera fit may shrink only boss-wave presentation; no spawn/actor-coordinate change.
4. **Regression:** pinned clean Godot 4.7.2/GUT, full canonical 29 suites/77 scripts (five new tests, expected 709 if previous count unchanged; actual count authoritative), F00 negative controls, F14 normal launch, all six motion/equipment smokes and custom weapons. Repeat the six matching seed-1 Warrior/Mage ×1/2/4 traces and both actual ArenaView ×4 traces against verified 7f1c8ee baseline, plus 30-wave earned progression and boss/farm. Compare ordered events, movement, damage/cooldown/HP, equipment, rewards, save/reload, pause/retry and class switch. No combat/core changes expected. Confirm audio/FX projection remains intact.
5. Capture native 1920×1080 Godot video/stills and exact-SHA commands, logs, counts and trace hashes. Windows RTX A1000 4GB and target FPS remain NOT_RUN unless actually exercised.

Return independent technical and visual verdict + evidence to `docs/visual/reviews/integration-v091/`. Owner acceptance PENDING. Do not reuse earlier PASS. No main merge or V1.0 until reviewed and owner-approved.

## Previous dispatch (historical)

The preceding V0.9 handoff remains available at [its reviewed branch commit](https://github.com/rua-den/void-rebirth/blob/b2bb1e9c3f9823eed9d9aae3a0e5cf74df7b0cd3/docs/visual/MILO_HANDOFF.md).
