extends "res://components/interactable.gd"
## 所有静态交互复用玩家感应器。输入交给房间挑选最近的一个，避免同时触发两处。
const Art = preload("res://scripts/expedition/illustrations.gd")
const Atlas = preload("res://scripts/expedition/atlas.gd")
const Plan = preload("res://scripts/expedition/room_plan.gd")
const Journal = preload("res://scripts/expedition/journal.gd")
const Fire = preload("res://scripts/world/campfire.gd")
const COLLECT := ["sword", "coins", "tonic", "tag", "part", "fuse"]
const Cels = preload("res://scripts/expedition/actor_cels.gd")
var greeting := 0.0
const NPC := ["keeper", "engineer", "priest"]
const PROMPTS := {
	"sword": "拔起旧剑", "altar": "献祭残肢", "fire": "在火边休息", "coins": "拾取钱袋", "tonic": "拾取药剂",
	"tag": "拾起名牌", "cart": "乘坐矿车", "keeper": "守灯人", "engineer": "机械师", "priest": "祭司",
	"shop": "工坊货架", "graft": "察看足印", "part": "取出调压器", "lever": "拉下扳柄", "console": "检查绞盘",
	"bell": "拉动钟绳", "relic": "归还名牌", "memory": "读残页", "lift": "乘升降机"
}
const SIZES := {"sword": 33, "coins": 17, "tonic": 18, "tag": 19, "part": 28, "fuse": 26}
const HEAL := Color("9ff1cb")
const AMBER := Color("ffce82")
var room: Plan
var book: Journal
var site: Dictionary
var light: Sprite2D
var actor: Sprite2D
var time := 0.0
var marker_y := -54.0
var ink := AMBER
var sealed := false
var done := false

func place(spec: Dictionary, plan: Plan, journal: Journal) -> void:
	site = spec
	room = plan
	book = journal
	name = site.id
	position = spec.pos
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	_connect_player_sensor()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(83, 38)
	var body := CollisionShape2D.new()
	body.position.y = -15
	body.shape = shape
	add_child(body)
	time = position.x / 31.0
	var kind: String = spec.kind
	if kind in COLLECT:
		actor = Art.grounded_figure(self, kind, SIZES[kind])
		marker_y = -float(SIZES[kind]) - 13
		ink = HEAL if kind == "tonic" else Color("a8fafa") if kind in ["fuse", "sword"] else AMBER
		light = Art.halo(self, Vector2(0, -14), Vector2(62, 58), Color(ink, 0.31))
	elif kind in NPC:
		ink = Color("ffe6ab")
		marker_y = -77 if kind == "priest" else -65
		Art.halo(self, Vector2(0, -19), Vector2(97, 100), Color("ffca7529"))
		actor = Art.grounded_figure(self, kind, 65 if kind == "priest" else 53)
		if kind == "keeper":
			light = Art.halo(self, Vector2(-14, -35), Vector2(40, 40), Color("ffc56859"))
	else:
		_setup_fixture(kind)
	renew()

func _is_house_door() -> bool:
	if site.kind != "exit":
		return false
	return site.detail in ["smithy", "shed"] or room.id in ["smithy", "shed"]

