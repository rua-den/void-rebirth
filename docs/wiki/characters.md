# Base character and weapons

[Wiki home](README.md) · [Enemies](enemies.md) · [Loot](loot-and-equipment.md) · [Mastery and Rank I](progression-and-saves.md)

In W2 [`9fb66ec`](https://github.com/rua-den/void-rebirth/commit/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1), a new Base character has **five weapons in the Pack**, not five characters. Every starter has exactly +20 to its attack channel and no secondary stat. Only Wand uses Magic ATK; the other four use Physical ATK. Changing weapons changes reach, normal attack, active and equipped passive. A weapon sitting in the Pack gives none of these bonuses.

The authored Base profile before equipment or passives has **220 Max HP, 100 Physical ATK, 80 Magic ATK, 2 Physical DEF and 1 Magic DEF**. For example, a fresh +20 Sword and its flat +5 passive contribute to Physical ATK, not Magic ATK. Use these values to interpret the W2 table rather than the historical Warrior/Mage stats below.

## Choosing a weapon

Base timings below use 60 simulation ticks per second at 1× with neutral speed modifiers. “Interval” is the authored normal-attack cooldown, **not** a guarantee of a hit every interval: approach, target availability, windup and projectile travel still matter. Percentages use the indicated attack stat **before** the target's defense.

| Weapon → profession | Reach (world units) | Normal / base interval | Weapon skill / base cooldown | Passive while held |
|---|---:|---|---|---|
| Sword → Warrior | 30 | 100% physical, single-target slash / 30 ticks | 180% Physical ATK / 3 s | +5 flat Physical ATK |
| Slingshot → Archer | 280 | 85% physical, straight projectile / 36 ticks | 3 shots × 110% Physical ATK each / 3 s | +5% attack speed |
| Wand → Wizard | 300 | 100% magic, locked projectile / 30 ticks | 185% Magic ATK / 2.5 s | +5 flat Magic ATK |
| Gloves → Brawler | 30 | 110% physical, forward punch / 33 ticks | 120% Physical ATK + 20% effective STR / 4 s | +5% VIT and +3% STR |
| Dagger → Assassin | 35 | 80% physical, overhead cut / 24 ticks | 160% Physical ATK + 10% effective AGI **in total**, split across 3 strikes / 4 s | +5% AGI |

[Sword and Wand definitions](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/content/definitions/v101_w1_battle_content.gd) · [Slingshot, Gloves and Dagger definitions](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/content/definitions/v101_w2_base_weapon_content.gd) · [Trial binding](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/application/composition/v101_w2_playtest_policy.gd) · [Attack matrix](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/tests/integration/V101_W2_BASE/test_v101_locked_weapon_content.gd)

### Reading an attack

- **Wand tracks; Slingshot does not.** A Wand bolt tracks the locked target. Each Slingshot shot travels straight and stops on the first eligible contact. The active releases at offsets 12, 20 and 28 ticks along the original heading, even if the initial target is gone. Three hits can total 330% before defense; firing three shots does not guarantee three hits.
- **Dagger locks the opponent, not a patch of ground.** Its active schedules strikes at offsets 8, 13 and 18. Attack and AGI terms are combined before rounding the total and dividing it among the strikes. Each landed share meets the defender's current defense; if the original target is gone, unused shares do not jump to another enemy.
- **The extra stat is not a second attack.** Gloves use STR, not DEX. For a simpler check, Sword's 180% active with 19 Physical ATK against 10 Physical DEF yields 24 damage before any HP cap: floor(19 × 1.80) − 10. It is not two separately rounded attacks. [Damage and sequence examples](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/tests/integration/V101_W2_BASE/test_pre_defense_action_math.gd).
- **Swap mid-attack without resetting the fight.** Select the other weapon in the live Pack. **QUEUED** means the old action still owns its hit; the next loadout takes effect at a safe action boundary. Normal and active have separate cooldowns, shared across families within each category. Swapping cannot skip the active's remaining cooldown or turn a released Wand bolt into a Sword hit. [Live swap UI](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/presentation/screens/inventory/inventory_screen.gd) · [Frozen attack origin](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/tests/integration/V101_W2_BASE/test_w2_lethal_origin_step.gd).
- **Speed controls pace the simulation.** The HUD offers 1×, 2×, 3× and 4×. A 180-tick active still takes 180 simulation ticks. The higher setting is not a damage multiplier or a guarantee of four times the frame rate. Base regenerates 2 HP per 60 active wave ticks. [Combat HUD](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/presentation/hud/combat_hud.gd) · [Playtest speed options](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/application/simulation/fixed_step_accumulator.gd).

### Weapon art and combat feedback

**Shadow Dagger R01** has its own icon in the Pack, its held art in the equipped portrait, and a Dagger-specific normal and three-strike animation in the arena. The portrait holds the weapon still. In combat, each landed contact triggers its Dagger beat without a borrowed Sword arc. If the initial target dies or is lost, the remaining beats do not show fake contacts or hit another enemy.

**Emberguard R01 Gloves** show their own icon in the Pack and both cuffs in the equipped portrait and arena. Normal and active each use one forward punch. A landed hit uses its own contact pose and victim feedback, not a Sword arc; a miss recovers without displaying a fake hit. The [1080p Godot witness](https://github.com/rua-den/void-rebirth/blob/b32f9fe9d1b1949d8a63e08fa4ef6b038b6a35c4/docs/visual/reviews/w2-gloves-r01-closure/50233126238.md) shows the Pack, paired portrait and right-facing normal/active on `9bbb8a4`; it is not left-facing live footage or a native-device test. [Punch timing](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/presentation/characters/live/gloves_motion_track.gd) · [Pack icons](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/presentation/ui/inventory/gear_icon.gd).

**Slingshot** now faces the target of its accepted normal or active **at action start**. That is presentation only. Projectile flight still follows the actual release rules above. The shooting pose uses the direction on the first actual release. Later shots keep that side even if the original target crosses again; the action-start facing and projectile rules do not change. On the current development branch, the live Base rig displays the fork, elastic and pouch from [Wooden Slingshot R01](../../game/presentation/characters/gear/v101_w2_weapon_visuals.gd), not a Bow or Sword. The Pack uses the registered R01 icon for the trial Slingshot. The equipped Base menu preview still omits the R01 prop. [START-side evidence and limits](https://github.com/rua-den/void-rebirth/blob/9ba850479a95923673a443be468d2191396dfda0/tests/support/g10_sling_left_r01/README.md#exact-owner-f5-evidence-start-side-facing-only).

Sword (Sunedge R02) and Wand (Emberwood R02) keep their registered art. Five combat families do not mean five finished visual sets. [Visual identity map](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/presentation/characters/gear/v101_w2_weapon_visuals.gd) · [Live rig visibility](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/presentation/characters/live/live_equipment_rig.gd).

**See it in Godot:** [1080p complete combo](https://github.com/rua-den/void-rebirth/blob/302ab9d5502b60d30e644bd8d8da0502faeae000/docs/visual/reviews/w2-dagger-runtime/50223160268.md) shows the Pack, held portrait, normal attack and all three right-facing active hits. [720p loss and swap](https://github.com/rua-den/void-rebirth/blob/0a86da8a79d15da7ffaf58e84368a75cb7c0ee75/docs/visual/reviews/w2-dagger-runtime/50225991491.md) shows a left-facing active landing twice, no third contact once the original target is gone, and a live Pack swap back to Sword. These are earlier software-rendered captures on `5d1a7a1`, not a full left-facing three-hit or range-exit test, all-five visual coverage, or a native performance result. [Animation timing](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/presentation/characters/live/dagger_motion_track.gd) · [Pack icon](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/presentation/ui/inventory/gear_icon.gd).

## Historical V1 character reference

The following Warrior/Mage classes, photos and stats describe **V1**, not W2 Base or playable Rank I. The later V1 models use the shared graphite rig; the older photos show why the two silhouettes were designed differently. [Body lock](../visual/CHARACTER_BASE_LOCK.md).

Warrior and Mage fight automatically. Each class belongs to a separate character with its own progress and items. The numbers below describe the legacy design fixture at level 1 before equipment.

The visual direction uses thick Stickerman limbs, bent-knee combat poses, and a few angular gear shapes. The silhouette and weapon identify the class at arena scale. Gold marks melee gear, and blue marks casting gear.

The MVP candidate gives both classes one articulated Godot rig with shared arm and leg joints and attachment points for class gear. The preview shows Idle, Run, Attack, Dash, and Cast side by side. Dash is available in the preview for animation review. [Rig design and scale target](../GAME_DESIGN.md#stickerman-rig-and-framing)

```powershell
.tools\godot\Godot_v4.8-stable_win64_console.exe --path . res://game/presentation/arena/stickman_rig_preview.tscn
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

Balance values can change during playtesting. [Legacy balance fixture](../decisions/DELEGATED-2026-12-13.md#player-classes-level-1-base-growth-per-level-above-1)
