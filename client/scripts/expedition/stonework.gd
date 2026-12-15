extends Node2D
## 一次性绘制地层。地层外轮廓和碰撞均来自 RoomPlan，薄台支持向下穿过。
const Plan = preload("res://scripts/expedition/room_plan.gd")
const TIMBERS = preload("res://assets/art/hollows/timbers.png")
const EDGE = preload("res://assets/art/hollows/ledges.png")
const STRIPS := {
	"moss": [114, 174, 256, "829d89"],
	"karst": [405, 449, 214, "cbc5bb"],
	"village": [688, 733, 202, "a3bcda"],
	"mine": [960, 990, 205, "ad8ccb"],
	"engine": [688, 733, 202, "d79374"],
}
var room: Plan
var stone: Texture2D
var rng := RandomNumberGenerator.new()

func build(plan: Plan) -> void:
	room = plan
	stone = load("res://assets/art/hollows/basalt.png")
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for surface in plan.surfaces:
		var box: Rect2 = surface.box
		var body := StaticBody2D.new()
		var shape := RectangleShape2D.new()
		shape.size = box.size
		var hit := CollisionShape2D.new()
		hit.shape = shape
		hit.one_way_collision = surface.type != "rock"
		hit.one_way_collision_margin = 3.0
		body.position = box.get_center()
		body.collision_mask = 0
		if hit.one_way_collision:
			body.add_to_group("thin_floor")
		body.add_child(hit)
		add_child(body)
	queue_redraw()

func _draw() -> void:
	if room == null:
		return
	rng.seed = hash(room.id)
	for surface in room.surfaces:
		if surface.type == "rock":
			_bedrock(surface.box)
	for surface in room.surfaces:
		if surface.type == "plank":
			_wood(surface.box)
		else:
			_lip(surface.box, surface.type == "rock")

func _bedrock(box: Rect2) -> void:
	var tint := Color(STRIPS[room.region][3])
	var offset := Vector2(0, 5)
	var bounds := Rect2(box.position + offset, box.size - offset)
	draw_rect(bounds, Color("0a0d15"))
	# 所有岩层从同一世界原点开始平铺，接起来时裂隙能对上。
	draw_texture_rect_region(stone, bounds, Rect2(bounds.position * 3, bounds.size * 3), tint.darkened(0.19), false, false)
	var top := bounds.position
	var end := bounds.end
	var dark := Color("050819ce")
	var clear := Color("07081800")
	var fade := minf(100, bounds.size.y)
	var vertices := PackedVector2Array([top, Vector2(end.x, top.y),
			Vector2(end.x, top.y + fade), Vector2(top.x, top.y + fade)])
	draw_polygon(vertices, PackedColorArray([clear, clear, dark, dark]))
	if bounds.size.y > fade:
		draw_rect(Rect2(top.x, top.y + fade, bounds.size.x, bounds.size.y - fade), dark)
	var x := top.x
	while x < end.x - 2:
		var width := minf(end.x - x, rng.randf_range(8, 26))
		var length := rng.randf_range(2, 17)
		draw_colored_polygon(PackedVector2Array([Vector2(x, end.y - 1), Vector2(x + width, end.y - 1),
				Vector2(x + width * 0.4, end.y + length)]), Color("080b16"))
		x += width
	# 非地面一侧的细反光，尤其是井壁和窄缺口。
	for side in [top.x, end.x]:
		var y := top.y + 6
		while y < end.y - 20:
			draw_line(Vector2(side, y), Vector2(side, y + rng.randf_range(3, 17)), Color(tint, 0.18), 1.2)
			y += rng.randf_range(14, 34)

func _lip(box: Rect2, solid: bool) -> void:
	var data: Array = STRIPS[room.region]
	var rise := float(data[1] - data[0])
	var pieces := maxi(1, ceili(box.size.x / 320.0))
	var width := box.size.x / pieces
	for n in range(pieces):
		var x := box.position.x + width * n
		# 短台选取不同比例的局部纹理，避免把一整排钟乳石压在一起。
		var span := clampf(width * 3.75, 457, 1234)
		var start := 10.0 + rng.randf_range(0.0, 1234.0 - span)
		var ky := rng.randf_range(0.207, 0.235) if solid else rng.randf_range(0.138, 0.163)
		var dest := Rect2(x - 0.45, box.position.y - rise * ky, width + 0.9, float(data[2]) * ky)
		var tint := Color("d8dbd5") if solid else Color("eeeeeb")
		if room.region == "engine":
			tint *= Color("ffba94")
		draw_texture_rect_region(EDGE, dest, Rect2(start, data[0], span, data[2]), tint)
		if not solid:
			draw_line(Vector2(x + 2, box.position.y), Vector2(x + width - 2, box.position.y),
					Color(1.0, 0.94, 0.67, 0.45), 1.0, true)

func _wood(box: Rect2) -> void:
	var width := box.size.x
	var parts := maxi(1, ceili(width / 185))
	var step := width / parts
	for i in range(parts):
		var x := box.position.x + i * step
		var dest := Rect2(x - 1, box.position.y - 1.3, step + 2, clampf(step * 0.2, 19, 29))
		draw_texture_rect_region(TIMBERS, dest, Rect2(10, 265, 1232, 230), Color("dbdfdf"))
	for n in [0.1, 0.9]:
		var foot := box.position + Vector2(width * n, 0)
		var top := foot + Vector2(0, -rng.randf_range(137, 225))
		draw_line(foot, top, Color("16122160"), 1.0, true)
		draw_line(foot, foot.lerp(top, 0.55), Color("16122144"), 1.15, true)
