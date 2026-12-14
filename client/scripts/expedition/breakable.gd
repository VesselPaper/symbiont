extends StaticBody2D
## 每根藤和矿石都有独立的持久标记。破碎时先关碰撞，等物理帧结束再移除。
const Art = preload("res://scripts/expedition/illustrations.gd")
signal broken(site: Dictionary)
var spec: Dictionary
var hit_material := "metal"
var knockback_weight := 1.6
var spent := false
var height := 0.0

func place(site: Dictionary) -> void:
	spec = site
	var vine: bool = site.kind == "vine"
	height = 103.0 if vine else 32.0
	hit_material = "wood" if vine else "metal"
	position = site.pos + Vector2(0, -height * 0.5 if site.kind != "spire" else height * 0.5)
	collision_mask = 0
	collision_layer = 5 if vine else 4
	add_to_group("damageable")
	var rect := RectangleShape2D.new()
	rect.size = Vector2(26 if vine else 24, height)
	var col := CollisionShape2D.new()
	col.shape = rect
	add_child(col)
	if site.kind == "ore":
		Art.halo(self, Vector2.ZERO, Vector2(65, 65), Color("80ffd34d"))
		Art.figure(self, "ore", height + 2, Vector2(0, height / 2 + 1))
	queue_redraw()

func take_damage(_amount: int) -> void:
	if spent:
		return
	spent = true
	set_deferred("collision_layer", 0)
	Art.sparks(get_parent(), position, Color("bbd583") if spec.kind == "vine" else Color("b3f3ff"))
	broken.emit(spec)
	queue_free()

func _draw() -> void:
	if spec.is_empty():
		return
	if spec.kind == "vine":
		for n in range(5):
			var path := PackedVector2Array()
			for i in range(32):
				var y := i * 3.4 - height * 0.5
				var x := sin(y * 0.1 + n * 2.1) * (9.0 + n) + sin(y * 0.06)
				path.append(Vector2(x, y))
			draw_polyline(path, Color("272920"), 6.6, true)
			draw_polyline(path, Color("62813b") if n % 2 == 0 else Color("444932"), 3.8, true)
			draw_polyline(path, Color("96ad5b"), 0.8, true)
			for i in range(3, 30, 6):
				var p := path[i]
				var axis := Vector2(9 if n % 2 == 1 else -8, 4)
				draw_colored_polygon(PackedVector2Array([p, p + axis, p + axis * 0.65 + Vector2(0, 4)]), Color("839c45"))
	elif spec.kind == "spire":
		for i in range(3):
			var x := -12.0 + i * 9
			var p := Vector2(x, -height / 2)
			var tip := p + Vector2(3, 32 if i == 1 else 21)
			draw_colored_polygon(PackedVector2Array([p, p + Vector2(10, 0), tip]), Color("acb6ba"))
			draw_colored_polygon(PackedVector2Array([p, p + Vector2(5, 0), tip]), Color("616077"))
			draw_line(tip, p + Vector2(10, 0), Color("f2e4cd"), 1.2, true)
