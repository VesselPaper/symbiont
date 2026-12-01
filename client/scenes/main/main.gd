extends Node2D
## 主菜单（M1-06）
##
## 启动先到这里：开始新游戏 / 有存档时显示继续 / 退出。
## 背景全部代码绘制，走冷灰石廊 + 微光的空洞骑士式简洁感，不依赖图片素材。
## 开始新游戏只重置 GameManager，再切序章（灵魂在虚无中苏醒 → 触碰本心 → 获得躯体）；

const FONT_PATH := "res://assets/fonts/NotoSansCJKsc-Regular.otf"
const PROLOGUE := "res://scenes/world/prologue.tscn"
const TEST_ARENA := "res://scenes/world/test_arena.tscn"
const FLOOR1 := "res://scenes/world/floor1.tscn"
const FLOOR2 := "res://scenes/world/floor2.tscn"
const FLOOR3 := "res://scenes/world/floor3.tscn"

const CHAPTER_OPTIONS := [
	{"id": "floor_1", "label": "第一层"},
	{"id": "floor_2", "label": "第二层"},
	{"id": "floor_3", "label": "第三层"},
]

var _leaving := false
var _start_button: Button
var _continue_button: Button
var _chapter_button: Button
var _quit_button: Button
var _chapter_panel: Control
var _chapter_back: Button
var _chapter_buttons: Dictionary = {}
var _title: Label
var _subtitle: Label
var _ui: CanvasLayer

func _ready() -> void:
	GameManager.state = GameManager.GameState.MAIN_MENU
	EventBus.log_event("boot", {"state": "main_menu"})
	_build_backdrop()
	_build_ui()
	queue_redraw()

func _draw() -> void:
	var view := get_viewport_rect().size
	# 底色：冷灰石廊，向下更暗
	draw_rect(Rect2(Vector2.ZERO, view), Color(0.032, 0.040, 0.043, 1.0))
	for i in range(12):
		var t := float(i) / 12.0
		draw_rect(
			Rect2(0, view.y * t, view.x, view.y / 12.0 + 1),
			Color(0.055 + 0.020 * (1.0 - t), 0.068 + 0.020 * (1.0 - t), 0.070 + 0.018 * (1.0 - t), 0.16)
		)
	# 远处尖拱：只留轮廓，像被雾吃掉一半
	for x in [90.0, 210.0, 1070.0, 1190.0]:
		var arch := PackedVector2Array([
			Vector2(x - 54, 720), Vector2(x - 54, 300), Vector2(x - 38, 210),
			Vector2(x - 14, 160), Vector2(x, 140), Vector2(x + 14, 160),
			Vector2(x + 38, 210), Vector2(x + 54, 300), Vector2(x + 54, 720),
		])
		draw_polyline(arch, Color(0.15, 0.18, 0.18, 0.45), 2.0)
		draw_line(Vector2(x - 44, 720), Vector2(x - 44, 320), Color(0.07, 0.09, 0.09, 0.6), 6.0)
		draw_line(Vector2(x + 44, 720), Vector2(x + 44, 320), Color(0.07, 0.09, 0.09, 0.6), 6.0)
	# 中央骨环/寄生体轮廓：标题后面的暗纹
	var center := Vector2(view.x * 0.5, 252)
	draw_circle(center, 190, Color(0.28, 0.46, 0.40, 0.035))
	draw_arc(center, 168, 0, TAU, 96, Color(0.46, 0.58, 0.48, 0.12), 1.2)
	draw_arc(center, 206, 0, TAU, 96, Color(0.34, 0.28, 0.42, 0.10), 1.0)
	for i in range(8):
		var a := TAU * i / 8.0 + 0.3
		var p1 := center + Vector2(cos(a), sin(a)) * 168
		var p2 := center + Vector2(cos(a), sin(a)) * 226
		draw_line(p1, p2, Color(0.42, 0.52, 0.44, 0.07), 1.0)
	# 从上方垂下的旧链/藤：细、疏，不抢标题
	for spec in [
		{"x": 300.0, "len": 250.0, "phase": 0.0},
		{"x": 382.0, "len": 170.0, "phase": 1.0},
		{"x": 902.0, "len": 210.0, "phase": 2.0},
		{"x": 1010.0, "len": 280.0, "phase": 3.0},
	]:
		var x := float(spec["x"])
		var length := float(spec["len"])
		var points := PackedVector2Array()
		for i in range(12):
			var t := float(i) / 11.0
			points.append(Vector2(x + sin(t * 6.0 + float(spec["phase"])) * 3.0, t * length))
		draw_polyline(points, Color(0.16, 0.22, 0.20, 0.55), 1.2)
	# 地面雾气：几条横向低透明度带
	for i in range(5):
		var y := 596.0 + i * 22.0
		draw_rect(Rect2(0, y, view.x, 18), Color(0.30, 0.42, 0.38, 0.020 + i * 0.006))
	draw_line(Vector2(0, 698), Vector2(view.x, 698), Color(0.38, 0.46, 0.40, 0.20), 1.0)

