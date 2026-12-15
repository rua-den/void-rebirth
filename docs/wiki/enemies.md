# Enemies of the first area

**Current baseline:** Four live enemy rigs under [presentation/enemies](../../game/presentation/enemies/) (Grunt, Swarmer, Brute, Hollow Warden). Stock rendering default; Grunt part atlas opt-in. Earlier captures are historical; fixture values are not final balance. See [acceptance ledger](../MVP_ACCEPTANCE.md).

[Wiki home](README.md) · [Characters](characters.md) · [Development log](development-log.md)

Regular enemies enter from arena edges and chase the active character. The wave schedule adds faster and tougher enemies as conquest progresses.

![The Warrior among Grunts, Swarmers, and a Brute during wave 8](media/e272450/arena-enemies.png)

*A Swarmer is immediately left of the Warrior, the Brute is at lower left, and the upright red enemies are Grunts.*

| Enemy | First appearance | Role | Base HP / attack |
|---|---|---|---:|
| Grunt | Wave 1 | Baseline chaser and the most common enemy. | 40 / 8 |
| Swarmer | Wave 4 | Fast, low-HP enemy that closes distance quickly. | 20 / 5 |
| Brute | Wave 8 | Slow enemy with higher health, defense, and damage. | 140 / 20 |
| Hollow Warden | Wave 30 | Conquest boss with an enrage phase and four summoned adds. | 3000 / 38 |

Base stats are from the current design fixture. Regular enemy health and attack scale with conquest wave. Farm repeats the wave-20 difficulty. The boss uses its own stats. [Wave and enemy balance fixture](../decisions/DELEGATED-2026-12-13.md#enemies-base-stats-at-wave-1)

## Hollow Warden

![The purple Hollow Warden towers over the Mage during wave 30](media/e272450/hollow-warden.png)

The Warden spawns at the top edge at the start of wave 30. At half health it enrages once and summons four adds. Conquest completes after the required enemies are cleared with the player alive. [Conquest wave spec](../features/F07-conquest-waves.md)
