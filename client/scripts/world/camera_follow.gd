extends Camera2D
## 2D 摄像机跟随：日常视角紧锁主角，跳跃与冲刺阶段保留轻微惯性缓冲。

@export var target_path: NodePath          # 玩家节点
@export var follow_speed := 24.0           # 常规水平锁定速度
@export var dash_follow_speed := 9.0       # 冲刺期间水平惯性速度
@export var dash_max_lag := 26.0           # 冲刺惯性最大水平滞后
@export var player_screen_offset := 24.0   # 角色基准纵偏，保持主体居中略偏下
@export var look_ahead := 0.0              # 常规移动不做大幅前瞻，锁定主角
@export var vertical_speed := 22.0         # 着地纵轴锁定速度
@export var air_up_speed := 10.5           # 起跳上升轻微纵向惯性速度
@export var air_down_speed := 13.5         # 下落轻微纵向惯性速度
@export var jump_max_lag := 24.0           # 跳跃惯性最大纵向滞后
@export var snap_x := 480.0                # 水平差超过该值直接吸附
@export var snap_y := 120.0                # 复活起身垂直差超过该值直接吸附

var _target: Node2D
var _dash_inertia_timer := 0.0
var _shake_time := 0.0
var _shake_duration := 0.0
var _shake_strength := 0.0
var _dip_time := 0.0
var _dip_duration := 0.16
var _dip_amount := 0.0
var _dip_offset := 0.0

func _ready() -> void:
	add_to_group("camera")
	if target_path != NodePath(""):
		_target = get_node_or_null(target_path) as Node2D
	if _target != null:
		_snap_to_target()
	make_current()

func _physics_process(delta: float) -> void:
	if _target == null:
		return
	var dx := absf(_target.global_position.x - global_position.x)
	var dy := absf(_target.global_position.y - global_position.y)
	var revive_left = _target.get("_revive_timer")
	var reviving := revive_left != null and float(revive_left) > 0.0
	if dx > snap_x or (reviving and dy > snap_y):
		_snap_to_target()
		return

	var vx := 0.0
	var vy := 0.0
	var grounded := true
	if _target is CharacterBody2D:
		var body := _target as CharacterBody2D
		vx = body.velocity.x
		vy = body.velocity.y
		grounded = body.is_on_floor()

	var dashing := false
	var trav = _target.get("traversal")
	if trav != null and float(trav.left) > 0.0:
		dashing = true
	elif absf(vx) > 360.0:
		dashing = true
	if dashing:
		_dash_inertia_timer = 0.18
	else:
		_dash_inertia_timer = maxf(0.0, _dash_inertia_timer - delta)

	# 水平：日常紧锁主角，冲刺及其收尾短暂切换为柔和惯性并限制最大滞后量。
	var lead_x := clampf(vx * 0.12, -look_ahead, look_ahead) if look_ahead > 0.0 else 0.0
	var target_x := _target.global_position.x + lead_x
	var x_rate := dash_follow_speed if _dash_inertia_timer > 0.0 else follow_speed
	global_position.x = lerpf(global_position.x, target_x, 1.0 - exp(-x_rate * delta))
	if _dash_inertia_timer > 0.0:
		global_position.x = clampf(global_position.x, target_x - dash_max_lag, target_x + dash_max_lag)

	# 垂直：着地紧锁主角，跳跃离地时保留轻微纵向惯性并限制滞后幅度。
	var target_y := _target.global_position.y - player_screen_offset
	var y_rate := vertical_speed
	if not grounded:
		y_rate = air_down_speed if vy > 0.0 else air_up_speed
	global_position.y = lerpf(global_position.y, target_y, 1.0 - exp(-y_rate * delta))
	if not grounded:
		global_position.y = clampf(global_position.y, target_y - jump_max_lag, target_y + jump_max_lag)

	_clamp_to_limits()
	_update_shake(delta)

## 命中震屏：只在 offset 上抖，不改跟随目标 / 不暂停场景
func shake(strength: float = 3.6, duration: float = 0.12) -> void:
	if is_inside_tree() and get_tree().root.has_node("Settings") and get_tree().root.get_node("Settings").reduced_motion: return
	_shake_strength = maxf(_shake_strength, strength)
	_shake_duration = maxf(_shake_duration, duration)
	_shake_time = maxf(_shake_time, duration)

func _update_shake(delta: float) -> void:
	if _dip_time > 0.0:
		_dip_time = maxf(_dip_time - delta, 0.0)
		var k := _dip_time / maxf(_dip_duration, 0.001)
		_dip_offset = _dip_amount * sin(k * PI) if k > 0.0 else 0.0
	else:
		_dip_offset = 0.0

	if _shake_time <= 0.0:
		offset = Vector2(0, _dip_offset)
		_shake_strength = 0.0
		_shake_duration = 0.0
		return
	_shake_time = maxf(_shake_time - delta, 0.0)
	var fade := _shake_time / maxf(_shake_duration, 0.001)
	var beat := (_shake_duration-_shake_time)*79.0
	offset=Vector2(sin(beat+.5),-.61*sin(beat*1.43+.85))*_shake_strength*fade*fade+Vector2(0,_dip_offset)
	if _shake_time <= 0.0:
		offset = Vector2(0, _dip_offset)
		_shake_strength = 0.0
		_shake_duration = 0.0

## 镜头下压：只动 offset，不影响跟随目标
func dip(amount: float = 6.0, duration: float = 0.16) -> void:
	if is_inside_tree() and get_tree().root.has_node("Settings") and get_tree().root.get_node("Settings").reduced_motion: return
	_dip_amount = amount
	_dip_duration = duration
	_dip_time = duration

func _snap_to_target() -> void:
	_dash_inertia_timer = 0.0
	_shake_time = 0.0
	_shake_duration = 0.0
	_shake_strength = 0.0
	_dip_time = 0.0
	_dip_offset = 0.0
	offset = Vector2.ZERO
	global_position = _target.global_position + Vector2(0, -player_screen_offset)
	_clamp_to_limits()

## 限制相机中心不超出 limit
func _clamp_to_limits() -> void:
	var half_w := (get_viewport_rect().size.x / 2.0) / zoom.x
	var half_h := (get_viewport_rect().size.y / 2.0) / zoom.y
	var l := limit_left + half_w
	var r := limit_right - half_w
	var t := limit_top + half_h
	var b := limit_bottom - half_h
	# 视口比房间还宽/高时锁到中线，不能把反转后的范围当成可移动范围。
	global_position.x = clampf(global_position.x, l, r) if l <= r else (l + r) * 0.5
	global_position.y = clampf(global_position.y, t, b) if t <= b else (t + b) * 0.5
