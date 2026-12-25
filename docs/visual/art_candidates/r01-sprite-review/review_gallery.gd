extends Node2D
## Visual reviewer only; not referenced by runtime or encounter code.
const Motion=preload("res://game/presentation/characters/runtime/motion/locked_motion.gd")
const IDS=["swarmer","grunt","spitter","shieldbearer","brute","mire_matron","hollow_warden","quarry_colossus"]
const X=[252,407,565,740,918,1121,1370,1678]
const MODES=["idle","walk","attack","hurt","death","signature"]
const KANE=["combat_idle","run","slash_1","hit","death","cast"]
var arena:Node2D
var body
var library=Motion.new()
var enemies:Array=[]
var mode:=0
var age:=0.0
var facing:=false
var paused:=false
var info:Label
func place_label(p:Vector2,s:String,pt:int)->Label:
 var label:=Label.new();label.text=s;label.position=p;label.add_theme_font_size_override("font_size",pt);arena.add_child(label);return label
func _ready()->void:
 arena=Node2D.new();add_child(arena)
 get_window().content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
 get_window().size=Vector2i(1920,650)
 RenderingServer.set_default_clear_color(Color("#13121e"))
 place_label(Vector2(32,25),"VOID    /    THE R01 CAST",31)
 place_label(Vector2(32,79),"ISOLATED SPRITE REVIEW    ·    Godot 4.8    ·    role-scale pixels    ·    no combat",18)
 info=place_label(Vector2(32,132),"",24)
 var folder=scene_file_path.get_base_dir()
 var sc=load(folder.path_join("kane/candidate_body.tscn"))
 body=sc.instantiate();arena.add_child(body);body.position=Vector2(94,463);body.scale=Vector2.ONE*.32
 assert(library.load_locked_library())
 place_label(Vector2(65,495),"KANE",19)
 for i in IDS.size():
  var id:String=IDS[i]
  var character=(load(folder.path_join(id+"/candidate.tscn")) as PackedScene).instantiate()
  arena.add_child(character);character.position=Vector2(X[i],463);enemies.append(character)
  place_label(Vector2(X[i]-id.length()*5,495),id.to_upper().replace("_"," "),17)
 place_label(Vector2(32,573),"1 idle     2 walk     3 attack     4 hurt     5 death     6 signature     /     F mirror     /     Space pause",18)
 place_label(Vector2(32,608),"R01 Kane is unarmed. A signature is shown only where the original scene has one. No weapon damage, VFX, save, or simulation.",16)
 sample(0.0)
func _unhandled_key_input(e:InputEvent)->void:
 if e is InputEventKey and e.pressed and not e.echo:
  if e.keycode>=KEY_1 and e.keycode<=KEY_6:mode=int(e.keycode-KEY_1);age=0
  elif e.keycode==KEY_F:facing=not facing
  elif e.keycode==KEY_SPACE:paused=not paused
  sample(age)
func _process(dt:float)->void:
 if not paused:age+=dt
 sample(age)
func sample(t:float)->void:
 if enemies.size()!=8:return
 var k:String=KANE[mode]
 var dur:float=library.duration(k)
 body.set_facing_left(facing);body.sample_equipment(library.sample_pose(k,fmod(t,dur) if mode<2 else minf(t,maxf(0,dur-.0001))),"none")
 info.text=MODES[mode].to_upper()+("   /   LEFT" if facing else "   /   RIGHT")+("   /   PAUSED" if paused else "")
 for act in enemies:
  var clip:String=MODES[mode]
  var sf:SpriteFrames=act.sprite_frames
  if mode==5:clip="enrage" if sf.has_animation("enrage") else ("windup" if sf.has_animation("windup") else "idle")
  var count=sf.get_frame_count(clip);var speed=sf.get_animation_speed(clip);var f=int(floor(t*speed))
  act.scale.x=-1.0 if facing else 1.0
  act.animation=clip;act.set_frame_and_progress(posmod(f,count) if sf.get_animation_loop(clip) else mini(f,count-1),0)
