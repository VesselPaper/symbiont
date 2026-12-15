extends Node2D
## 轻量骨架驱动的主角。以当前身体尺寸绘制，并以脚底为地面基准。
const Rig = preload("res://scripts/player/rig.gd")
const Helmet = preload("res://assets/art/player/retained/idle_1.png")
const Ink := Color("0b1019")
const Lining := Color("403941")
const Face := [Vector2(226,139),Vector2(333,139),Vector2(333,264),Vector2(308,276),
	Vector2(286,277),Vector2(247,270),Vector2(229,259)]
var bones := Rig.new()
var equipped := false
var helmet_visible := true
var uv := PackedVector2Array()
@onready var glow: PointLight2D = $EyeGlow

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for point in Face:
		uv.append(point/Helmet.get_size())
	pose("idle",0,Vector2.ZERO,0,false)

func pose(key: String, phase: float, velocity: Vector2, delta: float, armed: bool) -> void:
	equipped = armed
	bones.sample(key,phase,velocity,delta)
	glow.position = model_to_body(bones.neck+Vector2(26.6,-17).rotated(bones.head_angle))
	queue_redraw()

func model_to_body(point: Vector2) -> Vector2:
	return Rig.OFFSET+point*Rig.SCALE

func helmet_center() -> Vector2:
	return model_to_body(bones.neck+Vector2(1,-63).rotated(bones.head_angle))

func current_sheet() -> String:
	return bones.clip

func _draw() -> void:
	draw_set_transform(Rig.OFFSET,0,Vector2.ONE*Rig.SCALE)
	if equipped and bones.weight < 0.98:
		_back_hilt()
	_limb(bones.back_arm,7.5,Color("10111c"),false)
	_limb(bones.back_leg,12.7,Color("11121c"),true)
	_limb(bones.front_leg,13,Ink,true)
	var neck := bones.neck
	var hip := bones.pelvis
	_shape([neck+Vector2(-21,0),neck+Vector2(24,0),hip+Vector2(20,6),hip+Vector2(7,14),hip+Vector2(-21,6)],Ink)
	var side := neck+Vector2(22,14)
	# 里襟在身后，布缘拐点也随其局部方向旋转，避免向上翻起时多边形自交。
	var wind := bones.wind
	var fall := Vector2(16,93).rotated(wind*0.95)
	var edge := Vector2(fall.y,-fall.x).normalized()
	var hem := side+fall
	var outside := side+edge*11
	_shape([side-edge*27,outside,outside+fall*0.54+edge*6,hem+edge*15,
		hem+edge*7-fall*0.13,hem+edge*5+fall*0.07,hem-edge*4,hem-edge*18-fall*0.08,
		side+fall*0.68-edge*22],Lining)
	_shape([outside-edge*6,outside,outside+fall*0.54+edge*6,hem+edge*15,hem+edge*8-fall*0.12],
		Color("826c60"))
	_limb(bones.front_arm,7.4,Ink,false)
	_cloak()
	_collar()
	if bones.weight > 0.0 and bones.strike>1.0:
		_sweep()
	if helmet_visible:
		var verts := PackedVector2Array()
		for point in Face:
			verts.append(neck+((point-Vector2(275,267))*1.065).rotated(bones.head_angle))
		draw_polygon(verts,PackedColorArray([Color(0.96,1.03,1.04)]),uv,Helmet)
		_steel(neck)
	draw_set_transform(Vector2.ZERO)

func _shape(points: Array, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points),color)

func _back_hilt() -> void:
	# 背负状态只保留站立原画的一小块剪影。出招时隐去，手上不挂武器节点。
	var origin := bones.neck+Vector2(-38,22)
	draw_set_transform(model_to_body(origin),bones.tilt,Vector2.ONE*Rig.SCALE)
	var edge := PackedVector2Array([Vector2(192,223),Vector2(220,223),Vector2(226,263),
		Vector2(225,269),Vector2(240,265),Vector2(245,274),Vector2(231,283),
		Vector2(232,313),Vector2(206,307),Vector2(198,285)])
	var coords := PackedVector2Array()
	var corners := PackedVector2Array()
	for pt in edge:
		coords.append(pt/Helmet.get_size())
		corners.append(pt-Vector2(233,289))
	draw_polygon(corners,PackedColorArray([Color(1.22,1.11,1.0,1-bones.weight)]),coords,Helmet)
	draw_set_transform(Rig.OFFSET,0,Vector2.ONE*Rig.SCALE)

func _limb(chain: Rig.Chain, width: float, color: Color, leg: bool) -> void:
	var a := chain.base
	var b := chain.hinge
	var c := chain.end
	var up := (b-a).normalized().orthogonal()*width
	var low := (c-b).normalized().orthogonal()*width*0.8
	_shape([a+up,b+up*0.8,b-up*0.8,a-up],color)
	draw_circle(b,width*0.8,color)
	if leg:
		_shape([b+low,c+Vector2(1.6,0),c-Vector2(1.6,0),b-low],color)
	else:
		_shape([b+low,c+low*0.8,c-low*0.8,b-low],color)
		draw_circle(c,4.8,color)

