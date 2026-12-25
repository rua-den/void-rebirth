extends SceneTree
func _initialize()->void:call_deferred("run")
func run()->void:
 var a=OS.get_cmdline_user_args()
 var view=load(a[0]).instantiate()
 root.add_child(view)
 view.set_process(false)
 for mode in range(6):
  view.mode=mode;view.paused=true
  for d in [0,1]:
   view.facing=bool(d);view.sample(.28)
   await process_frame
   await RenderingServer.frame_post_draw
   assert(view.enemies.size()==8)
   assert(view.body._atlas_draw_count==13)
   assert(view.body._bones.size()==15 and view.body._mounts.size()==17)
   for en in view.enemies:assert(en.sprite_frames.get_frame_count(en.animation)>0)
   var im=root.get_texture().get_image();assert(im.get_width()==1920)
   assert(im.save_png(a[1]+"/gallery-"+str(mode)+"-"+str(d)+".png")==OK)
 print("GALLERY_REOPEN=PASS; 9 staged actors x 6 review modes x 2 facings; 12 native 1920x650 images; no battle authority")
 quit()
