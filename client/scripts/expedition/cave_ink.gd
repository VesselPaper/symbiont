extends Node2D
## 静态铜版。底色为能通行的岩腔，洞顶、地面和悬台取自关卡的碰撞几何。
const Survey=preload("res://scripts/expedition/survey.gd")
var map:Survey
var book
var dry:=RandomNumberGenerator.new()

func trace_rooms()->void:
	for id in map.plans:
		var chamber:=preload("res://scripts/expedition/chamber.gd").new()
		chamber.setup(map.plans[id],book)
		add_child(chamber)

func _draw()->void:
	if not map:return
	dry.seed=56088
	for link in map.links:_bore(link)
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
