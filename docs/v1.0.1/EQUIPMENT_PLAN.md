# V1.0.1 — Eight-slot equipment and stat integration

Status: proposed implementation/content plan under accepted V101-D06–D14, D17, D35–D37. The eight slots and Bronze/Silver affix counts are locked; stat assignments, mount choices, template counts, tier/rank bands and all numeric values below are proposals for review, not balance decisions.

The [W0 technical contract](DATA_CONTRACT_LOCK.md) now owns stable slot IDs, item identity, units and pilot transaction policy; [asset lock](ASSET_ANIMATION_LOCK.md) owns format and fit. Earlier illustrative DTOs below are subordinate to C01–C04/C11. Remaining affix and tier balance is not locked.

## Slot catalog (initial design)
| Slot ID (proposed) | Primary stat direction (candidate) | Secondary affix candidates | Presentation binding |
|---|---|---|---|
| weapon | Physical or Magic ATK by family | STR/AGI/INT, relevant speed, crit | Family-specific grip(s), action cues, projectile profile |
| helmet | Physical/Magic DEF | VIT, INT, HP | Head overlay; retain visible locked face/eyes |
| chest | DEF, HP | VIT, resist/DEF | Torso overlay; preserve core silhouette/chest cue |
| pants | DEF | VIT, AGI | Hip / upper and lower leg pieces; animate with limbs |
| gloves | DEF | STR, AGI, Attack/Cast Speed | Paired hand armor overlay; distinct from weapon Gloves |
| boots | DEF, possible movement modifier | AGI, VIT | Paired feet overlay; locked contacts |
| necklace | HP / Magic DEF | INT, recovery, CDR | Neck/chest attachment; icon if unreadable at scale |
| ring | Attribute or attack modifier | Crit, resource, CDR | One logical slot; icon/optional small render cue |

Candidate modifiers beyond approved stat dimensions (crit, recovery, movement, resist) require definitions and caps before use. Do not add eight copies of StatCalculator. One instance for paired weapons/gloves/boots recommended; weapon and hand armor coexist, visual layering policy ensures no overlap or doubled gameplay modifier. Jewelry remains fully functional even if physically too small to render.

## Contract to freeze BEFORE scaling combat content
```text
ItemTemplate (immutable authored)
  template_id, slot_id, weapon_family_id? / class_eligibility
  tier, min_character_level, min_class_rank
  allowed_quality, main_stat_ranges, allowed_affix_pool
  visual_key, icon_key
ItemInstance (rolled once; durable value)
  instance_id, template_id, quality_id, roll_schema_version
  main_stats[{stat_id, kind, value}]
  affixes[{affix_id, stat_id, kind, value}]
EquipmentState = slot_id -> instance_id
Profile item ownership = exactly one of
  character inventory / equipped slot / shared stash
StatCalculator inputs = class baseline + attributes + family scaling
  + eligible committed rolled item contributions + passive/effect contributions
  -> final typed stat snapshot
```
Fields and IDs are proposed interfaces, not final serialization. Choose typed data and validated stable IDs consistent with the existing domain. Never alias mutable Resource templates into instance state. Store rolled values, not just seed; save/reload, transfer or ruleset tuning cannot silently reroll historical items. Roll ranges depend on tier/quality; Bronze exactly 1 secondary, Silver exactly 2. Duplicate affix policy, quality ranges and generation weights pending. Define deterministic random stream and idempotent reward creation independent from combat RNG.

## Equip / unequip / transfer transaction
1. Validate authoritative ownership, source/destination capacity and slot, level/rank/class eligibility; no unsupported item.
2. Stage inventory/equipment/stash changes and candidate stat/weapon/loadout changes.
3. Validate reconciliation, commit atomically at application/simulation boundary; reject unchanged on any failure. Swap may succeed at full inventory if the incoming item vacates the slot. Unequip at full inventory fails with explicit reason.
4. Apply final stats exactly once, preserve existing no-revival invariant; HP policy explicitly tested. Publish read-model update and gear cue only after commit.
5. Durable checkpoint with atomic profile-wide ownership and recovery. No two saves or per-character writers can create duplicated items. A transfer retains identity/rolls; no class check for merely storing, equip checks eligibility.
6. Recommended first slice permits gear/skill loadout changes only outside active battle (or an explicitly safe committed boundary); live combat swaps, action snapshots/cancel and resource reconciliation need separate policy before enabling. Don't enable gear changes merely because UI can render them.

## Content staging
- E0 stat/slot contract: freeze IDs, units, channel, stacking, cap, rounding, timing/stat snapshot policy. One pure stat calculator with fixtures for every approved dimension.
- E1 starter vertical slice: all eight slots function with at least one validated template each, rolled Bronze/Silver, eligibility, actual stats and one representative weapon, placeholder icon and visible mounts. Test equip, full swap, invalid slot, save and transfer. Add physical and magical representative families early to validate both channels.
- E2 Base trial coverage: five Tier 1 families plus seven non-weapon slot archetypes. Proposed lean pilot catalog = 12 template archetypes, with Bronze/Silver as quality rolls/visual variants rather than 24 separately hardcoded items. No requirement that all armor be class-exclusive; approve shared vs class-specific pools first.
- E3 Rank I content: cover all 15 weapon families (including trial families), relevant gear levels and class requirements; actual Tier 2/rank mapping and gear quantities remain TBD. Do not multiply 15 x all tiers x qualities x classes before tuning/fit is approved. Loot table keyed by target/area, with smart weights; enable targeted drops and off-class stash.
- E4 integration: skill books/materials are separate item categories, not wearable slots; one transaction boundary for inventory, books, rewards and profile save. Gear Score / advancement fragments have design hooks only; full Rank II progression deferred.

## Verification before content multiplication
- Eight slot invariants (each at most one, no wrong slot), Base trial restrictions, post-specialization family restrictions, level/rank gating, repeatable deterministic affix generation and Bronze/Silver counts.
- Equip/unequip/swap with full inventory; exact per-instance rolled stats, no double counting; gear changes correctly change real damage/defense/timing, not only HUD.
- Unique instance across inventories/equip/stash, cross-character transfer and relaunch preserves exact rolls; reject duplicates/corrupt save/unknown version with recoverable diagnostics. Old V1 profile is untouched and ignored.
- Profile checkpoint failure cannot leave half-transferred or duplicated items. No reroll on equip/load/transfer; loot entitlement once; stress repeated swaps and transfers.
- One actual Godot test capture with full eight-slot kit and real stat readout. Asset quality does not gate domain unit tests; final playable acceptance needs real visuals and normal launch.

See [execution gates](IMPLEMENTATION_PLAN.md) and [visual binding plan](VISUAL_PIPELINE.md).
