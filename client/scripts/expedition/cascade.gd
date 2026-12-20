extends Node2D
## 水从实际岩顶流到河面。越近水面速度越快，溅上来的水珠沿抛物线回落。
const Art=preload("res://scripts/expedition/illustrations.gd")
var h := 0.0
var breadth := 0.0
var clock := 0.0
var veil: Texture2D
var player: Node2D
var weight := 0.0

func place(plan, foot: Vector2, width: float) -> void:
	position=foot
	breadth=width*14
	h=foot.y
	for slab in plan.surfaces:
		var r:Rect2=slab.box
		if slab.type=="rock" and r.position.x<=foot.x and foot.x<r.end.x and r.end.y<foot.y:
			h=minf(h,foot.y-r.end.y+5)
	clock=foot.x*.07
	veil=Art._light()
	player=get_tree().get_first_node_in_group("player")
	Art.halo(self,Vector2(0,-3),Vector2(130,51)*width,Color("a9e4f15a"))

func _process(dt:float) -> void:
	clock+=dt
	var camera:=get_viewport().get_camera_2d()
	if camera and absf(camera.get_screen_center_position().x-position.x)>get_viewport_rect().size.x/(2*camera.zoom.x)+120: return
	if is_instance_valid(player):
		var near_player:=player.global_position.distance_squared_to(global_position)<950
		weight=move_toward(weight,1.0 if near_player else 0.0,dt*4.0)
	queue_redraw()

func _draw() -> void:
	if not veil: return
	for i in 13:
		var path:=PackedVector2Array()
		var x:=(i-6)*breadth/6.0
		for n in 19:
			var t:=n/18.0
			var dx:=sin(i*12.5+clock*3.6-t*11)*1.4+sin(clock*2.2-t*7)*1.9
			path.append(Vector2(x*(.59+t*.55)+t*dx,-h*(1-t)))
		draw_polyline(path,Color(Color("87ccdf"),.043+.024*sin(i+clock*3)),breadth*.41,true)
	for i in 53:
		var t:=fposmod(clock*(.53+.06*(i%5))+i*.385,1.0)
		var x:=sin(i*11.357)*breadth*(.43+t*t*.66)+sin(clock*3-t*6)*2*t
		var y:=lerpf(-h,0,t*t)
		draw_line(Vector2(x,y),Vector2(x+.4,y-minf(h+y,5+39*t)),Color(.72,.94,1,(.06+.18*sin(i*5.8)*sin(i*5.8))*t),.5+i%3*.45,true)
	for i in 29:
		var t:=fposmod(clock*(1.4+(i%5)*.13)+i*.3217,1)
		var x:=breadth*sin(i*3.5)+t*(14+4*(i%6))*cos(i*5)
		var y:=-(.54+.5*weight)*(16+i%15)*4*t*(1-t)
		draw_circle(Vector2(x,y),.41+(i%4)*.18,Color(.86,.97,1,.66*(1-t)),true,-1,true)
	for i in 7:
		var t:=fposmod(clock*.72+i*.316,1)
		var center:=Vector2(sin(5.4*i)*(breadth+6*t),-t*(15+3*(i%4)))
		var size:=Vector2(35,28)*(1+t)
		draw_texture_rect(veil,Rect2(center-size*.5,size),false,Color(.65,.9,1,.32*sin(PI*t)))
		draw_arc(Vector2(center.x,1.4),4+t*breadth,PI*1.1,PI*1.89,12,Color(.8,.96,1,.48*(1-t)),.69,true)
