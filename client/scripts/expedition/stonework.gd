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
const FILL_TILE_WORLD := 224.0
const WALL_TILE_WORLD := 78.0
const BOTTOM_HEIGHT := 34.0
const BOTTOM_INSET := 12.0
const BOTTOM_TILE_WORLD := 88.0
const CORNER_WALL_OVERLAP := 26.0
const CORNER_WALL_FADE := 30.0
const CORNER_LIP_OVERLAP := 20.0
const CORNER_LIP_FADE := 26.0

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
	var floor_ref_y := _compute_floor_ref_y(rocks)
	# 1. 所有实心岩块先用世界坐标连续纹理铺底，避免相邻方块拼缝处出现亮度断层。
	for i in range(rocks.size()):
		_bedrock_fill(rocks[i], rocks, i)
	# 2. 使用统一纵深基准绘制地下暗部过渡，并在暴露顶面下方加柔边阴影。
	for i in range(rocks.size()):
		_bedrock_shading(rocks[i], rocks, i, floor_ref_y)
	# 3. 绘制所有暴露的底面悬岩及左右崖壁包边，在内拐角处平滑渐隐入岩体。
	for i in range(rocks.size()):
		_draw_exposed_trims(rocks[i], rocks, i)
	# 4. 绘制实心岩块暴露顶面的苔藓石缘，内拐角向崖壁根部延伸渐隐衔接。
	for i in range(rocks.size()):
		if rocks[i].position.y >= -4.0:
			_draw_solid_top_lips(rocks[i], rocks, i)
	# 5. 绘制悬空木台及加厚浮空石台。
	for surface in room.surfaces:
		if surface.type == "plank":
			_wood(surface.box)
		elif surface.type != "rock":
			_floating_stone(surface.box)
			_lip_span(surface.box.position.x, surface.box.end.x, surface.box.position.y, false, false, false)

func _compute_floor_ref_y(rocks: Array[Rect2]) -> float:
	var best := room.size.y * 0.72
	var found := false
	for box in rocks:
		if box.position.y >= 120.0 and box.end.y >= room.size.y - 4.0:
			if not found or box.position.y < best:
				best = box.position.y
				found = true
	return best

func _bedrock_fill(box: Rect2, rocks: Array[Rect2], self_idx: int) -> void:
	var covered_top := _exposed_top_segments(box, rocks, self_idx).is_empty()
	var top_pad := -1.0 if (box.position.y < -4.0 or covered_top) else 4.0
	var bounds := Rect2(
		box.position.x - 0.5,
		box.position.y + top_pad,
		box.size.x + 1.0,
		maxf(1.0, box.size.y - top_pad + 0.5)
	)
	_draw_bedrock_rect(bounds)
	# 若本岩块顶面局部被上方墙体压住（如左壁叠在地面上），补齐该区段顶部 4px 岩体，消除水平缝隙。
	if not covered_top and box.position.y >= -4.0:
		for j in range(rocks.size()):
			if j == self_idx:
				continue
			var other := rocks[j]
			if other.position.y < box.position.y - 1.0 and other.end.y >= box.position.y - 2.0:
				var ox0 := maxf(box.position.x, other.position.x) - 0.5
				var ox1 := minf(box.end.x, other.end.x) + 0.5
				if ox1 - ox0 > 1.0:
					_draw_bedrock_rect(Rect2(ox0, box.position.y - 2.0, ox1 - ox0, 8.0))

func _draw_bedrock_rect(bounds: Rect2) -> void:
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

