# Rank-I capstone modular VFX R01

Source-only candidate. User authorized self-review of dark-fantasy artwork, quota-conscious; OC approved this exact one-call follow-on after all eight floor sources. Original ImageGen output unmodified (no edits, crop, resize, re-encoding or runtime wiring).

- Original `source.png`: 1536×1024, 8-bit/color PNG color type 6, 1470405 bytes.
- SHA-256 `1e03efead54d2b2ec0098c1bbee2af4638763e6d98c49b442809768a050724a6`
- Git blob `a0f38eac0a9b5ddff1c3afabdeecb4a836acdedb`
- Baseline product commit `5e67177c1b58232b9446be2e445285ce2522a6de`

## Reference evidence and scope

Existing three Rank-I capstone upgrades only. `game/application/skills/class_skill_compiler.gd:287` retains base action ID and shared cooldown group; `game/application/projection/combat_visual_projection.gd:158–174` projects actual zone duration, pulse interval and planned impact ticks. OC/Advisor verified Fault Line aftermath zone 180 ticks/pulse30, Earthsplitter base look currently lacks dedicated on-zone art; Meteor is an instant-area Fireball upgrade (radius100/+1.5 coeff), NOT a falling projectile; Lotus Bloom extends Death Lotus with added ticks50/60 and radius110. This sheet proposes differentiated decorative art only, no new timing, delivery, hitbox, radius, animation or VFX rendering behavior.

Actual three repository class-skill icons on product baseline, verified local native bytes/Git blob before generating. Color/form identity only, frames forbidden:
- `assets/ui/skills/warrior_fault_line.png` blob `679fc2162d3d3fbff3a3df4766e1ae4d513c3a86` SHA256 `4a1b0e33bbc65fc0c03ffa71035f65c1bf7a73ad1f29a2e076d1ea27ceb7409a`.
- `assets/ui/skills/wizard_meteor.png` blob `78746b90f80a81a4c1bf3461b11a5c1ca283c757` SHA256 `a000d84e8c4ccbac378128b532bad15aa548dc8b4a70f47445ddb3853b5fddd4`.
- `assets/ui/skills/assassin_lotus_bloom.png` blob `30914c67109a3bd88904f3fc61319afce3e61ffd` SHA256 `89a6ff92db4b8b2127ffbf2ce074ac5deefcab57f12ad8746f7c4b77e7b18894`.

Order top Fault Line fissure, Meteor grounded contact burst, Lotus Bloom open petal/blade arc; bottom matching narrow pulse, contact fragment cluster, paired blade/petal shards. All six proposed motifs must respect authoritative runtime animation, not infer mechanics from paint.

## Visual self-review

Six recognizable motifs in exactly the requested columns. Fault Line is horizontal molten fissure, Meteor is compact radial contact burst (not a descending rock), Lotus Bloom open magenta petal sweep, each matching accent below. Strong sharp material and luminance, no actor/UI/frame/floor-scene. Large diffuse halos visible in preview, especially Lotus column, so strict transparent gutters/cut suitability, high brightness and cue readability are HOLD pending quantitative alpha and real runtime review. Bottom Meteor fragments must be mounted only for contact, never interpreted as extra projectiles. Keep original source, no reroll.

GO to preserve original candidate. Runtime integration/visual fit/cut/alpha-gutter proof/actual gameplay-scale quality not verified. Existing character rig, legal equipment, progression/skill/action systems and geometry unchanged; no new behavior or product authorization implied. No reroll.

## Exact generation prompt

```text
Create ONE original game-ready-style premium dark-fantasy 2D hand-painted VFX modular SOURCE SHEET for VOID REBIRTH exact three EXISTING Rank-I capstone upgrade identities. Overall landscape 3:2 sheet, exactly 3 equally sized columns × 2 equally sized rows. Six individually isolated motifs, each confined to the central ~60–65% of its own square cell, generous completely clear transparent gutters and complete transparent exterior, never touch other cell or overlap. True alpha transparency, all outside pixels fully zero alpha, NO ambient atmosphere/smoke/vignette/gradient/background color. Reference icons 1 Fault Line, 2 Meteor, 3 Lotus Bloom are exact existing approved icons for colors/material only; DO NOT repeat border/frame or produce icons. Strict cell order: TOP LEFT Fault Line zone material: a horizontal east/right +X oriented narrow irregular broken dark slate fissure with restrained thin molten amber edge, irregular open ends, no closed circle or large bright area. TOP MIDDLE Meteor contact burst: compact radial broken charcoal-rock fragments and amber-orange contact flash, grounded impact mark at center of cell, NOT a descending meteor, NOT an airborne rock, no sky/travel trail/trajectory. TOP RIGHT Lotus Bloom: open asymmetric curved rose-violet/magenta blade-and-petal slash sweep, narrow clear arc with actor center left genuinely empty, no 360 closed hazard ring, moderate selective luminance. BOTTOM LEFT matching Fault Line separate pulse edge-accent: one horizontal broken fine amber vein along same axis, not another full large zone. BOTTOM MIDDLE matching Meteor separate accent: a small cluster of disconnected tiny dark stone contact chips with selective ember gold tips, not a projectile. BOTTOM RIGHT matching Lotus Bloom paired blade/petal shards: two discrete rose-violet curved luminous petals with sharp restrained tapered tips, not a flower logo. Each main motif compact enough to extract standalone, crisp core silhouettes and thin selective hand-painted edges; transparent alpha falloff only tightly adjacent to shapes. Reusable modular source bitmap, not screenshots, not animation frames, no timeline, no durations, no ring/telegraph area, no hitbox/radius implied, no UI, labels, symbols, words, text, borders, gridlines, floor scenery, actors or weapons. Quiet translucent surroundings and unclipped edges. Actual effects renderer will assign timing, positions, size, cue authority and clipping; this is art material only. Do not invent gameplay identity.
```
