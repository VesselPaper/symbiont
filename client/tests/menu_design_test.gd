extends SceneTree
## 临时存档覆盖空位、普通档、备份与危险操作确认；图形运行时附审版图。
const MAIN := "res://scenes/main/main.tscn"
const WORLD := "res://scenes/world/hollows.tscn"
var gm
var saves
var settings
var output := ""
var failed := 0

func _initialize() -> void:
	OS.set_environment("SYMBIONT_NETWORK_OFF","1")
	OS.set_environment("SYMBIONT_NO_AUTOSAVE","1")
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failed += 1
		push_error("[menu_design] "+message)

func _has(parent: Node, bit: String) -> bool:
	for child in parent.get_children():
		if child is Label and bit in child.text:
			return true
	return false

func _capture(id: String) -> void:
	if output.is_empty() or DisplayServer.get_name()=="headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image != null and not image.is_empty(),"截图为空 "+id)
	if image != null and not image.is_empty():
		_check(image.save_png(output.path_join(id+".png"))==OK,"无法保存截图 "+id)

func _scene(path: String) -> bool:
	if change_scene_to_file(path)!=OK:
		_check(false,"无法切换 "+path)
		return false
	for _i in 90:
		await process_frame
		if is_instance_valid(current_scene) and current_scene.scene_file_path==path:
			return true
	_check(false,"场景未到达 "+path)
	return false

func _run() -> void:
	output = OS.get_environment("SYMBIONT_UI_SHOTS")
	gm = root.get_node("GameManager")
	saves = root.get_node("SaveSystem")
	settings = root.get_node("Settings")
	saves._directory = "user://qa_menu_design_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(saves._directory)
	settings.multi_save = true
	if not await _scene(MAIN):
		quit(1)
		return
	var main = current_scene
	_check(not main.menu.get_node("ContinueButton").visible,"空存档时不应显示继续")
	_check(root.gui_get_focus_owner()==main.menu.get_node("StartButton"),"空档首焦点应是开始")
	await _capture("home-empty")
	gm.start_new_game()
	if not await _scene(WORLD):
		quit(1)
		return
	current_scene.enter("village")
	gm.journal.elapsed = 4521
	_check(saves.save(0,"守灯街之夜"),"预置场景 1")
	current_scene.enter("cistern")
	gm.journal.elapsed = 904
	_check(saves.save(1,"旧泵房记录"),"预置场景 2")
	var backup_path: String = saves._save_path(1)
	_check(DirAccess.rename_absolute(backup_path,backup_path+".bak")==OK,"预置仅有备份的存档")
	if not await _scene(MAIN):
		quit(1)
		return
	main = current_scene
	_check(main.menu.get_node("ContinueButton").visible,"有档应该显示继续")
	await _capture("home-saved")
	main._slots()
	_check(_has(main.menu,"守灯街之夜") and _has(main.menu,"游玩 1 小时 15 分"),"存档应显示玩家可读的名字和时长")
	_check(_has(main.menu,"备份可用") and _has(main.menu,"空存档"),"区分备份和空位")
	var read_buttons := []
	for button: Button in main.buttons:
		if button.text=="读档": read_buttons.append(button)
	_check(read_buttons.size()==2,"空位不应出现读档按钮")
	if read_buttons.size()==2:
		var read: Button = read_buttons[0]
		_check(read.get_node(read.focus_neighbor_right).text=="新旅程","左右键应在同一张存档卡内移动")
		_check(read.get_node(read.focus_neighbor_bottom)==read_buttons[1],"上下键应切到另一份存档")
	await _capture("slots")
	main._confirm(0,true)
	_check((root.gui_get_focus_owner() as Button).text=="取消","删除危险操作应默认聚焦取消")
	_check(saves.has_save(0),"打开确认页不能修改存档")
	await _capture("confirm")
	main._settings()
	var slider := root.gui_get_focus_owner() as HSlider
	_check(slider != null,"画面和声音应立刻聚焦音量滑杆")
	if slider != null:
		_check(slider.get_node(slider.focus_neighbor_bottom) is HSlider,"声音滑杆可用方向键逐项切换")
	await _capture("settings")
	if not await _scene(WORLD):
		quit(1)
		return
	var world = current_scene
	world.overlay.pause_page()
	_check(paused and not _has(world.overlay.page,"空中下劈"),"暂停页应移除整段操作说明")
	await _capture("pause")
	world.overlay._controls()
	_check(_has(world.overlay.page,"下穿薄台"),"操作说明仍可以查看")
	await _capture("controls")
	world.overlay.pause_page()
	world.overlay._return_prompt()
	_check(_has(world.overlay.page,"保存这段旅程"),"返回确认应明确存档选择")
	await _capture("return")
	print("[menu_design] readable slots, focus, volume, pause, confirm %s" % ("PASS" if failed==0 else "FAIL"))
	quit(0 if failed==0 else 1)
