extends StaticBody2D

@export var height_multiplier := 2.0

@onready var _sensor: Area2D = $Sensor

func _ready() -> void:
	_sensor.body_entered.connect(_on_body_entered)
	_sensor.body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	if body.has_method("set_jump_boost"):
		body.call("set_jump_boost", sqrt(maxf(height_multiplier, 1.0)))

func _on_body_exited(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	if body.has_method("clear_jump_boost"):
		body.call("clear_jump_boost")
