extends SceneTree
## 真实入口、正常播放、跳过、首次落地存档和继续。测试独占自己的目录。
const MENU := "res://scenes/main/main.tscn"
const INTRO := "res://scenes/world/prologue.tscn"
const WORLD := "res://scenes/world/hollows.tscn"
var failed := false

func _initialize() -> void:
	OS.set_environment("SYMBIONT_NETWORK_OFF","1")
	OS.set_environment("SYMBIONT_NO_AUTOSAVE","0")
	call_deferred("_run")

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _check(value: bool, label: String) -> void:
	if not value:
		failed = true
		push_error("入口检查失败 " + label)

func _check_world_files() -> void:
	# 编辑器可能将仍在标签中打开的旧场景写回。启动主菜单时无法发现这些孤立文件。
	var folder := "res://scenes/world/"
	for file in DirAccess.get_files_at(folder):
		if not file.ends_with(".tscn"):
			continue
		_check(file.get_basename() not in ["abyss","return_shaft","floor1","floor2","floor3","test_arena","tutorial_gate"], "旧场景被重新保存 " + file)
		for dependency in ResourceLoader.get_dependencies(folder + file):
			var path := dependency.get_slice("::",0)
			_check(ResourceLoader.exists(path), file + " 缺少依赖 " + dependency)

func _run() -> void:
	_check_world_files()
	_check(ProjectSettings.get_setting("application/run/main_scene") == MENU, "启动场景应为主菜单")
	var save = root.get_node("SaveSystem")
	save._directory = "user://qa_opening"
	DirAccess.make_dir_recursive_absolute(save._directory)
	root.get_node("Settings").multi_save = false
	save.delete_slot(0)
	var old := {"game_progress":{"current_floor":"start","flags":{}},"version":1}
	_check(not save.import_code(Marshalls.utf8_to_base64(JSON.stringify(old))),"拒绝旧存档")
	for skip in [false,true]:
		change_scene_to_file(MENU)
		await _wait(0.12)
		current_scene._on_start_pressed()
		await _wait(0.66)
		_check(current_scene.scene_file_path == INTRO, "新游戏播放序章")
		_check(not save.has_save(0),"井口不保存")
		if skip:
			Input.action_press("ui_cancel")
			await _wait(0.32)
			Input.action_release("ui_cancel")
			await _wait(0.15)
			_check(current_scene.scene_file_path == INTRO and current_scene.held == 0, "短按不跳过")
			Input.action_press("ui_cancel")
			await _wait(1.42)
			Input.action_release("ui_cancel")
		else:
			await _wait(15.55)
		_check(current_scene.scene_file_path == WORLD and current_scene.falling, "落入溶洞")
		_check(current_scene.hud.panel.modulate.a == 0,"坠落时隐藏界面")
		await _wait(3.7)
		_check(current_scene.book.room=="well" and current_scene.hero.is_on_floor(), "落钟井左侧落地")
		_check(current_scene.hero.position.x < 165 and not current_scene.hero._input_locked,"恢复移动")
		_check(current_scene.hud.panel.modulate.a>0.95 and current_scene.hud.darkness>0.9, "界面渐显且视野受限")
		_check(save.has_save(0),"落地自动存档")
		current_scene.enter("village")
		current_scene.book.coins = 37
		_check(save.save(0),"保存守灯街")
		change_scene_to_file(MENU)
		await _wait(0.2)
		current_scene._on_continue_pressed()
		await _wait(0.65)
		_check(current_scene.scene_file_path == WORLD and current_scene.book.room == "village", "继续游戏")
		_check(not current_scene.falling and current_scene.book.coins == 37, "恢复进度且不重复坠落")
		save.delete_slot(0)
	print("[prologue] ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)
