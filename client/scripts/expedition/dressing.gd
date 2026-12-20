extends Node2D
## 可在关卡图纸上摆放的布景。场景节点跟随镜头的真实位置，远景在 Vista 中独立移动。
const Art = preload("res://scripts/expedition/illustrations.gd")
const Plan = preload("res://scripts/expedition/room_plan.gd")
const Fire = preload("res://scripts/world/campfire.gd")
const TIMBERS = preload("res://assets/art/hollows/timbers.png")
const BASALT = preload("res://assets/art/hollows/basalt.png")
const HEIGHTS := {
	"arch": 104, "house": 151, "workshop": 158, "derrick": 161, "bell": 64,
	"lantern": 74, "bones": 27, "shrub": 42, "ore": 44, "pipe": 56
}

class DoorOverlay extends Node2D:
	var kind := ""
	func _draw() -> void:
		if kind == "smithy":
			# 贴合工坊左下门洞尺寸的敞开铁匠铺大门：顶深底暖，内透柔和锻炉火光。
			var arch := PackedVector2Array([
				Vector2(-15, 0), Vector2(-15, -34), Vector2(-10, -44),
				Vector2(0, -48), Vector2(10, -44), Vector2(15, -34), Vector2(15, 0)
			])
			draw_colored_polygon(arch, Color("2e1b12"))
			draw_polygon(
				PackedVector2Array([Vector2(-13, -34), Vector2(13, -34), Vector2(13, 0), Vector2(-13, 0)]),
				PackedColorArray([Color("8c451c"), Color("8c451c"), Color("f0a34c"), Color("f0a34c")])
			)
			# 向左敞开的深色铁箍木门扇
			var leaf := PackedVector2Array([
				Vector2(-15, -43), Vector2(-29, -38), Vector2(-29, -1), Vector2(-15, 0)
			])
			draw_colored_polygon(leaf, Color("4b3324"))
			draw_polyline(leaf, Color("1a110c"), 1.6, true)
			draw_line(Vector2(-28, -28), Vector2(-16, -30), Color("8f765a"), 1.8)
			draw_line(Vector2(-28, -12), Vector2(-16, -13), Color("8f765a"), 1.8)
			draw_polyline(arch, Color("c9ad82"), 1.8, true)
			draw_polygon(
				PackedVector2Array([Vector2(-15, 0), Vector2(15, 0), Vector2(36, 9), Vector2(-36, 9)]),
				PackedColorArray([Color("ffa84c5e"), Color("ffa84c5e"), Color("ffa84c00"), Color("ffa84c00")])
			)
		elif kind == "shed":
			# 贴合简陋石木棚正面拱门的敞开木门洞及门口短铁轨。
			var frame := PackedVector2Array([
				Vector2(-15, 0), Vector2(-15, -32), Vector2(-10, -41),
				Vector2(0, -45), Vector2(10, -41), Vector2(15, -32), Vector2(15, 0)
			])
			draw_colored_polygon(frame, Color("231c18"))
			draw_polygon(
				PackedVector2Array([Vector2(-13, -32), Vector2(13, -32), Vector2(13, 0), Vector2(-13, 0)]),
				PackedColorArray([Color("59432f"), Color("59432f"), Color("cfa063"), Color("cfa063")])
			)
			# 向右敞开的旧木门扇
			var open_leaf := PackedVector2Array([
				Vector2(15, -40), Vector2(29, -35), Vector2(29, -1), Vector2(15, 0)
			])
			draw_colored_polygon(open_leaf, Color("6e553e"))
			draw_polyline(open_leaf, Color("231912"), 1.6, true)
			draw_line(Vector2(17, -33), Vector2(27, -10), Color("4a3726"), 1.6)
			draw_polyline(frame, Color("baa383"), 1.6, true)
			draw_polygon(
				PackedVector2Array([Vector2(-15, 0), Vector2(15, 0), Vector2(30, 8), Vector2(-30, 8)]),
				PackedColorArray([Color("eab8744a"), Color("eab8744a"), Color("eab87400"), Color("eab87400")])
			)
			# 门口露出的短铁轨
			draw_line(Vector2(-26, 2), Vector2(26, 2), Color("3c3340"), 3.0)
			draw_line(Vector2(-24, 1), Vector2(24, 1), Color("cbb89f"), 1.0)

