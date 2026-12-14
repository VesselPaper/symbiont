extends Node2D
## 孢子走抛物线，地震波沿地板向两侧扩散。每枚弹体只有一次伤害。
const Art = preload("res://scripts/expedition/illustrations.gd")
var wave := false
var velocity := Vector2.ZERO
var life := 2.6
var tint := Color("fac663")
var player
var history := PackedVector2Array()
var acceleration := 0.0
var age := 0.0

static func cast(room: Node, hero, origin: Vector2, target: Vector2) -> void:
	var item := new()
	item.position = origin
	item.player = hero
	var air_time := clampf(origin.distance_to(target) / 228, 0.57, 1.13)
	item.acceleration = 252
	item.velocity = (target - origin) / air_time - Vector2(0, item.acceleration * air_time * 0.5)
	room.add_child(item)

static func quake(room: Node, hero, origin: Vector2, direction: float, speed: float) -> void:
	var item := new()
	item.position = origin - Vector2(0, 9)
	item.player = hero
	item.wave = true
	item.velocity = Vector2(speed * direction, 0)
	item.life = 3.75
	item.tint = Color("ff8b4b")
	room.add_child(item)

func _ready() -> void:
	add_to_group("expedition_pulses")
	z_index = 4
	Art.halo(self, Vector2.ZERO, Vector2(54, 48), Color(tint, 0.55))

func _physics_process(delta: float) -> void:
	life -= delta
	age += delta
	if life <= 0.0 or not is_instance_valid(player) or player._is_dead:
		queue_free()
		return
	history.append(position)
	if history.size() > 9:
		history.remove_at(0)
	velocity.y += acceleration * delta
	var target := position + velocity * delta
	if not wave:
		var ray := PhysicsRayQueryParameters2D.create(position, target, 1)
		var wall := get_world_2d().direct_space_state.intersect_ray(ray)
		if not wall.is_empty() and not wall.collider.is_in_group("thin_floor"):
			_burst()
			return
	position = target
	var offset: Vector2 = (player.position - position).abs()
	if offset.x < (19 if wave else 12) and offset.y < (23 if wave else 18):
		player.take_damage(1, self)
		_burst()
	queue_redraw()

func _burst() -> void:
	Art.sparks(get_parent(), position, tint, 7, 69)
	queue_free()

func _draw() -> void:
	for i in range(history.size()):
		var fraction := (i + 1.0) / history.size()
		draw_circle(history[i] - position, 4.0 * fraction, Color(tint, fraction * 0.4))
	if wave:
		var dir := signf(velocity.x)
		for i in range(4):
			var origin := Vector2(-i * 5 * dir, 8)
			var tip := origin + Vector2(dir * 11, -18.0 + 4.0 * sin(age * 35 + i))
			draw_colored_polygon(PackedVector2Array([origin, tip, origin + Vector2(-dir * 8, 1)]), tint)
			draw_line(origin, tip, Color("ffedbb"), 1.6, true)
		draw_line(Vector2(-dir * 41, 8), Vector2(4 * dir, 8), tint, 2.1, true)
	else:
		draw_circle(Vector2.ZERO, 6, Color("762631"))
		draw_circle(Vector2.ZERO, 4.6, tint)
		draw_circle(Vector2(-1, -1), 2.1, Color("fff4c3"))
		draw_arc(Vector2.ZERO, 8.2, age * 3.7, age * 3.7 + PI * 1.5, 18, tint, 1.1, true)
