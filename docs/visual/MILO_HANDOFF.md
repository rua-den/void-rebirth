# Milo — current independent verification handoff

**Status: REVIEW / runtime NOT_RUN.** Rolling entry point. Follow [review workflow](../REVIEW_HANDOFF.md) and [agent instructions](../../AGENTS.md). ChatGPT is the Developer; Milo is the independent Tester/Reviewer. Owner decides final visual approval and merging. Keep prior reviews in their versioned directories; do not overwrite this dispatch file with test results.

## Current assignment: V0.7.3 Heroic Cast

- Branch: `feature/production-character-lab`
- Implementation candidate: `b597106732db7a3752028e7aa96138b202b081bc`
- Animation baseline: `590a825965087db38c28578e8e5d0424156fc84a` (V0.7.2).
- Read [candidate](reviews/original-motion-v073/CANDIDATE.md), [V0.7.2 independent review](reviews/original-motion-v072/INDEPENDENT_REVIEW.md), and [motion speed contract](MOTION_SPEED_CONTRACT.md). The last is a design proposal only, not a request to implement or test item modifiers in gameplay.
- Test exact candidate in isolated checkout, or this documentation-only handoff descendant after proving implementation parity. Record exact tested SHA. Slash remains unchanged after iteration-level PASS; owner approval remains pending. Only Cast motion data was edited; 32 other clips and both drills unchanged.

## Run and capture

Use repository-pinned Godot. Clean import, run `smoke_test.gd`, `polish_smoke.gd`, `heroic_smoke.gd`, `cast_smoke.gd` under `game/presentation/characters/production_lab/motion_v07/`, and canonical gameplay/bootstrap regressions. Exact commands in candidate report. Historical heroic smoke uses archived V0.7.2 Cast parity; new cast smoke verifies current Run/Slash parity, Cast endpoints, anchors, actual staff and off-hand clearance, both facings and controls.

Open `game/presentation/characters/production_lab/motion_v07/polish_lab.tscn` (F6), select Cast. Native 0.32x and close-up before/after at 1x and 0.25x, both facings, entire clip through terminal hold. Capture body-only and props-on at 0.110/0.200/0.265/0.320/0.390/0.490/0.720. Inspect gather, body lead, separated free-arm release at 0.317–0.350, distinct recovery, staff readability, foot/hand anchors, shaft/arm/head overlap. Specifically inspect near 0.221 (smallest modeled hand/prop gap), 0.235–0.285 (lead), and 0.426 (fast free-hand recovery). Confirm the body-only gesture reads as a spell, not a shove. Verify unchanged Run and Slash. Optional preview 0.5x/2x motion readability; do not treat it as a test of future item-speed gameplay.

## Return

Push independent review, exact execution logs, native contact sheets/screenshots and A/B video to `docs/visual/reviews/original-motion-v073/` on the existing branch. Separate technical and visual verdicts, exact remaining defects, smallest next recommendation, NOT_RUN and owner approval. Author offline geometry passed 50,800 samples; engine/runtime, visual and new gameplay regressions remain NOT_RUN until independent test.

Do not modify implementation, reauthor Slash, add states, implement item speeds, import vendor assets, add VFX, change gameplay, or merge main. Return implementation failures to the Developer.
