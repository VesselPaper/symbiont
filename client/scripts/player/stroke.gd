extends RefCounted
## 白弧和手臂末端的反光共用一条轨迹，出手时沿同一方向推进。
## 以下点以实际世界坐标表示，终点与三段攻击的独立判定宽度一致。
const ARC_SCALE := 1.0
const LINES := {
	"attack_side": [Vector2(5,9),Vector2(84,21),Vector2(82,-43),Vector2(4,-30),12.0],
	"attack_crown": [Vector2(-21,-42),Vector2(-2,-78),Vector2(48,-63),Vector2(51,-10),10.3],
	"attack_high": [Vector2(-21,-42),Vector2(-3,-79),Vector2(46,-65),Vector2(51,-12),9.8],
	"attack_glide": [Vector2(7,7),Vector2(81,17),Vector2(77,-42),Vector2(7,-35),10.7],
	"attack_rise": [Vector2(59,-53),Vector2(47,-17),Vector2(29,9),Vector2(3,6),10.0],
	"attack_thrust": [Vector2(84,-5),Vector2(62,-6),Vector2(41,-7),Vector2(11,-5),7.1],
	"attack_down": [Vector2(51,13),Vector2(60,-23),Vector2(25,-48),Vector2(2,-34),11.0],
	"attack_air": [Vector2(-13,12),Vector2(-18,45),Vector2(30,43),Vector2(24,12),8.2]
}

static func _curve(path: Array, t: float, running: bool) -> Vector2:
	var start: Vector2 = path[0]
	var p := start.bezier_interpolate(path[1],path[2],path[3],t)
	if running:
		p.y += 4.0-0.05*p.x
	return p

static func draw(layers: Array, key: String, phase: float, running: bool) -> void:
	var path: Array = LINES[key]
	var head := 0.82*(1-smoothstep(-1.0,0.0,phase))
	var tail := 1.0-0.59*smoothstep(0.36,0.92,phase)
	if key=="attack_thrust":
		tail = 1.0-0.17*smoothstep(0.50,0.92,phase)
	var points := PackedVector2Array()
	for n in 25:
		points.append(_curve(path,lerpf(head,tail,n/24.0),running))
	for layer in layers:
		layer.position = Vector2.ZERO
		if layer==layers[2]:
			layer.position = Vector2(1.6,-1.9) if key!="attack_air" else Vector2(.4,2)
		layer.rotation = 0
		layer.points = points
	layers[0].width = path[4] * ARC_SCALE * (1.0-0.58*smoothstep(0.37,0.96,phase))

static func reflection(canvas: CanvasItem, key: String, phase: float, running: bool, tip: Vector2, strength: float) -> void:
	var point := .16 if key=="attack_thrust" else lerpf(.59,.24,smoothstep(0,.84,phase))
	var end := _curve(LINES[key],point,running)
	if key=="attack_air":
		end = Vector2(5,34)
	var width := (end-tip).normalized().orthogonal() * ((1.7 if key=="attack_thrust" else 3.7) * ARC_SCALE)
	var middle := tip.lerp(end,.65)
	var side := tip.lerp(end,.21)
	var white := Color(.94,1,1,.80*strength)
	var mist := Color(.76,.90,1,.29*strength)
	var edge := Color(.66,.82,1,.06*strength)
	canvas.draw_polygon(PackedVector2Array([tip,side+width*.34,middle+width,end,middle-width*.67,side-width*.58]),
		PackedColorArray([white,mist,edge,white,mist,edge]))
