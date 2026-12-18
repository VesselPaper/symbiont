extends SceneTree
## 回归：横砍动作时长、白色弧线半径和 64px 判定框要对得上，不能"看得短、打得远"。
## 跑法：Godot_v4.7.2-stable_win64_console.exe --headless --path client --script res://tests/slash_visual_test.gd

const PLAYER_SCENE := "res://scenes/player/player.tscn"

var _player: CharacterBody2D
var _frames := 0
var _started := false
var _failed := false

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 2:
		_player = load(PLAYER_SCENE).instantiate() as CharacterBody2D
		root.add_child(_player)
		_player.set("has_weapon", true)
		return false
	if _frames < 8:
		return false
	if not _started:
		_started = true
		var slash: Line2D = _player.get_node("Body/SlashArc")
		var glow: Line2D = _player.get_node_or_null("Body/SlashGlow") as Line2D
		var core: Line2D = _player.get_node_or_null("Body/SlashCore") as Line2D
		var hitbox: Area2D = _player.get_node("HitboxSide")
		var hitbox_shape := (hitbox.get_node("CollisionShape2D") as CollisionShape2D).shape as RectangleShape2D
		var consts: Dictionary = _player.get_script().get_script_constant_map()
		var anim_time := float(consts.get("ATTACK_ANIM_TIME", 0.0))
		var max_x := 0.0
		for p in slash.points:
			max_x = maxf(max_x, p.x)
		print("[slash] anim=%.2fs radius_points=%.1f hitbox_w=%.1f line_w=%.1f glow_w=%.1f core_w=%.1f" % [
			anim_time, max_x, hitbox_shape.size.x,
			slash.width, glow.width if glow != null else -1.0, core.width if core != null else -1.0])
		if anim_time < 0.40:
			push_error("[slash] FAIL 挥砍动作仍太短")
			_failed = true
		if max_x < 40.0:
			push_error("[slash] FAIL 白色弧线没有伸到判定框边缘")
			_failed = true
		if hitbox_shape.size.x < 60.0:
			push_error("[slash] FAIL 横砍判定框被意外改小")
			_failed = true
		if slash.width < 5.0:
			push_error("[slash] FAIL 刀光太细")
			_failed = true
		if slash.width < 12.0 or glow == null or glow.width < 24.0:
			push_error("[slash] FAIL 剑弧没有加深到建模的比例")
			_failed = true
		if glow == null or core == null:
			push_error("[slash] FAIL 缺少外层柔光/内层白芯")
			_failed = true
		elif glow.width < 12.0 or core.width > 2.5:
			push_error("[slash] FAIL 刀光层次比例不对")
			_failed = true
		if slash.gradient == null or slash.width_curve == null:
			push_error("[slash] FAIL 主刀光没有渐变/宽度曲线")
			_failed = true
		var ring: Line2D = _player.get_node_or_null("Fx/HitRing") as Line2D
		if ring == null:
			push_error("[slash] FAIL 缺少命中扩散环")
			_failed = true
		var rig = _player.get_node("Body")
		_player.call("_start_side_slash", 0)
		_player.set("_attack_anim_timer", anim_time - 0.07)
		_player.call("_update_visual_anim", 0.0)
		if rig.current_sheet() != "attack_side" or absf(rig.strike-3.0)>0.2 or not slash.visible:
			push_error("[slash] FAIL 挥砍时未显示场景刀光")
			_failed = true
		var paths := {}
		for i in 5:
			if i<3:
				_player.call("_start_side_slash",i)
			elif i==3:
				_player.call("_start_down_slash")
			else:
				_player.call("_start_pogo")
			_player.set("_attack_anim_timer",float(_player.get("_attack_anim_total"))-0.07)
			_player.call("_update_visual_anim",0.0)
			var arc: Line2D = slash if i<3 else _player.get_node("Body/SlashDown")
			if not arc.visible or arc.points.size()<16 or rig.has_node("Grip"):
				push_error("[slash] FAIL 出手时缺少斩痕或出现了独立剑模型")
				_failed = true
			paths[Vector2i(arc.points[0])] = true
		if paths.size()!=5:
			push_error("[slash] FAIL 五种攻击轨迹雷同")
			_failed = true
		print("[slash] %s" % ("PASS" if not _failed else "FAIL"))
		quit(0 if not _failed else 1)
		return true
	return false
