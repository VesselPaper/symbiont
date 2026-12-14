extends CharacterBody2D

const ArtUtil = preload("res://components/art_util.gd")
## 主角逻辑统一在物理步执行。输入队列、帧时间、空间检测和持剑绘制分别管理。
const Pose = preload("res://scripts/player/poses.gd")
const Controls = preload("res://scripts/player/controls.gd")
const Timeline = preload("res://scripts/player/timeline.gd")
const Contacts = preload("res://scripts/player/contacts.gd")
const Blade = preload("res://scripts/player/blade.gd")
var controls := Controls.new()
var timeline := Timeline.new()
var contacts := Contacts.new()
var _blade := Blade.new()
var _unarmed := ShaderMaterial.new()

# ---- 水平移动 ----
const RUN_SPEED := 250.0        # 最大跑速 px/s
const WALK_MIN_SPEED := 12.0
const RUN_MIN_SPEED := 190.0

# ---- 垂直移动 ----
const GRAVITY := 1850.0
const MAX_FALL_SPEED := 780.0
const CHARACTER_HEIGHT := 28.0    # 角色视觉身高：帧图里站立约 270 像素，场景里按这个高度换算缩放
const JUMP_VELOCITY := -619.0     # 跳跃初速：√(2×1850×3.7×28)≈619 → 跳高≈3.7 倍身高，与调整前同高
const AIR_JUMP_VELOCITY := -545.0 # 二段跳略低于一段，避免拿靴后跳跃高度失控
const COYOTE_TIME := 0.1        # 离开平台边缘后仍可起跳的宽容时间
const JUMP_BUFFER_TIME := 0.15  # 落地前提前按跳的输入缓冲

# ---- 攻击 ----
const ATTACK_DAMAGE := 1
const ATTACK_COOLDOWN := 0.25
const ATTACK_ACTIVE_TIME := 0.12   # 判定框单次启用时长（一次挥砍只命中一次）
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
const HITSTOP_POGO := 0.060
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
const ATTACK_ANIM_TIME := 0.42  # 一次挥砍的完整动作时长（判定仍只有 0.12s；组长反馈 0.28 太短）
const HURT_ANIM_TIME := 0.25    # 受击缩身时长
const DEATH_ANIM_TIME := 1.15   # 化雾 → 头盔落地躺住 → 才复活。留够时间让"盔掉下来"看得清
const DEATH_DISSOLVE_TIME := 0.26  # 身体化雾用的时间，剩下都留给头盔落地
const DEATH_HELMET_GRAVITY := 1450.0
## 掉在地上的空头盔贴图：从待机帧里切出来的同一只盔（tools/art/make_helmet_prop.py）。
## 帧路线下没有可拆的 Head 节点，只能拿这件道具来"摘盔"。
const HELMET_PROP_TEX := preload("res://assets/art/player/helmet_prop.png")
## 这只盔在帧画布上的中心（和 make_helmet_prop.py 打印出来的坐标一致）：
## 摘下来那一帧要和头上的盔重合，所以定位直接按画布坐标算。
const HELMET_CANVAS_CENTER := Vector2(276,208)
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
const COMBO_STAGE_ARC := [
	{"radius": 48.0, "from": -1.48, "to": 0.46, "rot": 0.00},   # 横劈：左上 → 右下
	{"radius": 44.0, "from": 0.61, "to": -1.10, "rot": 0.00},    # 反手上撩：下 → 上
	{"radius": 58.0, "from": -0.55, "to": 0.40, "rot": -0.10},   # 前刺：窄而远的一道
]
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
var _rest_prop: Node2D          # 休息时放在身侧的剑
var _hurt_timer := 0.0          # 受击缩身剩余时间
var _death_timer := 0.0         # 化雾/等复活剩余时间，走完才复活
var _revive_timer := 0.0        # 复活起身剩余时间
## 死亡后掉在地上的空头盔（挂在关卡里而不是玩家身上：玩家复活要传送走，盔得留在原地）
var _dropped_helmet: Node2D
var _helmet_vy := 0.0
var _helmet_vx := 0.0
var _helmet_spin := 0.0
var _helmet_ground := 0.0
var _helmet_bounces := 1
var _helmet_rest := true
var _helmet_rest_rot := 0.0
var _weapon_flash_timer := 0.0  # 捡剑亮光
var _land_impact_vy := 0.0       # 落地那一帧保留的冲击速度，供扬尘/落地声使用
var _step_timer := 0.0           # 石面脚步的间隔
var _was_on_floor := false
var _dust: CPUParticles2D       # 落地扬尘
var _spark: CPUParticles2D      # 命中火花
var _impact_ring: Line2D        # 命中扩散环
var _impact_tween: Tween
var _faction := ""               # 第二层阵营：engineer / heretic
var _faction_visual: Node2D      # 阵营外观：工程师蒸汽靴 / 祭司污化腿
var _slash_glow: Line2D         # 横砍外层柔光
var _sparks: Node2D
var _slash_core: Line2D         # 横砍内层白芯
var _slash_down_glow: Line2D    # 下劈外层柔光
var _slash_down_core: Line2D    # 下劈内层白芯

