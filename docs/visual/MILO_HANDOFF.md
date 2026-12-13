# Milo — current independent verification handoff

**Status: REVIEW / runtime NOT_RUN.** This is the rolling entry point for the owner to dispatch Milo. Follow the canonical [review workflow](../REVIEW_HANDOFF.md) and [agent instructions](../../AGENTS.md). ChatGPT is the Developer; Milo is the independent Tester/Reviewer, not the implementation owner. The owner decides visual acceptance and merges. On each new developer iteration, update this entry point to the latest exact implementation candidate, retaining historical reports in their versioned directories. Do not replace it with test results; write those in the assigned review directory.

## Current assignment: V0.7.2 Heroic Slash I

- Branch: `feature/production-character-lab`
- Implementation candidate: `590a825965087db38c28578e8e5d0424156fc84a`
- Animation baseline: `89941f0b762814a8b11e6c2d269fa8f26ac6064b`
- Read the [developer candidate](reviews/original-motion-v072/CANDIDATE.md) and [previous Heroic Pose Handoff](reviews/original-motion-v071/HEROIC_POSE_HANDOFF.md).
- Test the exact implementation candidate in an isolated checkout. This handoff is a documentation-only follow-up; record the actual tested SHA and confirm no implementation difference if testing the handoff commit instead.

## Run and capture

Use the repository-pinned Godot version. Execute clean import, `smoke_test.gd`, `polish_smoke.gd`, `heroic_smoke.gd` in `game/presentation/characters/production_lab/motion_v07/`, and canonical gameplay regressions. Exact commands in the candidate report.

Open `game/presentation/characters/production_lab/motion_v07/polish_lab.tscn` (F6). Select Slash I. Compare V0.7.1 and V0.7.2 at 1x and 0.25x, both facings, through recovery. Capture native 0.32x body-only and props-on boards at 0.125s (load), 0.225s (extension), 0.340s (settle). Inspect 0.125–0.165s and 0.383–0.400s for velocity/readability issues. Check stable feet, grip, head clearance, elbow bending, heroic body silhouette, and exact ready endpoints. Verify Run and Cast are unchanged.

## Return

Push independent review, command/exit-code log, native screenshots and A/B video to `docs/visual/reviews/original-motion-v072/` on the same branch, as explicitly authorized by the owner. Report technical and visual verdicts separately, exact timestamps and the next smallest fix. Unexecuted criteria remain NOT_RUN. Developer offline geometry passed 50,800 samples; Godot and visual approval remain unverified at handoff.

Do not modify implementation, add states, polish Cast yet, import vendor motion, change gameplay, or merge main. If blocked or failed, hand the evidence back to the Developer. Owner approval remains pending.
