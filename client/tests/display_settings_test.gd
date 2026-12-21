extends SceneTree
## 显示设置：默认全屏，旧配置迁移，全屏与窗口切换并落盘。

const OPTIONS := "res://components/options.gd"
const SETTINGS_SCRIPT := "res://autoload/settings.gd"

var _failed := false
var _settings: Node

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed = true
		push_error("[display] " + message)

func _run() -> void:
	_settings = root.get_node("Settings")
	var original: bool = bool(_settings.get("fullscreen"))
	var path := "user://qa_display_settings_%d.cfg" % OS.get_process_id()

	var fresh: Node = load(SETTINGS_SCRIPT).new()
	_check(bool(fresh.get("fullscreen")), "新安装的默认显示模式不是全屏")
	fresh.free()
	_check(int(ProjectSettings.get_setting("display/window/size/mode")) == Window.MODE_FULLSCREEN,
		"工程默认窗口模式不是全屏")

	# 旧版本会把没应用过的 false 写进存档，没有版本号时按首次启动迁移成全屏。
	var legacy := ConfigFile.new()
	legacy.set_value("display", "fullscreen", false)
	legacy.save(path)
	_settings.set("fullscreen", false)
	_settings.call("load_settings", path)
	_check(bool(_settings.get("fullscreen")), "旧配置没有迁移为全屏")

	# 用户选窗口后要记住，下次启动不能又被默认值覆盖。
	_settings.call("set_fullscreen", false, path)
	_check(not bool(_settings.get("fullscreen")), "切换到窗口失败")
	_settings.set("fullscreen", true)
	_settings.call("load_settings", path)
	_check(not bool(_settings.get("fullscreen")), "窗口模式没有保存")

	_settings.call("set_fullscreen", true, path)
	_settings.set("fullscreen", false)
	_settings.call("load_settings", path)
	_check(bool(_settings.get("fullscreen")), "全屏模式没有保存")

	# 设置页可切换，也接入方向键焦点顺序。
	_settings.set("fullscreen", true)
	var page := Control.new()
	root.add_child(page)
	var sliders: Array[HSlider] = load(OPTIONS).call("build", page)
	var back := Button.new()
	back.name = "Back"
	page.add_child(back)
	load(OPTIONS).call("wire_focus", sliders, back)
	var mode := page.get_node_or_null("Fullscreen") as Button
	_check(mode != null and mode.text == "全屏", "设置页缺少全屏按钮或状态不对")
	_check(mode != null and sliders[2].get_node(sliders[2].focus_neighbor_bottom) == mode,
		"音量滑杆向下无法进入显示模式")
	_check(mode != null and mode.get_node(mode.focus_neighbor_bottom).name == "ReducedMotion",
		"显示模式向下无法进入减弱冲击")
	if mode != null:
		mode.pressed.emit()
		_check(not bool(_settings.get("fullscreen")) and mode.text == "窗口",
			"按钮不能切到窗口模式")
		mode.pressed.emit()
		_check(bool(_settings.get("fullscreen")) and mode.text == "全屏",
			"按钮不能切回全屏")
	page.queue_free()

	_settings.set("fullscreen", original)
	_settings.call("save_settings")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("[display] %s" % ("PASS" if not _failed else "FAIL"))
	quit(1 if _failed else 0)
