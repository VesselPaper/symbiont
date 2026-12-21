extends SceneTree
## 引擎 Movie Maker 用的第一幕动作采样。独立存档，按物理帧输入，跨段时直接布置拍摄位置。
var world
var hero
var book

func _initialize() -> void:
	OS.set_environment("SYMBIONT_NO_AUTOSAVE","1")
	OS.set_environment("SYMBIONT_NETWORK_OFF","1")
	call_deferred("_run")

func step(frames: int) -> void:
	for i in frames: await physics_frame

func button(action: String,frames: int) -> void:
	Input.action_press(action)
	await step(frames)
	Input.action_release(action)

func place(room: String,x: int,y: int) -> void:
	world.enter(room)
	hero.position=Vector2(x,y-13)
	hero.safety_timer=8
	hero._facing=1
	world.hud.location_time=0
	world.hud.message_time=0
	world._snap()
	await step(4)

func _run()->void:
	var prefs=root.get_node("Settings")
	prefs.fullscreen=false
	prefs.apply_display()
	root.size=Vector2i(1280,720)
	var gm=root.get_node("GameManager")
	root.get_node("SaveSystem")._directory="user://qa_focus_reel"
	gm.start_new_game()
	change_scene_to_file("res://scenes/world/hollows.tscn")
	await scene_changed
	world=current_scene
	hero=world.hero
	book=world.book
	var ui=world.overlay
	await place("well",147,660)
	await step(58)
	await button("move_right",45)
	await step(14)
	for id in ["pact","vision","sword","vine"]:book.set_mark(id)
	hero.has_weapon=true
	world.hud.darkness=0.
	await place("gallery",673,548)
	await step(36)
	for i in 2:
		Input.action_press("move_up")
		await button("attack",5)
		Input.action_release("move_up")
		await step(49)
	await button("jump",21)
	Input.action_press("move_up")
	await button("attack",4)
	Input.action_release("move_up")
	await step(52)
	await place("well",1094,660)
	await step(49)
	await button("attack",4)
	await step(20)
	await button("attack",4)
	await step(45)
	await place("pool",730,733)
	Input.action_press("move_right")
	await step(14)
	await button("jump",25)
	await step(18)
	await button("jump",24)
	await step(22)
	await button("jump",26)
	await step(17)
	Input.action_release("move_right")
	await step(28)
	for mark in ["ram","commission","shift_well","name_cut","request"]:book.set_mark(mark)
	await place("village",194,601)
	await button("move_right",20)
	await step(20)
	world.story._keeper()
	await step(127)
	ui.close()
	await step(18)
	ui.tasks()
	await step(66)
	ui.actions[2].grab_focus()
	await step(65)
	ui.actions[1].grab_focus()
	await step(31)
	ui.actions[1].pressed.emit()
	await step(59)
	ui.close()
	await step(70)
	book.tracked="main"
	await place("cistern",239,477)
	await step(46)
	world.activate(world.stage.plan.site("west"))
	await step(64)
	await place("cistern",801,747)
	await step(110)
	await place("cistern",1653,452)
	await step(34)
	world.activate(world.stage.plan.site("east"))
	await step(66)
	await place("cistern",1694,745)
	await step(34)
	world.activate(world.stage.plan.site("part"))
	await step(208)
	await button("move_left",28)
	for id in ["well","pool","gallery","shell","village","cistern","smithy","chapel"]:
		book.visited[id]=true
		var plan=world.Atlas.make(id)
		for slab in plan.surfaces:
			var r:Rect2=slab.box
			if r.position.y<=5 or r.position.y>plan.size.y:continue
			for x in range(int(r.position.x)+21,int(r.end.x),97):
				book.trail.explore(plan,Vector2(x,r.position.y-14),false)
	ui.map_page()
	await step(168)
	ui.view.fit()
	await step(72)
	ui.close()
	await step(23)
	ui.pause_page()
	await step(50)
	ui.settings()
	await step(54)
	ui.page.get_node("Keyboard").pressed.emit()
	await step(72)
	ui.page.get_node("KeyBindings").cells.attack.pressed.emit()
	await step(74)
	ui.page.get_node("KeyBindings")._capture(KEY_ESCAPE)
	await step(37)
	ui.close()
	await place("shell",561,470)
	await step(110)
	await button("jump",18)
	await button("attack",4)
	await step(61)
	await button("move_left",39)
	await step(50)
	var cover=world.hud.curtain
	world.create_tween().tween_property(cover,"modulate:a",1.,.73)
	await step(58)
	var director:=root.get_node_or_null("GameManager/AudioDirector")
	if director:director.stop_all()
	world.queue_free()
	for i in 10:await process_frame
	print("[capture] complete")
	quit()
