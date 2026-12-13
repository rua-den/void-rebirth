# Presentation bridge version 1

Status: review candidate. The presentation boundary tests exercise this contract. The visual reference, target Windows evidence, and feature approval gates remain in the execution plan.

| Interface | Contract |
|---|---|
| UI state | `MvpGame.get_read_model()` supplies detached arena geometry and value models. `paused` reflects manual intent. `presentation_paused` includes the simulation adapter's focus and minimize policy. |
| Commands | Screen builders receive named callbacks. The normal scene routes them to `MvpGame` and preserves queued/rejected action feedback and the discard token. A selection or run boundary clears outstanding confirmation. |
| Actors | `SimulationSnapshot` and `CombatantSnapshot` carry detached actor identity, position, health, and timing. Actor IDs are scoped to the session generation. The arena creates or clears its rig on snapshot identity change. |
| Combat cues | `combat_events_resolved` supplies ordered read-only arrays of read-only rows. Identity is `(generation, character_id, attempt_id, event_id)` within the producing facade. Subscribe before starting the run. Rows carry `tick`, `type`, `actor_id`, and `target_id` for hits. `formula_damage` is the formula result. Applied damage is currently unavailable. |
| Anchors | Optional `actor_position` and `target_position` are annotated with matching `*_position_source`. `resolved_snapshot` refers to the surviving actor observed at the step boundary. `last_known_snapshot` refers to its last observed position before removal. Consumers should omit position-based effects when a position is unavailable. |
| Terminal delivery | The facade captures cues before clearing a finished attempt and delivers them after existing signals. Final death cues can carry last-known anchors without a live actor. Retry and Stop clear scoped state. Legacy actor-only notifications remain available to existing consumers. |
| Presentation time | The normal scene propagates effective pause and the current 1×/2×/4× speed to the rig. The rig clock controls its pose only. The authoritative clock remains responsible for simulation ticks and save behavior. |
| Equipment | The selected character's committed `equipment` rows provide slot and `template_id` for display. `item_instance_id` identifies items for commands. V02 owns the mapping from template to approved visual asset. |

Combat cues and conquest/reward notifications are separate streams. `enemy_reward` remains keyed by character, attempt, and spawn ID. A presentation subscriber has no reward or damage authority. Fatal anchors are explicitly last-known values when the resolved snapshot has already lost the actor. The observer reuses the present combat phase outputs and does not introduce a new domain event or persistence field.
