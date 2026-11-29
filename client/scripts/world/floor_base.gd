extends Node2D
## 关卡公共脚手架。
##
## 第一层、第二层、第三层原来各写一份完全相同的小地图通用件：
## 挂 HUD、加光源、加剧情触发器、开场淡入标题。这里抽一份，
## 地形、道具、机关这些真正按关卡不同的部分仍留在各自脚本里。

const HUD_SCENE := preload("res://scenes/ui/game_hud.tscn")
const ART_UTIL := preload("res://components/art_util.gd")


## 挂战斗 HUD。已经挂过就不重复挂，切场景回来不会叠两层。
func _build_hud() -> void:
	if get_node_or_null("GameHUD") != null:
		return
	var hud := HUD_SCENE.instantiate()
	hud.name = "GameHUD"
	add_child(hud)


## 加一盏点光源，径向渐变纹理统一由 ArtUtil 生成。
func _add_light(parent: Node, pos: Vector2, color: Color, energy: float, light_scale: float) -> void:
	var light := PointLight2D.new()
	light.position = pos
	light.color = color
	light.energy = energy
	light.texture_scale = light_scale
	light.texture = ART_UTIL.radial_texture(256)
	parent.add_child(light)


## 剧情触发器：玩家踩进矩形区域播一次指定台词。
func _add_trigger(parent: Node, node_name: String, rect: Rect2, key: String, dialogue_id: String) -> void:
	var area := Area2D.new()
	area.name = node_name
	area.collision_layer = 0
	area.collision_mask = 2
	area.position = rect.position + rect.size * 0.5
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	col.shape = shape
	area.add_child(col)
	area.body_entered.connect(func(body: Node2D) -> void:
		if not body.is_in_group("player"):
			return
		_play_once(key, dialogue_id)
	)
	parent.add_child(area)


## 只播一次的台词。各关卡自己维护已播过的记录，这里只声明接口。
func _play_once(_key: String, _dialogue_id: String) -> void:
	pass


## 开场淡入：黑场退去、关卡名浮现再淡出。
## 三层的差异只在底色、标题文字与标题颜色、标题框宽度，其余节奏一致。
func _build_fade_in(title: String, bg_color: Color, title_color: Color,
		box_x: float, box_w: float, peak: float = 0.65) -> void:
	var layer := CanvasLayer.new()
	layer.name = "FloorTransitionIn"
	layer.layer = 4
	add_child(layer)
	var rect := ColorRect.new()
	rect.color = bg_color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(rect)
	var label := Label.new()
	label.text = title
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.modulate = title_color
	label.add_theme_font_size_override("font_size", 22)
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	label.position = Vector2(box_x, -20)
	label.size = Vector2(box_w, 40)
	var font := load("res://assets/fonts/NotoSansCJKsc-Regular.otf") as Font
	if font != null:
		label.add_theme_font_override("font", font)
	layer.add_child(label)
	var tween := create_tween()
	tween.tween_interval(0.10)
	tween.tween_property(rect, "color:a", 0.0, 0.55)
	tween.parallel().tween_property(label, "modulate:a", peak, 0.28)
	tween.tween_property(label, "modulate:a", 0.0, 0.35)
	tween.tween_callback(layer.queue_free)
