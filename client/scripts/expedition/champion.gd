extends "res://scripts/expedition/foe.gd"
## 两座巢穴沿用普通怪的命中机制。撞角撞墙后长时间失衡，守卫按钟声锁定落点。
const Lift=preload("res://scripts/expedition/bell_lift.gd")
const GRAPHICS=preload("res://assets/art/hollows/cinders.png")
var enraged := false
var pattern := 0
var last_ring := 0
var second_wave := false
var fixed_x := 0.0
var vault_start := Vector2.ZERO
var vault_seconds := 0.64
var reloaded := false
var move_name := ""
var guard_break := 0.0
var camera

func wake() -> void:
	if awake:
		return
	awake = true
	camera = get_viewport().get_camera_2d()
	_phase("wake", 1.13, "角尖刮着石头" if kind == "ram" else "炉里传来钟声")
	EventBus.boss_encounter_started.emit(kind)
	GameManager.play_sfx("boss_roar", -2.0, 1.07 if kind == "ram" else 0.77)

func _decide(delta:float,gap:Vector2)->void:
	guard_break=maxf(0,guard_break-delta)
	guards=guard_break<=0 and (state in ["aim","counterwind"] or (state=="wind" and timer>duration*.59) or (kind=="ram" and state=="rush"))
	if state in ["wake","roar"]:
		velocity.x=0
		if timer<=0: _phase("track",.29 if enraged else .48)
		return
	if not enraged and hp*2<=max_hp and state in ["track","recover","stun"] and timer<.32:
		enraged=true
		guards=false
		pattern=0
		_phase("roar",1.02,"石屑在往下落" if kind=="ram" else "炉心烧红了")
		if camera: camera.shake(4,.31)
		GameManager.play_sfx("boss_roar",-1,.78)
		Impact.emit(get_parent(),position,Impact.GUARD,AMBER,78,1.,.57)
		Art.sparks(get_parent(),position,AMBER,29,179)
		return
	if state=="track":
		_face(gap.x)
		velocity.x=direction*(speed+24 if enraged else speed) if absf(gap.x)>91 else .0
		if timer<=0:
			velocity.x=0
			pattern+=1
			_select_attack(gap)
		return
	if state in ["recover","stun"]:
		if timer<=0: _phase("track",.34 if enraged else .52)
		return
	if state=="counterwind":
		if timer>.24: _face(gap.x)
		if timer<=0:
			guards=false
			_phase("counter",.28,"扫角" if kind=="ram" else "钩拳")
			sweep=.295
			last_dir=direction
			velocity.x=direction*162
			GameManager.play_sfx("pick_cut",-1,.66)
			if enraged: Pulse.quake(get_parent(),hero,_foot(),direction,298,self,337)
		return
	if state=="counter":
		velocity.x=move_toward(velocity.x,0,delta*656)
		if timer<=0:_phase("recover",.88 if enraged else 1.12,"破绽")
		return
	if kind=="ram": _ram(gap)
	else: _warden(gap)

func _foot()->Vector2:
	return Vector2(position.x,home.y+size.y*.5)

func _select_attack(gap:Vector2)->void:
	var order:=["aim","leap_ready","counterwind","aim"] if kind=="ram" else ["wind","aim","brand","lift","counterwind","salvo"]
	if enraged:
		order=["leap_ready","aim","counterwind","leap_ready","aim"] if kind=="ram" else ["brand","wind","lift","salvo","aim","counterwind"]
	var selected:String=order[(pattern-1)%order.size()]
	if selected=="counterwind" and absf(gap.x)>190:
		selected="leap_ready" if kind=="ram" else "salvo"
	elif selected=="aim" and absf(gap.x)<88 and pattern!=1 and not enraged:
		selected="counterwind"
	move_name=selected
	target=hero.position
	fixed_x=clampf(target.x,west,east)
	match selected:
		"aim":
			reloaded=kind=="ram" and enraged
			_phase("aim",.49 if enraged else .66, "压角" if kind=="ram" else "开闸")
			GameManager.play_sfx("boss_charge" if kind=="ram" else "steam",-4,.87)
		"leap_ready","lift":
			_phase(selected,.43 if enraged else .58,"后足蹬地" if kind=="ram" else "吊索收紧")
			GameManager.play_sfx("chain" if kind=="warden" else "carapace",-2,.82)
		"counterwind":
			_phase("counterwind",.37 if enraged else .49,"低头横扫" if kind=="ram" else "回身")
			GameManager.play_sfx("pick_raise",-2,.76)
		"wind":
			_prepare_strike()
		"salvo":
			shot=0
			_phase("salvo",1.44 if enraged else 1.49,"火雨")
			GameManager.play_sfx("spore_charge",-1,.64)
		"brand":
			_phase("brand",1.56 if enraged else 1.37,"炉底冒火")
			GameManager.play_sfx("steam",-3,.71)
			var center:=clampf(fixed_x,west+51,east-51)
			for n in [0,-1,1,-2,2]:
				var x:float=center+105*n
				if x<west-28 or x>east+28: continue
				Pulse.vent(get_parent(),hero,Vector2(x,_foot().y),self,.62+.22*absf(n),false,29.,2 if n==0 else 1,126. if n==0 else 94.)
			if enraged:
				for n in [-1,1]:
					var x:float=center+52*n
					if x>west and x<east:
						Pulse.vent(get_parent(),hero,Vector2(x,_foot().y),self,1.41,false,19.,1,138.)

