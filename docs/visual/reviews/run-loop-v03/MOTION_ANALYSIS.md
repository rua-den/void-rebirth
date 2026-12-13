# Motion analysis — what the Run numbers do and do not prove

## Contact and cadence

The candidate has a 0.72 s cycle, or two footfalls per cycle (about 167 steps/min). In each half the declared support period is 0.22 s and flight is about 0.14 s. Both feet and the pelvis move in actor space; the lab belt moves at 350 logical px/s as a **preview reference only**, not a gameplay speed or animation-driven movement. Comparing the stationary grid alone would misclassify correct stance travel as slip.

The standalone 721-sample 1 kHz reconstruction reproduced the support and flight claims. The graphical engine probe separately measured max belt-relative ankle error of about 0.08185 logical px in either facing (about 0.025 px at the compact scale). An independent opaque-sole near-bottom centroid measurement, after subtracting belt travel, spans ~0.140 logical px right and ~0.139 left (roughly 0.042 screen px). No meaningful belt-relative stance slide was observed. The rendered support peak is about 10.04 logical px (~3 px compact); the engine probe found 262/720 distinct cycle samples above 0.10 logical px from the floor per direction. Keep the difference between authored flight intervals and that threshold-based measurement.

## Root causes ranked

| Cause | Role | Evidence |
|---|---|---|
| **A. Posing** | **Primary** | The wide touchdown's absolute ankle separation is 105.78 logical px while the other is just 45.78; push-off reverses the imbalance (56.39 vs 116.39). In the close-up this presents as one open, almost bounding step followed by a tucked, narrow one. The original action pose uses a longer forward diagonal, an open trailing boot and separate arms/legs. The current silhouette clusters the fists and boots around the waist. Wrist keys are flat, forearm rotation spans only 12° on either side. |
| **B. Timing/spacing** | Strong secondary | Both halves are equal in clock duration but have unequal spatial coverage. Endpoint poses match, but the left upper-leg slope goes approximately −238→−419°/s and pelvis Y 84.7→38.2 logical px/s at the wrap (neighboring authored intervals). Thus no position pop does not mean seamless velocity or natural rhythm. |
| **C. Contact/pelvis** | Solved for stance slip; polish remains | Max pre-projection correction is about 0.1864 logical px and authored flight survives. No need to rework belt lock. Lean, compression and rise can still be authored with stronger weight transfer. |
| **D. Front cutout limitations** | Visible secondary constraint | Bright hard-edges at hip/boot and shoulder, profile head on near-front chest, and dark layered seams make the passing pose look like hinged paper. At 98 px subtle wrists disappear while large glove/boot shapes occlude other limbs. Do not trade direction for noisier art or cover it with effects. |
| **E. Rig architecture** | Not shown to be limiting | Existing IK-derived keys, mirrored runtime and independent support checks can produce correct contact and distinct flight. No evidence requires a new skeleton or pipeline to fix these specific pose/spacing defects. |

Reference check: the original private owner sheet (actual WebP with SHA-256 `a899e47cd81782c655abf6c58db7f643e107af7c635931bcdddab9c104cb1b43`) has a pronounced upper-body diagonal, a long forward leg, a clearly separated rear leg and a rearward elbow. V0.3's eye stays pointed consistently in the facing direction but its heavier-looking hips and compact glove arc lose the reference's energy. This is an action-pose comparison, not expecting all frames to copy one pose.
