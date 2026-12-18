extends SceneTree
## 实际落钟井：在 x=1280 用跃足跳上 y=497 的薄石台，不新增任何测试地形。
const SCENE := "res://scenes/world/hollows.tscn"

func _initialize() -> void:
	OS.set_environment("SYMBIONT_NETWORK_OFF","1")
	OS.set_environment("SYMBIONT_NO_AUTOSAVE","1")
	call_deferred("_run")

func _wait_frame() -> void:
	await process_frame

func _run() -> void:
	var world = load(SCENE).instantiate()
	root.add_child(world)
	var hero = world.get_node("Player")
	var camera = world.get_node("Camera")
	hero.position = Vector2(1280, 645)
	hero.velocity = Vector2.ZERO
	world.book.set_mark("graft")
	hero._input_locked = false
	world._snap()
	for _i in 36:
		await _wait_frame()
	var start_y: float = hero.position.y
	var start_camera_y: float = camera.global_position.y
	if not hero.is_on_floor():
		push_error("[camera_high_platform] 起点未站稳")
		quit(1)
		return

	var min_head := INF
	var rise_before_landing := 0.0
	var landed := false
	Input.action_press("traverse")
	for i in 106:
		await _wait_frame()
		if i == 4:
			Input.action_release("traverse")
		camera.force_update_scroll()
		var h: float = camera.get_viewport_rect().size.y
		var head_y: float = hero.global_position.y - 34.0
		var head_screen_y: float = h * 0.5 + (head_y - camera.get_screen_center_position().y) * camera.zoom.y
		if not hero.is_on_floor():
			min_head = minf(min_head, head_screen_y)
			rise_before_landing = maxf(rise_before_landing, start_camera_y - camera.global_position.y)
		elif i > 23 and hero.position.y < start_y - 135.0:
			landed = true
			break
	Input.action_release("traverse")
	var ok := landed and rise_before_landing > 40.0 and min_head >= 95.0
	print("[camera_high_platform] grounded_high=%s camera_rose_while_airborne=%.1f min_head=%.1f %s" % [
		landed, rise_before_landing, min_head, "PASS" if ok else "FAIL"])
	quit(0 if ok else 1)

