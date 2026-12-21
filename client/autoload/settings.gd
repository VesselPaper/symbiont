extends Node
## 设置（Settings，autoload 单例）
##
## 音量 / 全屏 / 分辨率等，持久化到 user://settings.cfg（ConfigFile）。
## M4-11：主音量、BGM、SFX 分开存；改完立即生效，暂停菜单不再只是“能看不能调”。
## 0.0 要真的静音，所以这里对 linear_to_db(0) 做下限保护，避免 -inf 进 AudioServer。

signal audio_changed

const SETTINGS_PATH := "user://settings.cfg"
const MIN_DB := -80.0
const DISPLAY_CONFIG_VERSION := 1

var master_volume: float = 1.0
var bgm_volume: float = 1.0
var sfx_volume: float = 1.0
var fullscreen: bool = true
var reduced_motion := false
## 多存档开关（M5-06）：默认关 = 只用槽位 1，存档界面不给选，玩家不用挑；
## 想在同一个进度上开三条线（不同打法/不同楼层）才打开，打开后存档可以分别命名。
var multi_save := false
var keys:=preload("res://components/keymap.gd").new()
var key_settings_path:=SETTINGS_PATH
var pointer_in_play:=false
var menu_pointer:=true
const NEEDLE=preload("res://assets/art/hollows/needle.svg")
const ACTIVE=preload("res://assets/art/hollows/needle_active.svg")

func _ready() -> void:
	keys.restore({})
	load_settings()
	if DisplayServer.get_name()!="headless":
		Input.set_custom_mouse_cursor(NEEDLE,Input.CURSOR_ARROW,Vector2(1,1))
		for shape in [Input.CURSOR_POINTING_HAND,Input.CURSOR_DRAG,Input.CURSOR_MOVE,Input.CURSOR_HSIZE]:
			Input.set_custom_mouse_cursor(ACTIVE,shape,Vector2(1,1))
	show_pointer(true)
	apply_master()
	apply_display()

func _exit_tree()->void:
	if DisplayServer.get_name()!="headless":
		for shape in [Input.CURSOR_ARROW,Input.CURSOR_POINTING_HAND,Input.CURSOR_DRAG,Input.CURSOR_MOVE,Input.CURSOR_HSIZE]:
			Input.set_custom_mouse_cursor(null,shape)

func show_pointer(in_menu:bool)->void:
	menu_pointer=in_menu
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if menu_pointer or pointer_in_play else Input.MOUSE_MODE_HIDDEN

func toggle_pointer()->void:
	pointer_in_play=not pointer_in_play
	show_pointer(false)

func load_settings(path: String = SETTINGS_PATH) -> void:
	var cf := ConfigFile.new()
	if cf.load(path) != OK:
		return
	master_volume = clampf(float(cf.get_value("audio", "master_volume", 1.0)), 0.0, 1.0)
	bgm_volume = clampf(float(cf.get_value("audio", "bgm_volume", 1.0)), 0.0, 1.0)
	sfx_volume = clampf(float(cf.get_value("audio", "sfx_volume", 1.0)), 0.0, 1.0)
	reduced_motion = bool(cf.get_value("display", "reduced_motion", false))
	# 旧版本只写入了默认 false，没有真正应用过全屏。迁移到新配置后首次启动统一用全屏。
	if int(cf.get_value("display", "version", 0)) < DISPLAY_CONFIG_VERSION:
		fullscreen = true
	else:
		fullscreen = bool(cf.get_value("display", "fullscreen", true))
	multi_save = bool(cf.get_value("game", "multi_save", false))
	keys.restore(cf.get_value("keyboard","bindings",{}))

func save_settings(path: String = SETTINGS_PATH) -> void:
	var cf := ConfigFile.new()
	cf.set_value("audio", "master_volume", master_volume)
	cf.set_value("audio", "bgm_volume", bgm_volume)
	cf.set_value("audio", "sfx_volume", sfx_volume)
	cf.set_value("display", "version", DISPLAY_CONFIG_VERSION)
	cf.set_value("display", "fullscreen", fullscreen)
	cf.set_value("display", "reduced_motion", reduced_motion)
	cf.set_value("game", "multi_save", multi_save)
	cf.set_value("keyboard","bindings",keys.codes)
	cf.save(path)

## 切多存档：立刻落盘，下次打开暂停菜单/主菜单就按新的槽位数走
func set_multi_save(value: bool) -> void:
	multi_save = value
	save_settings()

func set_master_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	apply_master()
	audio_changed.emit()

func set_bgm_volume(value: float) -> void:
	bgm_volume = clampf(value, 0.0, 1.0)
	audio_changed.emit()

func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	audio_changed.emit()

func set_fullscreen(value: bool, path: String = SETTINGS_PATH) -> void:
	fullscreen = value
	apply_display()
	save_settings(path)

func apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	)

## 主音量走 Master 总线；BGM/SFX 的单独音量由 AudioDirector 按各自基准叠加。
func apply_master() -> void:
	AudioServer.set_bus_volume_db(0, maxf(linear_to_db(master_volume), MIN_DB))
