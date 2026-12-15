# V1.0.1 W0 — Asset / rig / animation contract v1

Status: technical production-format lock for planning and the W1 pilot; no production asset batch, rig change, renderer promotion or runtime code approval. Preserve the existing [character base lock](../visual/CHARACTER_BASE_LOCK.md), [rendering decision](../visual/reviews/atlas-runtime-rc/CHARACTER_RENDERING_DECISION.md), [motion speed contract](../visual/MOTION_SPEED_CONTRACT.md) and [presentation bridge](../visual/PRESENTATION_BRIDGE.md). New asset registrations and visual quality need real Godot evidence; do not replace the reviewed vector path by assumption.

## A01 — Canonical character
Original articulated stickman, existing palette near #17171C / far #29292F, live rim #6B6078, head radius 40, torso 86, neck/head 41, arms 56/50 and legs 76/76 logical px, render_scale 0.32 in authoring lock. Preserve 15 bones, reviewed widths, bare-foot sole envelope, 17 mount IDs and existing 39 clips + 2 drills. Do not redesign body to fit armor. Keep stable anatomical R/L when facing flips. Original approved motion remains; new family motions are additive stable IDs, with separate reviewed pose/timing registrations. No baked whole-character frames per weapon/quality as the default: modular body/gear on shared rig, optional special-effect/sprite sequences only for explicitly approved cases.
Canonical [authoring JSON](../../game/presentation/characters/production_lab/equipment_v08/character_lock.json), [runtime rig](../../game/presentation/characters/runtime/rig/equipment_rig.gd), [runtime motion library](../../game/presentation/characters/runtime/data/library.json). Labs are references, never runtime dependencies.

## A02 — File format and authored art
| Asset | Technical contract for new W1 art | Meaning |
|---|---|---|
| Icon (item/skill) | RGBA8 PNG, sRGB, straight alpha, 128x128 px default, at least 8 px transparent padding | centered legible object at small UI size; no baked label/rarity border |
| Equipment / weapon source | one isolated RGBA8 PNG per registered part, exact reference width/height, transparent background, no baked hands, guide marks, grid, shadow or active glow | pivot/grip fixed; material/quality variant may share geometry |
| Body part atlas | preserve existing 512x512, 128x128 cell registration for optional Warrior pilot | not mandatory atlas size for every future body or gear page |
| Equipment atlas | pack exact registered cells offline; nonoverlapping rects; 4 px minimum transparent guard for new cells, edge bleed/extrusion into separate gutter where needed; W1 page budget <=2048x2048 | existing 1024x384 lab pack remains unchanged and exempt from new-cell padding; actual page count and dimensions measured |
| Projectile / VFX | RGBA8 PNG sprites/atlas frames, explicit rect and per-frame durations or normalized phase markers; transparent, bounded footprint | separate travel/release/impact/buff/trail; no collision from pixels |
| Motion | existing rig pose library JSON and normalized sampling, stable clip IDs, loop/channel/stride, phase mapping | no fixed art FPS requirement; domain 60 Hz, variable rendering; actual pose/clip contract separate from texture |

No JPEG, backgrounds, lossy alpha, baked typography, grid screenshots, AI-generated collage as runtime atlas, or arbitrary changes to aspect ratio. Source art and packed atlas are different files. Use explicit transparent edge policy and verify Godot import/filtering against normal camera; start with compatible existing import settings, linear filtering candidate for smooth raster art; no global filtering/mipmap/AA changes. New icons/page/padding sizes are technical defaults chosen for pilot, not measured final art limits. A registered exception needs fit/performance evidence and a versioned manifest change. A 128px icon is not the world sprite and not the rig scale.

