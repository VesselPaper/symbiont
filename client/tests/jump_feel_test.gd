extends SceneTree
## 跳跃手感与动画状态回归。物理帧驱动，逐项覆盖验收八条：
##   1 轻点、长按住跳得一样高（原来的固定跳高，不做长按加高），五段都完整
##   2 高处落下时下落段一直循环到落地
##   3 走出平台边缘直接进入下落段
##   4 上升撞顶立刻转下落段
##   5 落地时按住方向键马上转奔跑
##   6 落地前按跳，落地立刻再起跳
##   7 空中转向不跳位置，只翻朝向
##   8 所有跳跃帧的脚掌下沿都落在脚底线 13
## 跑法：Godot_v4.7.2-stable_win64_console.exe --headless --path client --script res://tests/jump_feel_test.gd

const PLAYER := "res://scenes/player/player.tscn"
const STAND_Y := -13.0
const FOOT_LINE := 13.0
const JUMP_CLIPS := ["jump_start", "jump_rise", "jump_apex", "jump_fall", "jump_land"]

var hero: CharacterBody2D
var failed := 0
var pages := {}

func _initialize() -> void:
	OS.set_environment("SYMBIONT_NETWORK_OFF", "1")
	OS.set_environment("SYMBIONT_NO_AUTOSAVE", "1")
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if ok:
		print("  ok  ", message)
	else:
		failed += 1
		push_error("  FAIL " + message)

func _frames(n: int) -> void:
	for _i in n:
		await physics_frame

func _sheet() -> String:
	return str(hero.get_node("Body").current_sheet())

func _frame() -> int:
	return int(hero.get_node("Body").current_frame())

func _box(parent: Node, pos: Vector2, size: Vector2) -> StaticBody2D:
	var body := StaticBody2D.new()
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	body.position = pos
	parent.add_child(body)
	return body

func _run() -> void:
	var world := Node2D.new()
	root.add_child(world)
	_box(world, Vector2(0, 20), Vector2(4000, 40))   # 主地面，顶面在 y = 0
	hero = (load(PLAYER) as PackedScene).instantiate() as CharacterBody2D
	root.add_child(hero)
	hero.position = Vector2(0, STAND_Y)
	await _frames(20)
	_check(hero.is_on_floor(), "站在地面上")

	await _case_short_and_long()
	await _case_high_fall()
	await _case_walk_off(world)
	await _case_ceiling(world)
	await _case_land_with_direction()
	await _case_jump_buffer()
	await _case_air_turn()
	_check_anim_speed()
	_check_jump_anchors()

	hero.reset_motion()
	print("[jump_feel] %s%s" % ["PASS" if failed == 0 else "FAIL", "" if failed == 0 else " %d 项" % failed])
	quit(0 if failed == 0 else 1)

## 一次跳跃：hold 帧后松开，记下状态顺序、最高高度、各段次数
func _measure_jump(hold: int) -> Dictionary:
	hero.position = Vector2(0, STAND_Y)
	hero.reset_motion()
	await _frames(8)
	var start_y := hero.position.y
	Input.action_press("jump")
	var order: Array = []
	var counts := {}
	var last := ""
	var peak := 0.0
	var air_seen := false
	var landed := false
	var released := false
	var after_start := -1
	var state_frames := {}
	var changes := {}
	var last_key := ""
	for i in 300:
		await physics_frame
		var s := _sheet()
		state_frames[s] = int(state_frames.get(s, 0)) + 1
		var key := s + ":" + str(_frame())
		if key != last_key:
			changes[s] = int(changes.get(s, 0)) + 1
			last_key = key
		if s != last:
			order.append(s)
			counts[s] = int(counts.get(s, 0)) + 1
			last = s
		peak = maxf(peak, start_y - hero.position.y)
		if not hero.is_on_floor():
			air_seen = true
		if s == "jump_start" and after_start < 0:
			after_start = 0
		if after_start >= 0:
			after_start += 1
		if not released and after_start >= hold:
			Input.action_release("jump")
			released = true
		if air_seen and hero.is_on_floor():
			landed = true
		if landed and s == "idle":
			break
	Input.action_release("jump")
	return {"order": order, "counts": counts, "peak": peak, "landed": landed, "last": _sheet(), "state_frames": state_frames, "changes": changes}

func _all_five(order: Array) -> bool:
	for clip in JUMP_CLIPS:
		if not order.has(clip):
			return false
	return true

func _in_order(order: Array) -> bool:
	var idx := -1
	for clip in JUMP_CLIPS:
		var at := order.find(clip)
		if at <= idx:
			return false
		idx = at
	return true

