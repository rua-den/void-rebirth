# Milo — V0.9.3 local stone readability A/B

**REVIEW / runtime NOT_RUN by author.** Continuing the owner's V0.9 instruction to follow the independent review before deciding on main merge. V0.9.2 technical PASS and P3 closure stand as historical evidence; P2 partial. This is the single floor-treatment experiment suggested by Milo. No new gameplay, character changes, map redesign, reverse merge or V1.0 declaration.

- Branch: `feature/production-character-lab`
- Exact implementation: `1338f995ba1bb0751f6a5d2fd4ba3967908e6561`
- Reviewed base: `59dbda581a7b2a3a2dc30699e953323dd0eab38e`; V0.9.2 implementation `2d22a5e9c36ee573e90f4d946866cae89c8c1a50`
- Main remains `029915647a2eb513ce675f76816e5087f088eeca`.
- Read [candidate](reviews/integration-v093/CANDIDATE.md), [V0.9.2 review](reviews/integration-v092/INDEPENDENT_REVIEW.md) and [workflow](../REVIEW_HANDOFF.md).
- Author verified the four-path allowlist. No Godot available locally; fresh runtime, pixels and FPS NOT_RUN. Test the exact implementation or a docs-only descendant after confirming parity.

## Acceptance

1. **Floor A/B only:** on the actual arena, compare V0.9.2 with the new static slate wash at matched seed/tick/pose/facing/equipment/FX/scale. Native 720p and 1080p, 1x/4x, both classes/directions, ordinary arena and Warden fit, dark tiles, top edge, moving Warrior, Mage cast flash, enrage and farm. Include real-speed footage, same-size full frames and original-pixel crops. Judge torso and far-leg readability at actual scale, and whether masonry seam/detail contrast is quieter without washing out environment or other enemies/FX. No new outline, sole stripe, body/rig/pose, Warden fit or exterior lighting changes. Ring/props/glows and scene vignette remain intact; verify fade boundary does not appear as an abrupt rectangle. Report P2 still open if insufficient.
2. **Static geometry and cost:** two new V05 tests: bounded treatment, alpha and layout immutability, full/low/empty, ideal contrast math. Up to nine static ground polygons, no new nodes, shaders, textures, continuous redraw or per-frame callbacks. Confirm unchanged layout geometry and no new leaks. Do not infer measured GPU FPS from draw-op count.
3. **Regression:** pinned Godot 4.7.2 / GUT 9.7.1, clean import, canonical 29 suites / 77 scripts (expected 711 tests; actual count authoritative), F00 negative controls, F14 normal launch and affected labs. Do not run both full suites concurrently if that risks the V0.9.2 baseline timeout. Run all eight fresh trace pairs against 2d22a5e; preserve facing, pose/grip, TTL, P3 HUD lifecycle, gear/save/retry, Warden/Enrage/Farm. Capture continuous earned transition where feasible. Do not alter implementation, fixtures' expectations or gameplay to pass.
4. **Menu is explicitly isolated:** report unselected card readability separately; do not change the menu or character while testing this floor hypothesis. If still necessary, propose a card-only backplate iteration.
5. Return independent verdict, exact-SHA logs, native A/B images/video, trace digests and artifact identities to `docs/visual/reviews/integration-v093/`. Windows RTX A1000 4GB target FPS and human audio remain NOT_RUN unless directly exercised. Owner acceptance and merge pending.

Historical dispatch at [V0.9.2 reviewed base](https://github.com/rua-den/void-rebirth/blob/59dbda581a7b2a3a2dc30699e953323dd0eab38e/docs/visual/MILO_HANDOFF.md).
