extends "res://components/enemy_base.gd"
## 敌人共用血量、受击、巡逻边界和预警。每种攻击只在对应的主动阶段生效。
const Art = preload("res://scripts/expedition/illustrations.gd")
const Cels = preload("res://scripts/expedition/actor_cels.gd")
const Impact = preload("res://scripts/expedition/impact.gd")
const HitArt = preload("res://scripts/expedition/ember_art.gd")
const Pulse = preload("res://scripts/expedition/pulse.gd")
const Canopy = preload("res://scripts/expedition/canopy.gd")
const POISE := {"sprout":9,"moth":10,"skeleton":14,"crab":17,"spitter":12,"ram":24,"warden":30}
const ATTACKS := ["aim","follow","strike","rush","leap","dive","cast","wind","lift","salvo",
		"leap_ready","counterwind","counter","high_ready","high_cut","brand"]
const SHAPES := {
	"sprout": Vector2(21, 16), "skeleton": Vector2(21, 34), "moth": Vector2(21, 15),
	"crab": Vector2(31, 24), "spitter": Vector2(29, 31),
	"ram": Vector2(66, 47), "warden": Vector2(70, 81),
}
const HEIGHTS := {"sprout": 26, "skeleton": 44, "moth": 34, "crab": 37, "spitter": 40, "ram": 73, "warden": 112}
const WEIGHT := {"sprout": 0.9, "skeleton": 1.4, "moth": 0.9, "crab": 2.1, "spitter": 2.1, "ram": 2.6, "warden": 3.1}
const WARDEN_HP_BY_LEVEL := [300, 450, 570, 570]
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
var pressure := 0.
var limit := 1.
var grace := 0.
var steady := 0.
var high_cooldown := 0.
var high_hit := false
var overhead_time := 0.
var recent_dive := 0.
var stable_footing := 0.
var spring_height := 0.
var launch_velocity := Vector2.ZERO
var shattered := false
var exposed := 0.0
var flash := 0.0
var target: Vector2
var sprite: Sprite2D
var shadow: Sprite2D
var signal_light: Sprite2D
var trail: Array[Vector2] = []
var guards := false
var hit_pause := 0.0
var lag_hp := 0.0
var turns := 0
var chain := false
var shot := 0
var sweep := 0.0
var last_dir := 1.0

func freeze_contact(seconds: float) -> void:
	# 招式未破时保留刀口的局部停顿，不用多次轻击冻结整段攻击。
	hit_pause = maxf(hit_pause, minf(seconds,.019) if state in ATTACKS and not shattered else seconds)
	if flash > 0 and not is_dying:
		sprite.modulate = Color(3.8,3.3,3.0)

func configure(spec: Dictionary, player) -> void:
	hero = player
	id = spec.id
	kind = spec.kind
	name = id.get_file()
	var row := DataDB.get_enemy("hollow_" + kind)
	title = row.name
	var base_hp := int(row.hp)
	if kind == "warden":
		var level := 0
		if hero != null and hero.traversal != null and hero.traversal.book != null:
			level = int(hero.traversal.book.weapon_level)
		elif GameManager.journal != null:
			level = int(GameManager.journal.weapon_level)
		base_hp = WARDEN_HP_BY_LEVEL[clampi(level, 0, WARDEN_HP_BY_LEVEL.size() - 1)]
	hp = base_hp
	max_hp = hp
	limit = POISE[kind] if kind!="warden" else maxf(POISE.warden,ceilf(hp*.085))
	lag_hp = hp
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
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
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
	_animate()
	cooldown = 0.4
	EventBus.enemy_spawned.emit(self)