## A03 — Coordinates and asset manifest
Logical rig/world: +X forward, +Y down; mount transforms follow bone-local axes and preserve anatomical sides. Existing body part atlas local distal +Y (not same as logical forward +X). Atlas rectangles [x,y,w,h] in integer texels, top-left origin; pivot/grip [x,y] in CELL-local texels, not global atlas coordinates. Positive rotation degrees clockwise in the 2D Y-down convention; scale explicit per asset (registered signed/nonuniform legacy values retained), new art should match reference aspect and avoid arbitrary stretch. Mirror the rig exactly once; do not mirror R/L semantics or double flip a sprite. Use explicit layer roles (far_gear/body_underlay/body/near_gear/weapon_front/vfx_back/vfx_front) and per-pose reviewed overrides rather than baking an entire body. A skin must not move a rig socket, change attack range or modify collision to fit its image.
Manifest version 1 fields: visual_key, variant_key, template/family mapping, icon path, parts[] with part_id, source/reference hash, atlas path/rect, pivot_px, mount_id, rotation_deg, scale, layer_role, mirror_policy, optional secondary grip/endpoints, fallback_key; motion profile maps semantic motion_key to existing/approved clip and phase markers. VFX has cue_key, source, frame rect/duration, anchor policy, start/end phase and pooled lifetime. Validate schema, IDs, file existence, image mode, size, rect bounds/nonoverlap, padding, pivot, mount membership, references and fallback. Unknown visual key uses safe reviewed stock/placeholder; never mutates saved item or domain. This is a docs interface, implementation/promotion later. Runtime should consume packed assets and manifests only, not art source or guides.

## A04 — 8 slots / 17 mounts (W1 fit mapping)
| Slot | Existing mount candidates | Fit rule |
|---|---|---|
| weapon | main_hand / off_hand | family-specific grip; two-handed aim or paired items explicit |
| helmet | helmet_center / head_slot | retain face/eyes and head silhouette |
| chest | chest; shoulder_r/l if needed | torso and separate shoulder pieces; preserve body/core |
| pants | waist, leg_r/l | segmented thigh pieces; shin coverage requires bone-attached registration review, not invented mount |
| gloves | forearm_r/l and hand anchors | separate paired armor overlays; never overwrite weapon grip; Brawler glove weapon layering pilot |
| boots | boot_r/l | same ankle and sole envelope; no contact drift |
| necklace | chest (offset manifest) | icon-first if too small; no extra bone needed by default |
| ring | hand anchor if readable | icon-first; do not invent ring bone or render at unreadable size |

17 existing IDs are in LOCK_V1.json. Exact bone parents/offsets inherited unchanged from runtime rig, including chest (torso 43,0), waist (pelvis 0,0), helmet_center (head 41,0), forearm_r/l (32,0), leg_r/l on thigh (36,0), boot_r/l on foot (0,0). The mapping above is a pilot fit contract, not proof each part is implemented. Need left/right, front/back layering and grip test before promoting. No extra equipment slot for paired blades or bowstring. Sword, Wand, Slingshot, Gloves, Dagger trial first; later ten families register their own pose/grip and motion. Bow/crossbow/slingshot moving string/projectile, weapon trails, flash and magic VFX remain separate reactive parts.

## A05 — Exact existing atlas pilot constraints, not generic art guesses
[Body atlas manifest](../../assets/characters/warrior_body_atlas/manifest.json) contains part regions/pivot/distal and width/length values. [Gear lab lock](../../tools/visual/warrior_atlas_pilot/lock/gear_lock.json) defines 1024x384 with:
| Cell | Rect [x,y,w,h] | Grip local [x,y] | Rotation | Scale |
|---|---|---|---|---|
| glove_r | 8,8,165,213 | 66,58 | -90 | 0.16,0.17 |
| glove_l | 264,8,165,213 | 92,58 | -90 | 0.16,0.17 |
| sword | 520,8,125,305 | 65,237 | 90 | 0.32,0.523 |
| bow | 776,8,111,300 | 30,154 | 0 | -0.4,0.47 |

