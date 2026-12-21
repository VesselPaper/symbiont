extends RefCounted
## 反空从抬头开始便不再跟人。扇面、武器轨迹与伤害共用半径和夹角。
const Ember = preload("res://scripts/expedition/ember_art.gd")
const RANGE := {"skeleton":94., "crab":81., "ram":128., "warden":161.}
const ARC := {"skeleton":.65, "crab":.78, "ram":.73, "warden":.59}

static func watching(foe, gap:Vector2) -> bool:
	if not RANGE.has(foe.kind) or foe.high_cooldown>0: return false
	if not foe.is_on_floor() or foe.hero.is_on_floor(): return false
	# 跃过头顶和站在楼上不会引出反空。真正的下劈命中后才短暂警戒。
	if foe.recent_dive <= 0. and not foe.hero._pogo_active: return false
	if gap.y >= (-34 if foe.boss else -24) or gap.y < -RANGE[foe.kind] - 12.: return false
	return absf(gap.x) < (74. if foe.boss else 46.)

static func can_start(foe, gap:Vector2) -> bool:
	if foe.state not in ["patrol","track"] or foe.cooldown>0: return false
	if foe.overhead_time < (.18 if foe.recent_dive>0. else .31): return false
	if not watching(foe,gap): return false
	var ray:=PhysicsRayQueryParameters2D.create(foe.global_position,foe.hero.global_position,1)
	return foe.get_world_2d().direct_space_state.intersect_ray(ray).is_empty()

static func within(foe, delta:Vector2, padding:=8.) -> bool:
	var n:Vector2=Vector2.UP.rotated(foe.direction*.23)
	return delta.length()<=RANGE[foe.kind]+padding and delta.dot(n)>0 and absf(delta.cross(n))<delta.dot(n)*tan(ARC[foe.kind])+padding

static func draw(foe) -> void:
	var charging:bool=foe.state=="high_ready"
	var radius:float=RANGE[foe.kind]
	var half:float=ARC[foe.kind]
	var heading:float=-PI*.5+foe.direction*.23
	var u:float=clampf(1.-foe.timer/foe.duration,0.,1.)
	var color:Color=foe.SIGNAL if foe.boss else foe.AMBER
	if charging:
		var arc:=PackedVector2Array([Vector2.ZERO])
		for i in 25:
			arc.append(Vector2.from_angle(heading+half*(i/12.-1.))*radius)
		foe.draw_colored_polygon(arc,Color(color,.035+.1*u))
		foe.draw_arc(Vector2.ZERO,radius,heading-half,heading+half,28,Color(color,.42),1.,true)
		for side in [-1,1]:
			var tip:=Vector2.from_angle(heading+side*half)*radius
			foe.draw_line(tip*.21,tip,Color(color,.53),1.,true)
			foe.draw_line(tip*.21,tip*(.21+.79*u),color,1.6,true)
		foe.draw_arc(Vector2.ZERO,radius*(.18+.82*u),heading-half,heading+half,28,color,1.75,true)
	else:
		var power:=1.-smoothstep(.65,1.,u)
		foe.draw_set_transform(Vector2.ZERO,heading)
		Ember.cel(foe,3,int(u*4),Rect2(-radius*.17,-radius*.71,radius*1.36,radius*1.42),Color(1.,1.,1.,power))
		foe.draw_set_transform(Vector2.ZERO,0.)
		for i in 7:
			var v:=Vector2.from_angle(heading+half*(i-3)/3.)*radius
			var head:=v*minf(1.,.49+u*1.76)
			foe.draw_line(head-v*(.38*(1.-u)),head,Color(color,power),1.2,true)
