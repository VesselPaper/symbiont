extends Node2D
## 一次性绘制地层。地层外轮廓和碰撞均来自 RoomPlan，薄台支持向下穿过。
const Plan = preload("res://scripts/expedition/room_plan.gd")
# 岩层、切面、表土、亮边。碰撞面始终在亮边上。
const INKS := {
	"moss": ["111e2b","203a41","497858","b6d67b"],
	"karst": ["171a2c","353649","766860","e6cd9b"],
	"village": ["101727","263348","485c76","a9c4d2"],
	"mine": ["191932","333159","535486","88e0dc"],
	"engine": ["211726","44273a","94503c","f7b769"],
}
var room: Plan
var rng := RandomNumberGenerator.new()

func build(plan: Plan) -> void:
	room = plan
	for surface in plan.surfaces:
		var box: Rect2 = surface.box
		var body := StaticBody2D.new()
		var shape := RectangleShape2D.new()
		shape.size = box.size
		var hit := CollisionShape2D.new()
		hit.shape = shape
		hit.one_way_collision = surface.type != "rock"
		hit.one_way_collision_margin = 3.0
		body.position = box.get_center()
		body.collision_mask = 0
		if hit.one_way_collision:
			body.add_to_group("thin_floor")
		body.add_child(hit)
		add_child(body)
	queue_redraw()

func _draw() -> void:
	if room == null:
		return
	rng.seed = hash(room.id)
	for surface in room.surfaces:
		if surface.type == "rock":
			_bedrock(surface.box)
	for surface in room.surfaces:
		if surface.type == "plank":
			_wood(surface.box)
		else:
			_lip(surface.box, surface.type == "rock")

func _bedrock(box: Rect2) -> void:
	var ink: Array = INKS[room.region]
	draw_rect(box, Color(ink[0]))
	var x := box.position.x
	while x < box.end.x:
		var w := minf(rng.randf_range(31, 78), box.end.x - x)
		var y := box.position.y
		var tip := Vector2(x + w * rng.randf_range(0.18, 0.84), y + minf(box.size.y, rng.randf_range(17, 52)))
		draw_colored_polygon([Vector2(x,y),Vector2(x+w,y),tip], Color(ink[1]))
		if box.size.y > 31 and rng.randf() < 0.52:
			var bottom := box.end.y
			draw_colored_polygon([Vector2(x,bottom-1),Vector2(x+w,bottom-1),Vector2(x+w*0.31,bottom+rng.randf_range(4,21))],Color(ink[0]))
		x += w

func _lip(box: Rect2, solid: bool) -> void:
	var ink: Array = INKS[room.region]
	var x := box.position.x
	var y := box.position.y
	var moss := room.region == "moss"
	if not solid:
		draw_rect(Rect2(x,y,box.size.x,9), Color(ink[0]))
	var previous := 6.0
	while x < box.end.x:
		var w := minf(box.end.x-x, rng.randf_range(16,36))
		var d := rng.randf_range(4,10) if solid else rng.randf_range(3,6)
		var peak := Vector2(x+w*0.42,y+d+rng.randf_range(1,6))
		draw_colored_polygon([Vector2(x,y),Vector2(x+w,y),Vector2(x+w,y+d),peak,Vector2(x,y+previous)],Color(ink[2]))
		draw_colored_polygon([Vector2(x,y),Vector2(x+w,y),Vector2(x+w,y+1.5),Vector2(x+w*0.26,y+rng.randf_range(2,3.6)),Vector2(x,y+1.5)],Color(ink[3]))
		if moss and w > 15 and rng.randf() < 0.45:
			draw_colored_polygon([Vector2(x+1,y+1),Vector2(x-2,y-5),Vector2(x+3,y-2),Vector2(x+6,y-7),Vector2(x+5,y+1)],Color(ink[3]))
			draw_line(peak-Vector2(0,2),peak+Vector2(-1,rng.randf_range(3,13)),Color(ink[2]),1.4,true)
		previous = d
		x += w

func _wood(box: Rect2) -> void:
	var width := box.size.x
	var parts := maxi(1, ceili(width/20))
	var step := width / parts
	var y := box.position.y
	draw_rect(Rect2(box.position,Vector2(width,9)),Color("241e30"))
	for i in range(parts):
		var x := box.position.x+i*step
		draw_rect(Rect2(x,y,step-1, rng.randf_range(4,8)),Color("915549"))
		draw_line(Vector2(x,y+1),Vector2(x+step-1,y+1),Color("e4ac74"),2.0)
	for n in [0.1, 0.9]:
		var foot := box.position + Vector2(width * n, 0)
		draw_line(foot,foot-Vector2(0,180),Color("17162288"),1.25)
