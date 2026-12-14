extends CanvasLayer
## 远景只跟随镜头的一小部分位移，宽窄屏都保持原始画幅。
const Plan = preload("res://scripts/expedition/room_plan.gd")
const Atlas = preload("res://scripts/expedition/atlas.gd")
const Art = preload("res://components/art_util.gd")
var room: Plan
var view: Camera2D
var backdrop := Sprite2D.new()
var veil := Sprite2D.new()
var glow := Art.radial_texture(256)
var flecks := CPUParticles2D.new()

func _ready() -> void:
	layer = -12
	var paper := ShaderMaterial.new()
	paper.shader = preload("res://scripts/expedition/paper.gdshader")
	backdrop.material = paper
	add_child(backdrop)
	veil.texture = glow
	add_child(veil)
	flecks.amount = 82
	flecks.lifetime = 8
	flecks.preprocess = 7
	flecks.explosiveness = 0.0
	flecks.texture = Art.radial_texture(16)
	flecks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	flecks.gravity = Vector2.ZERO
	flecks.direction = Vector2(0.3, -1)
	flecks.spread = 42
	flecks.initial_velocity_min = 10
	flecks.initial_velocity_max = 34
	flecks.scale_amount_min = 0.15
	flecks.scale_amount_max = 0.6
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color.TRANSPARENT, Color.WHITE, Color.WHITE, Color.TRANSPARENT])
	ramp.offsets = PackedFloat32Array([0, 0.17, 0.6, 1])
	flecks.color_ramp = ramp
	add_child(flecks)

func place(plan: Plan, camera: Camera2D) -> void:
	room = plan
	view = camera
	backdrop.texture = load("res://assets/art/ink/" + plan.plate + ".svg")
	backdrop.modulate = Color.WHITE
	veil.modulate = Color(Atlas.tone(room.id), 0.13)
	flecks.color = Color(Atlas.tone(room.id).lightened(0.45), 0.87)
	backdrop.flip_h = false
	if room.id == "shell":
		backdrop.flip_h = true
		backdrop.modulate = Color("c5afa1")
	elif room.id == "ossuary":
		backdrop.modulate = Color("94a6bc")
	elif room.id == "sump":
		backdrop.flip_h = true
		backdrop.modulate = Color("a895c2")
	else:
		backdrop.flip_h = false
	_process(0)

func _process(_delta: float) -> void:
	if view == null or backdrop.texture == null:
		return
	var dims := get_viewport().get_visible_rect().size
	var tex := backdrop.texture.get_size()
	var k := maxf(dims.x / tex.x, dims.y / tex.y) * 1.21
	var half := dims * 0.5
	var world := dims / view.zoom
	var center := view.get_screen_center_position()
	var fraction := (center - world * 0.5) / (room.size - world).max(Vector2.ONE)
	fraction = fraction.clamp(Vector2.ZERO, Vector2.ONE)
	backdrop.scale = Vector2.ONE * k
	backdrop.position = tex * k * 0.5 - (tex * k - dims) * fraction
	veil.position = half + (Vector2.ONE * 0.5 - fraction) * 140.0
	veil.scale = Vector2(dims.x * 1.2, dims.y * 1.5) / 256.0
	flecks.position = half + Vector2(0, 72) + (room.size * 0.5 - center) * 0.19
	flecks.emission_rect_extents = half + Vector2(190, 100)
