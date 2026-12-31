extends SceneTree
## Independent test-only non-timed three-profile Canopy mount/cue/fallback fixture.
const Support=preload("res://tests/unit/V04/enemy_test_support.gd")
const REQUIRED={
	&"caster":[&"BackThigh",&"BackCalf",&"BackFoot",&"FrontThigh",&"FrontCalf",&"FrontFoot",&"Torso",&"Gland",&"NeckSeg",&"Head",&"FrontArm",&"FrontFore",&"CasterRuneLeft",&"CasterRuneRight"],
	&"briar_hart":[&"Stub0",&"Stub2",&"BackThigh",&"BackCalf",&"BackFoot",&"FrontThigh",&"FrontCalf",&"FrontFoot",&"Torso",&"Hump",&"Belly",&"Sac0",&"Sac1",&"Sac2",&"Sac3",&"Sac4",&"Skull",&"JawBone",&"BriarHartHornLeft",&"BriarHartHornRight"],
	&"weeping_stag":[&"Steel",&"Cape",&"Helm",&"WeepingStagHornLeft",&"WeepingStagHornRight",&"BackPauldron",&"FrontPauldron",&"BackArm",&"BackFore",&"BackFist",&"NearArm",&"NearFore",&"NearFist",&"Torso",&"ThighPlate",&"BackThigh",&"BackCalf",&"BackFoot",&"FrontThigh",&"FrontCalf",&"FrontFoot",&"Belt",&"CrownBand"]
}
const CUES={&"caster":[&"Eye",&"MouthGlow"],&"briar_hart":[&"Eye",&"EyeB",&"MawGlow"],&"weeping_stag":[&"EyeBack",&"EyeFront",&"CoreGlow",&"Core",&"CoreSpark",&"BladeFire",&"Aura",&"AuraCore"]}
var failed:=false
var checks:=0
func need(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failed=true
		push_error("QA_CANOPY "+message)
func _initialize()->void:
	call_deferred("_run")
func parts(view:EnemyView, profile:StringName, integrated:bool)->void:
	var rig:EnemyRig=view.get("_rig")
	need(rig.enemy_id==profile and rig.visible,"exact live profile "+String(profile))
	var expected:String="res://assets/characters/%s_part_atlas/%s_parts.png"%[profile,profile]
	var seen:Dictionary={}
	var cues:Dictionary={}
	var rects:Array[Rect2]=[]
	for part:EnemyPart in rig.parts():
		if part.name in REQUIRED[profile]:
			seen[part.name]=true
			if profile==&"caster" and part.name in [&"Gland",&"CasterRuneLeft",&"CasterRuneRight"]:
				need(part.visible,"Caster gland/rune must remain visible: "+String(part.name))
			if integrated:
				var texture:Texture2D=part.get("_part_atlas")
				var cell:Rect2=part.get("_part_atlas_source")
				var bounds:Rect2=part.get("_part_atlas_bounds")
				need(texture!=null and texture.resource_path==expected and cell.has_area() and bounds.has_area(),"missing exact pixels "+String(profile)+"/"+String(part.name))
				need(not bool(part.get("_part_atlas_hidden")),"registered paint hidden "+String(profile)+"/"+String(part.name))
				if cell.has_area():
					for prev:Rect2 in rects:
						need(not prev.intersects(cell),"overlapping atlas mount rects "+String(profile)+"/"+String(part.name))
					rects.append(cell)
		if part.name in CUES[profile]:
			cues[part.name]=true
			need(not part.has_part_atlas(),"live cue must stay native, not atlas-hidden "+String(profile)+"/"+String(part.name))
		if not integrated:
			need(not part.has_part_atlas(),"stock fallback retains atlas "+String(profile)+"/"+String(part.name))
	need(seen.size()==REQUIRED[profile].size(),"all exact intended mounts discovered "+String(profile))
	need(cues.size()==CUES[profile].size(),"all exact native cues discovered "+String(profile))
	if integrated:
		need(rects.size()==REQUIRED[profile].size(),"complete distinct component atlas "+String(profile))
func check_profile(profile:StringName)->void:
	var layer:=EnemyLayer.new()
	root.add_child(layer)
	layer.set_enemy_motion(false,false)
	var actors:Array[CombatantSnapshot]=[Support.actor(1,profile,Vector2(100,0))]
	layer.render(Support.snapshot(actors))
	var view:EnemyView=layer.get("_views").values()[0]
	var rig:EnemyRig=view.get("_rig")
	parts(view,profile,false)
	layer.set_enemy_motion(false,true)
	need(view.get("_rig")==rig,"toggle reuses exact live rig "+String(profile))
	parts(view,profile,true)
	view.restore_current_facing(Vector2.RIGHT,1)
	need(rig.scale.x>0,"right facing "+String(profile))
	parts(view,profile,true)
	view.restore_current_facing(Vector2.LEFT,2)
	need(rig.scale.x<0,"left facing "+String(profile))
	parts(view,profile,true)
	layer.set_enemy_motion(false,false)
	need(view.get("_rig")==rig,"stock restore same rig "+String(profile))
	parts(view,profile,false)
	layer.set_enemy_motion(false,true)
	parts(view,profile,true)
	need(layer.apply_events(Support.rows([Support.died_row(1)]))==1,"typed death "+String(profile))
	actors.clear()
	layer.render(Support.snapshot(actors,3))
	need(layer.get("_dying").size()==1 and layer.get("_dying")[0]==view,"same dying body "+String(profile))
	parts(view,profile,true)
	layer.queue_free()
	await process_frame
func _run()->void:
	await check_profile(&"caster")
	await check_profile(&"briar_hart")
	await check_profile(&"weeping_stag")
	print("INDEPENDENT_W24_CANOPY_MOUNTS ","FAIL" if failed else "PASS"," checks=",checks)
	quit(2 if failed else 0)
