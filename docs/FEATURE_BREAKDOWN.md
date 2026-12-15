# Feature breakdown V2 — review required

Status: original F00–F16 breakdown retained for dependencies and acceptance context. F00–F15 implementation is integrated at `3399c3c8bf93ce489fe6d6a9b82e488f4b9c0158`; F16 balance/device qualification remains open. [Feature index](features/INDEX.md) and [acceptance ledger](MVP_ACCEPTANCE.md) supersede old status headers. [Roadmap](ROADMAP.md) governs next approved slices; do not dispatch already implemented tasks.

| ID | Feature | Direct dependencies |
|---|---|---|
| F00 | Project bootstrap, test runner and CI | none |
| F01 | Content IDs and domain contracts | F00 |
| F02 | HP, stats, damage and death | F01 |
| F03 | Targeting, movement and attack timing | F02 |
| F04 | Arena and enemy spawn | F02, F03 |
| F05 | Warrior idle controller | F03, F04 |
| F06 | Mage idle controller | F03, F04 |
| F07 | Wave and boss state machine | F04, F02 |
| F08 | World selection and unlock | F07 |
| F09 | Endless farm | F07, F08 |
| F10 | Loot and inventory | F01, F02 |
| F11 | Equipment and stat modifiers | F02, F10 |
| F12 | EXP and leveling | F02, F01 |
| F13 | Save and load | F07, F08, F09, F10, F11, F12 |
| F14 | HUD, selection and feedback | F05, F06, F07, F08, F09, F10, F11, F12, F13 |
| F15 | Vertical slice integration | F00, F01, F02, F03, F04, F05, F06, F07, F08, F09, F10, F11, F12, F13, F14 |
| F16 | Balance and performance | F15 |

## Dependency corrections

F04 uses F02 actor lifecycle and F03 shared movement/attack commands for enemy behavior; F07 uses spawn/live counts and death. F13 explicitly consumes conquest, world, farm, loot, equipment and leveling state. F14 needs the world, farm, reward, equipment, leveling and save interfaces as well as combat controllers. F15 enumerates all F00–F14, not a vague range. F16 is the final evidence gate; each upstream feature owns relevant regression and early performance observations. Graph has been checked in ID order: each direct dependency precedes its dependent, so no cycle in this draft.

Parallel candidates after prerequisite acceptance and contract freeze: F05/F06/F07 after F04; F10/F12; F11 after F10; F08 then F09. F10/F12 share reward entitlement identity via F01 but not write ownership. F14 begins final integration after dependencies; earlier phase debug scenes provide visible feedback without pulling forward F14. Orchestrator can split tasks only with nonoverlapping file ownership and explicit contract boundaries.

The table lists implementation dependencies. Verification prerequisites also matter: F06's cross-class comparison waits for the verified F05 fixture, so parallel code delivery does not imply simultaneous VERIFIED status. F10/F12 must use the same approved entitlement/commit contract; F11/F12 must use the same F02 stat authority. F03 owns delivery of the minimal application simulation host; F04 delivers the first serialized shared composition increment and F15 extends it. Shared-path ownership is a lease for one work package, not concurrent permission for all listed consumers.

The original broad T02 scope is now decomposed by each feature-local task list. Before dispatch, bind only the upcoming slices to explicit files, approved contract versions, prerequisite SHAs, acceptance oracles and one integration owner. Do not dispatch a whole broad subtree to several agents or create every proposed directory in advance. See [handoff](REVIEW_HANDOFF.md) and [independent review](INDEPENDENT_REVIEW.md).

See [ROADMAP](ROADMAP.md) for milestone order. See [DECISIONS](DECISIONS.md) for gates. No new class, map, evolution, wings, upgrade, rebirth, offline or action-mode implementation is included.
