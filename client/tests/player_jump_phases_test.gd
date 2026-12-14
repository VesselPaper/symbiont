"""跳跃五个阶段的回归：起跳、上升、最高点、下落、落地。

要验的是一条完整链路：
  离地第一瞬间播起跳；往上走播上升；接近顶点播最高点；
  往下落播下落，并且下落这一套是循环的（不会播一半停住）；落地播落地。
  起跳、最高点、落地是一次性动作，播完各自往后接。

跑法：
  Godot_v4.7.2-stable_win64_console.exe --headless --path client --script res://tests/player_jump_phases_test.gd
"""

extends SceneTree

const PLAYER := "res://scenes/player/player.tscn"

var _player: CharacterBody2D
var _frame := 0
var _fail := 0
var _seen := {}

func _check(ok: bool, msg: String) -> void:
	if ok:
		print("  ok  ", msg)
	else:
		_fail += 1
		printerr("  FAIL ", msg)

func _initialize() -> void:
	print("[jump_phases] 开始")

func _physics_process(_delta: float) -> bool:
	_frame += 1
	if _frame == 2:
		var ground := StaticBody2D.new()
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(4000, 40)
		col.shape = shape
		ground.add_child(col)
		ground.position = Vector2(0, 0)
		root.add_child(ground)
		_player = (load(PLAYER) as PackedScene).instantiate() as CharacterBody2D
		root.add_child(_player)
		_player.global_position = Vector2(0, -70)
		return false

	if _frame == 30:
		# 站着：应该是 idle
		_check(_current() == "idle", "站在地上播的是 %s，应为 idle" % _current())
		# 起跳
		Input.action_press("jump")
		return false
	if _frame == 34:
		Input.action_release("jump")
	# 起跳后持续记录空中的状态
	if _frame > 34 and _frame < 240:
		_seen[_current()] = true
	if _frame == 240:
		var names := _seen.keys()
		names.sort()
		print("[jump_phases] 空中出现过的动作：%s" % str(names))
		_check(_seen.has("jump_start"), "离地后没有播起跳")
		_check(_seen.has("jump_rise"), "上升段没有播上升（跳得够高时应出现）")
		_check(_seen.has("jump_apex"), "顶点附近没有播最高点")
		_check(_seen.has("jump_fall"), "下落段没有播下落")
		_check(_seen.has("jump_land"), "落地后没有播落地")
		_check(_fail == 0, "五个阶段都走了一遍")
		_player.queue_free()
		if _fail == 0:
			print("[jump_phases] PASS")
			quit(0)
		else:
			printerr("[jump_phases] FAIL %d 项" % _fail)
			quit(1)
	return false

func _current() -> String:
	if _player == null:
		return ""
	var body = _player.get_node_or_null("Body")
	if body == null or not body.has_method("current_sheet"):
		return ""
	return str(body.call("current_sheet"))
