extends SceneTree
## 存档位回归（M5-06）：单存档默认开、多存档可选、存档可以起名
##   Godot_v4.7.2-stable_win64_console.exe --headless --path client --script res://tests/save_slots_test.gd
##
## 组长要求：「选存档点继续游戏，单存档默认开，多存档可选，玩家可命名。」
## 钉住四件事：
##   ① 默认（Settings.multi_save=false）只有一个槽位，新游戏永远落 1 号槽；
##   ② 打开多存档后槽位变 3 个，新游戏挑空槽；
##   ③ 存档名写进档里，自动存档（不给名字）不会把名字洗掉；

## 反向：同一份名字不重复生效、关掉多存档后槽位立刻收回 1。



var _failed := false

func _initialize() -> void:
	OS.set_environment("SYMBIONT_NETWORK_OFF","1")
	_run()

func _run() -> void:
	await create_timer(0.2).timeout
	var save := root.get_node("SaveSystem")
	save.set("_directory", "user://qa_slots")
	DirAccess.make_dir_recursive_absolute("user://qa_slots")
	var settings := root.get_node("Settings")
	var was_multi := bool(settings.get("multi_save"))
	settings.set("multi_save", false)
	# 只清理测试目录中的槽位
	for slot in range(3):
		save.call("delete_slot", slot)

	# ① 单存档：只有 1 个槽，新游戏落 0 号
	_check(int(save.call("slot_count")) == 1, "默认不是单存档")
	_check(int(save.call("pick_new_slot")) == 0, "单存档模式新游戏没落 1 号槽")

	# ② 起名 + 自动存档保留名字
	save.call("save", 0, "第一层的手感")
	_check(str(save.call("slot_name", 0)) == "第一层的手感",
		"存档名没写进去（读到 %s）" % str(save.call("slot_name", 0)))
	var summary := str(save.call("slot_summary", 0))
	_check(summary.contains("第一层的手感"), "摘要里没有存档名（%s）" % summary)
	save.call("save", 0)
	_check(str(save.call("slot_name", 0)) == "第一层的手感",
		"自动存档把名字洗掉了（读到 %s）" % str(save.call("slot_name", 0)))

	# ③ 多存档：3 个槽，0 号已占 → 新游戏挑 1 号
	settings.set("multi_save", true)
	_check(int(save.call("slot_count")) == 3, "多存档没有 3 个槽")
	_check(int(save.call("pick_new_slot")) == 1, "0 号已占时没挑 1 号槽")
	save.call("save", 1, "第二层的打法")
	_check(str(save.call("slot_name", 1)) == "第二层的打法", "2 号槽没存住名字")
	# 两个槽各自独立，不会串
	_check(str(save.call("slot_name", 0)) == "第一层的手感", "两个槽的名字串了")

	# ④ 关掉多存档：立刻收回 1 个槽，0 号档还在
	settings.set("multi_save", false)
	_check(int(save.call("slot_count")) == 1, "关掉多存档后槽位没收回")
	_check(bool(save.call("has_save", 0)), "关掉多存档把 1 号档弄丢了")

	settings.set("multi_save", was_multi)
	for i in range(3):
		save.call("delete_slot", i)
	print("[save_slots] ", "FAIL" if _failed else "PASS")
	quit(1 if _failed else 0)

func _check(ok: bool, msg: String) -> void:
	if not ok:
		push_error("[save_slots] " + msg)
		_failed = true
