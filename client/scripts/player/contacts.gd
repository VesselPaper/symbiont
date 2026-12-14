extends RefCounted
## 在角色完成本步位移后检测一次。空中下劈只扫过脚下本步实际经过的距离。
var query := PhysicsShapeQueryParameters2D.new()
var shape := RectangleShape2D.new()

func _init() -> void:
	query.shape = shape

func targets(hero: CharacterBody2D, area: Area2D, drop: float, plunge: bool) -> Array[Node2D]:
	var base := area.get_node("CollisionShape2D") as CollisionShape2D
	var size := (base.shape as RectangleShape2D).size
	var center := area.global_position
	if plunge:
		size = Vector2(38,32+drop)
		center = hero.global_position + Vector2(signf(area.position.x)*6.0,17-drop*0.5)
	shape.size = size
	query.transform = Transform2D(0,center)
	query.collision_mask = area.collision_mask
	query.exclude = [hero.get_rid()]
	var found: Array[Node2D] = []
	for hit in hero.get_world_2d().direct_space_state.intersect_shape(query,24):
		var target := hit.collider as Node2D
		if target == null or not target.is_in_group("damageable") or not target.has_method("take_damage"):
			continue
		if not target in found:
			found.append(target)
	if plunge and found.size() > 1:
		var origin := hero.global_position + Vector2.UP*drop
		found.sort_custom(func(a: Node2D,b: Node2D): return a.global_position.distance_squared_to(origin)<b.global_position.distance_squared_to(origin))
	return found
