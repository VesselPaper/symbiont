extends Node2D
## 洞壁前沿的岩牙、须根和菌丛。轮廓在进入房间时一次绘制，运动只改变近景的视差。
const Art = preload("res://scripts/expedition/illustrations.gd")
var room
var traveller: CharacterBody2D
var tufts: Array[Vector2] = []
var touched: Array[bool] = []
var tint: Color
var die := RandomNumberGenerator.new()

func prepare(plan, player: CharacterBody2D) -> void:
	room = plan
	traveller = player
	z_index = 7
	tint = Color("88edce") if room.id in ["well","pool","sump"] else Color("ecbc73")
	die.seed = room.id.hash()
	for surface in room.surfaces:
		var b: Rect2 = surface.box
		if surface.type!="rock" or (room.id=="pool" and b.position.y>=805) or b.size.x<115 or b.position.y<1 or b.size.y<40: continue
		var x := b.position.x+die.randf_range(49,104)
		while x<b.end.x-35:
			var at := Vector2(x,b.position.y)
			var valid := true
			for site in room.sites:
				if at.distance_squared_to(site.pos)<2200: valid=false
			if valid:
				tufts.append(at)
				touched.append(false)
			x+=die.randf_range(181,319)
	queue_redraw()

func _process(_dt: float) -> void:
	var camera := get_viewport().get_camera_2d()
	if not camera or not is_instance_valid(traveller): return
	var cx := camera.get_screen_center_position().x
	position.x = clampf((room.size.x*.5-cx)*.025,-17,17)
	if traveller._input_locked: return
	for i in tufts.size():
		var at := tufts[i]+position-Vector2(0,8)
		var d := traveller.position.distance_squared_to(at)
		if d<324 and not touched[i] and absf(traveller.velocity.x)>27:
			touched[i]=true
			Art.sparks(get_parent(),at,tint,7,33)
		elif d>4900:
			touched[i]=false

func _draw() -> void:
	if not room: return
	die.seed=room.id.hash()+321
	for surface in room.surfaces:
		if surface.type!="rock": continue
		var b: Rect2 = surface.box
		if b.size.x<95: continue
		if b.position.y>=0: continue
		var x := b.position.x+16
		while x < b.end.x-28:
			var h := die.randf_range(14,40)
			var w := die.randf_range(28,67)
			var origin := Vector2(x,b.end.y-13)
			if die.randf()<.2: _root(origin)
			if die.randf() < .76:
				_tooth(origin,w,h)
				_tooth(origin+Vector2(w*.62,0),w*.41,h*.51)
			x+=w*die.randf_range(.86,1.7)
	for at in tufts:
		for i in 9:
			var lean := die.randf_range(-12,12)
			var foot := at+Vector2(lean*.53,2.0)
			var tip := foot+Vector2(lean,-die.randf_range(4,17))
			var mid := foot.lerp(tip,.62)-Vector2(lean*.29,1)
			draw_colored_polygon(PackedVector2Array([foot-Vector2(1,0),mid-Vector2(1,0),tip,mid+Vector2(1,0),foot+Vector2(1,0)]),Color("101f23"))
			draw_line(mid,tip,Color(tint,.53),.64,true)
			if i<3:
				draw_circle(tip,1.45,Color(tint,.68))
				draw_circle(tip-Vector2(.4,.55),.65,Color("fcf8d7"))

func _tooth(o: Vector2,w: float,h: float) -> void:
	var a:=o+Vector2(-w*.7,0)
	var b:=o+Vector2(-w*.32,h*.25)
	var c:=o+Vector2(-w*.19,h*.7)
	var d:=o+Vector2(w*die.randf_range(-.07,.19),h)
	var e:=o+Vector2(w*.23,h*.61)
	var f:=o+Vector2(w*.71,0)
	var ink := Color("070e16")
	draw_polygon(PackedVector2Array([a,b,c,d,e,f]),PackedColorArray([Color(ink,0),Color(ink,.51),ink,ink,ink,Color(ink,0)]))
	draw_colored_polygon(PackedVector2Array([d,e,f,o+Vector2(w*.14,h*.47)]),Color("111b23"))
	draw_polyline(PackedVector2Array([f,e,d]),Color("24323a"),.7,true)

func _root(o: Vector2) -> void:
	for i in 3:
		var tip := o+Vector2(i*7,0)
		var pts:=PackedVector2Array([tip])
		for j in die.randi_range(5,12):
			tip+=Vector2(die.randf_range(-2,4),die.randf_range(4,8))
			pts.append(tip)
			if j>3 and die.randf()<.35:
				draw_line(tip,tip+Vector2(-6,8),Color("0a1418"),1.4,true)
		draw_polyline(pts,Color("091115ed"),1.3,true)
		draw_circle(tip,1,Color(tint,.55))
