extends RefCounted
## 场景、对话和图鉴共用裁切框。每幅画以底部中央为落点。
const Art = preload("res://components/art_util.gd")
const BUILDINGS = preload("res://assets/art/hollows/buildings.png")
const PROPS = preload("res://assets/art/hollows/relics.png")
const PEOPLE = preload("res://assets/art/hollows/people.png")
const FOES = preload("res://assets/art/hollows/denizens.png")
const WARDEN = preload("res://assets/art/hollows/warden.png")
const LOOT = preload("res://assets/art/hollows/loot.png")
const TIMBERS = preload("res://assets/art/hollows/timbers.png")
const WITNESS = preload("res://assets/art/hollows/witness.png")
const FRAMES := {
	"root": [WITNESS, Rect2(12, 34, 364, 286)],
	"spire_bg": [WITNESS, Rect2(413, 9, 326, 300)],
	"ribs": [WITNESS, Rect2(774, 39, 371, 265)],
	"skull": [WITNESS, Rect2(1166, 22, 356, 286)],
	"saint": [WITNESS, Rect2(60, 338, 278, 319)],
	"banner": [WITNESS, Rect2(462, 346, 230, 318)],
	"glass": [WITNESS, Rect2(800, 343, 322, 314)],
	"bell_bg": [WITNESS, Rect2(1165, 355, 355, 296)],
	"gantry": [WITNESS, Rect2(12, 701, 361, 292)],
	"pump": [WITNESS, Rect2(429, 680, 281, 318)],
	"mouth": [WITNESS, Rect2(754, 693, 396, 303)],
	"crates": [WITNESS, Rect2(1170, 755, 358, 238)],
	"wheel": [TIMBERS, Rect2(3, 613, 482, 491)],
	"arrows": [TIMBERS, Rect2(486, 614, 318, 479)],
	"coals": [TIMBERS, Rect2(759, 787, 491, 319)],
	"sword": [LOOT, Rect2(58, 14, 391, 469)],
	"coins": [LOOT, Rect2(530, 33, 461, 438)],
	"tonic": [LOOT, Rect2(1104, 20, 348, 463)],
	"tag": [LOOT, Rect2(37, 519, 427, 461)],
	"fuse": [LOOT, Rect2(538, 519, 460, 462)],
	"part": [LOOT, Rect2(1054, 524, 444, 447)],
	"warden": [WARDEN, Rect2(0, 62, 653, 643)],
	"windup": [WARDEN, Rect2(706, 0, 684, 705)],
	"smash": [WARDEN, Rect2(1448, 88, 724, 617)],
	"arch": [BUILDINGS, Rect2(48, 6, 444, 486)],
	"house": [BUILDINGS, Rect2(621, 7, 295, 487)],
	"workshop": [BUILDINGS, Rect2(1085, 4, 397, 489)],
	"derrick": [BUILDINGS, Rect2(79, 512, 373, 495)],
	"cart": [BUILDINGS, Rect2(570, 605, 395, 376)],
	"bell": [BUILDINGS, Rect2(1114, 515, 343, 495)],
	"lantern": [PROPS, Rect2(37, 5, 411, 471)],
	"bones": [PROPS, Rect2(479, 185, 525, 253)],
	"shrub": [PROPS, Rect2(1030, 88, 490, 360)],
	"altar": [PROPS, Rect2(6, 523, 538, 448)],
	"ore": [PROPS, Rect2(551, 496, 443, 460)],
	"pipe": [PROPS, Rect2(999, 452, 532, 517)],
	"keeper": [PEOPLE, Rect2(6, 36, 572, 851)],
	"engineer": [PEOPLE, Rect2(647, 91, 557, 796)],
	"priest": [PEOPLE, Rect2(1204, 0, 515, 887)],
	"sprout": [FOES, Rect2(78, 137, 357, 330)],
	"moth": [FOES, Rect2(523, 38, 494, 439)],
	"skeleton": [FOES, Rect2(1048, 60, 441, 410)],
	"crab": [FOES, Rect2(21, 556, 456, 405)],
	"spitter": [FOES, Rect2(507, 550, 444, 417)],
	"ram": [FOES, Rect2(990, 547, 537, 412)],
}

## 裁片底部的透明像素（原图像素）；只对明确贴地的道具和建筑补偿。
const FOOT_INSET := {
	"arch": 1, "arrows": 8, "coals": 13, "sword": 6, "coins": 14, "tonic": 15,
	"tag": 10, "fuse": 12, "part": 16, "derrick": 1, "cart": 2,
	"bell": 5, "lantern": 5, "bones": 21, "shrub": 2, "altar": 14,
	"ore": 13, "pipe": 22, "keeper": 12, "engineer": 7, "priest": 7
}

static func cutout(id: String) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = FRAMES[id][0]
	texture.region = FRAMES[id][1]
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

## 让真正可见的底部略压进地表，不让透明底边把物体抬离地面。
static func grounded_figure(parent: Node, key: String, height: float, at := Vector2.ZERO) -> Sprite2D:
	var sprite := figure(parent, key, height, at)
	sprite.offset.y += float(FOOT_INSET.get(key, 0)) + 1.25 / sprite.scale.y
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
