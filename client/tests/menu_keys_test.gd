extends SceneTree
## 菜单方向：方向键之外，A/D/W/S 也能移动焦点。
const MAIN := "res://scenes/main/main.tscn"
var failed := 0
var save

func _initialize() -> void:
	OS.set_environment("SYMBIONT_NETWORK_OFF", "1")
	OS.set_environment("SYMBIONT_NO_AUTOSAVE", "1")
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failed += 1
		push_error("[menu_keys] " + message)

func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	root.push_input(release, true)

func _text() -> String:
	var b := root.gui_get_focus_owner() as Button
	return b.text if b != null else "<none>"

func _press(code: Key) -> void:
	_key(code)
	await process_frame

func _run() -> void:
	var bindings := {"ui_left": KEY_A, "ui_right": KEY_D, "ui_up": KEY_W, "ui_down": KEY_S}
	var arrows := {"ui_left": KEY_LEFT, "ui_right": KEY_RIGHT, "ui_up": KEY_UP, "ui_down": KEY_DOWN}
	for action in bindings:
		var wasd := false
		var arrow := false
		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				if event.physical_keycode == bindings[action] or event.keycode == bindings[action]:
					wasd = true
				if event.physical_keycode == arrows[action] or event.keycode == arrows[action]:
					arrow = true
		_check(wasd, action + " 没有 WASD 绑定")
		_check(arrow, action + " 的方向键绑定丢了")

	save = root.get_node("SaveSystem")
	save._directory = "user://qa_menu_keys_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(save._directory)
	change_scene_to_file(MAIN)
	for _i in 30:
		await process_frame
	_check(current_scene != null and current_scene.scene_file_path == MAIN, "主菜单没进来")
	var start := _text()
	_check(start == "开始新游戏", "空存档时焦点应在新游戏，实际 " + start)

	await _press(KEY_S)
	_check(_text() == "存档管理", "S 没往下走，停在 " + _text())
	await _press(KEY_W)
	_check(_text() == start, "W 没回到上一项，停在 " + _text())
	for _i in 3:
		await _press(KEY_S)
	_check(_text() == "井下手册", "三次 S 应到井下手册，实际 " + _text())
	await _press(KEY_D)
	_check(_text() == "退出", "D 没往右走到退出，实际 " + _text())
	await _press(KEY_A)
	_check(_text() == "井下手册", "A 没往左回到井下手册，实际 " + _text())
	await _press(KEY_W)
	_check(_text() == "画面和声音", "W 没回到画面和声音，实际 " + _text())

	print("[menu_keys] %s" % ("PASS" if failed == 0 else "FAIL"))
	quit(0 if failed == 0 else 1)
