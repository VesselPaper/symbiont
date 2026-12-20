extends Node2D
## 升井机的检修踏板。一声松锁，二声顶起，三声后等地波走过再回落。
const GLYPHS=preload("res://assets/art/hollows/cinders.png")
const Art=preload("res://scripts/expedition/illustrations.gd")
const SKY:=Color("82e7ec")
const TRAVEL:=70.
const WIDTH:=88.
var owner_foe
var lift:AnimatableBody2D
var age:=0.
var lead:=1.
var wait:=0.
var height:=0.
var returning:=false
var was_up:=false
var spark:Sprite2D

static func raise_up(foe,at:Vector2,warning:float,tail:float)->void:
	var unit=new()
	unit.position=at
	unit.name="ServiceLift"
	unit.owner_foe=foe
	unit.lead=warning
	unit.wait=warning+tail
	foe.get_parent().add_child(unit)
	foe.add_collision_exception_with(unit.lift)

func _ready()->void:
	add_to_group("expedition_pulses")
	add_to_group("bell_lifts")
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index=1
	lift=AnimatableBody2D.new()
	lift.add_to_group("thin_floor")
	lift.collision_layer=1
	lift.collision_mask=0
	lift.position.y=8
	var tile:=CollisionShape2D.new()
	tile.position.y=3.
	tile.one_way_collision=true
	tile.one_way_collision_margin=6.
	var shape:=RectangleShape2D.new()
	shape.size=Vector2(WIDTH,6)
	tile.shape=shape
	lift.add_child(tile)
	add_child(lift)
	spark=Art.halo(self,Vector2(0,-4),Vector2(99,35),Color(SKY,.34))

func _physics_process(dt:float)->void:
	if not is_instance_valid(owner_foe) or owner_foe.is_dying or owner_foe.hero._is_dead:
		queue_free()
		return
	if owner_foe.hit_pause>0 and age<lead: return
	if age<lead and owner_foe.state not in ["wind","slam"] and not returning:
		# 在落锤前成功打断。已经升起的踏板必须平稳回落。
		returning=true
		wait=age
	age+=dt
	if age<wait:
		height=TRAVEL*smoothstep(lead*.31,lead*.72,age)
	elif height>0:
		height=move_toward(height,0.,dt*151.)
	else:
		queue_free()
		return
	if not was_up and height>=TRAVEL-.02:
		was_up=true
		Art.sparks(self,Vector2(0,-height+1),SKY,11,92)
		GameManager.play_sfx("gate",-10.,1.42)
	lift.position.y=maxf(-height, -TRAVEL)+8.*(1.-smoothstep(0.,8.,height))
	spark.position.y=-height-2.
	spark.modulate.a=.18+.23*absf(sin(age*8.))
	queue_redraw()

func _draw()->void:
	var at:=Vector2(0,-height)
	if height>.02:
		# 图集自下裁切，柱身始终埋在地板以下。
		var src:=Rect2(631,669,305,246)
		src.size.y*=height/TRAVEL
		draw_texture_rect_region(GLYPHS,Rect2(-46,-height-1,92,height+1),src)
	draw_line(at-Vector2(41,0),at+Vector2(41,0),SKY,1.6,true)
	if age<lead*.73:
		for j in 3:
			var p:=at-Vector2(0,8+fposmod(age*42+j*9.,27.))
			draw_polyline(PackedVector2Array([p+Vector2(-7,4),p,p+Vector2(7,4)]),Color(SKY,1.-(at.y-p.y)/39.),1.6,true)
