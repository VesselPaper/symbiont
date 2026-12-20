extends RefCounted
## 视野只在失明期间采样。脚步、落地和环境声都留在房间坐标中。
const Plan = preload("res://scripts/expedition/room_plan.gd")
const BINS := 192
const RANGE := 224.0
const TRACE_TIME := 0.85
const DIFFUSE := Vector4(-4096.0, -4096.0, 0.0, 0.0)
var material := ShaderMaterial.new()
var trace := PackedVector4Array([DIFFUSE, DIFFUSE, DIFFUSE, DIFFUSE])
var sources := PackedVector4Array([DIFFUSE, DIFFUSE, DIFFUSE])
var directions := PackedVector2Array()
var distance_map := Image.create_empty(BINS, 1, false, Image.FORMAT_RF)
var walls: ImageTexture
var probe := PhysicsRayQueryParameters2D.new()
var listener := Vector2.ZERO
var attention := Vector2.ZERO
var sampled := Vector2.INF
var facing := 1.0
var breath := 0.0
var time := 0.0
var ready := false
var active := false
var scans := 0

func _init() -> void:
	material.shader = preload("res://scripts/expedition/hearing.gdshader")
	for i in BINS:
		directions.append(Vector2.from_angle((i + .5) * TAU / BINS - PI) * RANGE)
	distance_map.fill(Color(RANGE, 0, 0))
	walls = ImageTexture.create_from_image(distance_map)
	material.set_shader_parameter("rock_range", walls)
	probe.collision_mask = 1

func place(plan: Plan, surfaces: Node, blind: bool) -> void:
	trace.fill(DIFFUSE)
	sources.fill(DIFFUSE)
	sampled = Vector2.INF
	ready = false
	active = blind
	if not blind:
		return
	# 薄台可以下穿。另一侧的灯不会被薄台挡住。
	var thin: Array[RID] = []
	for slab in surfaces.get_children():
		if slab.is_in_group("thin_floor") and slab is CollisionObject2D:
			thin.append(slab.get_rid())
	probe.exclude = thin
	for prop in plan.decor:
		if prop.kind == "cascade":
			sources[0] = Vector4(prop.pos.x, prop.pos.y - 17, 1.0, .61)
		elif prop.kind == "lantern":
			sources[1] = Vector4(prop.pos.x, prop.pos.y - 44 * prop.scale, 2.0, .86)
	for site in plan.sites:
		if site.kind == "altar":
			sources[2] = Vector4(site.pos.x, site.pos.y - 24, 3.0, .56)
	material.set_shader_parameter("sources", sources)

func step(point: Vector2, force: float) -> void:
	if not active:
		return
	if trace[0].w > 0.0 and trace[0].z < .09 and point.distance_to(Vector2(trace[0].x,trace[0].y)) < 18:
		trace[0].w = maxf(trace[0].w, force)
		return
	for i in range(trace.size() - 1, 0, -1):
		trace[i] = trace[i - 1]
	trace[0] = Vector4(point.x, point.y, 0.0, force)

func scan(hero: CharacterBody2D) -> void:
	if not active:
		return
	var eye := hero.global_position - Vector2(0, 9)
	if eye.distance_squared_to(sampled) < 1.0:
		return
	var space := hero.get_world_2d().direct_space_state
	probe.from = eye
	for i in BINS:
		probe.to = eye + directions[i]
		var hit := space.intersect_ray(probe)
		var d: float = RANGE if hit.is_empty() else eye.distance_to(hit.position)
		distance_map.set_pixel(i, 0, Color(d, 0, 0))
	walls.update(distance_map)
	sampled = eye
	scans += 1

func paint(delta: float, hero, strength: float, awakening: float, reduced: bool) -> void:
	active = strength > .001
	if not active:
		return
	var viewport: Viewport = hero.get_viewport()
	var undo := viewport.canvas_transform.affine_inverse()
	var span := undo.basis_xform(viewport.get_visible_rect().size)
	var zoom := viewport.get_camera_2d().zoom.x
	var eye: Vector2 = hero.global_position - Vector2(0, 9)
	var close := smoothstep(2.21, 4.9, zoom)
	if not ready or listener.distance_squared_to(eye) > 128.0 * 128.0:
		listener = eye
		attention = eye
		facing = float(hero._facing)
		ready = true
	time += delta * (.18 if reduced else 1.)
	breath += delta
	for i in trace.size():
		trace[i].z += delta
		if trace[i].z >= TRACE_TIME:
			trace[i].w = 0.
	var momentum: Vector2 = hero.velocity
	facing = lerpf(facing, float(hero._facing), 1.0 - exp(-6.0 * delta))
	listener = listener.lerp(eye, 1.0 - exp(-8.2 * delta))
	listener = eye + (listener - eye).limit_length(32.0)
	var lead := Vector2(facing * 18.0 + momentum.x * .095, clampf(momentum.y * .065, -21, 36))
	attention = attention.lerp(eye + lead * (1. - close), 1.0 - exp(-13.8 * delta))
	attention = eye + (attention - eye).limit_length(54.0)
	material.set_shader_parameter("world_origin", undo.origin)
	material.set_shader_parameter("world_span", span)
	material.set_shader_parameter("eye", eye)
	material.set_shader_parameter("attention", attention)
	material.set_shader_parameter("memory", listener)
	material.set_shader_parameter("steps", trace)
	material.set_shader_parameter("strength", smoothstep(0., 1., strength))
	material.set_shader_parameter("near_lens", close)
	material.set_shader_parameter("drift", time)
	material.set_shader_parameter("pulse", 0. if reduced else pow(.5+.5*sin(breath*4.3),4.))
	material.set_shader_parameter("echo_gain", .33 if reduced else 1.0)
	material.set_shader_parameter("awakening", awakening)