func _bedrock_shading(box: Rect2, rocks: Array[Rect2], self_idx: int, floor_ref_y: float) -> void:
	var top_segs := _exposed_top_segments(box, rocks, self_idx)
	if box.position.y<0 and box.size.x>=68:
		var depth := minf(box.size.y,138.0)
		var umbra := Color("0407109e")
		draw_rect(Rect2(box.position,Vector2(box.size.x,box.size.y-depth)),umbra)
		_draw_faded_color_rect(Rect2(box.position.x,box.end.y-depth,box.size.x,depth),umbra,Color("04071012"),0,0)
	# 仅在暴露顶面下方投射柔和阴影，遇到相邻高墙时水平渐隐，防止地下产生竖直硬接缝。
	if box.position.y >= -4.0:
		var lip_shadow := minf(26.0, maxf(0.0, box.size.y - 4.0))
		if lip_shadow > 1.0:
			for seg in top_segs:
				var left_wall := _has_wall_above(seg.x, box.position.y, rocks, self_idx, -1)
				var right_wall := _has_wall_above(seg.y, box.position.y, rocks, self_idx, 1)
				var fl := 24.0 if left_wall else 0.0
				var fr := 24.0 if right_wall else 0.0
				_draw_faded_color_rect(
					Rect2(seg.x, box.position.y + 4.0, seg.y - seg.x, lip_shadow),
					Color("05071278"),
					Color("05071200"),
					fl,
					fr
				)
	# 全房共用同一纵深渐变基准，相邻高低台阶在地下完全连贯无明暗竖线。
	var fade_start := floor_ref_y + 48.0
	var fade_end := floor_ref_y + 225.0
	var y0 := maxf(box.position.y + 4.0, fade_start)
	var y1 := minf(box.end.y, fade_end)
	var deep := Color("040811ba")
	if y1 > y0:
		var t0 := clampf((y0 - fade_start) / (fade_end - fade_start), 0.0, 1.0)
		var t1 := clampf((y1 - fade_start) / (fade_end - fade_start), 0.0, 1.0)
		var c0 := Color(deep.r, deep.g, deep.b, deep.a * t0)
		var c1 := Color(deep.r, deep.g, deep.b, deep.a * t1)
		draw_polygon(
			PackedVector2Array([
				Vector2(box.position.x, y0), Vector2(box.end.x, y0),
				Vector2(box.end.x, y1), Vector2(box.position.x, y1)
			]),
			PackedColorArray([c0, c0, c1, c1])
		)
	if box.end.y > fade_end:
		var dy0 := maxf(box.position.y, fade_end)
		draw_rect(Rect2(box.position.x, dy0, box.size.x, box.end.y - dy0), deep)

func _draw_exposed_trims(box: Rect2, rocks: Array[Rect2], self_idx: int) -> void:
	var trim_tint: Color = TRIM_TINTS.get(room.region, Color("cfd6d0"))
	# 1. 悬空实心岩块或洞顶的底面锯齿包边，两端遇到侧墙时渐隐过渡。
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
			var hit_l := seg.x > box.position.x + 1.0 or _has_wall_below(seg.x, box.end.y, rocks, self_idx, -1)
			var hit_r := seg.y < box.end.x - 1.0 or _has_wall_below(seg.y, box.end.y, rocks, self_idx, 1)
			var x0 := seg.x - (16.0 if hit_l else 2.0)
			var x1 := seg.y + (16.0 if hit_r else 2.0)
			var dest := Rect2(x0, box.end.y - BOTTOM_INSET, x1 - x0, BOTTOM_HEIGHT)
			var u0 := x0 * (float(bottom_tex.get_width()) / BOTTOM_TILE_WORLD)
			var uw := (x1 - x0) * (float(bottom_tex.get_width()) / BOTTOM_TILE_WORLD)
			_draw_faded_tex_rect(
				bottom_tex,
				dest,
				Rect2(u0, 0.0, uw, float(bottom_tex.get_height())),
				trim_tint,
				22.0 if hit_l else 0.0,
				22.0 if hit_r else 0.0,
				0.0,
				0.0
			)
	# 2. 左侧暴露崖壁包边，在底部内拐角及顶部内拐角处平滑渐隐入地面岩层。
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
			var hits_ceiling := seg.x > box.position.y + 1.0
			var hits_floor := seg.y < box.end.y - 1.0
			var at_top_rim := (not hits_ceiling) and box.position.y >= -4.0
			var at_bot_rim := (not hits_floor) and box.end.y < room.size.y - 2.0
			var y0 := maxf(box.position.y, seg.x - CORNER_WALL_OVERLAP) if hits_ceiling else (seg.x + 2.0 if at_top_rim else seg.x)
			var y1 := minf(box.end.y, seg.y + CORNER_WALL_OVERLAP) if hits_floor else seg.y
			var h := y1 - y0
			if h < 4.0:
				continue
			var ft := CORNER_WALL_FADE if hits_ceiling else (10.0 if at_top_rim else 0.0)
			var fb := CORNER_WALL_FADE if hits_floor else (10.0 if at_bot_rim else 0.0)
			var dest := Rect2(box.position.x - WALL_PROTRUDE, y0, WALL_WIDTH, h)
			var v0 := y0 * (float(left_tex.get_height()) / WALL_TILE_WORLD)
			var vh := h * (float(left_tex.get_height()) / WALL_TILE_WORLD)
			_draw_faded_tex_rect(
				left_tex,
				dest,
				Rect2(0.0, v0, float(left_tex.get_width()), vh),
				trim_tint,
				0.0,
				6.0,
				ft,
				fb
			)
	# 3. 右侧暴露崖壁包边，在底部内拐角及顶部内拐角处平滑渐隐入地面岩层。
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
			var hits_ceiling := seg.x > box.position.y + 1.0
			var hits_floor := seg.y < box.end.y - 1.0
			var at_top_rim := (not hits_ceiling) and box.position.y >= -4.0
			var at_bot_rim := (not hits_floor) and box.end.y < room.size.y - 2.0
			var y0 := maxf(box.position.y, seg.x - CORNER_WALL_OVERLAP) if hits_ceiling else (seg.x + 2.0 if at_top_rim else seg.x)
			var y1 := minf(box.end.y, seg.y + CORNER_WALL_OVERLAP) if hits_floor else seg.y
			var h := y1 - y0
			if h < 4.0:
				continue
			var ft := CORNER_WALL_FADE if hits_ceiling else (10.0 if at_top_rim else 0.0)
			var fb := CORNER_WALL_FADE if hits_floor else (10.0 if at_bot_rim else 0.0)
			var dest := Rect2(box.end.x - WALL_WIDTH + WALL_PROTRUDE, y0, WALL_WIDTH, h)
			var v0 := y0 * (float(right_tex.get_height()) / WALL_TILE_WORLD)
			var vh := h * (float(right_tex.get_height()) / WALL_TILE_WORLD)
			_draw_faded_tex_rect(
				right_tex,
				dest,
				Rect2(0.0, v0, float(right_tex.get_width()), vh),
				trim_tint,
				6.0,
				0.0,
				ft,
				fb
			)