Legacy pilot is lab-only approval candidate; no staff/wand, pants, jewelry, full eight-slot outfit or 15-family production lock proven. Existing [validator](../../tools/visual/warrior_atlas_pilot/lock/validate_and_pack.py) checks RGBA exact dimensions, alpha threshold 64, bbox delta <=5 px, IoU >=0.78, at least 2 px margin, local grip presence and reserved blank bowstring corridor. Keep thresholds for those exact reference cells only. New shape/family requires its own registration, semantic grip review and matched frame captures, not a relaxed old validator. New format validator should support multiple cells/parts, reject missing files/overlap/out-of-bounds and validate manifests; this is new work, NOT RUN/implemented. Existing art guide is not a texture.

## A06 — Animation / action timing
Author poses and motion curves on the shared rig, with idle, locomotion, ready, windup/release/contact/recovery, cancel, hit reaction and death as distinct semantic cues. The domain owns action start, resolved phase durations, impacts, queue and cancellation ([data lock](DATA_CONTRACT_LOCK.md)). Map authoritative phase/tick intervals to authored clip phase ranges; render interpolates visual pose only. Skill cooldown is independent from animation length; speed changes are resolved once by core. No AnimationPlayer signal can trigger damage/reward/cost; no frame-number-based death. For walk/run/sprint sample by actual traveled distance / authored stride; preserve feet and mirrored contact, not treadmill animation. Hit reactions/lifecycle/dodge/guard and fixed channels are not auto-scaled by attack/cast speed. New motion IDs may add to 39 clips, never silently retime existing clips to force an attack. Authoritative tick examples in C06; 1x/2x/4x playback and pause consume same tick trace, not independent clip clocks. 
VFX: cast telegraph, release, projectile travel, impact, buff loop and cancel cue bind scoped action/event IDs. Projectile follows simulation projection; lifespan bounded, one effect per cue and stale attempt cleared. Event positions are detached, optional anchors; missing anchor -> omit or safe fallback, never invent damage target.

## A07 — Production workflow
1. Freeze family/slot/skill keys and action profile; establish single-cell transparent reference with labeled non-runtime registration guide.
2. Generate/edit one isolated PNG at a time, preserving orientation, size, pivot, semantic grip and margin. Image generation is an art source, not a valid atlas by itself.
3. Normalize/pack offline using registered transforms, validate against source and manifest, record source/provenance/license and hash. Keep source/guide outside runtime export.
4. Actual Godot fit pilot: Sword + Wand + one seven-slot non-weapon kit. Include gloves weapon vs glove armor layering, head/boots fit, both facings, idle/run/windup/impact/recovery/cast. Then 5 trial weapons, then remaining 10 and skill assets. Author icon after IDs stable; final VFX after action contract and effect shapes frozen. Quality variants share approved geometry when appropriate; roll values do not create textures.
5. Runtime promote only after native visual/performance checks. Stock default; --warrior-body-atlas and --grunt-part-atlas independent opt-ins. Preserve renderer settings, cache atlas resources, pool VFX, bound nodes/particles/texture pages; no per-tick image generation, dynamic atlas rebuilding or full-character frames per equipment combination.

## A08 — Acceptance and evidence
- Validate exact RGBA/alpha/pivot/rect/mount/axis/scale/layers/fallback; negative tests (wrong dimensions, shifted grip, extra margin crop, baked background, overlap, invalid key), file hash and provenance.
- Real 1080p and 720p normal-camera Godot captures at 1x; both facings, all eight slot toggles, run/idle/attack/cast/cancel, gear swaps at legal boundaries, no hand detach, foot slide, clipping, seams or readability regressions. Test subpixel positions/filtering; existing jagged edge issue is a runtime test, not a license to resize all atlases.
- Trace expected impact tick vs actual HP event and animation contact/release at permitted speed ratios, 30/60/120 render FPS, 1x/2x/4x simulation, pause/retry/terminal event. No early death or duplicate cue/damage.
- Measure loaded atlas memory/draw calls/frametime and 4x tick throughput on comparable load; physical Windows iGPU and RTX A1000 4GB/32GB machine qualification. FHD60 target, not claim of achievement. Exact build evidence; no lab-only screenshot as production acceptance. Report NOT RUN for all unexecuted validations.
