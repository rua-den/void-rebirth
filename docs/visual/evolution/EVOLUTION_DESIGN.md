# V13 - Class evolution: future design (NOT IMPLEMENTED)

Status: **DESIGN ONLY - no class, form, scene or progression logic is created.** Source: [V13](../features/V13-evolution-design.md). References R2/R3 (a third-party ad) only show the idea that a stickman's silhouette grows more elaborate while the limbs stay constant. Their characters, names, shapes and UI are not used. D12 says evolution is a post-MVP identity milestone and approves no form names, counts or power multipliers.

## 1. Principle

One shared articulated rig per class (the same black outlined limbs for every form). A form is a *gear and silhouette layer set* mounted on the rig's named anchors (head, body, back, front hand, back hand). Motion data is reused across forms, so a new form costs art only.

## 2. Silhouette progression - ideas, not commitments

The number of forms is **TBD by the owner**. These sketches use three tiers purely to show reading rules.

```
Warrior          Tier A (base)        Tier B                Tier C
head             plain helm           crested helm          horned crown helm
body             light plates         layered pauldrons     heavy cuirass + cape
weapon           short blade          longer blade          broad blade, glowing edge
read at 100px    "soldier"            "knight"              "champion"

Mage             Tier A (base)        Tier B                Tier C
head             hood                 hood + circlet        horned hood + halo
body             short robe           robe with sash        long robe, shoulder crystals
weapon           plain staff          staff with crystal    staff with floating crystal
read at 100px    "apprentice"         "adept"               "archmage"
```

Rules every form must keep:
- The base body (black limbs, head size, feet pivot) never changes, so the 90-105 px neutral height and animation timing stay valid.
- Class weapon language stays: melee blade for Warrior, centre-cast staff for Mage.
- A form is readable from silhouette alone at 100 px; accent colour (gold or blue) stays on the same parts.
- Progression must be visually distinct from *item tiers* (V02 already shows weapon/armor/trinket tiers); evolution changes head/back/body shape, items change surface detail.

## 3. Reuse and cost

| Reused | New per form |
|---|---|
| Rig, skeleton, all poses and the locomotion cycle | Head, body, back and weapon layers |
| Attack and cast timing, hit/hurt/death poses | Optional idle flourish |
| Gear mapping API (`GearDisplay`) | Form -> layer-set mapping |

## 4. Decisions the owner must make (none assumed)

| # | Decision | Why it matters |
|---|---|---|
| E1 | How many forms per class, and their names? | Art cost and UI copy. |
| E2 | What unlocks a form (level, boss, item, rebirth)? | Touches F12/F07 and balance. |
| E3 | Does a form change stats or behaviour, or appearance only? | D12: pure stat increase is cheaper but has weaker identity. |
| E4 | Is the form saved per character? Migration of existing saves? | F13 schema version. |
| E5 | Can forms be previewed before unlocking? | UI and spoilers. |
| E6 | Additional classes later: share the rig or not? | Rig contract and art pipeline. |

## 5. Explicit non-goals for the MVP

No new classes, no form unlock logic, no stat changes, no UI to switch forms, no third-party shapes or names.
