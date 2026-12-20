extends CanvasLayer
## 洞壁、岩顶和游尘共用镜头位移。
const Plan = preload("res://scripts/expedition/room_plan.gd")
const Atlas = preload("res://scripts/expedition/atlas.gd")
const Art = preload("res://components/art_util.gd")
const ROCK := preload("res://assets/art/hollows/basalt.png")
const WALL_COLORS := {
	"moss": "609b89", "falls": "5793a7", "karst": "97898a",
	"village": "77708b", "chapel": "98718a", "mine": "428899",
	"engine": "ad6445", "boiler": "906d56", "trestle": "657998"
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
	backdrop.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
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
	cave.set_shader_parameter("tint",Color(WALL_COLORS[plan.plate]))
	cave.set_shader_parameter("seed",float(hash(room.id)%175)*0.11)
	cave.set_shader_parameter("vault",0.16 if room.region == "village" else 0.20)
	backdrop.texture = ROCK
	cave.set_shader_parameter("rock",load("res://assets/art/hollows/terrain/" + plan.region + "_fill.png"))
	veil.modulate = Color(Atlas.tone(room.id), 0.061)
	flecks.color = Color(Atlas.tone(room.id).lightened(0.28), 0.53)
	_process(0)

func _process(_delta: float) -> void:
	if view == null or backdrop.texture == null:
		return
	var dims := get_viewport().get_visible_rect().size
	var half := dims * 0.5
	var center := view.get_screen_center_position()
	cave.set_shader_parameter("travel",center)
	cave.set_shader_parameter("span",dims/view.zoom)
	backdrop.position = half
	backdrop.scale = dims / backdrop.texture.get_size()
	veil.position = half
	veil.scale = Vector2(dims.x, dims.y) / 256.0
	flecks.position = half + Vector2(0, 72) + (room.size * 0.5 - center) * 0.19
	flecks.emission_rect_extents = half + Vector2(190, 100)
