extends CanvasLayer
## 旅记和交互共用一层，暂停物理时仍能使用键盘或鼠标操作。
const Ui = preload("res://components/folio.gd")
const Art = preload("res://scripts/expedition/illustrations.gd")
const Atlas = preload("res://scripts/expedition/atlas.gd")
const Journal = preload("res://scripts/expedition/journal.gd")
const Shop = preload("res://scripts/expedition/workshop.gd")
const Chart = preload("res://scripts/expedition/chart.gd")
const Options = preload("res://components/options.gd")
const MenuStyle = preload("res://components/menu_style.gd")
const COMPACT_PAGES := ["pause","return","settings","controls"]
const MAIN_MENU := "res://scenes/main/main.tscn"
var world
var book: Journal
var page: Control
var mode := ""
var dialogue := ""
var actions: Array[Button] = []
var by_fire := false
var status: Label
var returning_to_menu := false

func setup(host) -> void:
	world = host
	book = host.book
	layer = 21
	process_mode = Node.PROCESS_MODE_ALWAYS

func _clear() -> void:
	if page:
		remove_child(page)
		page.queue_free()
		page = null
	actions.clear()
	status = null
	if dialogue != "":
		EventBus.dialogue_finished.emit(dialogue)
		dialogue = ""

func close() -> void:
	_clear()
	mode = ""
	by_fire = false
	world.hud.panel.visible = true
	get_tree().paused = false
	GameManager.state = GameManager.GameState.PLAYING

func _begin(key: String, title: String, subtitle := "") -> void:
	_clear()
	mode = key
	world.hud.panel.hide()
	get_tree().paused = true
	page = Control.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(page)
	if key in COMPACT_PAGES:
		Ui.fill(page, Rect2(0,0,1280,720), Color("070e18b8") if key in ["pause","return"] else Color("07101bec"))
	else:
		Ui.fill(page, Rect2(0,0,1280,720), Color("04091494") if key=="talk" else Color("030915ec"))
	if key != "talk" and key not in COMPACT_PAGES:
		Ui.label(page,title,Rect2(92,46,570,59),35)
		Ui.label(page,subtitle,Rect2(531,60,657,40),18,Ui.GOLD,Ui.RIGHT)
		Ui.rule(page,Vector2(94,125),1092)
		Ui.label(page,"方向键 / WASD 选择     K 确认     Esc 返回",Rect2(635,646,550,35),16,Ui.FOG,Ui.RIGHT)
	GameManager.play_sfx("ui", -9)

func _option(line: String, box: Rect2, callback: Callable, disabled := false, role := "plain", left := false) -> Button:
	var b := Ui.button(page,line,box,callback,18)
	if mode in COMPACT_PAGES:
		MenuStyle.action(b,role,left)
	b.disabled = disabled
	actions.append(b)
	Ui.bound_focus(actions)
	if not disabled and get_viewport().gui_get_focus_owner() == null:
		b.grab_focus()
	return b

func _back() -> void:
	if mode in ["settings","return","controls"]:
		pause_page()
	elif mode=="map" and by_fire:
		pack(true)
	else:
		close()

func _input(event: InputEvent) -> void:
	if returning_to_menu or not event is InputEventKey or not event.pressed or event.echo or world == null:
		return
	var code: int = event.keycode
	if mode == "":
		if world.travelling or world.hud.opening or world.dying:
			return
		match code:
			KEY_ESCAPE: pause_page()
			KEY_TAB: pack()
			KEY_M: map_page()
			_: return
	elif code == KEY_ESCAPE:
		_back()
	elif code == KEY_K:
		var viewport := get_viewport()
		var b := viewport.gui_get_focus_owner() as Button
		# 确认键先消费，再执行可换页或换场景的回调。
		viewport.set_input_as_handled()
		if b and not b.disabled and page.is_ancestor_of(b):
			b.pressed.emit()
		return
	elif code == KEY_M and mode in ["bag","map"]:
		if mode=="map": _back()
		else: map_page()
	elif code == KEY_TAB and mode=="bag":
		close()
	else:
		return
	get_viewport().set_input_as_handled()