func _draw_solid_top_lips(box: Rect2, rocks: Array[Rect2], self_idx: int) -> void:
	for seg in _exposed_top_segments(box, rocks, self_idx):
		if seg.y - seg.x < 4.0:
			continue
		var left_wall := _has_wall_above(seg.x, box.position.y, rocks, self_idx, -1)
		var right_wall := _has_wall_above(seg.y, box.position.y, rocks, self_idx, 1)
		_lip_span(seg.x, seg.y, box.position.y, true, left_wall, right_wall)
		if left_wall:
			_draw_inner_corner_shadow(Vector2(seg.x, box.position.y), 1.0)
		if right_wall:
			_draw_inner_corner_shadow(Vector2(seg.y, box.position.y), -1.0)

func _exposed_top_segments(box: Rect2, rocks: Array[Rect2], self_idx: int) -> Array[Vector2]:
	var top_blockers: Array[Vector2] = []
	for j in range(rocks.size()):
		if j == self_idx:
			continue
		var other := rocks[j]
		if other.position.y < box.position.y - 1.0 and other.end.y >= box.position.y - 2.0:
			top_blockers.append(Vector2(other.position.x, other.end.x))
	return _subtract_intervals(box.position.x, box.end.x, top_blockers)

func _has_wall_above(edge_x: float, floor_y: float, rocks: Array[Rect2], self_idx: int, side_dir: int) -> bool:
	for j in range(rocks.size()):
		if j == self_idx:
			continue
		var other := rocks[j]
		if other.position.y >= floor_y - 4.0 or other.end.y < floor_y - 2.0:
			continue
		if side_dir < 0:
			if other.end.x >= edge_x - 3.0 and other.position.x < edge_x - 2.0:
				return true
		else:
			if other.position.x <= edge_x + 3.0 and other.end.x > edge_x + 2.0:
				return true
	return false

func _has_wall_below(edge_x: float, ceil_y: float, rocks: Array[Rect2], self_idx: int, side_dir: int) -> bool:
	for j in range(rocks.size()):
		if j == self_idx:
			continue
		var other := rocks[j]
		if other.end.y <= ceil_y + 4.0 or other.position.y > ceil_y + 2.0:
			continue
		if side_dir < 0:
			if other.end.x >= edge_x - 3.0 and other.position.x < edge_x - 2.0:
				return true
		else:
			if other.position.x <= edge_x + 3.0 and other.end.x > edge_x + 2.0:
				return true
	return false

