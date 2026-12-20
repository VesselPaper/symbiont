extends CharacterBody2D

const ArtUtil = preload("res://components/art_util.gd")
## 主角逻辑统一在物理步执行。输入队列、帧时间、空间检测和持剑绘制分别管理。
const Impact = preload("res://scripts/expedition/impact.gd")
var brush:=preload("res://scripts/player/blade_glint.gd").new()
const Stroke = preload("res://scripts/player/stroke.gd")
const Controls = preload("res://scripts/player/controls.gd")
const Timeline = preload("res://scripts/player/timeline.gd")
const Contacts = preload("res://scripts/player/contacts.gd")
const HeroBody = preload("res://scripts/player/hero_body.gd")
const JumpAnim = preload("res://scripts/player/jump_anim.gd")
var controls := Controls.new()
var timeline := Timeline.new()
var contacts := Contacts.new()
var jump_anim := JumpAnim.new()

# ---- 水平移动 ----
const RUN_SPEED := 250.0        # 最大跑速 px/s
const WALK_MIN_SPEED := 12.0
const RUN_MIN_SPEED := 190.0

# ---- 垂直移动（检查器里可调；手感是原来的固定跳高，不随按键长短变）----
const CHARACTER_HEIGHT := 57.0    # 角色视觉身高，原 38 的 1.5 倍，脚底仍对齐碰撞盒底边 +13
@export_group("跳跃手感")
@export var jump_velocity := -619.0      # 起跳初速 px/s，负值向上
@export var air_jump_velocity := -545.0  # 蒸汽靴二段跳初速，略低于一段
@export var gravity := 1850.0            # 上升和下落共用的重力 px/s²
@export var max_fall_speed := 780.0      # 最大下落速度 px/s
@export var coyote_time := 0.10          # 走出平台后仍可起跳的容错秒数
@export var jump_buffer_time := 0.15     # 落地前按跳的输入缓冲秒数
@export_group("跳跃动画")
@export var apex_threshold := 80.0       # |竖直速度| 小于它算到最高点 px/s（动画分段用）
@export var jump_start_time := 0.08      # 起跳段时长（0.06 到 0.10）
@export var jump_apex_time := 0.10       # 最高点段时长（0.08 到 0.12）
@export var jump_land_time := 0.15       # 落地段时长（0.10 到 0.16）
@export var jump_rise_fps := 15.0        # 上升段循环的正常帧率
@export var jump_fall_fps := 10.0        # 下落段循环的正常帧率
@export var jump_anim_min_speed := 0.8   # 循环段最慢倍率
@export var jump_anim_max_speed := 1.3   # 循环段最快倍率

# ---- 攻击 ----
const ATTACK_DAMAGE := 5
const ATTACK_COOLDOWN := 0.25
const ATTACK_ACTIVE_TIME := 0.154   # 判定框单次启用时长（一次挥砍只命中一次）
const SIDE_HITBOX_OFFSET := Vector2(32, -14)  # 横砍判定框：64宽×56高（4×角色宽16 × 2×角色高28），从头顶上方到身前（面朝右时 x:0→64, y:-42→+14）
const SIDE_HITBOX_SIZE_DEFAULT := Vector2(64, 56)  # 第一段横劈的判定框尺寸；二三段会换
const POGO_HITBOX_OFFSET := Vector2(32, 14)   # 下砍判定框：64宽×28高（前方4×宽16 × 下方1×高28），面朝右时 x:0→64, y:0→28
const POGO_BOUNCE_VELOCITY := -650.0 # 命中实体后的向上反弹初速（≈83px 高，可调）
const POGO_RETRIGGER_COOLDOWN := 0.1 # 反弹后可再次下砍的最小间隔（支持多段踩跳）
const POGO_END_LAG := 0.2        # 下砍结束后的后摇：期间按 J 不触发攻击（防落地瞬间秒横砍）
## 0.34 秒 ≈ 一次下劈动作的长度，玩家读得出"这一刀挥完了才能接下一刀"。
const AIR_ATTACK_RECOVERY := 0.34

## 命中瞬间双方各停一拍，给刀“砍进去了”的顿挫；只停玩家物理，不改全局时间。
const HITSTOP_SIDE := 0.035
const HITSTOP_POGO := 0.079
## 小怪被横砍推开的初速；按 knockback_weight 反比缩放，大怪推得少。
const ENEMY_KNOCKBACK_SPEED := 420.0
## 玩家反作用力 = 基础 + 每点重量；怪越大，玩家被推得越远。
const PLAYER_RECOIL_BASE := 150.0
const PLAYER_RECOIL_PER_WEIGHT := 45.0
const PLAYER_RECOIL_MAX := 620.0
const RECOIL_TIME := 0.16
const RECOIL_FRICTION := 900.0

# ---- 生命 / 受击 ----
const MAX_HP := 5
const INVINCIBLE_TIME := 0.5    # 受击无敌时长（期间闪烁表现）
const KNOCKBACK_HORIZONTAL := 260.0
const KNOCKBACK_UPWARD := -220.0

# ---- 动画时长（表现层，不影响手感数值）----
const ATTACK_ANIM_TIME := 0.42  # 一次挥砍的完整动作时长（预备、出手、回身）
const HURT_ANIM_TIME := 0.25    # 受击缩身时长
const DEATH_ANIM_TIME := 1.15
const DEATH_DISSOLVE_TIME := 0.94  # 先倒地，眼光熄灭后连头盔一起化雾
const REVIVE_ANIM_TIME := 0.4   # 复活起身时长
const INTRO_LAND_TIME := 0.62
const WEAPON_FLASH_TIME := 0.35 # 刚捡到剑时的亮一下
const SLASH_ARC_RADIUS := 48.0
const SLASH_DOWN_RADIUS := 34.0

# 三段各有自己的弧线、前冲、判定框与收招节奏；最短间隔仍按 ATTACK_COOLDOWN 卡，
const COMBO_MAX := 3
const COMBO_WINDOW := 0.5          # 本段动作结束后这么久内再按 J，接下一段
const COMBO_STAGE_TIME := [0.42, 0.40, 0.55]      # 本段动作总时长
const COMBO_STAGE_LUNGE := [90.0, 56.0, 150.0]    # 本段起手补的前冲
const COMBO_STAGE_HITBOX := [
	{"offset": Vector2(32, -14), "size": Vector2(64, 56)},       # 横劈：身前一片
	{"offset": Vector2(30, -20), "size": Vector2(58, 64)},       # 上撩：偏上一点
	{"offset": Vector2(42, -12), "size": Vector2(84, 40)},       # 前刺：更远更窄
]
const COMBO_STAGE_PITCH := [1.00, 1.14, 0.82]    # 挥砍音高，第三段更沉

