extends SceneTree
## Independent exact Charger texture and stock fallback check. No simulation clock/timing/renderer.
const Support = preload("res://tests/unit/V04/enemy_test_support.gd")
const EXACT = "res://assets/characters/charger_part_atlas/charger_parts.png"
const REQUIRED = [&"BackFoot", &"FrontFoot", &"Torso", &"Head", &"ChargerLance", &"ChargerCore", &"ChargerPiston", &"ChargerPistonCap", &"ChargerPistonRim"]
var failed:=false
var checks:=0
func need(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failed=true
		push_error("QA_CHARGER " + message)
func _initialize()->void:
	call_deferred("_run")
func check_parts(view:EnemyView, integrated:bool)->void:
	var rig:EnemyRig=view.get("_rig")
	need(rig.enemy_id==&"charger" and rig.visible,"exact live Charger rig")
	var found:Dictionary={}
	var textured:int=0
	for part:EnemyPart in rig.parts():
		if part.name == &"Eye":
			need(part.visible and not part.has_part_atlas(),"live Eye must remain native and unhidden")
		if part.name in REQUIRED:
			found[part.name]=true
			if integrated:
				var texture:Texture2D=part.get("_part_atlas")
				var cell:Rect2=part.get("_part_atlas_source")
				var bounds:Rect2=part.get("_part_atlas_bounds")
				need(texture!=null and texture.resource_path==EXACT and cell.has_area() and bounds.has_area(),"missing exact bound pixels: "+String(part.name))
				need(not bool(part.get("_part_atlas_hidden")),"required dynamic/body part hidden: "+String(part.name))
		if integrated and part.get("_part_atlas")!=null:
			textured+=1
		if not integrated:
			need(not part.has_part_atlas(),"stock fallback retains atlas or hidden paint: "+String(part.name))
	need(found.size()==REQUIRED.size(),"all required semantic mounts discovered")
	if integrated:
		need(textured>=REQUIRED.size(),"body not a single full-character plane")
func _run()->void:
	var layer:=EnemyLayer.new()
	root.add_child(layer)
	layer.set_enemy_motion(false,false)
	var actors:Array[CombatantSnapshot]=[Support.actor(1,&"charger",Vector2(100,0))]
	layer.render(Support.snapshot(actors))
	var view:EnemyView=layer.get("_views").values()[0]
	check_parts(view,false)
	var rig:EnemyRig=view.get("_rig")
	layer.set_enemy_motion(false,true)
	need(layer.get("_views").values()[0]==view and view.get("_rig")==rig,"toggle reuses exact live rig/view")
	check_parts(view,true)
	view.restore_current_facing(Vector2.RIGHT,1)
	need(rig.scale.x>0,"right facing")
	check_parts(view,true)
	view.restore_current_facing(Vector2.LEFT,2)
	need(rig.scale.x<0,"left facing")
	check_parts(view,true)
	layer.set_enemy_motion(false,false)
	need(view.get("_rig")==rig,"stock restores without replacing rig")
	check_parts(view,false)
	layer.set_enemy_motion(false,true)
	check_parts(view,true)
	need(layer.apply_events(Support.rows([Support.died_row(1)]))==1,"typed death event")
	actors.clear()
	layer.render(Support.snapshot(actors,3))
	need(layer.get("_dying").size()==1 and layer.get("_dying")[0]==view,"same dying body")
	check_parts(view,true)
	layer.queue_free()
	await process_frame
	print("INDEPENDENT_W24_CHARGER_MOUNTS ","FAIL" if failed else "PASS"," checks=",checks)
	quit(2 if failed else 0)