func _vault()->void:
	vault_start=position
	vault_seconds=.59 if kind=="ram" else .76
	_phase("vault" if kind=="ram" else "drop",vault_seconds,"" if kind=="ram" else "落锤")
	velocity=Vector2.ZERO
	collision_mask=0
	GameManager.play_sfx("wing_dive",-2,.66)

func _flight()->void:
	# 高度和水平位移共用落点计时，单向站台不改变已标出的落点。
	var k:=1.-timer/vault_seconds
	position=vault_start.lerp(Vector2(fixed_x,home.y),k)-Vector2(0,(88 if kind=="ram" else 131)*4*k*(1.-k))
	velocity=Vector2.ZERO
	if timer<=.003:
		collision_mask=1
		position=Vector2(fixed_x,home.y)
		if kind=="warden":
			_smash()
		else:
			if camera: camera.shake(5,.18)
			GameManager.play_sfx("boss_slam",-2,1.23)
			Impact.emit(get_parent(),_foot(),Impact.CRUSH,AMBER,64,direction,.46)
			var d:Vector2=hero.position-position
			if absf(d.x)<58 and absf(d.y)<53: hero.take_damage(2,self)
			_quake(364 if enraged else 322,454)
			_phase("recover",.96 if enraged else 1.29,"弯角陷进碎石")

func _ram(_gap:Vector2)->void:
	match state:
		"aim":
			if timer<=0:
				_phase("rush",2.6,"冲撞")
				GameManager.play_sfx("burrow",-1,.7)
		"rush":
			velocity.x=direction*(571 if enraged else 447)
		"leap_ready":
			if timer<=0: _vault()
		"vault": _flight()

func _warden(gap:Vector2)->void:
	match state:
		"aim":
			if timer<=0:
				_phase("rush",clampf((absf(gap.x)+82.)/412.,.35,1.26),"横冲")
				GameManager.play_sfx("boss_charge")
		"rush":
			velocity.x=direction*(492 if enraged else 414)
			if timer<=0: _phase("recover",.89,"炉心外露")
		"lift":
			if timer<=0: _vault()
		"drop": _flight()
		"salvo":
			var limit:=5 if enraged else 3
			if shot<limit and timer<duration-.425-shot*.158:
				var aim:=target+Vector2(direction*[0,92,-92,172,-172][shot],0)
				Pulse.cast(get_parent(),hero,position+Vector2(direction*24,-16),aim,self,.11*shot)
				shot+=1
				GameManager.play_sfx("spore_fire",-3,.79+.07*shot)
			if timer<=0: _phase("recover",.92,"炉心外露")
		"brand":
			if timer<=0: _phase("recover",.84,"炉心外露")
		"wind":
			var ring:=mini(2,floori((1.-timer/duration)*2.)+1)
			if ring!=last_ring:
				last_ring=ring
				GameManager.play_sfx("bell",-5,.86+last_ring*.07)
				warning="一声" if ring==1 else "二声"
				Impact.emit(get_parent(),position-Vector2(0,23),Impact.WAVE,AMBER,47+ring*13,1.,.15*ring)
				if ring==2:
					# 第二声锁定头顶的吊钟，避开玩家能站稳的活塞边。
					var x:=clampf(hero.position.x,west,east)
					for piston in get_tree().get_nodes_in_group("bell_lifts"):
						if absf(piston.position.x-x)<64: x=piston.position.x+signf(x-piston.position.x+.01)*87
					if absf(x-position.x)>90:
						Pulse.vent(get_parent(),hero,Vector2(x,_foot().y),self,timer+.36,true,24,2)
			if timer<=0:
				GameManager.play_sfx("bell",-4,1.16)
				_smash(true)
		"slam":
			if second_wave and timer<.26:
				second_wave=false
				_quake(397,1260,2)
				warning="余震"
			if timer<=0: _phase("recover",1.08 if enraged else 1.43,"炉心外露")

