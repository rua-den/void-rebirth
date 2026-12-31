# Main Character R01 — separate character lane

Owner direction 31 Dec 2026: volumetric dark-fantasy Stickman, not human portrait; mannequin-style shared body for equipment. First pilot: Warrior in Tier II forged steel. Tier II equipment is not Rank II advancement.

Base `5e67177c1b58232b9446be2e445285ce2522a6de` (W24 verified 33/33 enemy atlas main). Source archive branch `work/arena-dark-fantasy-art-r01` at `fc37725ee0453814fff0e98cae156f94ee0a7b90`. Six exact source files copied unchanged, not the other map, enemy, rank portrait or VFX candidates. No new generated art; existing source sheet hashes are recorded in their SOURCE.md files.

- Shared body: [source](../visual/art_candidates/profession/stickman_shared_body_template/r01/source.png), [template](../visual/art_candidates/profession/stickman_shared_body_template/r01/template.json).
- Warrior Tier II: [source](../visual/art_candidates/profession/warrior_tier_2_wearable_pilot/r01/source.png), [candidate parts](../visual/art_candidates/profession/warrior_tier_2_wearable_pilot/r01/parts.json).

## Next implementation / visual gates

1. Capture a legal current Warrior bare versus full existing Tier II, actual Godot at both facings and 720p/1080p; historical Brawler board is not current Warrior evidence.
2. Fit source shading onto canonical 13-part atlas mask and existing opt-in Warrior render seam. Keep the original 15 bones, 17 mounts, logical body dimensions, pivots, sole/grip, mirrored side IDs, 39 clips and two drills. Do not change default bare rig or runtime until isolated fit is accepted.
3. Fit each of 11 armor pieces to existing mounts, preserving slot ownership; shoulders tied to chest; helmet must not bake another face, near/far overlap and draw order validated; neck/ring remain icon-only. Keep existing weapon art, hand sockets, mechanics, item IDs/stats, save and loot.
4. Test per-slot, full gear, mixed gear, equip/unequip/reload and both facings, idle/run/attack contact/terminal clips; native framebuffer evidence and comparison at real game size. Run geometry and authority parity regression before any separate integration decision. Physical target and benchmark remain NOT_RUN.
5. Expand to other class/rank art only after pilot passes visual review, no invented progression rules. Publish work incrementally to this branch; preserve existing baseline and no merge without owner direction for this lane.

Current status: source-only. No Godot runtime changes, tests, captures or performance run for this branch yet.