func _physics_process(delta: float) -> void:
	if is_dying or not is_instance_valid(hero) or hero._is_dead:
		return
	if not awake and hero.position.x > west + 35:
		wake()
	if not awake:
		return
	if hit_pause > 0:
		hit_pause -= delta
		return
	time += delta
	sweep = maxf(sweep-delta,0)
	if flash <= .02:
		lag_hp = move_toward(lag_hp,hp,delta*max_hp*1.55)
	timer = maxf(0, timer - delta)
	cooldown = maxf(0, cooldown - delta)
	exposed = maxf(0, exposed - delta)
	stagger = maxf(0, stagger - delta)
	flash = maxf(0, flash - delta)
	high_cooldown = maxf(0.,high_cooldown-delta)
	steady = maxf(0.,steady-delta)
	grace = maxf(0.,grace-delta)
	if grace<=0: pressure=move_toward(pressure,0,delta*limit*1.08)
	var gap: Vector2 = hero.position - position
	recent_dive = maxf(0., recent_dive-delta)
	stable_footing = stable_footing+delta if hero.is_on_floor() and absf(gap.y)<26. else 0.
	if Canopy.watching(self,gap):
		overhead_time += delta
	else:
		overhead_time = 0.
	if not boss and gap.length_squared() > 580.0 * 580.0 and state == "patrol":
		return
	if stagger > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, 1050 * delta)
	elif not _high_reply(gap):
		_decide(delta, gap)
	if behavior != "dive" and state not in ["vault","drop"]:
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
		if state in ["rush","strike"]:
			_finish_charge()
		elif state != "follow":
			direction = 1 if position.x <= west else -1
		position.x = clampf(position.x, west + 0.1, east - 0.1)
	if position.y > home.y + 180:
		position = home
		velocity = Vector2.ZERO

func _high_reply(gap:Vector2)->bool:
	if state=="high_ready":
		if timer<=0:
			_phase("high_cut",.26,"掀角" if kind=="ram" else "冲顶")
			high_hit=false
			var top := Vector2.UP.rotated(direction*.23)*float(Canopy.RANGE[kind])
			Art.sparks(get_parent(), position+top*.64, AMBER, 15, 115)
			GameManager.play_sfx("steam" if kind=="warden" else "pick_cut",-3.,.76 if boss else 1.23)
			if boss: Impact.emit(get_parent(),position+top*.79,Impact.CUT,AMBER,54.,direction,.37)
		return true
	if state=="high_cut":
		if not high_hit and timer>.064 and Canopy.within(self,gap):
			hero.take_damage(2 if boss else 1,self)
			high_hit=true
		if timer<=0: _phase("recover",.91 if boss else 1.03,"落地")
		return true
	if not Canopy.can_start(self,gap): return false
	_face(gap.x)
	velocity.x=0
	guards=false
	chain=false
	overhead_time = 0.
	recent_dive = 0.
	high_cooldown=4.2 if boss else 5.2
	_phase("high_ready",.53 if boss else .65,"抬角" if kind=="ram" else "仰锤")
	GameManager.play_sfx("air_tell",-3.,.86 if boss else 1.07)
	return true

func _decide(delta: float, gap: Vector2) -> void:
	match behavior:
		"hop": _hop(gap)
		"dive": _wing(delta, gap)
		"ranged": _spores(gap)
		"lunge", "brace": _patrol(gap)

func _hop(gap: Vector2) -> void:
	match state:
		"aim":
			if timer<=0:
				GameManager.play_sfx("slime_takeoff",-5,1.04)
				velocity = launch_velocity
				_phase("leap", .9)
		"leap":
			if is_on_ceiling():velocity.y=maxf(velocity.y,12.)
			if velocity.y>=0 and is_on_floor():
				_phase("recover",.98)
				cooldown=1.58
				Impact.emit(get_parent(),position+Vector2(0,6),Impact.WAVE,Color("a7ecc2"),25)
				GameManager.play_sfx("land",-9,1.36)
				if absf(gap.x)<25 and absf(gap.y)<19:hero.take_damage(damage,self)
			elif timer<=0:
				_phase("recover",.85)
		"recover":
			if timer<=0:_phase("patrol",0)
		"patrol":
			if not is_on_floor():return
			if absf(gap.x)<124 and absf(gap.y)<39 and cooldown<=0 and stable_footing>.19:
				_face(gap.x)
				_plan_hop()
			else:velocity.x=direction*speed

func _plan_hop() -> void:
	# 预演一条能落在同一块地面的抛物线，有石顶便降低弧度，有墙则缩短落点。
	var dx := clampf(clampf(hero.position.x,west+2,east-2)-position.x,-103.,103.)
	var height := 27.
	for attempt in 6:
		var clear := true
		var at := global_transform
		for i in range(1,11):
			var t:=float(i)/10.
			var dest := global_position+Vector2(dx*t,-maxf(.6,4.*height*t*(1.-t)))
			if test_move(at,dest-at.origin):
				clear=false
				break
			at.origin=dest
		if clear:
			var vy:=sqrt(2.*gravity*height)
			var airtime:=2.*vy/gravity+get_physics_process_delta_time()
			spring_height=height
			target=position+Vector2(dx,0)
			launch_velocity=Vector2(dx/airtime,-vy)
			_phase("aim",.62 if id=="well/first" else .55)
			velocity.x=0.
			GameManager.play_sfx("slime_voice",-13,.78)
			return
		if attempt%2==0:height*=.62
		else:dx*=.62
	# 极小的夹缝下继续巡逻，不能原地反复撞顶。
	direction = -direction
	velocity.x=direction*speed
	cooldown=.69