var wheels: Array[Sprite2D] = []
var lamps: Array[Sprite2D] = []
var cart_open_lights: Array[Sprite2D] = []
var current := 0.0
var room: Plan
var book

func arrange(plan: Plan, journal = null) -> void:
	room = plan
	book = journal
	z_index = -5
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	for prop in plan.decor:
		_add_prop(prop.kind, prop.pos, prop.scale)
	# 昏暗区域栖息的零星小物轮廓，留出交互点附近的轮廓空间。
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(plan.id)
	for surface in plan.surfaces:
		var box: Rect2 = surface.box
		if surface.type != "rock" or box.position.y < 50:
			continue
		var x := box.position.x + rng.randf_range(18, 76)
		while x < box.end.x - 12:
			var p := Vector2(x, box.position.y)
			var blank := box.size.x>=92 and x>58 and x<room.size.x-58 and box.position.y<room.size.y-82
			for item in plan.decor:
				if p.distance_squared_to(item.pos)<2650.0:
					blank=false
			for slab in plan.surfaces:
				if slab.type=="rock" and slab.box.has_point(p-Vector2(0,5)):
					blank=false
			for site in plan.sites:
				if p.distance_to(site.pos) < 55:
					blank = false
					break
			if blank:
				match plan.region:
					"moss": _add_prop("shrub", p, rng.randf_range(0.23, 0.39))
					"karst": _add_prop("bones", p, rng.randf_range(0.2, 0.48))
					"mine": _add_prop("ore", p, rng.randf_range(0.23, 0.42))
			x += rng.randf_range(145, 295)
	renew()

func renew() -> void:
	var unlocked := _cart_unlocked()
	for glow in cart_open_lights:
		if is_instance_valid(glow):
			glow.visible = unlocked
	queue_redraw()

func _cart_unlocked() -> bool:
	return book != null and book.has("regulator")

func _add_door_overlay(kind: String, point: Vector2) -> void:
	var ov := DoorOverlay.new()
	ov.kind = kind
	ov.position = point
	ov.z_index = 2
	add_child(ov)