func _cloak() -> void:
	# 布料内外两条边共用同一组骨节，开口始终夹在握剑臂和躯干之间。
	var outline := PackedVector2Array()
	var colors := PackedColorArray()
	for i in Rig.SEGMENTS:
		outline.append(bones.spine[i])
		colors.append(Color("58484a").lerp(Color("877363"),float(i)/Rig.SEGMENTS))
	for i in Rig.HEM.size():
		outline.append(bones.fabric(Rig.HEM[i],Rig.TEARS[i]))
		colors.append(Color("9c8369"))
	for i in range(Rig.SEGMENTS-1,-1,-1):
		outline.append(bones.opening[i])
		colors.append(Color("b39a7d"))
	draw_polygon(outline,colors)
	# 每块褶皱跟随同一条布脊，阴面偏冷，受光面带一点灯火色。
	for fold in [[0.01,0.22,0.025,0.94,"332c3d6b"],[0.18,0.49,0.31,0.88,"51424a42"],
			[0.42,0.72,0.46,0.86,"ecd3a837"],[0.67,0.88,0.74,0.89,"593f3e50"],
			[0.88,0.98,0.96,0.81,"f5d2a24a"]]:
		var lower := bones.fabric(fold[0],fold[3])
		var upper := bones.fabric(fold[1],0.11)
		var mid := bones.fabric(fold[2],0.55)
		_shape([lower,upper,mid],Color(fold[4]))
	var trim := PackedVector2Array()
	for i in Rig.HEM.size():
		trim.append(bones.fabric(Rig.HEM[i],Rig.TEARS[i]))
	draw_polyline(trim,Color("513b3fb0"),1.9,true)
	draw_polyline(bones.opening,Color("e4be858c"),1.85,true)

func _collar() -> void:
	var at := bones.neck
	_shape([at+Vector2(-34,-1),at+Vector2(31,-2),at+Vector2(37,12),
		at+Vector2(20,30),at+Vector2(10,25),at+Vector2(-34,17)],Color("624c43"))
	_shape([at+Vector2(-32,1),at+Vector2(31,6),at+Vector2(24,15),at+Vector2(-28,12)],Color("423846"))
	_shape([at+Vector2(-33,13),at+Vector2(12,18),at+Vector2(36,8),at+Vector2(23,26)],Color("ab9070"))
	draw_line(at+Vector2(-26,14),at+Vector2(9,19),Color("d1b590ba"),2.5,true)
	var clasp := at+Vector2(17,19)
	draw_circle(clasp,8.2,Color("45313a"))
	draw_circle(clasp,6.4,Color("cea46c"))
	draw_circle(clasp,4.4,Color("48444b"))
	draw_circle(clasp,2.6,Color("a3ebf3"))

func _steel(neck: Vector2) -> void:
	# 头盔的铆钉、磨亮的折边和眼光都在头骨空间。
	draw_set_transform(model_to_body(neck),bones.head_angle,Vector2.ONE*Rig.SCALE*1.065)
	_shape([Vector2(-45,-44),Vector2(-1,-39),Vector2(-1,-4),Vector2(-45,-7)],Color("19304439"))
	draw_polyline(PackedVector2Array([Vector2(-45,-11),Vector2(-2,-7),Vector2(8,-5)]),Color("bda281bd"),2.3,true)
	draw_polyline(PackedVector2Array([Vector2(-44,-42),Vector2(-1,-37),Vector2(20,-50),Vector2(44,-39)]),Color("e2eeeb8c"),2.0,true)
	for x in [-39,-10]:
		draw_circle(Vector2(x,-17),2.6,Color("413946"))
		draw_circle(Vector2(x,-18),1.7,Color("d6b288"))
	draw_line(Vector2(-35,-25),Vector2(-28,-35),Color("c4d2dd70"),1.4,true)
	draw_line(Vector2(-30,-24),Vector2(-26,-30),Color("c4d2dd54"),1.0,true)
	draw_circle(Vector2(25,-16),11.5,Color("26baff24"))
	draw_circle(Vector2(25,-16),7.6,Color("42ecff4d"))
	draw_circle(Vector2(25,-17),3.8,Color("daffff"))

func _sweep() -> void:
	# 动作残影连接出手处和弧面，前后只出现很短一瞬。
	var origin := bones.front_arm.end
	var air := bones.clip=="attack_air"
	var t := bones.strike-(2.0 if air else 3.0)
	var strength := smoothstep(-0.72,0,t)*(1.0-smoothstep(0.16,0.82,t))
	if strength < 0.01 or (air and bones.age>0.18):
		return
	var end := Vector2(338,-22)
	var bend := Vector2(197,3)
	match bones.clip:
		"attack_rise":
			end = Vector2(236,-202)
			bend = Vector2(210,-92)
		"attack_thrust":
			end = Vector2(449,7)
			bend = Vector2(220,10)
		"attack_down":
			end = Vector2(330,84)
			bend = Vector2(195,27)
		"attack_air":
			end = Vector2(54,324)
			bend = Vector2(104,147)
	var wing := (end-origin).normalized().orthogonal()
	for i in 8:
		var u := float(i)/8.0
		var v := (i+1.0)/8.0
		var a := origin.bezier_interpolate(bend,bend,end,u)
		var b := origin.bezier_interpolate(bend,bend,end,v)
		var wa := wing*sin(PI*u)*17
		var wb := wing*sin(PI*v)*17
		var tint := Color(0.88,0.98,1,strength*(0.55-0.36*u))
		if i==0:
			_shape([a,b+wb,b-wb],tint)
		elif i==7:
			_shape([a+wa,b,a-wa],tint)
		else:
			_shape([a+wa,b+wb,b-wb,a-wa],tint)