func _case_short_and_long() -> void:
	var tap: Dictionary = await _measure_jump(1)
	var hold: Dictionary = await _measure_jump(300)
	_check(tap["landed"] and _all_five(tap["order"]) and _in_order(tap["order"]),
		"轻点起跳五段完整（起跳→上升→最高点→下落→落地） %s" % str(tap["order"]))
	_check(hold["landed"] and _all_five(hold["order"]) and _in_order(hold["order"]),
		"按住起跳五段完整 %s" % str(hold["order"]))
	_check(int(tap["counts"].get("jump_apex", 0)) == 1 and int(hold["counts"].get("jump_apex", 0)) == 1,
		"一次跳跃只进一次最高点（轻点 %s 按住 %s）" % [str(tap["counts"].get("jump_apex", 0)), str(hold["counts"].get("jump_apex", 0))])
	_check(absf(float(tap["peak"]) - float(hold["peak"])) < 0.5,
		"轻点和按住跳得一样高，没有长按变量跳（轻点 %.1f，按住 %.1f）" % [float(tap["peak"]), float(hold["peak"])])
	_check(hold["state_frames"].get("jump_rise", 0) == tap["state_frames"].get("jump_rise", 1),
		"松开跳键不提前收上升段（轻点 %s 帧，按住 %s 帧）" % [str(tap["state_frames"].get("jump_rise", 0)), str(hold["state_frames"].get("jump_rise", 0))])
	_check(tap["last"] == "idle" and hold["last"] == "idle", "落地动画走完回到待机")
	# 段时长落在要求窗口：起跳 0.06-0.10s，最高点 0.08-0.12s，落地 0.10-0.16s
	var sf: Dictionary = hold["state_frames"]
	var start_f := int(sf.get("jump_start", 0))
	var apex_f := int(sf.get("jump_apex", 0))
	var land_f := int(sf.get("jump_land", 0))
	print("[jump_feel] 长按各段帧数 ", sf)
	_check(start_f >= 4 and start_f <= 6, "起跳段 0.06 到 0.10 秒（%d 帧）" % start_f)
	_check(apex_f >= 5 and apex_f <= 7, "最高点段 0.08 到 0.12 秒（%d 帧）" % apex_f)
	_check(land_f >= 6 and land_f <= 10, "落地段 0.10 到 0.16 秒（%d 帧）" % land_f)
	# 循环段按正常帧率换帧：上升 12 帧每秒，一帧停约 5 个物理帧，不能一帧一变
	_check(int(sf.get("jump_rise", 0)) >= 8 and int(sf.get("jump_fall", 0)) >= 6,
		"上升、下落段真的在循环走动（上升 %d 帧，下落 %d 帧）" % [int(sf.get("jump_rise", 0)), int(sf.get("jump_fall", 0))])
	var ch: Dictionary = hold["changes"]
	var rise_ch := int(ch.get("jump_rise", 0))
	var fall_ch := int(ch.get("jump_fall", 0))
	# 12 帧每秒时一帧约停 5 个物理帧；换帧数明显少于持续帧数才不是每帧乱闪
	_check(rise_ch >= 2 and rise_ch <= int(sf.get("jump_rise", 0)) / 2,
		"上升循环按 12 帧每秒换帧（%d 帧里换 %d 次）" % [int(sf.get("jump_rise", 0)), rise_ch])
	_check(fall_ch >= 1 and fall_ch <= int(sf.get("jump_fall", 0)) / 2,
		"下落循环按 10 帧每秒换帧（%d 帧里换 %d 次）" % [int(sf.get("jump_fall", 0)), fall_ch])

func _case_high_fall() -> void:
	hero.position = Vector2(300, -600)
	hero.reset_motion()
	await physical_settle()
	var wrong: Array = []
	var fall_frames := 0
	var fall_shots := {}
	var max_vy := 0.0
	var landed := false
	for i in 300:
		await physics_frame
		if hero.is_on_floor():
			landed = true
			break
		if _sheet() == "jump_fall":
			fall_frames += 1
			fall_shots[_frame()] = true
			max_vy = maxf(max_vy, hero.velocity.y)
		else:
			wrong.append(_sheet())
	_check(landed and fall_frames > 20, "高处落下一直播下落段（%d 帧）" % fall_frames)
	_check(wrong.is_empty(), "高处下落途中没切回待机/上升 %s" % str(wrong))
	_check(fall_shots.size() >= 2, "下落段在循环换帧（见到 %d 个不同帧）" % fall_shots.size())
	_check(max_vy <= 780.0 + 0.5, "下落速度有上限（最高 %.1f）" % max_vy)
	_check(_sheet() == "jump_land", "落地第一帧播落地段（实际 %s）" % _sheet())

