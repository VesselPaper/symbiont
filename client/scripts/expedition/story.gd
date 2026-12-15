extends RefCounted
## 一次交互只完成一个明确的决定。退回选项不会提前扣除物品或推进剧情。
const Journal = preload("res://scripts/expedition/journal.gd")
const Atlas = preload("res://scripts/expedition/atlas.gd")
const Art = preload("res://scripts/expedition/illustrations.gd")
const CORES := ["sky_fuse", "deep_fuse"]
const CLOSE := ["离开", "close"]
var world
var book: Journal
var menu

func _init(host, overlay) -> void:
	world = host
	book = world.book
	menu = overlay

func open(site: Dictionary) -> void:
	match site.kind:
		"keeper": _keeper()
		"engineer": _mechanic()
		"priest": _priest()
		"shop": menu.shop()
		"fire": _hearth(site)
		"cart": _cart()
		"valve": _valve(site)
		"part": _regulator()
		"graft": _altar()
		"console": _console()
		"lever", "bell": _shortcut(site)
		"memory":
			if site.id in Journal.SLIPS:
				_read_shift(site.id)
			else:
				_talk("letter", "tag")
		"relic": _name()
		"lift": _lift()

func _read_shift(key: String) -> void:
	var slips := {
		"shift_well":["井底的油纸","今天收工只响了一声钟。老余说，井上肯定还会补第二声。他把晚饭盖好，坐在缆绳旁边等。"],
		"shift_lamp":["夹在灯罩里的纸条","守灯人，今晚别灭街口的灯。我们下去接老余。他在井底，远远看见这盏灯，就知道回家的路。"],
		"shift_rail":["留在空矿车里的回信","人都接回来了。老余一路抱着饭盒，说怕洒了。替他把工钱带给那个来找人的小家伙，放在盒底了。"]}
	var first := not book.has(key)
	var paid := book.read_slip(key)
	if first:
		world.stage.renew()
		world.checkpoint()
	var note := "交班残页    %d / 3"%book.tally(Journal.SLIPS)
	if paid:
		note += "      饭盒底下藏着 12 枚铜币。"
	menu.ask(slips[key][0],slips[key][1]+"\n\n"+note,[CLOSE],"tag")

func _keeper() -> void:
	var count := book.tally(Journal.TAGS)
	if book.has("relic"):
		_scene("keeper", "你听，灯芯在响。上面来风了。")
	elif count == 3 and not book.has("names"):
		_talk("names", "keeper", [["记住名字，收下灯油", "names"], CLOSE])
	elif not book.has("request"):
		_talk("lamps", "keeper", [["我会留意名牌", "request"], CLOSE])
	elif count < 3:
		var places: PackedStringArray = []
		for i in range(3):
			if not book.has(Journal.TAGS[i]):
				places.append(["无名骨龛的高台", "悬索桥的上方", "沉晶井的蓝晶坡"][i])
		_scene("keeper", "你找回了 %d 块。还可以去%s看看。我守着这盏灯。" % [count, "、".join(places)])
	else:
		_talk("names", "keeper")

func _mechanic() -> void:
	if not book.has("commission"):
		_talk("trade", "engineer", [["收下泵房钥匙", "commission"], ["看看货架", "shop"], CLOSE])
	elif not book.has("part"):
		var tip := "两只阀都开了？到东侧高台下面取回调压器。" if book.has("east") and book.has("west") else "西面的阀在门口，东边的在上头。都打开，才能卸下缸体里的调压器。"
		_scene("engineer", tip, [["看看货架", "shop"], CLOSE])
	elif not book.has("regulator"):
		_talk("changed" if book.has("graft") else "fitted", "engineer", [["交回调压器", "regulator"]])
	elif book.tally(CORES) == 2 and not book.has("oath"):
		_talk("alloy", "engineer", [["考虑工坊的提议", "human_offer"], ["看看货架", "shop"], CLOSE])
	else:
		var text := "绞盘要两枚齿芯，一枚在桥上，另一枚沉进了矿井。你经过的车站都可以乘车折返。"
		if book.has("oath"):
			text = "回去按下绞盘吧，别让他们白等。" if not book.has("warden") else "你懂吗？我们终于可以把窗户打开了。"
		_scene("engineer", text, [["看看货架", "shop"], CLOSE])