func _wing(delta: float, gap: Vector2) -> void:
	match state:
		"patrol":
			velocity = Vector2(direction * speed, (home.y + sin(time * 2.8) * 10 - position.y) * 4)
			if cooldown <= 0 and gap.length() < 267 and gap.y > -148:
				turns += 1
				chain = turns%3 == 0 and not id.begins_with("pool/")
				_face(gap.x)
				target = hero.position
				_phase("aim", .72)
				GameManager.play_sfx("wings",-8)
		"aim":
			velocity = Vector2(0, -33)
			if timer > .46: target = hero.position
			if timer <= 0:
				velocity = (target - position).normalized() * 296
				_phase("dive", clampf(position.distance_to(target) / 296 + .019, .095, 1.0))
				GameManager.play_sfx("wing_dive",-5)
		"dive":
			if timer <= 0:
				Impact.emit(get_parent(),position,Impact.CUT,Color("ffe4a8"),25,direction)
				_phase("return", 1.2)
				velocity *= .05
		"return":
			var above := Vector2(clampf(position.x+direction*26, west, east), home.y)
			var toward := above - position
			velocity = velocity.move_toward(toward.limit_length(69.0) * 2.8, delta * 812)
			if absf(toward.y) < 9 or timer <= 0:
				if chain and gap.length()<218:
					chain=false
					_face(gap.x)
					target = hero.position
					_phase("aim",.59)
					GameManager.play_sfx("wings",-7,1.1)
				else:
					cooldown = 1.52
					_phase("patrol", 0)

func _spores(gap: Vector2) -> void:
	velocity.x = 0
	if state=="aim":
		if timer>.48: target = hero.position
		if timer<=0:
			shot = 0
			_phase("cast", .55)
	elif state=="cast":
		if shot<3 and duration-timer>=shot*.135:
			var dest := target + Vector2([0,-58,58][shot]*direction,-[0,5,9][shot])
			Pulse.cast(get_parent(),hero,position+Vector2(10*direction,-8),dest,self,shot*.07)
			GameManager.play_sfx("spore_fire",-6,1.0+shot*.12)
			shot+=1
		if timer<=0:
			cooldown = 2.04
			_phase("patrol",0)
	elif state=="recover":
		if timer<=0: _phase("patrol",0)
	elif gap.length()<362 and cooldown <= 0:
		_face(gap.x)
		target = hero.position
		_phase("aim", .86)
		GameManager.play_sfx("spore_charge", -5)

func _patrol(gap: Vector2) -> void:
	var crab := behavior == "brace"
	match state:
		"patrol":
			if absf(gap.x) < (196 if crab else 135) and stable_footing >= .30 and cooldown <= 0:
				_face(gap.x)
				velocity.x = 0
				guards = crab
				turns += 1
				chain = not crab and turns%3==0 and not id.begins_with("gallery/")
				_phase("aim", .84 if crab else .74)
				GameManager.play_sfx("carapace" if crab else "pick_raise",-5)
			else:
				velocity.x = direction * speed
		"aim","follow":
			var riposte := state=="follow"
			if riposte and timer>.17: _face(gap.x)
			if timer <= 0:
				_phase("rush" if crab else "strike", .49 if crab else .27 if not riposte else .195)
				sweep = .295
				last_dir = direction
				GameManager.play_sfx("burrow" if crab else "pick_cut",-5,1.11 if riposte else 1.0)
		"rush", "strike":
			velocity.x = direction * (322 if crab else 251)
			if timer <= 0: _finish_charge()
		"recover":
			if timer <= 0:
				cooldown = .52
				_phase("patrol", 0)

func _finish_charge() -> void:
	velocity.x=0
	if chain:
		chain = false
		_phase("follow",.59)
		GameManager.play_sfx("pick_raise",-7,1.22)
		return
	if behavior=="brace":
		var foot:=position+Vector2(0,size.y*.5)
		Impact.emit(get_parent(),foot,Impact.CRUSH,AMBER,31,direction,.24)
		for d in [-1,1]: Pulse.quake(get_parent(),hero,foot,d,212,self,105)
		GameManager.play_sfx("carapace",-3,.77)
	_phase("recover",1.37 if behavior=="brace" else 1.12)

