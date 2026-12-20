extends Node2D
## 孢子可以用刀背打回去。地波贴地，裂缝的落点从预警起不再追踪玩家。
const IRON=preload("res://assets/art/hollows/cinders.png")
const Art = preload("res://scripts/expedition/illustrations.gd")
const HitArt = preload("res://scripts/expedition/ember_art.gd")
const Impact = preload("res://scripts/expedition/impact.gd")
enum Type { SPORE, WAVE, VENT, ROCK }
var mode := Type.SPORE
var velocity := Vector2.ZERO
var life := 2.6
var tint := Color("ffac56")
var player
var caster: Node2D
var acceleration := 0.0
var age := 0.0
var reflected := false
var fired := false
var delay := 0.0
var radius := 28.0
var light: Sprite2D
var ground: Vector2
var dealt := false
var clapper := false
var power := 1
var flare_height := 91.

static func _spawn(room:Node,hero,origin:Vector2,source:Node2D,kind:int):
	var item = new()
	item.player=hero
	item.caster=source
	item.ground=origin
	item.position=origin
	item.mode=kind
	room.add_child(item)
	return item

static func cast(room:Node,hero,origin:Vector2,target:Vector2,source:Node2D=null,extra:=.0,damage:=1)->void:
	var item=_spawn(room,hero,origin,source,Type.SPORE)
	item.power=damage
	var air_time:=clampf(origin.distance_to(target)/294,.47,1.25)+extra
	item.acceleration=318
	item.velocity=(target-origin)/air_time-Vector2(0,item.acceleration*air_time*.5)

static func quake(room:Node,hero,origin:Vector2,direction:float,speed:float,source:Node2D=null,reach:=820.0,damage:=1)->void:
	var item=_spawn(room,hero,origin-Vector2(0,9),source,Type.WAVE)
	item.velocity=Vector2(speed*direction,0)
	item.life=reach/speed
	item.power=damage
	item.radius=18.0 if reach<175 else 37. if damage>1 else 28.0

static func vent(room:Node,hero,origin:Vector2,source:Node2D,wait:float,rock:=false,width:=27.0,damage:=1,height:=91.)->void:
	var item=_spawn(room,hero,origin,source,Type.ROCK if rock else Type.VENT)
	item.power=damage
	item.flare_height=height
	item.delay=wait
	item.radius=width
	item.life=wait+.56
	if rock:
		item.tint=Color("ffdb93")
		item.clapper=source!=null and source.get("kind")=="warden"

func _ready()->void:
	add_to_group("expedition_pulses")
	z_index=4
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	light=Art.halo(self,Vector2.ZERO,Vector2(68,64),Color(tint,.39))

func _physics_process(delta:float)->void:
	life-=delta
	age+=delta
	if life<=0 or not is_instance_valid(player) or player._is_dead or (caster!=null and (not is_instance_valid(caster) or caster.is_dying)):
		queue_free()
		return
	queue_redraw()
	if mode in [Type.ROCK,Type.VENT]:
		_delayed()
		return
	velocity.y+=acceleration*delta
	var to:=position+velocity*delta
	if mode==Type.SPORE:
		if not reflected and _parried(): return
		var ray:=PhysicsRayQueryParameters2D.create(position,to,1)
		var wall:=get_world_2d().direct_space_state.intersect_ray(ray)
		if not wall.is_empty() and not wall.collider.is_in_group("thin_floor"):
			_burst()
			return
	else:
		# 小型地波不能跃过平台的尽头。
		var support:=PhysicsRayQueryParameters2D.create(to,to+Vector2(0,17),1)
		if get_world_2d().direct_space_state.intersect_ray(support).is_empty():
			_burst()
			return
	position=to
	if reflected:
		if not is_instance_valid(caster):
			_burst()
			return
		var hit:Vector2=(caster.position-position).abs()
		if hit.x<caster.size.x*.5+7 and hit.y<caster.size.y*.5+7:
			caster.take_damage(maxi(5,player.ATTACK_DAMAGE+2))
			Impact.emit(get_parent(),position,Impact.CUT,tint,36,1.0,.42)
			_burst()
		return
	var offset:Vector2=(player.position-position).abs()
	var wave:=mode==Type.WAVE
	if offset.x<(16 if wave else 12) and offset.y<(radius*.59+10 if wave else 18):
		player.take_damage(power,self)
		_burst()

