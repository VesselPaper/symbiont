"""起步与停步的档位回归：先走起来，速度够了才跑；停下来先退回走，再站住。

加速度放慢以后，0 到满速要 0.36 秒、松手到停要 0.28 秒，中间那一段必须看得见行走。
这条测试按住方向键逐帧记动作切换顺序，松手再记一遍，顺序错了就报错。

跑法：
  Godot_v4.7.2-stable_win64_console.exe --headless --path client --script res://tests/player_gait_test.gd
"""

extends SceneTree

const PLAYER := "res://scenes/player/player.tscn"

var _player: CharacterBody2D
var _frame := 0
var _failed := false
var _start_order: Array[String] = []
var _stop_order: Array[String] = []
var _vx_at_run := -1.0

func _initialize() -> void:
	print("[gait] 开始")

func _check(ok: bool, msg: String) -> void:
	if ok:
		print("  ok  ", msg)
	else:
		_failed = true
		printerr("  FAIL " + msg)

func _sheet() -> String:
	var body := _player.get_node_or_null("Body")
	if body == null or not body.has_method("current_sheet"):
		return ""
	return str(body.call("current_sheet"))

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

	if _frame == 40:
		_check(_sheet() == "idle", "站着的时候是待机（%s）" % _sheet())
		Input.action_press("move_right")
		return false

	# 起步：逐帧记动作出现的先后
	if _frame > 40 and _frame <= 160:
		var now := _sheet()
		if _start_order.is_empty() or _start_order[-1] != now:
			_start_order.append(now)
			if now == "run" and _vx_at_run < 0.0:
				_vx_at_run = absf(_player.velocity.x)
		return false

	if _frame == 161:
		_check(_start_order.has("walk"), "起步先播行走（顺序 %s）" % str(_start_order))
		_check(_start_order.has("run"), "速度够了会切奔跑（顺序 %s）" % str(_start_order))
		if _start_order.has("walk") and _start_order.has("run"):
			_check(_start_order.find("walk") < _start_order.find("run"),
				"行走在奔跑之前出现（顺序 %s）" % str(_start_order))
		_check(_vx_at_run >= 185.0, "切奔跑时的速度够快（vx=%.0f）" % _vx_at_run)
		Input.action_release("move_right")
		return false

	# 停步：同样逐帧记
	if _frame > 161 and _frame <= 280:
		var now := _sheet()
		if _stop_order.is_empty() or _stop_order[-1] != now:
			_stop_order.append(now)
		return false

	if _frame == 281:
		_check(_stop_order.has("walk"), "停下来先退回行走（顺序 %s）" % str(_stop_order))
		_check(_stop_order.size() > 0 and _stop_order[-1] == "idle", "最后站住（顺序 %s）" % str(_stop_order))
		if _stop_order.has("run") and _stop_order.has("walk"):
			_check(_stop_order.find("run") < _stop_order.find("walk"),
				"奔跑先退回行走再站住（顺序 %s）" % str(_stop_order))
		_player.queue_free()
		print("[gait] %s" % ("PASS" if not _failed else "FAIL"))
		quit(0 if not _failed else 1)
	return false
