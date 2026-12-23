# Loot, wallet and equipment

[Wiki home](README.md) · [Weapons](characters.md) · [Enemies](enemies.md) · [Progression and saves](progression-and-saves.md)

**W2 playtest [`9fb66ec`](https://github.com/rua-den/void-rebirth/commit/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1).** A kill can give three separate things: character XP, Gold/Cogs for the character who earned them, and an equipment offer. Currency is not an item and takes no Pack slot. A Gold-quality weapon is not a Gold currency drop.

## What drops?

The first eligible **ordinary** kill offers one Bronze weapon. A boss does not use up that guarantee; a full Pack **does** consume it, and the offered weapon then lies on the arena floor. Afterward, the game rolls an equipment chance, then uses relative weights to pick the quality if the roll succeeds. Weapon family is equally weighted across the five Base families, independent of which one you have equipped. There is no separate medium enemy in Area 01.

| Enemy | XP per kill | Equipment chance | Quality weights, conditional on an offer (Bronze : Silver : Gold) | Gold currency | Cogs |
|---|---:|---:|---|---|---|
| Grunt / Swarmer (small) | 1 | 45% | 30 : 0 : 0 | 30% for 1–3 | 10% for 1 |
| Brute (large; medium uses this table) | 1.5 | 35% | 30 : 15 : 0 | 40% for 2–5 | 20% for 1–3 |
| Hollow Warden | 4 | 100% | 30 : 20 : 5 | 100% for 100–150 | 100% for 30–40 |

**How to read the odds:** a Brute offers Silver on 35% × 15/45 ≈ **11.67% of ordinary rolls**, not 15% of kills. A Warden always offers a weapon, but only 5/55 ≈ **9.09%** are Gold quality; a Gold Wand specifically is 5/55 × 1/5 ≈ **1.82%**. These are authored probabilities, not measured rates or a promise for the next kill. Ordinary enemies cannot roll Gold equipment. [Equipment gates, quality and group mapping](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/domain/rewards/loot/v101_w2_equipment_rewards.gd) · [Gold/Cog rolls](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/domain/rewards/loot/v101_currency_roll.gd) · [XP schedule](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/content/progression/exp_fixture_data.gd).

## Read a weapon roll

| Tier 1 quality | Main stat on a drop | Secondary lines | Salvage payout |
|---|---|---:|---|
| Bronze | +20–22 attack | 0 | 1 Gold + 1 Cog |
| Silver | +23–25 attack | 1 | 2 Gold + 2 Cogs |
| Gold | +26–28 attack | 2 different lines | 3 Gold + 3 Cogs |

Attack is Magic ATK for Wand, Physical ATK for Sword, Slingshot, Gloves and Dagger. Secondary options: **+1–2 Physical DEF**, **+1–2 Magic DEF**, **+2–4 Max HP**. A Gold Wand with +28 Magic ATK, +3 Max HP and +2 Magic DEF is a legal roll; two copies of the same secondary are not. The five starters use exactly +20 rather than a random Bronze roll. [Authored stat bands and family weights](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/content/definitions/v101_w2_trial_reward_content.gd) · [Salvage payouts](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/domain/inventory/storage/v101_salvage_payouts.gd).

## Pack, equipment and Stash

1. Open the Pack in the menu with the chest icon (labelled **n / 30**, tooltip "Open Pack"). Select an item cell in the 6×5 grid. Compare the selected copy's name, number, quality and rolls with the item in its equipment slot. Two Wands may not be interchangeable. **EQUIP** fills an empty slot; **SWAP** exchanges with the equipped copy.
2. The **Pack holds 30 unequipped items per character**. **Shared Stash holds 24 for the profile**. Use **STORE** from Pack and **TAKE** from Stash at the menu. A full destination rejects the transfer; the original stays where it was. Wallets, unlike the Stash, are not shared.
3. During a run, use the live Pack to **SWAP** an eligible weapon into the occupied weapon slot, even when the Pack is full. The old weapon takes the outgoing copy's place. Return to the menu for Stash or unequip; equipping other gear stays locked in combat.
4. To salvage, open the Pack in the menu **or during a run**, select an unequipped Pack copy and press **SALVAGE**. A **Bronze** item is salvaged on that one click. **Silver** and **Gold** show the payout first: **CONFIRM SALVAGE** or **CANCEL**. Stashed items must be taken out first; equipped items must be removed. A stale confirmation or failed save does not grant a partial payout. A salvage during a run is saved at the run's next checkpoint.
5. If a drop arrives at **30/30**, it stays on the arena floor with its exact roll. **Click it** to pick it up, or press **PICK UP ALL** (oldest first, until the Pack is full); free a slot first by salvaging. At most **20** drops lie there: a new one pushes out the oldest, which is then lost. Floor drops last only for the run. They survive a retry and Farm cycles in the same area, and are cleared on return to the menu, an area change and quit. XP, Mastery when eligible, and currency credit as usual.

The equipment schema has eight slots: Weapon, Helmet, Chest (armor), Pants, Gloves, Boots, Necklace and Ring. **The trial drop pool is weapons only.** Brawler Gloves belong in **Weapon**; they are not a wearable item for the Gloves armor slot.

**At the wallet ceiling:** Gold and Cogs each cap at 9,007,199,254,740,991. Kill currency fills the remaining space in each balance separately. Salvage requires both complete payouts to fit or the transaction is refused and the item stays in Pack. [Settlement and full-Pack behavior](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/application/composition/v101_conquest_rewards.gd) · [Wallet limit](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/persistence/save_wire_numbers.gd) · [Salvage edge cases](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/tests/integration/V101_W2_BASE/test_v101_pack_salvage.gd).

**Source and UI checks:** [Pack and Stash screen](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/presentation/screens/inventory/inventory_screen.gd) · [Capacities and item ownership](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/domain/inventory/storage/v101_profile_items.gd) · [Slot and class definitions](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/content/items/v101_item_template.gd) · [Pack UI acceptance cases](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/tests/integration/V101_W2_BASE/test_w2_inventory_acceptance.gd) · [Salvage confirmation cases](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/tests/integration/V101_W2_BASE/test_v101_pack_salvage_ui.gd).
