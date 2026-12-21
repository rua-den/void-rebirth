# W2 progress, Definition of Done and screenshots

Build `f8c0954` on `develop/v1.0.1` (code head; screenshots are in [`media/f8c0954`](media/f8c0954)). Captured 19 December 2026 in a native Godot 4.8 window on an NVIDIA RTX A1000 Laptop GPU, 1600×900, with a throwaway profile. This is not the owner's Windows iGPU and not a packaged export.

## How much of W2 is done

**Update 20 December 2026 (`50d728b`, continuous-loop P0 closed): W2 Definition of Done 10 of 11 gates, 91%.** Gates 6, 7, 9 and 10 are now done (rows below); only gate 11, the physical iGPU run, remains. The rest of this page keeps the `f8c0954` record.

**W2 Definition of Done at `f8c0954`: 7.5 of 11 gates, 68%.** A finished gate counts 1, a partly proven gate 0.5, an unproven gate 0. The merge gate is the owner's call and is not counted.

**Requirements implemented with passing automated tests: 18 of 20, 90%.** That is not "finished". No requirement has been signed off on the owner's target device.

## What "DoD W2" means

DoD is the Definition of Done: the list of conditions that must all hold on one exact commit before W2 counts as finished. It comes from the exit gate in the [final W2 plan](../visual/reviews/w1-live-swap-windows/FINAL_W2_PLAN.md). Public release, merging to `main` and W3 need a separate owner decision and are not part of it.

| # | Gate | State | Evidence or what is missing |
|---|---|---|---|
| 1 | Normal launch with no flag reaches the Base menu | Done | Automated normal-launch check passes. The captures use the `--w2-reward-playtest` alias. |
| 2 | All five weapons equip, deliver normal, active and passive, and swap at the action boundary | Done | Locked weapon content, kit-panel and live-swap suites pass. |
| 3 | Guided Wand and first-contact Slingshot | Done | Projectile-trace suite passes. |
| 4 | Same result at every render cadence and at 1×–4× | Done | Cadence-matrix suite passes. |
| 5 | Pack 30 and Stash 24 limits, stable `#` IDs, compare, NEW marker, full notices | Done | Large popup with a 6×5 grid and 6×4 Stash; Pack, Stash and salvage suites pass. |
| 6 | Fault injection and cold reopen keep item rolls, wallet and reserves, and block a second grant or salvage | Done (`b7cde26`) | P0-WP08 on a Win64 export: 35 kills during checkpoint writes, relaunch always equals the previous or new checkpoint, no duplicate grant; 5 clean exits. |
| 7 | Level 30 plus a Foundation Boss clear, a failed or repeated promotion, and a durable Rank I | Done (`b7cde26`) | P0-WP09 organic 1× run: Warden cleared at ~16.6 min, Lv.30 at 218.3 min, Rank I Warrior committed and kept after reopen. |
| 8 | Canonical suite passes on the exact commit | Done | See the result line below. |
| 9 | Independent focused evidence and a stage-gate review with GO or HOLD | Done (`50d728b`) | Fresh-context stage-gate review GO, no code must-fix; canonical check 63 suites, 1,428 tests. |
| 10 | Real Godot captures of the promoted UI | Done (`50d728b`) | Rank I choice, confirm, committed after restart, full Pack popup and HUD in [`media/50d728b`](media/50d728b/README.md). |
| 11 | Physical Windows iGPU frame rate | Not run | Needs the owner's device. A desktop GPU run is not equivalent. |

Canonical result for `f8c0954`: `check.py` exit 0, 56 suites, 1,331 of 1,331 GUT cases passed (summed from the per-suite logs), all 64 real commands exit 0, and the 7 control commands fail on purpose. The feature verdict stays BLOCKED until the rendered and device gates are observed. Earlier heads: `b146319` 1,259 of 1,259 and `c91d748` 1,241 of 1,241. See the [conformance notes](../maintenance/W2_PLAN_CONFORMANCE.md).

## What is not done

