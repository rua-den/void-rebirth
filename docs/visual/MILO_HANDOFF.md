# Milo — V0.9.2 bounded presentation polish

**REVIEW / new runtime NOT_RUN.** Owner requested continuing the two remaining polish findings from the V0.9.1 independent review before considering a main merge. No new art redesign or gameplay features. Developer has edited source; Milo independently tests and reviews. No reverse merge, V1.0 declaration or test-expectation changes.

- Branch: `feature/production-character-lab`
- Exact implementation: `2d22a5e9c36ee573e90f4d946866cae89c8c1a50`
- Review base: `8143b02642e9f8f2ba77e09d3d40ad8a50ea68e7` (V0.9.1 verified implementation `0ae4f393413dc452b25586441e0276be4af791e4`, Linux 709/709; eight matched traces; no open must-fix).
- Main must remain `029915647a2eb513ce675f76816e5087f088eeca`.
- Read [V0.9.2 candidate](reviews/integration-v092/CANDIDATE.md), [V0.9.1 review](reviews/integration-v091/INDEPENDENT_REVIEW.md) and [workflow](../REVIEW_HANDOFF.md).
- Test exact implementation or a documentation-only descendant after verifying parity. Author confirmed allowlist of five changed files, no combat/asset lock changes, and no Godot executable locally. Runtime NOT_RUN; earlier PASS not transferable.

## Scope and acceptance

1. **P2 — readability:** live rim changes only from #50495c to #6b6078; original 3 logical px underlay width/draw count, body fills #17171c/#29292f, 15 bones, 17 mounts, bare feet, pose and gear remain unchanged. Capture same-frame before/after comparisons with V0.9.1: dark floor, Warrior/Mage both directions and 1x/4x, unselected/selected menu cards and Warden's smaller fit. Native 1920x1080 and 1280x720. Accept only useful separation without neon outline, recolor, added sole stripe or shape change. If not improved, keep P2 open with evidence.
2. **P3 — HUD callback:** after actual scene-tree entry both still ClassPreview and its private PlayerRig must report is_processing() == false, including normal/defeated/retry HUD and both classes, after multiple frames. One-shot texture and correct prop remain static; test-only rig relocation must not update pixels. Animated menu hover/loop and ArenaView must keep processing; headless fallback and rebuild cleanup remain functional.
3. **Regression:** clean pinned Godot 4.7.2/GUT 9.7.1 import, 29 suites/77 scripts, expected 709 tests (existing V03/V07 tests strengthened; actual count authoritative), F00 positive/negative controls, F14 normal launch, affected lab smokes. Re-run all eight matching traces against 0ae4f39 (six facade at 1x/2x/4x, two actual ArenaView at 4x), queue/facing/TTL/hurt/pause, gear, save/reload, retry, Warden reveal/enrage/farm. Record full earned wave-29-to-30 pre-reveal if feasible; distinguish fixture from earned capture. No changes to combat, spawn, fit, timing or balance.
4. Return exact-SHA native footage, matched before/after images, test counts, trace digests and evidence paths in `docs/visual/reviews/integration-v092/`. Include verdict for P2/P3 and residual issues. Windows RTX A1000 4GB FPS and audible playback remain NOT_RUN unless directly tested.

No merge or release until independent review and owner decision. Retain all historical evidence. Prior handoff is preserved [at the reviewed base](https://github.com/rua-den/void-rebirth/blob/8143b02642e9f8f2ba77e09d3d40ad8a50ea68e7/docs/visual/MILO_HANDOFF.md).
