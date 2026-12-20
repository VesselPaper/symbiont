extends Node2D
## 洞口的地板、岩顶和挡板共用标高。只有主动向外走才触发换景。
const Art = preload("res://scripts/expedition/illustrations.gd")
var destination: String
var side: int
var book
var rule: String
var sealed := false
var gate := CollisionShape2D.new()
var glow: Sprite2D
var height: float

func setup(plan, key: String, journal) -> void:
	destination = key
	var link: Dictionary = plan.exits[key]
	book = journal
	rule = link.rule
	side = link.side
	height = plan.THROAT
	position = Vector2(plan.size.x if side == 1 else 0.0,link.pos.y)
	scale.x = -side
	z_index = -2
	var body := StaticBody2D.new()
	body.collision_mask = 0
	add_child(body)
	body.add_child(gate)
	gate.position = Vector2(12,-height/2)
	var rect := RectangleShape2D.new()
	rect.size = Vector2(22,height)
	gate.shape = rect
	glow = Art.halo(self,Vector2(2,-44),Vector2(205,174),Color("83d5d948"))
	renew()

func renew() -> void:
	sealed = not book.lock_reason(rule).is_empty()
	gate.set_deferred("disabled",not sealed)
	glow.visible = not sealed
	queue_redraw()

func crossing(player: CharacterBody2D) -> bool:
	if sealed or absf(player.position.x-position.x)>17:
		return false
	var above := position.y - player.position.y
	return above >= 5 and above < height and Input.get_axis("move_left","move_right") * side > 0.35

func _draw() -> void:
	var dark := Color("04080ce3")
	draw_polygon(PackedVector2Array([Vector2(0,-height),Vector2(91,-height),Vector2(103,0),Vector2(0,0)]),
		PackedColorArray([dark,Color("09161e00"),Color("09161e00"),dark]))
	for i in 3:
		var x := 9.0 + i*17
		var plank := Color("564334") if sealed else Color("405454")
		draw_line(Vector2(x,-height),Vector2(x+2,0),plank,4)
		draw_line(Vector2(x,-height+8),Vector2(x+25,-height+32),plank,4)
		draw_line(Vector2(x+2,-height),Vector2(x+4,-4),Color("bd9a6670"),0.85,true)
	if sealed:
		for i in 7:
			var y := -8.0-i*16
			draw_line(Vector2(0,y),Vector2(30,y-1),Color("422d24"),15)
			draw_line(Vector2(0,y-6),Vector2(30,y-7),Color("986d45"),1.4)
			draw_circle(Vector2(25,y),1.5,Color("cc9e64"))
		for n in [-1,1]:
			draw_line(Vector2(16-n*15,-99),Vector2(16+n*15,-13),Color("231f20"),6)
			draw_line(Vector2(17-n*15,-99),Vector2(17+n*15,-13),Color("a7885c"),1)
	else:
		for i in 6:
			draw_line(Vector2(i*12,-2),Vector2(i*12+7,-3),Color("94d5c6a5"),1.2)
