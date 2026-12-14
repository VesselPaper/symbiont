extends RefCounted
## 场景、对话和图鉴共用裁切框。每幅画以底部中央为落点。
const Art = preload("res://components/art_util.gd")
const PEOPLE = preload("res://assets/art/hollows/people.png")
const PORTRAITS := {
	"keeper": Rect2(6, 36, 572, 851),
	"engineer": Rect2(647, 91, 557, 796),
	"priest": Rect2(1204, 0, 515, 887),
}
const FIGURES := {
	"wheel": preload("res://assets/art/ink/wheel.svg"),
	"arrows": preload("res://assets/art/ink/arrows.svg"),
	"coals": preload("res://assets/art/ink/coals.svg"),
	"sword": preload("res://assets/art/ink/sword.svg"),
	"coins": preload("res://assets/art/ink/coins.svg"),
	"tonic": preload("res://assets/art/ink/tonic.svg"),
	"tag": preload("res://assets/art/ink/tag.svg"),
	"fuse": preload("res://assets/art/ink/fuse.svg"),
	"part": preload("res://assets/art/ink/part.svg"),
	"warden": preload("res://assets/art/ink/warden.svg"),
	"windup": preload("res://assets/art/ink/windup.svg"),
	"smash": preload("res://assets/art/ink/smash.svg"),
	"arch": preload("res://assets/art/ink/arch.svg"),
	"house": preload("res://assets/art/ink/house.svg"),
	"workshop": preload("res://assets/art/ink/workshop.svg"),
	"derrick": preload("res://assets/art/ink/derrick.svg"),
	"cart": preload("res://assets/art/ink/cart.svg"),
	"bell": preload("res://assets/art/ink/bell.svg"),
	"lantern": preload("res://assets/art/ink/lantern.svg"),
	"bones": preload("res://assets/art/ink/bones.svg"),
	"shrub": preload("res://assets/art/ink/shrub.svg"),
	"altar": preload("res://assets/art/ink/altar.svg"),
	"ore": preload("res://assets/art/ink/ore.svg"),
	"pipe": preload("res://assets/art/ink/pipe.svg"),
	"sprout": preload("res://assets/art/ink/sprout.svg"),
	"moth": preload("res://assets/art/ink/moth.svg"),
	"skeleton": preload("res://assets/art/ink/skeleton.svg"),
	"crab": preload("res://assets/art/ink/crab.svg"),
	"spitter": preload("res://assets/art/ink/spitter.svg"),
	"ram": preload("res://assets/art/ink/ram.svg"),
}

static func cutout(id: String) -> Texture2D:
	if FIGURES.has(id):
		return FIGURES[id]
	var texture := AtlasTexture.new()
	texture.atlas = PEOPLE
	texture.region = PORTRAITS[id]
	texture.filter_clip = true
	return texture

static func figure(parent: Node, key: String, height: float, at: Vector2 = Vector2.ZERO) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = cutout(key)
	sprite.position = at
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.scale = Vector2.ONE * height / sprite.texture.get_height()
	sprite.offset.y = -sprite.texture.get_height() * 0.5
	parent.add_child(sprite)
	return sprite

static func halo(parent: Node, at: Vector2, size: Vector2, color: Color) -> Sprite2D:
	var glow := Sprite2D.new()
	glow.texture = _light()
	glow.position = at
	glow.scale = size / glow.texture.get_size()
	glow.modulate = color
	parent.add_child(glow)
	return glow

static var _shared_light: Texture2D
static func _light() -> Texture2D:
	if not _shared_light:
		_shared_light = Art.radial_texture(96)
	return _shared_light

static func sparks(parent: Node, at: Vector2, color: Color, count := 14, power := 120.0) -> void:
	var dust := CPUParticles2D.new()
	dust.amount = count
	dust.position = at
	dust.one_shot = true
	dust.texture = _light()
	dust.color = color
	dust.lifetime = 0.52
	dust.explosiveness = 1
	dust.gravity = Vector2(0, 220)
	dust.direction = Vector2.UP
	dust.spread = 96
	dust.initial_velocity_min = power * 0.35
	dust.initial_velocity_max = power
	dust.scale_amount_min = 0.024
	dust.scale_amount_max = 0.088
	dust.z_index = 9
	dust.finished.connect(dust.queue_free)
	parent.add_child(dust)
	dust.emitting = true