func _add_prop(key: String, point: Vector2, s: float) -> void:
	if key == "wheel":
		var spoke := Art.figure(self, "wheel", 87 * s, point)
		spoke.offset.y = 0
		spoke.modulate = Color("8d87a2cc")
		wheels.append(spoke)
	elif key == "arrows":
		Art.grounded_figure(self, "arrows", 43 * s, point).modulate = Color("ddd4c0")
	elif key == "ruins":
		Art.figure(self, "arch", 81, point + Vector2(-18, 36)).modulate = Color("969b92")
		_add_prop("shrub", point, 0.55)
	elif key == "cascade":
		var fall:=preload("res://scripts/expedition/cascade.gd").new()
		add_child(fall)
		fall.place(room,point,s)
	elif key == "house_far" or key == "workshop_far":
		var base_key := "house" if key == "house_far" else "workshop"
		var bg_house := Art.figure(self, base_key, float(HEIGHTS[base_key]) * s, point + Vector2(0, 6))
		bg_house.z_index = -3
		bg_house.modulate = Color("3a465c")
	elif key == "house_mid":
		var mid_house := Art.figure(self, "house", float(HEIGHTS["house"]) * s, point + Vector2(0, 3))
		mid_house.z_index = -2
		mid_house.modulate = Color("5e6b80")
		Art.halo(self, point + Vector2(12, -84) * s, Vector2(44, 52) * s, Color("ffbc6726"))
	elif key == "smithy_ext":
		# 机械师铁匠铺外景：较暗色背景房屋更鲜亮温暖，前景节点叠加敞开暖光大门。
		var shop := Art.figure(self, "workshop", float(HEIGHTS["workshop"]) * s, point + Vector2(0, 3))
		shop.z_index = 0
		shop.modulate = Color("fff0dc")
		_add_door_overlay("smithy", point)
		var g_door := Art.halo(self, point + Vector2(0, -28), Vector2(146, 118), Color("ff9d445c"))
		g_door.z_index = 3
		lamps.append(g_door)
		Art.halo(self, point + Vector2(28, -92) * s, Vector2(68, 72) * s, Color("ffd17a55"))
		Art.halo(self, point + Vector2(-34, -142) * s, Vector2(56, 56) * s, Color("ff883842"))
	elif key == "shed_ext":
		# 简陋矿车棚外景：用原画石屋压矮加宽搭配简陋木棚顶与矿车轨道，色彩比背景更鲜亮且敞开木门。
		var shack := Art.figure(self, "house", 122.0 * s, point + Vector2(0, 3))
		shack.scale.x *= 1.32
		shack.z_index = 0
		shack.modulate = Color("f2dfc6")
		_add_door_overlay("shed", point)
		var g_shed := Art.halo(self, point + Vector2(0, -26), Vector2(118, 96), Color("ffcf864c"))
		g_shed.z_index = 3
		lamps.append(g_shed)
	elif key == "smithy_interior":
		_forge_details()
		# 铁匠铺室内锻炉火焰粒子及暖光（紧邻机械师与铁砧，处于中心构图内）。
		var forge_fire := Fire.new()
		forge_fire.scenery_only = true
		forge_fire.scale = Vector2.ONE * 0.95
		forge_fire.position = Vector2(692, 444)
		forge_fire.z_index = 2
		add_child(forge_fire)
		var fg1 := Art.halo(self, Vector2(692, 420), Vector2(310, 250), Color("ff84284b"))
		fg1.z_index = 2
		lamps.append(fg1)
		var fg2 := Art.halo(self, Vector2(692, 446), Vector2(130, 96), Color("ffe08498"))
		fg2.z_index = 2
		Art.halo(self, Vector2(500, 340), Vector2(620, 380), Color("ffbe7436"))
	elif key == "shed_interior":
		for prop in [["lantern",183,340,57],["coals",265,340,24],["wheel",606,580,63],["pipe",969,580,84]]:
			Art.grounded_figure(self,prop[0],prop[3],Vector2(prop[1],prop[2])).modulate=Color("a7a09b")
		for joint in [[323,240,82],[409,197,54],[792,447,61],[848,417,44]]:
			var gear:=Art.figure(self,"wheel",joint[2],Vector2(joint[0],joint[1]))
			gear.offset.y=0.0
			gear.modulate=Color("706068da")
			wheels.append(gear)
		Art.halo(self,Vector2(849,488),Vector2(350,284), Color("ee976841"))
		Art.halo(self,Vector2(203,314),Vector2(109,128), Color("ffc87a53"))
		# 简陋矿车棚室内灯火及解锁后的通车信号灯。
		lamps.append(Art.halo(self, Vector2(226, 206), Vector2(150, 136), Color("ffca7844")))
		lamps.append(Art.halo(self, Vector2(396, 424), Vector2(160, 145), Color("ffd28e2e")))
		var open_glow := Art.halo(self, Vector2(1078, 492), Vector2(180, 160), Color("68e6de74"))
		var rail_glow := Art.halo(self, Vector2(880, 548), Vector2(170, 96), Color("ffcf7c4c"))
		open_glow.z_index = 2
		rail_glow.z_index = 2
		cart_open_lights.append(open_glow)
		cart_open_lights.append(rail_glow)
	elif HEIGHTS.has(key):
		if key=="lantern":
			s*=.89
		var prop := Art.grounded_figure(self, key, float(HEIGHTS[key]) * s, point)
		match key:
			"lantern":
				var at := point + Vector2(20, -48) * s
				lamps.append(Art.halo(self, at, Vector2(117, 137) * s, Color("ffb34855")))
				Art.halo(self, at, Vector2(26, 32) * s, Color("ffdc82ac"))
				Art.halo(self, point, Vector2(82, 16) * s, Color("ffc87547"))
			"house", "workshop":
				prop.modulate = Color("c7c6d6")
				var at := point + (Vector2(17, -89) if key == "house" else Vector2(24, -29)) * s
				Art.halo(self, at, Vector2(60, 72) * s, Color("ffbc673e"))
			"ore":
				prop.modulate = Color("455d6c")
				Art.halo(self, point + Vector2(0, -19) * s, Vector2(63, 54) * s, Color("55fbf91a"))
			"bones", "shrub", "arch", "pipe", "derrick":
				prop.modulate = Color("b6bcc7")
			"bell":
				prop.modulate = Color("ced2da")

func _process(delta: float) -> void:
	current += delta
	for i in range(wheels.size()):
		wheels[i].rotation += delta * (0.082 if i % 2 == 0 else -0.074)
	for lamp in lamps:
		if is_instance_valid(lamp):
			lamp.modulate.a = 0.36 + sin(current * 5.5 + lamp.position.x) * 0.04 + sin(current * 13.0) * 0.018