# 处理办法：跑着砍保留冲量、换一套更贴地的动作；站着砍把脚钉住再抬手。
# 中间的“慢慢走”按停砍处理，不然会一边滑半步一边挥刀。
const RUN_SLASH_SPEED := 70.0        # 超过这个水平速度算“跑着砍”
const RUN_SLASH_LUNGE := 90.0        # 跑砍起手补一点前冲，位移和动作连起来
const RUN_SLASH_ROOT_TIME := 0.18    # 站砍时把脚钉住的时长
const RUN_SLASH_ROOT_FRICTION := 2200.0
const RUN_SLASH_ARC_ROT := -0.42     # 跑砍的刀弧压低向前扫，和站砍的横向弧分开

var hp := MAX_HP
var travel_guard := false
var traversal
var display_only := false
var has_weapon := false                    # M1-10：是否已拾取铁剑；没武器时按 J 静默无效
var has_steam_boots := false               # 第一幕的蒸汽靴提供水平冲刺
var _air_jumps_left := 0                   # 落地重置；每离地最多再跳一次
var _facing := 1                            # 1 面朝右，-1 面朝左
var _attack_dir := 1                        # 攻击锁定朝向：出手那一刻固定，攻击中按反方向键不改判定方向
var _is_dead := false
var _coyote_timer := 0.0
var _pogo_active := false
var _pogo_end_lag_timer := 0.0  # 下砍后摇计时
var _attack_cooldown_timer := 0.0
var _attack_active_timer := 0.0
## 空中攻击后摇剩余（落地清零）
var _air_attack_recovery := 0.0
var _hit_this_swing: Array[Node2D] = []     # 本次挥砍已命中的目标，防止同一判定框重复扣血
var _invincible_timer := 0.0
var safety_timer := 0.0  # 过门和冲刺的保护时间，不触发受击闪烁
var _hitstop_timer := 0.0       # 命中顿帧：期间玩家不移动，给打击反馈留出阅读时间
var _recoil_timer := 0.0        # 攻击反作用力期间不响应移动输入，避免一帧就被拉回
var _input_locked := false      # 对话期间锁输入：不能移动/跳跃/攻击/下砍（见 _on_dialogue_*）
var _spawn_point := Vector2.ZERO
## 这个量改成给整个身体加一点后仰，保留"打出力气"的读感。
var _intro_land_timer := 0.0
var opening_cel := ""
var opening_age := 0.0
const WAKE_SECONDS:=4.16

func opening_pose(clip: String) -> void:
	opening_cel = clip
	opening_age = 0
	_body.glow.energy = 0.0 if clip != "" else 0.5
	if not clip.is_empty():
		_body.pose(clip,0.0,velocity,0.0,false)

## 倾斜类的量已经拿掉 —— 角色本体不允许旋转。
var _attack_anim_timer := 0.0   # 挥砍动作剩余时间（表现，不影响 0.12s 判定）
var _attack_anim_total := ATTACK_ANIM_TIME  # 本次动作的总时长，用来算动画进度（三段各不同）
enum AttackAnimation { SIDE, DOWN, AIR }
const SIDE_ATTACK_SHEETS := ["attack_side", "attack_rise", "attack_thrust"]
var _attack_anim_kind := AttackAnimation.SIDE
var _attack_running := false    # 本次横砍是不是跑着砍（决定动作和是否保留冲量）
var _attack_root_timer := 0.0   # 站砍时把脚钉住的剩余时间
var _pogo_kick_timer := 0.0     # 下劈命中后的"腿弹开"余韵
var _combo_step := 0            # 当前是第几段（0 起）；窗口过期就回到 0
var _combo_window := 0.0        # 连招窗口剩余时间
var _side_hitbox_size := SIDE_HITBOX_SIZE_DEFAULT
var _side_hitbox_offset := SIDE_HITBOX_OFFSET
var _rest_timer := 0.0          # 篝火休息：坐姿剩余时间（期间压扁身体、停止动画覆盖）
var _rest_total := 0.0          # 本次休息的总时长，用来分段：放剑 / 坐 / 起身
var _hurt_timer := 0.0          # 受击缩身剩余时间
var _death_timer := 0.0         # 化雾/等复活剩余时间，走完才复活
var _revive_timer := 0.0        # 复活起身剩余时间
var _weapon_flash_timer := 0.0  # 捡剑亮光
var _land_impact_vy := 0.0       # 落地那一帧保留的冲击速度，供扬尘/落地声使用
var _step_timer := 0.0           # 石面脚步的间隔
var _was_on_floor := false
var _dust: CPUParticles2D       # 落地扬尘
var _spark: CPUParticles2D      # 命中火花
var _impact_ring: Line2D        # 命中扩散环
var _impact_tween: Tween
var _faction := ""               # 第二层阵营：engineer / heretic
var _faction_visual: Node2D      # 阵营标记跟随披风后缘，保持手脚的圆形剪影
var _slash_glow: Line2D         # 横砍外层柔光
var _trail_started := false
var _sparks: Node2D
var _slash_core: Line2D         # 横砍内层白芯
var _slash_down_glow: Line2D    # 下劈外层柔光
var _slash_down_core: Line2D    # 下劈内层白芯

@onready var _body := $Body as HeroBody
@onready var _slash: Line2D = $Body/SlashArc
@onready var _slash_down: Line2D = $Body/SlashDown
@onready var _shadow: Node2D = $Shadow
@onready var _hitbox_side: Area2D = $HitboxSide
@onready var _hitbox_down: Area2D = $HitboxDown

func _ready() -> void:
	# 出生点取场景摆放位置：死亡重生回这里
	_spawn_point = global_position
	# 铁剑跨层/跨实例保留；否则进第二、三层或复活后手里是空的
	if GameManager.has_weapon:
		has_weapon = true
	if GameManager.has_steam_boots:
		has_steam_boots = true
	var side_shape := _hitbox_side.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if side_shape != null and side_shape.shape != null:
		side_shape.shape = side_shape.shape.duplicate()
		_side_hitbox_size = (side_shape.shape as RectangleShape2D).size
	_slash.position = Vector2(8, -6)
	_slash.width = 13.0
	_slash.default_color = Color(0.94, 1.0, 1.0, 0.95)
	_slash.points = _make_arc(Vector2.ZERO, SLASH_ARC_RADIUS, 12.0, -1.65, 1.0, 12)
	_slash_down.position = Vector2(5, 8)
	_slash_down.width = 6.5
	_slash_down.default_color = Color(0.94, 1.0, 1.0, 0.9)
	_slash_down.points = _make_arc(Vector2.ZERO, SLASH_DOWN_RADIUS, 9.0, 0.15, 2.95, 10)
	_build_slash_layers()
	_build_fx()
	_apply_jump_settings()
	# 献祭后会长出寄生组织；先连信号，再按当前献祭数恢复（读档/重生不丢）
	var gm := get_node_or_null("/root/GameManager")
	if traversal == null and gm != null and int(gm.get("sacrifice_count")) > 0:
		var saved_faction := str(gm.get("faction"))
		if saved_faction == "engineer" or saved_faction == "heretic":
			apply_faction(saved_faction)
	# 对话开始锁输入、整段播完解锁（对话期间角色不能操作）
	EventBus.dialogue_started.connect(_on_dialogue_started)
	EventBus.dialogue_finished.connect(_on_dialogue_finished)
	EventBus.item_picked.connect(_on_item_picked)

