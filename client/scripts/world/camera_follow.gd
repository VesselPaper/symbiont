extends Camera2D
## 水平速度前瞻与垂直安全带。跟随、构图和战斗偏移分开计算。
## 平地起跳不抽镜头；换房和复活使用 _snap_to_target() 对齐并清空旧偏移。

@export var target_path: NodePath          # 玩家节点
@export var follow_speed := 10.0           # 水平跟随速度（越大越跟手）
## 角色在屏幕中的基准位置（世界 px，正值=中线下方）：越大角色越靠下。
## 28 时角色屏幕 y≈420（720 高的 58%），是试玩要求的“中间偏下”。
## M4-62 人物放大（zoom 从 1.714 涨到 2.143）后，世界 px 的偏移在屏幕上也被放大，
## 于是把 56 收到 28 —— 屏幕上的构图仍然在中线下方，跟以前一致。
@export var player_screen_offset := 28.0
@export var look_ahead := 60.0             # 水平前瞻最大距离（按速度比例取）
@export var vertical_speed := 9.0          # 着地回正 / 空中下跟速度
## 空中向上安全带：必须大于一次正常跳跃（≈104px），否则平地跳仍会推镜头。
@export var vertical_deadzone := 128.0
## 空中向下安全带：下落超过这个距离镜头就跟着下去，别让低处平台卡在画面外。
@export var air_down_deadzone := 28.0
## 比例按实际视口算，避免高倍镜头只盯角色原点、头盔先出画。
@export_range(0.08, 0.30, 0.01) var upper_soft_line := 0.16
@export_range(0.03, 0.20, 0.01) var upper_hard_line := 0.08
@export var head_clearance := 34.0
@export var rise_look_time := 0.14
@export var rise_prediction_gravity := 1850.0 # 与玩家重力同量级；预测只用于镜头，不改物理
@export var lead_response := 7.0         # 和移动速度分开缓动，短促转向不把镜头甩过去
@export var stop_speed := 12.0            # 小幅移动或碰撞残速不生成前瞻
@export var ground_tolerance := 1.5       # 忽略地面上的亚像素起伏，不改变既有构图
@export var landing_settle_time := 0.05   # 稳定接地后再换回地面跟随，避免一帧接地就抽动
@export var fall_preview := 18.0          # 高速下坠时提前收窄向下安全带
@export var fall_look_time := 0.075       # 看向即将到达的下方，不等角色滑到屏幕底部
@export var landing_blend_time := 0.14    # 接地后平滑接管镜头速度
@export var landing_pan_speed := 340.0    # 高台落地时限制单帧拉动
@export var snap_x := 480.0                # 水平差超过该值直接吸附（复活/传送）
@export var snap_y := 120.0                # 复活起身时垂直差超过该值直接吸附

var _target: Node2D
var _lead_x := 0.0
var _grounded_time := 0.0
var _was_grounded := false
var _air_anchor_y := 0.0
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
	# 相机初始对准：把角色放在屏幕中线下方 player_screen_offset 处（下半屏，地面可见）
	if _target != null:
		_snap_to_target()
	make_current()

func _physics_process(delta: float) -> void:
	if _target == null:
		return
	# 瞬移/复活：水平差距太大就不平滑，直接吸附到角色，避免镜头从旧位置慢慢飘。
	# 垂直只在复活起身期间吸附；普通下落不吸附，否则高速坠落时镜头会突然跳一下。
	var dx := absf(_target.global_position.x - global_position.x)
	var dy := absf(_target.global_position.y - global_position.y)
	var revive_left = _target.get("_revive_timer")
	var reviving := revive_left != null and float(revive_left) > 0.0
	if dx > snap_x or (reviving and dy > snap_y):
		_snap_to_target()
		return
	var velocity := Vector2.ZERO
	var grounded := false
	if _target is CharacterBody2D:
		var body := _target as CharacterBody2D
		velocity = body.velocity
		grounded = body.is_on_floor()

	# 先缓动前瞻，再跟随目标；停步时自然收回，快速变向不会反复甩动。
	var motion_x := signf(velocity.x) * maxf(absf(velocity.x) - stop_speed, 0.0)
	var desired_lead := clampf(motion_x * 0.24, -look_ahead, look_ahead)
	_lead_x = lerpf(_lead_x, desired_lead, _weight(lead_response, delta))
	var target_x := _target.global_position.x + _lead_x
	var current := global_position
	current.x = lerpf(current.x, target_x, _weight(follow_speed, delta))

	current.y = _follow_vertical(current.y, _target.global_position.y - player_screen_offset, velocity.y, grounded, delta)
	global_position = current
	_clamp_to_limits()
	_update_shake(delta)