@onready var _body: Node2D = $Body
## 身体是一张 AnimatedSprite2D（整帧路线，M6）：动作由 Body 上的 frame_anim 组件切，
## 这里只挑"现在该播哪个"，再在外面套状态形变。朝向靠 _body.scale.x 翻转。
@onready var _sprite: AnimatedSprite2D = $Body/Sprite
@onready var _slash: Line2D = $Body/SlashArc
@onready var _slash_down: Line2D = $Body/SlashDown
@onready var _shadow: Node2D = $Shadow
@onready var _hitbox_side: Area2D = $HitboxSide
@onready var _hitbox_down: Area2D = $HitboxDown

func _ready() -> void:
	# 出生点取场景摆放位置：死亡重生回这里
	_unarmed.shader = preload("res://scripts/player/equipment.gdshader")
	_spawn_point = global_position
	# 铁剑跨层/跨实例保留；否则进第二、三层或复活后手里是空的
	if GameManager.has_weapon:
		has_weapon = true
	if GameManager.has_steam_boots:
		has_steam_boots = true
	_body.add_child(_blade)
	_body.move_child(_blade,0)
	var side_shape := _hitbox_side.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if side_shape != null and side_shape.shape != null:
		side_shape.shape = side_shape.shape.duplicate()
		_side_hitbox_size = (side_shape.shape as RectangleShape2D).size
	_slash.position = Vector2(8, -6)
	_slash.width = 8.0
	_slash.default_color = Color(0.94, 1.0, 1.0, 0.95)
	_slash.points = _make_arc(Vector2.ZERO, SLASH_ARC_RADIUS, 12.0, -1.65, 1.0, 12)
	_slash_down.position = Vector2(5, 8)
	_slash_down.width = 4.0
	_slash_down.default_color = Color(0.94, 1.0, 1.0, 0.9)
	_slash_down.points = _make_arc(Vector2.ZERO, SLASH_DOWN_RADIUS, 9.0, 0.15, 2.95, 10)
	_build_slash_layers()
	_build_fx()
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
	if not _helmet_rest:
		_update_helmet_prop(delta)
	var locked := _input_locked or _is_dead or _revive_timer > 0.0 or _hurt_timer > 0.0
	if locked:
		controls.clear()
	else:
		controls.sample(delta,has_weapon,JUMP_BUFFER_TIME)
	if _hitstop_timer > 0:
		_hitstop_timer = maxf(0,_hitstop_timer-delta)
		_show_combat_pose()
		return
	_update_anim_timers(delta)
	_update_attack_state(delta)
	_recoil_timer = maxf(_recoil_timer-delta,0)
	_coyote_timer = COYOTE_TIME if is_on_floor() else maxf(0,_coyote_timer-delta)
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
		velocity.y = minf(velocity.y+GRAVITY*delta,MAX_FALL_SPEED)

