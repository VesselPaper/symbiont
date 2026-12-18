extends SceneTree
## 紧锁惯性镜头回归：日常水平紧锁、冲刺限幅滞后、跳跃纵向限幅、震屏清理、切房吸附、窄房居中。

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

	# 日常跑动：水平只留很小的滞后，镜头紧锁主角。
	for _i in 60:
		_step(Vector2(250, 0), TICK)
	var lag_x: float = player.position.x - camera.global_position.x
	_expect(lag_x > 2.0 and lag_x < 20.0, "日常跑动应紧锁主角，水平滞后过大或超前（%.2f）" % lag_x)
	for _i in 60:
		_step(Vector2.ZERO, TICK)
	var stopped_lag: float = absf(player.position.x - camera.global_position.x)
	_expect(stopped_lag < 0.5, "停步后镜头没有回到主角身上（%.2f）" % stopped_lag)

	# 冲刺：镜头放慢跟随并限制最大滞后，结束后快速收回。
	_reset()
	var seen_lag := 0.0
	for _i in 30:
		_step(Vector2(500, 0), TICK)
		seen_lag = maxf(seen_lag, player.position.x - camera.global_position.x)
	_expect(seen_lag > 15.0 and seen_lag <= camera.dash_max_lag + 0.01,
		"冲刺惯性既要有感知又要限幅（最大滞后 %.2f）" % seen_lag)
	for _i in 40:
		_step(Vector2.ZERO, TICK)
	var dash_lag_after: float = absf(player.position.x - camera.global_position.x)
	_expect(dash_lag_after < 1.0, "冲刺结束后镜头没有回到主角身上（%.2f）" % dash_lag_after)

	# 跳跃上升：纵向跟随时保留轻微惯性，但滞后不超过 jump_max_lag。
	_reset()
	var max_y_lag := 0.0
	var before_y: float = camera.global_position.y
	for i in 20:
		var vy: float = -400.0 + 1850.0 * TICK * float(i)
		_step(Vector2(0, vy), TICK)
		var target_y: float = player.position.y - camera.player_screen_offset
		max_y_lag = maxf(max_y_lag, absf(camera.global_position.y - target_y))
	_expect(camera.global_position.y < before_y, "起跳上升时镜头应跟着主角往上走")
	_expect(max_y_lag > 5.0 and max_y_lag <= camera.jump_max_lag + 0.01,
		"跳跃纵向惯性既要有感知又要限幅（最大偏差 %.2f）" % max_y_lag)

	# 下落：继续跟住主角，纵向偏差同样受限。
	var max_down_lag := 0.0
	for i in 20:
		var vy_down: float = 200.0 + 1850.0 * TICK * float(i)
		_step(Vector2(0, vy_down), TICK)
		var target_y2: float = player.position.y - camera.player_screen_offset
		max_down_lag = maxf(max_down_lag, absf(camera.global_position.y - target_y2))
	_expect(max_down_lag <= camera.jump_max_lag + 0.01,
		"下落时镜头限幅失效（最大偏差 %.2f）" % max_down_lag)

	# 震屏：重震屏结束后不能残留到下一次。
	camera.shake(9, 0.05)
	camera._update_shake(0.06)
	_expect(is_zero_approx(camera._shake_strength), "重震屏结束后力度没有归零")
	camera.shake(2, 0.08)
	_expect(is_equal_approx(camera._shake_strength, 2.0), "上次重震屏残留在下一次")
	# 震屏、下压和冲刺惯性在切房吸附时都要清掉。
	camera.dip()
	camera._update_shake(TICK)
	_reset()
	_expect(camera.offset.is_zero_approx() and is_zero_approx(camera._shake_time) \
		and is_zero_approx(camera._dash_inertia_timer), "切房后残留旧镜头偏移")

	# 视口比房间宽时锁在房间中线。
	camera.limit_left = 10
	camera.limit_top = 20
	camera.limit_right = 30
	camera.limit_bottom = 60
	camera._snap_to_target()
	_expect(camera.position.distance_to(Vector2(20, 40)) < 0.01, "窄房应锁在房间中线")

	print("[camera_follow] lock_lag=%.2f dash_lag=%.2f jump_lag=%.2f %s" % [
		lag_x, seen_lag, max_y_lag, "PASS" if failures == 0 else "FAIL"])
	quit(0 if failures == 0 else 1)
