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
const FILL_TINTS := {
	"moss": Color("b8c2be"),
	"karst": Color("c4beb6"),
	"village": Color("b5bfd0"),
	"mine": Color("c2b4d6"),
	"engine": Color("c8b2a2"),
}
const TRIM_TINTS := {
	"moss": Color("cfd6d0"),
	"karst": Color("d5cfc6"),
	"village": Color("c7d0de"),
	"mine": Color("d2c6e2"),
	"engine": Color("d8c4b4"),
}
const WALL_WIDTH := 34.0
const WALL_PROTRUDE := 6.0
const FILL_TILE_WORLD := 148.0
const WALL_TILE_WORLD := 78.0
const BOTTOM_HEIGHT := 34.0
const BOTTOM_INSET := 12.0
const BOTTOM_TILE_WORLD := 88.0

var room: Plan
var fill_tex: Texture2D
var left_tex: Texture2D
var right_tex: Texture2D
var bottom_tex: Texture2D
var rng := RandomNumberGenerator.new()

func build(plan: Plan) -> void:
	room = plan
	var base := "res://assets/art/hollows/terrain/" + plan.region
	fill_tex = _load_tex(base + "_fill.png", "res://assets/art/hollows/basalt.png")
	left_tex = _load_tex(base + "_left.png")
	right_tex = _load_tex(base + "_right.png")
	bottom_tex = _load_tex(base + "_bottom.png")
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

func _load_tex(path: String, fallback := "") -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path)
	if not fallback.is_empty() and ResourceLoader.exists(fallback):
		return load(fallback)
	return null

func _draw() -> void:
	if room == null:
		return
	rng.seed = hash(room.id)
	var rocks: Array[Rect2] = []
	for surface in room.surfaces:
		if surface.type == "rock":
			rocks.append(surface.box)
	for box in rocks:
		_bedrock(box)
	for i in range(rocks.size()):
		_draw_exposed_trims(rocks[i], rocks, i)
	for surface in room.surfaces:
		if surface.type == "plank":
			_wood(surface.box)
		elif surface.type == "rock":
			if surface.box.position.y >= -4.0:
				_lip(surface.box, true)
		else:
			_floating_stone(surface.box)
			_lip(surface.box, false)

func _bedrock(box: Rect2) -> void:
	var offset := Vector2(0, 5) if box.position.y >= -4.0 else Vector2.ZERO
	var bounds := Rect2(box.position + offset, box.size - offset)
	draw_rect(bounds, Color("090c14"))
	if fill_tex != null:
		var uv_scale := float(fill_tex.get_width()) / FILL_TILE_WORLD
		var tint: Color = FILL_TINTS.get(room.region, Color("b8bfc8"))
		draw_texture_rect_region(
			fill_tex,
			bounds,
			Rect2(bounds.position * uv_scale, bounds.size * uv_scale),
			tint,
			false,
			false
		)
	var top := bounds.position
	var end := bounds.end
	# 顶盖边缘下方柔和投射阴影，突出立体层次同时保留内部岩石、藤蔓、砖石、晶脉与管线细节。
	if box.position.y >= -4.0:
		var lip_shadow := minf(26.0, bounds.size.y)
		var sh_verts := PackedVector2Array([
			top, Vector2(end.x, top.y),
			Vector2(end.x, top.y + lip_shadow), Vector2(top.x, top.y + lip_shadow)
		])
		draw_polygon(sh_verts, PackedColorArray([
			Color("05071288"), Color("05071288"),
			Color("05071200"), Color("05071200")
		]))
	var fade_start := top.y + minf(44.0, bounds.size.y)
	var fade_end := top.y + minf(220.0, bounds.size.y)
	var deep := Color("0508146e")
	var clear := Color("05081400")
	if fade_end > fade_start:
		var vertices := PackedVector2Array([
			Vector2(top.x, fade_start), Vector2(end.x, fade_start),
			Vector2(end.x, fade_end), Vector2(top.x, fade_end)
		])
		draw_polygon(vertices, PackedColorArray([clear, clear, deep, deep]))
	if end.y > fade_end:
		draw_rect(Rect2(top.x, fade_end, bounds.size.x, end.y - fade_end), deep)

