# VOID REBIRTH — independent Motion First V0.5 review

**Candidate:** `f417f718f2a5add70829ddf6a989cccc40ede09b` on `feature/production-character-lab`. **Baseline for scope:** `1110329b98457029681fd78172d18f6d06aaf81d`.

**Technical:** pinned engine/import, provided smoke, controls, rig and pure Run pass. The independent action motion gate **fails** velocity continuity and clearance through the silhouette. **Visual:** **FAIL, 7.2/10**, despite a substantially better motion foundation. **Recommendation A: keep the articulated stickman and refine the existing single action.** This is a review, not an implementation or owner sign-off.

The simple head and limbs are the requested style, not a missing asset. On a common clock the V0.5 Run is more balanced and easier to read than V0.3's asymmetric cutout and less bouncy than V0.4's stepped sprites. The action promises speed and a readable arc, but the legs suddenly brace and stop moving, the arm changes direction sharply, and the blade briefly crosses the head. This is not the smooth continuous action demanded by the brief.

| Criterion | Verdict | Key reason |
|---|---|---|
| Clean clone, without optional V0.4 PNG | PASS | Native Godot runs the V0.5 rig in an unmodified detached checkout. |
| 15 bones, 8 sockets, IK, mirror, handle pivot | PASS | Provided 3,606 samples plus independent engine geometry and separate socket checks. Geometry pass does not clear blade-to-body occlusion. |
| Run / support / floor / playback | PASS for lab | Both facings and weapon modes, 11 uninterrupted cycles per condition at 1× and 0.25×; 0.5/2/4× speed and controls independently exercised. Pure Run support matches the preview belt, not world gameplay. |
| Sword action | **FAIL** | Position-continuous but not velocity-continuous; arm/wrist timing, blade silhouette conflicts and impact need another pass. |
| Equipment expansion | PASS as wiring proof only | Dominant grip works across mirror; shield, staff, dagger and two-handed production fits remain **NOT_RUN**, not shipping claims. |
| Scope | PASS | Seven additions, no existing source/assets changed. No implementation edit, new states/art, gameplay change, merge or approval by reviewer. |

## Scorecard

| Category | /10 | What set the score |
|---|---:|---|
| Run naturalness | 8 | Opposing limbs and consistent, readable cadence; some rigidity in the arms. |
| Weight and momentum | 7 | Clean load and push-off in Run; action plants suddenly and leans rather than transferring mass. |
| Foot contact | 9 | Exact rolling-sole support in Run. This is not action/world-space ground proof. |
| Action fluidity | 6 | C0 joins work but abrupt braking and separate ease-to-stop stages break flow. |
| Attack impact | 6 | Direction and speed are clear, but weight transfer and release lack a sharp accent. |
| State transition quality | 5 | ~460 px/s stance-ankle discontinuity at both joins. |
| Weapon attachment | 8 | Handle and wrist match exactly on both sides; occasional off-hand/head intersections. |
| Gameplay readability | 8 | Strong compact silhouette/bright sword at 0.32×, but micro-phases compress at 4×. |
| Rig reusability | 8 | Deterministic solver, shared poses and named bones/sockets. |
| Production scalability | 7 | Promising asset-light base, no validated equipment/skin/timing contract or performance matrix. |

**Gate:** 7.2 average vs 8 required, three categories below 7; owner approval **NOT_RUN**. See [technical results](TEST_RESULTS.md), [Run notes](MOTION_ANALYSIS.md), [action findings](ACTION_ANALYSIS.md), [architecture](ARCHITECTURE_REVIEW.md), [smallest next pass](NEXT_ITERATION.md), and [execution receipt](execution.txt).

## Godot evidence
- [Comparison, 1×](Run-1x.mp4) · [Comparison, 0.25×](Run-quarter.mp4) · [Run key poses](Run-Contact-Sheet.jpg). Each Run file has four separately labeled lab conditions in order: unarmed right/belt, unarmed left/static, armed right/joints/belt, armed left/belt. Each block is continuous and has 11 cycles. Native frames show both close and 0.32× game previews.
- [Action 1× / 2× / 4× and mirrored](Action-and-Mirror.mp4) · [contact sheet](Action-Contact-Sheet.jpg).
- [Exact clone without the optional art](Fresh-Clone-Godot.jpg) · [three-way lab](Run-Godot-Comparison.jpg) · [skeleton overlay, armed and mirrored](Run-Godot-Skeleton.jpg). Middle V0.4 column uses a verified optional atlas in V0.5's separate comparator; it does not repair the previously failed V0.4 loader.