func _contact() -> void:
	if not boss and state=="patrol":return
	if not awake or stagger>0 or state in ["high_ready","high_cut","recover","return","stun","wake","lift","roar","drop","vault","follow","aim","wind","brand","brace","salvo","leap_ready","counterwind"]:
		return
	var gap: Vector2 = hero.position-position
	var radius := size*.5+Vector2(5,11)
	var x:=gap.x*direction
	var power := 2 if boss and state in ["rush","counter"] else damage
	if absf(gap.x)<radius.x and absf(gap.y)<radius.y:
		hero.take_damage(power,self)
	elif state in ["strike","counter"] and absf(gap.y)<(57 if boss else 36) and x>0 and x<(133 if boss else 63):
		hero.take_damage(power,self)
	elif state=="rush" and absf(gap.y)<radius.y and x>0 and x<radius.x+(21 if boss else 15):
		hero.take_damage(power,self)
	elif state=="dive" and gap.length()<21:
		hero.take_damage(damage,self)

func _phase(phase: String, seconds: float, line := "") -> void:
	state = phase
	duration = seconds
	timer = seconds
	warning = line
	if phase in ["recover","stun"]:
		guards=false
		velocity.x=0

func _face(dx: float) -> void:
	if absf(dx) > 1:
		direction = signf(dx)

func _animate() -> void:
	var progress := 1.0 - timer / maxf(duration,0.001)
	var frame := Cels.motion(kind,state,time,progress,velocity)
	Cels.set_pose(sprite,kind,frame,HEIGHTS[kind],direction>0)
	if shadow:
		shadow.visible = is_on_floor()
	var primed := state in ["high_ready","aim","lift","roar","follow","brand","leap_ready","salvo","counterwind"]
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
	if exposed>0 and not boss and hp<max_hp:
		var a:=smoothstep(0,.36,exposed)
		_bar(y,a,1.0,Color("180f1beb"),2.8)
		_bar(y,a,lag_hp/max_hp,Color("ffedb7"),1.52)
		_bar(y,a,float(hp)/max_hp,Color("f37952"),1.16)
		if pressure>0:
			var width:=15.*pressure/limit
			draw_line(Vector2(-15,y+4),Vector2(-15+width*2,y+4),Color(TD,a),.98,true)
	if state in ["high_ready","high_cut"]: Canopy.draw(self)
	if state in ["aim","follow","counterwind"]:
		var tip:=Vector2(0,y-4)
		var f:=1.-timer/maxf(.01,duration)
		var tint:=TD if guards else AMBER
		draw_arc(tip,5.2,-PI*.5,TAU*f-PI*.5,23,tint,.9,true)
		draw_colored_polygon(PackedVector2Array([tip-Vector2(0,3),tip+Vector2(1.7,0),tip+Vector2(0,3),tip-Vector2(1.7,0)]),tint)
		if behavior in ["dive","ranged","hop"]:
			var end:=target-position
			var arc:=0.0 if behavior=="dive" else spring_height if behavior=="hop" else 39.75*pow(clampf(end.length()/294,.47,1.25),2.)
			for n in 13:
				var k:=n/13.
				var k2:=k+.037
				draw_line(end*k-Vector2(0,arc*4*k*(1-k)),end*k2-Vector2(0,arc*4*k2*(1-k2)),Color(tint,.51),1,true)
			draw_arc(end,8+(1.-f)*5,0,TAU,22,Color(tint,.71),.8,true)
		elif not boss or state=="counterwind":
			var reach:=133.0 if boss else 192.0 if guards else 112.0 if state=="follow" else 131.0
			reach=minf(reach,(east-position.x if direction>0 else position.x-west)+(35. if guards else 63.))
			var to:=Vector2(direction*reach,size.y*.5)
			var from:=Vector2(0,size.y*.5)
			draw_line(from,to,Color(tint,.31),2,true)
			draw_line(from,from.lerp(to,f),Color(tint,.82),1.4,true)
	if guards:
		var angle:=0.0 if direction>0 else PI
		draw_arc(Vector2.ZERO,size.x*.62,angle-.97,angle+.97,21,Color(TD,.29),4.7,true)
		draw_arc(Vector2.ZERO,size.x*.62,angle-.97,angle+.97,21,TD,1.2,true)
	if sweep>0:
		HitArt.rake(self,.295-sweep,last_dir,128.0 if boss else 60.0,-4)
	for i in range(trail.size()):
		var start:=trail[i]-position
		var n:=float(i+1)/trail.size()
		draw_line(start,start+Vector2(14*direction,-3),Color(AMBER,n*.62),1.6,true)
		draw_line(start+Vector2(-5,5),start+Vector2(14*direction,6),Color(SIGNAL,n*.54),1.4,true)

