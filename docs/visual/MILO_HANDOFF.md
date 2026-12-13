# Milo — V0.8.1 final base lock verification

**REVIEW; merged runtime NOT_RUN.** ChatGPT is Developer, Milo independent Tester/Reviewer. Owner authorized palette, character, bare-foot and animation contract lock. No reviewer code edits. No main merge.

- Branch: `feature/production-character-lab`
- Merged implementation candidate: `88a28536007d022c6e3187da68d6055469ff001d`
- V0.8.1 player implementation (unchanged by merge): `f512b98549ed7dfe36be6e94c669aa3e7d45a7dc`
- Incoming weapon branch: `80e4c36be99c97df32d104c442799f0cd81ecc0a`; all 43 additions preserved.
- Read [V2 roadmap](PRODUCTION_ART_V2_ROADMAP.md); only the current merged checkpoint is dispatched.
- V0.8 full reference: `a7fe1c2fe7f0f95a55b2f8828350fb937258f1ba`
- Read [candidate](reviews/equipment-v081/CANDIDATE.md), [character base lock](CHARACTER_BASE_LOCK.md), [motion speed contract](MOTION_SPEED_CONTRACT.md), [V0.8 independent review](reviews/equipment-v08/INDEPENDENT_REVIEW.md) and canonical [workflow](../REVIEW_HANDOFF.md).
- Test the exact merged candidate or this documentation-only descendant after proving code parity. All old reviews are historical; preserve them.

## Technical
Pinned Godot clean import, normal MVP startup, prior four motion_v07 smokes (smoke_test, polish_smoke, heroic_smoke, cast_smoke), equipment_smoke.gd and base_lock_smoke.gd under `res://game/presentation/characters/production_lab/equipment_v08/`. Canonical gameplay/bootstrap regression and negative controls. Record exact SHA, commands/exits, engine, actual samples and defects. All 101 clip/gear cases × both facings; 15 bones/17 mounts, bow nock, swap and armor/body-only, phase/rate isolation. Windows NOT_RUN if unavailable.

## Visual
Open `res://game/presentation/characters/production_lab/equipment_v08/equipment_lab.tscn`.
1. Same-phase native close and 0.32x, right/left, body only: verify head/body/near limbs #17171C and far limbs #29292F (interior pixel checks, avoid AA). No mirror recolor. Armor OFF default. Compare armor on/off at identical phase. Bare feet have no horizontal bar/colored shoe; check no visual float, floor penetration or extra sliding at idle, walk, Run (10 loops each speed), jump, land, dodge, death. Hidden foot solver and mounts unchanged. Separate dark boot fit geometry only when equipped.
2. Compare old/new Charged Release 0.058–0.200, Mage Drill 2.878–3.020, Combo 3 0.040–0.051 / 0.180–0.185, Warrior Drill 0.860–0.871 / 1.000–1.005, Heavy Slash 0.208–0.257; whole clip through recovery in both directions at 1x/.25x. Verify actual head clearance. Inspect charged gather off-hand overlap, combo third swing near 0.863 s, unchanged Run/Slash/Cast, bow string contrast, remaining equipment occlusions. No retiming or new VFX.
3. Generate all 41 action videos and five class reels again from current candidate, native Godot 1920x1080/60fps, close and game scale, 1x/.25x both facings, 3 continuous loops (Run 10), complete one-shot with terminal hold. Full 101-case render ledger. Body-only inspection of weapon poses and separate armor fitting. Publish new `docs/visual/reviews/equipment-v081/` with indexed videos, sheets, OWNER_REVIEW.md, portable index.html, manifest, INDEPENDENT_REVIEW.md and EXECUTION.txt. Verify actual complete videos; preserve historical V0.8 outputs.

Report technical, visual, fit and owner acceptance separately. Mark FAIL/NOT_RUN honestly, owner decisions PENDING. Developer offline 82,172 sampled poses passed; runtime and visuals unverified. No implementation, class or item gameplay changes, no new motions, no merge. Owner decides V1.0.


## Merged weapon-lab compatibility (additional)
Keep the original V0.8.1 assignment above, including the 41-entry owner gallery. Also launch both inherited labs:
- `res://game/presentation/characters/production_lab/weapon_silhouette/weapon_lab.tscn`
- `res://game/presentation/characters/production_lab/weapon_silhouette/gauntlet_v2/gauntlet_lab.tscn`
Read [weapon review](reviews/weapon-silhouette/REVIEW.md), [gauntlet review](reviews/gauntlet-v2/REVIEW.md), and each historical lab handoff for controls. Verify clean import, both facings, full ready/motion, heat cold/hot, Body only, real mounts and same-phase base palette/no bare shoe bar under inherited renderer. Check string/nock, actual custom-drawn glove contours and floor/head/other-hand occlusions; base equipment smoke does not cover all subclass draw geometry. Weapon lab currently rebuilds its own 2px ice bow string; check contrast rather than assume the V0.8.1 3.5px base string was inherited. Reproduce scythe pommel crossing at walk 0.7917s and Gauntlet V2 guard/windup overlap around 0.0583s; classify rather than hide with heat or change animation. Native 0.32x plus close at 1x/.25x, light and dark; retain original review evidence, add merged-SHA results in `reviews/equipment-v081/merged-weapons/`. No new approval assumed. If already running the original player candidate, preserve its completed evidence separately; rerun affected tests on the merged SHA before claiming a combined pass.
Main synchronization, new enemy/boss polish and V2 integration are later developer assignments, not part of this review.
