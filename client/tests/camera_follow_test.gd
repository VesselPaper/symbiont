extends SceneTree
## 快速转身/停步、高速下落、换房边界与震屏重置的可重复回归。
const Follow = preload("res://scripts/world/camera_follow.gd")
const HOME := Vector2(1800, 1100)
const TICK := 1.0 / 60.0

var player := CharacterBody2D.new()
var camera := Follow.new()
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error("[camera_follow] " + reason)

func _reset() -> void:
	player.position = HOME
	player.velocity = Vector2.ZERO
	camera._snap_to_target()

func _step(velocity: Vector2, delta: float) -> void:
	player.velocity = velocity
	player.position += velocity * delta
	camera._physics_process(delta)

func _sample_path(hz: int) -> Vector2:
	_reset()
	for speed in [235.0, -235.0, 0.0]:
		for _i in hz:
			_step(Vector2(speed, 0), 1.0 / hz)
	return camera.global_position

func _run() -> void:
	player.name = "FollowTarget"
	root.add_child(player)
	camera.target_path = NodePath("../FollowTarget")
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = 5000
	camera.limit_bottom = 5000
	camera.zoom = Vector2.ONE * 2.21
	root.add_child(camera)
	camera.set_physics_process(false)
	_reset()

	# 满速前瞻以后，一帧反向不能把前瞻直接从 +60 扔到 -60。
	for _i in 60:
		_step(Vector2(250, 0), TICK)
	var forward := camera._lead_x
	var before_turn := camera.global_position.x
	_step(Vector2(-250, 0), TICK)
	var next_lead := camera._lead_x
	_expect(forward > 42.0 and next_lead > 30.0, "变向前瞻没有平滑过零")
	_expect(absf(camera.global_position.x - before_turn) < 12.0, "变向首帧镜头跳动过大")
	for _i in 24:
		_step(Vector2(-250, 0), TICK)
	_expect(camera._lead_x < -45.0, "长时间反向后没有建立前瞻")
	for _i in 60:
		_step(Vector2.ZERO, TICK)
	_expect(absf(camera._lead_x) < 0.1 and absf(camera.position.x - player.position.x) < 0.3,
		"停步后前瞻没收干净")
	var hz30 := _sample_path(30)
	var hz120 := _sample_path(120)
	_expect(hz30.distance_to(hz120) < 0.4, "同一路径在不同帧率下没有回到相同构图")

	_reset()
	var initial_y := camera.position.y
	for i in 40:
		player.position.y = HOME.y - 104.0 * sin(PI * float(i) / 39.0)
		camera._physics_process(TICK)
	_expect(absf(camera.position.y - initial_y) < 0.1, "平地短跳推动了纵向相机")
	var fall_lag := 0.0
	for _i in 35:
		var prev_y := camera.position.y
		_step(Vector2(0, 600), TICK)
		_expect(camera.position.y >= prev_y, "深坑跟随出现反向抖动")
		fall_lag = maxf(fall_lag, player.position.y - camera.player_screen_offset - camera.position.y)
	_expect(fall_lag < 52.0, "高速坠落时镜头跟得太慢")

	camera.shake(9, 0.05)
	camera._update_shake(0.06)
	camera.shake(2, 0.08)
	_expect(is_equal_approx(camera._shake_strength, 2.0), "上次重震屏残留在下一次")
	camera.dip()
	camera._update_shake(TICK)
	camera._snap_to_target()
	_expect(camera.offset.is_zero_approx() and is_zero_approx(camera._lead_x), "切房后残留旧镜头偏移")

	camera.limit_left = 10
	camera.limit_top = 20
	camera.limit_right = 30
	camera.limit_bottom = 60
	camera._snap_to_target()
	_expect(camera.position.distance_to(Vector2(20,40)) < 0.01, "窄房应锁在房间中线")
	print("[camera_follow] lead_before=%.2f lead_after_turn=%.2f fall_lag=%.2f %s" % [
		forward, next_lead, fall_lag, "PASS" if failures == 0 else "FAIL"])
	quit(0 if failures == 0 else 1)