func _setup_fixture(kind: String) -> void:
	match kind:
		"exit", "lift":
			if _is_house_door():
				marker_y = -76
				light = Art.halo(self, Vector2(0, -24), Vector2(68, 76), Color("ffd18548"))
			else:
				marker_y = -81
				actor = Art.grounded_figure(self, "arch", 77)
				light = Art.halo(self, Vector2(0, -21), Vector2(56, 86), Color("8bbade4c"))
		"fire":
			Art.grounded_figure(self, "coals", 29)
			var fire := Fire.new()
			fire.scenery_only = true
			fire.scale = Vector2.ONE * 0.62
			fire.position.y = -11
			add_child(fire)
			light = Art.halo(self, Vector2(0, -16), Vector2(91, 106), Color("ff8b384d"))
			marker_y = -51
		"altar", "graft":
			actor = Art.grounded_figure(self, "altar", 41 if kind=="graft" else 46)
			if kind == "graft":
				actor.modulate = Color("c297fe")
				ink = Color("f0acff")
			light = Art.halo(self, Vector2(0, -26), Vector2(44, 50), Color(ink, 0.4))
			marker_y = -58
		"cart":
			actor = Art.grounded_figure(self, kind, 46, Vector2(0, 0))
			light = Art.halo(self, Vector2(0, -18), Vector2(72, 60), Color("86efe840"))
			ink = Color("b6e5e2")
		"bell":
			actor = Art.grounded_figure(self, "bell", 74)
			marker_y = -83
		"valve", "console":
			actor = Art.grounded_figure(self, "pipe", 53)
			marker_y = -62
		"shop":
			actor = Art.figure(self, "tonic", 18, Vector2(11, -22))
			Art.figure(self, "coins", 15, Vector2(-9, -22))
		"memory", "relic":
			actor = Art.grounded_figure(self, "tag", 22)
			light = Art.halo(self, Vector2(0, -16), Vector2(67, 66), Color("fee6aa86"))
		"lever": marker_y = -39

func renew() -> void:
	var key: String = site.id
	var kind: String = site.kind
	done = book.has(key)
	if kind in COLLECT:
		visible = not done
	elif kind == "relic":
		visible = book.has("warden") and not done
	elif kind == "graft":
		visible = not book.has("regulator") or book.has("graft")
	elif kind == "exit" or kind == "lift":
		sealed = not book.has("warden") if kind == "lift" else not book.lock_reason(room.exits[site.detail].rule).is_empty()
		ink = Color("e5a27c") if sealed else (Color("ffe09e") if _is_house_door() else Color("a7e6ef"))
		if actor != null:
			actor.modulate = Color("a093a2") if sealed else Color.WHITE
		if light != null:
			light.modulate = Color(ink, 0.27)
	elif kind == "cart":
		var ready := book.has("regulator")
		ink = Color("96f0e8") if ready else Color("a2a8b4")
		if actor != null:
			actor.modulate = Color.WHITE if ready else Color("7e8490")
		if light != null:
			light.visible = ready
			light.modulate = Color(ink, 0.34)
	elif kind == "console":
		done = book.has("power")
	if done and kind in ["valve", "lever", "altar", "graft", "bell", "console"]:
		ink = HEAL
		if light:
			light.modulate = Color(ink, 0.55)
	queue_redraw()

func can_reach() -> bool:
	return visible and _player_near

func prompt() -> String:
	if site.id=="name_cut": return "摸索刻痕"
	if site.id=="chapel_record": return "重读回信" if book.has("echo") else "检查信匣"
	match site.kind:
		"exit":
			if _is_house_door():
				return ("走出  " if room.id in ["smithy", "shed"] else "进入  ") + Atlas.title(site.detail)
			return ("封闭  ·  " if sealed else "前往  ") + Atlas.title(site.detail)
		"cart": return "乘坐矿车" if book.has("regulator") else "检查矿车"
		"fuse": return "拾取" + str(site.detail)
		"valve": return str(site.detail) + ("已打开" if done else "")
		"altar": return "聆听石眼" if done else PROMPTS.altar
		"lift": return "升降机已锁" if sealed else PROMPTS.lift
		"lever": return "货道已接通" if done else PROMPTS.lever
		"bell": return "通道已开" if done else PROMPTS.bell
		_: return PROMPTS.get(site.kind, "查看")

