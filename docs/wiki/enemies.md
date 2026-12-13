# Enemies of the first area

[Wiki home](README.md) · [Characters](characters.md) · [Development log](development-log.md)

Regular enemies enter from arena edges and chase the active character. The wave schedule adds faster and tougher enemies as conquest progresses.

![The Mage surrounded by Grunts, a Swarmer, and a Brute during wave 8](media/46b33bf/arena-enemies.png)

*The nearest small enemy left of the Mage is a Swarmer. The large red enemy to the right is a Brute. The other red enemies are Grunts.*

| Enemy | First appearance | Role | Base HP / attack |
|---|---|---|---:|
| Grunt | Wave 1 | Baseline chaser and the most common enemy. | 40 / 8 |
| Swarmer | Wave 4 | Fast, low-HP enemy that closes distance quickly. | 20 / 5 |
| Brute | Wave 8 | Slow enemy with higher health, defense, and damage. | 140 / 20 |
| Hollow Warden | Wave 30 | Conquest boss with an enrage phase and four summoned adds. | 3000 / 38 |

Base stats are from the current design fixture. Regular enemy health and attack scale with conquest wave. Farm repeats the wave-20 difficulty. The boss uses its own stats. [Wave and enemy balance fixture](../decisions/DELEGATED-2026-12-13.md#enemies-base-stats-at-wave-1)

## Hollow Warden

![A purple Hollow Warden with a full-width enemy health bar towers over the Warrior during wave 30](media/46b33bf/hollow-warden.png)

The Warden spawns at the top edge at the start of wave 30. At half health it enrages once and summons four adds. Conquest completes after the required enemies are cleared with the player alive. [Conquest wave spec](../features/F07-conquest-waves.md)
