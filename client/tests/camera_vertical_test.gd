extends SceneTree
## 纵向镜头的状态回归；实际平地跳、复活和房间切换仍走原有场景用例。
const Follow = preload("res://scripts/world/camera_follow.gd")
const DT := 1.0 / 60.0
const BASE_Y := 550.0

var camera := Follow.new()
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("[camera_vertical] " + label)

func _reset() -> float:
	camera._air_anchor_y = BASE_Y
	camera._was_grounded = true
	camera._grounded_time = camera.landing_settle_time + camera.landing_blend_time
	return BASE_Y

## 真正的画面保护条件以头顶投影量化，而不是只看 Camera2D 的 y 有没有动。
func _upper_framing() -> void:
	var y := _reset()
	var h := camera.get_viewport_rect().size.y
	var z := camera.zoom.y
	var soft_delta := h * (0.5 - camera.upper_soft_line) / z + camera.player_screen_offset - camera.head_clearance
	var near_soft := BASE_Y - soft_delta + 12.0
	var predicted := camera._follow_vertical(y, near_soft, -360.0, false, DT)
	_check(predicted < y - 2.0, "上跳需在头部越过软线前启动镜头")

	# 一段跳接二段跳，比较普通镜头和窄视野镜头。
	for zoom_value in [2.21, 2.57]:
		camera.zoom = Vector2.ONE * zoom_value
		y = _reset()
		var height := BASE_Y
		var velocity := -619.0
		var min_head := h
		for i in 45:
			if i == 15:
				velocity = -545.0
			height += velocity * DT
			velocity += 1850.0 * DT
			y = camera._follow_vertical(y, height, velocity, false, DT)
			var head_y := height + camera.player_screen_offset - camera.head_clearance
			min_head = minf(min_head, h * 0.5 + (head_y - y) * zoom_value)
		_check(min_head >= h * camera.upper_hard_line - 0.5, "二段跳期间头顶越过硬线")
		print("[camera_upper] zoom=%.2f closest_head=%.1f px" % [zoom_value, min_head])

		# 极端单帧跃迁也不能只靠缓动慢慢追进画面。
		y = _reset()
		var burst := BASE_Y - 245.0
		y = camera._follow_vertical(y, burst, -730.0, false, DT)
		var crest: float = h * 0.5 + (burst + camera.player_screen_offset - camera.head_clearance - y) * zoom_value
		_check(crest >= h * camera.upper_hard_line - 0.5, "硬线没阻止一帧出画")
	camera.zoom = Vector2.ONE * z

func _run() -> void:
	root.add_child(camera)
	camera.set_physics_process(false)
	camera.zoom = Vector2.ONE * 2.21
	camera.player_screen_offset = 34
	camera.vertical_deadzone = 113
	var y := _reset()

	# 普通跳完整往返：顶点、下落末段都不切换构图。
	for i in 49:
		var phase := PI * float(i) / 48.0
		y = camera._follow_vertical(y, BASE_Y - 104.0 * sin(phase), -410.0 * cos(phase), false, DT)
	_check(absf(y - BASE_Y) < 0.1, "平地跳时镜头不能上下抽动")

	# 从平地跳上较高台面：接地不能一帧拉过去，半秒左右要恢复脚下视野。
	y = _reset()
	var ledge := BASE_Y - 86.0
	y = camera._follow_vertical(y, ledge, 40.0, false, DT)
	var max_step := 0.0
	var first_step := 0.0
	for i in 36:
		var prev := y
		y = camera._follow_vertical(y, ledge, 0.0, true, DT)
		var step := prev - y
		if i < 5:
			first_step = maxf(first_step, step)
		max_step = maxf(max_step, step)
		_check(step >= -0.001, "高台落地回正不得反向过冲")
	var ledge_error := absf(y - ledge)
	_check(first_step < 3.0 and max_step < 6.0 and ledge_error < 3.0, "高台落地要渐进跟随并及时回正")

	# 一次明显的高升仍会跟住角色，空中顶点保持，不抢回镜头。
	y = _reset()
	for i in 36:
		y = camera._follow_vertical(y, BASE_Y - float(i) * 5.0, -300.0, false, DT)
	_check(BASE_Y - y > 42.0, "角色向上跨出安全区时镜头未跟上")
	var at_apex := y
	for _i in 10:
		y = camera._follow_vertical(y, BASE_Y - 175.0, 0.0, false, DT)
		_check(y <= at_apex + 0.01, "顶点出现反向回拉")

	# 深落差：先看到脚下，跟随不逆向，落地不会因预看来回抽动。
	y = _reset()
	var fall_lag := 0.0
	var fall_target := BASE_Y
	for i in 35:
		fall_target += 10.0
		var prev := y
		y = camera._follow_vertical(y, fall_target, 600.0, false, DT)
		if i > 7:
			fall_lag = maxf(fall_lag, fall_target - y)
		_check(y >= prev, "下坠中出现反向镜头移动")
	_check(fall_lag < 29.0, "下坠时脚下视野打开过慢")
	for _i in 36:
		y = camera._follow_vertical(y, fall_target, 0.0, true, DT)
	_check(absf(y - fall_target) < 3.0, "深坑着地后的构图没回稳")
	_upper_framing()
	print("[camera_vertical] ledge_first=%.2f ledge_max=%.2f ledge_error=%.2f fall_lag=%.2f %s" % [
		first_step, max_step, ledge_error, fall_lag, "PASS" if failures == 0 else "FAIL"])
	quit(0 if failures == 0 else 1)

