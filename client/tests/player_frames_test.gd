"""玩家帧动画接入回归（M6）。

主角改成整帧路线以后，几件事必须一直成立：
  1 身体是 AnimatedSprite2D，帧由 frame_anim 的动作表拼出来，十四套动作都在；
  2 同一套动作的帧共用一张画布，脚底线都落在这一套的 ground 行，否则角色会浮起来或者踩进地里；
  3 站着播待机、走起来切奔跑、停下来切回待机；
  4 受击无敌的闪烁作用在身体上，死亡后眼光熄灭、复活后点亮。

画布、脚底和蓝眼列取自 frame_anim 的动作表。

关于输出：每条断言的信息都写成"通过时成立的事实"（例如"两套帧都在"），
失败时同一句话就是问题描述，不会出现"测试失败却打印一句否定句"这种读反的情况。

跑法：
  Godot_v4.7.2-stable_win64_console.exe --headless --path client --script res://tests/player_frames_test.gd
"""

extends SceneTree

const PLAYER := "res://scenes/player/player.tscn"

var _player: CharacterBody2D
var _frame := 0
var _fail := 0

func _check(ok: bool, msg: String) -> void:
	if ok:
		print("  ok  ", msg)
	else:
		_fail += 1
		printerr("  FAIL ", msg)

func _initialize() -> void:
	print("[player_frames] 开始")

func _physics_process(_delta: float) -> bool:
	_frame += 1
	if _frame == 2:
		var ground := StaticBody2D.new()
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(6000, 40)
		col.shape = shape
		ground.add_child(col)
		ground.position = Vector2(0, 0)
		root.add_child(ground)
		_player = (load(PLAYER) as PackedScene).instantiate() as CharacterBody2D
		root.add_child(_player)
		_player.global_position = Vector2(0, -70)
		return false

	if _frame == 30:
		_check_frames()
		if _fail != 0:
			printerr("[player_frames] 帧资源检查就没过，后面的状态切换不再跑")
			quit(1)
			return true
		return false

	# 走起来：帧应该切到奔跑
	if _frame == 60:
		Input.action_press("move_right")
	if _frame == 150:
		var sprite := _player.get_node("Body/Sprite") as AnimatedSprite2D
		_check(sprite.animation == "run", "跑动时播的是 %s，应为 run" % sprite.animation)
		_check(absf(_player.velocity.x) > 150.0, "人跑起来了（vx=%.1f）" % _player.velocity.x)
		Input.action_release("move_right")
	# 停下来：帧应该回到待机
	if _frame == 240:
		var sprite := _player.get_node("Body/Sprite") as AnimatedSprite2D
		_check(sprite.animation == "idle", "停下后播的是 %s，应为 idle" % sprite.animation)
		_check_life_cycle()
		_player.queue_free()
		if _fail == 0:
			print("[player_frames] PASS")
			quit(0)
		else:
			printerr("[player_frames] FAIL %d 项" % _fail)
			quit(1)
	return false

