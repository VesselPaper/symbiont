extends SceneTree
## 第一幕全部房间的建筑基脚、拾取物/尖岩与吊台挂点回归。
const Atlas = preload("res://scripts/expedition/atlas.gd")
const Art = preload("res://scripts/expedition/illustrations.gd")
const Journal = preload("res://scripts/expedition/journal.gd")
const STRUCTURE_FEET := {
	"arch": Vector3(104, -0.44, 0.45),
	"house": Vector3(151, -0.26, 0.24),
	"workshop": Vector3(158, -0.36, 0.31),
	"derrick": Vector3(161, -0.37, 0.36)
}
var failures := 0
var room_count := 0
var anchors := 0
var ropes := 0
var spires := 0

func _initialize() -> void:
	OS.set_environment("SYMBIONT_NETWORK_OFF", "1")
	OS.set_environment("SYMBIONT_NO_AUTOSAVE", "1")
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("[props] " + label)

func _supported(plan, at: Vector2, slop := 0.2) -> bool:
	for surface in plan.surfaces:
		var box: Rect2 = surface.box
		if absf(box.position.y - at.y) <= slop and at.x >= box.position.x and at.x <= box.end.x:
			return true
	return false

func _ground_art(sprite: Sprite2D, key: String, site_id: String) -> void:
	var inset := float(Art.FOOT_INSET.get(key, 0))
	var painted_base := sprite.position.y + (sprite.offset.y + sprite.texture.get_height() / 2.0 - inset) * sprite.scale.y
	_check(painted_base >= 0 and painted_base <= 2, site_id + " 可见底边没有贴地")

func _run() -> void:
	var Stage = load("res://scripts/expedition/stage.gd")
	var images := {}
	for key in Art.FOOT_INSET:
		var entry: Array = Art.FRAMES[key]
		var source: Texture2D = entry[0]
		var source_path := source.resource_path
		if not images.has(source_path):
			images[source_path] = Image.load_from_file(ProjectSettings.globalize_path(source_path))
		var image: Image = images[source_path]
		_check(image != null and not image.is_empty(), key+" 原始图册不可读")
		if image == null or image.is_empty():
			continue
		var pixels := image.get_region(Rect2i(entry[1]))
		var last := -1
		for y in range(pixels.get_height() - 1, -1, -1):
			for x in pixels.get_width():
				if pixels.get_pixel(x, y).a >= 0.5:
					last = y
					break
			if last >= 0:
				break
		_check(pixels.get_height() - last - 1 == Art.FOOT_INSET[key], key+" 透明底边变化")
	for room_id in Atlas.ROOMS:
		var plan = Atlas.make(room_id)
		var stage = Stage.new()
		root.add_child(stage)
		stage.build(plan, Journal.new())
		room_count += 1
		for prop in plan.decor:
			if prop.kind in ["cascade","wires","wheel"]:
				continue # 水柱、线路和旋转部件不定义地面落点。
			_check(_supported(plan, prop.pos), room_id+"/"+prop.kind+" 地面缺失")
			if STRUCTURE_FEET.has(prop.kind):
				var feet: Vector3 = STRUCTURE_FEET[prop.kind]
				for side in [feet.y, feet.z]:
					var base: Vector2 = prop.pos + Vector2(feet.x * side * float(prop.scale), 0)
					_check(_supported(plan, base), room_id+"/"+prop.kind+" 基脚跨出地面")
			anchors += 1
		for site in plan.sites:
			_check(_supported(plan, site.pos), room_id+"/"+site.id+" 交互落点缺失")
			if site.kind == "spire":
				for dx in [-12.0,16.0]:
					_check(_supported(plan, site.pos + Vector2(dx,0)), room_id+"/"+site.id+" 尖岩底部悬空")
				spires += 1
			anchors += 1
		for fixture in stage.fixtures:
			var kind: String = fixture.site.kind
			if kind not in ["sword","coins","tonic","tag","part","fuse","memory","relic"]:
				continue
			var id: String = room_id + "/" + fixture.site.id
			var key := "tag" if kind in ["memory","relic"] else kind
			_ground_art(fixture.actor, key, id)
			fixture._process(0.55)
			_ground_art(fixture.actor, key, id)
		var stone: Node2D = stage.get_node("Surfaces")
		for surf in plan.surfaces:
			if surf.type != "plank":
				continue
			var box: Rect2 = surf.box
			for ratio in [0.1,0.9]:
				var foot := box.position + Vector2(box.size.x * ratio, 0.0)
				var ceiling: float = stone._hanger_y(foot)
				var expected := 0.0
				for other in plan.surfaces:
					var bound: Rect2 = other.box
					if bound.position.x < foot.x and foot.x < bound.end.x and bound.end.y < foot.y - 1.0:
						expected = maxf(expected, bound.end.y)
				_check(is_equal_approx(ceiling, expected) and ceiling < foot.y, room_id+" 吊索未接上方结构")
				ropes += 1
		root.remove_child(stage)
		stage.queue_free()
	print("[props] rooms=%d anchors=%d rooted_spires=%d hangers=%d %s" % [
		room_count, anchors, spires, ropes, "PASS" if failures == 0 else "FAIL"])
	quit(0 if failures == 0 else 1)