func _handle_jump() -> void:
	if controls.jump <= 0 or _pogo_active:
		return
	if _coyote_timer > 0:
		controls.jump = 0
		_coyote_timer = 0
		velocity.y = JUMP_VELOCITY
		_air_jumps_left = int(has_steam_boots)
		GameManager.play_sfx("jump",-3)
	elif try_air_jump():
		controls.jump = 0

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
	_play_sheet("idle",true)
	_blade.pose("idle",0,has_weapon)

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
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.55, 0.82, 1.0, 0.0))
	gradient.set_color(1, Color(0.55, 0.82, 1.0, 1.0))
	_slash.gradient = gradient
	_slash.width_curve = _make_width_curve(0.02, 1.0, 0.02)
	_slash_down.gradient = gradient
	_slash_down.width_curve = _make_width_curve(0.12, 0.9, 0.10)

	_slash_glow = Line2D.new()
	_slash_glow.name = "SlashGlow"
	_slash_glow.width = 20.0
	_slash_glow.default_color = Color(0.50, 0.80, 1.0, 0.34)
	_slash_glow.antialiased = true
	_slash_glow.points = _slash.points
	_slash_glow.position = _slash.position
	_slash_glow.z_index = -1
	_slash_glow.visible = false
	_body.add_child(_slash_glow)
	_body.move_child(_slash_glow, _slash.get_index())

	_slash_core = Line2D.new()
	_slash_core.name = "SlashCore"
	_slash_core.width = 2.2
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
	_slash_down_glow.width = 12.0
	_slash_down_glow.default_color = Color(0.55, 0.82, 1.0, 0.30)
	_slash_down_glow.antialiased = true
	_slash_down_glow.points = _slash_down.points
	_slash_down_glow.position = _slash_down.position
	_slash_down_glow.z_index = -1
	_slash_down_glow.visible = false
	_body.add_child(_slash_down_glow)
	_body.move_child(_slash_down_glow, _slash_down.get_index())

	_slash_down_core = Line2D.new()
	_slash_down_core.name = "SlashDownCore"
	_slash_down_core.width = 1.4
	_slash_down_core.default_color = Color(1.0, 1.0, 1.0, 0.95)
	_slash_down_core.antialiased = true
	_slash_down_core.points = _slash_down.points
	_slash_down_core.position = _slash_down.position
	_slash_down_core.z_index = 1
	_slash_down_core.visible = false
	_body.add_child(_slash_down_core)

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
	_slash.modulate = Color(1, 1, 1, alpha)
	_slash_glow.modulate = Color(1, 1, 1, alpha * 0.42)
	_slash_core.modulate = Color(1, 1, 1, minf(1.0, alpha * 1.15))

func _set_down_slash(visible_now: bool, alpha: float) -> void:
	_slash_down.visible = visible_now
	_slash_down_glow.visible = visible_now
	_slash_down_core.visible = visible_now
	_slash_down.modulate = Color(1, 1, 1, alpha)
	_slash_down_glow.modulate = Color(1, 1, 1, alpha * 0.40)
	_slash_down_core.modulate = Color(1, 1, 1, minf(1.0, alpha * 1.1))

func _hide_slash_layers() -> void:
	_set_side_slash(false, 0.0)
	_set_down_slash(false, 0.0)

func _update_visual_anim(delta: float) -> void:
	_update_contact_shadow()
	_hide_slash_layers()
	var state := timeline.travel(is_on_floor(),velocity,delta,RUN_MIN_SPEED)
	var color := Color.WHITE
	var offset := Vector2.ZERO
	var facing := _attack_dir if _attack_anim_timer>0 or _pogo_active else _facing
	_body.scale = Vector2(facing,1)
	if _death_timer > 0:
		var fade := clampf((DEATH_ANIM_TIME-_death_timer)/DEATH_DISSOLVE_TIME,0,1)
		color.a = 1-fade
		offset.y = 3*fade
		_play_sheet("idle")
	elif _revive_timer > 0:
		color.a = 1-_revive_timer/REVIVE_ANIM_TIME
		_body.show_pose("jump_land",clampi(int(color.a*4),0,3))
	elif _intro_land_timer > 0:
		_intro_land_timer = maxf(0,_intro_land_timer-delta)
		var p := 1-_intro_land_timer/INTRO_LAND_TIME
		_body.show_pose("jump_land",clampi(int(p*4),0,3))
	elif _rest_timer > 0:
		_rest_timer = maxf(0,_rest_timer-delta)
		if absf(controls.axis)>0.1 or not is_on_floor() or _attack_anim_timer>0 or _rest_timer<=0:
			_end_rest_pose()
			_play_sheet(state,true)
		else:
			var depth := minf(_rest_timer,_rest_total-_rest_timer)
			_body.show_pose("jump_land",1 if depth>0.17 else 2)
	elif _show_combat_pose():
		if _hurt_timer > 0:
			color = color.lerp(Color("ff8177"),_hurt_timer/HURT_ANIM_TIME)
		if _pogo_kick_timer>0:
			offset.y = -2*_pogo_kick_timer/0.18
	elif traversal != null and traversal.left > 0:
		_play_sheet("dash")
	else:
		_play_sheet(state)
		var speed := absf(velocity.x)
		_body.set_gait_rate(speed/RUN_SPEED if state=="run" else speed/100.0)
	if _weapon_flash_timer>0:
		color = color.lerp(Color(1.5,1.6,1.4),_weapon_flash_timer/WEAPON_FLASH_TIME)
	_body.position = offset
	_body.modulate = color
	_blade.pose(_sprite.animation,_sprite.frame,has_weapon)
	var retained := _sprite.animation in [&"walk",&"idle"] or _sprite.sprite_frames.get_frame_texture(_sprite.animation,_sprite.frame) == _sprite.sprite_frames.get_frame_texture("idle",0)
	_sprite.material = _unarmed if retained and not has_weapon else null

