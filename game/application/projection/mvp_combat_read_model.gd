class_name MvpCombatReadModel
extends RefCounted
## Builds detached HUD values from already resolved combat snapshots and stats.

## Records are deep-copied on every read, so the name is kept per definition id.
static var _boss_names: Dictionary = {}


static func _boss_display_name(id: StringName) -> String:
	if not _boss_names.has(id):
		_boss_names[id] = String(AreaBossContent.record(id).get("display_name", ""))
	return _boss_names[id]


static func actors(snapshot: SimulationSnapshot, player: CombatantSnapshot, enraged: bool) -> Dictionary:
	var enemies: Array[Dictionary] = []
	var boss := {"present": false, "hp": 0, "max_hp": 0, "enraged": false, "position": Vector2.ZERO}
	for actor: CombatantSnapshot in snapshot.actors:
		if actor.team != Combatant.Team.ENEMY:
			continue
		var id := actor.actor.definition_id
		if id == &"hollow_warden" or AreaBossContent.has_boss(id):
			boss = {"present": true, "hp": actor.actor.hp, "max_hp": actor.actor.max_hp,
				"enraged": enraged, "position": actor.actor.position}
			# The Warden row keeps its original shape; area bosses also name themselves.
			if AreaBossContent.has_boss(id):
				boss["definition_id"] = String(id)
				boss["display_name"] = _boss_display_name(id)
		else:
			enemies.append(_actor_row(actor))
	return {"player": {} if player == null else _actor_row(player), "enemies": enemies, "boss": boss}


static func typed_stats(stats: StatBlock) -> Dictionary:
	if stats == null:
		return {}
	return {"max_hp": stats.max_hp, "attack": stats.physical_atk, "defense": stats.physical_def,
		"physical_atk": stats.physical_atk, "magic_atk": stats.magic_atk,
		"physical_def": stats.physical_def, "magic_def": stats.magic_def}


static func legacy_stats(menu: StatBlock, player: CombatantSnapshot, live: StatBlock) -> Dictionary:
	var stats := menu if live == null else live
	return {"max_hp": menu.max_hp if player == null else player.actor.max_hp,
		"attack": stats.attack, "defense": stats.defense}


static func _actor_row(actor: CombatantSnapshot) -> Dictionary:
	var value := actor.actor
	return {"actor_id": value.actor.actor_id, "generation": value.actor.generation,
		"definition_id": String(value.definition_id), "hp": value.hp, "max_hp": value.max_hp,
		"position": value.position, "team": "enemy" if actor.team == Combatant.Team.ENEMY else "player"}
