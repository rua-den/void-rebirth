# Historical W2 isolated integration candidate

These notes describe an intermediate build. For normal launch, earned rewards and Rank I on `develop/v1.0.1`, use the [current guide](../../../wiki/README.md).

**Status: pending unified verification; not W2 acceptance or a release.**

The first parent of this branch's initial merge is the exact owner-approved five-weapon playtest. The bundle also contains the reviewed equipment reward selector, memory-first reward bridge and simultaneous-KO proof, and the standalone mastery rules and Lv5/Lv8 mechanics. The Lv8 parent already includes the KO and base mastery histories. This checkpoint adds the reviewed read-only skill panel and a normal game-path reward test. Source provenance is recorded in the merge parents; the additional reward test is byte-identical to the Dev1-scoped passing fixture (test blob `5a8852cefb5854540697f8f67965d47e0fa22e5e`).

## Integration differences

- The only two reviewed production patches touching the same file are the owner starter entry and the skill-panel UI in `mvp_main.gd`. The three-way merge preserved both ordered source deltas, and the five approved starter rows are unchanged.
- Existing memory and panel tests used the pre-owner fixture property. Only those tests were adapted to override the pinned owner's existing test-subclass starter binder. The game has no fallback to the fixture tables.
- Each added test script appears once in the canonical registry. The new ordinary-reward tests use real arena deaths and owner-equivalent input controls with explicit disposable tuning.
- The Lv8 secondary hit was being projected as another terminal of the triggering flight. The presentation now preserves an instant, tagged hit at its own victim without an extra flight, cast, or primary sound cue. The combat events, HP, death order and reward/XP authorities are unchanged.

## Scope of the playtest

- `--w2-playtest` is still explicit and keeps its isolated save namespace. Five Bronze starters and active controls remain available; the skill reference is collapsed unless opened. No-flag launch remains W1.
- Existing test fixtures exercise staged loot, XP, currency, Full Pack, failed checkpoint/Return, reopen and simultaneous KO. This is not a live W2 reward configuration.
- The owner process still has **no** earned W2 loot, XP or mastery binding. Lv5/Lv8 remain opt-in mechanics proved in fixtures. The unreviewed mastery reward producer, review-only art and unrelated rank implementation are not included.
- Native Windows and rendered evidence are not included. Main, the W2 phase branch, and the pinned owner branch are unchanged.

Do not call this integration green without the exact canonical result plus the one same-SHA independent QA and reviewer gate. The final W2 release verdict remains separate.
