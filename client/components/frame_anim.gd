## 主角整帧动画。新版逐帧图统一使用同一套画布、比例和角色原点。

extends Node2D

const FRAME_DIR := "res://assets/art/player/retained"
const WORLD_HEIGHT := 28.0
const FRAME_CANVAS := Vector2i(680, 576)
const FOOT_ROW := 417
const STAND_HEIGHT := 270.0
## 原点位于躯干重心，接地动作的腿尖沿地面排列。
const BODY_ORIGIN := Vector2i(275, 292)

const SHEETS := {
	"idle": {"count": 4, "fps": 2.1, "loop": true},
	"walk": {"count": 4, "fps": 6.0, "loop": true},
	"dash": {"count": 4, "fps": 24.0, "loop": true},
	"run": {"count": 8, "fps": 17.0, "loop": true},
	"jump_start": {"count": 4, "fps": 32.0, "loop": false},
	"jump_rise": {"count": 4, "fps": 31.0, "loop": false},
	"jump_apex": {"count": 4, "fps": 20.0, "loop": false},
	"jump_fall": {"count": 3, "fps": 8.5, "loop": true},
	"jump_land": {"count": 4, "fps": 17.0, "loop": false},
	"attack_side": {"count": 7, "fps": 10.0, "loop": false},
	"attack_rise": {"count": 7, "fps": 10.0, "loop": false},
	"attack_thrust": {"count": 7, "fps": 10.0, "loop": false},
	"attack_down": {"count": 7, "fps": 10.0, "loop": false},
	"attack_air": {"count": 6, "fps": 10.0, "loop": false},
	"hurt": {"count": 8, "fps": 32.0, "loop": false},
}

@onready var sprite: AnimatedSprite2D = $Sprite

var _current := ""
## 走跑两套的步频倍率，由玩家脚本按当前速度写进来
var _gait := 1.0

func _ready() -> void:
	sprite.sprite_frames = build_sprite_frames()
	var k := WORLD_HEIGHT / STAND_HEIGHT
	sprite.scale = Vector2(k, k)
	sprite.position = -Vector2(BODY_ORIGIN) * k
	play_sheet("idle")

## 当前动作名，给测试和调试看
func current_sheet() -> String:
	return _current

## 某套动作的画布尺寸、脚底线、站立身高，给测试和调试看
func sheet_info(name: String) -> Dictionary:
	if not SHEETS.has(name):
		return {}
	var info: Dictionary = SHEETS[name].duplicate()
	info.merge({
		"canvas": FRAME_CANVAS, "ground": FOOT_ROW, "stand_h": STAND_HEIGHT,
		"origin": BODY_ORIGIN,
	})
	return info

## 切动作；同一个动作不重播，避免每帧重置动画进度。
## 一次性动作播完会停在最后一帧，由玩家脚本决定什么时候换下一个动作。
func play_sheet(name: String, restart: bool = false) -> bool:
	if not SHEETS.has(name):
		return false
	if name == _current and not restart:
		return true
	_current = name
	if restart:
		sprite.stop()
	sprite.play(name)
	# 步频倍率只对走跑两套生效：跳跃和待机按动作表里写死的速度播
	sprite.speed_scale = _gait if (name == "walk" or name == "run") else 1.0
	return true

## 步频倍率：慢走就是慢步频，跑起来才快。夹在 0.55~1.4 之间，
## 太慢会一格一格地跳，太快会糊成一片。
func set_gait_rate(rate: float) -> void:
	_gait = clampf(rate, 0.55, 1.4)
	if _current == "walk" or _current == "run":
		sprite.speed_scale = _gait

## 战斗帧跟随现有命中和恢复计时。
func show_pose(name: String, frame_index: int) -> void:
	if play_sheet(name):
		sprite.pause()
		sprite.set_frame_and_progress(frame_index, 0.0)

## 当前这个动作是不是一次性动作，且已经播到最后一帧。
## 一次性动作最后一帧不会停住，所以不能用"是否在播"判断，
## 要看当前帧是不是最后一张、且这一张已经播过大半 ——
## 帧推进是一格一格跳的，只判"是不是最后一张"会太早，最后一帧还没显示就切走了。
func is_finished() -> bool:
	var spec: Dictionary = SHEETS.get(_current, {})
	if bool(spec.get("loop", true)):
		return false
	if sprite.sprite_frames == null:
		return true
	var total: int = sprite.sprite_frames.get_frame_count(sprite.animation)
	if total <= 0:
		return true
	if sprite.frame < total - 1:
		return false
	return sprite.get_frame_progress() >= 0.6

static func frame_path(clip: String, index: int) -> String:
	var last := int(SHEETS[clip].count)-1
	var edge := index == 0 or index == last
	if clip in ["idle","walk"]:
		return "%s/%s_%d.png" % [FRAME_DIR,clip,index+1]
	if clip == "attack_air" and edge:
		return frame_path("jump_fall",0)
	if ((clip.begins_with("attack_") or clip == "hurt") and edge
			or (clip == "jump_start" and index == 0) or (clip == "jump_land" and index == last)):
		return frame_path("idle",0)
	return "res://assets/art/player/motion/%s_%02d.png" % [clip,index+1]

static var _library: SpriteFrames

func build_sprite_frames() -> SpriteFrames:
	if _library:
		return _library
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for key in SHEETS:
		var spec: Dictionary = SHEETS[key]
		frames.add_animation(key)
		frames.set_animation_speed(key, spec.fps)
		frames.set_animation_loop(key, spec.loop)
		for i in range(spec.count):
			var tex := load(frame_path(key,i)) as Texture2D
			frames.add_frame(key,tex)
	_library = frames
	return frames
