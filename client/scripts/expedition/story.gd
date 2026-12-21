extends RefCounted
## 一次交互只完成一个明确的决定。退回选项不会提前扣除物品或推进剧情。
const Journal = preload("res://scripts/expedition/journal.gd")
const Atlas = preload("res://scripts/expedition/atlas.gd")
const Art = preload("res://scripts/expedition/illustrations.gd")
const CORES := ["sky_fuse", "deep_fuse"]
const CLOSE := ["离开", "close"]
const SLIPS := {
		"shift_well":["井底的油纸","今天收工只响了一声钟。老余说，井上肯定还会补第二声。他把晚饭盖好，坐在缆绳旁边等。"],
		"shift_lamp":["夹在灯罩里的纸条","守灯人，今晚别灭街口的灯。我们下去接老余。他在井底，远远看见这盏灯，就知道回家的路。"],
		"shift_rail":["留在空矿车里的回信","人都接回来了。老余一路抱着饭盒，说怕洒了。替他把工钱带给那个来找人的小家伙，放在盒底了。"]}
var world
var book: Journal
var menu
var knocks := ""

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
			if site.id == "name_cut":
				if not book.has("name_cut"): _commit("name_cut")
				menu.ask("木梁背面","一条长痕，两道短痕。指腹蹭过刻痕，我想起了雨夜的门。\n父亲收工时总是这样敲。母亲说，听见第三声才能开门。\n木屑底下还刻着一行小字。\n「礼堂有两只铜舌。长的留声，短的回话。」",[CLOSE],"tag")
			elif site.id == "chapel_record":
				knocks = ""
				_listen()
			elif site.id in Journal.SLIPS:
				_read_shift(site.id)
			else:
				_talk("letter", "tag")
		"relic": _name()
		"lift": _lift()

func _listen(missed := false) -> void:
	book.set_mark("mailbox")
	if book.has("echo"):
		menu.ask("铜舌背后","纸上的半个手印是煤灰印的。\n「孩子，我还记得回去的路。要是哪天我敲错了，哪怕声音再像，也别开门。」",[CLOSE],"tag","knock")
		return
	var clue := "两片铜舌各有磨损。匣盖上留着三道凹痕。白骨栈道下的工人，也许认得这种锁。"
	if book.has("name_cut"):
		clue = "和木梁背面一样。我按住铜舌，试着敲出父亲回家的声音。"
	if missed:
		clue = "弹簧轻轻一响，三枚锁销落回原位。再听一遍。"
	var row := PackedStringArray()
	for i in 3:
		row.append("长" if knocks.substr(i,1)=="L" else "短" if i<knocks.length() else "·")
	menu.ask("礼堂的旧信匣",clue+"\n\n"+"      ".join(row),[["敲长音","knock_l"],["敲短音","knock_s"],CLOSE],"bell","knock")

func _tap(long_note: bool) -> void:
	if menu.dialogue!="knock" or book.has("echo"): return
	GameManager.play_sfx("bell",-3.0,.65 if long_note else 1.57)
	knocks+="L" if long_note else "S"
	if knocks.length()<3:
		_listen()
	elif knocks=="LSS":
		book.coins+=8
		book.set_mark("chapel_record")
		_commit("echo")
		menu.ask("隔了许多年的回信","一封没寄出的信和八枚铜币落进了手心。是父亲的字。\n「孩子，我还记得回去的路。要是哪天我敲错了，哪怕声音再像，也别开门。」\n\n在篝火旁默念这句话，能留下一层护心。",[CLOSE],"tag","knock")
	else:
		knocks=""
		_listen(true)

func _read_shift(key: String) -> void:
	var first := not book.has(key)
	var paid := book.read_slip(key)
	if first:
		world.stage.renew()
		world.checkpoint()
	var note := "交班残页    %d / 3"%book.tally(Journal.SLIPS)
	if paid:
		note += "      饭盒底下藏着 12 枚铜币。"
	menu.ask(SLIPS[key][0],SLIPS[key][1]+"\n\n"+note,[CLOSE],"tag")

