extends Node2D
## 静态铜版。底色为能通行的岩腔，洞顶、地面和悬台取自关卡的碰撞几何。
const Survey=preload("res://scripts/expedition/survey.gd")
const Atlas=preload("res://scripts/expedition/atlas.gd")
const S=Survey.S
const PEN=Color("1a2025")
const CHALK=Color("f4d59e")
var map:Survey
var book
var dry:=RandomNumberGenerator.new()

func _draw()->void:
	if not map:return
	dry.seed=56088
	for link in map.links:_bore(link)
	for id in map.plans:
		draw_set_transform(Survey.ORIGIN[id])
		_chamber(map.plans[id],Atlas.tone(id))
	draw_set_transform(Vector2.ZERO)
	for link in map.links:
		var route:PackedVector2Array=link.path
		var color:=Color("f4cb86") if link.lock.is_empty() else Color("ff8a59")
		var distance:=0.
		for i in range(1,route.size()):
			var delta:=route[i]-route[i-1]
			if delta.length()<=.01:continue
			var k:=5.6-distance
			while k<delta.length():
				draw_circle(route[i-1]+delta.normalized()*k,.64,Color(color,.8),true,-1,true)
				k+=5.6
			distance=fposmod(distance+delta.length(),5.6)

func _bore(link:Dictionary)->void:
	var points:PackedVector2Array=link.path
	var full:bool=not link.stub and link.lock.is_empty()
	var wash:=Color("95836d") if full else Color("625552")
	# 铜版里断续的小径和岩腔等深线分两层，让狭长隧道退到主地形之后。
	draw_polyline(points,Color(wash,.08),11.,true)
	draw_polyline(points,Color(wash,.22),5.1,true)
	for side in [-1.,1.]:
		var prev:Vector2=points[0]
		for i in range(1,points.size()):
			var norm:Vector2=points[i].direction_to(points[i-1]).orthogonal()*side
			var pt:Vector2=points[i]+norm*dry.randf_range(2.2,4.8)
			if i>1 and dry.randf()>.16:draw_line(prev,pt,Color(wash,dry.randf_range(.26,.81)),.55,true)
			if i%3==1:draw_line(pt,pt+norm*2.9,Color(wash,.48),.44,true)
			prev=pt

