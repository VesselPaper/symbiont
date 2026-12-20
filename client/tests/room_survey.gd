extends SceneTree
## 逐间查看真实房间的整幅构图。仅开发检查使用，不会写入存档。
const Atlas = preload("res://scripts/expedition/atlas.gd")
var out := OS.get_environment("SYMBIONT_SHOTS")

func _initialize() -> void:
	OS.set_environment("SYMBIONT_NO_AUTOSAVE","1")
	OS.set_environment("SYMBIONT_NETWORK_OFF","1")
	call_deferred("_run")

func _run() -> void:
	if out.is_empty() or DisplayServer.get_name()=="headless":
		quit(2)
		return
	root.get_node("SaveSystem")._directory="user://qa_hollow_surfaces"
	root.get_node("GameManager").start_new_game()
	change_scene_to_file(Atlas.PLAY_SCENE)
	await scene_changed
	var world=current_scene
	world.book.set_mark("vision")
	world.book.set_mark("sword")
	world.hero.has_weapon=true
	world.hud.visible=false
	world.hud.darkness=0
	world.camera.enabled=false
	var lens:=Camera2D.new()
	world.add_child(lens)
	lens.make_current()
	var size:=root.get_visible_rect().size
	var subset:=OS.get_environment("SYMBIONT_SURVEY").split(" ",false)
	for id in Atlas.ROOMS:
		if not subset.is_empty() and id not in subset: continue
		world.enter(id)
		world.hero.safety_timer=20
		var plan=world.stage.plan
		lens.position=plan.size*.5
		lens.zoom=Vector2.ONE*minf(size.x/plan.size.x,size.y/plan.size.y)
		lens.force_update_scroll()
		for i in 5: await physics_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(id+".png"))
		print("[survey] ",id)
	var director:=root.get_node_or_null("GameManager/AudioDirector")
	if director: director.call("stop_all")
	world.queue_free()
	for i in 25:await process_frame
	quit()
