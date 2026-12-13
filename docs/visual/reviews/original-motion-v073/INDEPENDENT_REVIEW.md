# VOID REBIRTH V0.7.3 — independent Heroic Cast review

- Candidate: `b597106732db7a3752028e7aa96138b202b081bc` (isolated exact checkout).
- Dispatch: `55e98e2a87e6f69af45c7ff74a4f8636240bd112` (only `MILO_HANDOFF.md` differs from the tested SHA).
- Animation baseline: `590a825965087db38c28578e8e5d0424156fc84a`. The three A/B baseline clips deserialize to the same data as that exact commit.
- **Technical: PASS. Visual: PASS for this Cast iteration. Owner acceptance: pending.** Not approval to lock assets, integrate gameplay or merge main.

## Verification

| Criterion | Verdict | Observed |
|---|---|---|
| Pinned Godot import and actual lab launch | PASS | 4.7.2.stable.official.ed1daf0bf; clean import, no parser/runtime errors on the final isolated run; X11 OpenGL Compatibility / Mesa llvmpipe. An initial standalone editor snapshot-directory warning was resolved in the local environment; see log. |
| Motion smoke tests | PASS | Original 12,346 samples, polish 2,484 weapon samples, historical Heroic Slash zero failures, Heroic Cast 1,442 samples / zero failures. |
| Gameplay and bootstrap | PASS | 428/428 canonical + 2/2 F00; F00 and normal MVP launch, all six negative controls detected. Exact SHA and clean tracked tree. |
| Unchanged Run/Slash and scope | PASS | Across 33 clips only Cast keys differ, not the clips for Run, Slash I or the other 30. Two drills, control definitions and rig unchanged; eight key times, 0.72 s period, exact endpoint keys and all foot anchors preserved. No gameplay/combat/hitbox/timing/save/item/normal-entry changes. |
| Lab controls and both facings | PASS | Mirror, seek, replay, body-only preserving the grip transform, synchronized views and 0.25× terminal hold exercised. 1× and 0.25× recordings include the full action and terminal hold for both facings. |
| Readability at native 0.32×; grip, floor and overlaps | PASS | Free arm reads separately from staff at release, even in the body-only pass. Grip stays pinned in both directions, feet remain planted; no head/prop intersection or free-wrist/prop collision. Two small readability notes below. |
| Windows / target GPU; 0.5× or 2× visual checks | NOT_RUN | Linux software-rendered capture is not target performance/visual validation. Optional preview speeds were not separately recorded. |
| Item-modifier speed integration | NOT_RUN / out of scope | `MOTION_SPEED_CONTRACT.md` is a proposal, not implemented functionality. No stat, simulation, damage or timing test implied by the lab multiplier. |

## Rendered findings

Times below are clip-local. At native game scale the silhouette, not the numerical gap, drives the result.

- **0.110–0.221 s — gather.** The taller torso and independently curling free arm replace the baseline's two arms crowding the staff. At **0.221 s** the free hand still passes close to the shaft (not through it); the gap is easier to distinguish in the close-up. In the 1 ms trace, the minimum gap from the free wrist center to the actual shaft/crystal polygons is 13.52 logical px (4.52 px after the 9 px hand-radius proxy), or roughly 1.45 px of proxy edge clearance at 0.32×.
- **0.235–0.285 s — lead.** The free elbow moves out and up before the longer reach, while the staff tips down and forward on a separate path. The pose opens instead of driving both arms horizontally. No grip break or head clipping in the rendered sequence.
- **0.317–0.350 s — release.** Clear high free-arm / low staff diagonal at native game scale, with a planted and less hunched body line. With the prop hidden the raise–reach–recover gesture still reads as a deliberate cast, not the old two-handed shove. Wrist separation increases from a 0.47 px minimum in the baseline to 131.67 px in the new release. **Nit:** the staff butt layers across the lead thigh around **0.320–0.426 s**. It is a visible 2D overlap, not a slipping grip, and it does not swallow the crystal or obscure the raised hand.
- **0.390–0.490 s — recovery.** At **0.412–0.450 s** the free elbow folds back noticeably quicker than the staff settles. It looks a bit tucked at quarter speed, not a teleport; no blocking 1× pop in the sampled sequence. Independent runtime finite differences peak at ~1,145 logical px/s for the free wrist at **0.426 s**, versus ~912 for the old clip overall. This describes travel speed, not a discontinuity. The staff tip peak instead drops ~2,605 → ~1,469 px/s. Both facings return to the original ready silhouette at **0.720 s** and hold.

**Next, if needed:** Keep this pass. If the owner still sees a flick, the smallest follow-up is a Cast-only adjustment to the free hand's recovery spacing between 0.390 and 0.490 s. Preserve the 0.317–0.350 release, planted feet, key times, endpoint and approved Slash/Run scope. Keep the staff butt clear of the thigh if softening that spacing makes the overlap more conspicuous. Do not create new states or touch authoritative timing.

## Evidence

- [Native 60 fps A/B video](Godot-V073-Cast-AB.mp4), 1920×1080, 936 frames, 15.600 s. Same Godot scene with 1.05× close-ups and 0.32× native gameplay panes. Segments start at 0.000 (right 1×), 1.167 (right quarter), 4.483 (left 1×), 5.650 (left quarter), 8.967 (right quarter body only), 12.283 (left quarter body only). No internal cuts, camera movement or VFX. Time on the lab scrubber is local, not video time.
- [Right pose sheet](Godot-Cast-right-poses.jpg) and [left pose sheet](Godot-Cast-left-poses.jpg), same before/after scale; the small crops are 1:1. [Native right](Godot-Cast-right-release-native.png), [native left](Godot-Cast-left-release-native.png), and [right body-only](Godot-Cast-right-body-native.png) frames at 0.320 s.
- [Execution, logs and reproducibility](EXECUTION.txt). Capture samples the unchanged lab through its existing controls and saves framebuffer images after frame draw; not an authored animation or a different rig.
