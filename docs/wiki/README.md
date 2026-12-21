# Void Rebirth Wiki

**Play on [develop/v1.0.1](https://github.com/rua-den/void-rebirth/tree/develop/v1.0.1).** See the [integration status](../maintenance/FINAL_STATUS.md) for validation and open gates.

Void Rebirth is a 2D idle-combat RPG. The **W2 playtest starts with one Base character, not a choice between Warrior and Mage**. Equip a weapon to decide how that character fights. Clear Area 01, save the best drops, and decide whether to keep farming or commit to a profession preview.

This guide covers the W2 gameplay inherited from [`9fb66ec`](https://github.com/rua-den/void-rebirth/commit/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1) on 18 Dec 2026. The [main snapshot](https://github.com/rua-den/void-rebirth/tree/c3dc43ffde18727b6369dd94c065bf68a0f69021) and [development log](development-log.md) also describe earlier builds with different class stats and loot tables.

## First run

> **Checking 1080p in Godot?** This revision starts with a 1920×1080 logical canvas and a 1920×1080 game window. The 720p compatibility capture overrode only the physical window in a disposable copy. In the editor's **Game** menu, select **Fixed Size** if you keep embedding. A floating window is still embedded; turn off **Embed Game on Next Play** and press **F5** again to test in a separate game window. [Project settings](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/project.godot#L21-L27) · [Godot 4.7 sizing guide](https://docs.godotengine.org/en/4.7/tutorials/editor/game_embedding.html#embedded-window-sizing) · [720p capture setup](https://github.com/rua-den/void-rebirth/blob/0a86da8a79d15da7ffaf58e84368a75cb7c0ee75/docs/visual/reviews/w2-dagger-runtime/50225991491.md).

1. Open this branch's Godot project and press **F5** (Play Main Scene), or start a standalone build made from this revision normally. No manual flag is needed. The editor's `--w2-reward-playtest` is a compatibility alias; the old `--w2-playtest` is rejected, not a switch to W1. [Entry route and argument checks](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/tests/integration/V101_W2_BASE/test_w2_product_entry_route.gd).
2. On a new profile, open the Pack with the chest icon (labelled **n / 30**, tooltip "Open Pack"). The Pack contains five Level 1 Bronze weapons. The Pack is a popup with a 6×5 grid: select a weapon, then press **EQUIP**; an empty weapon slot cannot start Conquest. Try Wand first if you want to see a projectile track its target, or Sword for a close-range comparison.
3. Select Area 01 and press **START**. Normal attacks run automatically, and the equipped weapon's skill fires automatically as soon as its cooldown ends and an enemy is in reach (the Slingshot waits up to 0.5 s for an enemy that survives one normal hit, then fires anyway, and the Wand goes for the boss first). The round skill button shows its cooldown; pressing it (or **Q**) is an optional manual trigger; it never casts twice. The HUD shows only the equipped weapon's normal, active and passive.
4. Open the Pack during combat and choose **SWAP** on another weapon. If an action is underway, let it finish. Watch the equipped entry and next attack rather than judging the swap by a projectile already in flight.
5. The **Return to menu** icon button (tooltip "Return to menu") checkpoints progress. Select a new item in the Pack to compare it with your equipped weapon, then equip it, store it or salvage it. If defeated, **RETRY** starts a new attempt; this is not a mid-fight rewind.

[Menu](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/presentation/screens/menu/menu_screen.gd) · [HUD and retry](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/presentation/hud/combat_hud.gd) · [Weapon active](https://github.com/rua-den/void-rebirth/blob/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1/game/presentation/mvp/mvp_main.gd)

| I want to know… | Read |
|---|---|
| What each weapon does, which stats it uses and why swapping does not reset cooldowns | [Base character and weapons](characters.md) |
| Which enemies appear, how the Warden fight ends and what Farm repeats | [Enemies and waves](enemies.md) |
| How likely a Silver or Gold weapon is, why a full Pack lost a drop, how to move or salvage items | [Loot, wallet and equipment](loot-and-equipment.md) |
| How character XP differs from Mastery, whether to advance at Lv30 and what reopening restores | [Progression and saves](progression-and-saves.md) |
| How much of W2 is done, what "DoD W2" means, and screenshots of the current build | [W2 progress](w2-progress.md) |
| What changed between builds, or where an old screenshot came from | [Development log](development-log.md) |

**Playable now:** Area 01 Conquest and Farm, Base with five weapon families, earned drops, wallet and Mastery; Shadow Dagger R01 and Emberguard R01 Gloves have their own icons, equipped art and attack animations. The [Wooden Slingshot R01](characters.md) is equipped on the live Base rig. The Pack uses the registered R01 icon for the trial Slingshot. The equipped Base menu preview still omits the R01 prop. **Menu preview only:** the first promotion really commits the profession, but that character cannot fight or open the Pack afterward. Cancel if you want to keep playing it. **Not playable here:** Area 02, Rank I combat and the higher-rank roadmap.

**Verification:** [1,220/1,220 headless tests](https://github.com/rua-den/void-rebirth/actions/runs/50251791999/artifacts/17205838278) passed on the historical `9fb66ec` F5 commit. Check the current development commit separately. The [controlled Linux save check](progression-and-saves.md#what-gets-saved) is scoped evidence from an earlier build, not Windows or release qualification.

![Historical Godot viewport capture of the original Warrior among Grunts, Swarmers, and a Brute](media/e272450/arena-enemies.png)

*Original sprite-era capture, not W2 art. The wiki keeps historical captures under their build IDs.*

## Updating the wiki

Pin new facts to the playable commit, distinguish authored rules from measured results, and record the change in the [development log](development-log.md). Add in-game PNGs under `media/<build-id>/` and leave historical captures linked. [Roadmap](../ROADMAP.md) · [architecture](../ARCHITECTURE.md) · [MVP acceptance](../MVP_ACCEPTANCE.md).