func _draw_exposed_trims(box: Rect2, rocks: Array[Rect2], self_idx: int) -> void:
	var trim_tint: Color = TRIM_TINTS.get(room.region, Color("cfd6d0"))
	# 1. 悬空实心岩块或洞顶的底面锯齿包边
	if bottom_tex != null and box.end.y < room.size.y - 2.0:
		var bot_blockers: Array[Vector2] = []
		for j in range(rocks.size()):
			if j == self_idx:
				continue
			var other := rocks[j]
			if other.position.y <= box.end.y + 2.0 and other.end.y > box.end.y - 2.0:
				bot_blockers.append(Vector2(other.position.x, other.end.x))
		for seg in _subtract_intervals(box.position.x, box.end.x, bot_blockers):
			var seg_w := seg.y - seg.x
			if seg_w < 8.0:
				continue
			var dest := Rect2(seg.x - 2.0, box.end.y - BOTTOM_INSET, seg_w + 4.0, BOTTOM_HEIGHT)
			var u0 := seg.x * (float(bottom_tex.get_width()) / BOTTOM_TILE_WORLD)
			var uw := (seg_w + 4.0) * (float(bottom_tex.get_width()) / BOTTOM_TILE_WORLD)
			draw_texture_rect_region(
				bottom_tex,
				dest,
				Rect2(u0, 0.0, uw, float(bottom_tex.get_height())),
				trim_tint,
				false,
				false
			)
	# 2. 左侧暴露崖壁包边
	if left_tex != null and box.position.x > 1.0:
		var left_blockers: Array[Vector2] = []
		for j in range(rocks.size()):
			if j == self_idx:
				continue
			var other := rocks[j]
			if other.position.x < box.position.x + 1.0 and other.end.x >= box.position.x - 2.0:
				left_blockers.append(Vector2(other.position.y, other.end.y))
		for seg in _subtract_intervals(box.position.y, box.end.y, left_blockers):
			if seg.y - seg.x < 4.0:
				continue
			var y0 := maxf(box.position.y, seg.x)
			var y1 := minf(box.end.y, seg.y + 14.0)
			var h := y1 - y0
			var dest := Rect2(box.position.x - WALL_PROTRUDE, y0, WALL_WIDTH, h)
			var v0 := y0 * (float(left_tex.get_height()) / WALL_TILE_WORLD)
			var vh := h * (float(left_tex.get_height()) / WALL_TILE_WORLD)
			draw_texture_rect_region(
				left_tex,
				dest,
				Rect2(0.0, v0, float(left_tex.get_width()), vh),
				trim_tint,
				false,
				false
			)
	# 3. 右侧暴露崖壁包边
	if right_tex != null and box.end.x < room.size.x - 1.0:
		var right_blockers: Array[Vector2] = []
		for j in range(rocks.size()):
			if j == self_idx:
				continue
			var other := rocks[j]
			if other.end.x > box.end.x - 1.0 and other.position.x <= box.end.x + 2.0:
				right_blockers.append(Vector2(other.position.y, other.end.y))
		for seg in _subtract_intervals(box.position.y, box.end.y, right_blockers):
			if seg.y - seg.x < 4.0:
				continue
			var y0 := maxf(box.position.y, seg.x)
			var y1 := minf(box.end.y, seg.y + 14.0)
			var h := y1 - y0
			var dest := Rect2(box.end.x - WALL_WIDTH + WALL_PROTRUDE, y0, WALL_WIDTH, h)
			var v0 := y0 * (float(right_tex.get_height()) / WALL_TILE_WORLD)
			var vh := h * (float(right_tex.get_height()) / WALL_TILE_WORLD)
			draw_texture_rect_region(
				right_tex,
				dest,
				Rect2(0.0, v0, float(right_tex.get_width()), vh),
				trim_tint,
				false,
				false
			)

func _subtract_intervals(start_val: float, end_val: float, blockers: Array[Vector2]) -> Array[Vector2]:
	var segs: Array[Vector2] = [Vector2(start_val, end_val)]
	for b in blockers:
		var next: Array[Vector2] = []
		for s in segs:
			if b.y <= s.x or b.x >= s.y:
				next.append(s)
			else:
				if b.x > s.x:
					next.append(Vector2(s.x, b.x))
				if b.y < s.y:
					next.append(Vector2(b.y, s.y))
		segs = next
	return segs

