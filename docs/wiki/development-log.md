# Development log

[Wiki home](README.md) · [Characters](characters.md) · [Enemies](enemies.md)

## 2026-12-13 · First conquest prototype

Build `46b33bf530b523e0205c6004f70e917524501baa` on `feature/phase01-first-combat`.

- Added the 30-wave conquest director, wave-30 Warden, downed-player retry, and a farm transition in the debug scene. The canonical automated run used a debug-strength character. Wave healing, enraged movement and attack cadence, shuffle RNG ownership, and failure cleanup remained open in this build. [F07 evidence](../verification/DEMO1-F12.md#f07--30-wave-conquest-director-with-boss-demo1-now-plays-waves)
- Verified distinct Warrior and Mage behavior in the debug arena. Loot, inventory, equipment, and leveling passed their domain tests and awaited runtime integration. [DEMO1 and progression evidence](../verification/DEMO1-F12.md)
- Captured the actual debug scene in Godot 4.7.2 with the Compatibility renderer on Windows. The capture frames opened the specified waves directly to record the artwork and in-game scale. [Warrior, wave 2](media/46b33bf/warrior.png) · [Mage, wave 4](media/46b33bf/mage.png) · [Regular enemies, wave 8](media/46b33bf/arena-enemies.png) · [Hollow Warden, wave 30](media/46b33bf/hollow-warden.png)

## 2026-12-13 · Windows bootstrap

Build `ca21da1957c78d3ff1438e7d718d09557a0d7272` on `main`.

- Verified the Godot project bootstrap, clean import, test runner, and rendered Compatibility smoke on the target Windows laptop. [F00 evidence](../verification/F00-bootstrap.md)
