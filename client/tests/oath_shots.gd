extends SceneTree
## 在固定帧号检查坠井、借气和交换。只写出到调用者指定的目录。
var world
var gm
var out:=OS.get_environment("SYMBIONT_SHOTS")
func _initialize()->void:
	OS.set_environment("SYMBIONT_NETWORK_OFF","1")
	OS.set_environment("SYMBIONT_NO_AUTOSAVE","1")
	call_deferred("_run")

func snap(key:String,n:int)->void:
	for i in n:await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(key+".png"))
	print(key," ",world.hero._body.current_sheet()," ",world.hero._body.current_frame())

func _run()->void:
	if DisplayServer.get_name()=="headless" or out=="":quit(2);return
	gm=root.get_node("GameManager")
	root.get_node("SaveSystem")._directory="user://qa_oath_screen"
	gm.start_new_game()
	gm.set_flag("enter_from_well")
	change_scene_to_file("res://scenes/world/hollows.tscn")
	await scene_changed
	world=current_scene
	await snap("fall",27)
	await snap("floor",56)
	await snap("pact",135)
	world.overlay.actions[1].grab_focus()
	await snap("refuse",34)
	world.overlay.actions[0].grab_focus()
	world.overlay.actions[0].pressed.emit()
	await snap("light",41)
	await snap("sit",67)
	await snap("helm",62)
	await snap("rise",52)
	await snap("blind",211)
	Input.action_press("move_right")
	await snap("echo",29)
	Input.action_release("move_right")
	world.enter("well")
	world.hero.position=Vector2(1296,647)
	world.book.set_mark("sword")
	world.hero.has_weapon=true
	world._snap()
	world.hud.location_time=0.
	await snap("before",15)
	world.activate(world.stage.plan.site("vision"))
	await snap("short",48)
	world.overlay.close()
	gm.monster_limb_count=2
	world.activate(world.stage.plan.site("vision"))
	world.overlay.actions[1].grab_focus()
	await snap("offering",57)
	world.overlay.actions[1].pressed.emit()
	await snap("link",62)
	await snap("open",63)
	await snap("flash",5)
	await snap("float",39)
	await snap("survive",50)
	await snap("after",95)
	world.overlay.close()
	await snap("seen",65)
	world.enter("smithy")
	world.book.set_mark("vine")
	world.book.set_mark("ram")
	world.book.set_mark("commission")
	world.book.set_mark("part")
	world.book.set_mark("vision")
	world.hud.darkness=0.
	world.activate(world.stage.plan.site("mechanic"))
	await snap("fork",52)
	world.overlay.actions[1].grab_focus()
	await snap("fork_right",34)
	world.overlay.actions[1].pressed.emit()
	await snap("confirm",42)
	world.overlay.actions[1].pressed.emit()
	await snap("root",141)
	await snap("bound",163)
	world.enter("chapel")
	world.book.set_mark("sky_fuse")
	world.book.set_mark("deep_fuse")
	world.story._priest()
	world.story.choose("shadow_offer")
	await snap("bleed",49)
	world.overlay.actions[1].pressed.emit()
	await snap("heart",132)
	await snap("oath",157)
	var director:=root.get_node_or_null("GameManager/AudioDirector")
	if director:director.call("stop_all")
	world.queue_free()
	world=null
	for i in 45:await process_frame
	quit()