func ask(title: String, text: String, choices: Array, portrait: String, speech := "story") -> void:
	_begin("talk","")
	dialogue = speech
	EventBus.dialogue_started.emit(dialogue)
	GameManager.play_sfx("voice_whisper" if portrait=="priest" else "voice_murmur", -9)
	Ui.shade(page, Rect2(0,230,1280,490), Color("08132200"), Color("060a12"))
	Ui.fill(page,Rect2(0,387,1280,333),Color("080f1aef"))
	Ui.fill(page,Rect2(0,387,1280,1),Ui.LINE)
	var large := portrait in ["engineer","priest","keeper"]
	Ui.picture(page,Art.cutout(portrait),Rect2(76,248,248,394) if large else Rect2(111,428,168,166))
	Ui.label(page,title,Rect2(376,399,820,47),26,Ui.GOLD)
	Ui.label(page,text,Rect2(376,452,798,130),18,Ui.PAPER,HORIZONTAL_ALIGNMENT_LEFT,true)
	for i in range(choices.size()):
		_option(choices[i][0],Rect2(376+i*264,609,249,49),world.story.choose.bind(choices[i][1]))

func shop(message := "") -> void:
	_begin("shop","工坊货架",_money())
	for i in range(Shop.STOCK.size()):
		var id: String = Shop.STOCK.keys()[i]
		var offer: Array = Shop.STOCK[id]
		var y := 153 + 83*i
		Ui.picture(page,Art.cutout(offer[2]),Rect2(103,y+8,50,50))
		Ui.label(page,offer[0],Rect2(178,y,205,64),21)
		Ui.label(page,offer[1],Rect2(361,y,558,64),17,Ui.FOG)
		var reason := Shop.reject(id,book)
		_option(Shop.price(id) if reason=="" else reason,Rect2(916,y+9,264,46),_buy.bind(id),reason!="")
		Ui.fill(page,Rect2(97,y+74,1083,1),Ui.LINE)
	Ui.label(page,message,Rect2(315,602,650,46),18,Ui.SEA)
	_option("离开",Rect2(99,602,161,46),close)

func _buy(id: String) -> void:
	if Shop.buy(id,book):
		world.checkpoint()
		shop("已成交    ·    "+str(Shop.STOCK[id][0]))

func _money() -> String:
	return "铜币  %d       晶矿  %d       残肢  %d" % [book.coins,book.ore,GameManager.monster_limb_count]

func cart() -> void:
	_begin("cart","矿车站","只通往已经抵达的车站")
	Ui.picture(page,Art.cutout("cart"),Rect2(777,226,302,289))
	for i in range(Atlas.STATIONS.size()):
		var id: String = Atlas.STATIONS[i]
		var here := book.room==id
		var known := book.visited.has(id)
		var line := Atlas.area(id)+"    ·    "+Atlas.title(id) if known else "尚未抵达"
		_option(line+("    当前位置" if here else ""),Rect2(119,178+i*86,474,59),_ride.bind(id),here or not known)
	_option("下车",Rect2(119,550,182,48),close)

func _ride(id: String) -> void:
	close()
	GameManager.play_sfx("chain")
	world.travel(id,"station")