func _draw() -> void:
	if room == null:
		return
	for prop in room.decor:
		draw_set_transform(prop.pos, 0, Vector2.ONE * prop.scale)
		match prop.kind:
			"wires": _wires()
			"smithy_interior":
				draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
				_draw_smithy_interior()
			"shed_interior":
				draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
				_draw_shed_interior()
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _forge_details() -> void:
	for p in [["wheel",415,380,81],["wheel",480,354,49],["pipe",843,480,123],["coals",771,480,44],["ore",657,480,23],["part",608,384,28],["tonic",552,384,22],["coals",260,480,30],["lantern",187,480,68],["fuse",374,401,20],["sword",305,475,37]]:
		var figure := Art.grounded_figure(self,p[0],p[3],Vector2(p[1],p[2]))
		figure.modulate=Color("a6978a")
	var embers := CPUParticles2D.new()
	embers.amount=28
	embers.lifetime=1.6
	embers.preprocess=1.3
	embers.emission_shape=CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents=Vector2(27,2)
	embers.direction=Vector2.UP
	embers.spread=13
	embers.initial_velocity_min=21
	embers.initial_velocity_max=82
	embers.gravity=Vector2(-19,-18)
	embers.position=Vector2(696,445)
	embers.z_index=3
	embers.color=Color("ffdc84")
	embers.color_ramp=Gradient.new()
	embers.color_ramp.colors=PackedColorArray([Color("ffffcc"),Color("ff753900")])
	embers.scale_amount_min=.5
	embers.scale_amount_max=1.7
	add_child(embers)

