# VOID REBIRTH — independent Run Loop V0.3 review

**Candidate:** `bf7a2041546962986c14191ced4117379667f138`  
**Baseline:** `28125be9191d0825b14d0af56df4d252963e5090`  
**Technical verdict: PASS on the tested Linux lab and canonical gameplay suites. Visual verdict: FAIL (6.75/10). Owner approval: NOT_RUN.**

V0.3 fixes the V0.2 treadmill problem. The character now alternates support and flight instead of riding a vertically corrected shuffle. But it is not yet a convincing, athletic action-RPG run. At normal speed the wide step and the tightly folded step alternate conspicuously; the rigid fist/forearm and narrow torso make part of the cycle read like a paper puppet. The zombie-like quality is **reduced, not eliminated**. The moving belt made contact easier to judge but did not change this verdict. On a static floor the same uneven stepping remained visible.

| Visual category | /10 | Reason |
|---|---:|---|
| Natural movement | 6.5 | A real run pattern now exists, but wide/short steps alternate and the rear boot often collapses into the body silhouette. |
| Weight and momentum | 6.0 | Stable forward orientation; compression and extension are too similar to convey a strong transfer or directional push. |
| Foot contact | 8.5 | The support foot stays with the preview belt. Flight separation is real, though only about 3 px at compact scale at peak. |
| Arm movement | 6.0 | Opposing swing is present, but gloves travel as rigid blocks, the rear arm is often obscured, and the elbows/wrists lack follow-through. |
| Running silhouette | 6.5 | Profile head and leading knee help; the passing pose reads narrow and the front torso and seams undermine the side view. |
| Loop smoothness | 7.0 | No position teleport at the seam across both inspected directions; rhythmic imbalance and unmatched endpoint velocity prevent an effortless loop. |
| Gameplay-scale readability | 7.0 | Direction reads at ~98 px; two clean steps and arm separation do not consistently read. |
| Faithfulness to original concept | 6.5 | Correct head/profile and recognizable core; unlike the owner's action pose, the leading knee and trailing boot do not form a strong diagonal with visibly open arm/leg separation. |
| **Average** | **6.75** | Gate is ≥8 average and ≥7 in every category. Both conditions fail. |

## Evidence

- [V0.2 vs V0.3, same native zoom, both facings](Run-V02-vs-V03.mp4): 8.20 s per facing at 1×, no cuts within either block. Both use the same clean checkout assets, 1.75× close-up and fixed camera. The framing is cropped side-by-side at 1:1 pixel scale. V0.2 naturally has no moving belt; V0.3 does.
- [V0.3 native Godot lab at 1×](Run-V03-native.mp4): both facings, including untouched 0.30× (~98 px) preview at 1920×1080. Each 246-frame direction is >11 V0.3 loops.
- [Actual 0.25× with mirrored joint overlay](Run-V03-quarter-skeleton.mp4), both facings. [Static-floor control](Run-V03-static-floor.mp4), same rig, scale and keys in a scratch stage, not a shipped belt toggle.
- [Exact touchdown/compression/push-off/flight/recovery contact sheet](Run-V03-contact.jpg) and [full viewport screenshot at ~98 px](Run-V03-98px.png).
- [Test results](TEST_RESULTS.md), [motion/root cause](MOTION_ANALYSIS.md), [constrained next iteration](NEXT_ITERATION.md), [execution receipt](execution.txt).

Six sampled frames from each of ten consecutive normal-speed cycles in each facing were visually inspected in addition to exact authored-phase and quarter-speed evidence. The comparison preserves native periods (V0.2 0.64 s; V0.3 0.72 s), not an artificial phase/time warp. Review of the checksum-matching original owner Run action was private; screenshots/footage are actual Godot render evidence and the original sheet has not been committed here.

Recommend one narrow Run pose/spacing pass. Preserve solved belt contact, the exact owner design, rig and all five other clips. There is no code change, class expansion or main merge in these review files.
