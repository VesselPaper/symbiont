extends "res://components/enemy_base.gd"
## 敌人共用血量、受击、巡逻边界和预警。每种攻击只在对应的主动阶段生效。
const Art = preload("res://scripts/expedition/illustrations.gd")
const Pulse = preload("res://scripts/expedition/pulse.gd")
const SHAPES := {
	"sprout": Vector2(21, 16), "skeleton": Vector2(21, 34), "moth": Vector2(21, 15),
	"crab": Vector2(31, 24), "spitter": Vector2(29, 31),
	"ram": Vector2(66, 47), "warden": Vector2(70, 81),
}
const HEIGHTS := {"sprout": 26, "skeleton": 44, "moth": 34, "crab": 37, "spitter": 40, "ram": 73, "warden": 112}
const WEIGHT := {"sprout": 0.9, "skeleton": 1.4, "moth": 0.9, "crab": 2.1, "spitter": 2.1, "ram": 2.6, "warden": 3.1}
const AMBER := Color("ffbd6e")
const SIGNAL := Color("ff7555")
const TD := Color("b4f5f4")
signal slain(foe)
var hero
var id: String
var kind: String
var title: String
var behavior: String
var speed: float
var damage: int
var drops: Dictionary
var size: Vector2
var home: Vector2
var west: float
var east: float
var direction := -1.0
var knockback_weight := 1.0
var hit_material := "flesh"
var boss := false
var awake := true
var warning := ""
var state := "patrol"
var timer := 0.0
var duration := 0.0
var time := 0.0
var cooldown := 0.0
var stagger := 0.0
var exposed := 0.0
var flash := 0.0
var target: Vector2
var sprite: Sprite2D
var shadow: Sprite2D
var signal_light: Sprite2D
var trail: Array[Vector2] = []
var guards := false

func configure(spec: Dictionary, player) -> void:
	hero = player
	id = spec.id
	kind = spec.kind
	name = id.get_file()
	var row := DataDB.get_enemy("hollow_" + kind)
	title = row.name
	hp = int(row.hp)
	max_hp = hp
	drops = row.drops
	behavior = row.behavior
	boss = behavior == "boss"
	if boss:
		add_to_group("boss")
	awake = not boss
	damage = int(row.attack_damage)
	speed = float(row.speed)
	size = SHAPES[kind]
	knockback_weight = WEIGHT[kind]
	west = spec.left
	east = spec.right
	if kind in ["crab", "skeleton", "warden", "ram"]:
		hit_material = "metal"
	home = spec.pos - Vector2(0, size.y * 0.5)
	position = home
	collision_layer = 4
	collision_mask = 0 if kind == "moth" else 1
	z_index = 2
	var collision := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	collision.shape = rect
	add_child(collision)
	add_to_group("enemy")
	add_to_group("damageable")
	if kind != "moth":
		shadow = Art.halo(self, Vector2(0, size.y * 0.5), Vector2(size.x * 1.65, 9), Color("050511c0"))
	sprite = Art.figure(self, kind, HEIGHTS[kind], Vector2(0, size.y * 0.5 + 1))
	signal_light = Art.halo(self, Vector2.ZERO, size * 1.67, Color(AMBER, 0))
	cooldown = 0.4
	EventBus.enemy_spawned.emit(self)

func _physics_process(delta: float) -> void:
	if is_dying or not is_instance_valid(hero) or hero._is_dead:
		return
	if not awake and hero.position.x > west + 35:
		wake()
	if not awake:
		return
	time += delta
	timer = maxf(0, timer - delta)
	cooldown = maxf(0, cooldown - delta)
	exposed = maxf(0, exposed - delta)
	stagger = maxf(0, stagger - delta)
	flash = maxf(0, flash - delta)
	var gap: Vector2 = hero.position - position
	if not boss and gap.length_squared() > 580.0 * 580.0 and state == "patrol":
		return
	if stagger > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, 1050 * delta)
	else:
		_decide(delta, gap)
	if behavior != "dive":
		_apply_gravity(delta)
	move_and_slide()
	_limit_wander()
	_contact()
	_animate()
	queue_redraw()

func wake() -> void:
	awake = true

func _limit_wander() -> void:
	if state in ["dive", "return"]:
		return
	if position.x <= west or position.x >= east:
		direction = 1 if position.x <= west else -1
		position.x = clampf(position.x, west + 0.1, east - 0.1)
		if state in ["rush", "strike"]:
			_phase("recover", 0.74)
	if position.y > home.y + 180:
		position = home
		velocity = Vector2.ZERO