func _draw_inner_corner_shadow(corner: Vector2, floor_dir: float) -> void:
	# 内拐角柔和根部闭塞阴影，让垂直崖壁自然扎根进苔藓地面。
	var center_col := Color(0.02, 0.035, 0.045, 0.38)
	var edge_col := Color(0.02, 0.035, 0.045, 0.0)
	var rx := 26.0 * floor_dir
	var ry := 28.0
	var steps := 6
	var prev := corner + Vector2(0.0, -ry)
	for i in range(1, steps + 1):
		var ang := (float(i) / steps) * PI * 0.5
		var curr := corner + Vector2(sin(ang) * rx, -cos(ang) * ry)
		draw_polygon(
			PackedVector2Array([corner, prev, curr]),
			PackedColorArray([center_col, edge_col, edge_col])
		)
		prev = curr

func _draw_faded_color_rect(rect: Rect2, top_col: Color, bot_col: Color, fl: float, fr: float) -> void:
	if rect.size.x <= 0.5 or rect.size.y <= 0.5:
		return
	var left_f := minf(fl, rect.size.x * 0.45)
	var right_f := minf(fr, rect.size.x * 0.45)
	var xs: Array[float] = [rect.position.x]
	var ax: Array[float] = [0.0 if left_f > 0.5 else 1.0]
	if left_f > 0.5:
		xs.append(rect.position.x + left_f)
		ax.append(1.0)
	if right_f > 0.5:
		var rx := rect.end.x - right_f
		if rx > xs[xs.size() - 1] + 0.5:
			xs.append(rx)
			ax.append(1.0)
	xs.append(rect.end.x)
	ax.append(0.0 if right_f > 0.5 else 1.0)
	for i in range(xs.size() - 1):
		var x0 := xs[i]
		var x1 := xs[i + 1]
		if x1 - x0 <= 0.1:
			continue
		var t0 := Color(top_col.r, top_col.g, top_col.b, top_col.a * ax[i])
		var t1 := Color(top_col.r, top_col.g, top_col.b, top_col.a * ax[i + 1])
		var b0 := Color(bot_col.r, bot_col.g, bot_col.b, bot_col.a * ax[i])
		var b1 := Color(bot_col.r, bot_col.g, bot_col.b, bot_col.a * ax[i + 1])
		draw_polygon(
			PackedVector2Array([
				Vector2(x0, rect.position.y), Vector2(x1, rect.position.y),
				Vector2(x1, rect.end.y), Vector2(x0, rect.end.y)
			]),
			PackedColorArray([t0, t1, b1, b0])
		)