- Frame-time spikes of 40–85 ms remain. They come from per-kill reward work and the wave-boundary save, which are outside the presentation layer and were not changed.
- The weapon active casts automatically when its cooldown ends and an enemy is in reach (owner decision 2026-12-19). Click or Q remains an optional manual trigger; it never casts twice. There is no toggle.
- The 2–3 hour Level 30 target has no real elapsed measurement, and the save lease for two game windows was never run with two processes.
- Rank I is a preview. The “Choose Rank I class” button and the whole Rank I flow are in English.
- The HUD has no persistent gold and cog counter, only reward chips. The FPS readout is covered while the Pack popup is open.
- Attribute points can be spent, but the coefficients that turn STR, AGI, VIT and INT into stats are not decided.
- Skill, stat and currency icons are placeholders. Drop a file named after the icon id into `assets/ui/icons` to replace one.
- Enemy shapes are now drawn in batches. They match the old look closely but not pixel for pixel, so check them by eye.

## Screenshots of the current build

### Base menu
![Base menu with a weapon equipped](media/f8c0954/07-base-menu-equipped.png)

The menu shows the character, level, unspent points, the equipped weapon's three skill icons, a large START button and the chest button with the Pack count.

![Base menu on a fresh profile](media/f8c0954/01-base-menu.png)

### Pack popup
![Pack popup with a 6 by 5 grid and a 6 by 4 Stash](media/f8c0954/02-pack-popup-6x5.png)

The Pack opens as a large modal with 30 cells in 6 columns by 5 rows and a Shared Stash of 24 cells in 6 by 4. Select a cell to see its actions. Escape or CLOSE returns to the menu.

![Selected item compared with the equipped item](media/f8c0954/03-pack-item-compare.png)

![Salvage confirmation](media/f8c0954/04-pack-salvage-confirm.png)

![Item stored in the Shared Stash](media/f8c0954/05-pack-stash-store.png)

![Pack after equipping a weapon](media/f8c0954/06-pack-after-equip.png)

### Battle
![Battle early in Conquest](media/f8c0954/08-battle-early.png)

The HUD uses icons for attack, defense and the Pack count. The skill cluster at the bottom right shows the normal attack, the active and the passive of the equipped weapon.

![Skill button on cooldown with the reward chips](media/f8c0954/09-battle-skill-cooldown.png)

The round skill button shows a cooldown ring and the seconds left; the skill itself fires automatically when ready. Reward chips at the bottom left keep a fixed size.

![Battle at a later wave](media/f8c0954/10-battle-wave-progress.png)

![Pack during battle with Weapon swap](media/f8c0954/11-battle-pack-weapon-swap.png)

In battle only the Weapon can be swapped, and the swap waits for the current action to finish.

### Progression
![Menu after returning from battle](media/f8c0954/12-return-to-menu.png)

![Attribute allocation after levelling up](media/f8c0954/13-attribute-allocation.png)

Each level gives 5 attribute points, spent on STR, AGI, VIT or INT from the menu.

## Logs

Every run writes one JSON line per event, prefixed `[PLAYTEST][TRACE]`: clicks with the control under the pointer, key presses, toast text, state, wave and boss changes, arena zoom changes, UI rebuilds, skill readiness, frames over 50 ms with draw-call counts, and an FPS summary every 5 seconds. F5 runs write `docs/playtests/playtest-local.log`; exported builds write `%APPDATA%\void-rebirth\logs\godot.log`. F5 replaces the file on every run, so copy it first if you want to keep it.

## Regenerate the screenshots

Run this from the repository root with the pinned Godot 4.8 on Windows. Point `APPDATA` and `LOCALAPPDATA` at an empty folder first so the game does not touch a real save.

```powershell
$env:APPDATA = 'D:\scratch\capture\Roaming'; $env:LOCALAPPDATA = 'D:\scratch\capture\Local'
.\.tools\godot\Godot_v4.8-stable_win64_console.exe --path . --rendering-driver opengl3 --resolution 1600x900 -s res://tools/visual/wiki_capture.gd -- D:\scratch\shots
```
