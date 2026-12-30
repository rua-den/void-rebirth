# Void Rebirth · W21.5 implementation handoff

Owner request · Implement the Skill Tree loadout editor and compact Inventory in Godot and test both before W22 or W23. Communicate in Vietnamese. This branch packages inputs only. No runtime change, merge or release.

## Start here

- Handoff branch `plan/w21-5-handoff`, coordinator KANE. Keep until the implementation and its inputs are archived or integrated and the owner approves retirement. Follow [recovery](../RECOVERY_GUIDE.md).
- Baseline `origin/main` at `e09f61e08dae916d637772bf44110391e223b644` includes PR #51. Preserve the new default for all 33 high-detail enemies and the user's option to disable them. Fetch and record the latest main SHA. If it moved, inspect the delta and keep subsequent changes. Start a separate implementation branch from current main. No dependency on the prior thread's workspace.
- Read [AGENTS](../../../AGENTS.md), [review workflow](../../REVIEW_HANDOFF.md), [decisions](../../v1.0.1/DECISIONS.md) and [AIE V6 Codex profile](https://github.com/rua-den/aie/blob/2619dabd9c5737f90cda63e7db660cec56e3211a/profiles/codex/AGENTS.md). No global installation required.
- [Interactive reference](prototype.html) contains both screens. Download or open the HTML from a checkout. Start in Inventory and switch to Kỹ năng, or append `#skills` when opening the local file. Screenshots below are design references. Use the game's current rig, art, skill definitions, real saves and item IDs. Sample names, amounts, unlocked nodes, illustrative character and long affix list are mock data.

## 0 · Recover prior weapon work before branching workers

The four local commits ending at `4a6fb5b0528c8d12ddca38977e09a7f068fddcf3` were based on `76d5f25ccda6b9c7d77ffdcded974a2207acea63`. They are absent from the recorded PR #51 main. [Portable patch](pre-w22-weapons.patch.gz) carries their combined game and test diff only. From the implementation branch, after fetching the handoff branch, export it with:

```sh
git show origin/plan/w21-5-handoff:docs/maintenance/w21-5/pre-w22-weapons.patch.gz | gzip -dc > /tmp/w215-weapons.patch
git apply --stat /tmp/w215-weapons.patch
git apply --check /tmp/w215-weapons.patch
```

Check the current tree for equivalent work. If already present, skip it. Otherwise have one Sol worker restore the missing changes in a separate local commit, reconciling any overlap with new main. Preserve both PR #51 and weapon localization tests in test_audio_settings.gd. Validate Saber +10% physical attack on direct contact against full-health targets and Claws 2% life steal floored per applied hit. Recheck the two-slot weapon swap and the 15-family matrix before setting the shared worker base. Earlier results are historical only.

## A · Skill Tree and loadout

![Loadout reference](VR-W21.5.png)

- Keep the Base preview read-only. In Rank I keep the real three branches, existing learn/upgrade/respec flow and an always-visible loadout. Provide Edit, Apply and Cancel. At promotion Lv.30 both slots can be empty. Explain the first learn at Lv.31 for 1 SP. Do not grant a free skill or change the skill economy.
- Drag a learned class active onto a slot, tap to select then tap a destination, or use keyboard focus and Enter. Highlight valid targets. Swap occupied slots, replace with another learned active, clear and compact. Reject duplicates, gaps, locked or foreign skills, passives and weapon actives. Cancel invalid drops without changing the draft. Escape cancels editing first.
- Apply the complete ordered draft in one transaction validated against character, revision, rank, learned skills and menu state. Two successive set_slot commands cannot guarantee an atomic swap. Preserve the previous saved build on stale data or write failure. Clear the draft on character change. Keep changes out of combat until committed. Do not allow editing during battle.
- Maintain two class slots, separate weapon skill, automatic passives and existing order of eligible casts. Future slots 3 and 4 are locked visual hints only. Changing weapons updates the weapon action without removing class skills or resetting cooldowns.

## B · Inventory, equipment and shared stash

![Inventory reference](VR-Inventory.png)

- Keep 50 bag cells, 8 equipment slots around Kane, compact currencies, capacity and a short totals row. Show bag, stash and skills as reachable views. Preserve real stash capacity, filters, sort, item movement, try-on and the existing battle swap restrictions. Keep the main view clear of persistent detail panels.
- Hover shows a small card beside the pointer. Click pins it. Touch or keyboard opens the same information. Always compare bag and stash candidates against the worn item in the matching slot. No extra Compare button. Show old → new, signed gains and losses, removed affixes and ties. Compare against zero for an empty slot. An equipped item shows current values and Unequip.
- Flip and clamp the card at screen edges. For long rolls scroll only stat rows, keeping name and actions visible. On narrow screens open opposite the touch. Outside click, repeat click, close or Escape dismisses. Selection follows instance ID through sorting, pickups and moves. Dragging must not accidentally equip or salvage.
- Preserve equip, remove, transfer, try-on, lock, enhancement, filters, salvage and confirmation paths. Keep secondary actions accessible under More. Verify eligibility, full inventory, full stash, two identical-looking items and failed transactions. Do not change loot, combat balance, save schema or introduce Gear Score.

## Team and acceptance

KANE coordinates, reads diffs and reruns checks. Use at most two independent workers, one writer per file and separate worktrees. If limited to one, serialize. A uses Sol 6.2 Medium for skill_build, application/skills and associated tests. B uses Luna 6 Medium for screens/inventory and UI tests. Escalate cross-module persistence risk to Sol. Assign shared shell, localization, command dispatch and test registration to a single integration worker after both slices. No nested delegation. Use a fresh, read-only Sol reviewer on the exact integrated SHA. Report actual model availability and any routing deviations.

Use pinned Godot 4.8 and GUT 9.7.1. Start with `python tools/bootstrap/setup.py --engine` and the isolated `tools/bootstrap/check.py` runner. Record exact commands, exits, clean user roots, tested SHA, failures, reruns, skipped coverage and screenshots. If a suite times out, isolate its scripts on fresh disposable profiles and distinguish those results from a full CI pass.

1. Check learning, drag, touch, keyboard, swapping, clearing, cancel, stale revision and failed save. Verify actual casts and persistence across restart, weapon swaps and character changes. Cover five professions, 15 normals, 15 weapon actives, base passives and 90 legal class-active/weapon combinations.
2. Check hover, pin, edge placement, long stat lists, item 50, unequip, stash, try-on, enhancement, salvage protection, reload and item conservation. Exercise bag → equip → skills → fight → reload. No lost or duplicated items.
3. Capture the real Godot screens at 1280×720 and 1920×1080 in VI and EN. Report untested devices honestly. Resolve blocking regressions and review fixes on the final revision. Stop after W21.5. W22, W23, public release and remote integration require separate direction.