func _draw_smithy_interior() -> void:
	# 室内纹理石壁及暖色铁匠铺氛围
	var wall_rect := Rect2(56, 112, 908, 368)
	draw_rect(wall_rect, Color("201818"))
	draw_texture_rect_region(BASALT, wall_rect, Rect2(0, 0, 908 * 1.4, 368 * 1.4), Color("624a4288"), false, false)
	for row in range(9):
		var y := 124.0 + row * 40.0
		draw_line(Vector2(56, y), Vector2(964, y), Color("161113aa"), 1.6)
	# 粗木横梁及立柱
	draw_texture_rect_region(TIMBERS, Rect2(56, 112, 908, 22), Rect2(10, 265, 1232, 230), Color("886c5a"))
	for px in [210.0, 466.0, 845.0]:
		draw_rect(Rect2(px - 10, 128, 20, 352), Color("32231b"))
		draw_line(Vector2(px - 10, 128), Vector2(px - 10, 480), Color("6a4c36"), 1.6)
	draw_texture_rect(preload("res://assets/art/hollows/terrain/village_fill.png"),wall_rect,true,Color("bd9378a6"))
	for py in [275,300]:
		draw_line(Vector2(56,py),Vector2(963,py),Color("120f12"),10)
		draw_line(Vector2(56,py-3),Vector2(963,py-3),Color("7a5445"),1.8)
		for px in range(92,940,93):
			draw_rect(Rect2(px,py-7,7,14),Color("46312e"))
			draw_circle(Vector2(px+3,py-3),1.2,Color("976640"))
	for bx in [206,465,845]:
		for side in [-1,1]:
			draw_line(Vector2(bx,367),Vector2(bx+side*82,265),Color("271d20"),11)
			draw_line(Vector2(bx,368),Vector2(bx+side*82,266),Color("6a4633"),1.4)
		draw_rect(Rect2(bx-10,271,20,209),Color("2d201d"))
		for bar in [286,345,441,471]:
			draw_rect(Rect2(bx-12,bar,24,7),Color("15161b"))
			draw_line(Vector2(bx-12,bar),Vector2(bx+12,bar),Color("715445"),1)
			for j in [-7,7]: draw_circle(Vector2(bx+j,bar+3),1.4,Color("96765e"))
	for point in [Vector2(519,384),Vector2(340,401)]:
		draw_rect(Rect2(point,Vector2(110,8)),Color("271e20"))
		draw_line(point,point+Vector2(108,0),Color("ae7851"),2)
		for i in [9,92]:
			draw_line(point+Vector2(i,6),point+Vector2(i-9,23),Color("482f21"),4)
	for x in [384,507,572,633,781]:
		for i in range(23+(x%6)):
			draw_arc(Vector2(x,118+8*i),4,0,TAU,8,Color("19171a"),2)
			draw_line(Vector2(x-3,118+8*i),Vector2(x-2,121+8*i),Color("6f5245"),1)
	# 左侧回村敞开木门框
	draw_rect(Rect2(114, 392, 56, 88), Color("111926"))
	draw_polygon(
		PackedVector2Array([Vector2(118, 396), Vector2(166, 396), Vector2(166, 480), Vector2(118, 480)]),
		PackedColorArray([Color("6585ab48"), Color("6585ab48"), Color("6585ab18"), Color("6585ab18")])
	)
	draw_rect(Rect2(114, 392, 56, 88), Color("8b674c"), false, 4.0)
	# 铁匠工具墙架（锤、铁钳、未淬火短刃、热铁锭）
	draw_rect(Rect2(232, 336, 108, 76), Color("38261c"))
	draw_rect(Rect2(232, 336, 108, 76), Color("8a664a"), false, 2.2)
	for i in 6:
		draw_rect(Rect2(234,339+12*i,104,10),Color("483026"))
		draw_line(Vector2(236,339+12*i),Vector2(335,339+12*i),Color("805741"),.75)
	for i in 4:
		var hx := 253+i*23
		var tip := Vector2(hx+sin(i*5.0)*6,389+i%2*11)
		draw_line(Vector2(hx,354),tip,Color("100e10"),4)
		draw_line(Vector2(hx+1,354),tip,Color("af7750"),1.7)
		if i%2==0:
			draw_rect(Rect2(hx-9,349,17,10),Color("262531"))
			draw_line(Vector2(hx-8,349),Vector2(hx+7,349),Color("a89c91"),1.6)
		else:
			draw_arc(Vector2(hx,352),6,.2,PI-.2,8,Color("ada19a"),1.8)
			draw_line(Vector2(hx+2,356),tip+Vector2(5,0),Color("807971"),1.4)
	# 淬火冷却木桶
	draw_rect(Rect2(430, 444, 32, 36), Color("583d2a"))
	draw_rect(Rect2(428, 452, 36, 4), Color("8893a0"))
	draw_rect(Rect2(428, 468, 36, 4), Color("8893a0"))
	draw_line(Vector2(432, 446), Vector2(460, 446), Color("86c6df"), 2.4)
	# 铁砧及橡木砧座（就在机械师右手边）
	draw_rect(Rect2(596, 452, 34, 28), Color("62432c"))
	draw_line(Vector2(596, 452), Vector2(630, 452), Color("98704e"), 2.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(584, 436), Vector2(646, 436), Vector2(636, 445),
		Vector2(626, 446), Vector2(629, 452), Vector2(597, 452),
		Vector2(600, 446), Vector2(592, 444)
	]), Color("758191"))
	draw_line(Vector2(585, 436), Vector2(645, 436), Color("e2ebf2"), 2.2)
	# 大型砖石锻炉及烟囱罩（x=642..746，紧邻机械师及铁砧进入主画面！）
	draw_colored_polygon(PackedVector2Array([
		Vector2(644, 480), Vector2(644, 386), Vector2(666, 334),
		Vector2(676, 112), Vector2(720, 112), Vector2(730, 334),
		Vector2(752, 386), Vector2(752, 480)
	]), Color("453c41"))
	draw_polyline(PackedVector2Array([
		Vector2(644, 480), Vector2(644, 386), Vector2(666, 334), Vector2(676, 112)
	]), Color("8a7874"), 2.2)
	for j in 23:
		var row_y := 140+15*j
		var breadth := clampf(23.0+(row_y-300)*.36,22,52)
		var x := 698-breadth
		while x<698+breadth-1:
			var width := minf(698+breadth-x,18.0+8*sin(j*11+x))
			draw_rect(Rect2(x,row_y,width,13),Color("2f2320").lightened(.04+.037*sin(j*77+x)))
			draw_line(Vector2(x,row_y),Vector2(x+width,row_y),Color("9a685195"),1)
			x+=width+1.1
	for y in [291,329,378,466]:
		var radius := 55 if y>370 else 32
		draw_rect(Rect2(698-radius,y,2*radius,8),Color("201a1b"))
		for j in range(698-radius+4,698+radius,14):
			draw_circle(Vector2(j,y+3),1.4,Color("aa7d59"))
	for i in 11:
		draw_arc(Vector2(697,423),39,PI+.29*i,PI+.29*i+.255,4,Color("1a1619"),11)
		draw_arc(Vector2(697,423),35,PI+.29*i,PI+.29*i+.255,4,Color("bb6b39"),2.3)
	# 炙热炉膛拱口及亮橙炭火床
	var mouth := PackedVector2Array([
		Vector2(662, 462), Vector2(662, 412), Vector2(674, 396),
		Vector2(697, 390), Vector2(720, 396), Vector2(732, 412), Vector2(732, 462)
	])
	draw_colored_polygon(mouth, Color("4a1a0c"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(666, 460), Vector2(672, 436), Vector2(696, 428), Vector2(722, 436), Vector2(728, 460)
	]), Color("ff8024"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(676, 458), Vector2(686, 442), Vector2(708, 442), Vector2(718, 458)
	]), Color("ffeb9c"))
	# 鼓风皮囊轮廓
	draw_colored_polygon(PackedVector2Array([
		Vector2(756, 444), Vector2(816, 424), Vector2(822, 456), Vector2(756, 458)
	]), Color("634431"))
	draw_line(Vector2(756, 444), Vector2(816, 424), Color("a87d5c"), 2.0)