func _decide(delta: float, gap: Vector2) -> void:
	match behavior:
		"hop": _hop(gap)
		"dive": _wing(delta, gap)
		"ranged": _spores(gap)
		"lunge", "brace": _patrol(gap)

func _hop(gap: Vector2) -> void:
	if is_on_floor():
		if absf(gap.x) < 97.0 and absf(gap.y) < 45 and cooldown <= 0:
			_face(gap.x)
			velocity = Vector2(direction * 78, -160)
			cooldown = 1.5
			GameManager.play_sfx("slime_voice", -11.0)
		else:
			velocity.x = direction * speed

func _wing(delta: float, gap: Vector2) -> void:
	match state:
		"patrol":
			velocity = Vector2(direction * speed, (home.y + sin(time * 2.8) * 10 - position.y) * 4)
			if cooldown <= 0 and gap.length() < 187 and gap.y > -44:
				_face(gap.x)
				target = hero.position
				_phase("aim", 0.61)
		"aim":
			velocity = Vector2(0, -20)
			if timer <= 0:
				velocity = (target - position).normalized() * 298
				_phase("dive", clampf(position.distance_to(target) / 298 + 0.04, 0.14, 0.8))
		"dive":
			if timer <= 0:
				_phase("return", 1.4)
				velocity *= 0.08
		"return":
			var above := Vector2(clampf(position.x, west, east), home.y)
			var toward := above - position
			velocity = velocity.move_toward(toward.limit_length(64.0) * 2.3, delta * 744)
			if toward.length() < 9 or timer <= 0:
				cooldown = 1.25
				_phase("patrol", 0)

func _spores(gap: Vector2) -> void:
	velocity.x = 0
	if state == "aim":
		if timer <= 0:
			Pulse.cast(get_parent(), hero, position + Vector2(9 * direction, -6), target)
			GameManager.play_sfx("spore_fire", -5)
			cooldown = 1.75
			_phase("patrol", 0)
	elif gap.length() < 260 and cooldown <= 0:
		_face(gap.x)
		target = hero.position
		_phase("aim", 0.62)
		GameManager.play_sfx("spore_charge", -7)

func _patrol(gap: Vector2) -> void:
	var crab := behavior == "brace"
	match state:
		"patrol":
			if absf(gap.x) < (175 if crab else 127) and absf(gap.y) < 48 and cooldown <= 0:
				_face(gap.x)
				velocity.x = 0
				guards = crab
				_phase("aim", 0.79 if crab else 0.47)
			else:
				velocity.x = direction * speed
		"aim":
			if timer <= 0:
				_phase("rush" if crab else "strike", 0.47 if crab else 0.28)
		"rush", "strike":
			velocity.x = direction * (329 if crab else 274)
			if timer <= 0:
				_phase("recover", 1.18 if crab else 0.79)
		"recover":
			guards = false
			velocity.x = 0
			if timer <= 0:
				cooldown = 0.25
				_phase("patrol", 0)

func _contact() -> void:
	if not awake or state in ["recover", "return", "stun", "wake", "lift", "roar"]:
		return
	var gap: Vector2 = hero.position - position
	var radius := size * 0.5 + Vector2(5, 11)
	if absf(gap.x) < radius.x and absf(gap.y) < radius.y:
		hero.take_damage(damage, self)
	elif state == "strike" and absf(gap.y) < radius.y and gap.x * direction > 0 and gap.x * direction < radius.x + 21:
		hero.take_damage(damage, self)

func _phase(phase: String, seconds: float, line := "") -> void:
	state = phase
	duration = seconds
	timer = seconds
	warning = line
	if phase in ["recover", "stun"]:
		guards = false
		velocity.x = 0

func _face(dx: float) -> void:
	if absf(dx) > 1:
		direction = signf(dx)