func _physics_process(delta: float) -> void:
	if display_only:
		_update_visual_anim(delta)
		return
	safety_timer = maxf(0,safety_timer-delta)
	_update_invincibility(delta)
	var locked := _input_locked or _is_dead or _revive_timer > 0.0 or _hurt_timer > 0.0
	if locked:
		controls.clear()
	else:
		controls.sample(delta,has_weapon,jump_buffer_time)
	if _hitstop_timer > 0:
		_hitstop_timer = maxf(0,_hitstop_timer-delta)
		return
	_update_anim_timers(delta)
	_update_attack_state(delta)
	_recoil_timer = maxf(_recoil_timer-delta,0)
	_coyote_timer = coyote_time if is_on_floor() else maxf(0,_coyote_timer-delta)
	if is_on_floor():
		_air_jumps_left = int(has_steam_boots)
	var previous_y := global_position.y
	var speed_y := velocity.y
	if locked:
		if _input_locked:
			velocity.x = 0
		else:
			velocity.x = move_toward(velocity.x,0,RECOIL_FRICTION*delta)
		_apply_gravity(delta)
		move_and_slide()
	elif traversal != null and traversal.step(self,delta):
		controls.jump = 0
		if traversal.left > 0:
			_cancel_attack()
	else:
		if not is_zero_approx(controls.axis):
			_facing = 1 if controls.axis > 0 else -1
		_handle_jump()
		_try_start_attack()
		_apply_horizontal_movement(delta)
		_apply_gravity(delta)
		move_and_slide()
	_update_hitbox_pose()
	if not locked:
		_resolve_contact(maxf(0,global_position.y-previous_y))
	if is_on_floor() and not _was_on_floor:
		_land_impact_vy = maxf(0,speed_y)
	_update_landing_dust()
	_update_footsteps(delta)
	_update_visual_anim(delta)

func _apply_horizontal_movement(delta: float) -> void:
	if _recoil_timer > 0:
		velocity.x = move_toward(velocity.x,0,RECOIL_FRICTION*delta)
	elif _attack_root_timer > 0:
		velocity.x = move_toward(velocity.x,0,RUN_SLASH_ROOT_FRICTION*delta)
	else:
		velocity.x = controls.horizontal(velocity.x,is_on_floor(),delta,RUN_SPEED)

func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)

func _handle_jump() -> void:
	if controls.jump <= 0 or _pogo_active:
		return
	if _coyote_timer > 0:
		controls.jump = 0
		_coyote_timer = 0
		velocity.y = jump_velocity
		_air_jumps_left = int(has_steam_boots)
		jump_anim.begin_jump()
		GameManager.play_sfx("jump",-3)
	elif try_air_jump():
		controls.jump = 0

## 把检查器里的跳跃动画参数交给状态机（每段时长与循环帧率）。
func _apply_jump_settings() -> void:
	jump_anim.start_time = jump_start_time
	jump_anim.apex_time = jump_apex_time
	jump_anim.land_time = jump_land_time
	jump_anim.rise_fps = jump_rise_fps
	jump_anim.fall_fps = jump_fall_fps
	jump_anim.apex_threshold = apex_threshold
	jump_anim.max_rise_speed = absf(jump_velocity)
	jump_anim.min_speed_scale = jump_anim_min_speed
	jump_anim.max_speed_scale = jump_anim_max_speed

## 每物理帧在移动分量算完后喂给跳跃状态机：只读落地、竖直速度、撞顶、水平输入。
func _update_jump_anim(delta: float) -> void:
	_apply_jump_settings()
	jump_anim.update(delta, is_on_floor(), velocity.y, is_on_ceiling(), not is_zero_approx(controls.axis))

func _try_start_attack() -> void:
	if not has_weapon or controls.strike <= 0 or _pogo_active:
		return
	if maxf(_attack_cooldown_timer,maxf(_pogo_end_lag_timer,_air_attack_recovery)) > 0:
		return
	controls.strike = 0
	if not is_on_floor() or velocity.y < 0:
		_start_pogo()
		_air_attack_recovery = AIR_ATTACK_RECOVERY
	elif controls.down:
		_start_down_slash()
	else:
		_start_side_slash(_combo_advance())

func _resolve_contact(drop: float) -> void:
	var air := _pogo_active
	if not air and _attack_active_timer <= 0:
		return
	var age := _attack_anim_total-_attack_anim_timer
	if age >= (Timeline.AIR_STARTUP if air else Timeline.STARTUP):
		var area := _hitbox_side if _attack_anim_kind == AttackAnimation.SIDE else _hitbox_down
		for body in contacts.targets(self,area,drop,air):
			if air:
				_pogo_bounce_on(body)
				return
			_apply_hit(body)
	if air and (is_on_floor() or is_on_wall()):
		_end_pogo()

func _cancel_attack() -> void:
	_pogo_active = false
	_attack_active_timer = 0
	_attack_anim_timer = 0
	_attack_root_timer = 0
	_combo_window = 0
	_combo_step = 0
	_pogo_kick_timer = 0
	_attack_running = false
	_hit_this_swing.clear()
	_hide_slash_layers()

func reset_motion() -> void:
	_end_rest_pose()
	if traversal:
		traversal.reset(self)
	_cancel_attack()
	controls.clear()
	timeline.reset()
	jump_anim.reset()
	velocity = Vector2.ZERO
	_attack_cooldown_timer = 0
	_air_attack_recovery = 0
	_pogo_end_lag_timer = 0
	_hitstop_timer = 0
	_hurt_timer = 0
	_recoil_timer = 0
	_invincible_timer = 0
	_coyote_timer = 0
	_intro_land_timer = 0
	_was_on_floor = false
	_body.visible = true
	_body.reset_pose()
	_body.pose("idle",0,velocity,0,has_weapon)

func _on_dialogue_started(_dialogue_id: String) -> void:
	_cancel_attack()
	controls.clear()
	_input_locked = true

func _on_dialogue_finished(_dialogue_id: String) -> void:
	_input_locked = false

