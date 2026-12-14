# VOID REBIRTH — merged V0.8.1 weapon labs

**Runtime candidate:** `88a28536007d022c6e3187da68d6055469ff001d`. **Reviewed branch:** `feature/production-character-lab`, started at `f1cd6a13002beb7c47405acfda1e91bd6d74fa6a` (documentation/evidence only after the merge). **Player reference:** `f512b98549ed7dfe36be6e94c669aa3e7d45a7dc`. Owner approval: **PENDING**. No main merge or implementation changes.

## Verdict

| Gate | Result | Evidence |
|---|---|---|
| Clean import; pinned Godot version | **PASS** | Godot 4.7.2.stable.official.ed1daf0bf, isolated Linux user dirs; no parse/import errors |
| Player motion and base lock | **PASS** | Six headless smokes; 12,346 motion, 2,484 polish, 1,442 cast, 19,988 equipment and 18,744 base-lock samples, all zero failures; heroic Slash smoke zero failures |
| Equipment case coverage | **PASS** | Node CLI 82,172 poses, 101 cases, plus 202 facing-case executions; 606 exact-merge native matrix frames (six per case) |
| Canonical gameplay and F00 regression | **PASS** | 428/428 across 18 declared suites, F00 2/2, six intended negative controls detected, normal MVP startup passed. Bootstrap still labels F00 feature gate BLOCKED for missing independent Windows evidence. [Receipt](evidence/bootstrap-summary.json) |
| Inherited weapon lab / inherited gauntlet lab | **PASS** | Both actual scenes opened and captured at 1920×1080; mirrored, body-only, heat and backdrop controls as available; no implementation change |
| Mounts/fit and normal motion | **PASS with visual nits** | 702 Weapon Lab transform samples and 228 Gauntlet Lab transform samples at 120 Hz; gloves/scythe origins stay pinned; bow at full draw has at most 0.00013 logical px nock error. Gauntlet V1/V2 mount positions agree within 0.001 logical px at identical phase |
| Palette and bare geometry | **PASS** | Both body colors have exact interior pixels at close and native 0.32×; no permanent bare shoe bar or body interior below the test floor in inspected frames |
| Owner acceptance / native Windows / target performance | **PENDING / NOT_RUN / NOT_RUN** | llvmpipe captures are evidence of appearance, not FPS or owner approval |

Source parity: no changes to player motion source, normal game entry, combat/hitboxes/timing, save systems, or current balance between the player reference and the merge. The weapon presentation scenes are additive, not live inventory equipment or combat. Main reconciliation, enemy/boss V2, and native Windows performance are out of scope.

## Findings and smallest next pass

1. **P2, fix before locking the bow art: the inherited string is too thin for a reliable full-draw cue.** At close range the pale #9CECFF line reads. At 0.32× the 2.0 logical px string is only 0.64 px wide; it loses contrast over the inherited light panel in motion. The bow limb itself and nock attachment are correct. Reuse the base lab's 3.5 px string envelope or an equivalent dark underlay with a cool core; keep endpoints and draw-hand transform unchanged. Judge a real 0.32× frame, not a zoomed detail alone. [Draw frame](evidence/bow_draw_R.png).
2. **P2, fix before locking Scythe carry: the pommel draws across the near thigh at walk 0.7917 s**, in either facing, while the grip stays centered. This reads as visual layering, not a dropped weapon or floor penetration. Preserve grip/pose/timing and try a small carry rotation or depth treatment on the pommel end, then retest the full step mirrored. Scythe is still a one-hand visual carry, not a new class or attack. [Walk frame](evidence/scythe_pommel_R.png).
3. **P2, polish Gauntlet V2 guard, keep its impact.** At punch 0.0583 s the two casings visually merge at 0.32× and take a bite out of the jaw/near wrist silhouette on both light and dark, while the 0.180 s punch separates. The visual overlap is present heat-off. Keep the stronger faceted V2 and its impact silhouette; slightly reduce the back plate or adjust front/back draw ordering only around the guard/wind-up. Don't move the wrist sockets or change the attack. [Cold dark frame](evidence/gauntlet_windup_dark_R.png).

**Recommendation:** Keep the character base and V2 shape direction. Do one presentation-only pass on the three items, then re-capture the same timings and seek owner approval. No V1.0 approval implied.

## Evidence

[Overview](evidence/overview.jpg) · [Exact-phase close/native detail sheet](evidence/keyframes.jpg) · [Native pose trace](evidence/weapon-trace.json) · [V1/V2 trace](evidence/gauntlet-trace.json) · [Palette pixel counts](evidence/palette-count.json) · [Execution](EXECUTION.txt) · [File inventory](MANIFEST.json).

- Weapon Lab: [right 1×](video/weapon_motion_R_1x.mp4), [right 0.25×](video/weapon_motion_R_025x.mp4), [left 1×](video/weapon_motion_L_1x.mp4), [left 0.25×](video/weapon_motion_L_025x.mp4).
- Gauntlet Lab: [right 1×](video/gauntlet_R_1x.mp4), [right 0.25×](video/gauntlet_R_025x.mp4), [left 1×](video/gauntlet_L_1x.mp4), [left 0.25×](video/gauntlet_L_025x.mp4).
- Captures are real native scene framebuffer samples, no generated images and no implementation patch. 0.25× for inherited labs is a capture driver sampling rate, not a shipped speed option. The inherited Weapon Lab has a light preset; dark backdrop proof is from its dedicated Gauntlet V2 sibling. No dark live-arena result is claimed.
- [Historical player-only gallery](../index.html) stays pinned to `f512b98`. The exact-merge 41-action/five-fit recording is a separate recapture; no transfer of the historical media's SHA.
