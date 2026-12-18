extends SceneTree
## Use the actual HUD input and return buttons; all saves are test-only.
const MENU := "res://scenes/main/main.tscn"
const WORLD := "res://scenes/world/hollows.tscn"
var failures := 0
var transitions := 0
var gm
var save
var save_path := ""

func _initialize() -> void:
	OS.set_environment("SYMBIONT_NETWORK_OFF","1")
	OS.set_environment("SYMBIONT_NO_AUTOSAVE","1")
	scene_changed.connect(func(): transitions += 1)
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("[menu_return] "+label)

func _frames(n: int) -> void:
	for _i in n:
		await process_frame

func _await_scene(path: String) -> bool:
	for _i in 120:
		if is_instance_valid(current_scene) and current_scene.scene_file_path == path:
			await process_frame
			return true
		await process_frame
	_check(false,"scene did not arrive: "+path)
	return false

func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event, true)
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	root.push_input(release, true)

func _choose(overlay, label: String, mouse := false) -> bool:
	for button: Button in overlay.actions:
		if button.text != label:
			continue
		if mouse:
			var pos := button.get_global_rect().get_center()
			var motion := InputEventMouseMotion.new()
			motion.position = pos
			motion.global_position = pos
			root.push_input(motion, true)
			for pressed in [true,false]:
				var click := InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.position = pos
				click.global_position = pos
				click.pressed = pressed
				root.push_input(click, true)
		else:
			button.grab_focus()
			_key(KEY_K)
		return true
	_check(false,"button missing: "+label)
	return false

func _dialog() -> Variant:
	var overlay = current_scene.overlay
	_key(KEY_ESCAPE)
	_check(overlay.mode == "pause" and paused,"pause menu via Escape")
	_choose(overlay,"返回主菜单")
	_check(overlay.mode == "return","confirm screen via keyboard")
	return overlay

func _check_menu() -> void:
	_check(not paused and int(gm.state)==1,"main scene must be unpaused and in MAIN_MENU")
	var title := current_scene.get_node_or_null("MenuUI/Menu/Title") as Label
	_check(title != null and title.visible and title.text=="共生之缚","main title not visible")

func _run() -> void:
	gm = root.get_node("GameManager")
	save = root.get_node("SaveSystem")
	save._directory = "user://qa_menu_return_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(save._directory)
	save_path = save._directory + "/slot_0.json"
	gm.active_slot = 0
	gm.start_new_game()
	change_scene_to_file(WORLD)
	if not await _await_scene(WORLD):
		quit(1)
		return
	await _frames(15)

	var overlay = _dialog()
	_choose(overlay,"取消")
	_check(overlay.mode == "pause" and paused and current_scene.scene_file_path == WORLD,"cancel must preserve world")
	_choose(overlay,"返回主菜单")
	gm.journal.coins = 37
	gm.active_slot = -1
	_choose(overlay,"保存并返回")
	await _frames(3)
	_check(current_scene.scene_file_path == WORLD and paused and overlay.mode=="return" and not overlay.status.text.is_empty(),
		"save failure must stay on the confirmation screen")
	gm.active_slot = 0
	var before := transitions
	_choose(overlay,"保存并返回")
	_check(overlay.is_inside_tree() and current_scene.scene_file_path == WORLD,
		"scene must remain attached until keyboard input returns")
	_key(KEY_K)
	if not await _await_scene(MENU):
		quit(1)
		return
	_check_menu()
	_check(transitions-before==1,"save/return changed the scene more than once")
	var saved := FileAccess.get_file_as_string(save_path)
	_check(not saved.is_empty(),"save and return did not write the test slot")

	current_scene._on_continue_pressed()
	if not await _await_scene(WORLD):
		quit(1)
		return
	await _frames(15)
	_check(gm.journal.coins == 37,"continue did not load saved progress")
	gm.journal.coins = 99
	overlay = _dialog()
	before = transitions
	_choose(overlay,"不保存并返回",true)
	if not await _await_scene(MENU):
		quit(1)
		return
	_check_menu()
	_check(transitions-before==1,"mouse return changed the scene more than once")
	_check(FileAccess.get_file_as_string(save_path)==saved,"no-save return overwrote the slot")

	current_scene._on_continue_pressed()
	if not await _await_scene(WORLD):
		quit(1)
		return
	await _frames(15)
	overlay = current_scene.overlay
	overlay.ending()
	_choose(overlay,"返回主菜单")
	if not await _await_scene(MENU):
		quit(1)
		return
	_check_menu()
	_check(FileAccess.get_file_as_string(save_path)==saved,"ending return overwrote the slot")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var lit := 0
		for y in [0.18, 0.36, 0.54, 0.72, 0.86]:
			for x in [0.12, 0.28, 0.44, 0.60, 0.76, 0.88]:
				var pixel := image.get_pixel(int(image.get_width()*x), int(image.get_height()*y))
				if maxf(pixel.r, maxf(pixel.g, pixel.b)) > 0.07:
					lit += 1
		_check(lit >= 12,"main menu frame is black")
		print("[menu_return] rendered frame: %d/30 visible samples" % lit)
	print("[menu_return] keyboard=save mouse=no-save cancel=ok continue=ok ending=ok %s" % ("PASS" if failures==0 else "FAIL"))
	quit(0 if failures==0 else 1)