func _keeper() -> void:
	var count := book.tally(Journal.TAGS)
	if count == 3 and not book.has("names"):
		_talk("names", "keeper", [["记住名字，收下灯芯和灯油", "names"], CLOSE])
	elif book.has("names"):
		_scene("keeper", "你听，灯芯在响。上面来风了。" if book.has("relic") else "名字我都抄下了。等井下的钟停了，把牌子放进落钟井壁上那三道凹痕里。")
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
		if book.has("graft"):
			# 老旅记可能在泵房已完成改造。只归还零件，不重复献祭。
			_scene("engineer","听，你的脚和泵抢起了拍子。把调压器给我，矿车马上就能走。",[["交回调压器","return_part"],CLOSE])
		else:
			menu.traveller()
	elif book.tally(CORES) == 2 and not book.has("oath"):
		_talk("alloy", "engineer", [["考虑工坊的提议", "human_offer"], ["看看货架", "shop"], CLOSE])
	else:
		var text := "绞盘要两枚齿芯，一枚在桥上，另一枚沉进了矿井。你经过的车站都可以乘车折返。"
		if book.has("oath"):
			text = "回去按下绞盘吧，别让他们白等。" if not book.has("warden") else "你懂吗？我们终于可以把窗户打开了。"
		_scene("engineer", text, [["看看货架", "shop"], CLOSE])

func _priest() -> void:
	if book.has("echo") and not book.has("warned"):
		_commit("warned")
		_scene("priest","你认得这封信的字？那人在这儿住过很久。\n后来，他的左手会趁他睡着，替他给井底写信。\n我收走了笔。第二天，墙上全是字。")
	elif book.has("oath"):
		_scene("priest", "那东西认得回去的路。你也得记住自己的名字。" if book.has("covenant") else "把灯留给了他们？也好。路上的黑暗，总要有人走完。")
	elif book.tally(CORES) == 2:
		_talk("hunger", "priest", [["考虑祭司的提议", "shadow_offer"], CLOSE])
	else:
		_talk("prior", "priest")

func _hearth(site: Dictionary) -> void:
	book.discover_fire(book.room)
	book.choose_fire(book.room)
	book.entry = site.id
	world.hero.heal_full()
	if book.has("echo"):
		world.hero.travel_guard=true
		Art.sparks(world.stage,site.pos-Vector2(0,14),Color("a5e8ef"),10,40)
	if book.has("ember"):
		book.tonics = maxi(1, book.tonics)
	GameManager.play_sfx("checkpoint")
	world.checkpoint()
	menu.hearth_page()

func _cart() -> void:
	if not book.has("regulator"):
		world.hud.tell("车轮没了蒸汽。修好村里的水泵就能通车。")
		return
	menu.cart()

func _valve(site: Dictionary) -> void:
	if book.has(site.id):
		world.hud.tell(str(site.detail) + "已经打开。")
		return
	if site.id=="east" and not book.has("west"):
		world.camera.shake(1.8,.13)
		GameManager.play_sfx("steam",-6.0,.8)
		world.hud.tell("阀轮弹回了原位。西管是空的，得先引水。")
		return
	_commit(site.id)
	GameManager.play_sfx("valve_in" if site.id=="west" else "valve_out")
	world.camera.shake(2.4, 0.19)
	world.hud.tell(str(site.detail) + "已开     ·     " + ("压力散了。调压器在下方。" if book.has("east") and book.has("west") else "西管凉了。再去东边放汽。"))

func _regulator() -> void:
	if book.has("part"):
		return
	if not book.has("west") or not book.has("east"):
		world.hud.tell("缸内还有压力。先打开" + ("西边的进水阀。" if not book.has("west") else "上方的排气阀。"))
		return
	GameManager.play_sfx("chest_open")
	_commit("part")
	world.hud.tell("踩稳脚下的检修台，沿上层走道回工坊。")