## 在空中用起跳时的构图作为基准；只有真正低于起跳线，才预看深处。
func _follow_vertical(current_y: float, target_y: float, velocity_y: float, grounded: bool, delta: float) -> float:
	if not grounded and _was_grounded:
		_air_anchor_y = current_y
	_was_grounded = grounded
	var blend_end := landing_settle_time + maxf(landing_blend_time, 0.001)
	_grounded_time = minf(_grounded_time + delta, blend_end) if grounded else 0.0
	if grounded:
		# 落地改用新地面构图，给脚线锁定几帧时间。从小速度开始，避免高台落地一下抽过去。
		if _grounded_time <= landing_settle_time or absf(target_y - current_y) <= ground_tolerance:
			return current_y
		var blend := smoothstep(landing_settle_time, blend_end, _grounded_time)
		var rate := vertical_speed * (1.35 if target_y > current_y else 1.0)
		var step := (target_y - current_y) * _weight(rate * blend, delta)
		var max_step := landing_pan_speed * blend * delta
		return current_y + clampf(step, -max_step, max_step)

	# 上方双区：预计头顶碰到软线就开始跟；真正越过硬线时只补必要的位移。
	# 预测最多到本段跳跃的顶点，避免把平地短跳按匀速外推成高跳。
	var visible_height := get_viewport_rect().size.y / maxf(zoom.y, 0.001)
	var head_y := target_y + player_screen_offset - head_clearance
	var hard_line := minf(upper_hard_line, upper_soft_line)
	var hard_ceiling := head_y + visible_height * (0.5 - hard_line)
	var correction_from_head := head_y + visible_height * (0.5 - upper_soft_line)
	var soft_ceiling := minf(target_y + vertical_deadzone, correction_from_head)
	var up_speed := maxf(-velocity_y, 0.0)
	var gravity := maxf(rise_prediction_gravity, 1.0)
	var time := minf(rise_look_time, up_speed / gravity)
	var projected_rise := maxf(up_speed * time - 0.5 * gravity * time * time, 0.0)
	soft_ceiling -= projected_rise
	if soft_ceiling < current_y:
		var ascent := smoothstep(45.0, 300.0, up_speed)
		var rise_rate := vertical_speed * (1.25 + 0.5 * ascent)
		var eased := lerpf(current_y, soft_ceiling, _weight(rise_rate, delta))
		return minf(eased, hard_ceiling)

	var drop := smoothstep(10.0, 48.0, target_y - _air_anchor_y)
	var speed_factor := smoothstep(160.0, 540.0, velocity_y)
	var descent := drop * speed_factor
	var down_margin := maxf(air_down_deadzone - fall_preview * descent, 0.0)
	var look_down := clampf(velocity_y * fall_look_time, 0.0, 48.0) * descent
	var down_goal := target_y + look_down - down_margin
	if down_goal > current_y:
		return lerpf(current_y, down_goal, _weight(vertical_speed * (1.35 + 0.45 * descent), delta))
	return current_y

static func _weight(rate: float, delta: float) -> float:
	return 1.0 - exp(-maxf(rate, 0.0) * delta)

## 命中震屏：只在 offset 上抖，不改跟随目标 / 不暂停场景；
## 调用方传强度和时长，默认给普通横砍一个短促的 3.6px / 0.12s。
func shake(strength: float = 3.6, duration: float = 0.12) -> void:
	_shake_strength = maxf(_shake_strength, strength)
	_shake_duration = maxf(_shake_duration, duration)
	_shake_time = maxf(_shake_time, duration)

func _update_shake(delta: float) -> void:
	if _dip_time > 0.0:
		# 下劈命中时的轻微下压：先猛地沉一下再回弹，比纯抖动更像"砸下去"
		_dip_time = maxf(_dip_time - delta, 0.0)
		var k := _dip_time / maxf(_dip_duration, 0.001)
		_dip_offset = _dip_amount * sin(k * PI) if k > 0.0 else 0.0
	else:
		_dip_offset = 0.0

	if _shake_time <= 0.0:
		offset = Vector2(0, _dip_offset)
		return
	_shake_time = maxf(_shake_time - delta, 0.0)
	var fade := _shake_time / maxf(_shake_duration, 0.001)
	offset = Vector2(
		randf_range(-1.0, 1.0),
		randf_range(-0.7, 0.7)
	) * _shake_strength * fade + Vector2(0, _dip_offset)
	if _shake_time <= 0.0:
		offset = Vector2(0, _dip_offset)
		_shake_strength = 0.0
		_shake_duration = 0.0

## 镜头下压（下劈命中用）：只动 offset，不影响跟随目标
func dip(amount: float = 6.0, duration: float = 0.16) -> void:
	_dip_amount = amount
	_dip_duration = duration
	_dip_time = duration

func _snap_to_target() -> void:
	_lead_x = 0.0
	_grounded_time = 0.0
	_was_grounded = false
	_shake_time = 0.0
	_shake_duration = 0.0
	_shake_strength = 0.0
	_dip_time = 0.0
	_dip_offset = 0.0
	offset = Vector2.ZERO
	global_position = _target.global_position + Vector2(0, -player_screen_offset)
	_clamp_to_limits()
	_air_anchor_y = global_position.y

## 限制相机中心不超出 limit（考虑 zoom：half = 视口/2 ÷ zoom）
func _clamp_to_limits() -> void:
	var half_w := (get_viewport_rect().size.x / 2.0) / zoom.x
	var half_h := (get_viewport_rect().size.y / 2.0) / zoom.y
	var l := limit_left + half_w
	var r := limit_right - half_w
	var t := limit_top + half_h
	var b := limit_bottom - half_h
	# 视口比房间还宽/高时，锁到中线；不能把反转后的范围当成可移动范围。
	global_position.x = clampf(global_position.x, l, r) if l <= r else (l + r) * 0.5
	global_position.y = clampf(global_position.y, t, b) if t <= b else (t + b) * 0.5