func _on_item_picked(item_id: String, _count: int) -> void:
	if item_id == "iron_sword":
		has_weapon = true
		GameManager.has_weapon = true
		# 拾取时闪一下，随后攻击状态可以播放出剑帧。
		_weapon_flash_timer = WEAPON_FLASH_TIME
	elif item_id == "steam_boots":
		has_steam_boots = true
		GameManager.has_steam_boots = true

func _update_anim_timers(delta: float) -> void:
	_attack_anim_timer = maxf(_attack_anim_timer - delta, 0.0)
	_attack_root_timer = maxf(_attack_root_timer - delta, 0.0)
	_pogo_kick_timer = maxf(_pogo_kick_timer - delta, 0.0)
	_hurt_timer = maxf(_hurt_timer - delta, 0.0)
	_weapon_flash_timer = maxf(_weapon_flash_timer - delta, 0.0)
	_revive_timer = maxf(_revive_timer - delta, 0.0)
	# 空中后摇一旦落地就立刻解除：地上一帧都不该多等
	if _air_attack_recovery > 0.0:
		_air_attack_recovery = 0.0 if is_on_floor() else maxf(_air_attack_recovery - delta, 0.0)
	if _death_timer > 0.0:
		_death_timer -= delta
		if _death_timer <= 0.0:
			_death_timer = 0.0
			_respawn()

# ---- 水平移动 ----

func _build_slash_layers() -> void:
	_body.add_child(brush)
	brush.name="Brush"
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1.0,1.0,1.0,1.0))
	gradient.set_color(1, Color(0.68,0.91,1.0,0.0))
	gradient.add_point(0.48,Color.WHITE)
	gradient.add_point(0.84,Color(0.84,0.97,1,0.9))
	_slash.gradient = gradient
	_slash.width_curve = _make_width_curve(0.02, 1.0, 0.02)
	_slash_down.gradient = gradient
	_slash_down.width_curve = _make_width_curve(0.12, 0.9, 0.10)

	_slash_glow = Line2D.new()
	_slash_glow.name = "SlashGlow"
	_slash_glow.width = 27.0
	_slash_glow.default_color = Color(0.46, 0.78, 1.0, 0.46)
	_slash_glow.antialiased = true
	_slash_glow.points = _slash.points
	_slash_glow.position = _slash.position
	_slash_glow.z_index = -1
	_slash_glow.visible = false
	_body.add_child(_slash_glow)
	_body.move_child(_slash_glow, _slash.get_index())

	_slash_core = Line2D.new()
	_slash_core.name = "SlashCore"
	_slash_core.width = 2.4
	_slash_core.default_color = Color(1.0, 1.0, 1.0, 1.0)
	_slash_core.antialiased = true
	_slash_core.points = _slash.points
	_slash_core.position = _slash.position
	_slash_core.z_index = 1
	_slash_core.visible = false
	_body.add_child(_slash_core)

	_sparks = preload("res://components/slash_sparks.gd").new()
	_sparks.name = "SlashSparks"
	_sparks.z_index = 2
	_body.add_child(_sparks)

	_slash_down_glow = Line2D.new()
	_slash_down_glow.name = "SlashDownGlow"
	_slash_down_glow.width = 17.0
	_slash_down_glow.default_color = Color(0.50, 0.80, 1.0, 0.42)
	_slash_down_glow.antialiased = true
	_slash_down_glow.points = _slash_down.points
	_slash_down_glow.position = _slash_down.position
	_slash_down_glow.z_index = -1
	_slash_down_glow.visible = false
	_body.add_child(_slash_down_glow)
	_body.move_child(_slash_down_glow, _slash_down.get_index())

	_slash_down_core = Line2D.new()
	_slash_down_core.name = "SlashDownCore"
	_slash_down_core.width = 2.0
	_slash_down_core.default_color = Color(1.0, 1.0, 1.0, 0.95)
	_slash_down_core.antialiased = true
	_slash_down_core.points = _slash_down.points
	_slash_down_core.position = _slash_down.position
	_slash_down_core.z_index = 1
	_slash_down_core.visible = false
	_body.add_child(_slash_down_core)
	for layer in [_slash_core,_slash_glow,_slash_down_core,_slash_down_glow,_slash_down]:
		layer.width_curve = _make_width_curve(0,1,0)
		layer.gradient = gradient

func _make_width_curve(start: float, peak: float, end: float) -> Curve:
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, start))
	curve.add_point(Vector2(0.35, peak))
	curve.add_point(Vector2(0.62, 0.72 * peak))
	curve.add_point(Vector2(1.0, end))
	return curve

func _set_side_slash(visible_now: bool, alpha: float) -> void:
	_slash.visible = visible_now
	_slash_glow.visible = visible_now
	_slash_core.visible = visible_now
	_slash.modulate = Color(.56,.86,1,alpha*.095)
	_slash_glow.modulate = Color(1, 1, 1, alpha * .084)
	_slash_core.modulate = Color(1, 1, 1, alpha*.66)

func _set_down_slash(visible_now: bool, alpha: float) -> void:
	_slash_down.visible = visible_now
	_slash_down_glow.visible = visible_now
	_slash_down_core.visible = visible_now
	_slash_down.modulate = Color(.56,.86,1,alpha*.095)
	_slash_down_glow.modulate = Color(1, 1, 1, alpha * .091)
	_slash_down_core.modulate = Color(1, 1, 1, alpha*.54)

func _hide_slash_layers() -> void:
	brush.hide()
	_set_side_slash(false, 0.0)
	_set_down_slash(false, 0.0)