func _priest() -> void:
	if book.has("oath"):
		_scene("priest", "那东西认得回去的路。你也得记住自己的名字。" if book.has("covenant") else "把灯留给了他们？也好。路上的黑暗，总要有人走完。")
	elif book.tally(CORES) == 2:
		_talk("hunger", "priest", [["考虑祭司的提议", "shadow_offer"], CLOSE])
	else:
		_talk("prior", "priest")

func _hearth(site: Dictionary) -> void:
	book.hearth = book.room
	book.entry = site.id
	world.hero.heal_full()
	if book.has("ember"):
		book.tonics = maxi(1, book.tonics)
	GameManager.play_sfx("checkpoint")
	world.checkpoint()
	menu.pack(true)

func _cart() -> void:
	if not book.has("regulator"):
		world.hud.tell("车轮没了蒸汽。修好村里的水泵就能通车。")
		return
	menu.cart()

func _valve(site: Dictionary) -> void:
	if book.has(site.id):
		world.hud.tell(str(site.detail) + "已经打开。")
		return
	_commit(site.id)
	GameManager.play_sfx("steam")
	world.camera.shake(2.4, 0.19)
	world.hud.tell(str(site.detail) + "已开     ·     " + ("两阀齐开，调压器已解锁" if book.has("east") and book.has("west") else "还剩一只阀门"))

func _regulator() -> void:
	if book.has("part"):
		return
	if not book.has("west") or not book.has("east"):
		world.hud.tell("缸内还有压力。先打开" + ("西边的进水阀。" if not book.has("west") else "上方的排气阀。"))
		return
	GameManager.play_sfx("chest_open")
	_commit("part")
	world.hud.tell("已取出调压器    ·    回工坊交给机械师")

func _altar() -> void:
	if book.has("graft"):
		world.hud.tell("跃足已生根。站在地面按 Shift 高跳。")
	elif not book.has("regulator"):
		var line := "献出一截残肢，将双腿换成跃足。你能从地面高跳，此后无法穿上蒸汽靴。仍可选择帮助工坊。"
		if GameManager.monster_limb_count > 0:
			menu.ask("石眼下的足印", line, [CLOSE, ["确认改造双腿", "graft"]], "altar")
		else:
			menu.ask("石眼下的足印", line + "  你身上没有残肢。", [CLOSE], "altar")

func _console() -> void:
	if book.has("power"):
		world.hud.tell("升井闸门已开。往右走。")
	elif book.tally(CORES) != 2:
		world.hud.tell(book.objective())
	elif not book.has("oath"):
		menu.ask("谁来分配余汽", "两枚齿芯都在了。先从左侧矿车回守灯街，听听工坊机械师和上方礼堂祭司的打算。", [CLOSE], "fuse")
	else:
		var destination := "缄默礼堂" if book.has("covenant") else "守灯街"
		menu.ask("双轮绞盘", "把两枚齿芯推入槽中。余汽会流向%s，东侧通往升井机的闸门也会打开。" % destination, [["启动绞盘", "power"], CLOSE], "fuse")

func _shortcut(site: Dictionary) -> void:
	if not book.has(site.id):
		_commit(site.id)
		GameManager.play_sfx("bell" if site.id == "bell" else "gate")
		world.camera.shake(2.6, 0.15)
	world.hud.tell("钟绳已落下    ·    白骨栈道近路已开" if site.id == "bell" else "旧货道已连通    ·    可通往无名骨龛")

