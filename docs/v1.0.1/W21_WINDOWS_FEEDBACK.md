# W21 · Windows playtest follow-up

29 December 2026 · Owner feedback after [W20 #37](https://github.com/rua-den/void-rebirth/pull/37).
Implementation in PR #39 from 805c0ac84cfe6928b55bb4e5b495e47f61e62b56. Keep prior progression, saves, combat timing and loot rolls intact except for the specific changes listed here.

## Resume here

- Source baseline on main `7cb61ba2da7d2ca5f4cc233389f7b638c592c33d`. [Windows session](../playtests/sessions/playtest-2026-12-29T03-52-51Z-39644.jsonl) at 221700 ms shows Area 02, wave 15, Wand, 3×, 30 items carried and 13 on the ground. Reproduce that state for the inventory pass. The session has no end marker. Use it as a sample only.
- Planning branch `plan/w21-windows-feedback`, maintained by Codex until the plan lands. Keep implementation separate. Fetch main and the plan before resuming, check existing PRs and record the exact implementation base. Do not repeat work already verified on a newer head.
- **Next action** Check CI on the latest PR head, audit residual English in dynamic strings and verify Windows. Verify A1 on a fresh Windows checkout during D.
- At each stopping point commit the smallest coherent change and update this page on the working branch. Record task ID, branch, tested SHA, command and exit, passing/failing counts, screenshot or log, remaining blocker and the next concrete action. Push the checkpoint before switching tasks. Mark incomplete verification NOT RUN. Move the cursor only when the corresponding acceptance checks pass.

| Order | Owner item | Deliverable | Depends on | Status |
|---|---|---|---|---|
| A1 | 1 | Clean Godot import | — | METADATA READY |
| A2 | 2 | Actual Skill Tree preview and learned skills | — | VERIFY |
| A3 | 3 | Cooldown without digits | — | LOCAL PASS |
| B1 | 5 | Language selector and translation keys | — | VERIFY |
| B2 | 6 | 50 slots and auto-pickup filters | B1 | LOCAL PASS |
| B3 | 4 | All eight equipment slots during combat | B2 | VERIFY |
| C1 | 7 | Live character and compact equipment slots | B3 | VERIFY |
| C2 | 8 | Salvage and restore focus | B2 | LOCAL PASS |
| C3 | 9 | Drag to arrange the pack | B2, C2 | LOCAL PASS |
| D | 1–9 | Localization sweep and Windows regression | A1–C3 | IN PROGRESS |

## A · Editor and skills

### A1 · Keep the checkout clean

The screenshot shows 134 unstaged entries, including script UIDs and two asset directories. The baseline tracks `game/application/composition/v101_codex.gd` but fetching its sibling .uid returns 404. Verify the other paths individually.

1. In an isolated clone run `git status --short --untracked-files=all`, then `godot --headless --editor --path . --import` with pinned Godot 4.8, then repeat status. Check the actual editor on Windows too.
2. Commit missing stable script UIDs and required runtime import metadata with their sources. Check for duplicate IDs, broken resource references, case-only differences and import churn. Exclude confirmed review-only content from import narrowly. Preserve authored settings. Avoid global UID/import ignores and destructive cleanup.
3. Re-clone the candidate, import twice and open the editor. Require zero unexpected changes. After F5 and normal quit allow only the intentional session JSONL. If old local sidecars collide on pull, back them up and compare with the tracked versions before reconciling them.

### A2 · Change the screen in the screenshot

Open Skill Tree at Base level 21, Boss cleared, Wizard selected, Wand mastery 17. Trace the Rank I preview route separately from `screens/skill_build/skill_build_screen.gd` and the three combat HUD tiles updated in W20.

- Bind the actual profession, active, passive and mastery nodes to catalog identities. Reuse `ui/icons/skill_glyphs.gd` for the correct skill. Replace repeated bolts, question marks and generic arrows where data exists. If a choice is genuinely undecided, show a labeled locked choice with its prerequisite. Never invent a learned skill.
- Keep locked artwork recognizable with a small lock. Show name, effect, unlock requirement and mastery progress on hover, keyboard focus or selection. Use the right panel for the selected node and reduce repeated profession text. Keep the connected progression and distinguish selected, available, learned and equipped states.
- Capture all five professions before unlock and after Rank I. Verify preview spends no points, does not reveal hidden rolls and keeps level 30 plus boss requirements. Check point spend and both active slots after unlock.

### A3 · Remove numeric countdowns

In `hud/skill_button.gd` remove the countdown text and its backing plate. Check `hud/class_skill_strip.gd` for the same behavior. Keep the radial sweep, ready cue, key prompt, AUTO status and non-timer stat bonuses. Preserve cooldown authority and input gating. Check ready, busy, 0.1 seconds remaining and ready again at 1× and 3×. No digits should cover the icon.

## B · Player options and inventory rules

### B1 · English and Vietnamese

Add Settings → Language with English (en) and Tiếng Việt (vi). Default existing installs to English and persist the selection locally. Apply immediately without resetting a run or losing selection. Use translation keys and parameterized strings for all visible menus, combat HUD, results, Settings, Skill Tree, item names, help, warnings, confirmations and tooltips. Keep saved IDs and telemetry stable. Check English fallback, missing-key parity, Vietnamese diacritics, wrapping and restart persistence. Add both languages to each subsequent slice.

### B2 · Pack size and automatic pickup

- Raise personal capacity from 30 to **50** consistently in domain checks, projections, pickup, unequip, rewards, save validation and counters. Keep shared stash at 24. Load a full old save, fill slots 31–50, reject item 51 safely, reload and compare IDs, rolls, upgrades and locks.
- Proposed Settings → Loot controls: automatic pickup on/off, minimum quality, tier and equipment slot filters. Default to all eligible items. Persist choices and apply them before automatic transfer. Combine enabled filters with AND. Show the active filter and a reset action.
- Keep rejected drops on the floor under existing lifetime and overflow rules. Manual pickup and Pick Up All deliberately bypass filters, still respecting capacity. Keep visibility, currency and quest rewards independent. Test mixed qualities, disabled auto-pickup, full bag, hidden floor art, partial bulk pickup and reopening Settings during combat. Never auto-salvage rejected gear.

### B3 · Equip, swap and remove in combat

Replace the weapon-only restriction in both the authoritative transaction and the UI, including `screens/inventory/pack_popup.gd`. Support Weapon, Helmet, Chest, Pants, Gloves, Boots, Necklace and Ring in menu and battle. Preserve eligibility, existing weapon rules, mastery and class skills.

- Validate the complete exchange before mutation. A full pack may swap into an occupied slot by returning the old item to the source cell. Reject unequip into a full pack without loss. Explain failures next to the action.
- Recompute stats and appearance once. Clamp current HP to a reduced maximum and prevent healing by repeated swaps. Keep active timers and buffs intact. Exercise all eight slots at speed, invalid equipment, rapid input and save/reload. Assert item conservation and no duplicate bonuses.

## C · Pack and equipment layout

### C1 · Replace the right-hand list

Keep the pack and shared stash accessible on the left and comparison in the middle. Replace the long right-hand list with Kane wearing the current equipment and eight compact slots around him. Reuse gameplay layers and actual mount points. Show jewelry or missing visual layers in their slot icons. Update immediately after a successful exchange. Keep the equipped appearance stable while inspecting another item.

Selecting a slot opens its details and actions in the comparison panel. Hover/focus exposes name, quality, stats and lock state. Keep the stat icons and hide instance numbers. Test empty, partial and full outfits, all 50 items and access to stash without clipping. Use scrolling or tabs at smaller sizes.

### C2 · Trash icon and focus

Replace the red X on Salvage with a trash can and localized action tooltip. Preserve salvage rewards, confirmation and locked/equipped safeguards. After successful removal rebuild the grid, scroll to the first occupied cell, select it and move actual keyboard focus there. Clear stale comparison when empty and focus a safe navigation action. Cancel or failure keeps the original selection. Test first, middle, last and only item, plus repeated Enter so focus cannot trigger another salvage.

### C3 · Drag and drop

Drag a pack item by instance ID. Show a ghost and destination highlight. Move into an empty cell or exchange two occupied cells. Preserve gaps and positions on reopen and reload using stable slot data compatible with older compact saves. Auto-pickup fills the first free cell. Keep the selected item and its comparison attached to its ID.

Cancel on Escape, outside drop, stale item or invalid destination. Keep click inspection and provide a keyboard move action. Do not turn an accidental drop into stash transfer, equip or salvage. Test scroll edges, slot 50, duplicate-looking items, locked items, pickup during drag and save round-trip. Compare the full item set before and after each operation.

## D · Exit checks and checkpoint log

Run the relevant Godot/GUT suites, then full CI on the implementation head and independent review. Capture the actual F5 game at 1920×1061 and 1280×720 in both languages. Cover the level-21 preview, cooldown, 50/50 pack, outfit, filtered floor, drag and post-salvage focus. Replay the baseline combat scenario and compare frame times with similar enemy and drop counts. Keep Windows results separate from software renders.

| Date | Evidence | Result | Resume |
|---|---|---|---|
| 2026-12-29 | Owner screenshots, Windows JSONL and source spot checks at 7cb61ba | Plan recorded. Runtime changes and acceptance tests NOT RUN. | A1 clean import |
| 2026-12-29 | A1 · 107 scripts and 26 textures missing metadata in the Git tree | Godot 4.8 isolated import exit 0. All 133 hashes stable on reimport. Windows editor NOT RUN. | A2 and A3 |
| 2026-12-29 | A2 A3 | Godot 4.8 rendered the level 21 Wizard preview with four catalog skills. Removed numeric overlays and updated HUD and tree tests. | B1 language settings and B2 loot. |
| 2026-12-29 | B2 | 50 slots, quality, tier and slot filters plus manual pickup. Godot 4.8 main scene smoke exit 0. | Finish B1 and B3. |
| 2026-12-29 | B3 C1 C2 C3 | Live armor uses the existing guarded commit. Local isolated Godot runner passed both new floor and wearable transaction scenarios. Pack view and arrangement hooks wired. CI and UI checks pending. | B1 language and D regression. |
| 2026-12-29 | feature/w21-windows-feedback · 9452ed4 · [bootstrap](https://github.com/rua-den/void-rebirth/actions/runs/52449153625) | 0/4 shards passed. Floor salvage focus, full bag goal, live gear and inventory fixtures failed. Field sign passed. | Update interaction tests and guard live swaps against XP and healing. |
| 2026-12-29 | B1 B3 C1–3 · local follow-up | Added locale selector, translated pack headers and guarded automatic selection. Godot 4.8 isolated assertion adapters passed 9 HP and 2 runtime cases, exit 0. Full phrase coverage, Windows and final CI NOT RUN. | Render both locales and recheck bootstrap. |
| 2026-12-29 | 67f1b74 · [bootstrap](https://github.com/rua-den/void-rebirth/actions/runs/52451786989) | Field sign passed. Four bootstrap shards failed on layout carried between fixtures and outdated capacity or traversal assumptions. | Isolate fixture layouts and exercise saves 25–50, rejection at 51. |
| 2026-12-29 | B1 C2 D · follow-up to 67f1b74 | Godot 4.8 headless local adapter exit 0, 9 floor UI tests + 2 preference tests. Mesa llvmpipe rendered menu, settings, level 21 Wizard with Wand mastery 17 and boss cleared, and pack in en/vi at 1280×720 and 1920×1061 windows (1886×1061 inner image). Fixed multiline translation and added skill names. | Recheck GUT, remaining dynamic phrases and physical Windows. |
| 2026-12-29 | 586cb9b · C1 · local Godot 4.8 headless assertion adapter | Rank button test attempted Unequip without selecting the worn slot. After selecting Slot_weapon, 9/9 wearable path tests passed, exit 0. Pack inspection 11/11, salvage 12/12, inventory acceptance 5/5, reward playtest 7/7 passed locally. | Run all four GUT shards on updated fixture. |
| 2026-12-29 | 6ff2b30 · A2 B1 D · Godot 4.8 local assertion adapter and Mesa llvmpipe | UI round 3 passed 27/27. Rendered all five professions before and after promotion using preview and build fixtures. Filled the missing free core effects directly from class data. Local tree + settings tests 13/13 exit 0. Captured combat with three floor drops at 50/50 and 49/50 after salvage. | Check final CI. Windows F5, exact owner session performance replay and exhaustive localization remain unverified. |
| 2026-12-29 | e6e2eb5 · independent review · C2 A3 | Forced a fresh loot projection between two trash clicks and reproduced a second loss (3 failed assertions). Carried the automatic selection ID through focus restoration. Same test now passes, exit 0. Godot 4.8 local class strip adapter 8/8, rendered ten weapon samples at 1×/3× including busy, 0.1 s and ready. Translated custom HUD titles and costs. | Final regression on PR head. Physical Windows and exhaustive phrase audit remain open. |
| 2026-12-29 | 26a2c27 · C2 C3 · independent tester and reviewer | Verified GitHub Pack and floor blobs. Godot 4.8 headless pointer and keyboard, slot 50 visibility, layout reload and post-refresh repeated trash all passed in isolation. | Keep automatic selection inert until activated. |
| 2026-12-29 | B2 D · reproduction against 26a2c27 | Controlled progression in an isolated run at level 21, Wand, Area 02 wave 15, 3×, 30 of 50 items and 13 drops. Found false full-pack text with auto pickup disabled. Suppressed the incorrect floating label and warning chip. After correction 10/10 isolated floor UI tests passed, exit 0. Godot framebuffer reproduced the counts with zero false full-pack chips. | CI on candidate. This is a scenario fixture with forced kills, not the original Windows timing trace. |
| 2026-12-29 | db608ba · [bootstrap 251](https://github.com/rua-den/void-rebirth/actions/runs/52453635344) | Shards 0 and 1 passed. Shard 2 expected helmet removal to be blocked. Shard 3 expected the old reward total. Area 02 opening admitted 46 drops, including the first Silver item with its catalog award of 10 cogs. The new total is 229 gold and 36 cogs. | Test-only corrections and checklist. No changes to drops or wallet code. |
| 2026-12-29 | B3 D · Godot 4.8 local adapter | All 4 Area 02/03 conquest halves and 7 wearable ownership cases passed, exit 0. Equipment test now removes and re-equips all seven wearables at simulation boundaries, rejects concurrent removal, and checks IDs and restored stats. The weapon slot retains its live swap restriction. | Verify bootstrap and framebuffer checks on the final head. |