func _build_backdrop() -> void:
	# 飘尘：慢慢往上，像地牢里浮着的孢子
	var dust := CPUParticles2D.new()
	dust.name = "Dust"
	dust.amount = 22
	dust.lifetime = 8.0
	dust.preprocess = 4.0
	dust.position = Vector2(640, 700)
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(660, 18)
	dust.direction = Vector2(0, -1)
	dust.spread = 24.0
	dust.gravity = Vector2(0, -6)
	dust.initial_velocity_min = 2.0
	dust.initial_velocity_max = 8.0
	dust.scale_amount_min = 0.4
	dust.scale_amount_max = 1.1
	dust.color = Color(0.68, 0.82, 0.72, 0.30)
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.8))
	grad.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 8
	tex.height = 8
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	dust.texture = tex
	add_child(dust)

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.name = "MenuUI"
	_ui.layer = 1
	add_child(_ui)
	var font := load(FONT_PATH) as Font

	var vbox := VBoxContainer.new()
	vbox.name = "Menu"
	vbox.position = Vector2(440, 150)
	vbox.size = Vector2(400, 470)
	vbox.add_theme_constant_override("separation", 10)
	_ui.add_child(vbox)

	_title = Label.new()
	_title.name = "Title"
	_title.text = "共生之缚"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 54)
	_title.add_theme_color_override("font_color", Color(0.86, 0.84, 0.70, 1.0))
	_title.add_theme_color_override("font_shadow_color", Color(0.10, 0.20, 0.16, 0.75))
	_title.add_theme_constant_override("shadow_offset_x", 2)
	_title.add_theme_constant_override("shadow_offset_y", 3)
	if font != null:
		_title.add_theme_font_override("font", font)
	vbox.add_child(_title)

	_subtitle = Label.new()
	_subtitle.name = "Subtitle"
	_subtitle.text = "S Y M B I O N T"
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.add_theme_font_size_override("font_size", 14)
	_subtitle.add_theme_color_override("font_color", Color(0.55, 0.68, 0.62, 0.85))
	if font != null:
		_subtitle.add_theme_font_override("font", font)
	vbox.add_child(_subtitle)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 40)
	vbox.add_child(gap)

	_start_button = _make_button("开始新游戏", "StartButton", true)
	_start_button.pressed.connect(_on_start_pressed)
	vbox.add_child(_start_button)

	_continue_button = _make_button("继续游戏", "ContinueButton", false)
	_continue_button.pressed.connect(_on_continue_pressed)
	_continue_button.visible = _latest_save_slot() >= 0
	# 本地没有存档时试一次云端：换机器、清过浏览器缓存都能救回来
	if _latest_save_slot() < 0:
		Network.save_pulled.connect(_on_remote_save_ready)
		SaveSystem.pull_remote(0, false)
	vbox.add_child(_continue_button)

	_chapter_button = _make_button("章节选择", "ChapterButton", false)
	_chapter_button.tooltip_text = "进入过某层后可从章节选项重进该层"
	_chapter_button.pressed.connect(_on_chapter_pressed)
	vbox.add_child(_chapter_button)

	_quit_button = _make_button("退出", "QuitButton", false)
	_quit_button.pressed.connect(_on_quit_pressed)
	vbox.add_child(_quit_button)

	var footer := Label.new()
	footer.name = "Footer"
	footer.text = "课程设计 · 2 组 · 2026"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.position = Vector2(0, 660)
	footer.size = Vector2(1280, 24)
	footer.add_theme_font_size_override("font_size", 12)
	footer.add_theme_color_override("font_color", Color(0.44, 0.50, 0.47, 0.7))
	if font != null:
		footer.add_theme_font_override("font", font)
	_ui.add_child(footer)

	var hint := Label.new()
	hint.name = "Hint"
	hint.text = "Enter 确认 · 鼠标点击"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.position = Vector2(0, 625)
	hint.size = Vector2(1280, 20)
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.44, 0.54, 0.50, 0.65))
	if font != null:
		hint.add_theme_font_override("font", font)
	_ui.add_child(hint)

	_build_chapter_panel(font)
	_refresh_chapter_ui()
	_start_button.grab_focus()

