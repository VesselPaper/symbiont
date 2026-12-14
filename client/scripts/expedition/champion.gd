extends "res://scripts/expedition/foe.gd"
## 两座巢穴沿用普通怪的命中机制。撞角撞墙后长时间失衡，守卫按钟声锁定落点。
var enraged := false
var pattern := 0
var last_ring := 0
var second_wave := false
var fixed_x := 0.0
var pose := ""
var camera

func wake() -> void:
	if awake:
		return
	awake = true
	camera = get_viewport().get_camera_2d()
	_phase("wake", 1.13, "它看见你了" if kind == "ram" else "第一道钟声从炉膛里传来")
	EventBus.boss_encounter_started.emit(kind)
	GameManager.play_sfx("boss_roar", -2.0, 1.07 if kind == "ram" else 0.77)

func _decide(delta: float, gap: Vector2) -> void:
	if state == "wake" or state == "roar":
		velocity.x = 0
		if timer <= 0:
			_phase("track", 0.65)
		return
	if not enraged and hp * 2 <= max_hp and state in ["track", "recover"] and timer < 0.22:
		enraged = true
		guards = false
		_phase("roar", 1.12, "白壳开裂，冲撞加快" if kind == "ram" else "炉火过载，小心第二波")
		camera.shake(4, 0.31)
		GameManager.play_sfx("boss_roar", -1.0, 0.78)
		Art.sparks(get_parent(), position, AMBER, 23, 179)
		return
	if kind == "ram":
		_ram(gap)
	else:
		_warden(delta, gap)

func _ram(gap: Vector2) -> void:
	match state:
		"track":
			_face(gap.x)
			velocity.x = direction * speed if absf(gap.x) > 130 else 0.0
			if timer <= 0:
				velocity.x = 0
				_phase("aim", 0.73 if enraged else 1.02, "弯角压低  ·  跃过它，或借石台躲避")
				GameManager.play_sfx("boss_charge", -5.0, 0.8)
		"aim":
			if timer <= 0:
				_phase("rush", 2.6, "冲撞")
		"rush":
			velocity.x = direction * (562 if enraged else 443)
		"stun":
			if timer <= 0:
				_phase("track", 0.51 if enraged else 0.77)
		_:
			_phase("track", 0.55)

func _warden(delta: float, gap: Vector2) -> void:
	match state:
		"track":
			_face(gap.x)
			velocity.x = direction * (speed + 18 if enraged else speed) if absf(gap.x) > 99 else 0.0
			if timer <= 0.0:
				velocity.x = 0
				pattern += 1
				if pattern % 3 == 2 and absf(gap.x) > 115:
					_phase("aim", 0.77, "炉门喷汽  ·  从高处越过")
					GameManager.play_sfx("steam", -2.0)
				elif pattern % 3 == 0:
					target = hero.position
					_phase("lift", 0.97, "吊索收紧  ·  离开落点")
					GameManager.play_sfx("chain", -3)
				else:
					_prepare_strike()
		"aim":
			if timer <= 0:
				_phase("rush", minf(0.94, (absf(gap.x) + 64.0) / 404.0), "横冲")
				GameManager.play_sfx("boss_charge")
		"rush":
			velocity.x = direction * (488 if enraged else 402)
			if timer <= 0:
				_phase("recover", 1.04, "炉心外露")
		"lift":
			if timer <= 0:
				fixed_x = clampf(target.x, west, east)
				velocity = Vector2((fixed_x - position.x) / 0.77, -608)
				_phase("drop", 0.77, "落锤")
		"drop":
			# 预告点固定，下落时玩家可从身侧穿过。无视单向木台。
			if timer <= 0.01 or (is_on_floor() and timer < 0.35):
				position = Vector2(fixed_x, home.y)
				velocity = Vector2.ZERO
				_smash()
		"wind":
			var ring := mini(2, floori((1.0 - timer / duration) * 2.0) + 1)
			if ring != last_ring:
				last_ring = ring
				GameManager.play_sfx("bell", -6, 0.86 + last_ring * 0.07)
				warning = "一  ·  听钟" if ring == 1 else "二  ·  准备起跳"
			if timer <= 0:
				GameManager.play_sfx("bell", -5.0, 1.16)
				_smash()
		"slam":
			if second_wave and timer < 0.25:
				second_wave = false
				_quake(312)
				warning = "余震"
			if timer <= 0:
				_phase("recover", 1.53 if enraged else 1.87, "炉心外露  ·  现在反击")
		"recover":
			if timer <= 0:
				_phase("track", 1.52 if enraged else 1.85)
		_:
			_phase("track", 1.1)
	if state == "lift":
		velocity.x = move_toward(velocity.x, 0, delta * 500)

