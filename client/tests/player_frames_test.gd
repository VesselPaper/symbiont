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
			printerr("[player_frames] 骨架检查就没过，后面的状态切换不再跑")
			quit(1)
			return true
		return false

	# 走起来：帧应该切到奔跑
	if _frame == 60:
		Input.action_press("move_right")
	if _frame == 150:
		var rig = _player.get_node("Body")
		_check(rig.current_sheet() == "run", "跑动时播的是 %s，应为 run" % rig.current_sheet())
		_check(absf(_player.velocity.x) > 150.0, "人跑起来了（vx=%.1f）" % _player.velocity.x)
		Input.action_release("move_right")
	# 停下来：帧应该回到待机
	if _frame == 240:
		var rig = _player.get_node("Body")
		_check(rig.current_sheet() == "idle", "停下后播的是 %s，应为 idle" % rig.current_sheet())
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
	var rig = _player.get_node("Body")
	_check(rig.current_sheet()=="idle","初始姿势")
	_check(not rig.has_node("Grip"),"不使用独立剑模型")
	var poses = load("res://scripts/player/poses.gd")
	var rig_type = load("res://scripts/player/rig.gd")
	var bones = rig_type.new()
	var contacts := {}
	var ok := true
	var low := INF
	var high := -INF
	for i in 150:
		bones.sample("idle",0,Vector2.ZERO,1.0/60.0)
		low = minf(low,bones.neck.y)
		high = maxf(high,bones.neck.y)
	_check(high-low>3,"呼吸有起伏")
	for name in ["walk","run","jump_start","jump_rise","jump_apex","jump_fall","jump_land","dash",
			"attack_side","attack_rise","attack_thrust","attack_down","attack_air","hurt"]:
		for i in 61:
			var p := i/60.0
			var phase := p*(5 if name=="attack_air" else 6) if poses.STRIKES.has(name) else p
			bones.sample(name,phase,Vector2(223,p*1100-550),1.0/60.0)
			for limb in [bones.front_leg,bones.back_leg,bones.front_arm,bones.back_arm]:
				ok = ok and absf(limb.base.distance_to(limb.hinge)-limb.length)<0.005
				ok = ok and absf(limb.hinge.distance_to(limb.end)-limb.length)<0.005
			if poses.STRIKES.has(name) and i==(24 if name=="attack_air" else 30):
				contacts[Vector2i(bones.neck)] = true
			if name in ["walk","run"]:
				ok = ok and absf(maxf(bones.front_leg.end.y,bones.back_leg.end.y)-125)<0.01
	_check(ok,"全动作双臂和双腿骨长稳定，跑步始终有支撑脚")
	_check(contacts.size()==5,"五种攻击的重心和出手轮廓可区分")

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
