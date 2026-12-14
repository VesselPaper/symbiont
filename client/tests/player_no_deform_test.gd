"""角色本体不变形回归（2026-12）。

帧动画路线下，游戏层不允许再改角色本体：不旋转、不压扁拉长、不缩放。
水平方向只有朝向翻转（scale.x 取正负一），竖直方向永远是 1:1。
这里把每个状态都过一遍，逐帧采样 Body 的 rotation 与 scale，有任何一个越界就算失败。

跑法：
  Godot_v4.7.2-stable_win64_console.exe --headless --path client --script res://tests/player_no_deform_test.gd
"""

extends SceneTree

const PLAYER := "res://scenes/player/player.tscn"

var _player: CharacterBody2D
var _frame := 0
var _fail := 0
var _samples := 0

func _check(ok: bool, msg: String) -> void:
	if ok:
		print("  ok  ", msg)
	else:
		_fail += 1
		printerr("  FAIL ", msg)

func _initialize() -> void:
	print("[no_deform] 开始")

func _sample(tag: String) -> void:
	var body := _player.get_node("Body") as Node2D
	_samples += 1
	var rot := absf(body.rotation)
	var sy := absf(body.scale.y)
	var sx := absf(body.scale.x)
	if rot > 0.001 or absf(sy - 1.0) > 0.001 or absf(sx - 1.0) > 0.001:
		_fail += 1
		printerr("  FAIL %s：角色本体被变形 rotation=%.3f scale=(%.3f, %.3f)" % [tag, body.rotation, sx, sy])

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
		_player.set("has_weapon", true)
		return false

	# 待机
	if _frame > 10 and _frame < 40:
		_sample("待机")
	# 走路
	if _frame == 40:
		Input.action_press("move_right")
	if _frame > 45 and _frame < 90:
		_sample("跑动")
	if _frame == 90:
		Input.action_release("move_right")
	# 攻击三段
	if _frame == 110:
		_player.set("_attack_cooldown_timer", 0.0)
		_player.call("_start_side_slash", 0)
	if _frame > 110 and _frame < 150:
		_sample("横劈")
	if _frame == 150:
		_player.set("_attack_cooldown_timer", 0.0)
		_player.call("_start_side_slash", 1)
	if _frame > 150 and _frame < 190:
		_sample("上撩")
	if _frame == 190:
		_player.set("_attack_cooldown_timer", 0.0)
		_player.call("_start_side_slash", 2)
	if _frame > 190 and _frame < 230:
		_sample("前刺")
	# 跳跃
	if _frame == 240 and _player.is_on_floor():
		Input.action_press("jump")
	if _frame == 244:
		Input.action_release("jump")
	if _frame > 240 and _frame < 330:
		_sample("空中")
	# 受击
	if _frame == 340:
		_player.call("take_damage", 1)
	if _frame > 340 and _frame < 360:
		_sample("受击")
	# 死亡与复活
	if _frame == 370:
		_player.call("_die")
	if _frame > 370 and _frame < 450:
		_sample("死亡")
	if _frame == 450:
		_player.call("_respawn")
	if _frame > 450 and _frame < 480:
		_sample("复活")
	# 休息
	if _frame == 490:
		_player.call("sit_rest", 2.0)
	if _frame > 490 and _frame < 600:
		_sample("休息")
	if _frame == 600:
		print("[no_deform] 采样 %d 次，越界 %d 次" % [_samples, _fail])
		_player.queue_free()
		if _fail == 0:
			print("[no_deform] PASS")
			quit(0)
		else:
			printerr("[no_deform] FAIL %d 项" % _fail)
			quit(1)
	return false