func _prepare_strike() -> void:
	last_ring = 0
	_phase("wind",1.04 if enraged else 1.24, "听钟")
	for x in [466.,674.,884.]:
		if absf(x-position.x)<124 or x<west+50 or x>east-50: continue
		var crossing:=absf(x-position.x)/(416. if enraged else 357.)
		Lift.raise_up(self,Vector2(x,_foot().y),duration,crossing+(1.05 if enraged else .38))

func _smash(bells:=false) -> void:
	_phase("slam", 1.09 if bells and enraged else .82, "三声 · 裂地" if bells else "落锤")
	second_wave = bells and enraged
	if camera: camera.shake(9.3 if bells else 6.2,.36 if bells else .24)
	Impact.emit(get_parent(),_foot(),Impact.CRUSH,AMBER,125 if bells else 92,direction,1.12 if bells else .76)
	GameManager.play_sfx("boss_slam", -1)
	var gap: Vector2 = hero.position - position
	if absf(gap.x)<(87 if bells else 69) and gap.y> (-27 if bells else -19) and gap.y<61:
		hero.take_damage(3 if bells else 2, self)
	if bells:
		Impact.emit(get_parent(),_foot(),Impact.WAVE,Color("ff623e"),186)
		GameManager.play_sfx("drum",-1.,.75)
		_quake(416 if enraged else 357,1260,2)
	else:
		_quake(353,565)

func _quake(rate: float, reach:=1060.0, power:=1) -> void:
	GameManager.play_sfx("shockwave", -3)
	var origin := _foot()
	for dir in [-1.0, 1.0]:
		Pulse.quake(get_parent(), hero, origin, dir, rate, self, reach, power)
	Art.sparks(get_parent(), origin, AMBER, 26, 158)

func _limit_wander()->void:
	if state in ["vault","drop"]: return
	if state=="rush" and (position.x<=west or position.x>=east):
		position.x=clampf(position.x,west,east)
		direction=-direction
		velocity.x=0
		if camera: camera.shake(6.2,.26)
		GameManager.play_sfx("boss_slam",-1.)
		Impact.emit(get_parent(),position,Impact.GUARD,AMBER,67,direction,.52)
		Art.sparks(get_parent(),position,Color("f2d5ad"),26,132)
		if kind=="ram":
			if reloaded:
				reloaded=false
				_phase("aim",.51,"折返")
				GameManager.play_sfx("boss_charge",-3,1.3)
				return
			_phase("stun",1.72 if enraged else 2.08,"角壳卡住了")
			var x:=clampf(hero.position.x,west,east)
			for n in ([-1,0,1] if enraged else [0]):
				var dest:float=x+n*79
				if dest>west-10 and dest<east+10:
					Pulse.vent(get_parent(),hero,Vector2(dest,_foot().y),self,1.09+absf(n)*.28,true,21)
		else: _phase("recover",1.19,"炉心外露")
		return
	position.x=clampf(position.x,west,east)

func _animate() -> void:
	super._animate()
	if kind == "warden":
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
	elif state in ["drop","lift","leap_ready","vault"]:
		var x := clampf(target.x, west, east) - position.x
		var y := home.y - position.y + line_y
		HitArt.mark_floor(self,Vector2(x,y),69 if kind=="warden" else 58,1.-timer/duration if state in ["lift","leap_ready"] else 1.,AMBER)
		for i in range(3):
			var p := Vector2(x, y - 50 - i * 12 + fposmod(time * 29, 12))
			draw_polyline(PackedVector2Array([p - Vector2(9, 6), p, p + Vector2(9, -6)]), AMBER, 2)
	elif state == "wind":
		var f:=1.-timer/duration
		HitArt.mark_floor(self,Vector2(0,line_y),87,f,SIGNAL)
		var rim:=Vector2(0,-size.y*.5-54)
		var s:=24.+(1.-fmod(2.*f,1.))*4.
		draw_texture_rect_region(GRAPHICS,Rect2(rim-Vector2(s,s)*.5,Vector2(s,s)),Rect2(961,627,278,302))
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

func _armour_open() -> void:
	guard_break = 1.18
	Art.sparks(get_parent(),position,TD,13,126)
