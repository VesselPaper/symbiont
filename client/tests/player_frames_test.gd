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
			printerr("[player_frames] 帧图检查没有通过，后面的状态切换不再跑")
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
	var low := INF
	var high := -INF
	var seen := {}
	for i in 150:
		rig.pose("idle",0,Vector2.ZERO,1.0/60.0,false)
		var y: float = rig.marker("neck").y
		seen[rig.current_frame()] = true
		low = minf(low,y)
		high = maxf(high,y)
	_check(seen.size()==rig.sheet_info("idle").equipped.size() and high-low>1,"完整呼吸周期应有明显起伏")
	var ok := true
	var count := 0
	var contacts := {}
	for name in ["idle","walk","run","jump_start","jump_rise","jump_apex","jump_fall","jump_land",
			"dash","attack_side","attack_rise","attack_thrust","attack_down","attack_air","attack_glide","attack_high","attack_crown","hurt","rest","collapse"]:
		var sheet: Dictionary = rig.sheet_info(name)
		var striking := sheet.has("phase")
		var n: int = sheet.equipped.size()
		count += n
		ok = ok and n>0 and sheet.unarmed.size()==n
		for i in n:
			rig.select_frame(name,i,false)
			var plain: Dictionary = rig.drawing()
			rig.select_frame(name,i,true)
			var equipped: Dictionary = rig.drawing()
			if name in ["rest","jump_apex","jump_fall","dash"]:
				ok = ok and plain.ink!=equipped.ink or (ok and name=="jump_fall" and i==0)
			else:
				ok = ok and plain.neck == equipped.neck and plain.eye == equipped.eye
				ok = ok and plain.hand == equipped.hand and plain.mount == equipped.mount
			ok = ok and (not striking or sheet.unarmed[i]==sheet.equipped[i])
			ok = ok and rig.current_frame()==i
		if striking:
			var air: bool = name in ["attack_air","attack_glide","attack_high"]
			var rest: int = rig.sheet_info("jump_fall" if air else "idle").equipped[0]
			ok = ok and sheet.equipped[0]==rest and sheet.equipped[-1]==rest
			var contact := 2.0 if name=="attack_air" else 3.0
			rig.pose(name,contact,Vector2.ZERO,0,true)
			contacts[rig.marker("neck")] = true
			ok = ok and rig.glow.position == rig.marker("eye")
			var held: int = rig.current_frame()
			rig.pose(name,contact,Vector2.ZERO,.1,true)
			ok = ok and rig.current_frame()==held
	_check(ok and count>=85,"整帧切换、拾剑对位、攻击首尾和停顿稳定")
	_check(contacts.size()==8,"八种出手轮廓可区分")
	_check_drawn_counts()
	rig.reset_pose()
	rig.pose("jump_start",0,Vector2(250,-600),0,true)
	var start: Dictionary = rig.sheet_info("jump_start")
	_check(rig.current_sheet()=="jump_start" and rig.current_frame()==0,"起跳从第一帧起步")
	_check(start.equipped[0]==rig.sheet_info("idle").equipped[0] or start.equipped[0]==rig.sheet_info("hurt").equipped[0],"起跳从站姿开始")
	_check(start.variants.running.equipped.size()==start.equipped.size(),"跑跳沿用同一组跳跃帧")
	rig.pose("attack_air",2,Vector2(0,450),0,true)
	rig.pose("jump_land",0,Vector2.ZERO,0,true)
	var land: Dictionary = rig.sheet_info("jump_land")
	_check(rig.current_sheet()=="jump_land" and land.variants.plunge.equipped.size()==land.equipped.size(),"下劈落地沿用落地帧")
	rig.reset_pose()
	rig.pose("idle",0,Vector2.ZERO,0,false)

func _check_drawn_counts() -> void:
	var rig = _player.get_node("Body")
	var minimum := {
		"idle":4,"walk":8,"run":8,"jump_start":3,"jump_rise":3,"jump_apex":2,"jump_fall":3,"jump_land":4,
		"attack_side":6,"attack_rise":6,"attack_thrust":6,"attack_down":5,"attack_air":5,"attack_glide":5,"attack_high":9,"attack_crown":9,"dash":4,
		"well_fall":4,"well_impact":4,"well_breath":3,"well_wake":12,"offer":10,"rest":4,"collapse":5,"hurt":5}
	var drawings := {}
	var records: Array = rig.CATALOG.get_meta("frames")
	for name in minimum:
		var row: Dictionary = rig.sheet_info(name)
		var inks := {}
		for id in row.equipped:
			inks[records[id].ink] = true
			drawings[records[id].ink] = true
		_check(inks.size() >= minimum[name] and row.unarmed.size()==row.equipped.size(), name+" 独立整身原画")
	_check(drawings.size()>=92 and rig.find_children("*","Skeleton2D").is_empty(),"整身帧片不依赖骨骼")
	_check(rig.sheet_info("idle").unarmed[0]!=rig.sheet_info("idle").equipped[0],"拾取武器前剑柄隐藏")
	_check(rig.sheet_info("walk").equipped!=rig.sheet_info("run").equipped,"步态独立")
	_check(rig.sheet_info("attack_thrust").equipped!=rig.sheet_info("attack_side").equipped,"前刺单独绘制")

func _check_life_cycle() -> void:
	var eye := _player.get_node_or_null("Body/EyeGlow") as PointLight2D
	_check(eye != null, "身体上有眼光 EyeGlow")
	if eye == null:
		return
	_check(eye.energy > 0.1, "活着的时候眼光亮着（%.2f）" % eye.energy)
	_player.call("_die")
	_check(root.find_children("*Helmet*","Node2D").is_empty(),"死亡没有遗留会悬浮的头盔节点")
	_check(eye.energy <= 0.01, "死亡后眼光熄灭（%.2f）" % eye.energy)
	_player.call("_respawn")
	_check(eye.energy > 0.1, "复活后眼光重新亮起（%.2f）" % eye.energy)
	# 复活后身体必须重新可见：死亡动画会把它藏起来
	_check((_player.get_node("Body") as Node2D).visible, "复活后身体重新可见")