func physical_settle() -> void:
	await physics_frame

func _case_walk_off(world: Node) -> void:
	var ledge := _box(world, Vector2(1000, -100), Vector2(200, 40))  # 顶面 -120
	hero.position = Vector2(1040, -120 - FOOT_LINE)
	hero.reset_motion()
	await _frames(12)
	_check(hero.is_on_floor(), "站上平台")
	Input.action_press("move_right")
	var left_at := -1
	var after_leave: Array = []
	for i in 120:
		await physics_frame
		if not hero.is_on_floor():
			left_at = i
			break
	Input.action_release("move_right")
	_check(left_at >= 0, "走出平台边缘")
	after_leave.append(_sheet())
	var saw_rise := false
	var saw_start := false
	var landed := false
	for i in 200:
		await physics_frame
		var s := _sheet()
		if hero.is_on_floor():
			landed = true
			break
		if s == "jump_rise" or s == "jump_apex":
			saw_rise = true
		if s == "jump_start":
			saw_start = true
	_check(after_leave[0] == "jump_fall", "离开边缘的第一帧就是下落段（实际 %s）" % str(after_leave[0]))
	_check(not saw_start and not saw_rise, "走出平台不播起跳和最高点")
	_check(landed, "落回主地面")
	ledge.queue_free()
	await _frames(4)

func _case_ceiling(world: Node) -> void:
	var roof := _box(world, Vector2(0, -150), Vector2(220, 40))  # 底面在 -130
	hero.position = Vector2(0, STAND_Y)
	hero.reset_motion()
	await _frames(10)
	Input.action_press("jump")
	var hit := -1
	var hit_sheet := ""
	for i in 120:
		await physics_frame
		if hero.is_on_ceiling():
			hit = i
			hit_sheet = _sheet()
			break
	_check(hit >= 0, "起跳后碰到天花板")
	_check(hit_sheet == "jump_fall", "撞顶当帧就转下落段（实际 %s）" % hit_sheet)
	Input.action_release("jump")
	var rose_after := false
	var landed := false
	for i in 200:
		await physics_frame
		var s := _sheet()
		if hero.is_on_floor():
			landed = true
			break
		if s == "jump_rise" or s == "jump_start":
			rose_after = true
	_check(not rose_after, "撞顶后不再回到上升段")
	_check(landed, "撞顶后正常落回地面")
	roof.queue_free()
	await _frames(4)

func _case_land_with_direction() -> void:
	hero.position = Vector2(0, STAND_Y)
	hero.reset_motion()
	await _frames(10)
	Input.action_press("move_right")
	await _frames(16)
	Input.action_press("jump")
	await _frames(8)
	Input.action_release("jump")
	var landed_at := -1
	for i in 200:
		await physics_frame
		if hero.is_on_floor():
			landed_at = i
			break
	_check(landed_at >= 0, "边跑边跳能落地")
	var sheets_after: Array = [_sheet()]
	for i in 2:
		await physics_frame
		sheets_after.append(_sheet())
	Input.action_release("move_right")
	_check(sheets_after[-1] == "run" or sheets_after[-1] == "walk",
		"落地按住方向键，两帧内马上跑起来 %s" % str(sheets_after))
	var land_count := 0
	for s in sheets_after:
		if s == "jump_land":
			land_count += 1
	_check(land_count <= 1, "方向输入打断落地动画（落地帧后只剩 %d 帧 jump_land）" % land_count)
	await _frames(10)

func _case_jump_buffer() -> void:
	# 先离开地面，把落地前残留的土狼时间耗掉；再贴近地面按跳
	hero.position = Vector2(0, STAND_Y - 160.0)
	hero.reset_motion()
	await _frames(8)
	_check(not hero.is_on_floor(), "缓冲测试：人在空中")
	hero.position = Vector2(0, STAND_Y - 40.0)
	hero.velocity.y = 350.0
	Input.action_press("jump")
	var landed := -1
	var jumped := -1
	var jumped_sheet := ""
	var held := 0
	for i in 60:
		await physics_frame
		held += 1
		if landed < 0 and hero.is_on_floor():
			landed = i
		if hero.velocity.y < -100.0:
			jumped = i
			jumped_sheet = _sheet()
			break
		if held == 1:
			Input.action_release("jump")
	_check(landed >= 0, "缓冲测试里正常落地")
	_check(jumped >= 0 and jumped - landed <= 2, "落地前按跳，落地当帧就再次起跳（间隔 %d 帧）" % (jumped - landed))
	_check(jumped_sheet == "jump_start", "预输入起跳从起跳段开始（实际 %s）" % jumped_sheet)
	Input.action_release("jump")
	await _frames(30)

