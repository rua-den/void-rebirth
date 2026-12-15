# V1.0.1 — Skill design, implementation and art handoff

Status: W0 production interface lock under V101-D01/D17–D29/D38. No final skill catalog, balance, art batch or runtime implementation approved here. [Data contract](DATA_CONTRACT_LOCK.md) and [asset contract](ASSET_ANIMATION_LOCK.md) are authoritative. This document defines what one skill must deliver, not the final skill names or counts.

## Existing references and role reuse
Checked all 17 visible branch heads at baseline `386081bdebfe5239a534280ccf06cd63299b601e` for skill/ability/VFX-named paths outside .claude/.agents; no dedicated combat skill catalog branch was identified. This does not prove that an older/deleted branch or a differently named document never contained skill research. Existing [Warrior F05](../features/F05-warrior-idle.md) and [Mage F06](../features/F06-mage-idle.md) describe melee patrol vs ranged center casting, not advanced skill trees. [Game design baseline](../GAME_DESIGN.md) records the starting identities. [Production character lab roadmap](../visual/PRODUCTION_ART_V2_ROADMAP.md) records motion/weapon auditions, not playable skill definitions. Reuse [canonical role workflow](../REVIEW_HANDOFF.md), [assignment template](../../.claude/skills/orchestrate/references/assignment-template.md), [Claude entrypoint](../../CLAUDE.md) and [agent entrypoint](../../AGENTS.md). Do not duplicate tool-specific workflow or import old branch gameplay blindly.

The [reuse architecture lock](REUSE_ARCHITECTURE_LOCK.md) governs all skill implementation: compose typed effect primitives and existing authorities, no per-skill execution script. Design input must identify reused effect kinds and typed parameters; a genuinely new mechanic requires separate primitive contract/tests before skill authoring. Status lifecycle and triggers are shared when needed, not one Timer/script per skill.

## S01 — Skill authoring packet (one row/definition per stable skill ID)
Required DESIGN INPUT before handing work to developer or artist:
| Field group | Required data |
|---|---|
| Identity & purpose | skill_id, display name, owner_kind weapon/class, owner_id family/profession, normal/active/passive role, combat intent (single-target/AoE/control/defense/support/etc.) |
| Unlock | rank, level, skill points/book requirements where applicable; family/tier/mastery evolution stages and prerequisite IDs |
| Activation | target mode, range in world units, shape/target cap, target selection, conditions and legal movement/cancel rules |
| Action/effect | action ID, delivery kind, damage channel, stat scaling/coefficient, ordered effect IDs, windup/release/impact/recovery ticks; projectile speed/expiry/collision or instant behavior |
| Costs | cooldown group/ticks, speed channel; resource ID/cost for class active; no resource cost for weapon active |
| State | buff/debuff duration, stacking/reapply/expiry and trigger eligibility; passive contributes once; on-hit effects explicitly linked to successful impacts |
| AI | usable condition, targeting preference, priority/fallback inputs; player custom rules remain declarative |
| Visual brief | motion key, silhouette/readable pose reference, color/shape, cast/release/travel/contact/buff/cancel cues, icon key, effect radius and anchor policy |
| Verification | exact fixture input, expected tick/target/HP/resource/cooldown/effect delta, invalid/cancel/death tests, mode/ruleset version |

Every field must be explicit or not_applicable. References to other games are optional mechanic inspiration, not permission to copy proprietary art/names. A reference picture/video alone cannot define range, damage or timing. Keep final tuning in ruleset tables.

## S02 — Runtime input/output
```text
SkillUseIntent
  scope, actor_ref, skill_id, intent_sequence,
  target_ref OR ground_position OR self (per skill target rule)
  -> validated against learned/equipped/unlocked skill, rank, action state,
     mode rules, cooldown, cost, range and target eligibility
  -> rejected: stable reason, no HP/cost/CD/reward mutation
  -> accepted: action instance/timing snapshot, resource debit if applicable,
     cooldown start, authoritative phase / release / impact / completion events
  -> resolution: applied damage/heal, effect instance/expiry, deaths, rewards
  -> detached presentation projection and UI read model
```
The controller, AI or future manual/network adapter submits the same intent. No UI, image or animation callback calls damage. Weapon normal attacks use action definitions, weapon active a dedicated slot, weapon passive attached to equipped family; all 15 families therefore need 15 normal-action profiles + 15 weapon active definitions + 15 weapon passive definitions (45 logical entries, not 45 unique images or clips). Mastery evolution is data variants keyed by stage, not duplicate skill trees. Rank I has 2 equipped class-active slots; learned class skill count and passive count remain design work. A passive never requires a player cast; use typed stat/effect triggers with deterministic order. 
Action event fields follow C12; runtime output has action identity, source/target refs, tick, phase, committed effect/damage/resource/cooldown state and scoped visual cue. Applied damage differs from formula damage on lethal/overkill; do not infer from VFX.

## S03 — Artist input and output
Artist input: accepted design packet + verified semantic action/effect profile + existing body/rig/mount/atlas templates; effect area, phase anchors, both facings and target camera. Artist does not own gameplay numbers. Artist can begin icon concepts after ID/purpose lock and motion/VFX pilot after timing/shape contract; mass production waits for fit proof.
Artist output per skill: icon PNG RGBA8 128x128 default; motion clip mapping / approved new pose data with phase markers if needed; separate release/travel/impact/buff/cancel VFX sprites or atlas + manifest (only applicable cues); pivot/mount/layer/scale/frame duration and cue key mapping; source/reference/provenance; actual Godot fit capture and synchronized trace after integration. Existing motion may be reused if readable; passive stat bonuses may require only icon and feedback, not combat animation. Do not bake character, weapon and effects into whole-body frames. Do not use AI-produced grid as final atlas. Follow A01–A08.

## S04 — Responsibility split (existing roles, not new spawned agents)
| Role | Owns / hands off |
|---|---|
| Owner | Approves class identity, skill fantasy and scope; not every fixture number |
| Orchestrator / skill designer | Prioritizes research, writes one design packet per skill, dependency and ID/contract review; hands same packet to Developer and Artist |
| Developer | Skill/weapon/effect definitions, authoritative rules, AI integration, typed events, fixture tests; supplies verified gameplay/timing trace |
| Artist | Icon, sprite/VFX, pose mapping, manifest and real capture; never edits damage/timing to make art work |
| Independent Tester | Replays exact fixture, invalid/cancel/resource and progression cases; checks actual visual timing and performance |
| Reviewer / Integrator (Orchestrator gate) | Checks ownership, code/design/art alignment and evidence, integrates approved tested SHA; no fake independent verification |

Suggested research tracks for upcoming content (not newly approved class mechanics): Warrior close-range / cleave, Archer ranged precision and spacing, Wizard magic/casting, Brawler contact/combo, Assassin mobility/burst. These are design briefs, not exclusive class rules. Start two pilot families (Sword, Wand) in W1; expand remaining three trial families in W2; author all remaining family and class skills in W3 using one packet format. No separate combat implementation per profession.

## S05 — Definition of done
One skill = accepted design input + validated authored content + authoritative action/effect implementation + deterministic test oracle + read-only cues + actual runtime art integration (placeholder acceptable for early domain milestone, not final presentation) + reviewer evidence at exact SHA. Production catalog, mastery variant count, class tree and all final visuals remain open. [W1 starter packet](W1_PACKET.md) contains synthetic reference values only.
