extends "res://components/frame_anim.gd"
## 姿势由游戏状态选择。顿帧期间暂停在接触帧，按压跳跃的长短由竖直速度体现。
const Timeline = preload("res://scripts/player/timeline.gd")
const Stroke = preload("res://scripts/player/stroke.gd")
const IDLE_SECONDS := 1.0      # 五帧斗篷待机摆动一轮的时长
const HELMET_SCALE := 1.0 / 16.8

@onready var glow: PointLight2D = $EyeGlow
var helmet_visible := true
var strike := 0.0
var _age := 0.0
var _step := 0.0
var _moving_attack := false
var _running_jump := false
var _dive_landing := false

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pose("idle", 0, Vector2.ZERO, 0, false)

func reset_pose() -> void:
	_age = 0.0
	_step = 0.0
	strike = 0.0
	_moving_attack = false
	_running_jump = false
	_dive_landing = false
	helmet_visible = true

func helmet_center() -> Vector2:
	return marker("helmet")

func pose(key: String, phase: float, velocity: Vector2, delta: float, armed: bool, moving_attack := false) -> void:
	if not helmet_visible:
		key = "collapse"
	if key != current_sheet():
		_age = 0.0
		if key == "jump_start":
			_running_jump = absf(velocity.x) > 120.0
		elif key != "jump_rise":
			_running_jump = false
		_dive_landing = key == "jump_land" and current_sheet() == "attack_air"
		if key not in ["walk","run"]:
			_step = 0.0
	else:
		_age += delta
	_moving_attack = moving_attack
	var info := sheet_info(key)
	var count: int = info.equipped.size()
	var index := 0
	strike = 0.0
	if info.has("phase"):
		strike = phase
		# 预备、命中、跟进、回身各有独立的曝光时间。
		var cues: Array = info.phase
		while index+1 < count and phase >= float(cues[index+1]):
			index += 1
		queue_redraw()
	else:
		var t := 0.0
		match key:
			"idle":
				t = fposmod(_age / IDLE_SECONDS,1.0)
			"walk","run":
				var speed := clampf(absf(velocity.x)/250.0,0.0,1.0)
				_step = fposmod(_step + delta * lerpf(1.05,2.35,speed),1.0)
				t = _step
			"rest":
				t = 0
			_:
				# 跳跃五段和受击、冲刺、倒地都由外面算好进度 phase（0..1）传进来
				t = phase
		index = clampi(floori(t * count), 0, count - 1)
	var variant := ""
	if _running_jump or (key == "attack_side" and _moving_attack):
		variant = "running"
	elif _dive_landing and key == "jump_land":
		variant = "plunge"
	select_frame(key,index,armed,variant)
	glow.position = marker("eye")

func _draw() -> void:
	if _drawing < 0:
		return
	var action := current_sheet()
	if not Stroke.LINES.has(action):
		paint_frame(current_frame())
		return
	var air := action == "attack_air"
	var dt := strike - (Timeline.AIR_STRIKE if air else Timeline.STRIKE)
	var fade := (1.0-smoothstep(.06,.86,dt))*smoothstep(-.06,0.0,dt)
	if air:
		fade *= 1.0-smoothstep(.09,.20,_age)
	if fade>.01:
		paint_frame(current_frame()-1, Color(.69,.87,1,.19*fade))
	paint_frame(current_frame())
	if fade>.01:
		Stroke.reflection(self,action,dt,_moving_attack,marker("hand"),fade)
