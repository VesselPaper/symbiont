extends SceneTree
## 在真实渲染器中截取代表性的落点，不接触玩家存档。
var out := OS.get_environment("SYMBIONT_SHOTS")
var world

func _initialize() -> void:
	OS.set_environment("SYMBIONT_NO_AUTOSAVE","1")
	OS.set_environment("SYMBIONT_NETWORK_OFF","1")
	call_deferred("_run")

func shot(label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(label+".png"))

func _run() -> void:
	if out.is_empty() or DisplayServer.get_name()=="headless":
		quit(2)
		return
	var manager = root.get_node("GameManager")
	root.get_node("SaveSystem")._directory = "user://qa_first_view"
	manager.start_new_game()
	change_scene_to_file("res://scenes/main/main.tscn")
	await scene_changed
	await shot("home")
	change_scene_to_file("res://scenes/world/hollows.tscn")
	await scene_changed
	world = current_scene
	world.book.set_mark("vision")
	world.book.set_mark("sword")
	world.hero.has_weapon = true
	world.hud.darkness = 0

	world.enter("shell")
	var hero=world.hero
	hero.position=Vector2(520,457)
	hero.safety_timer=180
	world.hud.location_time=0
	world._snap()
	for n in 12: await physics_frame
	hero.set_physics_process(false)
	var beast=get_first_node_in_group("boss")
	beast.set_physics_process(false)
	beast.position.x=620
	hero._facing=1
	for i in 5:
		hero.reset_motion()
		hero.has_weapon=true
		hero.position=Vector2(520,457) if i!=3 else Vector2(575,388)
		if i==3: hero._start_pogo()
		elif i==4: hero._start_side_slash(0,true,false)
		else: hero._start_side_slash(i)
		for ms in [21,40,56,70,97,140,223,310,412]:
			hero._attack_anim_timer=maxf(0,hero._attack_anim_total-ms/1000.0)
			hero._update_visual_anim(.016)
			if i==1 and ms==70:
				world.hud.panel.hide()
				await shot("backdrop")
				world.hud.panel.show()
			await shot("cut%d_%d"%[i,ms])
	hero.reset_motion()
	beast.position.x=575
	hero._start_pogo()
	hero._attack_anim_timer=hero._attack_anim_total-.09
	hero._update_visual_anim(.016)
	hero._pogo_bounce_on(beast)
	for n in 18:
		if n in [0,2,4,8,12]: await shot("impact%d"%n)
		await process_frame
	var director := root.get_node_or_null("GameManager/AudioDirector")
	if director:
		director.call("stop_all")
	world.queue_free()
	world=null
	for i in 55: await process_frame
	print("[capture] complete")
	quit()
