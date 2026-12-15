# Development log

## 2026-12-15 · V1 Foundation integration

Build `3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158` ([PR #1](https://github.com/rua-den/void-rebirth/pull/1)). Owner-approved foundation freeze and [post-merge CI](https://github.com/rua-den/void-rebirth/actions/runs/49465088821) PASS, 733 root JUnit test executions. Integrated Warrior/Mage, conquest/farm, inventory/progression/save, locked live rig and resolved presentation bridge, controller query/factory seam and runtime asset promotion. Stock default; atlas modes opt-in. [Acceptance ledger](../MVP_ACCEPTANCE.md). Public release and native performance qualification remain open. No new screenshots claimed for this exact revision.

[Wiki home](README.md) · [Characters](characters.md) · [Enemies](enemies.md)

## 2026-12-13 · Stickerman arena readability

Build `e27245075dac7104472e291caf69a86fe6a8b663`.

- Adjusted how the existing Stickerman sprites and health bars are drawn. The Warrior keeps the gold sword, the Mage keeps the blue staff, and the Hollow Warden gains a warm enrage tint.
- Captured four frames from the running Godot Compatibility viewport on the Windows RTX A1000. The shots opened the selected waves directly for composition and character comparison. [Warrior, wave 2](media/e272450/warrior.png) · [Mage, wave 4](media/e272450/mage.png) · [Regular enemies, wave 8](media/e272450/arena-enemies.png) · [Hollow Warden, wave 30](media/e272450/hollow-warden.png)

## 2026-12-13 · First conquest prototype

Build `46b33bf530b523e0205c6004f70e917524501baa` on `feature/phase01-first-combat`.

- Added the 30-wave conquest director, wave-30 Warden, downed-player retry, and a farm transition in the debug scene. The canonical automated run used a debug-strength character. Wave healing, enraged movement and attack cadence, shuffle RNG ownership, and failure cleanup remained open in this build. [F07 evidence](../verification/DEMO1-F12.md#f07--30-wave-conquest-director-with-boss-demo1-now-plays-waves)
- Verified distinct Warrior and Mage behavior in the debug arena. Loot, inventory, equipment, and leveling passed their domain tests and awaited runtime integration. [DEMO1 and progression evidence](../verification/DEMO1-F12.md)
- Captured the actual debug scene in Godot 4.7.2 with the Compatibility renderer on Windows. The capture frames opened the specified waves directly to record the artwork and in-game scale. [Warrior, wave 2](media/46b33bf/warrior.png) · [Mage, wave 4](media/46b33bf/mage.png) · [Regular enemies, wave 8](media/46b33bf/arena-enemies.png) · [Hollow Warden, wave 30](media/46b33bf/hollow-warden.png)

## 2026-12-13 · Windows bootstrap

Build `ca21da1957c78d3ff1438e7d718d09557a0d7272` on `main`.

- Verified the Godot project bootstrap, clean import, test runner, and rendered Compatibility smoke on the target Windows laptop. [F00 evidence](../verification/F00-bootstrap.md)