func _name() -> void:
	if book.tally(Journal.TAGS) < 3:
		world.hud.tell("井壁上有三处凹痕，还缺 %d 块名牌。" % (3 - book.tally(Journal.TAGS)))
	else:
		_talk("promise", "tag", [["唤回本心", "relic"], CLOSE])

func _lift() -> void:
	if not book.has("warden"):
		world.hud.tell("升降机锁在守卫的炉膛里。")
		return
	var hint := "你摸到衣袋里的本心，升降机正在等待。" if book.has("relic") else "现在可以离开，也可以把三块名牌带回落钟井。看完结局后仍能回来探索。"
	menu.ask("升井的缆绳", hint, [["拉下升降杆", "release"], ["继续探索", "close"]], "bell")

func _talk(dialogue: String, portrait: String, choices: Array = [CLOSE]) -> void:
	var data := DataDB.get_dialogue("hollow_" + dialogue)
	var lines: PackedStringArray = []
	for entry in data.lines:
		lines.append(entry.text)
	menu.ask(data.lines[0].speaker, "\n".join(lines), choices, portrait, dialogue)

func _scene(npc: String, line: String, choices: Array = [CLOSE]) -> void:
	menu.ask(DataDB.get_npc("hollow_" + npc).name, line, choices, npc, npc)

func _commit(key: String) -> void:
	book.set_mark(key)
	world.stage.renew()
	world.checkpoint()

func choose(key: String) -> void:
	match key:
		"shop":
			menu.shop()
			return
		"human_offer", "shadow_offer":
			var human := key == "human_offer"
			var result := "余汽留给守灯街。每次进房获得一层护心铜片，抵消第一次伤害。" if human else "余汽流向石眼。连击的第三刀和空中下劈各增加一点伤害。"
			menu.ask("决定余汽的去向", result + "  这项决定会影响结局，选定后无法更换。", [CLOSE, ["确认选择", "alliance" if human else "covenant"]], "engineer" if human else "priest")
			return
		"release":
			_commit("release")
			menu.ending()
			return
	menu.close()
	match key:
		"request":
			_commit(key)
			world.hud.tell("支线  ·  找回三块矿工名牌")
		"names":
			if not book.has("names"):
				book.coins += 15
				book.tonics = mini(Journal.MAX_TONICS, book.tonics + 1)
				_commit(key)
				world.hud.tell("守灯人的谢礼    ·    铜币 +15")
		"commission":
			_commit(key)
			world.hud.tell("收到泵房钥匙    ·    向右寻找泵房入口")
		"graft":
			if not book.has("regulator") and not book.has(key) and GameManager.try_consume_monster_limb():
				GameManager.record_sacrifice("leg_taint")
				EventBus.body_part_modified.emit("leg", "graft")
				_commit(key)
				Art.sparks(world.stage, world.hero.position, Color("d5a9ec"))
				world.hud.tell("获得跃足    ·    在地面按 Shift 高跳")
		"regulator":
			if not book.has("graft"):
				EventBus.item_picked.emit("steam_boots", 1)
			_commit(key)
			GameManager.play_sfx("steam")
			world.hud.tell("矿车已通汽" if book.has("graft") else "蒸汽靴已装好    ·    Shift 冲刺，矿车已通汽")
		"alliance", "covenant":
			if book.has("oath") or book.tally(CORES) < 2:
				return
			var human := key == "alliance"
			GameManager.faction = "engineer" if human else "heretic"
			if not human:
				GameManager.record_sacrifice("covenant")
			else:
				world.hero.travel_guard = true
			book.set_mark("oath")
			_commit(key)
			world.hud.tell("得到护心铜片" if human else "接受共生    ·    第三击和下劈增强")
		"power":
			_commit(key)
			GameManager.play_sfx("gate")
			world.camera.shake(4, 0.41)
			world.hud.tell("绞盘运转    ·    升井闸门已开")
		"relic":
			_commit(key)
			GameManager.play_sfx("relic_pickup")
			world.hud.tell("本心已回到你手中    ·    回升降机")
