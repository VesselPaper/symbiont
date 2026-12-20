extends SceneTree
## 验证实际房间节点、锁具、输入和双向渐隐。与玩家的存档目录隔离。
var failed := 0
var world
var hero
var total := 0
var locked := 0

func _initialize() -> void:
	OS.set_environment("SYMBIONT_NO_AUTOSAVE","1")
	OS.set_environment("SYMBIONT_NETWORK_OFF","1")
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failed += 1
		push_error(message)

func step(n: int) -> void:
	for i in n:
		await physics_frame

func _run() -> void:
	var gm = root.get_node("GameManager")
	gm.start_new_game()
	gm.set_flag("enter_from_well")
	change_scene_to_file("res://scenes/world/hollows.tscn")
	await scene_changed
	world = current_scene
	await step(12)
	check(world.hero.opening_cel=="well_fall" and world.hero._body.glow.energy==0,"坠落状态")
	await step(165)
	check(world.overlay.mode=="pact" and world.hero._input_locked,"契约等待")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	world.overlay._input(esc)
	check(world.overlay.mode=="pact","不可绕开契约")
	world.overlay.actions[1].pressed.emit()
	check(world.overlay.mode=="lost" and paused and not world.book.has("pact"),"拒绝后结束")
	world.overlay.actions[0].pressed.emit()
	await scene_changed
	check(current_scene.scene_file_path.ends_with("main.tscn") and not paused,"拒绝后返回菜单")
	gm.start_new_game()
	change_scene_to_file("res://scenes/world/hollows.tscn")
	await scene_changed
	world = current_scene
	hero = world.hero
	for id in world.Atlas.ROOMS:
		world.enter(id)
		await step(3)
		for item in world.stage.fixtures:
			if item.site.kind=="exit":
				check(item._is_house_door(),"仍然存在门型通路 "+id)
		for edge in world.stage.passages:
			if not edge.sealed: continue
			hero.position = edge.position - Vector2(edge.side*58,13.1)
			var key := "move_left" if edge.side<0 else "move_right"
			Input.action_press(key)
			await step(27)
			Input.action_release(key)
			locked+=1
			check(not world.travelling and absf(hero.position.x-edge.position.x)>24.0,"未锁住 "+id+" to "+edge.destination)
	for key in ["vision","vine","ram","bell","regulator","power","commission","tunnel","deep_fuse","sky_fuse","warden"]:
		world.book.set_mark(key)
	for id in world.Atlas.ROOMS:
		var plan = world.Atlas.make(id)
		for target in plan.exits:
			var exit_data: Dictionary = plan.exits[target]
			if exit_data.side==0: continue
			total+=1
			world.enter(id,"to_"+target)
			await step(3)
			check(not world.travelling,"出生回弹 "+id)
			var action := "move_left" if exit_data.side<0 else "move_right"
			Input.action_press(action)
			var moved := false
			for i in 62:
				await physics_frame
				if world.travelling:
					moved = true
					break
			Input.action_release(action)
			await step(40)
			check(moved and not world.travelling and world.book.room==target and world.book.entry=="to_"+id and hero.is_on_floor(),id+" 去 "+target+" 在 "+str(hero.position))
			check(world.hud.curtain.modulate.a<.01 and not hero._input_locked,"换景幕未收 "+id)
	print("[passages] ",total," directions, ",locked," gates ", "PASS" if failed==0 else "FAIL")
	quit(int(failed>0))
