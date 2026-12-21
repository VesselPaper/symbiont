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

const BRUSH=preload("res://assets/fonts/mashanzheng.ttf")
const SERIF=preload("res://assets/fonts/notoserifsc.ttf")
static var _serif:FontVariation
static func inscription() -> Font:
	if not _serif:
		_serif=FontVariation.new()
		_serif.base_font=SERIF
		_serif.variation_opentype={0x77676874:550}
		_serif.fallbacks=[FONT]
	return _serif

static func heading(parent:Node,value:String,box:Rect2,pixels:=52,ink:=PAPER,align:=HORIZONTAL_ALIGNMENT_LEFT)->Label:
	var note:=label(parent,value,box,pixels,ink,align)
	note.add_theme_font_override("font",BRUSH)
	return note

static func unveil(node:Control,from:Vector2,delay:=.0,seconds:=.31,alpha:=.0)->void:
	if not node.is_inside_tree():return
	var reduced:=node.get_tree().root.get_node_or_null("Settings")
	if reduced and reduced.get("reduced_motion"):return
	var dest:=node.position
	node.position+=from
	node.modulate.a=alpha
	var tween:=node.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(node,"modulate:a",1.,seconds*.87).set_delay(delay)
	tween.tween_property(node,"position",dest,seconds).set_delay(delay)

static func label(parent: Node, value: String, box: Rect2, pixels := 20, color := PAPER, align := HORIZONTAL_ALIGNMENT_LEFT, wrap := false) -> Label:
	var text := Label.new()
	var prefs:=parent.get_tree().root.get_node_or_null("Settings") if parent.is_inside_tree() else null
	text.text = prefs.keys.render(value) if prefs else value
	text.position = box.position
	text.size = box.size
	text.horizontal_alignment = align
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.add_theme_font_override("font", inscription() if pixels>=24 else FONT)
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
	lettering(choice)
	choice.pressed.connect(_sound.bind(choice,"ui",-6.))
	choice.focus_entered.connect(_focus.bind(choice))
	choice.pressed.connect(on_press)
	choice.mouse_entered.connect(func() -> void:
		if not choice.disabled:
			choice.grab_focus()
	)
	parent.add_child(choice)
	return choice

static func _sound(b:Button,id:String,gain:float)->void:
	if not b.is_inside_tree():return
	var manager:=b.get_tree().root.get_node_or_null("GameManager")
	if manager:manager.call("play_sfx",id,gain,1.0)

static func _focus(b:Button)->void:
	if not b.is_inside_tree():return
	var parent:=b.get_parent()
	if parent.has_meta("last_hover") and parent.get_meta("last_hover")!=b.get_instance_id():
		_sound(b,"ui_hover",-11)
	parent.set_meta("last_hover",b.get_instance_id())
	var settings:=b.get_tree().root.get_node_or_null("Settings")
	b.set_meta("reveal",1.0)
	if settings and settings.get("reduced_motion"):return
	var t:=b.create_tween()
	t.tween_method(_update_focus.bind(b),0.0,1.,.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

static func _update_focus(v:float,b:Button)->void:
	b.set_meta("reveal",v)
	b.queue_redraw()

static func lettering(button: Button, primary := false, danger := false) -> void:
	var ink := DANGER if danger else GOLD
	button.set_meta("gilt",ink)
	button.add_theme_color_override("font_color",ink if primary else Color("dad6c9"))
	button.add_theme_color_override("font_hover_color",Color("fff8de"))
	button.add_theme_color_override("font_focus_color",Color("fff0ce"))
	button.add_theme_color_override("font_pressed_color",SEA)
	button.add_theme_color_override("font_disabled_color",Color("81888a"))
	button.add_theme_font_override("font",inscription())
	for key in ["normal","focus","pressed","hover","disabled"]:
		var box:=StyleBoxEmpty.new()
		box.content_margin_left=12
		box.content_margin_right=12
		button.add_theme_stylebox_override(key,box)
	if not button.has_meta("inscribed"):
		button.set_meta("inscribed",true)
		button.draw.connect(_cursor.bind(button))

static func _cursor(b:Button)->void:
	if b.disabled or b.get_meta("silent",false):return
	var gold:Color=b.get_meta("gilt",GOLD)
	var active:bool=b.has_focus() or b.is_hovered()
	var t:=float(b.get_meta("reveal",1.)) if active else .0
	var left:=b.alignment==HORIZONTAL_ALIGNMENT_LEFT
	var end:=b.size.x
	var center:=Vector2(0 if left else end*.5,b.size.y-1)
	var shade:=Color(gold,.77*t if active else (.0 if left else .27))
	var half:=end*(.55+.35*t)*(1. if left else .5)
	if not left or active:
		for n in 16:
			var d:=Vector2(half/16.,0)
			var c:=Color(shade,shade.a*(1.-n/16.))
			b.draw_line(center+n*d,center+(n+1)*d,c,1.,true)
			if not left:b.draw_line(center-n*d,center-(n+1)*d,c,1.,true)
	if not active:return
	var at:=Vector2(-14-8*(1.-t),b.size.y*.5) if left else center
	var s:=1. if left else .69
	var a:=Vector2(10,0)*s
	var v:=Vector2(0,7)*s
	var points:=PackedVector2Array([at-a,at-v,at+a,at+v,at-a])
	b.draw_colored_polygon(points,Color("0a1018"))
	b.draw_polyline(points,gold,1.12,true)
	b.draw_circle(at,2.55*s,SEA,true,-1,true)
	if left:
		b.draw_line(at-a,at-a-Vector2(t*19,0),gold,1,true)
		b.draw_circle(at-a-Vector2(t*23,0),1.24,gold,true,-1,true)

static func rule(parent: Node, at: Vector2, length: float, color := LINE) -> void:
	var tip := Vector2(length*.5,0)
	shade(parent,Rect2(at,Vector2(length*.5,1)),Color(color,0.03),Color(GOLD,.70),Vector2.RIGHT)
	shade(parent,Rect2(at+tip,Vector2(length*.5,1)),Color(GOLD,.70),Color(color,0.03),Vector2.RIGHT)
	for i in [-1,0,1]:
		var s := 6 if i==0 else 3
		var mark := fill(parent,Rect2(at+tip+Vector2(i*13,0)-Vector2.ONE*s*0.5,Vector2.ONE*s),GOLD)
		mark.pivot_offset = Vector2.ONE * s * 0.5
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