func _update_visual_anim(delta: float) -> void:
	_update_contact_shadow()
	_hide_slash_layers()
	_update_jump_anim(delta)
	var state := timeline.travel(is_on_floor(),velocity,delta,RUN_MIN_SPEED)
	var phase := 0.0
	if jump_anim.active():
		state = jump_anim.clip()
		phase = jump_anim.phase01()
	var color := Color.WHITE
	var facing := _attack_dir if _attack_anim_timer>0 or _pogo_active else _facing
	_body.scale = Vector2(facing,1)
	var combat := false
	if opening_cel != "":
		opening_age += delta
		state = opening_cel
		match opening_cel:
			"well_fall": phase = fposmod(opening_age*1.59,1.0)
			"well_impact": phase = minf(1.0,opening_age/0.49)
			"well_breath": phase = fposmod(opening_age/1.85,1.0)
			"well_wake":
				phase = minf(1.0,opening_age/WAKE_SECONDS)
				_body.glow.energy = smoothstep(.08,.27,phase)*0.55
	elif _death_timer > 0:
		var fade := clampf((DEATH_ANIM_TIME-_death_timer)/DEATH_DISSOLVE_TIME,0,1)
		color.a = 1-smoothstep(0.78,1,fade)
		state = "collapse"
		phase = fade
	elif _revive_timer > 0:
		color.a = 1-_revive_timer/REVIVE_ANIM_TIME
		phase = color.a
		state = "jump_land"
	elif _intro_land_timer > 0:
		_intro_land_timer = maxf(0,_intro_land_timer-delta)
		phase = 1-_intro_land_timer/INTRO_LAND_TIME
		state = "jump_land"
	elif _rest_timer > 0:
		_rest_timer = maxf(0,_rest_timer-delta)
		if absf(controls.axis)>0.1 or not is_on_floor() or _attack_anim_timer>0 or _rest_timer<=0:
			_end_rest_pose()
		else:
			var settle := smoothstep(0.0,0.35,minf(_rest_timer,_rest_total-_rest_timer))
			state = "rest"
			phase = settle
	elif _show_combat_pose(delta):
		combat = true
		if _hurt_timer > 0:
			color = color.lerp(Color("ff8177"),_hurt_timer/HURT_ANIM_TIME)
	elif traversal != null and traversal.left > 0:
		state = "dash"
		phase = 1.0-traversal.left/traversal.DURATION
	if _weapon_flash_timer>0:
		color = color.lerp(Color(1.5,1.6,1.4),_weapon_flash_timer/WEAPON_FLASH_TIME)
	_body.modulate = color
	if not combat:
		_body.pose(state,phase,velocity,delta,has_weapon)
	if is_instance_valid(_faction_visual):
		_faction_visual.position = _body.marker("charm")

func _show_combat_pose(delta := 0.0) -> bool:
	if _is_dead or _revive_timer>0 or _intro_land_timer>0:
		return false
	if _hurt_timer>0:
		_body.pose("hurt",1-_hurt_timer/HURT_ANIM_TIME,velocity,delta,has_weapon)
		return true
	if _attack_anim_timer<=0 and not _pogo_active:
		return false
	var age := _attack_anim_total-_attack_anim_timer
	var air := _attack_anim_kind == AttackAnimation.AIR
	if air and not _pogo_active and is_on_floor():
		# 保留逻辑后摇，触地的那一帧就开始用脚踩地、披风回落的画面。
		return false
	var side := _attack_anim_kind == AttackAnimation.SIDE
	var key: String = SIDE_ATTACK_SHEETS[_combo_step] if side else "attack_air" if air else "attack_down"
	var index := Timeline.strike_phase(age,_attack_anim_total,ATTACK_ACTIVE_TIME,air,_pogo_active,_hitstop_timer>0)
	_body.pose(key,index,velocity,delta,true,_attack_running and side)
	var peak := Timeline.AIR_STRIKE if air else Timeline.STRIKE
	var alpha := smoothstep(peak-1.0,peak,index)*(1-smoothstep(peak+0.42,peak+1.0,index))
	if air and _pogo_active:
		alpha = maxf(alpha * (1.0-smoothstep(.08,.22,age)), .29*smoothstep(.14,.21,age))
	if alpha>0.001:
		var layers := [_slash,_slash_glow,_slash_core] if side else [_slash_down,_slash_down_glow,_slash_down_core]
		Stroke.draw(layers,key,index-peak,_attack_running and side)
		brush.paint(key,index-peak,_attack_running and side,alpha)
		if not _trail_started and index >= peak-0.04:
			_trail_started = true
			_burst(_slash if side else _slash_down)
	if side:
		_set_side_slash(alpha>0,alpha)
	else:
		_set_down_slash(alpha>0,alpha)
	return true

func _update_contact_shadow() -> void:
	if _shadow == null:
		return
	if _death_timer > 0.0 or _is_dead:
		_shadow.visible = false
		return
	var from := global_position + Vector2(0.0, 2.0)
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, 220.0), 1)
	query.exclude = [get_rid()]
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		_shadow.visible = false
		return
	var ground_y := float(hit.position.y)
	var drop := maxf(ground_y - (global_position.y + 12.0), 0.0)
	var k := clampf(1.0 - drop / 150.0, 0.18, 1.0)
	_shadow.visible = true
	_shadow.global_position = Vector2(global_position.x, ground_y + 1.0)
	_shadow.scale = Vector2(k, k)
	_shadow.modulate = Color(1, 1, 1, 0.45 + 0.55 * k)

func apply_faction(faction: String) -> void:
	if faction != "engineer" and faction != "heretic":
		return
	if _faction == faction and _faction_visual != null:
		return
	_faction = faction
	if _faction_visual != null and is_instance_valid(_faction_visual):
		_faction_visual.queue_free()
	_faction_visual = Node2D.new()
	_faction_visual.name = "FactionVisual"
	_faction_visual.show_behind_parent = true
	_faction_visual.scale = Vector2.ONE * HeroBody.ART_SCALE
	_body.add_child(_faction_visual)
	# 小挂坠悬在披风下沿，随布料起落，保留短肢轮廓。
	var cord := Line2D.new()
	cord.points = PackedVector2Array([Vector2(.35,-.34),Vector2(-.62,1.33)])
	cord.width = .32
	cord.default_color = Color("8d704d")
	_faction_visual.add_child(cord)
	var mark := Polygon2D.new()
	mark.polygon = PackedVector2Array([Vector2(0,-1),Vector2(.78,0),Vector2(0,1),Vector2(-.78,0)])
	mark.position = cord.points[1]
	mark.color = Color("ffc36a") if faction=="engineer" else Color("d493ff")
	_faction_visual.add_child(mark)
	_faction_visual.position = _body.marker("charm")

func get_faction() -> String:
	return _faction

func _spawn_hit_spark(pos: Vector2, strength: float = 3.6, duration: float = 0.12) -> void:
	if _spark == null:
		return
	_spark.global_position = pos
	_spark.restart()
	_spark.emitting = true
	_spawn_impact_ring(pos)
	_shake_camera(strength, duration)

func _spawn_impact_ring(pos: Vector2) -> void:
	if _impact_ring == null:
		return
	if _impact_tween != null and _impact_tween.is_valid():
		_impact_tween.kill()
	_impact_ring.top_level = true
	_impact_ring.global_position = pos
	_impact_ring.visible = true
	_impact_ring.scale = Vector2(0.35, 0.35)
	_impact_ring.modulate = Color(1, 1, 1, 0.48)
	_impact_tween = create_tween().set_parallel()
	_impact_tween.tween_property(_impact_ring, "scale", Vector2(1.9, 1.9), 0.16)
	_impact_tween.tween_property(_impact_ring, "modulate:a", 0.0, 0.18)
	_impact_tween.chain().tween_callback(_hide_impact_ring)

