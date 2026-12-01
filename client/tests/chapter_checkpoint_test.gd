extends SceneTree

const ARENA := "res://scenes/world/test_arena.tscn"
const MAIN := "res://scenes/main/main.tscn"

var _gm: Node
var _save: Node
var _arena: Node
var _menu: Node
var _elapsed := 0.0
var _phase := 0
var _failed := false

func _process(delta: float) -> bool:
	if _gm == null:
		_gm = root.get_node("/root/GameManager")
		_save = root.get_node("/root/SaveSystem")
		for slot in range(int(_save.get("MAX_SLOTS"))):
			_save.call("delete_slot", slot)
		_gm.set("flags", {})
		_gm.set("floor_checkpoints", {})
		_gm.set("sacrifice_count", 0)
		_gm.set("current_floor", "start")
		_gm.set("has_weapon", false)
		_gm.set("state", 2)
		_arena = load(ARENA).instantiate()
		root.add_child(_arena)
		return false
	_elapsed += delta
	if _phase == 0 and _elapsed >= 0.4:
		var player := _arena.get_node("Player") as Node2D
		player.global_position = Vector2(140, 560)
		player.set("has_weapon", false)
		_gm.set("has_weapon", false)
		_gm.set("current_floor", "floor_1")
		_gm.call("set_flag", "floor1_unlocked")
		_gm.call("_record_floor_checkpoint", "floor1")
		player.global_position = Vector2(520, 500)
		player.set("has_weapon", true)
		_gm.set("has_weapon", true)
		_gm.set("current_floor", "floor_2")
		_gm.call("set_flag", "floor2_unlocked")
		_gm.call("_record_floor_checkpoint", "floor2")
		_save.call("save", 0)
		var checkpoints: Dictionary = _save.call("peek_progress", 0).get("floor_checkpoints", {})
		_check(checkpoints.has("floor_1") and checkpoints.has("floor_2"), "存档里没有每层快照")
		root.remove_child(_arena)
		_arena.free()
		_arena = null
		_menu = load(MAIN).instantiate()
		root.add_child(_menu)
		_phase = 1
		_elapsed = 0.0
	elif _phase == 1 and _elapsed >= 0.5:
		var buttons: Dictionary = _menu.get("_chapter_buttons")
		var b1 := buttons.get("floor_1") as Button
		var b2 := buttons.get("floor_2") as Button
		_check(b1 != null and not b1.disabled and b2 != null and not b2.disabled,
			"有快照的层没在章节选项里解锁")
		_menu.call("_on_chapter_selected", "floor_1")
		_check(str(_gm.get("current_floor")) == "floor_1", "章节跳转没把 current_floor 设对")
		_check(not bool(_gm.get("has_weapon")), "章节跳转没恢复第一层快照的进度")
		var flags: Dictionary = _gm.get("flags")
		_check(bool(flags.get("floor1_unlocked", false)) and not bool(flags.get("floor2_unlocked", false)),
			"章节跳转用了最新进度而不是第一层快照")
		var saved: Dictionary = _save.call("peek_progress", 0)
		_check(str(saved.get("current_floor", "")) == "floor_2", "选择章节时不应立刻改写原存档")
		var pending: Dictionary = _save.get("pending_player")
		var pos: Array = pending.get("position", [])
		_check(pos.size() >= 2 and absf(float(pos[0]) - 140.0) < 1.0 and absf(float(pos[1]) - 560.0) < 1.0,
			"章节跳转没使用该层快照位置：%s" % str(pos))
		_phase = 2
		_elapsed = 0.0
	elif _phase == 2 and _elapsed >= 1.5:
		var player := get_first_node_in_group("player") as Node2D
		_check(player != null, "第一层里没有玩家")
		if player != null:
			var pos := player.global_position
			_check(absf(pos.x - 140.0) < 40.0 and pos.y > 520.0 and pos.y < 680.0,
				"章节重开没落在快照位置：%s" % pos)
		_save.call("delete_slot", 0)
		print("[chapter_checkpoint] %s" % ("PASS" if not _failed else "FAIL"))
		quit(0 if not _failed else 1)
		return true
	return false

func _check(ok: bool, msg: String) -> void:
	if not ok:
		push_error("[chapter_checkpoint] " + msg)
		_failed = true