func _altar() -> void:
	if book.has("graft"):
		world.hud.tell("我停下了。石头里又多响了一步。")
	elif not book.has("regulator"):
		var text:="脚印到墙根就断了。头顶三丈高的梁上，嵌着一只旧鞋。\n鞋底刻了一行小字。想学它跳，带一截残肢去找夏弥。"
		var choices:=[CLOSE]
		if not book.has("sample"):
			choices.push_front(["取下鞋底的残肢","sample"])
		menu.ask("石眼下的足印",text,choices,"altar","footprint")

func _fit(key:String)->void:
	if book.room!="smithy" or book.has("regulator") or not book.has("commission") or not book.has("part"):return
	if key=="return_part":
		if not book.has("graft") or menu.mode!="talk":return
	else:
		if book.has("graft") or menu.mode!="traveller" or menu.view.chosen!=key:return
		if key=="graft":
			if not GameManager.try_consume_monster_limb():return
			GameManager.record_sacrifice("leg_taint")
			EventBus.body_part_modified.emit("leg", "graft")
			book.set_mark("graft")
		else:
			EventBus.item_picked.emit("steam_boots",1)
			book.set_mark("dash")
	_commit("regulator")
	if key=="return_part":
		menu.close()
		GameManager.play_sfx("steam")
		world.hud.tell("矿车已通汽    ·    在地面按 Shift 高跳")
	else:
		menu.offer(key,false)

func _seal(key:String)->void:
	if menu.mode!="bargain" or menu.view.key!=key:return
	if key=="vision":
		if book.room!="well" or book.has("vision") or not GameManager.try_consume_monster_limb():return
		GameManager.record_sacrifice("stone_eye")
	else:
		if book.has("oath") or book.tally(CORES)<2:return
		var human:=key=="alliance"
		if book.room!=("smithy" if human else "chapel"):return
		GameManager.faction="engineer" if human else "heretic"
		if human:world.hero.travel_guard=true
		else:GameManager.record_sacrifice("covenant")
		book.set_mark("oath")
	_commit(key)
	menu.offer(key,false)

func _console() -> void:
	if book.has("power"):
		world.hud.tell("升井闸门已开。往右走。")
	elif book.tally(CORES) != 2:
		world.hud.tell(str(Journal.Leads.lead(book)[1]).replace("\n",""))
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
	var hint := "你摸到衣袋里的本心，升降机正在等待。" if book.has("relic") else "现在可以离开，也可以把三块名牌带回落钟井。这里是第一幕的终点，随后仍能回到井下。"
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
	if menu.mode in ["waking","rite"]:return
	match key:
		"graft","regulator","return_part":
			_fit(key)
			return
		"sample":
			if menu.dialogue=="footprint" and book.room=="cistern" and not book.has("sample") and not book.has("regulator"):
				menu.close()
				EventBus.item_picked.emit("monster_limb",1)
				_commit("sample")
				world.hud.tell("残肢 +1    ·    带回调压器后找夏弥")
			return
		"knock_l", "knock_s":
			_tap(key=="knock_l")
			return
		"shop":
			menu.shop()
			return
		"vision","alliance","covenant":
			_seal(key)
			return
		"human_offer","shadow_offer":
			if book.has("oath") or book.tally(CORES)<2 or menu.mode!="talk":return
			var human:=key=="human_offer"
			if menu.dialogue!=("alloy" if human else "hunger"):return
			menu.offer("alliance" if human else "covenant")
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
				book.wick += 1
				_commit(key)
				world.hud.tell("守灯人的谢礼    ·    铜币 +15      灯芯 +1")
		"commission":
			_commit(key)
			world.hud.tell("收到泵房钥匙    ·    沿街上方的管道向右走")
		"power":
			_commit(key)
			GameManager.play_sfx("gate")
			world.camera.shake(4, 0.41)
			world.hud.tell("绞盘运转    ·    升井闸门已开")
		"relic":
			_commit(key)
			GameManager.play_sfx("relic_pickup")
			world.hud.tell("本心已回到你手中    ·    回升降机")
