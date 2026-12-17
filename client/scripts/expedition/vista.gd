extends CanvasLayer
## 洞壁、岩顶和游尘共用镜头位移。
const Plan = preload("res://scripts/expedition/room_plan.gd")
const Atlas = preload("res://scripts/expedition/atlas.gd")
const Art = preload("res://components/art_util.gd")
const TONES := {
	"moss": "bdcbc0", "falls": "d0dbda", "karst": "c2c4ce",
	"village": "e4e1eb", "chapel": "e3ded7", "mine": "bad4d9",
	"engine": "c6bcc5", "boiler": "c8cbd7", "trestle": "a4bdc6"
}
var cave := ShaderMaterial.new()
var room: Plan
var view: Camera2D
var backdrop := Sprite2D.new()
var veil := Sprite2D.new()
var glow := Art.radial_texture(256)
var flecks := CPUParticles2D.new()

func _ready() -> void:
	layer = -12
	cave.shader = preload("res://scripts/expedition/dungeon.gdshader")
	cave.set_shader_parameter("rock",preload("res://assets/art/hollows/basalt.png"))
	backdrop.material = cave
	add_child(backdrop)
	veil.texture = glow
	add_child(veil)
	flecks.amount = 27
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
	cave.set_shader_parameter("tint",Color(Atlas.tone(room.id)))
	cave.set_shader_parameter("seed",float(hash(room.id)%175)*0.11)
	cave.set_shader_parameter("vault",0.20 if room.region in ["mine","village"] else 0.143)
	backdrop.texture = load("res://assets/art/hollows/" + plan.plate + ".png")
	backdrop.modulate = Color(TONES[plan.plate])
	veil.modulate = Color(Atlas.tone(room.id), 0.082)
	flecks.color = Color(Atlas.tone(room.id).lightened(0.45), 0.64)
	if room.id == "shell":
		backdrop.flip_h = true
		backdrop.modulate = Color("c5afa1")
	elif room.id == "ossuary":
		backdrop.modulate = Color("94a6bc")
	elif room.id == "sump":
		backdrop.flip_h = true
		backdrop.modulate = Color("a895c2")
	elif room.id == "village":
		backdrop.flip_h = false
		backdrop.modulate = Color("8b96ae")
		veil.modulate = Color("6b7c98", 0.065)
	elif room.id == "smithy":
		backdrop.flip_h = false
		backdrop.modulate = Color("6e5548")
		veil.modulate = Color("ff9e48", 0.11)
		flecks.color = Color("ffc270", 0.72)
	elif room.id == "shed":
		backdrop.flip_h = false
		backdrop.modulate = Color("545e6e")
		veil.modulate = Color("869ab2", 0.055)
	else:
		backdrop.flip_h = false
	_process(0)

func _process(_delta: float) -> void:
	if view == null or backdrop.texture == null:
		return
	var dims := get_viewport().get_visible_rect().size
	var tex := backdrop.texture.get_size()
	var k := maxf(dims.x / tex.x, dims.y / tex.y) * (1.36 if room.id == "warden" else 1.68)
	var half := dims * 0.5
	var world := dims / view.zoom
	var center := view.get_screen_center_position()
	var fraction := (center - world * 0.5) / (room.size - world).max(Vector2.ONE)
	fraction = fraction.clamp(Vector2.ZERO, Vector2.ONE)
	cave.set_shader_parameter("travel",center * Vector2(0.00032,0.00016))
	fraction = Vector2(0.32,0.43) + fraction * Vector2(0.36,0.31)
	if room.id == "warden":
		fraction.y = 0.50
	backdrop.scale = Vector2.ONE * k
	backdrop.position = tex * k * 0.5 - (tex * k - dims) * fraction
	veil.position = half + (Vector2.ONE * 0.5 - fraction) * 140.0
	veil.scale = Vector2(dims.x * 1.2, dims.y * 1.5) / 256.0
	flecks.position = half + Vector2(0, 72) + (room.size * 0.5 - center) * 0.19
	flecks.emission_rect_extents = half + Vector2(190, 100)
