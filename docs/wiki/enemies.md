# Enemies and waves of Area 01

[Wiki home](README.md) · [Weapons](characters.md) · [Drops and XP](loot-and-equipment.md) · [Profession gate](progression-and-saves.md)

In the W2 playtest [`9fb66ec`](https://github.com/rua-den/void-rebirth/commit/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1), Area 01 is the playable arena. Conquest advances from wave 1 to wave 30. Ordinary waves end when the spawn queue is empty and all active enemies are gone. Each wave clear heals 30% of the player's maximum HP, up to the maximum; this is separate from Base's in-wave regeneration.

| Enemy | First wave | What to watch for | Base HP / Physical ATK / DEF | Kill XP |
|---|---:|---|---:|---:|
| Grunt | 1 | Slow chaser, and the most frequent body between you and a target. | 40 / 8 / 0 | 1 |
| Swarmer | 4 | Fastest ordinary enemy; low health, shorter attack interval than a Grunt. | 20 / 5 / 0 | 1 |
| Brute | 8 | Slowest mover; stronger hits and a wider reach than the other regulars. | 140 / 20 / 2 | 1.5 |
| Hollow Warden | 30 | One boss with escorts and a one-time enrage. | 2,100 / 38 / 4 | 4 |

Values in the table are **before wave scaling**. For each wave above 1, regular enemies gain 4 percentage points of base HP and 3 of base attack. The boss is not wave-scaled. The earlier wiki's 3,000 HP is not the Warden fixture in this revision. [Enemy stat rows and wave scaling](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/domain/stats/base/fixture_stat_tables.gd) · [Movement, reach and cadence](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/domain/combat/actions/fixture_combat_tables.gd) · [Typed enemy binding](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/content/definitions/v101_w1_battle_content.gd).

## Hollow Warden and Farm

The Warden enters at the top edge; six Grunt escorts use wave-29 scaling. If the living boss reaches half HP or less, it enrages once and summons four Swarmers. **Kill the Warden and survive that step** to complete Conquest. You do not need to clear every escort. If you die on the same step, defeat takes priority and the wave is not cleared.

After victory, the same arena runs repeatable **Farm cycles at wave-20 difficulty**, not a stream of new areas or bosses. A cycle's scheduled enemies are 13 Grunts, 9 Swarmers and 3 Brutes: **26.5 character XP** if all are credited. Area 02 can appear as unlocked in progression while remaining a **Coming soon** destination; it cannot be played here. A saved clear of the Area 03 boss (Quarry Colossus) and Lv30 are separate gates for [first advancement](progression-and-saves.md).

[Wave counts and intermissions](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/content/waves/wave_fixture.gd) · [Escort and add schedule](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/domain/waves/conquest/wave_schedule.gd) · [Death priority and Farm transition](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/domain/waves/conquest/conquest_run.gd) · [Wave-clear heal](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/application/conquest/conquest_director.gd).

## Historical arena captures

![Original Warrior among a Swarmer, Grunts and a Brute on wave 8](media/e272450/arena-enemies.png)

*Wave 8, original Stickerman revision. The Swarmer is immediately left of the Warrior; the Brute is at lower left.*

![Original Mage facing the Hollow Warden on wave 30](media/e272450/hollow-warden.png)

*Wave 30, same historical build. These images identify the enemies; they are not current W2 screenshots.* [Original capture notes](development-log.md).
