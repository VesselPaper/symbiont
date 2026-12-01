extends Area2D

@export var ladder_height := 160.0
@export var ladder_width := 28.0
@export var climb_speed := 130.0

@onready var _shape: CollisionShape2D = $CollisionShape2D

func _ready() -> void:
	var rect := RectangleShape2D.new()
	rect.size = Vector2(ladder_width, ladder_height)
	_shape.shape = rect
	_shape.position = Vector2(0, -ladder_height * 0.5)
	_build_visual()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func get_exit_position() -> Vector2:
	return global_position + Vector2(0, -ladder_height - 14.0)

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	if body.has_method("enter_ladder"):
		body.call("enter_ladder", self)

func _on_body_exited(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	if body.has_method("exit_ladder"):
		body.call("exit_ladder", true)

func _build_visual() -> void:
	var visual := Node2D.new()
	visual.name = "Visual"
	add_child(visual)
	var half := ladder_width * 0.5
	for x in [-half, half]:
		var rail := Polygon2D.new()
		rail.color = Color(0.42, 0.30, 0.20, 1.0)
		rail.polygon = PackedVector2Array([
			Vector2(x - 3, 0), Vector2(x + 3, 0),
			Vector2(x + 3, -ladder_height), Vector2(x - 3, -ladder_height),
		])
		visual.add_child(rail)
	var rung_color := Color(0.55, 0.40, 0.26, 1.0)
	var y := -20.0
	while y > -ladder_height:
		var rung := Polygon2D.new()
		rung.color = rung_color
		rung.polygon = PackedVector2Array([
			Vector2(-half, y - 2), Vector2(half, y - 2),
			Vector2(half, y + 2), Vector2(-half, y + 2),
		])
		visual.add_child(rung)
		y -= 20.0
