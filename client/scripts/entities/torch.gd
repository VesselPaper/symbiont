extends Area2D

@export var damage := 1
@export var damage_interval := 0.6

var _timers: Dictionary = {}
var _time := 0.0

@onready var _flame: Node2D = $Visual/Flame

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _process(delta: float) -> void:
	_time += delta
	if _flame != null:
		_flame.scale = Vector2(1.0 + sin(_time * 11.0) * 0.08, 1.0 + sin(_time * 8.0 + 0.6) * 0.12)
		_flame.modulate = Color(1, 1, 1, 0.85 + sin(_time * 13.0) * 0.15)

func _physics_process(delta: float) -> void:
	for id in _timers.keys():
		_timers[id] -= delta
		if _timers[id] > 0.0:
			continue
		var body := instance_from_id(id)
		if not (body is Node2D) or not is_instance_valid(body) or not _can_damage(body):
			_timers.erase(id)
			continue
		_damage(body)
		_timers[id] = damage_interval

func _on_body_entered(body: Node2D) -> void:
	if not _can_damage(body):
		return
	_damage(body)
	_timers[body.get_instance_id()] = damage_interval

func _on_body_exited(body: Node2D) -> void:
	_timers.erase(body.get_instance_id())

func _can_damage(body: Node) -> bool:
	return body.is_in_group("player") or body.is_in_group("enemy")

func _damage(body: Node) -> void:
	if body.has_method("take_damage"):
		body.call("take_damage", damage)