func _show_combat_pose() -> bool:
	if _is_dead or _revive_timer>0 or _intro_land_timer>0:
		return false
	if _hurt_timer>0:
		_body.show_pose("hurt",clampi(floori((1-_hurt_timer/HURT_ANIM_TIME)*8),0,7))
		return true
	if _attack_anim_timer<=0 and not _pogo_active:
		return false
	var age := _attack_anim_total-_attack_anim_timer
	var air := _attack_anim_kind == AttackAnimation.AIR
	var side := _attack_anim_kind == AttackAnimation.SIDE
	var key: String = SIDE_ATTACK_SHEETS[_combo_step] if side else "attack_air" if air else "attack_down"
	var index := Timeline.contact_frame(age,_attack_anim_total,ATTACK_ACTIVE_TIME,air,_pogo_active,_hitstop_timer>0)
	_body.show_pose(key,index)
	_blade.pose(key,index,true)
	var active := index == (Timeline.AIR_STRIKE if air else Timeline.STRIKE)
	var alpha := 1.0 if active else 1-smoothstep(ATTACK_ACTIVE_TIME,ATTACK_ACTIVE_TIME+0.085,age) if index == 4 else 0.0
	if side:
		_set_side_slash(alpha>0,alpha)
	else:
		_set_down_slash(active,1)
	return true

func _play_sheet(key: String, restart := false) -> void:
	_body.play_sheet(key,restart)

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
	# 改成 0 + show_behind_parent：仍然画在身体后面，但不再掉到背景下面。
	_faction_visual.z_index = 0
	_faction_visual.show_behind_parent = true
	_body.add_child(_faction_visual)
	if faction == "engineer":
		# 这是阵营身份（工程师一族的装束），和宝箱里那双“二段跳靴子”不是一回事：
		_build_steam_boots(_faction_visual)
	else:
		_build_tainted_leg()

func get_faction() -> String:
	return _faction

func _build_steam_boots(parent: Node2D) -> void:
	for dx in [-6.0, 7.0]:
		var boot := Polygon2D.new()
		boot.color = Color(0.48, 0.36, 0.20, 1)
		boot.polygon = PackedVector2Array([
			Vector2(dx - 6, 8), Vector2(dx + 5, 7), Vector2(dx + 7, 14),
			Vector2(dx - 7, 14), Vector2(dx - 8, 10),
		])
		parent.add_child(boot)
		var rim := Line2D.new()
		rim.width = 1.0
		rim.default_color = Color(0.92, 0.72, 0.36, 0.9)
		rim.points = PackedVector2Array([
			Vector2(dx - 7, 10), Vector2(dx + 6, 9),
		])
		parent.add_child(rim)
		var pipe := Line2D.new()
		pipe.width = 1.4
		pipe.default_color = Color(0.58, 0.42, 0.23, 0.9)
		pipe.points = PackedVector2Array([
			Vector2(dx + (4.0 if dx > 0 else -4.0), 3),
			Vector2(dx + (6.0 if dx > 0 else -6.0), 8),
		])
		parent.add_child(pipe)
	var tank := Polygon2D.new()
	tank.color = Color(0.25, 0.24, 0.20, 0.95)
	tank.polygon = PackedVector2Array([
		Vector2(-18, -12), Vector2(-10, -13), Vector2(-9, 0), Vector2(-17, 1),
	])
	parent.add_child(tank)
	var tank_rim := Line2D.new()
	tank_rim.width = 1.0
	tank_rim.default_color = Color(0.60, 0.46, 0.26, 0.8)
	tank_rim.points = PackedVector2Array([Vector2(-18, -11), Vector2(-10, -12)])
	parent.add_child(tank_rim)