func pack(rest := false) -> void:
	by_fire = rest
	_begin("bag","火边休整" if rest else "旅记",_money())
	var inventory := [
		["sword","晶矿锻刃" if book.has("forged") else "旧剑" if book.has("sword") else "空剑鞘","J 连击    空中下劈" if book.has("sword") else "尚未拾取"],
		["tonic","灯草药剂   × %d"%book.tonics,"Q 使用，恢复 %d 点生命"%(3 if book.has("flask") else 2)],
		["altar" if book.has("graft") else "part","跃足" if book.has("graft") else "蒸汽靴" if book.has("regulator") else "行路","Shift 高跳" if book.has("graft") else "Shift 冲刺" if book.has("regulator") else "S 加空格下穿木台"],
		["fuse","绞盘齿芯   %d / 2"%book.tally(["sky_fuse","deep_fuse"]),"天轮和地轮"],
		["tag","矿工名牌   %d / 3"%book.tally(Journal.TAGS),"本心已归还" if book.has("relic") else "带回落钟井"]]
	for i in range(inventory.size()):
		var row: Array=inventory[i]
		var y:=159+i*80
		Ui.picture(page,Art.cutout(row[0]),Rect2(101,y+5,46,46))
		Ui.label(page,row[1],Rect2(172,y,211,51),19)
		Ui.label(page,row[2],Rect2(376,y,270,51),17,Ui.FOG)
		Ui.fill(page,Rect2(98,y+67,478,1),Ui.LINE)
	Ui.label(page,"下一步",Rect2(661,155,437,40),22,Ui.GOLD)
	Ui.label(page,book.objective(),Rect2(661,204,505,77),21,Ui.PAPER,HORIZONTAL_ALIGNMENT_LEFT,true)
	var path := "护心铜片   ·   入房抵消一次伤害" if book.has("alliance") else "共生   ·   第三击和下劈增强" if book.has("covenant") else "尚未分配余汽"
	Ui.label(page,path,Rect2(661,309,521,44),18,Ui.SEA)
	Ui.label(page,"上次休整    "+(Atlas.title(book.hearth) if book.hearth!="" else "落钟井"),Rect2(661,370,516,43),18,Ui.FOG)
	Ui.label(page,"旅时   %s      探索  %d / 13      击败  %d"%[Ui.clock(book.elapsed),book.visited.size(),book.kills],Rect2(661,420,520,48),17,Ui.FOG)
	var found := book.tally(Journal.SLIPS)
	var hint := "井底、街顶、断轨下方" if found<3 else "工钱已取出"
	Ui.label(page,"交班残页   %d / 3       %s"%[found,hint],Rect2(661,467,513,38),17,Ui.SEA)
	if rest:
		Ui.label(page,"生命已恢复    ·    在这里可以反复休息",Rect2(661,508,508,43),18,Ui.GOLD)
	_option("继续旅程",Rect2(97,590,191,48),close)
	_option("查看地图",Rect2(309,590,191,48),map_page)
	_option("饮用药剂",Rect2(521,590,191,48),_drink,book.tonics<=0 or world.hero.hp>=world.hero.MAX_HP or world.heal_delay>0)
	_option("保存进度",Rect2(733,590,191,48),_save)
	status=Ui.label(page,"",Rect2(945,591,246,46),16,Ui.SEA)

func _drink() -> void:
	close()
	world.drink()

func map_page() -> void:
	_begin("map","井下舆图","已探索    %d / %d" % [book.visited.size(),Atlas.ROOMS.size()])
	var chart := Chart.new()
	page.add_child(chart)
	chart.build(book)
	Ui.label(page,book.objective(),Rect2(96,555,1110,56),21,Ui.PAPER,Ui.CENTER)
	_option("返回",Rect2(97,632,159,47),_back)

func pause_page() -> void:
	_begin("pause","暂停")
	MenuStyle.plate(page,Rect2(100,75,427,571),MenuStyle.DECK,MenuStyle.EDGE)
	Ui.label(page,"暂停",Rect2(133,93,356,70),43)
	Ui.rule(page,Vector2(135,180),356)
	var rows := [
		["继续游戏",close,"primary"],
		["保存进度",_save,"plain"],
		["查看旅记",pack,"plain"],
		["声音设置",settings,"quiet"],
		["返回主菜单",_return_prompt,"quiet"]]
	for i in rows.size():
		var row: Array = rows[i]
		_option(row[0],Rect2(134,204 + i*70,355,54),row[1],false,row[2],true)
	MenuStyle.plate(page,Rect2(580,154,610,362))
	Ui.label(page,"当前旅程",Rect2(611,180,543,36),19,MenuStyle.COPPER)
	Ui.label(page,Atlas.title(book.room),Rect2(610,225,544,70),36)
	Ui.label(page,Atlas.area(book.room)+"   ·   "+MenuStyle.time_label(book.elapsed),Rect2(613,298,544,36),18,MenuStyle.QUIET)
	Ui.rule(page,Vector2(613,353),545)
	status=Ui.label(page,"存档 %02d" % (GameManager.active_slot+1),Rect2(614,374,351,39),18,MenuStyle.QUIET)
	_option("操作提示",Rect2(612,431,171,48),_controls,false,"quiet")
	MenuStyle.footer(page,"Esc 继续  ·  K 确认")

