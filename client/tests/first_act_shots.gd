extends SceneTree
## 在真实渲染器中截取代表性的落点，不接触玩家存档。
var out := OS.get_environment("SYMBIONT_SHOTS")
var world

func _initialize() -> void:
	OS.set_environment("SYMBIONT_NO_AUTOSAVE","1")
	OS.set_environment("SYMBIONT_NETWORK_OFF","1")
	call_deferred("_run")

func shot(label: String) -> void:
	for step in 32:await process_frame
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
	current_scene._settings()
	await shot("options")
	current_scene._slots()
	await shot("slots")
	current_scene._guide()
	await shot("guide")
	change_scene_to_file("res://scenes/world/hollows.tscn")
	await scene_changed
	world = current_scene
	world.book.set_mark("vision")
	world.book.set_mark("sword")
	world.hero.has_weapon = true
	world.hud.darkness = 0
	for s in [["well",1100,660],["pool",770,733],["shell",668,470],["village",308,601],["smithy",434,480],["junction",1333,578],["warden",793,522],["gallery",189,798],["well",1986,216],["well",139,660]]:
		if s[0] == "pool":world.book.set_mark("vine")
		if s[0] == "village":world.book.set_mark("ram")
		world.enter(s[0])
		world.hero.position = Vector2(s[1],s[2]-13)
		world.hero.safety_timer = 24
		world.hud.location_time = 0
		world._snap()
		for n in 11: await physics_frame
		await shot(s[0]+str(s[1]))
	world.enter("chapel")
	world.hero.position=Vector2(920,519)
	world._snap()
	world.book.set_mark("name_cut")
	world.activate(world.stage.plan.site("chapel_record"))
	await shot("letter")
	world.overlay.close()
	world.enter("shed")
	world.hero.position=Vector2(877,567)
	world._snap()
	await shot("shed")
	world.enter("village")
	world.activate(world.stage.plan.site("village_fire"))
	await shot("hearth")
	world.overlay.close()
	world.story._mechanic()
	for n in 83:await process_frame
	await shot("engineer")
	world.overlay.close()
	world.book.coins=124
	world.book.tonics=3
	world.book.ore=2
	world.book.set_mark("shift_well")
	world.overlay.shop()
	await shot("shop")
	world.overlay.close()
	world.overlay.pack()
	await shot("pack")
	world.overlay.show_letters()
	await shot("letters")
	world.overlay.close()
	world.overlay.pause_page()
	await shot("pause")
	world.overlay.ending()
	await shot("end")
	world.overlay.close()
	var director := root.get_node_or_null("GameManager/AudioDirector")
	if director:
		director.call("stop_all")
	world.queue_free()
	world=null
	for i in 55: await process_frame
	print("[capture] complete")
	quit()