func _build_tainted_leg() -> void:
	for i in range(3):
		var tendril := Line2D.new()
		tendril.width = 1.8 - i * 0.3
		tendril.default_color = Color(0.40, 0.18, 0.50, 0.9)
		tendril.points = PackedVector2Array([
			Vector2(5, 2 + i * 2),
			Vector2(11 + i * 2, 7 + i * 2),
			Vector2(15 + i * 3, 14 + i * 2),
		])
		_faction_visual.add_child(tendril)
	var knee_eye := Polygon2D.new()
	knee_eye.color = Color(0.86, 0.58, 1.0, 0.95)
	knee_eye.position = Vector2(9, 8)
	knee_eye.polygon = PackedVector2Array([
		Vector2(-2, -1), Vector2(1, -2), Vector2(2, 1), Vector2(-1, 2),
	])
	_faction_visual.add_child(knee_eye)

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
	_impact_ring.global_position = pos
	_impact_ring.visible = true
	_impact_ring.scale = Vector2(0.35, 0.35)
	_impact_ring.modulate = Color(1, 1, 1, 0.95)
	_impact_tween = create_tween().set_parallel()
	_impact_tween.tween_property(_impact_ring, "scale", Vector2(1.9, 1.9), 0.16)
	_impact_tween.tween_property(_impact_ring, "modulate:a", 0.0, 0.18)
	_impact_tween.tween_callback(_hide_impact_ring)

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
	_impact_ring.width = 2.0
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
	velocity.y = AIR_JUMP_VELOCITY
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
	_down_trail(false)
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
	# 下劈的帧图上叠加短促反冲。
	# 下劈同样要有粒子：沿脚下方那条白痕飞散几缕
	if _sparks != null:
		_burst(_slash_down)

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
	_apply_side_slash_shape()
	GameManager.play_sfx("swing", -2.0, COMBO_STAGE_PITCH[_combo_step])
	# 叠加局部反冲和披风反馈。
	if _sparks != null:
		_burst(_slash)

func _align_trail(nodes: Array, key: String, index: int, width: float) -> void:
	var grip := Pose.grip(key,index)
	var hand := Vector2(grip.x,grip.y)*Blade.K
	var reach := Pose.REACH*Blade.K
	for line in nodes:
		line.position = hand
		line.scale = Vector2.ONE*(reach/width)

func _down_trail(plunge: bool) -> void:
	var points := _make_arc(Vector2.ZERO,32,7,-0.35 if plunge else -1.56,1.47 if plunge else 0.39,16)
	var layers := [_slash_down,_slash_down_glow,_slash_down_core]
	for layer in layers:
		layer.points = points
	_align_trail(layers,"attack_air" if plunge else "attack_down",2 if plunge else 3,31)

func _apply_side_slash_shape() -> void:
	var spec: Dictionary = COMBO_STAGE_ARC[_combo_step]
	var radius: float = spec["radius"]
	var rot: float = spec["rot"]
	if _attack_running:
		rot += RUN_SLASH_ARC_ROT
	var pts := _make_arc(Vector2.ZERO, radius, 12.0, spec["from"], spec["to"], 12)
	_align_trail([_slash,_slash_glow,_slash_core],SIDE_ATTACK_SHEETS[_combo_step],3,radius-5)
	_slash.points = pts
	_slash.rotation = rot
	if _slash_glow != null:
		_slash_glow.points = pts
		_slash_glow.rotation = rot
	if _slash_core != null:
		_slash_core.points = pts
		_slash_core.rotation = rot

func _start_pogo() -> void:
	_combo_step = 0
	_combo_window = 0
	_attack_root_timer = 0
	_attack_active_timer = 0
	_down_trail(true)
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
	# 以前只有一个腿部弹开的动作，看不出"这一刀劈进了什么东西"。
	_spawn_pogo_soul(global_position + Vector2(float(_attack_dir) * 24.0, 16.0))
	velocity.y = POGO_BOUNCE_VELOCITY
	_end_pogo()
	_pogo_kick_timer = 0.18
	_camera_dip()
	_attack_cooldown_timer = POGO_RETRIGGER_COOLDOWN
	EventBus.log_event("pogo_bounce", {"target": target.name})