func _hide_impact_ring() -> void:
	if _impact_ring != null:
		_impact_ring.visible = false

func _shake_camera(strength: float = 3.6, duration: float = 0.12) -> void:
	var camera := get_tree().get_first_node_in_group("camera")
	if camera != null and camera.has_method("shake"):
		camera.call("shake", strength, duration)

func _update_landing_dust() -> void:
	var on_floor := is_on_floor()
	if on_floor and not _was_on_floor:
		# 轻落脚只给一点低频，重落地才扬尘 + 更响的石面撞击
		if _land_impact_vy > 180.0:
			GameManager.play_sfx("land", -4.0 if _land_impact_vy > 480.0 else -8.0,
				1.0 + minf(_land_impact_vy / 900.0, 0.12))
		if _land_impact_vy > 260.0 and _dust != null:
			_dust.global_position = global_position + Vector2(0, 13)
			_dust.restart()
			_dust.emitting = true
		_land_impact_vy = 0.0
	_was_on_floor = on_floor

func _update_footsteps(delta: float) -> void:
	if _input_locked or _is_dead or _revive_timer > 0.0 or not is_on_floor() or absf(velocity.x) < WALK_MIN_SPEED:
		_step_timer = 0.0
		return
	_step_timer -= delta
	if _step_timer <= 0.0:
		GameManager.play_sfx("step", -13.0)
		_step_timer = clampf(50.0 / maxf(absf(velocity.x), 20.0), 0.18, 0.55)

func _build_fx() -> void:
	var fx := Node2D.new()
	fx.name = "Fx"
	fx.z_index = 1
	add_child(fx)
	_dust = _make_burst(Color(0.36, 0.39, 0.39, 0.65), 10, 0.45, 34.0, 170.0, -30.0, 0.5, 1.6)
	_dust.name = "LandingDust"
	fx.add_child(_dust)
	_spark = _make_burst(Color(0.80, 0.95, 1.0, 0.95), 20, 0.30, 150.0, 190.0, 160.0, 0.35, 1.3)
	_spark.name = "HitSpark"
	var spark_mat := CanvasItemMaterial.new()
	spark_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_spark.material = spark_mat
	fx.add_child(_spark)

	# 命中环：一圈细白线从命中点扩散，不和火花抢同一块像素
	_impact_ring = Line2D.new()
	_impact_ring.name = "HitRing"
	_impact_ring.width = .86
	_impact_ring.default_color = Color(0.82, 0.96, 1.0, 0.9)
	_impact_ring.antialiased = true
	var ring_points := PackedVector2Array()
	for i in range(20):
		var angle := TAU * float(i) / 20.0
		ring_points.append(Vector2(cos(angle), sin(angle)) * 15.0)
	_impact_ring.points = ring_points
	_impact_ring.z_index = 2
	_impact_ring.visible = false
	var ring_mat := CanvasItemMaterial.new()
	ring_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_impact_ring.material = ring_mat
	fx.add_child(_impact_ring)

