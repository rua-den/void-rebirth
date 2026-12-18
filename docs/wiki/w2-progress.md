# W2 progress, Definition of Done and screenshots

Build `b146319` on `develop/v1.0.1` (code head; screenshots are in [`media/b146319`](media/b146319)). Captured 19 December 2026 in a native Godot 4.8 window on an NVIDIA RTX A1000 Laptop GPU, 1600×900, with a throwaway profile. This is not the owner's Windows iGPU and not a packaged export.

## How much of W2 is done

**W2 Definition of Done: 7.5 of 11 gates, 68%.** A finished gate counts 1, a partly proven gate 0.5, an unproven gate 0. The merge gate is the owner's call and is not counted.

**Requirements implemented with passing automated tests: 18 of 20, 90%.** That is not "finished". No requirement has been signed off on the owner's target device.

## What "DoD W2" means

DoD is the Definition of Done: the list of conditions that must all hold on one exact commit before W2 counts as finished. It comes from the exit gate in the [final W2 plan](../visual/reviews/w1-live-swap-windows/FINAL_W2_PLAN.md). Public release, merging to `main` and W3 need a separate owner decision and are not part of it.

| # | Gate | State | Evidence or what is missing |
|---|---|---|---|
| 1 | Normal launch with no flag reaches the Base menu | Done | Automated normal-launch check passes. The captures use the `--w2-reward-playtest` alias. |
| 2 | All five weapons equip, deliver normal, active and passive, and swap at the action boundary | Done | Locked weapon content, kit-panel and live-swap suites pass. |
| 3 | Guided Wand and first-contact Slingshot | Done | Projectile-trace suite passes. |
| 4 | Same result at every render cadence and at 1×–4× | Done | Cadence-matrix suite passes. |
| 5 | Pack 30 and Stash 24 limits, stable `#` IDs, compare, NEW marker, full notices | Done | Popup 6×5 grid; Pack, Stash and salvage suites pass. |
| 6 | Fault injection and cold reopen keep item rolls, wallet and reserves, and block a second grant or salvage | Partial | Passes headless. A cold reopen of a Windows build is NOT_RUN. |
| 7 | Level 30 plus a Foundation Boss clear, a failed or repeated promotion, and a durable Rank I | Partial | Passes on seeded fixtures. A real play to Level 30 is NOT_RUN. |
| 8 | Canonical suite passes on the exact commit | Done | See the result line below. |
| 9 | Independent focused evidence and a stage-gate review with GO or HOLD | Not run | A developer pass and my own canonical run exist. No independent reviewer has seen this commit. |
| 10 | Real Godot captures of the promoted UI | Partial | This page covers menu, Pack, salvage, skills, battle and attributes. Rank I choice (needs Level 30) and the full-Pack state are not captured. |
| 11 | Physical Windows iGPU frame rate | Not run | Needs the owner's device. A desktop GPU run is not equivalent. |

Canonical result for `b146319`: `check.py` exit 0, 1,259 of 1,259 GUT cases passed (summed from the per-suite logs), all 63 real commands exit 0, and the 7 control commands fail on purpose. The feature verdict stays BLOCKED until the rendered and device gates are observed. Earlier head `c91d748`: 1,241 of 1,241. See the [conformance notes](../maintenance/W2_PLAN_CONFORMANCE.md).

## What is not done

- The Slingshot shows the SLG text fallback in the Pack grid and no R01 prop in the menu preview.
- Rank I is a preview. Its combat, skills and resources are outside W2.
- The Level 30 target of 2–3 hours has no real elapsed measurement.
- The save lease for two game windows was never run with two processes. Only single-process tests exist.
- The weapon-skill reference and the "Chọn nghề Hạng I" button are in Vietnamese while the rest of the UI is English.
- Attribute points can be spent, but the coefficients that turn STR, AGI, VIT and INT into stats are not decided.
- Generated `.uid` and `.import` files for some scripts and atlases are not tracked.

## Screenshots of the current build

### Base menu
![Base menu on a fresh profile](media/b146319/01-base-menu.png)

A fresh profile has one Base character, Level 1, and the Pack holds five Bronze weapons. Start stays disabled until a weapon is equipped.

### Pack popup
![Pack popup with a 6 by 5 grid and a 6 by 4 Stash](media/b146319/02-pack-popup-6x5.png)

The Pack opens as a modal. It has 30 cells in 6 columns by 5 rows and a Shared Stash of 24 cells in 6 by 4. Select a cell to see its actions. Escape or CLOSE returns to the menu.

![Selected item compared with the equipped item](media/b146319/03-pack-item-compare.png)

Selecting a cell compares its rolled values with the equipped item in the same slot. Reading does not change anything.

![Salvage confirmation](media/b146319/04-pack-salvage-confirm.png)

SALVAGE asks first and shows the exact Gold and Cogs. The last usable weapon shows KEEP LAST WEAPON instead.

![Item stored in the Shared Stash](media/b146319/05-pack-stash-store.png)

STORE moves an item to the Shared Stash in the menu. TAKE brings it back if the Pack has room.

![Pack after equipping a weapon](media/b146319/06-pack-after-equip.png)

![Base menu with a weapon equipped](media/b146319/07-base-menu-equipped.png)

### Battle
![Battle early in Conquest](media/b146319/08-battle-early.png)

![Weapon skill reference for the five families](media/b146319/09-battle-weapon-skill-reference.png)

The reference lists the normal attack, the weapon active with its base cooldown, and the passive for all five weapons. Only the equipped family is active.

![Battle at a later wave](media/b146319/10-battle-wave-progress.png)

![Pack during battle with Weapon swap](media/b146319/11-battle-pack-weapon-swap.png)

In battle only the Weapon can be swapped. The swap waits for the current action to finish. The grid shows the NEW marker on the newest drop.

### Progression
![Menu after returning from battle](media/b146319/12-return-to-menu.png)

![Attribute allocation after levelling up](media/b146319/13-attribute-allocation.png)

Each level gives 5 attribute points, spent on STR, AGI, VIT or INT from the menu.

## Regenerate the screenshots

Run this from the repository root with the pinned Godot 4.8 on Windows. Point `APPDATA` and `LOCALAPPDATA` at an empty folder first so the game does not touch a real save.

```powershell
$env:APPDATA = 'D:\scratch\capture\Roaming'; $env:LOCALAPPDATA = 'D:\scratch\capture\Local'
.\.tools\godot\Godot_v4.8-stable_win64_console.exe --path . --rendering-driver opengl3 --resolution 1600x900 -s res://tools/visual/wiki_capture.gd -- D:\scratch\shots
```