func _check_frames() -> void:
	var sprite := _player.get_node_or_null("Body/Sprite") as AnimatedSprite2D
	_check(sprite != null, "身体上有帧精灵 Sprite")
	if sprite == null:
		return
	var frames := sprite.sprite_frames
	_check(frames != null, "帧精灵挂了帧序列")
	if frames == null:
		return
	var body := _player.get_node("Body")
	var grounded := ["idle", "walk", "run", "jump_start", "jump_land"]
	var idle_eye_rows: Array[float] = []
	for anim in [
		"idle", "walk", "run", "dash", "jump_start", "jump_rise", "jump_apex", "jump_fall", "jump_land",
		"attack_side", "attack_rise", "attack_thrust", "attack_down", "attack_air", "hurt",
	]:
		_check(frames.has_animation(anim), "帧序列里有动作 %s" % anim)
		if not frames.has_animation(anim):
			continue
		var info: Dictionary = body.call("sheet_info", anim)
		_check(not info.is_empty(), "%s 在动作表里有画布参数" % anim)
		if info.is_empty():
			continue
		var canvas: Vector2i = info["canvas"]
		var ground := int(info["ground"])
		var origin: Vector2i = info["origin"]
		_check((sprite.position + Vector2(origin) * sprite.scale).length() < 0.01,
			"%s 使用躯干原点" % anim)
		_check(frames.get_frame_count(anim) == int(info["count"]),
			"%s 帧数等于动作表登记帧数 %d" % [anim, info["count"]])
		for i in range(frames.get_frame_count(anim)):
			var tex := frames.get_frame_texture(anim, i)
			_check(tex != null, "%s 第 %d 帧有贴图" % [anim, i + 1])
			if tex == null:
				continue
			_check(Vector2i(tex.get_size()) == canvas,
				"%s 第 %d 帧尺寸 %s 等于这一组的共用画布 %s" % [anim, i + 1, str(tex.get_size()), str(canvas)])
			var used := tex.get_image().get_used_rect()
			if anim == "run":
				_check(tex != frames.get_frame_texture("walk", i % 4), "小跑有独立步态")
			if grounded.has(anim):
				_check(used.position.y + used.size.y == ground,
					"%s 第 %d 帧脚底线在 %d，应在 %d" % [anim, i + 1, used.position.y + used.size.y, ground])
			if anim == "idle":
				idle_eye_rows.append(_eye_center(tex).y)
	if idle_eye_rows.size() == 4:
		_check(idle_eye_rows[1] < idle_eye_rows[0] and idle_eye_rows[2] > idle_eye_rows[1]
			and idle_eye_rows[3] - idle_eye_rows[1] >= 5.0,
			"待机包含吸气抬升、呼气回落和最低点")
	for anim in frames.get_animation_names():
		if anim not in ["idle","walk"]:
			var unique := {}
			for j in range(frames.get_frame_count(anim)):
				unique[frames.get_frame_texture(anim,j)] = true
			_check(unique.size() >= 3,"%s 有独立动作帧" % anim)
	var standing := frames.get_frame_texture("idle", 0)
	var falling := frames.get_frame_texture("jump_fall", 0)
	for anim in ["attack_side", "attack_rise", "attack_thrust", "attack_down", "attack_air", "hurt"]:
		var expected := falling if anim == "attack_air" else standing
		var last := frames.get_frame_count(anim) - 1
		_check(last >= 0 and frames.get_frame_texture(anim, 0) == expected
			and frames.get_frame_texture(anim, last) == expected, "%s 的首尾共用衔接姿势" % anim)
	var land_end := frames.get_frame_count("jump_land") - 1
	_check(frames.get_frame_texture("jump_start", 0) == standing
		and land_end >= 0 and frames.get_frame_texture("jump_land", land_end) == standing,
		"起跳与落地复用同一站姿衔接")
	_check(sprite.animation == "idle", "没在动的时候播的是 idle")

## 蓝眼是整帧图里饱和度最高的青色区域。
func _eye_center(tex: Texture2D) -> Vector2:
	var img := tex.get_image()
	var sum := Vector2.ZERO
	var count := 0
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			var c := img.get_pixel(x, y)
			if c.a >= 0.7 and c.b >= 0.81 and c.g >= 0.63 and c.b - c.r >= 0.13:
				sum += Vector2(x, y)
				count += 1
	return sum / count if count > 0 else Vector2(-999, -999)

func _check_life_cycle() -> void:
	var eye := _player.get_node_or_null("Body/EyeGlow") as PointLight2D
	_check(eye != null, "身体上有眼光 EyeGlow")
	if eye == null:
		return
	_check(eye.energy > 0.1, "活着的时候眼光亮着（%.2f）" % eye.energy)
	_player.call("_die")
	_check(eye.energy <= 0.01, "死亡后眼光熄灭（%.2f）" % eye.energy)
	_player.call("_respawn")
	_check(eye.energy > 0.1, "复活后眼光重新亮起（%.2f）" % eye.energy)
	# 复活后身体必须重新可见：死亡动画会把它藏起来
	_check((_player.get_node("Body") as Node2D).visible, "复活后身体重新可见")
