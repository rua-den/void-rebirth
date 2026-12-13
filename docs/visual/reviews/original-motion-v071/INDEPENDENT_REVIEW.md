# VOID REBIRTH V0.7.1 — Independent motion review

- **Candidate:** `89941f0b762814a8b11e6c2d269fa8f26ac6064b`
- **Baseline:** `ddcc7f1ce53316f6a57348e1799e97a2ca7f33be`
- **Technical: PASS. Visual polish: PASS with two minor readability notes. Owner approval: PENDING.** This is a relative recommendation for the three tested lab clips, not a production animation lock or an approval of untested transitions.
- **Scope:** reviewed the candidate brief, complete commit diff, synchronized lab and unchanged archived baseline data. No implementation changes, states, motion imports, gameplay changes, or merge.

## Technical verification

| Criterion | Result | Evidence |
|---|---|---|
| Pinned Godot import and actual lab startup | PASS | Godot `4.7.2.stable.official.ed1daf0bf`; clean canonical import, rendered scene opened as shipped. Linux x86-64, X11, Compatibility/OpenGL, Mesa llvmpipe. |
| Existing `motion_v07/smoke_test.gd` | PASS | 12,346 samples, 0 failures. |
| New `motion_v07/polish_smoke.gd` | PASS | 2,484 weapon samples, 0 failures. Checks foot-path parity, sampled wrap/contact seam derivatives, mirrored socket and head clearance, common clock, and one-shot controls. |
| Canonical gameplay and bootstrap regressions | PASS | 428 gameplay cases across 17 suites; F00 GUT 2/2; F00 headless scene and F14 normal launch (Warrior, Mage, Area 01) passed. Six negative controls correctly rejected their injected faults. |
| Scope isolation | PASS | Parsed JSON equality for the archived tracks vs V0.7; only Run, Slash I, Cast definitions changed. Other 30 clips and both drill definitions are identical. The Warrior drill inherits the changed Run; its `combo_3` clip is unchanged. No rig, weapon geometry, game entry, combat, timing, hitbox, or save code in the diff. |
| Native Windows / target GPU; gameplay transitions | NOT_RUN | This is an isolated lab test. The belt is a preview reference, not gameplay movement; the lab doesn't prove actual hit frames, spell effects, cancel windows, or blending. |

## Visual findings

Times below are clip-local **animation seconds**, not video wall time. Individual frames have 16.7 ms spacing at 1× and 4.17 ms at 0.25×. Pose observations are separated from numerical diagnostics. “Pop” here means a visible discontinuity; a fast reversal or a cramped pose can be noticeable without being a discontinuity.

| Motion | Observed improvements in the Godot A/B | Remaining issues |
|---|---|---|
| **Run** | At **0.200 / 0.520**, the trailing leg extends and the torso carries through more cleanly instead of rising as much; the contact, airborne rhythm, and stride remain recognizable. At **0.000 / 0.320 / 0.640**, no visible loop hitch in either right-facing ten-cycle sequence. Mirrored armed Run repeats cleanly. | **P2 visual:** at **0.167–0.200 / 0.487–0.520** the front hand, rear hand and lifted thigh compress into a crowded silhouette at game scale. At **0.167–0.200** the head moves forward more than before; it is a small fore-aft sway, not a verified velocity pop. Motion-only cleanup if needed: separate the arm shapes without reauthoring the foot paths. |
| **Slash I** | **0.125–0.165**: the blade stays in front instead of sweeping behind the head to load. **0.200–0.240**: the sweep reads as one action; the arm and blade do not appear to hang at the old **0.240** strike pose. **0.290–0.340**: clearer downsweep before return, followed by the original ready at **0.520**. No visible main-hand detachment, including mirrored playback. | **P3 polish:** at **0.125** the upright wind-up reads more like a guard than a heavy load. Keep the faster strike; if more weight is needed, move the torso earlier by a small amount, not the attack cue. **0.383–0.400** has a brisk return of the blade tip; no visible snap at terminal hold. |
| **Cast** | **0.200**: the staff no longer cuts across the face; clear upright charge. **0.265–0.340**: torso leads, then staff projects outward. **0.390–0.490**: visible follow-through and lowered recovery, returning to the same ready by **0.720**. Main hand stays attached. | **P2 visual:** **0.317–0.350** the guiding hand and grip collapse into one dark knot. At **0.320** and **0.340** the wrists are roughly 1.7 and 0.9 logical px apart (under 1 px at 0.32×). This is a silhouette/occlusion issue, not a broken staff socket. Give the off-hand its own readable shape at release; don't add effects to hide it. |

### Cross-checks, not the visual verdict

- Direct Godot pose sampling at 1 ms: Run head vertical travel **12.67 → 8.00 logical px**; horizontal travel **7.08 → 19.17 px**. At lab gameplay scale this adds approximately 3.87 px of horizontal travel while removing 1.50 px vertically. That explains the trade in perceived stability.
- Slash I main-hand speed with a symmetric 2 ms window at **0.240 s** is **26.8 → 104.1 logical px/s**. The swing visibly carries rather than relying on this metric alone. The same window around **0.390** sees a fast returning tip (~1,343 logical px/s), not proof of a position/velocity discontinuity.
- Cast staff tip speed at **0.340 s** is approximately **110 → 459 logical px/s**, consistent with visible follow-through. Observed primary socket-to-wrist distance was zero to six reported decimal places at sampled times, for both attacks; this does not guarantee readable secondary-hand overlap.
- Gameplay row is clear enough to tell Run, Slash I and Cast apart without VFX. Slash is clearest; Cast's upright-to-extended staff silhouette survives the scale reduction, but the independent guiding gesture does not. The native gameplay sheet preserves the lab's 0.32× row pixels.

## Evidence

[Godot A/B MP4](VOID-V071-Godot-AB.mp4) · [Native gameplay-scale frames](Godot-native-gameplay-scale.jpg) · [Run frames](run-contact.jpg) · [Slash frames](slash-contact.jpg) · [Cast frames](cast-contact.jpg) · [Execution receipt](EXECUTION.txt)

Left = exact archived V0.7 data, right = candidate. Top = 1.05× close view; lower row = 0.32× gameplay scale. Video is a 1280×720 render of the 1920×1080 lab layout, retaining both rows, so use the native stills for a 1:1 pixel inspection of the gameplay row. Each segment is continuous, with cuts only **between** conditions. Shared animation clock was advanced deterministically by frame, using the Godot scene's own sampler, with no replacement renderer, camera moves, or implementation patches. The launcher keeps the lab paused for deterministic frame capture; the separate smoke exercises normal playback/pause and UI timing.

| Start in video (approx.) | Condition | Frames at 60 fps |
|---:|---|---:|
| 00:00.000 | Run 1×, ten complete cycles + closing pose | 385 |
| 00:06.417 | Run 0.25×, ten complete cycles + closing pose | 1,537 |
| 00:32.033 | Slash I 1×, full recovery + terminal hold | 58 |
| 00:33.000 | Slash I 0.25× mirrored, full recovery + hold | 151 |
| 00:35.517 | Cast 1×, full recovery + hold | 70 |
| 00:36.683 | Cast 0.25× mirrored, full recovery + hold | 199 |
| 00:40.000 | Sword Run 1× mirrored, ten complete cycles + closing pose | 385 |

**Recommendation:** Keep this revision rather than reverting. If doing one more polish pass, make the Cast guiding hand read at 0.32× first; leave animation durations, gameplay cues and Run cadence untouched. Final art acceptance remains with the owner.
