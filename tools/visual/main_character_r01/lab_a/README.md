# Native Lab A — stock-height Warrior Sword T2 only

This review tool does not implement the rejected/held compact B. It requires
exact R05 and R06 archived images, manifests and independently reviewed digests.
It exercises the real typed Base product scene, catalog, menu equip/unequip,
committed loadout, true battle step events, cold reload and actual player view.
It neither writes the product gear registry nor changes body/weapon/animation
authority, bone lengths, gameplay, hitbox, event timing, or default renderer.

Lab A shows a temporary subclass of the existing stock body renderer at the
same real rig pose, facing, scale and origin for a single review frame. The real
live rig remains the sole action/trail recipient. Its stock body is hidden only
while the candidate is shown; every capture restores it and frees the temporary
body. Every capture checks all 15 bone and 17 mount matrices, identical solved
pose, original exact registered sword texture/region/pivot/basis/filter, both
wrists, tip, and trail 118/62 anchors. The stock control takes the same fixture
route and review stages without a candidate body. Actual deterministic trace
compares every fixed delivered step up to real contact recovery, typed events,
actor snapshots, progression/reward item records and loot RNG; no wall time or
performance qualification.

The source art's 13 cutouts become 15 parts per R05 (separate heel/cuff and toe
plate per boot), plus 9 R06 guard/lining overlays. Candidate artwork only appears
for the actual legal T2 Rust template matching its slot. Mixed Tier I boot
fallback displays its actual registered stock look, not a substituted candidate.
Chest removal disables chest-owned guards; boots removal disables greaves,
linings, heel/toe pieces, and cap mask. Ring/necklace remain icon-only. Each
stock foot's original heel/ankle/toe is immutable. The Lab draw-only distal
cap cutoff is the R05 source normalized 60/76 local shin plane, applied to
both original fill and rim. The far heel's facing-local registration moves
-0.65 logical pixels (fixed across phases), because the stock-height projection
had +2.43 logical-pixel support-x misses; this is independently bounded below
the approved 1px correction, not new physical contact, grip or animation.

The source alpha32 projected diagnostics check boot sole floor, planted support
x/y, lifted height, heel/toe connection and direct or R06 lining-mediated
greave/boot continuity. A projected lining bridge does not prove hard plates
touch. These are mathematical source-pixel projections, *not* native silhouette
pixel measurements. Actual framebuffer visual fit, cap/rim leakage, seam and
occlusion remain for independent native/owner review. Do not interpret passing
structure as art approval, final compact proportions, or promotion.

The stock arena display scale remains the current game scale (2× outer rig,
0.4× logical body before arena camera). Enlarged pose-only stages are distinctly
labeled. Additional `reference-032` poses use 1.6× outer rig (0.32× logical) on
stock geometry, not compact B. 12 authored run samples per facing are
presentation-only; the actual idle/run/contact/recovery are genuine game
simulation events, not manufactured actions or forced enemy HP.

## Bounded native recipe

Fresh exact approved worktree only; install repository pinned Godot/GUT and
Pillow via existing successful native workflow procedure. Use isolated
`override.cfg` custom_user_dir_name=void-rebirth-test-cf2ea489480a; no player
profile and no fixture save artifact. Then, **after owner/independent review**,
one stock-vs-candidate pair (41 captures each) under a single Xvfb job:
```sh
xvfb-run -a -s '-screen 0 2048x1200x24 +extension GLX' \
 python tools/visual/main_character_r01/lab_a/run_lab_a.py \
 --engine "$PWD/.tools/godot/Godot_v4.8-stable_linux.x86_64" \
 --commit "$EXPECTED_SHA" --tree "$EXPECTED_TREE" \
 --namespace void-rebirth-test-cf2ea489480a --mode NATIVE --out "$RUNNER_TEMP/lab-a-raw" \
 --manifest-sha 8a1f140952b936759885f6aeea50c15abf709e67c70a70d9e0459e21fb1add11 \
 --atlas-sha 23f3e412e5a45ff2d3992dd3c9093c7474f7d44c5e2d185bd41eb5adf92e473a \
 --guard-manifest-sha f670faa50ae2523d671c4ce254d5cd27267dd1c457eca1047eb9cc156dd74a4a \
 --guard-atlas-sha 5f8e4829aabda89f6ea329296263fe545cdced221ad51a350ab0d5e3593112f3
```
Use LOGIC_ONLY without Xvfb for a source-pinned structural preflight (zero PNG).
Raw native PNG/evidence + authority receipts are reviewed as a pair, never as
part of the original 35-kit/R02 qualification. Do not reuse any art/fit from
this Lab A as compact B or promote it to main. No benchmark.
