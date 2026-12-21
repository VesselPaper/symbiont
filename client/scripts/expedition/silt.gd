extends Node2D
## 足音和落点碎屑共用实测的承重面。粒子有独立初速度和碰地消散，停下后不再派发绘制。
var room
var player
var pieces:Array[Dictionary]=[]
var rings:Array[Dictionary]=[]
var dice:=RandomNumberGenerator.new()
const MAX_CHIPS:=78

func attach(plan,hero)->void:
	room=plan
	player=hero
	dice.seed=hash(plan.id)
	z_index=6
	hero.ground_voice=material_at
	hero.foot_on_stone.connect(_step)
	set_process(false)

func material_at(p:Vector2)->String:
	for s in room.surfaces:
		var r:Rect2=s.box
		if absf(p.y-r.position.y)>4. or p.x<r.position.x-1. or p.x>r.end.x+1.:continue
		if s.type=="plank":return "wood"
		if room.id=="pool" or (room.id=="well" and p.x<265):return "wet"
		if room.region=="engine" or room.id=="smithy":return "iron"
		if room.region=="mine":return "crystal"
		return ""
	return "iron" if room.id=="cistern" else ""

func _step(at:Vector2,force:float)->void:
	if not is_inside_tree() or player._input_locked:return
	var kind:=material_at(at)
	if kind=="" and force<=.9:return
	if kind=="wet" and rings.size()<5:rings.append({"at":at,"life":.49})
	var count:=4 if force<=.91 else 10
	if Settings.reduced_motion:count=2
	var base:Color={"wood":Color("dfab60"),"wet":Color("9ae4ef"),"crystal":Color("6cdee8"),"iron":Color("f9b15b")}.get(kind,Color("c4aa87"))
	var drift:float=clampf(-player.velocity.x*.25,-37.,37.)
	for i in count:
		var v:=Vector2(dice.randf_range(-36,36)+drift,dice.randf_range(-37,-9)*force)
		_chip(at,v,base.lightened(dice.randf_range(.0,.29)),kind,.35)
	set_process(true)

func splash(at:Vector2)->void:
	for i in (11 if Settings.reduced_motion else 32):
		var v:=Vector2(dice.randf_range(-76,76),dice.randf_range(-141,-34))
		_chip(at+Vector2(dice.randf_range(-6,6),0),v,Color("acefeb"),"wet",.81)
	rings.append({"at":at,"life":.49})
	set_process(true)

func _chip(at:Vector2,v:Vector2,color:Color,kind:String,span:float)->void:
	if pieces.size()>=MAX_CHIPS:return
	pieces.append({"p":at,"v":v,"floor":at.y+3.,"t":0.,"span":span*dice.randf_range(.72,1.12),
		"dye":color,"len":dice.randf_range(.85,2.44) if kind!="wood" else dice.randf_range(1.21,4.2),"kind":kind})

func _process(dt:float)->void:
	for i in range(pieces.size()-1,-1,-1):
		var d:=pieces[i]
		d.t+=dt
		d.v.y+=315.*dt
		d.p+=d.v*dt
		if d.t>d.span or d.p.y>d.floor:pieces.remove_at(i)
	for i in range(rings.size()-1,-1,-1):
		rings[i].life-=dt
		if rings[i].life<=0:rings.remove_at(i)
	queue_redraw()
	if pieces.is_empty() and rings.is_empty():set_process(false)

func _draw()->void:
	for d in pieces:
		var dir:Vector2=d.v.normalized()
		if d.kind=="wood":dir=dir.rotated(d.t*14.)
		var fade:float=1.-smoothstep(.08,1.,d.t/d.span)
		draw_line(d.p,d.p+dir*d.len,Color(d.dye,fade*.82),.84,true)
	for r in rings:
		var a:float=r.life/.49
		draw_set_transform(r.at,0,Vector2(1.,.2))
		draw_arc(Vector2.ZERO,3.+(1.-a)*20.,0.,TAU,25,Color("aadcf0",a*.57),1.8,true)
	draw_set_transform(Vector2.ZERO)
