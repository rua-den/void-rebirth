# V12 - Smith: future design (NOT IMPLEMENTED)

Status: **DESIGN ONLY - no scene, asset, navigation entry or task is generated from this document.** Source: [V12](../features/V12-smith-design.md). The owner concept (reference R1) shows a "Smith" entry; no enhancement or crafting economy is approved for the MVP, so everything below is a question for the owner, not a spec.

## 1. Where it would sit

A future top-level menu card next to Pack. In the MVP it must not appear at all. If the owner wants a teaser, it is a non-interactive "Coming soon" card that shows no prices and no odds.

## 2. Wireframe (DESIGN, not runtime evidence)

```
+--------------------------------------------------------------+
| SMITH                                              [ Back ]  |
+--------------------+-----------------------------------------+
| Your gear          |  Selected item        Preview           |
|  [weapon] [armor]  |  Rusted Blade         (art + stats)     |
|  [trinket]         |  Current:  ATK  ?     After:  ATK  ?    |
|  Pack grid         |  Cost:  ?             Odds:   ?         |
|                    |  [ Cancel ]            [ Confirm ]       |
+--------------------+-----------------------------------------+
  Every "?" is an open decision below. No value is assumed.
```

## 3. Flow (as questions)

1. Pick an item from equipped slots or the pack (read model `equipment`, `inventory`; identity is `item_instance_id`).
2. Preview what would change. Is the preview computed by the same authoritative stat calculation the game already uses, or is it omitted?
3. Confirm with a two-step confirmation like discard today.
4. Result state: committed, rejected, or interrupted by a crash. Which one is shown and where is it saved?
5. Errors: not enough resource, pack full, item no longer present, stale confirmation.

## 4. Decisions the owner must make (none assumed)

| # | Decision | Why it matters |
|---|---|---|
| S1 | What is spent (a new resource, existing loot, nothing)? | The MVP has no currency; adding one touches F10/F13 and balance. |
| S2 | Is enhancement deterministic, random, or tiered? Success and failure outcomes? | Random outcomes need seed and replay rules (D-series RNG policy). |
| S3 | Does an enhanced item keep its identity (`item_instance_id`) or become a new item? | Persistence, equipment slots and discard confirmation depend on it. |
| S4 | Who is the stat authority after enhancement? | F02/F11 own stats; the UI must not compute its own. |
| S5 | Save and crash recovery: what if the process dies between spend and result? | F13 checkpoints and atomic writes. |
| S6 | Abuse boundaries: save-copy duplication, rapid repeat clicks, stale confirmations. | Same token pattern as discard. |
| S7 | Is it character-scoped like the rest of the profile? | Warrior and Mage keep separate saves. |

## 5. Explicit non-goals for the MVP

No shop, no premium currency, no gacha, no prices, no odds, no timers, no runtime navigation to this screen.
