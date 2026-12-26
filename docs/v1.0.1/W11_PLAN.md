# Wave 11 · Read the fight and find the next upgrade

Start from [main 2e7a447](https://github.com/rua-den/void-rebirth/commit/2e7a447a46c210c41e6c64183699d39858d74c1f). Owner authorized a full UI and skill FX review, a published plan before development, Sol implementation, independent verification and integration after green CI. The coordinator owns work/w11-ui-skill-feedback through integration. Branch retirement requires separate checks.

Preserve the W10 rules, combat, saves, progression, balance, input map, stock art and settings. The tables below are a source audit with selected renderer evidence. They distinguish shipped looks, proposed motifs and future work. Unavailable nodes remain unavailable. No simulated passive procs or new abilities.

## Delivery contract

1. **Find the next upgrade.** Sol UI owns the menu and rank confirmation plus focused tests. Distinguish a read-only preview from a live skill build, show available SP from the selected character and remove obsolete area limits. Keep the real menu routes, disabled reasons, focus and existing save boundaries.
2. **Read automation.** Coordinator owns the class strip and its tests. Mark automatic class skills visibly, keep the separate manual weapon control, and direct empty slots to Skill Build. Preserve resource amount, costs, cooldown, icons and tile boundaries. Fold the plain Farm status into the existing progress display when safe. Preserve all interactive and explanatory notices. Avoid new overlays.
3. **Match each active to its events.** Sol timing owns skill_fx_layer and test_skill_fx. Resolve multihit finishers from published events, test base and upgraded Hundred Fists, and preserve early primary rain in the eight-pulse Storm under the existing shape budget. Keep reduced and fast modes meaningful. Check all 25 live class looks for readable primary cues. Make only targeted changes supported by evidence.
4. **Complete weapon coverage.** Sol weapon FX owns skill_fx_table and dedicated weapon regression tests. Author distinct cues for W9 saber, hammer and claws in the present event and drawing system. Check all eight weapon actives, regular and lite. Preserve the distinction between weapon and class hit handling, the flash limit and existing pools.
5. **Evidence and integration.** Use Godot 4.8 and GUT 9.7.1 with disposable data. Verify menu, combat and altered feedback at 1280×720 and 1920×1080. Check every live active via a staged render sweep, label staged evidence separately from normal gameplay. Inspect overlap, starvation, stale state, input and long labels. Run focused tests, independent Tester and Reviewer, and all four CI shards at the final head. Merge only after PASS, compare the resulting main tree and verify main CI. Hardware qualification and release are outside this wave.

The following audit informs priorities. Other recommendations, including layout experiments beyond the four implementation slices above, remain follow-up work.

## Product UX audit

Baseline `2e7a447a46c210c41e6c64183699d39858d74c1f`. Reviewed the normal launch source and existing W10 Godot captures `scatter-1280x720.png` and `archer_scatter_bolts-1280x720.png`. Other screen findings are source observations. No new playtest, automated pass or physical-device qualification is claimed. File paths below start at `game/presentation/`.

| Journey | Evidence and decision | Acceptance check |
|---|---|---|
| Base onboarding and menu | Keep START disabled by the shell and preserve its explicit Pack reason. In `screens/menu/menu_screen.gd` distinguish SKILL TREE preview from a live tree showing unspent SP. Keep the name used in promotion messages. | Fresh profile → Pack → equip → Start. Preview issues no writes. Promote, spend and refund, then reopen and verify the visible count follows the model. |
| Rank I and world | **Fix first.** `mvp/rank_progression/v101_rank_profession_confirmation.gd:98` still advertises Areas 01–04. Describe class weapons and further areas unlocked by progression. Avoid implying immediate access to Rust. `screens/world/area_picker.gd:175` leaves Rank I Lv.55 eligibility in hover text. Put it in the selected Rust facts if it fits. | Update obsolete copy assertions in `test_w2_reward_rank1_f5.gd` and `test_skill_screen_wiring.gd`. Retain Cancel focus, gate checks and the wave 10 drop split. Check longest family at both sizes. |
| Skill Build and combat | **Fix now.** W10 shows costs and timers but class tiles resemble buttons next to the Q active. In `screens/skill_build/skill_build_screen.gd` label automatic slot order and explain clearing moves later skills up. In `hud/class_skill_strip.gd` mark class auto-cast visibly and point empty slots to the menu. Keep read-only. | Check Base hidden, zero/one/two slots, clear first, insufficient resource, cooldown, waiting and ready. Q remains weapon-only. W10’s Volley focus ring with Scatter details follows scripted select in `tools/visual/capture_w10.gd:43`. Verify through keyboard and pointer before calling this a live defect. |
| Farm, defeat and boss | **Fix now if covered.** In the 720p arena the persistent Auto farm chip overlays the upper enemy. Fold plain Farm into the cycle plate through `hud/loop_view_model.gd` and `hud/combat_hud.gd`. Preserve actionable strips and distinct boss warnings. | Repeat the same frame. Keep Go, Stay, retry countdown, Cancel, get-stronger hint, rematch and both Exposed durations visible. Extend `test_loop_scene.gd`. |
| Pack, Stash, salvage and bounties | Preserve grid arrows, compare chevrons, salvage guards and board focus recovery. `screens/inventory/pack_popup.gd:916` compares matching stat kinds only. A missing affix can require comparing both columns manually. Defer a net-stat redesign. | Exercise full storage, trade-offs, last usable weapon, claim and close after a menu rebuild. No implicit spend. |
| Accessibility and settings | Keep reduced effects, text states and keyboard focus rings. `hud/loop_panel.gd` grabs the first toggle on open but close only hides the card. Restore the valid opener on explicit close without stealing focus from another modal. | Tab, arrows and Esc through Auto Run, audio, Pack and Skill Build. Check focus return and no unintended command. Capture stock and reduced effects at 1280×720 and 1920×1080. |

Defer new input modes, a global scaling system, visual asset replacement and broader tutorial flows. No new save fields, combat policy or unlock rules are needed.

## W11 skill effect audit

Static trace at `2e7a447a46c210c41e6c64183699d39858d74c1f`. Each ID is class prefix plus suffix. Rows follow `V101SkillCatalog.TREES` order. Current behavior comes from `V101ClassCatalog`, `V101SkillCombatCatalog.DEFINITIONS/UPGRADES`, `ClassSkillCompiler` and the presentation paths below. No render or playtest is claimed.

Of 65 nodes, 25 actives have dedicated looks, 10 learned passives and four core modifiers have no cast, and five upgrades reuse their parent cast. The remaining 21 are pending or reserved. Five weapon looks are separate. A means live active, P means live passive or core, U means live upgrade without a dedicated look, and – means unavailable. Proposed P motifs are quiet build or equipment indicators. A conditional benefit cue requires a confirmed application fact. Proposed – motifs are locked previews only. No new gameplay is implied.

| Branch | Skill suffix | Current path or gap | W11 proposed motif |
|---|---|---|---|
| Warrior | iron_will | P max HP | Riveted helm |
| Vanguard | war_cry | A gold rings and Haste flame | Sound bands from helmet vents |
| | iron_skin | P physical and magic defense | Interleaved plates |
| | whirl | A continuous steel spins | Serrated rim tracking each beat |
| | maelstrom | U Whirl grows and lasts five beats | Counter-rotating outer teeth |
| Berserker | rending_slash | A red sweep and victim cut | Split armor seam at contact |
| | bloodlust | P speed per missing HP step | Notched heart |
| | rampage | A ring, beam and Haste fire | Twin rising horns |
| | endless_rampage | – Rampage extension | Hooked horn loop |
| Earthbreaker | earthsplitter | A line crack, debris and columns | Advancing rock wedges |
| | tremor | – normal counter | Stepped fault ticks |
| | seismic_ring | A radial cracks, rings and rocks | Broken annulus with clear inner gap |
| | fault_line | – Earthsplitter zone | Longitudinal fissure |
| Archer | steady_aim | P projectile speed and attack | Centered sight pin |
| Hunter | volley | A arrows on landed paths | Short feathered streaks |
| | quick_draw | P attack speed | Bent string chevrons |
| | trap | A pulsing zone jaws | Hinged teeth close on pulse |
| | barbed_trap | – Trap upgrade | Inward hooks |
| Ranger | piercing_shot | A planned lane | Narrow point splitting twin rails |
| | eagle_eye | P distance ≥150 | Winged range marks |
| | rain_of_arrows | A five planned rains with embers | Diagonal shafts and landing ticks |
| | storm_of_arrows | U eight rains, pool pressure | Crosswind bands in same area |
| Arbalist | heavy_bolt | A thick arrow, flare and rubble | Wedge head and chipped armor |
| | reload_drills | P cooldown reduction | Ratchet |
| | scatter_bolts | A seven visual shafts, victim flashes | Split fletching across 60° fan |
| | explosive_bolt | – Heavy Bolt upgrade | Fractured bolt head |
| Wizard | arcane_mind | P magic attack | Faceted brain crystal |
| Arcanist | arcane_barrage | A bolt paths with flashes | Rhombus cores and short tails |
| | mana_flow | – regeneration | Droplet spiral |
| | arcane_nova | A inward blades then ring | Folding prism lattice |
| | overcharge | – Barrage upgrade | Nested charge facets |
| Elementalist | fireball | A launch, ring, sparks and victim flame | Rolling coal with trailing cinders |
| | attunement | P Slow or Burn | Joined snowflake and flame |
| | frost_nova | A ring and cracks | Six branching frost spines |
| | meteor | U enlarged Fireball ring | Descending incandescent stone and crater |
| Scholar | glyph_of_binding | A pulsing zone rune | Locking script segments |
| | studious | P cast speed | Turned page corner |
| | tome_storm | A page paths and flashes | Tumbling folios shedding ink |
| | grand_grimoire | – Glyph upgrade | Open binding clasp |
| Brawler | iron_body | P max HP | Braced torso |
| Pugilist | rising_dragon | A dragon, beam and strike ring | Ascending scaled coil |
| | momentum | – normal chain | Stacked knuckle marks |
| | hundred_fists | A strike fists and last burst | Alternating fist silhouettes |
| | thousand_fists | U 18 impacts, last cue uses base count | Braided trails and landed final stamp |
| Iron Fist | iron_rush | – dash | Forward impact rails |
| | second_wind | – heal | Returning breath curl |
| | meteor_fist | – targeted impact | Descending knuckle imprint |
| | iron_avalanche | – Meteor Fist upgrade | Offset echo imprint |
| Beast | rend | A alternating claws and sparks | Three angled tears |
| | predator | P target HP ≤50% | Half-open jaw |
| | feral_frenzy | A claw, ring and Haste flame | Paired fang aura |
| | apex_frenzy | – Frenzy upgrade | Forked fang tips |
| Assassin | shadow_instinct | – pending AGI term | Hooded eye, pending |
| Shadow | shadowstep | – blink | Broken shadow silhouettes |
| | backstab | – rear hit | Rear-facing hook |
| | mark_for_death | – debuff | Split crosshair |
| | death_mark | – Mark upgrade | Returning crescent on seal |
| Duelist | crescent_flurry | A paired planned sweeps | Crossing moon ribbons |
| | duelists_pace | P attack and move speed | Winged heel |
| | blade_dance | – chained dash | Stitched path cuts |
| | endless_dance | – Blade Dance upgrade | Extended path knots |
| Reaper | fan_of_knives | A planned radial blades | Straight steel knives with guards |
| | reapers_edge | P target HP ≤30% | Low notched scythe |
| | death_lotus | A alternating blades and spin | Four opening petal waves |
| | lotus_bloom | U six larger waves | Double corolla on final waves |

### Integration risks

- Follow `CombatVisualProjection` → `fx_layer._spawn_skill_cast` → `skill_fx_layer.begin/release/strike`. Reuse `skill_fx_table`, shapes and shaders. Planned visuals can miss. Gate contact accents on victims and retain secondary and Burn exclusions. Scatter remains one instant cone.
- Use the parent action and published shape, end and planned impact ticks. For a dedicated upgrade identity prefer an explicit detached upgrade fact. In `begin`, prefer the nonempty published count over authored base count for `cast.strikes`. Verify Thousand Fists zero-based index 11 has no finisher and 17 has one on a landed hit. Preserve miss, cancellation and flash suppression.
- Full Storm currently schedules 16 shapes at once against 12 positions. Earliest effects can be evicted before sampling. Draw embers inside the rain painter or admit only near-term decoration. Verify all eight starts in normal and reduced modes. Keep 14 quads per plane, 12 shapes, warning priority, speed and reduced mode limits. Check mixed casts, pause, reset and teardown.
