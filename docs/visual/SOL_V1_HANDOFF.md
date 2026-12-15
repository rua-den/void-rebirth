# VOID REBIRTH V1.0 — Sol release decision handoff

**Historical handoff — completed development merge:** Owner approved PR #1 into main `3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158` on 2026-12-15; [CI](https://github.com/rua-den/void-rebirth/actions/runs/49465088821) PASS. Original RC review preserved at its pins; do not follow old pre-merge instructions or use old package hashes as final release evidence. Public release HOLD. See [acceptance ledger](../MVP_ACCEPTANCE.md) and [active Milo QA](MILO_HANDOFF.md).

**Decision requested:** recommend GO or HOLD, name the exact candidate, and explain why. Current recommendation is **HOLD on native target validation**, not on item art. Do not merge, tag, delete branches, or turn atlas on by default as part of this review.

## Pin the decision, not a moving branch

| Role | Pin / link |
| --- | --- |
| Stable `main` | `029915647a2eb513ce675f76816e5087f088eeca` |
| Runtime experiment code actually audited | `1299fb06839ee5fb5b07dafd175c8822ce04c40c`, source tree `e87d949c21f13e6ce90e8e39f94d14f97cf26918` |
| Runtime report and architecture decision | [Farm A/B](reviews/atlas-runtime-rc/REVIEW.md), [architecture](reviews/atlas-runtime-rc/CHARACTER_RENDERING_DECISION.md) on `feature/atlas-runtime-rc` |
| Original V0.9.8 release/Grunt evidence | `feature/production-character-lab` at `aad856f754547c7cee7ff95764f18f5484c8b734`; keep `qa/windows-v098-exe-smoke` as provenance |
| Separate artist workflow and viewer | [`feature/warrior-atlas-gear-lab` at `b12657d`](https://github.com/rua-den/void-rebirth/tree/b12657dbd63604eb05a596c508925550b76d1a4d/tools/visual/warrior_atlas_pilot) |

Before this document, the runtime branch was 128 commits ahead and 0 behind `main`, including lab history. An ancestor match makes integration possible, not desirable wholesale. Review the final runtime diff and packaging allowlist; pick the smallest release tree that ships the approved base. A later integration tree, even if a small one, is a different release candidate and must receive its own build/hash/check. The existing matches are not permission to merge everything.

## What is approved and why

- **Player art direction:** existing 2D rig/poses and named sockets remain the stable contract; modular atlas regions supply art. It worked in the lab: Warrior body and sword, bow and glove auditions reused the same motion; the bowstring stays dynamic. Keep vector as an accessible fallback; avoid full-frame skin baking by default, duplicate pose systems, or gear-specific gameplay changes. This is an authoring decision, not approval to switch the live renderer.
- **Grunt atlas first** for performance: many repeated bodies benefit from a shared texture. The Warrior body atlas can help the art workflow; it did not establish an additional FPS gain on its own. Keep both opt-in; the normal launch still uses stock art. Mage's body is unchanged. No shipping item, armor, staff, hitbox, combat timing or save changes from the art tests.
- **Art workflow after base:** save the [registered PNG cells and Tier-Up prompt](https://github.com/rua-den/void-rebirth/tree/b12657dbd63604eb05a596c508925550b76d1a4d/tools/visual/warrior_atlas_pilot/lock). Edit one cell, not a whole generated sheet. Lock canvas, orientation, scale, grip, transparent margin and bowstring corridor; validate then check in Godot at gameplay scale, both facings. The editor-only [viewer](https://github.com/rua-den/void-rebirth/blob/b12657dbd63604eb05a596c508925550b76d1a4d/tools/visual/warrior_atlas_pilot/VIEWER.md) supports zoom, pan, scrub, mirror, sockets, and PNG preview. Tested in native Linux Godot at 720p/1080p; Windows Explorer drag-drop is still untested, not a V1 blocker.
- **Resolution:** retain 1920×1080 logical design/layout (16:9). Native 1080p stays the reference gate; also exercise a 1280×720 client on iGPU and check HUD readability. Do not relabel that second window size a shipping low quality preset or substitute it for the 1080p reference without owner approval.
- **Known visual feedback:** current Warrior `combat_idle` is used as standing pose; measured torso 12–14° forward and knees about 59–63° flexed over its loop. This is a pose issue, not atlas or armor. If the owner makes it a V1 visual blocker, test a relaxed idle with higher hips/upright torso separately, do not move mounts or change contact timing. No idle change is included in the tested RC.

## Evidence, with limits

| Check | Result |
| --- | --- |
| Exact Win64 package export and same-preset resource audit | PASS. ZIP SHA-256 `b5527d23273ce506748f56dc757701a2cec39e7b18049731ead36de82f282d52`; PCK `e4953149c82a4db438ca0bc85d8904c196117af74c2551b0dfbb6927b0ddd90d`. Atlas manifest/texture/remap verified. |
| Stock canonical headless tests | 721/721 + 2/2 F00 normal PASS; that is not a 721-case certification of each optional renderer. Both flags exercised in real Farm and the exact PCK, under Linux Godot. |
| Real Farm on Linux CPU renderer at 1280×720 | Warrior 1× stock→both: 10.49→12.78 FPS, 2,482→1,253 draw calls/frame with ten enemies, 52.2→57.9 steps/s. Warrior 4× stock/Grunt/Warrior/both: 10.14/11.70/10.63/11.29 FPS, 195.3/211.2/201.3/207.0 sim steps/s. The best 4× Warrior lane did not reach nominal 240. Single short windows; mixed 4× enemy loads differed. |
| Earlier Windows software VM | Different package: Grunt-only 1080p Warrior 4× 9.92→11.94 FPS. Useful corroboration of Grunt's direction, not current native Windows hardware evidence. |
| Current exact Win64 EXE on physical Windows iGPU, actual audio | **NOT RUN**. Software Linux/Windows VM, headless/PCK tests and fixed-30-fps videos are not this evidence. |

## Next action for Sol

1. Pin the actual release source and package hashes. Do a read-only diff/audit against main, identifying release files versus retained art/QA history. Do not rebase away evidence or move refs.
2. On a physical Windows laptop with iGPU, run the exact Win64 EXE with default renderer and A/B the flags separately if evaluating adoption. Record CPU/GPU/driver, client size, renderer, raw frame intervals/P95, FPS, actual steps/s, live enemies, and audio. Test stock Warrior and Mage at 1× and 4×; repeat each steady Farm lane for at least 120s after warm-up. Judge 1080p and 720p explicitly; do not shift thresholds after results. Use an isolated test profile. The game's normal launch, save/reload, readable combat and HUD must work.
3. Decide whether stock is a GO without enabling the atlas. If Windows hardware is unavailable, record **NOT RUN/HOLD**, not PASS. If stock meets the target but atlas adds risk, hold the atlas not the release. If GO, name exact SHA, package hash, chosen default, and any explicitly accepted limits. Present evidence to the owner before merge/tag. Retain branches, prompt and logs until that decision is made.

Opt-in on a test machine: `VOID-REBIRTH.exe -- --grunt-part-atlas --warrior-body-atlas`. Omit both for stock; the flags are independent. Exact reproduction and results are in the runtime review.
