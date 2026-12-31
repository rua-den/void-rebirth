extends SceneTree
## Headless diagnostic-only observer checks: no timed_pass, no renderer, no benchmark.
const PROBE = preload("res://tools/visual/grunt_modular_lab/live_game_probe.gd")
const Support = preload("res://tests/unit/V04/enemy_test_support.gd")
const ALL = [&"grunt",&"swarmer",&"brute",&"spitter",&"shieldbearer",&"hollow_warden",&"mire_matron",&"quarry_colossus",&"splitter",&"splitter_child",&"totem",&"charger",&"caster",&"phaser",&"cinder_bomber",&"ash_caller",&"coal_warden",&"ember_khan",&"bell_ringer",&"undertow",&"drowned_prior",&"abbess_of_tides",&"riveter",&"vent_keeper",&"turret",&"iron_bailiff",&"gearwright",&"briar_hart",&"weeping_stag",&"rift_keeper",&"lesson_rift",&"herald_of_the_void",&"encounter_rift"]
const MISSING = [&"charger",&"caster",&"phaser",&"briar_hart",&"weeping_stag",&"rift_keeper",&"lesson_rift",&"herald_of_the_void",&"encounter_rift"]
var failed := false
var checks := 0
func need(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed=true
		push_error("QA_OBSERVER " + what)
func _initialize() -> void:
	call_deferred("_run")
func fixture(ids: Array, mode: bool) -> Array:
	var layer := EnemyLayer.new()
	root.add_child(layer)
	layer.set_enemy_motion(false,mode)
	var actors: Array[CombatantSnapshot] = []
	for i: int in ids.size():
		actors.append(Support.actor(i+1, ids[i], Vector2(i*100,0)))
	layer.render(Support.snapshot(actors))
	var hook := PROBE.MountObserver.new()
	hook.layer = layer
	hook.integrated = mode
	hook.w24_exact = true
	return [layer,actors,hook]
func check_mode(ids: Array, enabled: bool) -> void:
	var f := fixture(ids,enabled)
	var layer: EnemyLayer = f[0]
	var actors: Array[CombatantSnapshot] = f[1]
	var hook = f[2]
	hook.scan(false)
	hook.counts()
	need(hook.problem.is_empty(),"initial scan mode %s %s" % [enabled,hook.problem])
	need(hook.w24_counts.size()==ids.size(),"exact profile count")
	for profile: StringName in ids:
		var row: Dictionary = hook.w24_counts.get(String(profile),{})
		need(row.get("live")==1 and row.get("dying")==0 and row.get("atlas_live")==int(enabled) and row.get("atlas_dying")==0,"profile live selection " + String(profile))
	# A true death presentation via typed event row, not time sampling.
	need(layer.apply_events(Support.rows([Support.died_row(1)]))==1,"death event")
	actors.remove_at(0)
	layer.render(Support.snapshot(actors,2))
	hook.scan(false)
	hook.counts()
	var dead: Dictionary = hook.w24_counts.get(String(ids[0]),{})
	need(hook.problem.is_empty() and dead.get("live")==0 and dead.get("dying")==1 and dead.get("atlas_dying")==int(enabled),"dying view exact mount")
	var corpse: EnemyView = layer.get("_dying")[0]
	var key := corpse.get_instance_id()
	corpse.advance(10.0)
	layer._process(0.0)
	hook.scan(false)
	hook.counts()
	need(not hook.w24_bound.has(key) and not hook.w24_counts.has(String(ids[0])),"prunes cached corpse")
	hook.free()
	layer.queue_free()
	await process_frame
func _run() -> void:
	need(not PROBE._w24_registered(),"actual current 24 must fail registry guard")
	await check_mode(ALL,false)
	var mounted := []
	for id: StringName in ALL:
		if id not in MISSING:
			mounted.append(id)
	await check_mode(mounted,true)
	var wrong := fixture([&"charger"],true)
	var bad_hook = wrong[2]
	bad_hook.scan(false)
	need(not bad_hook.problem.is_empty() and "exact texture" in bad_hook.problem,"procedural high detail not mistaken for real atlas")
	bad_hook.free()
	wrong[0].queue_free()
	await process_frame
	print("INDEPENDENT_W24_OBSERVER ", "FAIL" if failed else "PASS", " checks=", checks)
	quit(2 if failed else 0)
