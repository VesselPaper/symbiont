extends Node2D
## 道具跟随同一组关键帧。剑锋的拖影只保留在出手帧，回收时隐藏。
const Pose = preload("res://scripts/player/poses.gd")
const K := 28.0 / 270.0
var clip := ""
var frame := -1
var armed := false

func pose(action: String, index: int, equipped: bool) -> void:
	if clip == action and frame == index and armed == equipped:
		return
	clip = action
	frame = index
	armed = equipped
	queue_redraw()

func _draw() -> void:
	var point := Pose.grip(clip,frame)
	if point == Vector3.ZERO:
		if armed and clip not in ["walk","idle"] and not clip.begins_with("attack") and not (clip=="jump_start" and frame==0 or clip=="jump_land" and frame==3 or clip=="hurt" and frame in [0,7]):
			draw_set_transform(Vector2(-5.1,-2.9),1.15,Vector2.ONE*K)
			_handle()
		return
	var first := Vector2(point.x,point.y)*K
	var strike := 2 if clip=="attack_air" else 3
	if frame == strike:
		var prev := Pose.grip(clip,frame-1)
		var start := Vector2(prev.x,prev.y)*K
		for k in [0.28,0.56,0.8]:
			draw_set_transform(start.lerp(first,k),lerp_angle(prev.z,point.z,k),Vector2.ONE*K)
			draw_colored_polygon([Vector2(17,-13),Vector2(Pose.REACH,0),Vector2(18,11)],Color(0.74,0.96,1,0.09+0.18*k))
	draw_set_transform(first,point.z,Vector2.ONE*K)
	_handle()
	draw_colored_polygon([Vector2(20,-13),Vector2(241,-9),Vector2(Pose.REACH,0),Vector2(239,11),Vector2(20,12)],Color("92b4cf"))
	draw_colored_polygon([Vector2(20,-10),Vector2(241,-8),Vector2(Pose.REACH,0),Vector2(27,1)],Color("f4fffa"))
	draw_line(Vector2(27,2),Vector2(259,1),Color("c8fafa"),3,true)

func _handle() -> void:
	draw_line(Vector2(-36,0),Vector2(23,0),Color("474150"),12,true)
	draw_line(Vector2(-36,0),Vector2(23,0),Color("928783"),6,true)
	draw_line(Vector2(19,-27),Vector2(19,27),Color("b89e7f"),10,true)
	draw_circle(Vector2(-36,0),9,Color("756e77"))
	draw_circle(Vector2(19,0),6,Color("e5ffff"))