func _draw_shed_interior() -> void:
	# 1. 左上简陋木棚室内（带木纹粗糙背墙、旧木箱及挂灯）
	draw_rect(Rect2(56, 112, 424, 228), Color("1b1c22"))
	for i in range(18):
		var px := 62.0 + i * 23.0
		draw_rect(Rect2(px, 112, 20, 228), Color("282423") if i % 2 == 0 else Color("221f1f"))
	draw_texture_rect_region(TIMBERS, Rect2(56, 112, 424, 18), Rect2(10, 265, 1232, 230), Color("7b624f"))
	# 左上返回守灯街的敞开木门框
	draw_rect(Rect2(120, 254, 54, 86), Color("121a27"))
	draw_polygon(
		PackedVector2Array([Vector2(124, 258), Vector2(170, 258), Vector2(170, 340), Vector2(124, 340)]),
		PackedColorArray([Color("708fb544"), Color("708fb544"), Color("708fb514"), Color("708fb514")])
	)
	draw_rect(Rect2(120, 254, 54, 86), Color("886b50"), false, 3.4)
	# 简陋旧木箱及挂灯
	draw_rect(Rect2(72, 306, 34, 34), Color("5b4534"))
	draw_rect(Rect2(72, 306, 34, 34), Color("2b2018"), false, 2.0)
	draw_line(Vector2(72, 306), Vector2(106, 340), Color("3c2c21"), 2.0)
	draw_line(Vector2(226, 126), Vector2(226, 198), Color("4e443d"), 1.6)
	draw_circle(Vector2(226, 202), 4.5, Color("ffd78a"))

	# 2. 向下拓展的简陋竖井支撑木架（x=290..480, y=340..580）
	draw_rect(Rect2(290, 340, 190, 240), Color("151922"))
	draw_texture_rect_region(BASALT, Rect2(290, 340, 190, 240), Rect2(0, 0, 240, 300), Color("404c5c66"), false, false)
	draw_rect(Rect2(290, 340, 12, 240), Color("3e2f24"))
	draw_rect(Rect2(468, 340, 12, 240), Color("3e2f24"))
	for by in [390.0, 474.0, 550.0]:
		draw_line(Vector2(296, by), Vector2(474, by), Color("33271e"), 5.0)

	# 3. 向右拓展的矿车轨道洞室（x=480..1284, y=380..580）
	var tunnel_room := Rect2(480, 380, 804, 200)
	draw_rect(tunnel_room, Color("131822"))
	draw_texture_rect_region(BASALT, tunnel_room, Rect2(0, 0, 960, 240), Color("3c485a60"), false, false)
	draw_texture_rect(preload("res://assets/art/hollows/terrain/village_fill.png"),tunnel_room,true,Color("76655e9b"))
	for y in [399,448,488]:
		draw_line(Vector2(480,y),Vector2(1284,y),Color("150f12"),5)
		draw_line(Vector2(480,y-2),Vector2(1284,y-2),Color("714d3a"),1.4)
	for px in [723,869,1056]:
		var top:=Vector2(px,380)
		var at:=Vector2(px,456)
		draw_line(top,at,Color("15121b"),2.2)
		draw_rect(Rect2(at-Vector2(4,8),Vector2(8,9)),Color("ffd794"))
		draw_arc(at-Vector2(0,8),6,PI,TAU,8,Color("875947"),3)
		draw_texture_rect(Art._light(),Rect2(at-Vector2(88,92),Vector2(176,184)),false,Color("ffb25c4d"))
	# 洞顶坑道支撑木拱架
	for sx in [540.0, 710.0, 910.0, 1080.0]:
		draw_rect(Rect2(sx - 7, 380, 14, 200), Color("382b23"))
		draw_rect(Rect2(sx - 18, 380, 36, 14), Color("4a3a2f"))
	# 连续枕木及铁轨
	for tx in range(525, 1255, 22):
		draw_rect(Rect2(float(tx), 576, 11, 5), Color("4b382c"))
	draw_line(Vector2(515, 578), Vector2(1265, 578), Color("2b2733"), 4.2)
	draw_line(Vector2(515, 577), Vector2(1265, 577), Color("c4b4a2") if _cart_unlocked() else Color("6e6a70"), 1.3)

	# 木拱门由矿道插画绘制，信号灯由矿车供电状态控制。
	var unlocked := _cart_unlocked()
	if not unlocked:
		# 尚未解锁矿车：铁轨前方架设封路木栅、塌方落石堆以及熄灭的信号灯，直观体现无法通行。
		draw_colored_polygon(PackedVector2Array([
			Vector2(1096, 580), Vector2(1118, 536), Vector2(1152, 514),
			Vector2(1188, 496), Vector2(1234, 502), Vector2(1268, 526), Vector2(1276, 580)
		]), Color("2c3442"))
		draw_colored_polygon(PackedVector2Array([
			Vector2(1126, 580), Vector2(1148, 542), Vector2(1186, 524),
			Vector2(1224, 534), Vector2(1258, 580)
		]), Color("3b4454"))
		draw_polyline(PackedVector2Array([
			Vector2(1100, 576), Vector2(1118, 536), Vector2(1152, 514), Vector2(1188, 496), Vector2(1234, 502)
		]), Color("68778a"), 2.0)
		draw_line(Vector2(1022, 580), Vector2(1022, 500), Color("6b4d37"), 7.0)
		draw_line(Vector2(1092, 580), Vector2(1092, 500), Color("6b4d37"), 7.0)
		draw_line(Vector2(1012, 516), Vector2(1102, 564), Color("8a6447"), 6.0)
		draw_line(Vector2(1012, 564), Vector2(1102, 516), Color("8a6447"), 6.0)
		draw_colored_polygon(PackedVector2Array([
			Vector2(928, 580), Vector2(944, 566), Vector2(952, 580)
		]), Color("75523b"))
		draw_line(Vector2(1078, 580), Vector2(1078, 492), Color("464d59"), 3.2)
		draw_circle(Vector2(1078, 492), 5.5, Color("3c4756"))
	else:
		# 已解锁矿车：障碍清空，隧道纵深铁轨延伸清晰可见，信号灯亮起青金光芒。
		draw_line(Vector2(1148, 578), Vector2(1192, 512), Color("7996a4"), 1.6)
		draw_line(Vector2(1254, 578), Vector2(1214, 512), Color("7996a4"), 1.6)
		for k in range(5):
			var t := float(k) / 4.0
			var ry := lerpf(572.0, 520.0, t)
			var rx0 := lerpf(1152.0, 1190.0, t)
			var rx1 := lerpf(1250.0, 1216.0, t)
			draw_line(Vector2(rx0, ry), Vector2(rx1, ry), Color("4c5c68"), 1.4)
		draw_line(Vector2(1078, 580), Vector2(1078, 492), Color("6f7a88"), 3.2)
		draw_circle(Vector2(1078, 492), 6.0, Color("86f7ee"))
		draw_circle(Vector2(1078, 492), 3.0, Color("e6ffff"))

func _wires() -> void:
	for i in range(4):
		var a := Vector2(-212, -238 + i * 27)
		var b := Vector2(212, -238 + i * 27)
		var c := (a + b) * 0.5 + Vector2(0, 32 + i * 11)
		var points := PackedVector2Array()
		for n in range(13):
			var t := n / 12.0
			points.append(a.lerp(c, t).lerp(c.lerp(b, t), t))
		draw_polyline(points, Color("12121dcc"), 1.5, true)
		if i == 1:
			for n in [3, 6, 9]:
				draw_circle(points[n] + Vector2(0, 5), 3.5, Color("ffcf74"))
