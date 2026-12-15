extends Node2D
## 可在关卡图纸上摆放的布景。场景节点跟随镜头的真实位置，远景在 Vista 中独立移动。
const Art = preload("res://scripts/expedition/illustrations.gd")
const Plan = preload("res://scripts/expedition/room_plan.gd")
const HEIGHTS := {
	"arch": 104, "house": 151, "workshop": 158, "derrick": 161, "bell": 64,
	"lantern": 74, "bones": 27, "shrub": 42, "ore": 44, "pipe": 56
}
var wheels: Array[Sprite2D] = []
var lamps: Array[Sprite2D] = []
var current := 0.0
var room: Plan

func arrange(plan: Plan) -> void:
	room = plan
	z_index = -5
	for prop in plan.decor:
		_add_prop(prop.kind, prop.pos, prop.scale)
	# 昏暗区域栖息的零星小物轮廓，留出交互点附近的轮廓空间。
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(plan.id)
	for surface in plan.surfaces:
		var box: Rect2 = surface.box
		if surface.type != "rock" or box.position.y < 50:
			continue
		var x := box.position.x + rng.randf_range(18, 76)
		while x < box.end.x - 12:
			var p := Vector2(x, box.position.y)
			var blank := true
			for site in plan.sites:
				if p.distance_to(site.pos) < 55:
					blank = false
					break
			if blank:
				match plan.region:
					"moss": _add_prop("shrub", p, rng.randf_range(0.23, 0.39))
					"karst": _add_prop("bones", p, rng.randf_range(0.2, 0.48))
					"mine": _add_prop("ore", p, rng.randf_range(0.23, 0.42))
			x += rng.randf_range(145, 295)
	queue_redraw()

func _add_prop(key: String, point: Vector2, s: float) -> void:
	if key == "wheel":
		var spoke := Art.figure(self, "wheel", 87 * s, point)
		spoke.offset.y = 0
		spoke.modulate = Color("8d87a2cc")
		wheels.append(spoke)
	elif key == "arrows":
		Art.figure(self, "arrows", 43 * s, point + Vector2(0, 2)).modulate = Color("ddd4c0")
	elif key == "ruins":
		Art.figure(self, "arch", 81, point + Vector2(-18, 36)).modulate = Color("969b92")
		_add_prop("shrub", point, 0.55)
	elif key == "cascade":
		_waterfall(point, s)
	elif HEIGHTS.has(key):
		var prop := Art.figure(self, key, float(HEIGHTS[key]) * s, point + Vector2(0, 2))
		match key:
			"lantern":
				var at := point + Vector2(20, -48) * s
				lamps.append(Art.halo(self, at, Vector2(117, 137) * s, Color("ffb34855")))
				Art.halo(self, at, Vector2(26, 32) * s, Color("ffdc82ac"))
				Art.halo(self, point, Vector2(82, 16) * s, Color("ffc87547"))
			"house", "workshop":
				prop.modulate = Color("c7c6d6")
				var at := point + (Vector2(17, -89) if key == "house" else Vector2(24, -29)) * s
				Art.halo(self, at, Vector2(60, 72) * s, Color("ffbc673e"))
			"ore":
				prop.modulate = Color("92b8ca")
				Art.halo(self, point + Vector2(0, -19) * s, Vector2(63, 54) * s, Color("55fbf944"))
			"bones", "shrub", "arch", "pipe", "derrick":
				prop.modulate = Color("b6bcc7")
			"bell":
				prop.modulate = Color("ced2da")

func _waterfall(p: Vector2, s: float) -> void:
	var spray := CPUParticles2D.new()
	spray.amount = 35
	spray.position = p + Vector2(0, -335)
	spray.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	spray.emission_rect_extents = Vector2(17, 17) * s
	spray.direction = Vector2.DOWN
	spray.initial_velocity_min = 160
	spray.initial_velocity_max = 182
	spray.spread = 1.6
	spray.scale_amount_min = 0.4
	spray.scale_amount_max = 1.3
	spray.gravity = Vector2(0, 304)
	spray.lifetime = 1.04
	spray.preprocess = 1.05
	spray.color = Color("b3eff847")
	var tex := GradientTexture2D.new()
	tex.width = 3
	tex.height = 68
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	var g := Gradient.new()
	g.set_color(0, Color.TRANSPARENT)
	g.set_color(1, Color.WHITE)
	tex.gradient = g
	spray.texture = tex
	add_child(spray)
	Art.halo(self, p + Vector2(0, -5), Vector2(134, 52) * s, Color("c5fdfa98"))

func _process(delta: float) -> void:
	current += delta
	for i in range(wheels.size()):
		wheels[i].rotation += delta * (0.082 if i % 2 == 0 else -0.074)
	for lamp in lamps:
		lamp.modulate.a = 0.31 + sin(current * 5.5 + lamp.position.x) * 0.035 + sin(current * 13.0) * 0.017

func _draw() -> void:
	if room == null:
		return
	for prop in room.decor:
		draw_set_transform(prop.pos, 0, Vector2.ONE * prop.scale)
		match prop.kind:
			"wires": _wires()
			"cascade":
				draw_rect(Rect2(-17, -452, 34, 452), Color("b5ecec22"))
				draw_rect(Rect2(-8, -452, 10, 452), Color("ecfffa29"))
	draw_set_transform(Vector2.ZERO)

func _wires() -> void:
	for y in [26.0, 40.0]:
		var points := PackedVector2Array()
		for n in range(41):
			var ratio := float(n) / 40
			var p := Vector2(ratio * 380.0 - 190, sin(ratio * PI) * y - ratio * 25)
			points.append(p)
			if n % 5 == 0 and y == 40:
				draw_line(p, p + Vector2(0, 6), Color("171620"), 1.3)
				draw_circle(p + Vector2(0, 7), 1.9, Color("f5ba64"))
		draw_polyline(points, Color("12121dcc"), 1.5, true)
