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

func _run() -> void:
	var gm = root.get_node("GameManager")
	root.get_node("SaveSystem")._directory = "user://qa_first_view"
	gm.start_new_game()
	gm.set_flag("enter_from_well")
	change_scene_to_file("res://scenes/world/hollows.tscn")
	await scene_changed
	world=current_scene
	hero=world.hero
	book=world.book
	await step(230)
	if world.overlay.mode!="pact":
		quit(1)
		return
	world.overlay.actions[0].pressed.emit()
	await step(143)
	Input.action_press("move_right")
	await step(39)
	await button("jump",26)
	await step(40)
	Input.action_release("move_right")
	book.set_mark("vision")
	book.set_mark("sword")
	book.set_mark("vine")
	hero.has_weapon=true
	world.hud.darkness=0
	await place("well",1920,216)
	await button("move_right",147)
	await step(16)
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
	await step(13)
	await place("village",174,601)
	await button("move_right",64)
	await step(41)
	await place("smithy",397,480)
	await button("move_right",20)
	await step(89)
	await place("shell",616,470)
	await step(128)
	await button("jump",20)
	await step(4)
	await button("attack",4)
	await step(38)
	await button("move_left",63)
	await step(17)
	await place("warden",732,522)
	await step(45)
	await button("move_right",23)
	for j in 3:
		await button("attack",3)
		await step(22)
	await step(35)
	await button("jump",25)
	await step(4)
	await button("attack",4)
	await step(38)
	hero.safety_timer=0
	hero._invincible_timer=0
	hero.take_damage(1,world.stage.boss)
	await step(51)
	hero._invincible_timer=0
	hero.take_damage(99,world.stage.boss)
	await step(67)
	var director := root.get_node_or_null("GameManager/AudioDirector")
	if director:
		director.call("stop_all")
	world.queue_free()
	world=null
	for i in 55: await process_frame
	print("[capture] complete")
	quit()