func _spawn_pogo_soul(point: Vector2) -> void:
	var level := get_parent()
	if level == null:
		return
	var root := Node2D.new()
	root.name = "PogoSoul"
	root.position = point
	root.z_index = 3
	var glow := Sprite2D.new()
	glow.texture = _puff_texture()
	glow.modulate = Color(0.70, 0.90, 1.0, 0.80)
	glow.scale = Vector2(3.4, 2.6)
	root.add_child(glow)
	# 两道斜着交叉的刀光：读作"一刀劈开"，比一个圆圈有方向
	for ang in [-0.62, 0.62]:
		var line := Line2D.new()
		line.width = 3.0
		line.default_color = Color(0.86, 0.96, 1.0, 0.95)
		line.points = PackedVector2Array([Vector2(-20, -7), Vector2(0, 0), Vector2(20, -7)])
		line.rotation = float(ang)
		root.add_child(line)
	# 往上飘的魂丝
	for i in range(3):
		var streak := Line2D.new()
		streak.width = 1.4
		streak.default_color = Color(0.62, 0.84, 1.0, 0.65)
		var x := -6.0 + 6.0 * float(i)
		streak.points = PackedVector2Array([Vector2(x, 0), Vector2(x + 2.0, -17.0)])
		root.add_child(streak)
	level.add_child(root)
	var tw := root.create_tween()
	tw.set_parallel(true)
	tw.tween_property(root, "scale", Vector2(1.75, 1.75), 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(root, "modulate:a", 0.0, 0.26)
	tw.chain().tween_callback(root.queue_free)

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
	_hitstop_timer = HITSTOP_POGO if was_pogo else HITSTOP_SIDE
	var shake_strength := 6.8 if was_pogo else 3.6
	var shake_time := 0.16 if was_pogo else 0.12
	_spawn_hit_spark(body.global_position, shake_strength, shake_time)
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

func _ensure_ground_sword() -> void:
	if _rest_prop != null and is_instance_valid(_rest_prop):
		return
	var prop := Node2D.new()
	prop.name = "RestSword"
	prop.z_index = -1
	var blade := Polygon2D.new()
	blade.color = Color(0.76, 0.80, 0.83, 1.0)
	blade.polygon = PackedVector2Array([
		Vector2(-24, -1.6), Vector2(10, -1.6), Vector2(14, 0),
		Vector2(10, 1.6), Vector2(-24, 1.6),
	])
	prop.add_child(blade)
	var guard := Polygon2D.new()
	guard.color = Color(0.50, 0.38, 0.22, 1.0)
	guard.polygon = PackedVector2Array([
		Vector2(-27, -5), Vector2(-23, -5), Vector2(-23, 5), Vector2(-27, 5),
	])
	prop.add_child(guard)
	var grip := Polygon2D.new()
	grip.color = Color(0.26, 0.18, 0.12, 1.0)
	grip.polygon = PackedVector2Array([
		Vector2(-35, -1.6), Vector2(-27, -1.6), Vector2(-27, 1.6), Vector2(-35, 1.6),
	])
	prop.add_child(grip)
	get_parent().add_child(prop)
	prop.global_position = global_position + Vector2(-22.0 * float(_facing), 12.0)
	prop.rotation = 0.28
	_rest_prop = prop

func _free_ground_sword() -> void:
	if _rest_prop != null and is_instance_valid(_rest_prop):
		_rest_prop.queue_free()
	_rest_prop = null

func _end_rest_pose() -> void:
	_rest_timer = 0.0
	_free_ground_sword()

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
		return
	_cancel_attack()
	controls.clear()
	_hitstop_timer = 0
	_end_rest_pose()
	if traversal:
		traversal.left = 0
	hp = maxi(hp - amount, 0)
	EventBus.player_hurt.emit(amount, source)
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
	# 帧路线下眼睛烤在帧图里，灭眼睛就靠不放光：那盏冷光的能量归零。
	var eye_glow := _body.get_node_or_null("EyeGlow") as PointLight2D
	if eye_glow != null:
		eye_glow.energy = 0.0
	velocity = Vector2(0, -140.0)
	_cancel_attack()
	_drop_helmet()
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
	_play_sheet("idle", true)

func _drop_helmet() -> void:
	# AnimatedSprite2D 没有 texture 属性，帧在 sprite_frames 里；
	# 帧序列没装上就没法定位，直接跳过（宁可不掉盔，也别报错卡死死亡流程）
	if _sprite == null or _sprite.sprite_frames == null:
		return
	if _dropped_helmet != null and is_instance_valid(_dropped_helmet):
		_dropped_helmet.queue_free()
	_dropped_helmet = null
	var level := get_parent()
	if level == null:
		return
	# 道具图是按帧画布坐标切出来的：摘下来那一帧要和头上的盔重合，
	# 所以直接拿帧画布上的头盔中心乘上 Sprite 的世界变换。
	var holder := Node2D.new()
	holder.name = "DroppedHelmet"
	var sp := Sprite2D.new()
	sp.texture = HELMET_PROP_TEX
	sp.centered = true     # 道具图是贴着盔边裁出来的，中心就是盔心
	var sc := Vector2(0.21538 * float(_facing), 0.21538)   # 和帧图同一套像素尺寸
	sp.scale = sc
	holder.add_child(sp)
	level.add_child(holder)
	# 刚摘下来那一帧必须和头上那只重合：直接取"帧画布上盔心现在的世界坐标"
	holder.global_position = _sprite.get_global_transform() * HELMET_CANVAS_CENTER
	# 插到玩家前面一位：躺在地上要压在玩家脚下，别盖住活着的角色
	level.move_child(holder, get_index())
	_dropped_helmet = holder
	_helmet_vx = -float(_facing) * 26.0
	_helmet_vy = -155.0
	_helmet_spin = float(_facing) * 2.2
	# 盔停在半空不掉，看着像挂在墙上）。改成从盔的位置往下打一条射线，
	# 打到地面就落在地面上；打不到（脚下是深渊）就一直往下掉，掉出画面再收掉。
	_helmet_ground = _find_helmet_ground(holder.global_position)
	_helmet_bounces = 1
	_helmet_rest = false
	_helmet_rest_rot = float(_facing) * 1.35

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

func _find_helmet_ground(from: Vector2) -> float:
	var space := get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(from, from + Vector2(0, 900.0), 1)
	q.collide_with_areas = false
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return INF
	return float((hit["position"] as Vector2).y) - 1.0

func _update_helmet_prop(delta: float) -> void:
	if _dropped_helmet == null or not is_instance_valid(_dropped_helmet):
		_helmet_rest = true
		return
	_helmet_vy += DEATH_HELMET_GRAVITY * delta
	_helmet_vx = move_toward(_helmet_vx, 0.0, 300.0 * delta)
	var pos := _dropped_helmet.global_position + Vector2(_helmet_vx, _helmet_vy) * delta
	# 脚下一片空：跟着身体一起往下掉，掉出视野就淡掉收走（别让它在关卡外面永远存在）
	if is_inf(_helmet_ground):
		if pos.y > global_position.y + 900.0:
			var fade := maxf(_dropped_helmet.modulate.a - delta * 2.0, 0.0)
			_dropped_helmet.modulate.a = fade
			if fade <= 0.0:
				_dropped_helmet.queue_free()
				_dropped_helmet = null
				_helmet_rest = true
				return
		_dropped_helmet.global_position = pos
		_dropped_helmet.rotation += _helmet_spin * delta
		return
	if pos.y >= _helmet_ground:
		pos.y = _helmet_ground
		if _helmet_bounces > 0:
			_helmet_bounces -= 1
			_helmet_vy = -absf(_helmet_vy) * 0.34
			_helmet_vx *= 0.55
			_helmet_spin *= -0.55
		else:
			_helmet_vy = 0.0
			_helmet_vx = 0.0
			_helmet_rest = true
	_dropped_helmet.global_position = pos
	_dropped_helmet.rotation += _helmet_spin * delta
	if _helmet_rest:
		# 停住时把角度收一收：歪着躺像空壳掉在地上，正着立着像还没死
		_dropped_helmet.rotation = lerpf(_dropped_helmet.rotation, _helmet_rest_rot, 0.35)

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
