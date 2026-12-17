extends RefCounted
## 整个斩痕用一笔三次曲线勾出。每个动作拥有自己的方向、弧度和收尾。
const Rig = preload("res://scripts/player/rig.gd")
const LINES := {
	"attack_side": [Vector2(10,5),Vector2(82,8),Vector2(79,-26),Vector2(4,-15),9.8],
	"attack_rise": [Vector2(9,-48),Vector2(63,-42),Vector2(55,11),Vector2(2,9),10.0],
	"attack_thrust": [Vector2(81,-2),Vector2(58,-6),Vector2(35,-3),Vector2(10,-3),6.3],
	"attack_down": [Vector2(50,13),Vector2(56,-23),Vector2(20,-51),Vector2(-9,-35),10.1],
	"attack_air": [Vector2(-17,24),Vector2(3,68),Vector2(55,33),Vector2(22,-11),10.4]
}

static func draw(layers: Array, key: String, phase: float, running: bool) -> void:
	var path: Array = LINES[key]
	var start: Vector2 = path[0]
	var head := 0.82*(1-smoothstep(-1.0,0.0,phase))
	var tail := 1.0-0.59*smoothstep(0.36,0.92,phase)
	if key=="attack_thrust":
		tail = 1.0-0.17*smoothstep(0.50,0.92,phase)
	var k := lerpf(1.0, Rig.MODEL_MULT, 0.55)
	var y_shift := -8.5 * (Rig.MODEL_MULT - 1.0) * 2.0 if key != "attack_air" else -4.0 * (Rig.MODEL_MULT - 1.0) * 2.0
	var points := PackedVector2Array()
	for n in range(25):
		var t := lerpf(head,tail,n/24.0)
		var p := start.bezier_interpolate(path[1],path[2],path[3],t)
		if running:
			p.y += 4.0-0.05*p.x
		points.append(Vector2(p.x * k, p.y * k + y_shift))
	for layer in layers:
		layer.position = Vector2.ZERO
		layer.rotation = 0
		layer.points = points
	layers[0].width = path[4] * k * (1.0-0.58*smoothstep(0.37,0.96,phase))