func _make_button(text: String, node_name: String, primary: bool) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = Vector2(300, 52)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", 19)
	var font := load(FONT_PATH) as Font
	if font != null:
		button.add_theme_font_override("font", font)
	button.add_theme_color_override("font_color", Color(0.80, 0.82, 0.76, 1.0))
	button.add_theme_color_override("font_hover_color", Color(0.94, 0.92, 0.80, 1.0))
	button.add_theme_color_override("font_pressed_color", Color(0.72, 0.78, 0.68, 1.0))
	button.add_theme_color_override("font_focus_color", Color(0.94, 0.92, 0.80, 1.0))
	var bg := Color(0.055, 0.070, 0.072, 0.72) if not primary else Color(0.075, 0.105, 0.095, 0.85)
	var border := Color(0.36, 0.52, 0.44, 0.65) if primary else Color(0.30, 0.36, 0.34, 0.55)
	button.add_theme_stylebox_override("normal", _button_style(bg, border, 1))
	button.add_theme_stylebox_override("hover", _button_style(Color(0.12, 0.16, 0.15, 0.92), Color(0.58, 0.74, 0.60, 0.85), 2))
	button.add_theme_stylebox_override("pressed", _button_style(Color(0.04, 0.06, 0.06, 0.95), Color(0.72, 0.84, 0.66, 0.9), 1))
	button.add_theme_stylebox_override("focus", _button_style(Color(0.09, 0.13, 0.12, 0.88), Color(0.58, 0.72, 0.58, 0.85), 2))
	button.mouse_entered.connect(func() -> void: GameManager.play_sfx("ui_hover", -10.0))
	button.focus_entered.connect(func() -> void: GameManager.play_sfx("ui_hover", -12.0))
	button.pressed.connect(func() -> void: GameManager.play_sfx("ui", -2.0))
	return button

func _build_chapter_panel(font: Font) -> void:
	_chapter_panel = Control.new()
	_chapter_panel.name = "ChapterPanel"
	_chapter_panel.visible = false
	_chapter_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_chapter_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(_chapter_panel)

	var dim := ColorRect.new()
	dim.color = Color(0.010, 0.014, 0.014, 0.86)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chapter_panel.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chapter_panel.add_child(center)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	center.add_child(box)

	var title := Label.new()
	title.text = "章节选择"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color(0.86, 0.84, 0.70, 1.0))
	if font != null:
		title.add_theme_font_override("font", font)
	box.add_child(title)

	var tip := Label.new()
	tip.text = "进入过某层后解锁该层"
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.add_theme_font_size_override("font_size", 13)
	tip.add_theme_color_override("font_color", Color(0.50, 0.62, 0.57, 0.85))
	if font != null:
		tip.add_theme_font_override("font", font)
	box.add_child(tip)

	for option in CHAPTER_OPTIONS:
		var floor_id := str(option["id"])
		var button := _make_button(str(option["label"]), "Chapter_" + floor_id, false)
		button.pressed.connect(_on_chapter_selected.bind(floor_id))
		box.add_child(button)
		_chapter_buttons[floor_id] = button

	_chapter_back = _make_button("返回", "ChapterBack", false)
	_chapter_back.pressed.connect(_close_chapter_panel)
	box.add_child(_chapter_back)