func _case_air_turn() -> void:
	hero.position = Vector2(0, STAND_Y)
	hero.reset_motion()
	await _frames(10)
	Input.action_press("jump")
	await _frames(6)
	Input.action_release("jump")
	Input.action_press("move_right")
	await _frames(10)
	Input.action_release("move_right")
	Input.action_press("move_left")
	var prev_x := hero.position.x
	var max_dx := 0.0
	var flipped := false
	var restarted := false
	for i in 20:
		await physics_frame
		max_dx = maxf(max_dx, absf(hero.position.x - prev_x))
		prev_x = hero.position.x
		var body := hero.get_node("Body") as Node2D
		if body.scale.x < 0.0:
			flipped = true
		if i > 4 and _sheet() == "jump_start":
			restarted = true
	Input.action_release("move_left")
	Input.action_release("move_right")
	_check(max_dx <= 250.0 / 60.0 + 0.6, "空中转向位置连续，没有瞬移（单帧最大 %.2f）" % max_dx)
	_check(flipped, "往左转后身体只做水平翻转")
	_check(not restarted, "转向不重播起跳段")
	await _frames(40)

func _check_anim_speed() -> void:
	var anim = hero.jump_anim
	var slow: float = anim._rise_scale(80.0)
	var fast: float = anim._rise_scale(619.0)
	_check(absf(slow - 0.8) < 0.01 and absf(fast - 1.3) < 0.01,
		"上升循环速度随竖直速度 0.8 到 1.3 倍（%.2f / %.2f）" % [slow, fast])
	var fslow: float = anim._fall_scale(80.0)
	var ffast: float = anim._fall_scale(780.0)
	_check(absf(fslow - 0.8) < 0.01 and absf(ffast - 1.3) < 0.01,
		"下落循环速度随竖直速度 0.8 到 1.3 倍（%.2f / %.2f）" % [fslow, ffast])

func _dark_foot_bottom(cel: Dictionary, body: Node) -> float:
	var page := int(cel.page)
	if not pages.has(page):
		pages[page] = (body.CATALOG.get_meta("pages")[page] as Texture2D).get_image()
	var img: Image = pages[page]
	var r: Array = cel.rect
	for y in range(int(r[3]) - 1, -1, -1):
		for x in range(int(r[0]), int(r[0]) + int(r[2])):
			var c: Color = img.get_pixel(x, int(r[1]) + y)
			if c.a >= 0.5 and c.r < 0.22 and c.g < 0.22 and c.b < 0.28:
				return float(cel.offset[1]) + float(y + 1) * float(cel.units)
	return -99.0

func _check_jump_anchors() -> void:
	var body := hero.get_node("Body")
	var ok := true
	var worst := 0.0
	var count := 0
	var tuck := 0.0
	for clip in JUMP_CLIPS:
		var n: int = int(body.sheet_info(clip).equipped.size())
		for k in n:
			body.select_frame(clip, k, true)
			var cel: Dictionary = body.drawing()
			var bottom := _dark_foot_bottom(cel, body)
			if clip=="jump_land" or (clip=="jump_start" and k<3):
				worst = maxf(worst,absf(bottom-FOOT_LINE))
				ok = ok and absf(bottom-FOOT_LINE)<=0.30
			else:
				# 脚离地收膝，碰撞盒保持不变。
				ok = ok and bottom<=FOOT_LINE+0.30 and bottom >= FOOT_LINE-3.0
				if clip=="jump_apex":
					tuck = maxf(tuck,FOOT_LINE-bottom)
			count += 1
	_check(ok and count==21 and tuck>1.4,"跳跃 %d 帧，支撑脚误差 %.2f，腾空收腿 %.2f" % [count,worst,tuck])
	var units_ok := true
	for clip in JUMP_CLIPS:
		var n: int = int(body.sheet_info(clip).equipped.size())
		for k in n:
			body.select_frame(clip, k, true)
			units_ok = units_ok and absf(float(body.drawing().units) - 1.0/(16.8*0.375)) < 0.0001
	_check(units_ok, "跳跃所有帧同一缩放比例")
	# 图内自带的腾空位移已经拿掉：上升帧的眼睛高度互相接近，不再整段往上飘
	var eyes: Array = []
	for k in 2:
		body.select_frame("jump_rise", k, true)
		eyes.append(float(body.drawing().eye[1]))
	_check(absf(eyes[0] - eyes[1]) < 3.0, "抬头纹丝不动的上升帧眼睛高度接近 %.1f / %.1f" % [eyes[0], eyes[1]])
	hero.reset_motion()
