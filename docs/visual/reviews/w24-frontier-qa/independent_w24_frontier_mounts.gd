extends SceneTree
## Independent non-timed actual EnemyLayer/Rig mount, cue, mirroring, hidden-host and lifecycle diagnostic.
const Support=preload("res://tests/unit/V04/enemy_test_support.gd")
const REQUIRED={
	&"phaser":[&"BackThigh",&"FrontThigh",&"FrontCalf",&"BackCalf",&"BackFoot",&"FrontFoot",&"Torso",&"BackFore",&"BackArm",&"Head",&"Pelvis",&"BackFist",&"FrontFore",&"FrontArm",&"Spike1",&"Spike0",&"Handle",&"Blade",&"PhaserShard2",&"Spike2",&"PhaserShard1",&"PhaserShard0"],
	&"rift_keeper":[&"Slab",&"RiftKeeperPillarRight",&"RiftKeeperPillarLeft",&"Head",&"Torso",&"BackArm",&"Pauldron",&"BackFore",&"Tabard",&"ShieldArm",&"BackThigh",&"FrontThigh",&"BackCalf",&"BackFoot",&"FrontCalf",&"Crest",&"FrontFoot"],
	&"lesson_rift":[&"LessonRiftPillarLeft",&"LessonRiftPillarRight",&"LessonRiftShard"],
	&"herald_of_the_void":[&"FrontThigh",&"BackCalf",&"FrontCalf",&"BackThigh",&"BackFoot",&"Torso",&"BackArm",&"Hips",&"Head",&"FrontFoot",&"BackFore",&"NearFore",&"BackFist",&"NearArm",&"NearFist",&"HeraldShard0",&"HeraldRuneLeft",&"HeraldShard1",&"HeraldShard2",&"HeraldShard3",&"HeraldRuneRight",&"ShoulderRock"],
	&"encounter_rift":[&"EncounterRiftPillarLeft",&"EncounterRiftPillarRight",&"EncounterRiftShard"]
}
const CUES={&"phaser":[&"Eye"],&"rift_keeper":[&"Eye",&"Haft",&"MaulHead"],&"lesson_rift":[],&"herald_of_the_void":[&"Eye",&"EyeB",&"CoreGlow"],&"encounter_rift":[]}
var failed:=false
var checks:=0
func need(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failed=true
		push_error("QA_FRONTIER "+message)
func _initialize()->void:
	call_deferred("_run")
func check_parts(view:EnemyView, profile:StringName, integrated:bool)->void:
	var rig:EnemyRig=view.get("_rig")
	need(rig.enemy_id==profile and rig.visible,"exact rig present "+String(profile))
	var expected:String="res://assets/characters/%s_part_atlas/%s_parts.png"%[profile,profile]
	var seen:Dictionary={}
	var cues:Dictionary={}
	var rectangles:Array[Rect2]=[]
	var portal:=String(profile).ends_with("_rift")
	var visible_paints:int=0
	for part:EnemyPart in rig.parts():
		var path:=String(rig.get_path_to(part))
		if portal and path.begins_with("Body/"):
			need(not part.is_visible_in_tree() and not part.has_part_atlas(),"hidden portal host paint remains hidden and unmounted "+String(profile)+"/"+path)
		if profile==&"herald_of_the_void" and (path.begins_with("Scaffold/") or path.contains("/Scaffold/")):
			need(not part.is_visible_in_tree() and not part.has_part_atlas(),"hidden Herald scaffold remains hidden and unmounted "+path)
		if portal and part.is_visible_in_tree() and part.shape!=EnemyPart.Shape.NONE:
			visible_paints+=1
		if part.name in REQUIRED[profile]:
			seen[part.name]=true
			need(part.visible,"registered exact paint remains enabled "+String(profile)+"/"+String(part.name))
			if portal:
				need(not path.begins_with("Body/"),"portal mount is root, never limb "+path)
			if integrated:
				var texture:Texture2D=part.get("_part_atlas")
				var cell:Rect2=part.get("_part_atlas_source")
				var bounds:Rect2=part.get("_part_atlas_bounds")
				need(texture!=null and texture.resource_path==expected and cell.has_area() and bounds.has_area(),"missing exact pixels "+String(profile)+"/"+String(part.name))
				need(not bool(part.get("_part_atlas_hidden")),"registered paint hidden "+String(profile)+"/"+String(part.name))
				if cell.has_area():
					for previous:Rect2 in rectangles:
						need(not previous.intersects(cell),"overlapping atlas mount rectangles "+String(profile)+"/"+String(part.name))
					rectangles.append(cell)
		if part.name in CUES[profile]:
			cues[part.name]=true
			need(not part.has_part_atlas(),"live or kept stock cue must not be replaced/hidden "+String(profile)+"/"+String(part.name))
		if not integrated:
			need(not part.has_part_atlas(),"stock fallback retains atlas "+String(profile)+"/"+String(part.name))
	need(seen.size()==REQUIRED[profile].size(),"all named required mounts found "+String(profile))
	need(cues.size()==CUES[profile].size(),"all native cue paints found "+String(profile))
	if integrated:
		need(rectangles.size()==REQUIRED[profile].size(),"complete separate component atlas "+String(profile))
	if portal:
		need(visible_paints==3,"exact three visible root paints only "+String(profile))
	if profile==&"herald_of_the_void":
		var scaffold:=rig.find_child("Scaffold",true,false) as Node2D
		need(scaffold!=null and not scaffold.visible,"Herald hidden scaffold")
func make_fixture(profile:StringName)->Array:
	var layer:=EnemyLayer.new()
	root.add_child(layer)
	layer.set_enemy_motion(false,false)
	var actors:Array[CombatantSnapshot]=[Support.actor(1,profile,Vector2(100,200))]
	actors[0].facing=Vector2.RIGHT
	if String(profile).ends_with("_rift"):
		actors[0].summon_due_tick=20
	layer.render(Support.snapshot(actors))
	var view:EnemyView=layer.get("_views").values()[0]
	return [layer,actors,view]
func toggle_mirror(layer:EnemyLayer, view:EnemyView, profile:StringName)->void:
	var rig:EnemyRig=view.get("_rig")
	check_parts(view,profile,false)
	var guard:bool=view.is_guarded_kind()
	var guard_angle:=view.guard_angle() if guard else 0.0
	var guard_visible:=view.guard_visible() if guard else false
	layer.set_enemy_motion(false,true)
	need(view.get("_rig")==rig,"toggle retains exact rig "+String(profile))
	if profile==&"rift_keeper":
		need(view.is_guarded_kind()==guard and (not guard or is_equal_approx(guard_angle,view.guard_angle())) and guard_visible==view.guard_visible(),"Keeper exact stock guard capability/cue unchanged (base archetype has no frontal arc)")
	check_parts(view,profile,true)
	view.restore_current_facing(Vector2.RIGHT,2)
	need(rig.scale.x>0,"right facing "+String(profile))
	check_parts(view,profile,true)
	view.restore_current_facing(Vector2.LEFT,3)
	need(rig.scale.x<0,"left facing "+String(profile))
	check_parts(view,profile,true)
	layer.set_enemy_motion(false,false)
	need(view.get("_rig")==rig,"stock restore same rig "+String(profile))
	check_parts(view,profile,false)
	layer.set_enemy_motion(false,true)
	check_parts(view,profile,true)
func mobile(profile:StringName)->void:
	var f:=make_fixture(profile)
	var layer:EnemyLayer=f[0]
	var actors:Array[CombatantSnapshot]=f[1]
	var view:EnemyView=f[2]
	toggle_mirror(layer,view,profile)
	need(layer.apply_events(Support.rows([Support.died_row(1)]))==1,"typed death "+String(profile))
	actors.clear()
	layer.render(Support.snapshot(actors,4))
	need(layer.dying_count()==1 and layer.get("_dying")[0]==view,"same dying body "+String(profile))
	check_parts(view,profile,true)
	layer.queue_free()
	await process_frame
func portal(profile:StringName, natural_death:bool)->void:
	var f:=make_fixture(profile)
	var layer:EnemyLayer=f[0]
	var actors:Array[CombatantSnapshot]=f[1]
	var view:EnemyView=f[2]
	var rig:EnemyRig=view.get("_rig")
	var prefix:="EncounterRift" if natural_death else "LessonRift"
	var arch:=rig.get_node(prefix+"Arch") as Node2D
	var shard:=rig.get_node(prefix+"Shard") as Node2D
	need(arch!=null and shard!=null and arch.get_parent()==rig and shard.get_parent()==rig,"named stationary root arch/shard "+String(profile))
	var at:Vector2=view.position
	var arch_pose:Transform2D=arch.transform
	var shard_pose:Transform2D=shard.transform
	var scale_value:=1.48 if natural_death else 1.15
	need(arch.scale.is_equal_approx(Vector2.ONE*scale_value),"exact distinct portal scale "+String(profile))
	toggle_mirror(layer,view,profile)
	for tick:int in [4,5,6]:
		layer.render(Support.snapshot(actors,tick))
		view.advance(0.1)
		need(view.position.is_equal_approx(at) and is_zero_approx(float(view.get("_walk_dist"))) and not bool(view.get("_moving")),"stationary root no locomotion "+String(profile))
		need(arch.transform.is_equal_approx(arch_pose) and shard.transform.is_equal_approx(shard_pose),"root portal local mount unchanged "+String(profile))
	actors.clear()
	layer.render(Support.snapshot(actors,7))
	need(layer.unclaimed_count()==1 and layer.dying_count()==0 and not view.visible,"removed portal awaits actual typed claim "+String(profile))
	if natural_death:
		need(layer.apply_events(Support.rows([Support.died_row(1)]))==1,"Encounter actual typed death claims limbo")
		need(layer.unclaimed_count()==0 and layer.dying_count()==1 and view.visible and view.is_dying(),"Encounter same dying root restored")
		check_parts(view,profile,true)
		view.advance(10.0)
		layer._process(0.0)
		need(layer.dying_count()==0,"Encounter corpse fade pruned")
	else:
		layer.flush_unclaimed()
		need(layer.unclaimed_count()==0 and layer.dying_count()==0 and not view.is_dying(),"Lesson administrative removal never creates false death")
	await process_frame
	need(not is_instance_valid(view),"portal view freed after legitimate lifecycle "+String(profile))
	layer.queue_free()
	await process_frame
func _run()->void:
	await mobile(&"phaser")
	await mobile(&"rift_keeper")
	await mobile(&"herald_of_the_void")
	await portal(&"lesson_rift",false)
	await portal(&"encounter_rift",true)
	print("INDEPENDENT_W24_FRONTIER_MOUNTS ","FAIL" if failed else "PASS"," checks=",checks)
	quit(2 if failed else 0)