func _make_burst(color: Color, amount: int, lifetime: float, speed: float, spread: float, gravity: float, scale_min: float, scale_max: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 0.95
	p.direction = Vector2(0, -1)
	p.spread = spread
	p.gravity = Vector2(0, gravity)
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.scale_amount_min = scale_min
	p.scale_amount_max = scale_max
	p.color = color
	p.texture = ArtUtil.dot_texture()
	p.local_coords = false
	return p

func _make_arc(center: Vector2, radius: float, width: float, from_angle: float, to_angle: float, steps: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var angle := lerpf(from_angle, to_angle, t)
		var r := radius - width * 0.5 * sin(t * PI)
		pts.append(center + Vector2(cos(angle), sin(angle)) * r)
	return pts

# ---- 跳跃 ----

func try_air_jump() -> bool:
	if traversal != null:
		return false
	if not has_steam_boots or _air_jumps_left <= 0:
		return false
	_air_jumps_left -= 1
	velocity.y = air_jump_velocity
	jump_anim.begin_jump()
	_spawn_air_jump_fx()
	GameManager.play_sfx("double_jump", -4.0)
	return true

func _spawn_air_jump_fx() -> void:
	if _dust == null:
		return
	_dust.global_position = global_position + Vector2(0, 12)
	_dust.restart()
	_dust.emitting = true

# ---- 攻击 ----

func _burst(trail: Line2D) -> void:
	_sparks.burst(trail.transform*trail.points,_attack_dir)

func _start_down_slash() -> void:
	_combo_step = 0
	_combo_window = 0
	_attack_root_timer = 0.115
	_attack_dir = _facing
	_attack_cooldown_timer = ATTACK_COOLDOWN
	_attack_active_timer = ATTACK_ACTIVE_TIME
	_attack_anim_timer = ATTACK_ANIM_TIME
	_attack_anim_total = ATTACK_ANIM_TIME
	_attack_anim_kind = AttackAnimation.DOWN
	_attack_running = false
	_hit_this_swing.clear()
	_pogo_active = false
	GameManager.play_sfx("swing", -2.0, 0.82)
	_trail_started = false

func _start_side_slash(stage: int = 0) -> void:
	_attack_dir = _facing  # 锁定出手朝向
	_combo_step = clampi(stage, 0, COMBO_MAX - 1)
	_attack_cooldown_timer = ATTACK_COOLDOWN
	_attack_active_timer = ATTACK_ACTIVE_TIME
	_attack_anim_timer = COMBO_STAGE_TIME[_combo_step]
	_attack_anim_total = COMBO_STAGE_TIME[_combo_step]
	_combo_window = COMBO_STAGE_TIME[_combo_step] + COMBO_WINDOW
	_attack_anim_kind = AttackAnimation.SIDE

	# 每段换判定框：上撩偏上、前刺更远更窄
	var box: Dictionary = COMBO_STAGE_HITBOX[_combo_step]
	_side_hitbox_offset = box["offset"]
	_side_hitbox_size = box["size"]
	var side_shape := _hitbox_side.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if side_shape != null and side_shape.shape is RectangleShape2D:
		(side_shape.shape as RectangleShape2D).size = _side_hitbox_size

	# 跑着砍 / 站着砍：动作、冲量、是否钉住脚都不一样
	_attack_running = _combo_step == 0 and is_on_floor() and absf(velocity.x) > RUN_SLASH_SPEED
	if _attack_running:
		_attack_root_timer = 0.0
		# 补前冲但不超过跑速上限：否则连砍就能跑得比跑步还快
		velocity.x = float(_attack_dir) * minf(maxf(absf(velocity.x), RUN_SPEED * 0.6) + RUN_SLASH_LUNGE, RUN_SPEED)
	elif _combo_step == 2 and is_on_floor():
		# 前刺要往前踏一步：不钉脚，给一口较长的前冲
		_attack_root_timer = 0.0
		velocity.x = float(_attack_dir) * minf(absf(velocity.x) + COMBO_STAGE_LUNGE[_combo_step], RUN_SPEED)
	else:
		# 站定把脚钉住；空中挥砍保留原有水平速度，不要"后坐力"把人刹住
		_attack_root_timer = RUN_SLASH_ROOT_TIME if is_on_floor() else 0.0

	_hit_this_swing.clear()
	_pogo_active = false
	_slash.rotation = RUN_SLASH_ARC_ROT if _attack_running else 0.0
	GameManager.play_sfx("swing", -2.0, COMBO_STAGE_PITCH[_combo_step])
	_trail_started = false

func _start_pogo() -> void:
	_combo_step = 0
	_combo_window = 0
	_attack_root_timer = 0
	_attack_active_timer = 0
	_trail_started = false
	_attack_dir = _facing  # 锁定出手朝向
	_pogo_active = true
	_attack_anim_timer = ATTACK_ANIM_TIME + 0.1
	_attack_anim_total = ATTACK_ANIM_TIME + 0.1
	_attack_anim_kind = AttackAnimation.AIR
	_hit_this_swing.clear()
	_attack_cooldown_timer = POGO_RETRIGGER_COOLDOWN
	GameManager.play_sfx("swing", -2.0, 0.82)
	EventBus.log_event("pogo_start", {})

func _pogo_bounce_on(target: Node2D) -> void:
	_apply_hit(target)
	velocity.y = POGO_BOUNCE_VELOCITY
	_end_pogo()
	_pogo_kick_timer = 0.18
	_camera_dip()
	_attack_cooldown_timer = POGO_RETRIGGER_COOLDOWN
	EventBus.log_event("pogo_bounce", {"target": target.name})

## 近端用碰撞体边缘截取接触点。怪物越高，这个点与它的中心距离越大。
func _contact_point(target:Node2D, plunge:bool)->Vector2:
	var start:=global_position+Vector2(0,12 if plunge else -9)
	var extent:=Vector2(9,10)
	var center:=target.global_position
	for node in target.get_children():
		if node is CollisionShape2D and node.shape is RectangleShape2D:
			extent=node.shape.size*.5
			center=node.global_position
			break
	var point:=start.clamp(center-extent,center+extent)
	if plunge:
		point.y=center.y-extent.y*.81
	else:
		point.x=lerpf(point.x,center.x,.25)
	return point

func _camera_dip() -> void:
	var cam := get_viewport().get_camera_2d()
	if cam != null and cam.has_method("dip"):
		cam.call("dip", 6.0, 0.16)

func _end_pogo() -> void:
	if not _pogo_active:
		return
	_pogo_active = false
	_attack_anim_timer = 0.16
	_attack_anim_total = 0.16 + Timeline.AIR_STARTUP
	_pogo_end_lag_timer = POGO_END_LAG  # 开始后摇
	_hit_this_swing.clear()

func _update_attack_state(delta: float) -> void:
	_attack_cooldown_timer = maxf(_attack_cooldown_timer - delta, 0.0)
	_pogo_end_lag_timer = maxf(_pogo_end_lag_timer - delta, 0.0)
	# 连招：动作结束后还留一段窗口可以接下一段
	if _combo_window > 0.0:
		_combo_window = maxf(_combo_window - delta, 0.0)
		if _combo_window <= 0.0:
			_combo_step = 0
	if _attack_active_timer <= 0.0:
		return
	_attack_active_timer -= delta
	if _attack_active_timer <= 0.0:
		_end_attack()

func _combo_advance() -> int:
	if _combo_window > 0.0 and _combo_step + 1 < COMBO_MAX:
		return _combo_step + 1
	return 0

func _end_attack() -> void:
	_attack_active_timer = 0.0
	_hit_this_swing.clear()

func _update_hitbox_pose() -> void:
	# 横砍/下砍判定框按"攻击锁定朝向"定位：攻击中按反方向键只改移动，不改变已出手的攻击方向
	_hitbox_side.position = Vector2(_side_hitbox_offset.x * _attack_dir, _side_hitbox_offset.y)
	_hitbox_down.position = Vector2(POGO_HITBOX_OFFSET.x * _attack_dir, POGO_HITBOX_OFFSET.y)
	# 判定框只在逻辑层生效；挥砍反馈由 SlashArc / SlashDown 两条弧线承担，不再画调试矩形

func _apply_hit(body: Node2D) -> void:
	if not body.is_in_group("damageable"):
		return
	if _hit_this_swing.has(body):
		return
	_hit_this_swing.append(body)
	var was_pogo := _pogo_active
	var touched:=_contact_point(body,was_pogo)
	var hp_before: Variant=body.get("hp")
	if body.has_method("take_damage"):
		var damage := ATTACK_DAMAGE
		if traversal != null and body.is_in_group("enemy"):
			damage += traversal.bonus_damage(_combo_step, was_pogo)
		body.take_damage(damage)
	# 物理反馈：目标按重量被推开，玩家吃反作用力；大怪推得少、玩家退得多。
	var weight := _target_weight(body)
	var knock_dir := signf(body.global_position.x - global_position.x)
	if knock_dir == 0.0:
		knock_dir = float(_attack_dir)
	if body.has_method("apply_knockback"):
		body.call("apply_knockback", global_position, ENEMY_KNOCKBACK_SPEED / weight)
	var recoil_dir := -knock_dir
	var recoil := minf(PLAYER_RECOIL_BASE + PLAYER_RECOIL_PER_WEIGHT * weight, PLAYER_RECOIL_MAX)
	if was_pogo:
		# 下劈主要是垂直踩跳，水平只给一点后坐，避免把玩家从目标头上推歪
		recoil *= 0.45
	velocity.x = recoil_dir * recoil
	_recoil_timer = RECOIL_TIME
	var blocked:bool=hp_before!=null and hp_before==body.get("hp")
	var finisher:=_combo_step==2 and not was_pogo
	_hitstop_timer = .044 if blocked else HITSTOP_POGO if was_pogo else .058 if finisher else HITSTOP_SIDE
	var force:=.43 if blocked else 1.0 if was_pogo else .69 if finisher else .17
	var ink:=Color("ffbd72") if blocked or body.get("hit_material")=="metal" else Color("8de8ff")
	if was_pogo: ink=Color("b5fffc")
	var layer:Node=body.get_parent() if body.get_parent() else get_parent()
	Impact.emit(layer,touched,Impact.GUARD if blocked else Impact.CRUSH if was_pogo else Impact.CUT, ink,
		42.0 if blocked else 57.0 if was_pogo else 51.0 if finisher else 33.0,float(_attack_dir),force)
	if was_pogo and not blocked:
		Impact.emit(layer,touched,Impact.WAVE,Color("76daef"),64.0)
	if body.has_method("freeze_contact"): body.call("freeze_contact",_hitstop_timer)
	_spawn_hit_spark(touched,1.65+force*3.6,.094+force*.071)
	if blocked: return
	# 命中声按被打的东西走：肉、木头、铁各有各的声音，别一刀一个通用闷响
	if was_pogo:
		GameManager.play_sfx("pogo")
	else:
		var material := "flesh"
		var raw_material: Variant = body.get("hit_material")
		if raw_material != null:
			material = str(raw_material)
		GameManager.play_sfx("hit_" + material)

func _target_weight(body: Node2D) -> float:
	var raw: Variant = body.get("knockback_weight")
	var weight := float(raw) if raw != null else 1.0
	return maxf(weight, 0.1)

func heal_full() -> int:
	if _is_dead:
		return 0
	var before := hp
	hp = MAX_HP
	var healed := hp - before
	if healed > 0:
		EventBus.player_healed.emit(healed)
	return healed

func heal(amount: int = 1) -> int:
	if _is_dead:
		return 0
	var before := hp
	hp = clampi(hp + amount, 0, MAX_HP)
	var healed := hp - before
	if healed > 0:
		EventBus.player_healed.emit(healed)
	return healed

func sit_rest(duration: float = 3.2) -> void:
	_rest_total = maxf(duration, 1.8)
	_rest_timer = _rest_total

func _end_rest_pose() -> void:
	_rest_timer = 0.0

func play_intro_land() -> void:
	_intro_land_timer = INTRO_LAND_TIME

func take_damage(amount: int, source: Node = null) -> void:
	if _invincible_timer > 0.0 or safety_timer > 0.0 or _is_dead:
		return
	if travel_guard:
		travel_guard = false
		safety_timer = 0.82
		GameManager.play_sfx("hit_metal")
		_spawn_impact_ring(global_position)
		Impact.emit(get_parent(),global_position,Impact.GUARD,Color("ffdf89"),52.0,1.0,.38)
		return
	_cancel_attack()
	controls.clear()
	_hitstop_timer = 0
	_end_rest_pose()
	if traversal:
		traversal.left = 0
	hp = maxi(hp - amount, 0)
	EventBus.player_hurt.emit(amount, source)
	Impact.emit(get_parent(),global_position-Vector2(0,7),Impact.CUT,Color("ff8558"),39.0,float(-_facing),.61)
	_shake_camera(3.1,.19)
	_invincible_timer = INVINCIBLE_TIME
	# 击退方向：远离攻击来源；来源未知则朝面朝的反方向
	var knock_dir := -float(_facing)
	if source is Node2D:
		var source_dir := signf(position.x - (source as Node2D).global_position.x)
		if source_dir != 0.0:
			knock_dir = source_dir
	velocity.x = knock_dir * KNOCKBACK_HORIZONTAL
	velocity.y = KNOCKBACK_UPWARD
	_hurt_timer = HURT_ANIM_TIME
	if hp <= 0:
		_die()

func _die() -> void:
	if _is_dead:
		return
	_is_dead = true
	# 先倒地、再复活：给表现留时间，不然死亡瞬间就闪回出生点看不见动作
	_death_timer = DEATH_ANIM_TIME
	# 死亡动作期间不要继承受击无敌的闪烁，否则倒地会一闪一闪
	_invincible_timer = 0.0
	_body.visible = true
	var eye_glow := _body.get_node_or_null("EyeGlow") as PointLight2D
	if eye_glow != null:
		eye_glow.energy = 0.0
	velocity = Vector2(0, -140.0)
	_cancel_attack()
	_spawn_death_mist()
	EventBus.player_died.emit()

func _respawn() -> void:
	global_position = _spawn_point
	velocity = Vector2.ZERO
	hp = MAX_HP
	_is_dead = false
	GameManager.play_sfx("heal", -3.0)
	reset_motion()
	_death_timer = 0
	_input_locked = false
	_invincible_timer = INVINCIBLE_TIME
	_revive_timer = REVIVE_ANIM_TIME
	# 复活时补回全局武器/蒸汽靴状态，防死亡动画期间被场景重载/清空
	if GameManager.has_weapon:
		has_weapon = true
	if GameManager.has_steam_boots:
		has_steam_boots = true
		_air_jumps_left = 0
	_body.visible = true
	# 复活时眼睛重新亮起来（死亡时灭了，见 _die）：把冷光能量还给那盏灯
	var eye_glow := _body.get_node_or_null("EyeGlow") as PointLight2D
	if eye_glow != null:
		eye_glow.energy = 0.5
	_body.pose("idle",0,velocity,0,has_weapon)

func _spawn_death_mist() -> void:
	var level := get_parent()
	if level == null:
		return
	var mist := GPUParticles2D.new()
	mist.name = "DeathMist"
	mist.one_shot = true
	mist.amount = 20
	mist.lifetime = 0.65
	mist.explosiveness = 0.85
	mist.local_coords = false
	mist.texture = _puff_texture()
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0, -1, 0)
	mat.spread = 70.0
	mat.initial_velocity_min = 30.0
	mat.initial_velocity_max = 115.0
	mat.gravity = Vector3(0, -70.0, 0)
	mat.scale_min = 0.20
	mat.scale_max = 0.65
	# 深灰带一点冷色：纯黑在深色背景上根本看不见，亮一点才读得出"烟"
	mat.color = Color(0.16, 0.18, 0.22, 0.45)
	mist.process_material = mat
	level.add_child(mist)
	mist.global_position = _body.global_position + Vector2(0, -4)
	mist.emitting = true
	# 粒子放完自己删掉，不然每死一次就攒一堆节点
	await get_tree().create_timer(1.6).timeout
	if is_instance_valid(mist):
		mist.queue_free()

func _puff_texture() -> Texture2D:
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.95))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	grad.add_point(0.4, Color(1, 1, 1, 0.55))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 32
	tex.height = 32
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	return tex

func _update_invincibility(delta: float) -> void:
	if _invincible_timer <= 0.0:
		return
	_invincible_timer -= delta
	# 复活起身期间不闪烁：本来是淡入动作，再闪两下会像鬼畜
	if _revive_timer > 0.0 or _hurt_timer > 0.0:
		_body.visible = true
		return
	if _invincible_timer <= 0.0:
		_invincible_timer = 0.0
		_body.visible = true
		return
	# 无敌期间每 0.08s 切换一次可见性形成闪烁
	_body.visible = int(_invincible_timer / 0.08) % 2 == 0