func _controls() -> void:
	_begin("controls","操作提示")
	MenuStyle.header(page,"操作提示")
	MenuStyle.controls(page)
	_option("返回",Rect2(112,616,170,48),pause_page,false,"quiet")
	MenuStyle.footer(page,"Esc 返回")

func settings() -> void:
	_begin("settings","声音设置")
	MenuStyle.header(page,"声音设置")
	var sliders := Options.build(page)
	var back := _option("返回",Rect2(112,604,170,50),pause_page,false,"quiet")
	Options.wire_focus(sliders,back)
	MenuStyle.footer(page,"← → / A D 调节  ·  自动保存")

func _save() -> void:
	status.text="已保存 · 存档 %02d"%(GameManager.active_slot+1) if SaveSystem.save(GameManager.active_slot) else "没能保存，请重试。"

func _return_prompt() -> void:
	_begin("return","返回主菜单")
	MenuStyle.plate(page,Rect2(254,173,772,364),MenuStyle.DECK,MenuStyle.COPPER)
	Ui.label(page,"返回主菜单",Rect2(292,206,693,56),36)
	Ui.label(page,"离开前，保存这段旅程吗？",Rect2(294,272,691,45),21,MenuStyle.QUIET)
	Ui.rule(page,Vector2(295,333),687)
	_option("取消",Rect2(292,372,150,52),pause_page,false,"quiet")
	_option("保存并返回",Rect2(478,372,248,52),_main.bind(true),false,"primary")
	_option("不保存并返回",Rect2(748,372,238,52),_main.bind(false),false,"quiet")
	status=Ui.label(page,"",Rect2(294,451,690,53),18,Ui.DANGER,HORIZONTAL_ALIGNMENT_LEFT,true)

func _main(save_first: bool) -> void:
	if returning_to_menu:
		return
	returning_to_menu = true
	# 不在按钮/输入回调中拆掉当前关卡。连按 K 或双击也只转场一次。
	_finish_return.call_deferred(save_first)

func _finish_return(save_first: bool) -> void:
	if save_first and not SaveSystem.save(GameManager.active_slot):
		_return_failed("保存失败，当前进度还在，请检查存档位置后重试。")
		return
	var tree := get_tree()
	# 失败时保持暂停页可操作，不先清 UI，也不把游戏状态切到主菜单。
	if tree.change_scene_to_file(MAIN_MENU) != OK:
		_return_failed("无法打开主菜单，请重试。")
		return
	GameManager.state = GameManager.GameState.MAIN_MENU
	tree.paused = false

func _return_failed(message: String) -> void:
	returning_to_menu = false
	if not is_instance_valid(status):
		status = Ui.label(page, "", Rect2(110,565,1050,48), 18, Ui.DANGER)
	status.text = message

func ending() -> void:
	var ending_id := "true_he" if book.has("relic") else "transformed" if book.has("covenant") else "human"
	var lines := {
		"true_he":["本心","你再次念出三个人的名字。缆绳升入晨光，身后的影子松开了手。\n第三声钟响时，你听见了自己的心跳。"],
		"human":["守灯人","升降机越过井沿。你低头望去，守灯街第一次亮起了一整排窗。\n有东西在胸腔里动了一下。你扣好斗篷，向前走去。"],
		"transformed":["下一班钟声","缆绳停了。你想迈出一步，脚下却传来一声沉钟。\n地面上的人只听见井底又有了报时的守卫。"]}
	_begin("ending","第一幕    "+str(lines[ending_id][0]),Ui.clock(book.elapsed))
	GameManager.state=GameManager.GameState.ENDING
	EventBus.ending_reached.emit(ending_id)
	Ui.label(page,lines[ending_id][1],Rect2(123,206,1034,223),23,Ui.PAPER,Ui.CENTER,true)
	_option("返回井下",Rect2(388,500,231,52),close)
	_option("返回主菜单",Rect2(661,500,231,52),_main.bind(false))
