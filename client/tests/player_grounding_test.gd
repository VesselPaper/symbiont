extends SceneTree
## 主角踩地校准回归（M5-26）
##   Godot_v4.7.2-stable_win64_console.exe --headless --path client --script res://tests/player_grounding_test.gd
##
## 组长反馈：「主角有些时候看着像悬空在地面上。」两个原因，各钉一条：
##   ① 画的底边和碰撞盒底边没对齐 —— 贴图本身下沿有空行，画出来比碰撞盒高 0.66 单位；
##   ② 待机/走路的起伏写成了"往上抬"，而整幅画（含脚）挂在 Body 上，一抬就离地。
## 这条测试直接量：站在地上、跑动画的时候，**画的底边不许比碰撞盒底边高**。

const SCENE := "res://scenes/player/player.tscn"
## 角色碰撞盒 17×33，中心偏移 -3.5 → 脚底线在 +13
const HALF_HEIGHT := 13.0
## 允许的误差：画的底边可以比脚底线低（踩进地里）到 1.5，但**不能高**过 0.2
const MAX_ABOVE := 0.2
const MAX_BELOW := 1.5
## 手绘奔跑帧自带腾空和落地，组内最低的一帧落地，其余帧最多抬起这么多
const RUN_LIFT := 3.7

var _failed := false

func _initialize() -> void:
	_run()

func _run() -> void:
	await create_timer(0.2).timeout
	var level := Node2D.new()
	level.name = "Level"
	root.add_child(level)
	var ground := StaticBody2D.new()
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(2000, 60)
	col.shape = shape
	col.name = "CollisionShape2D"
	ground.add_child(col)
	ground.position = Vector2(0, 40)
	level.add_child(ground)

	var player: CharacterBody2D = load(SCENE).instantiate()
	player.position = Vector2(0, 0)
	level.add_child(player)
	for _i in range(30):
		await physics_frame
	_check(player.is_on_floor(), "人没落地，测试场景不成立")

	# 量"画的底边"：测量两腿末端在角色坐标中的高度
	var art_bottom := _art_bottom(player)
	print("[grounding] 画的底边 %.2f（脚底线 %.2f）" % [art_bottom, HALF_HEIGHT])
	_check(art_bottom >= HALF_HEIGHT - MAX_ABOVE,
		"画的底边比脚底线高 %.2f（会看着悬空）" % (HALF_HEIGHT - art_bottom))

	# 待机 2 秒：Body 只许往下沉，不许往上抬
	var worst_idle: float = await _sample_body_y(player, 120)
	_check(worst_idle >= -0.05, "待机时身体被抬起了 %.2f（离地）" % worst_idle)

	# 走路 2 秒：同样只许往下
	Input.action_press("move_right")
	var worst_walk: float = await _sample_body_y(player, 120)
	Input.action_release("move_right")
	_check(worst_walk >= -0.05, "走路时身体被抬起了 %.2f（离地）" % worst_walk)

	# 松手减速到走路或待机后，再量一次画的底边：Body 下沉只会让它更低，不会更高
	for _i in range(40):
		await physics_frame
		if str(player.get_node("Body").current_sheet()) == "idle":
			break
	var walk_bottom := _art_bottom(player)
	_check(walk_bottom >= HALF_HEIGHT - MAX_ABOVE,
		"走路时画的底边高于脚底线 %.2f" % (HALF_HEIGHT - walk_bottom))
	_check(walk_bottom <= HALF_HEIGHT + MAX_BELOW,
		"走路时画沉进地里 %.2f，太夸张" % (walk_bottom - HALF_HEIGHT))

	level.queue_free()
	await process_frame
	print("[grounding] %s" % ("PASS" if not _failed else "FAIL"))
	quit(0 if not _failed else 1)

var _pages := {}
var _bottoms := {}

func _art_bottom(player: Node2D) -> float:
	# 检查透明像素的实际边界。直接取已导入的图页，每页只读一次。
	var body = player.get_node("Body")
	var cel: Dictionary = body.drawing()
	var page := int(cel.page)
	var r: Array = cel.rect
	var key := Vector3i(page,r[0],r[1])
	if not _bottoms.has(key):
		if not _pages.has(page):
			var texture: Texture2D = body.CATALOG.get_meta("pages")[page]
			_pages[page] = texture.get_image()
		var image: Image = _pages[page]
		var bottom := 0
		for y in range(int(r[3])-1,-1,-1):
			for x in range(int(r[0]),int(r[0])+int(r[2])):
				if image.get_pixel(x,r[1]+y).a >= 0.5:
					bottom = y+1
					break
			if bottom:
				break
		_bottoms[key] = float(cel.offset[1]) + bottom*float(cel.units)
	return float(_bottoms[key]) + body.position.y

func _sample_body_y(player: Node, frames: int) -> float:
	var worst := 0.0
	var run_grounded := false
	for _i in range(frames):
		await physics_frame
		var art_bottom := _art_bottom(player as Node2D)
		var sheet := str(player.get_node("Body").current_sheet())
		if sheet in ["walk","run"]:
			_check(art_bottom <= HALF_HEIGHT + MAX_BELOW, "奔跑时画沉进地里 %.2f" % (art_bottom-HALF_HEIGHT))
			_check(art_bottom >= HALF_HEIGHT - RUN_LIFT, "奔跑帧抬起超过组内幅度 %.2f" % (HALF_HEIGHT-art_bottom))
			if art_bottom <= HALF_HEIGHT + 0.3:
				run_grounded = true
		else:
			_check(absf(art_bottom-HALF_HEIGHT)<0.2,"脚底应当逐帧贴地")
		var body := player.get_node_or_null("Body") as Node2D
		if body != null:
			worst = minf(worst, body.position.y)
	if str(player.get_node("Body").current_sheet()) in ["walk","run"]:
		_check(run_grounded, "奔跑循环里至少有一帧踩到地面")
	return worst

func _check(ok: bool, msg: String) -> void:
	if not ok:
		push_error("[grounding] " + msg)
		_failed = true
