extends RefCounted
## 白弧和手臂末端的反光共用一条轨迹，出手时沿同一方向推进。
## 主角整帧放大后斩痕跟着放大，只取 1.5 倍里的 1.275 倍，免得比手还长。
const MODEL_MULT := 1.5
const ARC_SCALE := 1.0 + (MODEL_MULT - 1.0) * 0.55
const ARC_LIFT := -8.5 * (MODEL_MULT - 1.0) * 2.0
const AIR_LIFT := -4.0 * (MODEL_MULT - 1.0) * 2.0
const LINES := {
	"attack_side": [Vector2(10,5),Vector2(82,8),Vector2(79,-26),Vector2(4,-15),13.0],
	"attack_rise": [Vector2(9,-48),Vector2(63,-42),Vector2(55,11),Vector2(2,9),13.2],
	"attack_thrust": [Vector2(81,-2),Vector2(58,-6),Vector2(35,-3),Vector2(10,-3),8.4],
	"attack_down": [Vector2(50,13),Vector2(56,-23),Vector2(20,-51),Vector2(-9,-35),13.2],
	"attack_air": [Vector2(-17,24),Vector2(3,68),Vector2(55,33),Vector2(22,-11),13.6]
}

static func _curve(path: Array, t: float, running: bool) -> Vector2:
	var start: Vector2 = path[0]
	var p := start.bezier_interpolate(path[1],path[2],path[3],t)
	if running:
		p.y += 4.0-0.05*p.x
	return p

static func _place(p: Vector2, key: String) -> Vector2:
	var y_shift := AIR_LIFT if key == "attack_air" else ARC_LIFT
	return Vector2(p.x * ARC_SCALE, p.y * ARC_SCALE + y_shift)

static func draw(layers: Array, key: String, phase: float, running: bool) -> void:
	var path: Array = LINES[key]
	var head := 0.82*(1-smoothstep(-1.0,0.0,phase))
	var tail := 1.0-0.59*smoothstep(0.36,0.92,phase)
	if key=="attack_thrust":
		tail = 1.0-0.17*smoothstep(0.50,0.92,phase)
	var points := PackedVector2Array()
	for n in 25:
		points.append(_place(_curve(path,lerpf(head,tail,n/24.0),running), key))
	for layer in layers:
		layer.position = Vector2.ZERO
		layer.rotation = 0
		layer.points = points
	layers[0].width = path[4] * ARC_SCALE * (1.0-0.58*smoothstep(0.37,0.96,phase))

static func reflection(canvas: CanvasItem, key: String, phase: float, running: bool, tip: Vector2, strength: float) -> void:
	var point := .16 if key=="attack_thrust" else lerpf(.59,.24,smoothstep(0,.84,phase))
	var end := _place(_curve(LINES[key],point,running), key)
	var width := (end-tip).normalized().orthogonal() * ((1.7 if key=="attack_thrust" else 3.7) * ARC_SCALE)
	var middle := tip.lerp(end,.65)
	var side := tip.lerp(end,.21)
	var white := Color(.94,1,1,.80*strength)
	var mist := Color(.76,.90,1,.29*strength)
	var edge := Color(.66,.82,1,.06*strength)
	canvas.draw_polygon(PackedVector2Array([tip,side+width*.34,middle+width,end,middle-width*.67,side-width*.58]),
		PackedColorArray([white,mist,edge,white,mist,edge]))
