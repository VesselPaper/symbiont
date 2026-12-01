extends AnimatableBody2D

enum Axis { HORIZONTAL, VERTICAL }

@export var axis: Axis = Axis.VERTICAL
@export var move_distance := 80.0
@export var move_speed := 1.0
@export var direction := 1
@export var start_phase := 0.0

var _t := 0.0
var _base_position := Vector2.ZERO

func _ready() -> void:
	sync_to_physics = true
	_base_position = position

func _physics_process(delta: float) -> void:
	_t += delta * move_speed * float(direction)
	var offset := sin(_t + start_phase) * move_distance * 0.5
	if axis == Axis.HORIZONTAL:
		position = _base_position + Vector2(offset, 0.0)
	else:
		position = _base_position + Vector2(0.0, offset)