func _bar(y:float,alpha:float,f:float,c:Color,r:float)->void:
	if f<=0:return
	var w:=15.0
	var end:=lerpf(-w,w,minf(f,1))
	draw_colored_polygon(PackedVector2Array([Vector2(-w-r,y),Vector2(-w,y-r),Vector2(end,y-r),Vector2(end+r,y),Vector2(end,y+r),Vector2(-w,y+r)]),Color(c,alpha))


func take_damage(amount: int) -> void:
	if is_dying or amount<=0: return
	if not awake: wake()
	shattered=false
	# 破甲只是让刀穿透外壳，收招取决于实际损失的生命值。
	if guards and (hero._pogo_active or (hero._attack_anim_timer>0 and hero._combo_step==2)):
		guards=false
		_armour_open()
		Impact.emit(get_parent(),position,Impact.GUARD,TD,42,direction,.3)
		GameManager.play_sfx("parry",-4)
	if guards and (hero.position.x - position.x) * direction >= 0 and hero.position.y > position.y - size.y / 2:
		Art.sparks(get_parent(), position, TD, 6, 75)
		GameManager.play_sfx("hit_metal", -7.0)
		return
	if hero._pogo_active:
		recent_dive = 2.15
	var before:=hp
	super.take_damage(amount)
	if is_dying or steady>0 or state in ["drop","vault","roar","wake","slam"]: return
	pressure=minf(pressure+before-hp,limit)
	grace=1.06 if boss else .84
	if pressure<limit or state not in ATTACKS: return
	pressure=0.
	shattered=true
	if boss and state in ["wind","brand"]:
		for effect in get_tree().get_nodes_in_group("expedition_pulses"):
			if effect is Pulse and effect.caster==self and not effect.fired and effect.age<effect.delay:
				effect.queue_free()
	steady=2.35 if boss else .82
	guards=false
	chain=false
	sweep=0.
	cooldown=.24
	if behavior=="dive":
		velocity=Vector2(0,36)
		_phase("return",.88)
	else:
		_phase("stun" if boss else "recover",.92 if boss else .37,"失衡")
	Impact.emit(get_parent(),position,Impact.GUARD,TD,58 if boss else 37,direction,.43 if boss else .25)
	GameManager.play_sfx("boss_break" if boss else "carapace",-5.,1.18)

func _armour_open()->void:
	pass

func apply_knockback(source: Vector2, force: float) -> void:
	if boss or is_dying or kind == "spitter" or guards or state in ATTACKS or state=="return":
		return
	stagger = .14
	velocity.x = signf(position.x - source.x) * minf(185, force)
	if is_on_floor(): velocity.y = -86

func _flash_hit() -> void:
	exposed = 2.2
	flash = .135

func _play_hit_sfx() -> void:
	GameManager.play_sfx("boss_hit" if boss else "enemy_hit", -2.0)

func _die() -> void:
	is_dying = true
	set_deferred("collision_layer", 0)
	queue_redraw()
	Art.sparks(get_parent(), position, AMBER if boss else Color("c6eff4"), 40 if boss else 14, 185 if boss else 121)
	EventBus.enemy_killed.emit(self, position)
	if boss:
		for projectile in get_tree().get_nodes_in_group("expedition_pulses"):
			if projectile.get_parent()==get_parent(): projectile.queue_free()
		Impact.emit(get_parent(),position,Impact.GUARD,AMBER,87,1.,.94)
		Impact.emit(get_parent(),position+Vector2(0,size.y*.5),Impact.CRUSH,TD,100)
		GameManager.play_sfx("boss_break",-2.)
		EventBus.boss_defeated.emit(kind)
	slain.emit(self)
	var last: int = {"ram":9,"warden":9,"moth":4,"spitter":2,"skeleton":4,"sprout":2,"crab":2}[kind]
	Cels.set_pose(sprite,kind,last,HEIGHTS[kind],direction>0)
	var fade := create_tween().set_parallel()
	fade.tween_property(self, "modulate:a", 0.0, 0.74 if boss else 0.26)
	fade.chain().tween_callback(queue_free)
