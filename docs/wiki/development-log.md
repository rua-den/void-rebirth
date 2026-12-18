# Development log

## 2026-12-18 · W2 Pack stats and Wooden Slingshot R01

Presentation changes after [`a8828aae`](https://github.com/rua-den/void-rebirth/commit/a8828aae22b438f5be265db4411eba10cd1a3de2). [Current status](../maintenance/FINAL_STATUS.md) distinguishes code, target-device qualification and progression timing.

- W2 shows five labelled Pack stat icons; combat HUD attacks and defenses update beside the existing health display. Existing Tab/Enter navigation is retained.
- Wooden Slingshot R01 is registered for the live Base rig. The Pack still uses its SLG fallback and the equipped Base menu preview does not display the R01 prop. No projectile, targeting, progression or save rules changed.

## 2026-12-18 · Emberguard art and Slingshot start-facing

Playable source [`9fb66ec`](https://github.com/rua-den/void-rebirth/commit/9fb66ec6a76feb198a01f8ba5d3134c1fa23ccc1) on the owner F5 branch. No new gear, Rank I combat, reward rules or release are implied.

- [Weapons](characters.md): Emberguard R01 Gloves are visible in the Pack, the equipped portrait and both hands. The forward punch has its own contact cue. [Earlier 1080p right-facing witness](https://github.com/rua-den/void-rebirth/blob/b32f9fe9d1b1949d8a63e08fa4ef6b038b6a35c4/docs/visual/reviews/w2-gloves-r01-closure/50233126238.md). Slingshot uses its own [accepted START-facing](https://github.com/rua-den/void-rebirth/blob/9ba850479a95923673a443be468d2191396dfda0/tests/support/g10_sling_left_r01/README.md#exact-owner-f5-evidence-start-side-facing-only); R01 is not registered, and rendered alignment after a target crossing is unverified.
- [Exact canonical headless result](https://github.com/rua-den/void-rebirth/actions/runs/50251791999/artifacts/17205838278): 54 suites, **1,220/1,220 cases**, 69,411 assertions. This is not native Windows or all-five rendered qualification.
- [Controlled Linux recovery and fresh Start](https://github.com/rua-den/void-rebirth/blob/b8faf3a8c413a9691c736843d94ed40445f78670/docs/visual/reviews/w2-g6-durable-salvage/CONTROLLED_WAVE1_9BBB_EVIDENCE.md): earlier source `9bbb8a4`, warm 1× and 4×; fresh 1× on recovered copies. [Wave 10 attempts](https://github.com/rua-den/void-rebirth/blob/6400060847f23e35a117a94d826a378a16931465/docs/v1.0.1/W2_ORGANIC_XP_PACING.md#bounded-wave-10-hosting-attempts-hold-stopped) did not measure a duration.

## 2026-12-18 · W2 Base reward playtest

Playable source [`5d1a7a1`](https://github.com/rua-den/void-rebirth/commit/5d1a7a1606120fd97bd9b9825344db6b30339916) on `feature/v101-w2-bugfix-playtest`; not a main release. This entry describes the game at that commit, not new gameplay introduced by the wiki.

- [Start the playtest](README.md): ordinary launch and editor F5 use the same W2 reward route, separate from earlier saves. [Entry-route checks](https://github.com/rua-den/void-rebirth/blob/5d1a7a1606120fd97bd9b9825344db6b30339916/tests/integration/V101_W2_BASE/test_w2_product_entry_route.gd).
- [Base and five weapons](characters.md): mechanics unchanged from `7fa15ad`; this revision adds the Shadow Dagger R01 Pack icon, portrait, held art and combat feedback. See the [1080p right-facing three-hit combo](https://github.com/rua-den/void-rebirth/blob/302ab9d5502b60d30e644bd8d8da0502faeae000/docs/visual/reviews/w2-dagger-runtime/50223160268.md) and [720p left-facing two-hit, target-loss and Sword swap](https://github.com/rua-den/void-rebirth/blob/0a86da8a79d15da7ffaf58e84368a75cb7c0ee75/docs/visual/reviews/w2-dagger-runtime/50225991491.md).
- [Canonical headless verification](https://github.com/rua-den/void-rebirth/blob/8ab2e31e24bbc6b74f447e5c0589b10ee9608078/docs/verification/w2-dagger-5d1a7a-canonical/RESULT.md): 1,213/1,213 cases passed on this gameplay revision. This is separate from the rendered Dagger checks and does not establish release readiness.
- [Enemies and Farm](enemies.md): current Warden stats, boss-victory rule and wave-20 Farm composition. [Loot and equipment](loot-and-equipment.md): independent currency drops, normalized quality weights, Pack/Stash, comparison and salvage.
- [Progression and saves](progression-and-saves.md): character XP, earned-family Mastery, Lv30/Foundation profession choice, its read-only outcome and checkpoint behavior. No elapsed progression time, native performance result or release approval is claimed here.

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
