# Playable characters

**Current baseline:** Both playable classes use the later graphite locked shared rig, stable mounts and promoted motion library. Gear follows committed item templates. See [body lock](../visual/CHARACTER_BASE_LOCK.md) and [live player rig](../../game/presentation/characters/live/live_player_rig.gd). Early sprite captures and fixture descriptions below are historical reference. Warrior/Mage have independent profiles. Bow/gauntlet and other lab weapons do not add playable classes.

[Wiki home](README.md) · [Enemies](enemies.md) · [Development log](development-log.md)

Warrior and Mage fight automatically. Each class belongs to a separate character with its own progress and items. The numbers below describe the current design fixture at level 1 before equipment.

The visual direction uses thick Stickerman limbs, bent-knee combat poses, and a few angular gear shapes. The silhouette and weapon identify the class at arena scale. Gold marks melee gear, and blue marks casting gear.

The MVP candidate gives both classes one articulated Godot rig with shared arm and leg joints and attachment points for class gear. The preview shows Idle, Run, Attack, Dash, and Cast side by side. Dash is available in the preview for animation review. [Rig design and scale target](../GAME_DESIGN.md#stickerman-rig-and-framing)

```powershell
.tools\godot\Godot_v4.7.2-stable_win64_console.exe --path . res://game/presentation/arena/stickman_rig_preview.tscn
```

The in-game captures below show the earlier sprite revision. Rendered gameplay captures of the articulated rig are tracked in the [MVP acceptance checklist](../MVP_ACCEPTANCE.md).

| Level 1 fixture | Warrior | Mage |
|---|---:|---:|
| Max HP | 220 | 180 |
| Attack | 18 | 34 |
| Defense | 2 | 1 |
| Attack range | 40 | 300 |
| Attack interval | 40 ticks | 75 ticks |

## Warrior

![Stickerman Warrior leaving the center to engage Grunts in the wave-2 arena](media/e272450/warrior.png)

The Warrior is a wide-stance stick figure with a gold sword. The Warrior leaves the center to chase enemies and attacks at close range. When no target is in reach, the Warrior can roam inside the patrol boundary. The melee range and shorter attack interval let the Warrior move between nearby targets quickly.

- Behavior spec and implementation evidence. [F05 Warrior idle controller](../features/F05-warrior-idle.md)
- Visual source. [Warrior art set](../../assets/characters/warrior/ASSET.md)

## Mage

![Stickerman Mage holding the center as Grunts approach in wave 4](media/e272450/mage.png)

The Mage is a narrower stick figure with a pointed hood and a blue staff orb. The Mage holds the arena center and casts at targets from farther away. The Mage moves when recovering the center position. Each attack hits harder and is spaced farther apart than the Warrior's attacks.

- Behavior spec and implementation evidence. [F06 Mage idle controller](../features/F06-mage-idle.md)
- Visual source. [Mage art set](../../assets/characters/mage/ASSET.md)

Balance values can change during playtesting. [Current balance fixture](../decisions/DELEGATED-2026-12-13.md#player-classes-level-1-base-growth-per-level-above-1)