func _prepare_strike() -> void:
	last_ring = 0
	_phase("wind", 1.09 if enraged else 1.38)

func _smash() -> void:
	_phase("slam", 1.03 if enraged else 0.68, "三  ·  地震波")
	second_wave = enraged
	camera.shake(8, 0.27)
	GameManager.play_sfx("boss_slam", -1)
	_quake(347 if enraged else 283)
	# 冲击正下方的一小段范围比地震波更高。
	var gap: Vector2 = hero.position - position
	if absf(gap.x) < 59 and gap.y > -12:
		hero.take_damage(damage, self)

func _quake(rate: float) -> void:
	GameManager.play_sfx("shockwave", -3)
	var origin := Vector2(position.x, home.y + size.y / 2.0)
	for dir in [-1.0, 1.0]:
		Pulse.quake(get_parent(), hero, origin, dir, rate)
	Art.sparks(get_parent(), origin, AMBER, 26, 158)

func _limit_wander() -> void:
	if state == "drop":
		return
	if state == "rush" and (position.x <= west or position.x >= east):
		position.x = clampf(position.x, west, east)
		direction = -direction
		velocity.x = 0
		camera.shake(6.2, 0.26)
		GameManager.play_sfx("boss_slam", -1.0)
		Art.sparks(get_parent(), position, Color("f2d5ad"), 26, 132)
		if kind == "ram":
			_phase("stun", 1.89 if enraged else 2.43, "撞角失衡  ·  现在反击")
		else:
			_phase("recover", 1.22, "炉心外露")
		return
	position.x = clampf(position.x, west, east)

func _animate() -> void:
	super._animate()
	if kind == "warden":
		var asset := "windup" if state in ["wind", "lift", "drop"] else "smash" if state == "slam" else "warden"
		if pose != asset:
			pose = asset
			sprite.texture = Art.cutout(pose)
			sprite.scale = Vector2.ONE * HEIGHTS[kind] / sprite.texture.get_height()
			sprite.offset.y = -sprite.texture.get_height() * 0.5
		if state in ["slam", "wind"]:
			signal_light.modulate = Color(AMBER, 0.19 + absf(sin(time * 14)) * 0.35)
	if flash <= 0 and enraged:
		sprite.modulate = Color("ffb399") if kind == "ram" else Color(1.3, 0.87, 0.74)

func _draw() -> void:
	super._draw()
	if not awake or is_dying:
		return
	var line_y := size.y * 0.5 - 1
	if state == "aim":
		var to := east if direction > 0 else west
		var last := Vector2(to - position.x, line_y)
		draw_line(Vector2(0, line_y), last, Color("f68254ad"), 1.5, true)
		for n in range(1, ceili(absf(last.x) / 38.0)):
			var p := Vector2(n * direction * 38, line_y - 11)
			var arrow := PackedVector2Array([p - Vector2(4 * direction, 4), p, p + Vector2(-4 * direction, 4)])
			draw_polyline(arrow, Color(AMBER, 0.48 + 0.32 * sin(time * 12 + n)), 1.5, true)
	elif state in ["drop", "lift"]:
		var x := clampf(target.x, west, east) - position.x
		var y := home.y - position.y + line_y
		draw_rect(Rect2(x - 60, y - 42, 120, 42), Color("ff81423d"))
		draw_line(Vector2(x - 60, y), Vector2(x + 60, y), AMBER, 3.0)
		for i in range(3):
			var p := Vector2(x, y - 50 - i * 12 + fposmod(time * 29, 12))
			draw_polyline(PackedVector2Array([p - Vector2(9, 6), p, p + Vector2(9, -6)]), AMBER, 2)
	elif state == "wind":
		for n in range(3):
			var center := Vector2((n - 1) * 14, -size.y * 0.5 - 27)
			draw_circle(center, 4.1, AMBER if n < last_ring else Color("30202b"))
			draw_arc(center, 4.1, 0, TAU, 19, AMBER, 0.9)
		draw_line(Vector2(west - position.x, line_y), Vector2(east - position.x, line_y), Color("ff954e9a"), 1.6)
	elif state == "stun":
		for i in range(4):
			var angle := i * PI / 2 + time * 3.6
			var p := Vector2(cos(angle) * 19, -size.y * 0.5 - 21 + sin(angle) * 5)
			draw_line(p - Vector2(2, 0), p + Vector2(2, 0), AMBER, 1.5)
			draw_line(p - Vector2(0, 2), p + Vector2(0, 2), AMBER, 1.5)