func _floating_stone(box: Rect2) -> void:
	var depth := clampf(box.size.x * 0.16, 15.0, 21.0)
	var inset_l := 0.0 if box.position.x <= 1.0 else 6.0
	var inset_r := 0.0 if box.end.x >= room.size.x - 1.0 else 6.0
	var body_h := maxf(8.0, depth - 5.0)
	var body := Rect2(
		box.position.x + inset_l,
		box.position.y + 4.0,
		maxf(4.0, box.size.x - inset_l - inset_r),
		body_h
	)
	draw_rect(body, Color("090c14"))
	if fill_tex != null:
		var uv_scale := float(fill_tex.get_width()) / FILL_TILE_WORLD
		var tint: Color = FILL_TINTS.get(room.region, Color("b8bfc8"))
		draw_texture_rect_region(
			fill_tex,
			body,
			Rect2(body.position * uv_scale, body.size * uv_scale),
			tint,
			false,
			false
		)
	var top := body.position
	var end := body.end
	draw_polygon(
		PackedVector2Array([top, Vector2(end.x, top.y), end, Vector2(top.x, end.y)]),
		PackedColorArray([Color("05071255"), Color("05071255"), Color("05081466"), Color("05081466")])
	)
	var trim_tint: Color = TRIM_TINTS.get(room.region, Color("cfd6d0"))
	if bottom_tex != null:
		var bot_h := clampf(depth * 1.12, 19.0, 25.0)
		var bot_dest := Rect2(box.position.x + 1.0, body.end.y - 6.0, maxf(4.0, box.size.x - 2.0), bot_h)
		var u0 := box.position.x * (float(bottom_tex.get_width()) / BOTTOM_TILE_WORLD)
		var uw := maxf(4.0, box.size.x - 2.0) * (float(bottom_tex.get_width()) / BOTTOM_TILE_WORLD)
		draw_texture_rect_region(
			bottom_tex,
			bot_dest,
			Rect2(u0, 0.0, uw, float(bottom_tex.get_height())),
			trim_tint,
			false,
			false
		)
	var wall_w := minf(22.0, box.size.x * 0.26)
	var wall_h := body_h + 7.0
	var v0 := body.position.y * (float(left_tex.get_height()) / WALL_TILE_WORLD) if left_tex != null else 0.0
	if left_tex != null and box.position.x > 1.0:
		var vh := wall_h * (float(left_tex.get_height()) / WALL_TILE_WORLD)
		draw_texture_rect_region(
			left_tex,
			Rect2(box.position.x - 4.0, box.position.y + 1.0, wall_w, wall_h),
			Rect2(0.0, v0, float(left_tex.get_width()), vh),
			trim_tint,
			false,
			false
		)
	if right_tex != null and box.end.x < room.size.x - 1.0:
		var vh := wall_h * (float(right_tex.get_height()) / WALL_TILE_WORLD)
		draw_texture_rect_region(
			right_tex,
			Rect2(box.end.x - wall_w + 4.0, box.position.y + 1.0, wall_w, wall_h),
			Rect2(0.0, v0, float(right_tex.get_width()), vh),
			trim_tint,
			false,
			false
		)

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
		var ky := rng.randf_range(0.207, 0.235) if solid else rng.randf_range(0.188, 0.212)
		var dest := Rect2(x - 0.45, box.position.y - rise * ky, width + 0.9, float(data[2]) * ky)
		var tint := Color("d8dbd5") if solid else Color("e5e7e2")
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
		var dest := Rect2(x - 1, box.position.y - 1.6, step + 2, clampf(step * 0.30, 30, 42))
		draw_texture_rect_region(TIMBERS, dest, Rect2(10, 265, 1232, 230), Color("dbdfdf"))
	for n in [0.1, 0.9]:
		var foot := box.position + Vector2(width * n, 0)
		var top := Vector2(foot.x, _hanger_y(foot))
		draw_line(foot, top, Color("16122182"), 1.0, true)
		draw_line(foot, foot.lerp(top, 0.55), Color("16122144"), 1.15, true)


## 取正上方最近的结构底边；无梁或平台时，挂索延伸到房间顶部。
func _hanger_y(foot: Vector2) -> float:
	var anchor := 0.0
	for surface in room.surfaces:
		var box: Rect2 = surface.box
		if box.position.x < foot.x and foot.x < box.end.x and box.end.y < foot.y - 1.0:
			anchor = maxf(anchor, box.end.y)
	return anchor
