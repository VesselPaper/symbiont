extends Node2D
## 同一段时钟直接驱动警示、汽流高度和受伤区间，暂停时全部冻结。
const Plan = preload("res://scripts/expedition/room_plan.gd")
const Art = preload("res://scripts/expedition/illustrations.gd")
signal splashed(point:Vector2)
var flooded:=false
const PERIOD := 3.15
const WARNING := 1.55
const BURST := 2.21
const STOP := 2.96
var room: Plan
var time := 0.0
var vented := false
var mist: Texture2D

func configure(plan: Plan) -> void:
	room = plan
	mist = Art._light()
	z_index = 3

func step(delta: float, hero, safe: Vector2) -> void:
	if room.hazards.is_empty():
		return
	time += delta
	queue_redraw()
	if hero._is_dead:
		return
	var bounds := Rect2(hero.position - Vector2(6, 12), Vector2(12, 25))
	for hazard in room.hazards:
		if hazard.kind=="steam" and _cold(hazard.box): continue
		var area: Rect2 = hazard.box
		var t := fposmod(time + hazard.phase, PERIOD)
		if hazard.kind == "steam" and t >= BURST and t < BURST + delta and hero.position.distance_to(area.get_center()) < 320:
			GameManager.play_sfx("steam", -10.0, 1.1)
		if not area.intersects(bounds):
			continue
		if hazard.kind == "river":
			splashed.emit(Vector2(hero.position.x,area.position.y))
			GameManager.play_sfx("water_fall",-3.)
			hero.take_damage(1)
			if not hero._is_dead:
				hero.traversal.reset(hero)
				hero.position = safe
				hero.velocity = Vector2.ZERO
				hero._invincible_timer = 0.82
				hero._end_pogo()
			return
		if t >= BURST and t < STOP:
			hero.take_damage(1)

func _draw() -> void:
	if room == null:
		return
	for hazard in room.hazards:
		if hazard.kind == "river":
			_river(hazard.box)
		else:
			_jet(hazard.box, fposmod(time + hazard.phase, PERIOD))

func _cold(box:Rect2)->bool:
	return vented or (flooded and box.position.x<room.size.x*.5)

func _jet(box: Rect2, phase: float) -> void:
	var x := box.position.x
	var floor_y := box.end.y
	var w := box.size.x
	var cold:=_cold(box)
	if cold:phase=0.0
	var hot := phase >= BURST and phase < STOP
	var warning := phase >= WARNING and phase < BURST
	var tint := Color("ffc975") if warning else Color("ff7651") if hot else Color("baaea0")
	draw_rect(Rect2(x - 3, floor_y - 1, w + 6, 9), Color("241920"))
	draw_rect(Rect2(x, floor_y, w, 4), Color("976547"))
	for n in range(7):
		draw_rect(Rect2(x + w * n / 7.0, floor_y - 1, w / 11, 4), tint)
	if cold:
		for i in 12:
			var u:=fposmod(time*1.54+i*.217,1.)
			var point:=Vector2(x+w*fposmod(i*.731,1.)+sin(i*2.)*u*7.,floor_y-sin(u*PI)*(3.+i%5))
			draw_line(point,point+Vector2(1.,1.2),Color("80e6d9",.48*(1.-u)),.92,true)
		return
	if warning or hot:
		draw_rect(box, Color(tint, 0.1 if hot else 0.058))
		var glow := (sin(time * 32) * 0.15 + 0.55) if warning else 0.7
		draw_texture_rect(mist, Rect2(x - 22, floor_y - 37, w + 44, 65), false, Color(tint, glow))
		for side in [x, x + w]:
			draw_line(Vector2(side, floor_y), Vector2(side, box.position.y), Color(tint, glow), 0.9)
	for i in range(25 if hot else 9):
		var u := fposmod(time * (3 if hot else 0.93) + i * 0.307, 1)
		var y := floor_y - u * (box.size.y if hot else 32.0 if warning else 11.0)
		var px := x + w * fposmod(0.516 * i, 0.97) + sin(i + time * 7) * u * 4
		var radius := 5.0 + u * 10 if hot else 3.0 + u * 5
		var alpha := (1.0 - u * 0.68) * (0.83 if hot else 0.43 if warning else 0.18)
		draw_texture_rect(mist, Rect2(px - radius, y - radius * 1.4, radius * 2, radius * 3),
			false, Color(Color("ffefda") if hot else Color("ebebed"), alpha))
	if warning:
		var pos := Vector2(x + w * 0.5, box.position.y - 4)
		draw_line(pos, pos - Vector2(0, 7), tint, 2.2)
		draw_circle(pos + Vector2(0, 3), 1.2, tint)

func _river(box: Rect2) -> void:
	var p := box.position
	var b := box.end
	draw_polygon(PackedVector2Array([p, Vector2(b.x, p.y), b, Vector2(p.x, b.y)]),
		PackedColorArray([Color("348598df"), Color("4a95a6ed"), Color("061422"), Color("051522")]))
	for i in range(3):
		var points := PackedVector2Array()
		for n in range(101):
			var x := n * box.size.x * 0.01
			var d := sin(time * 3 + x * 0.08) * 1.4 + sin(time * 6 - x * 0.14 + i) * 1.1
			points.append(p + Vector2(x, d + i * 3))
		draw_polyline(points, Color(Color("b4fff4"), 0.9 - i * 0.28), 1.6, true)
	for item in room.decor:
		if item.kind!="cascade": continue
		for n in 5:
			var t:=fposmod(time*.92+n*.2,1)
			var base:Vector2=item.pos+Vector2(12*t,1+t*11)
			draw_set_transform(base,0,Vector2(1,.13))
			draw_arc(Vector2.ZERO,6+t*54,.1,PI-.15,22,Color(.86,1,1,(1-t)*.42),3.5,true)
			draw_set_transform(Vector2.ZERO)
	for j in range(52):
		var x := fposmod(j * 57.5 + time * (25 + j % 6 * 9), box.size.x - 22)
		var y := fposmod(j * 5.7, 40.0)
		var at := p + Vector2(x, 8 + y + sin(j * 12.0 + time * 6.5))
		draw_line(at, at + Vector2(2 + j % 14, 0), Color("cffbfa4f"), 1.1)