func _button_style(bg: Color, border: Color, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(3)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	return style

func _on_remote_save_ready(_slot: int, _data: Dictionary) -> void:
	_continue_button.visible = _latest_save_slot() >= 0
	_refresh_chapter_ui()

func _latest_save_slot() -> int:
	# M5-06：单存档模式下只有一个槽，别再去扫 2/3 号（那里可能是上次开多存档留下的旧档）
	for slot in range(SaveSystem.slot_count() - 1, -1, -1):
		if SaveSystem.has_save(slot):
			return slot
	return -1

func _on_start_pressed() -> void:
	if _leaving:
		return
	# 新游戏挑一个空槽，不去覆盖手上已有的进度
	GameManager.active_slot = SaveSystem.pick_new_slot()
	GameManager.start_new_game()
	# 先演序章：灵魂在虚无里苏醒、触碰寄生物的本心、获得躯体，再进教学关
	_enter_scene(PROLOGUE)

func _on_continue_pressed() -> void:
	if _leaving:
		return
	var slot := _latest_save_slot()
	if slot < 0:
		return
	GameManager.active_slot = slot
	SaveSystem.load(slot)
	GameManager.state = GameManager.GameState.PLAYING
	_enter_scene(_scene_for_progress())

func _scene_for_progress() -> String:
	match str(GameManager.current_floor):
		"floor_3":
			return FLOOR3
		"floor_2":
			return FLOOR2
		"floor_1":
			if GameManager.has_flag("floor1_unlocked"):
				return FLOOR1
			return TEST_ARENA
	return TEST_ARENA

func _scene_for_floor(floor_id: String) -> String:
	match floor_id:
		"floor_1":
			return FLOOR1
		"floor_2":
			return FLOOR2
		"floor_3":
			return FLOOR3
	return TEST_ARENA

func _unlocked_chapters() -> Array:
	var unlocked: Array = []
	var slot := _latest_save_slot()
	if slot < 0:
		return unlocked
	var progress := SaveSystem.peek_progress(slot)
	var checkpoints = progress.get("floor_checkpoints", {})
	if checkpoints is Dictionary:
		for option in CHAPTER_OPTIONS:
			var floor_id := str(option["id"])
			if checkpoints.has(floor_id):
				unlocked.append(floor_id)
	var flags: Dictionary = progress.get("flags", {})
	if bool(flags.get("floor1_unlocked", false)) and not unlocked.has("floor_1"):
		unlocked.append("floor_1")
	if bool(flags.get("floor2_unlocked", false)) and not unlocked.has("floor_2"):
		unlocked.append("floor_2")
	if bool(flags.get("floor3_unlocked", false)) and not unlocked.has("floor_3"):
		unlocked.append("floor_3")
	return unlocked

func _refresh_chapter_ui() -> void:
	if _chapter_button == null:
		return
	var unlocked := _unlocked_chapters()
	_chapter_button.disabled = unlocked.is_empty()
	for floor_id in _chapter_buttons:
		var button := _chapter_buttons[floor_id] as Button
		var opened := unlocked.has(floor_id)
		button.disabled = not opened
		button.modulate = Color(1, 1, 1, 1) if opened else Color(0.62, 0.62, 0.62, 0.55)

func _on_chapter_pressed() -> void:
	if _leaving:
		return
	_refresh_chapter_ui()
	_chapter_panel.visible = true
	var focus_target: Button = _chapter_back
	for floor_id in _chapter_buttons:
		var button := _chapter_buttons[floor_id] as Button
		if not button.disabled:
			focus_target = button
			break
	if focus_target != null:
		focus_target.grab_focus()

func _close_chapter_panel() -> void:
	if _chapter_panel != null:
		_chapter_panel.visible = false
	if _chapter_button != null:
		_chapter_button.grab_focus()

func _on_chapter_selected(floor_id: String) -> void:
	if _leaving or not _unlocked_chapters().has(floor_id):
		return
	var slot := _latest_save_slot()
	if slot < 0:
		return
	GameManager.active_slot = slot
	SaveSystem.load(slot)
	var player_data := GameManager.restore_floor_checkpoint(floor_id)
	SaveSystem.pending_player = player_data
	GameManager.replay_mode = true
	GameManager.state = GameManager.GameState.PLAYING
	_enter_scene(_scene_for_floor(floor_id))

func _unhandled_input(event: InputEvent) -> void:
	if _chapter_panel != null and _chapter_panel.visible and event.is_action_pressed("ui_cancel"):
		_close_chapter_panel()
		get_viewport().set_input_as_handled()

func _on_quit_pressed() -> void:
	get_tree().quit()

func _enter_scene(path: String) -> void:
	_leaving = true
	_start_button.disabled = true
	_continue_button.disabled = true
	_quit_button.disabled = true
	if _chapter_button != null:
		_chapter_button.disabled = true
	if _chapter_panel != null:
		_chapter_panel.visible = false
	var layer := CanvasLayer.new()
	layer.name = "MenuTransition"
	layer.layer = 4
	add_child(layer)
	var rect := ColorRect.new()
	rect.color = Color(0.005, 0.007, 0.007, 0.0)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(rect)
	var tween := create_tween()
	tween.tween_property(rect, "color:a", 1.0, 0.40)
	tween.tween_callback(func() -> void:
		get_tree().change_scene_to_file(path)
	)