func _draw_faded_tex_rect(
	tex: Texture2D,
	dest: Rect2,
	src_px: Rect2,
	tint: Color,
	fl: float,
	fr: float,
	ft: float,
	fb: float
) -> void:
	if tex == null or dest.size.x <= 0.5 or dest.size.y <= 0.5:
		return
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	if tw <= 0.0 or th <= 0.0:
		return
	var f_l := minf(fl, dest.size.x * 0.48)
	var f_r := minf(fr, dest.size.x * 0.48)
	var f_t := minf(ft, dest.size.y * 0.48)
	var f_b := minf(fb, dest.size.y * 0.48)

	var xs: Array[float] = [0.0]
	var ax: Array[float] = [0.0 if f_l > 0.5 else 1.0]
	if f_l > 0.5:
		xs.append(f_l / dest.size.x)
		ax.append(1.0)
	if f_r > 0.5:
		var rx := 1.0 - f_r / dest.size.x
		if rx > xs[xs.size() - 1] + 0.002:
			xs.append(rx)
			ax.append(1.0)
	xs.append(1.0)
	ax.append(0.0 if f_r > 0.5 else 1.0)

	var ys: Array[float] = [0.0]
	var ay: Array[float] = [0.0 if f_t > 0.5 else 1.0]
	if f_t > 0.5:
		ys.append(f_t / dest.size.y)
		ay.append(1.0)
	if f_b > 0.5:
		var by := 1.0 - f_b / dest.size.y
		if by > ys[ys.size() - 1] + 0.002:
			ys.append(by)
			ay.append(1.0)
	ys.append(1.0)
	ay.append(0.0 if f_b > 0.5 else 1.0)

	var u_start := src_px.position.x / tw
	var u_span := src_px.size.x / tw
	var v_start := src_px.position.y / th
	var v_span := src_px.size.y / th

	for iy in range(ys.size() - 1):
		var ty0 := ys[iy]
		var ty1 := ys[iy + 1]
		if ty1 - ty0 <= 0.0005:
			continue
		var py0 := dest.position.y + ty0 * dest.size.y
		var py1 := dest.position.y + ty1 * dest.size.y
		var v0 := v_start + ty0 * v_span
		var v1 := v_start + ty1 * v_span
		for ix in range(xs.size() - 1):
			var tx0 := xs[ix]
			var tx1 := xs[ix + 1]
			if tx1 - tx0 <= 0.0005:
				continue
			var px0 := dest.position.x + tx0 * dest.size.x
			var px1 := dest.position.x + tx1 * dest.size.x
			var u0 := u_start + tx0 * u_span
			var u1 := u_start + tx1 * u_span
			var c00 := Color(tint.r, tint.g, tint.b, tint.a * ax[ix] * ay[iy])
			var c10 := Color(tint.r, tint.g, tint.b, tint.a * ax[ix + 1] * ay[iy])
			var c11 := Color(tint.r, tint.g, tint.b, tint.a * ax[ix + 1] * ay[iy + 1])
			var c01 := Color(tint.r, tint.g, tint.b, tint.a * ax[ix] * ay[iy + 1])
			draw_polygon(
				PackedVector2Array([Vector2(px0, py0), Vector2(px1, py0), Vector2(px1, py1), Vector2(px0, py1)]),
				PackedColorArray([c00, c10, c11, c01]),
				PackedVector2Array([Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)]),
				tex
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

func _lip_span(
	seg_x0: float,
	seg_x1: float,
	top_y: float,
	solid: bool,
	left_wall: bool,
	right_wall: bool
) -> void:
	var data: Array = STRIPS[room.region]
	var rise := float(data[1] - data[0])
	var ext_l := CORNER_LIP_OVERLAP if (solid and left_wall) else (4.0 if (solid and seg_x0 > 1.0) else 0.45)
	var ext_r := CORNER_LIP_OVERLAP if (solid and right_wall) else (4.0 if (solid and seg_x1 < room.size.x - 1.0) else 0.45)
	var full_x0 := seg_x0 - ext_l
	var full_x1 := seg_x1 + ext_r
	var full_w := full_x1 - full_x0
	var pieces := maxi(1, ceili(full_w / 320.0))
	var step := full_w / pieces
	var seam_overlap := 14.0 if pieces > 1 else 0.0
	for n in range(pieces):
		var px0 := full_x0 + step * n - (seam_overlap * 0.5 if n > 0 else 0.0)
		var px1 := full_x0 + step * (n + 1) + (seam_overlap * 0.5 if n < pieces - 1 else 0.0)
		var pw := px1 - px0
		var span := clampf(pw * 3.75, 457, 1234)
		var start := 10.0 + rng.randf_range(0.0, 1234.0 - span)
		var ky := rng.randf_range(0.207, 0.235) if solid else rng.randf_range(0.188, 0.212)
		var dest := Rect2(px0, top_y - rise * ky, pw, float(data[2]) * ky)
		var tint := Color("d8dbd5") if solid else Color("e5e7e2")
		if room.region == "engine":
			tint *= Color("ffba94")
		var fl := 0.0
		var fr := 0.0
		if n == 0:
			if solid and left_wall:
				fl = CORNER_LIP_FADE
			elif solid and seg_x0 > 1.0:
				fl = 6.0
		else:
			fl = seam_overlap
		if n == pieces - 1:
			if solid and right_wall:
				fr = CORNER_LIP_FADE
			elif solid and seg_x1 < room.size.x - 1.0:
				fr = 6.0
		else:
			fr = seam_overlap
		_draw_faded_tex_rect(
			EDGE,
			dest,
			Rect2(start, data[0], span, data[2]),
			tint,
			fl,
			fr,
			0.0,
			0.0
		)
		if not solid:
			draw_line(
				Vector2(maxf(seg_x0 + 2.0, px0), top_y),
				Vector2(minf(seg_x1 - 2.0, px1), top_y),
				Color(1.0, 0.94, 0.67, 0.45),
				1.0,
				true
			)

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
