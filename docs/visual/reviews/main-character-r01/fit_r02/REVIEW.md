# Main Character R02 — old smooth body, source-fit armor form

**GO for source preservation and separate native art lab review. Runtime admission HOLD.** Huy requested the old body because the volumetric per-capsule R01 shading exposed the elbow and knee joints. R02 adopts the old stock atlas mask color treatment and rim, preserving the same 13 pieces, locked body silhouette, 15 bones and 17 sockets. R01 graphite remains separate prior evidence, not the recommended body. R02's new proposed armor shapes better preserve the approved dark-fantasy steel source: full forehead/cheek shell, layered chest, belt/fauld, two shoulder plates, paired longer arm and thigh plates, and boots.

No new ImageGen or edits to the original source. Fictional game art only. No product code, default, character/weapon action, item identity/stats, save, equip logic, or gameplay behavior changed. Exact current review-parent `a942398045ba55a058ec2d72ffaf539255c23b44` includes the art-only main `ad9e185555c181cd59145499b0e4cc5db09c71a0`. Actual pose probe and material inputs remain from the unchanged `f40699b` runtime tree; product game/assets/tools paths verified unchanged through the art-only merge.

## Evidence (deterministic preview, not framebuffer)

- [Idle both facings](comparison-idle.png)
- [Run both facings](comparison-run.png)
- [Slash_1 authored sample both facings](comparison-slash_1.png)
- [Proposed 11-part armor source atlas](armor_r02_proposed_atlas.png) and [helmet shell cutout](helmet-shell-cutout.png)

![Stock / R01 alternate / R02 old body with new armor](comparison-idle.png)

These boards compare the stock opt-in atlas silhouette and original T2 wearable pixels, R01 prior graphite/material fit, and R02 on the **old smooth graphite fill**. Each includes an enlarged pose and 0.32× inset. The exact actual Godot headless pose and mount transforms from [R01 pose probe](../fit_r01/pose_probe.json) are unchanged. This is Python compositing, not native Godot framebuffer. The actual default vector renderer and native gameplay/equip checks remain NOT_RUN. No timing/benchmark inference.

## R02 new visual geometry (proposal, not binding)

[fit_manifest.json](fit_manifest.json) contains exact 11 cutout rects, alpha handling, source crop bounds, source-rotation preprocessing, pivots, 2D scale, rotation, z and existing named mounts. Original T2 game registry has **nine** parts, chest shell only, not 11. These **11** new source cutouts use the same existing socket names but new visual-only asset dimensions/pivots. Far shoulder is composited behind torso, near shoulder above chest; neither is a stock T2 bound sprite. Neck/ring remain icon-only. Preserve exact weapon registered textures/poses/grips, no artwork pasted as icon onto hand. No stock atlas replacement. Candidate atlas must only be loaded in a separate isolated native visual harness.

- Helmet: manually inspected metal-only mask boundary in original source. Entire generated black face insert is removed (six interior alpha samples 0 and alpha-zero RGB cleared); the actual stock head shows through the gap. New logical envelope 84×86, near face remains blank.
- Chest: 52×72 shell. Waist: 52×39 articulated belt/fauld, new side plates kept chest/pants slot ownership separate. Shoulders: far 27×32, near 34×37, revised asymmetric proximal pivots preserve clearance at neck.
- Bracers: far 21×37, near 23×39, source alignment follows distal +Y and existing forearm anchors. Cuisse far 26×47 / near 28×50 on the existing leg mount. Boots far 31×26 / near 34×29 with proposed pivot preserving neutral sole approximately ankle+8px.
- Source steel color lift is restrained (near RGB ×1.10 +8, far ×1.03 +5; capped 238); larger actual art footprint and original detailed material are the visible change, not enhanced body joints. Low-alpha <8 specks removed, alpha-zero RGB zeroed, original source untouched.

## Quantitative review (projected offline pixels, not Godot render measurements)

Idle right, sum of individual alpha≥32 part areas at exact 0.32× scale (**not visible union, overlapping pixels can count twice**):

| Part group | stock | R01 | R02 |
|---|---:|---:|---:|
| Total | 538 | 571 | 1351 |
| Helmet | 156 | 156 | 370 |
| Bracers L/R | 21 / 20 | 21 / 20 | 57 / 63 |
| Cuisses L/R | 37 / 36 | 37 / 36 | 91 / 113 |
| Boots L/R | 22 / 23 | 22 / 23 | 51 / 63 |
| Shoulders L/R | 0 / 0 | 16 / 17 | 57 / 84 |

Across 6 full gear sampled states (idle/run/slash_1 × 2 facings): each R02 shoulder/head intersection at alpha≥32 = **0** logical raster pixels after pivot tuning (initial slash trial 49, rejected). Both wrist-center bracer alpha witnesses **0**, no change to real weapon grip. Resting/grounded boot alpha32 lower bound max y = -1 logical px relative to reference floor; sampled raised run foot max y -44. These are limited static masked checks, not exhaustive collision/clip/contact, hand visibility, or native animations. Remaining concerns: body rounded foot outline may still protrude around boot edges in rotation, chest/pauldron/cuisse transitions need real motion, and larger armor should not obscure skill telegraphs. Visual draft is preferable to tiny R01 armor but NOT production accepted.

## Native equip handoff (Dev/QA)

Current game legal 15 families from `game/content/items/v101_item_template.gd::FAMILY_CLASSES`: Warrior sword/saber/hammer; Archer slingshot/bow/crossbow; Wizard wand/rod/spellbook; Brawler gloves/knuckle_dusters/claws; Assassin dagger/curved_sword/dual_blades. Do not invent rank or T1 equipment not in catalog. T1–T3 existing five rendered slots and two jewelry icons; real lawful equipment rows and existing actual textures/atlas family registrations are authoritative. This R02 art pilot is only Warrior T2; do not reuse new steel artwork for every tier by mistake. Keep old body across all, map only through established shoulder/chest/waist/head/forearm/leg/boot/hand mount IDs, preserve all weapon art and offhand/paired behavior. Verify native Godot 720/1080 actual equip across all 15 families, T1–T3 visible armor slots, individual/mixed/full/unequip/reload and both facings, idle/run/attack/recovery/terminal with geometry, inventory/save/gameplay authority parity. Existing stable item/skill definitions remain unchanged; no actual equip or native performance claim made here.

Reproduce offline via the R01 pose probe and `python fit_r02.py.txt <isolated_repo> <R01_review_dir> <output_dir>` with Pillow and NumPy. All files here are review-only and excluded from Godot import by .gdignore.