func _parried()->bool:
	if not is_instance_valid(caster) or player._attack_active_timer<=0 or player._is_dead: return false
	var offset:Vector2=position-player.position
	if player._attack_anim_total-player._attack_anim_timer<player.Timeline.STARTUP: return false
	if player._attack_anim_kind not in [player.AttackAnimation.SIDE, player.AttackAnimation.OVERHEAD]: return false
	var center:Vector2=player._side_hitbox_offset
	var half:Vector2=player._side_hitbox_size*.5+Vector2(6,6)
	if absf(offset.x*player._attack_dir-center.x)>half.x or absf(offset.y-center.y)>half.y: return false
	reflected=true
	tint=Color("8ae6ff")
	light.modulate=Color(tint,.74)
	velocity=(caster.position-position).normalized()*503
	life=1.8
	acceleration=0
	Impact.emit(get_parent(),position,Impact.GUARD,tint,29,float(player._attack_dir),.33)
	GameManager.play_sfx("parry",-3,1.18)
	return true

func _delayed()->void:
	var t:=age-delay
	var is_rock:=mode==Type.ROCK
	var gap:Vector2=player.position-ground
	light.position=Vector2(0,-15)
	light.modulate=Color(tint, .16+.2*smoothstep(-.32,0,t) if t<0 else .71*(1.-smoothstep(.09,.51,t)))
	if t>=0 and not fired:
		fired=true
		GameManager.play_sfx("crumble" if is_rock else "furnace",-5,randf_range(.9,1.2))
		Impact.emit(get_parent(),ground,Impact.WAVE,tint,radius*1.58)
		Art.sparks(get_parent(),ground,tint,11,138)
	if dealt or absf(gap.x)>radius+3 or gap.y>10: return
	var contact:=t>=.028 and t<.31 and gap.y> -flare_height+7
	if is_rock: contact=(t>=-.245 and t<0 and absf(gap.y-_rock_y(t))<27) or (t>=0 and t<.14 and gap.y> -34)
	if contact:
		dealt=true
		player.take_damage(power,self)

func _rock_y(t:float)->float:
	return -232.0*(1.-pow(clampf(1.+t/.31,0.,1.),2.0))

func _burst()->void:
	Art.sparks(get_parent(),position,tint,8,90)
	queue_free()

func _draw()->void:
	var frame:=int(age*18)%4
	var size:=radius*2.0
	match mode:
		Type.WAVE:
			draw_set_transform(Vector2(0,9),0,Vector2(signf(velocity.x),1))
			HitArt.cel(self,1,[2,3,2,1][frame],Rect2(-size*.82,-size*.77,size*1.19,size*.88))
		Type.SPORE:
			draw_set_transform(Vector2.ZERO,velocity.angle())
			HitArt.cel(self,0,frame,Rect2(-31,-18,43,32),Color(.4,1.7,2.9) if reflected else Color.WHITE)
			draw_circle(Vector2.ZERO,4.6,Color("cdffff") if reflected else Color("ffefae"))
		Type.ROCK,Type.VENT:
			var t:=age-delay
			if t<0:
				HitArt.mark_floor(self,Vector2.ZERO,radius,age/delay,tint)
				if mode==Type.ROCK:
					var top:=_rock_y(t)
					draw_dashed_line(Vector2(0,-220),Vector2.ZERO,Color(tint,.35),1,7)
					for n in 5:
						var p:=Vector2(sin(n*23.)*radius*.74,-218.+fposmod(age*141+n*21,112))
						draw_circle(p,1.7,Color(tint,.82))
					if clapper:
						for j in 16:
							var link:=Vector2(0,top-14.-j*8.)
							draw_rect(Rect2(link-Vector2(2,5),Vector2(4,10)),Color("b68b63"),false,1.2)
						draw_texture_rect_region(IRON,Rect2(-radius,top-37.,radius*2.,45),Rect2(961,627,278,302))
						return
					var a:=Vector2(0,top-9)
					var v:=Vector2(radius*.64,0)
					draw_colored_polygon(PackedVector2Array([a-v,a-Vector2(4,19),a+v*.94,a+Vector2(3,13)]),Color("574340"))
					draw_polyline(PackedVector2Array([a-v,a+Vector2(3,13),a+v*.94]),tint,1.7,true)
				else:
					HitArt.cel(self,2,0,Rect2(-size*.66,-13,size*1.32,16),Color(1,1,1,smoothstep(-.35,0,t)))
			elif clapper:
				HitArt.cel(self,1,mini(3,int(t*12.)),Rect2(-size,-size*.62,2.*size,size*.8),Color(1,1,1,1-smoothstep(.13,.43,t)))
			elif mode==Type.VENT:
				var cel:=1 if t<.09 else 2 if t<.26 else 3
				HitArt.cel(self,2,cel,Rect2(-size*.62,-flare_height-9,size*1.24,flare_height+23),Color(1,1,1,1-smoothstep(.29,.55,t)))
