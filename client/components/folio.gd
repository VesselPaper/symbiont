extends RefCounted
## 标题、旅记、确认框和 HUD 的公共排版。坐标以项目基准画布为准。
const FONT = preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const PAPER := Color("f2e6ce")
const GOLD := Color("e2bd80")
const FOG := Color("b3c3c1")
const SEA := Color("91e7dc")
const DANGER := Color("ffa582")
const INK := Color("0a1019")
const LINE := Color("9f856455")
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT

static func label(parent: Node, value: String, box: Rect2, pixels := 20, color := PAPER, align := HORIZONTAL_ALIGNMENT_LEFT, wrap := false) -> Label:
	var text := Label.new()
	text.text = value
	text.position = box.position
	text.size = box.size
	text.horizontal_alignment = align
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.add_theme_font_override("font", FONT)
	text.add_theme_font_size_override("font_size", pixels)
	text.add_theme_color_override("font_color", color)
	text.add_theme_color_override("font_shadow_color", Color("00050ce0"))
	text.add_theme_constant_override("shadow_offset_y", 2)
	text.add_theme_constant_override("shadow_offset_x", 0)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_theme_constant_override("line_spacing", 6)
	parent.add_child(text)
	return text

static func fill(parent: Node, bounds: Rect2, color: Color) -> ColorRect:
	var bar := ColorRect.new()
	bar.position = bounds.position
	bar.size = bounds.size
	bar.color = color
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bar)
	return bar

static func shade(parent: Node, bounds: Rect2, dark: Color, light: Color, axis: Vector2 = Vector2.DOWN) -> TextureRect:
	var ramp := Gradient.new()
	ramp.set_color(0, dark)
	ramp.set_color(1, light)
	var tex := GradientTexture2D.new()
	tex.gradient = ramp
	tex.width = 256
	tex.height = 256
	tex.fill_from = (Vector2.ONE - axis) * 0.5
	tex.fill_to = (Vector2.ONE + axis) * 0.5
	var rect := picture(parent, tex, bounds)
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	return rect

static func picture(parent: Node, tex: Texture2D, box: Rect2) -> TextureRect:
	var rect := TextureRect.new()
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.texture = tex
	rect.position = box.position
	rect.size = box.size
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	parent.add_child(rect)
	return rect

static func style(background: Color, border: Color, width := 1, radius := 4) -> StyleBoxFlat:
	var frame := StyleBoxFlat.new()
	frame.bg_color = background
	frame.set_border_width_all(width)
	frame.border_color = border
	frame.set_corner_radius_all(radius)
	frame.content_margin_left = 15
	frame.content_margin_right = 15
	frame.content_margin_top = 2
	frame.content_margin_bottom = 2
	return frame

static func button(parent: Node, value: String, box: Rect2, on_press: Callable, pixels := 19) -> Button:
	var choice := Button.new()
	choice.text = value
	choice.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	choice.position = box.position
	choice.size = box.size
	choice.add_theme_font_override("font", FONT)
	choice.add_theme_font_size_override("font_size", pixels)
	choice.add_theme_color_override("font_color", PAPER)
	choice.add_theme_color_override("font_hover_color", Color("fff2ca"))
	choice.add_theme_color_override("font_focus_color", GOLD)
	choice.add_theme_color_override("font_pressed_color", SEA)
	choice.add_theme_color_override("font_disabled_color", Color("797c82"))
	choice.add_theme_stylebox_override("normal", style(Color("101c28da"), LINE))
	choice.add_theme_stylebox_override("hover", style(Color("293038ed"), Color("c7a874bb")))
	choice.add_theme_stylebox_override("focus", style(Color("bfa06919"), GOLD))
	choice.add_theme_stylebox_override("pressed", style(Color("152d30fa"), SEA))
	choice.add_theme_stylebox_override("disabled", style(Color("11172286"), Color("8a827022")))
	choice.pressed.connect(on_press)
	choice.mouse_entered.connect(func() -> void:
		if not choice.disabled:
			choice.grab_focus()
	)
	parent.add_child(choice)
	return choice

static func rule(parent: Node, at: Vector2, length: float, color := LINE) -> void:
	fill(parent, Rect2(at, Vector2(length, 1)), color)
	var mark := fill(parent, Rect2(at.x + length * 0.5 - 3, at.y - 3, 6, 6), GOLD)
	mark.pivot_offset = Vector2(3, 3)
	mark.rotation = PI / 4

static func bound_focus(options: Array[Button]) -> void:
	var live: Array[Button] = []
	for opt in options:
		if is_instance_valid(opt) and not opt.disabled and opt.visible:
			live.append(opt)
	for i in range(live.size()):
		var current := live[i]
		var prev := current.get_path_to(live[i - 1])
		var next := current.get_path_to(live[(i + 1) % live.size()])
		current.focus_neighbor_top = prev
		current.focus_neighbor_bottom = next
		current.focus_previous = prev
		current.focus_next = next

static func clock(seconds: float) -> String:
	var minutes := floori(seconds / 60.0)
	return "%02d:%02d:%02d" % [floori(minutes / 60.0), minutes % 60, int(seconds) % 60]
