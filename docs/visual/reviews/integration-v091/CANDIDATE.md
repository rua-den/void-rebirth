# V0.9.1 — live presentation fixes

Status: REVIEW / Godot execution NOT_RUN by author. Owner approved fixes to Milo's V0.9 live review. Work stays on feature/production-character-lab; no main merge or V1.0.

Base: `b2bb1e9c3f9823eed9d9aae3a0e5cf74df7b0cd3` (Milo's review of implementation 7f1c8ee2f3b61541cea985bbe04f73c0ebc053eb). See [prior review](../integration-v09-character/INDEPENDENT_REVIEW.md). Earlier 704/704 and matching traces are historical evidence, not a PASS of this patch.

## Implementation and decisions

- V09-LIVE-01: resolved target direction is computed without changing the active pose; carry it with the pending presentation acknowledgment, including last-cue replacement, expiry, death/reset and pause. Only the actual start changes facing. Movement cannot mirror live action/hurt/death or paused poses. Legacy rig behavior without a direction cue is retained. Action priority, 55% replacement threshold, 0.3 s TTL, durations, resolved event delivery and gait distance remain unchanged.
- V09-LIVE-02: a thin desaturated rim under the inherited live body draw (3 logical px wider capsules); no palette/fill, bone, mount, body count, lock or authored clip changes. Actual arena/menu contrast and no artifacts require native capture. HUD, including defeated state, projects one neutral class-correct still using the same live renderer, with a one-shot viewport and paused pose. Headless retains existing fallback; no new baked portrait assets.
- Inherited Warden P2: reserve a conservative visual envelope (180 side / 350 top / 40 bottom world units) before the final-wave reveal and while a boss is present, fit it within the free content zone with an 8 px inset. Ordinary waves and boss-free farm use prior fit. This intentionally reduces the displayed arena size during the boss wave rather than moving a spawn or changing actor proportions. Native visual validation of raised blade/enrage, readability and scale is required.
- No domain/application/controller/content, project config, authored art or locked lab data changes. No new mechanics or items.

## Added regression coverage (NOT_RUN)

V03: both classes and both facings, active queued cue, actual mounted grip, movement while action/hurt, stale actor, pause, TTL expiry, queue promotion, latest cue, death, locomotion after expiry. V07: frozen neutral still, correct class prop, one-shot render target. V08: actual HUD portrait path, pre-reveal envelope, no second camera jump on reveal, restore normal fit. Existing assertions retained. Expected five new cases (709 total if the prior 704 count remains unchanged; actual count authoritative).

## Verification gate

Milo must independently test the exact implementation commit or documentation-only descendant after proving parity. Clean import using pinned Godot 4.7.2/GUT, 29-suite/77-script canonical manifest, F00 negative controls, F14 normal launch, required motion/equipment and custom weapon smokes; repeat matched Warrior/Mage at 1/2/4x and live 4x traces against 7f1c8ee's verified runtime. Reproduce natural seed-1 Mage wave 8/tick 5714 and controlled two-cue case at 0.17 s, including opposite turns, actual pose and grip, hurt, TTL, pause and stale actor. Confirm ordered events, FX/damage/cooldowns, movement and save/gear unchanged. Capture native 1080p menu, normal and defeated HUD portraits, arena against dark floor, Warden reveal and enrage if reproduced, ordinary/boss/farm framing, death/retry and committed gear. Document any readability, rim or scale regression. Windows RTX A1000 4 GB performance remains NOT_RUN until exercised. Return exact-SHA logs, results and native footage; do not change implementation or test expectations, reverse merge, or declare V1.0.

Author environment has no Godot binary or target Windows GPU. Source edit and Git path checks only, no new runtime PASS.