func _process(delta: float) -> void:
	if not visible or site.is_empty():
		return
	time += delta
	if light:
		light.modulate.a = 0.27 + sin(time * 3.2) * 0.081
	if site.kind in NPC:
		greeting = move_toward(greeting, 1.0 if _player_near else 0.0,delta*1.53)
		var pose := int(greeting*4.65)
		if greeting==0.0:
			pose = [0,0,0,0,0,1,2,1,0,0,0,0][int(time*3.0)%12]
		elif greeting==1.0 and site.kind=="priest":
			pose = 3+int(time*1.7)%2
		var flip := actor.flip_h
		if _player_near:
			var player := get_tree().get_first_node_in_group("player") as Node2D
			if player and absf(player.position.x - position.x) > 8:
				flip = (player.position.x > position.x) != (site.kind=="priest")
		Cels.set_pose(actor,site.kind,pose,62.0 if site.kind=="priest" else 53.0,flip)
		if light:
			light.position = Vector2(25 if flip else -25,[-7,-8,-12,-27,-34][pose])

func _draw() -> void:
	if site.is_empty():
		return
	match site.kind:
		"exit", "lift":
			if _is_house_door():
				var arrow_y := -30.0
				draw_polyline(PackedVector2Array([
					Vector2(-5, arrow_y + 4), Vector2(0, arrow_y - 2), Vector2(5, arrow_y + 4)
				]), Color(ink, 0.85), 1.6, true)
			else:
				var gate := PackedVector2Array([Vector2(-21, 0), Vector2(-21, -34), Vector2(-16, -47), Vector2(0, -62),
					Vector2(16, -47), Vector2(21, -34), Vector2(21, 0)])
				draw_colored_polygon(gate, Color("080c15ee"))
				if sealed:
					for i in range(5):
						var x := (i - 2.0) * 7
						draw_line(Vector2(x, -54 + absf(x) * 0.58), Vector2(x, 0), Color("705043"), 2.3)
				else:
					for n in range(4):
						draw_rect(Rect2(-20, -1 - n * 2, 40, 0.9), Color("8cc3ca85"))
					var sign_x := -1 if position.x < room.size.x * 0.5 else 1
					draw_polyline(PackedVector2Array([Vector2(-3 * sign_x, -29), Vector2(3 * sign_x, -23),
						Vector2(-3 * sign_x, -17)]), ink, 1.45, true)
		"shop":
			draw_rect(Rect2(-23,-21,46,21),Color("35252a"))
			for i in 7:
				draw_rect(Rect2(-22+i*6.4,-19,5.8,18),Color("563738") if i%2==0 else Color("634435"))
			draw_line(Vector2(-24,-21),Vector2(24,-21),Color("dbb572"),1.1)
			draw_rect(Rect2(-25, -23, 50, 4), Color("95704b"))
			for x in [-20, 17]:
				draw_rect(Rect2(x, -19, 3, 19), Color("8b6647"))
			draw_rect(Rect2(-23, -6, 46, 3), Color("b4804b"))
		"lever":
			draw_rect(Rect2(-11, -8, 22, 8), Color("3a2635"))
			var at := Vector2(11 if done else -11, -25)
			draw_line(Vector2(0, -6), at, Color("cabf9d"), 3.1, true)
			draw_circle(at, 4.4, ink)
		"cart":
			draw_line(Vector2(-40, 0), Vector2(40, 0), Color("33253a"), 4)
			draw_line(Vector2(-40, -1), Vector2(40, -1), Color("d4af8b"), 0.9)
		"valve", "console":
			if done:
				draw_circle(Vector2(12, -47), 4, HEAL)
	if not done or site.kind in ["exit", "lift", "cart", "fire"]:
		var top := Vector2(0, marker_y)
		var rhombus := PackedVector2Array([top + Vector2(0, -4), top + Vector2(3, 0),
			top + Vector2(0, 4), top + Vector2(-3, 0), top + Vector2(0, -4)])
		draw_colored_polygon(rhombus, Color("0e1020c4"))
		draw_polyline(rhombus, ink, 1.0, true)
		draw_circle(top, 0.9, ink)