func _chamber(plan,tone:Color)->void:
	var roof:=PackedVector2Array()
	var floor_line:=PackedVector2Array()
	var thickness:float=plan.size.x
	var base:=Color("08171e")
	var lamp:=tone.lerp(base,.59 if book.room==plan.id else .75)
	var rim:=tone.lerp(CHALK,.38)
	# 靠边 36 单位为竖墙。边缘出口另由相邻隧道的端点标记。
	var rocks:Array[Rect2]=[]
	var floating:Array[Rect2]=[]
	var steps:Array[Rect2]=[]
	for slab in plan.surfaces:
		var box:Rect2=slab.box
		if slab.type!="rock":
			steps.append(box)
		elif box.size.x<=68 and (box.position.x<1 or box.end.x>=thickness):continue
		elif box.position.y>0. and box.end.y<plan.size.y:
			floating.append(box)
		else:rocks.append(box)
	var gap:=maxf(1.,thickness/40.)
	var knots:=[36.,thickness-36.]
	for r in rocks:
		if r.position.x>36. and r.position.x<thickness-36:knots.append(r.position.x)
		if r.end.x>36. and r.end.x<thickness-36:knots.append(r.end.x)
	for i in range(1,41):
		var x:float=i*gap
		if x>36 and x<thickness-36:knots.append(x)
	knots.sort()
	var prev:=-10.
	for x in knots:
		if x-prev<1.:continue
		prev=x
		for sign_x in [-1.,1.]:
			var top:=24.
			var bottom:float=plan.size.y-12.
			for r in rocks:
				if x+sign_x*.05<r.position.x or x+sign_x*.05>=r.end.x:continue
				if r.position.y<=0:top=maxf(top,r.end.y)
				else:bottom=minf(bottom,r.position.y)
			top=minf(top,bottom-69)
			# 只侵蚀洞顶和岩底的笔触，踩踏面的高度始终取碰撞坐标。
			var xx:float=x*S+sign_x*.036
			top+=dry.randf_range(-26.,23.) if sign_x>0 else dry.randf_range(-12.,10.)
			var ceiling:=Vector2(xx,top*S)
			var ground:=Vector2(xx,bottom*S)
			roof.append(ceiling)
			floor_line.append(ground)
			if sign_x>0:
				var edge:=Vector2(-.7,dry.randf_range(1.7,6.6))
				draw_line(ceiling-edge,ceiling,Color(rim,.29),.4,true)
				draw_line(ground+edge,ground,Color(rim,.43),.42,true)
				if dry.randf()<.47:draw_circle(ground+edge*1.48,.33,Color(rim,.5))
	# 岩壁内填洗色，用纵向抖动的蚀刻线保留羊皮纸纹。
	var shape:=roof.duplicate()
	var rev:=floor_line.duplicate()
	rev.reverse()
	shape.append_array(rev)
	var colors:=PackedColorArray()
	for k in shape.size():
		var shadow:=clampf(1.-shape[k].y/(plan.size.y*S),.0,1.)
		colors.append(lamp.lerp(base,shadow*.48+dry.randf_range(.0,.072)))
	draw_polygon(shape,colors)
	shape.append(shape[0])
	draw_polyline(shape,Color(tone,.85),.72,true)
	draw_polyline(floor_line,rim,1.16,true)
	var outer:=PackedVector2Array()
	for i in range(0,roof.size(),2):
		var t:Vector2=roof[i]
		outer.append(t-Vector2(0,dry.randf_range(2.,5.)))
		if dry.randf()<.26:
			var d:=dry.randf_range(1.,4.5)
			draw_colored_polygon(PackedVector2Array([t,t+Vector2(1.1,d),t+Vector2(2.2,0)]),Color(tone,.35))
		var v:=floor_line[i]
		for j in 3:
			var dot:=t.lerp(v,dry.randf_range(.11,.95))
			draw_circle(dot,dry.randf_range(.09,.37),Color(tone,.33))
	draw_polyline(outer,Color(rim,.22),.64,true)
	for block in floating:
		var island:=Rect2(block.position*S,block.size*S)
		draw_rect(island,PEN)
		draw_rect(island,Color(tone,.77),false,.73,true)
		draw_line(island.position,island.position+Vector2(island.size.x,0.),rim,1.06,true)
		for i in range(1,int(island.size.x),4):
			var from:=island.position+Vector2(i,1)
			draw_line(from,from+Vector2(-1.4,minf(3.,island.size.y*.63)),Color(rim,.41),.5,true)
	for step in steps:
		var a:=step.position*S
		var b:=a+Vector2(step.size.x*S,0)
		draw_line(a+Vector2.DOWN,b+Vector2.DOWN,PEN,1.47,true)
		draw_line(a,b,CHALK,1.14,true)
		for pt in [a,b]:draw_line(pt,pt+Vector2.DOWN*2.,CHALK,.59,true)
	for danger in plan.hazards:
		var a:Vector2=danger.box.position*S
		var b:=a+Vector2(danger.box.size.x*S,0)
		if danger.kind=="river":
			draw_line(a,b,Color("7fdcf1"),1.9,true)
			draw_dashed_line(a+Vector2.DOWN*2,b+Vector2.DOWN*2,Color("82eafa"),.65,2.,true,true)
		else:draw_dashed_line(a,b,Color("f77650"),1.26,1.7,true,true)
	for site in plan.sites:
		if site.kind not in ["ore","spire","vine","valve","console","tag","coins","memory","sword","fuse","bell","tonic"]:continue
		if book.has(site.id) or site.kind=="spire":continue
		var p:Vector2=site.pos*S-Vector2(0,2)
		draw_circle(p,1.89,Color("071821"),true,-1,true)
		draw_circle(p,.95,Color("83e8e8") if site.kind=="ore" else CHALK,true,-1,true)
