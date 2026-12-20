extends RefCounted
## 冲刺冻结竖直速度，一次离地只能用一次。跃足只能从地面或刚离台时发动。
const Journal = preload("res://scripts/expedition/journal.gd")
const Art = preload("res://scripts/expedition/illustrations.gd")
const DASH_SPEED := 810.0
const DURATION := 0.23
const RECOVERY := 0.52
const LEAP_SPEED := -872.0
var book: Journal
var left := 0.0
var cooldown := 0.0
var aerial := false
var axis := 1.0
var ignored: StaticBody2D
var ignore_time := 0.0
var trail_time := 0.0

func _init(journal: Journal) -> void:
	book = journal

func reset(hero: CharacterBody2D) -> void:
	if is_instance_valid(ignored):
		hero.remove_collision_exception_with(ignored)
	ignored = null
	left = 0
	aerial = false
	cooldown = 0.0
	ignore_time = 0.0

func bonus_damage(step_index: int, bounce: bool) -> int:
	var power := clampi(book.weapon_level, 0, Journal.MAX_WEAPON_LEVEL) * 3
	if book.has("covenant") and (step_index == 2 or bounce):
		power += 3
	return power

func step(hero, delta: float) -> bool:
	cooldown = maxf(0, cooldown - delta)
	if is_instance_valid(ignored):
		ignore_time -= delta
		if ignore_time <= 0:
			hero.remove_collision_exception_with(ignored)
			ignored = null
	if left <= 0 and hero.is_on_floor():
		aerial = false
		if Input.is_action_pressed("move_down") and Input.is_action_just_pressed("jump") and _drop(hero):
			return true
	if left > 0:
		_dash(hero, delta)
		return true
	if not Input.is_action_just_pressed("traverse") or cooldown > 0 or hero._pogo_active:
		return false
	if not book.has("regulator") and not book.has("graft"):
		return false
	if hero._hurt_timer > 0 or hero._attack_active_timer > 0:
		return false
	if book.has("graft"):
		if hero._coyote_timer <= 0 or aerial:
			return false
		hero.velocity.y = LEAP_SPEED
		hero._coyote_timer = 0.0
		hero.controls.jump = 0.0
		hero._spawn_air_jump_fx()
		Art.sparks(hero.get_parent(), hero.position + Vector2.DOWN * 12, Color("cd93de"), 12, 96)
		hero.move_and_slide()
		GameManager.play_sfx("double_jump", -2.0, 0.81)
	else:
		if aerial or not hero.has_steam_boots:
			return false
		axis = Input.get_axis("move_left", "move_right")
		if axis == 0:
			axis = float(hero._facing)
		hero._facing = int(signf(axis))
		hero._attack_root_timer = 0.0
		hero._coyote_timer = 0.0
		hero.safety_timer = maxf(hero.safety_timer, DURATION)
		left = DURATION
		trail_time = 0
		GameManager.play_sfx("double_jump", -2.0, 1.19)
		_dash(hero, delta)
	cooldown = RECOVERY
	aerial = true
	return true

func _drop(hero) -> bool:
	for i in range(hero.get_slide_collision_count()):
		var hit: KinematicCollision2D = hero.get_slide_collision(i)
		var floor_body := hit.get_collider() as StaticBody2D
		if floor_body == null or not floor_body.is_in_group("thin_floor") or hit.get_normal().y > -0.9:
			continue
		ignored = floor_body
		ignore_time = 0.22
		hero.add_collision_exception_with(ignored)
		hero.controls.jump = 0.0
		hero._coyote_timer = 0.0
		hero.velocity.y = 112.0
		hero.move_and_slide()
		return true
	return false

func _dash(hero, delta: float) -> void:
	trail_time -= delta
	if trail_time <= 0:
		trail_time += 0.036
		Art.sparks(hero.get_parent(), hero.position + Vector2(0, 7), Color("b6e5efb7"), 4, 56)
		var trail := Line2D.new()
		trail.default_color = Color("bce2f7a7")
		trail.width = 2.4
		var start: Vector2 = hero.position + Vector2(0, randf_range(-6.0, 6.0))
		trail.points = PackedVector2Array([start - Vector2(axis * 19, 0), start + Vector2(axis * 13, 0)])
		hero.get_parent().add_child(trail)
		var fade := trail.create_tween()
		fade.tween_property(trail, "modulate:a", 0.0, 0.19)
		fade.tween_callback(trail.queue_free)
	hero.velocity = Vector2(axis * DASH_SPEED * minf(1, left / delta), 0)
	hero.move_and_slide()
	left = 0.0 if hero.is_on_wall() else maxf(0.0, left - delta)
	if left <= 0:
		hero.velocity.x = axis * hero.RUN_SPEED