func _animate() -> void:
	sprite.flip_h = direction > 0
	var bob := 0.0
	if state in ["patrol", "track"] and absf(velocity.x) > 3 and kind != "moth":
		bob = -absf(sin(time * (5.5 if boss else 9.6))) * (2.5 if boss else 1.4)
	sprite.position = Vector2(0, size.y * 0.5 + 1 + bob)
	if shadow:
		shadow.visible = is_on_floor()
	var pitch := 0.0
	if state in ["aim", "lift"]:
		pitch = -0.13 * direction
	elif state in ["dive", "strike", "rush", "slam"]:
		pitch = 0.12 * direction
	elif state in ["recover", "stun"]:
		pitch = 0.085 * direction
	if kind == "moth":
		pitch += sin(time * 24) * 0.09
	sprite.rotation = pitch
	var primed := state in ["aim", "lift", "roar"]
	var tint := TD if guards else SIGNAL
	signal_light.modulate = Color(tint, (0.32 + sin(time * 19) * 0.13) if primed else 0.0)
	sprite.modulate = Color(2.8, 2.3, 2.15) if flash > 0 else Color.WHITE
	if state in ["rush", "dive"]:
		trail.append(position)
		if trail.size() > 6:
			trail.pop_front()
	else:
		trail.clear()

func _draw() -> void:
	if is_dying or not awake:
		return
	var y := -float(HEIGHTS[kind]) + size.y * 0.5 - 8
	if exposed > 0 and not boss and hp < max_hp:
		draw_rect(Rect2(-15, y, 30, 3.7), Color("1f1625"))
		draw_rect(Rect2(-14, y + 0.6, 28.0 * hp / max_hp, 2.2), Color("f9a271"))
	if state == "aim":
		var tip := Vector2(0, y - 4)
		var f := 1 - timer / duration
		var tint := TD if guards else SIGNAL
		draw_circle(tip - Vector2(0, 5), 6, Color("180e1cb9"))
		draw_line(tip - Vector2(0, 8), tip - Vector2(0, 4), AMBER, 1.5)
		draw_circle(tip - Vector2(0, 2), 0.9, AMBER)
		draw_arc(tip - Vector2(0, 5), 6.1, -PI / 2, f * TAU - PI / 2, 22, tint, 1.2, true)
		if behavior in ["dive", "ranged"]:
			draw_dashed_line(Vector2.ZERO, target - position, Color(tint, 0.61), 1.2, 5.5)
			draw_arc(target - position, 9, 0, TAU, 22, Color(tint, 0.7), 0.9, true)
		elif not boss:
			var cap := clampf(position.x + direction * (144 if guards else 95), west, east)
			draw_line(Vector2(0, size.y * 0.5), Vector2(cap - position.x, size.y * 0.5), Color(tint, 0.68), 2)
	if guards:
		var angle := 0.0 if direction > 0 else PI
		draw_arc(Vector2.ZERO, size.x * 0.62, angle - 0.97, angle + 0.97, 16, TD, 1.9, true)
	if state == "strike":
		var angle := 0.0 if direction > 0 else PI
		draw_arc(Vector2.ZERO, 33, angle - 0.77, angle + 0.77, 18, Color("fff2c1"), 2.2, true)
	for i in range(trail.size()):
		var start := trail[i] - position
		draw_line(start, start + Vector2(14 * direction, 0), Color(AMBER, i * 0.08), 1.7, true)

func take_damage(amount: int) -> void:
	if not awake:
		wake()
	if guards and (hero.position.x - position.x) * direction >= 0 and hero.position.y > position.y - size.y / 2:
		Art.sparks(get_parent(), position, TD, 6, 75)
		GameManager.play_sfx("hit_metal", -7.0)
		return
	super.take_damage(amount)

func apply_knockback(source: Vector2, force: float) -> void:
	if boss or is_dying or kind == "spitter" or guards or state == "dive":
		return
	stagger = 0.15
	velocity.x = signf(position.x - source.x) * minf(185, force)
	if is_on_floor():
		velocity.y = -86

func _flash_hit() -> void:
	exposed = 2.2
	flash = 0.11

func _play_hit_sfx() -> void:
	GameManager.play_sfx("boss_hit" if boss else "enemy_hit", -2.0)

func _die() -> void:
	is_dying = true
	set_deferred("collision_layer", 0)
	queue_redraw()
	Art.sparks(get_parent(), position, AMBER if boss else Color("c6eff4"), 40 if boss else 14, 185 if boss else 121)
	EventBus.enemy_killed.emit(self, position)
	if boss:
		EventBus.boss_defeated.emit(kind)
	slain.emit(self)
	var fade := create_tween().set_parallel()
	fade.tween_property(self, "modulate:a", 0.0, 0.74 if boss else 0.26)
	fade.tween_property(sprite, "position:y", sprite.position.y + 8, 0.26)
	fade.chain().tween_callback(queue_free)
