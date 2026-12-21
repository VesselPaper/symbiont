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
const StillLife=preload("res://components/still_life.gd")
const Icons=preload("res://components/relic_icons.gd")
const TalkPanel=preload("res://scripts/expedition/talk_panel.gd")
const Inventory=preload("res://scripts/expedition/inventory.gd")
const COMPACT_PAGES := ["pact","lost","ending","pause","return","settings","controls"]
const MAIN_MENU := "res://scenes/main/main.tscn"
var world
var book: Journal
var page: Control
var mode := ""
var dialogue := ""
var actions: Array[Button] = []
var by_fire := false
var status: Label
var reader:TalkPanel
var from_pause:=false
var from_bag:=false
var view:Control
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
	reader=null
	view=null
	status = null
	if dialogue != "":
		EventBus.dialogue_finished.emit(dialogue)
		dialogue = ""

func close() -> void:
	_clear()
	mode = ""
	Settings.show_pointer(false)
	if by_fire: _fire_audio(false)
	by_fire = false
	from_pause = false
	from_bag = false
	world.hud.panel.visible = true
	get_tree().paused = false
	GameManager.state = GameManager.GameState.PLAYING

func _begin(key: String, title: String, subtitle := "") -> void:
	_clear()
	mode = key
	Settings.show_pointer(true)
	world.hud.panel.hide()
	get_tree().paused = true
	page = Control.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(page)
	page.size=Vector2(1280,720)
	if key=="map":
		GameManager.play_sfx("unfold",-6.)
		Ui.unveil(page,Vector2.ZERO,0,.27,.25)
		return
	if key in ["pact","lost","ending","traveller","rite","bargain"]:return
	if key in ["hearth","fires"]:
		StillLife.install(page,preload("res://assets/art/hollows/shelter.png"),StillLife.HEARTH,Vector2(791,479))
		Ui.shade(page,Rect2(0,0,647,720),Color("060608db"),Color("08070900"),Vector2.RIGHT)
		Ui.unveil(page,Vector2.ZERO,0,.34,.19)
		return
	if key=="pause":
		Ui.shade(page,Rect2(0,0,1280,720),Color("030608fa"),Color("060c1160"),Vector2.RIGHT)
		Ui.shade(page,Rect2(0,407,1280,313),Color("06090e00"),Color("05080dee"))
		GameManager.play_sfx("pause",-6)
	else:
		if key=="talk":Ui.fill(page,Rect2(0,0,1280,720),Color("04081031"))
		else:
			Ui.shade(page,Rect2(0,0,1280,720),Color("030709fb"),Color("0c1116ec"),Vector2.RIGHT)
			Ui.shade(page,Rect2(0,0,1280,456),Color("141c1f82"),Color("05060800"))
			Ui.unveil(page,Vector2.ZERO,0,.21,.31)
		if key=="bag":GameManager.play_sfx("paper",-8.)
	if key in ["shop","cart","letters"]:
		Ui.heading(page,title,Rect2(91,36,574,77),50)
		if subtitle!="":Ui.label(page,subtitle,Rect2(531,60,657,40),18,Ui.GOLD,Ui.RIGHT)
		Ui.rule(page,Vector2(94,125),1092)
		Ui.label(page,"方向键选择      K 确认      Esc 返回",Rect2(635,646,550,35),16,Ui.FOG,Ui.RIGHT)

func _option(line: String, box: Rect2, callback: Callable, disabled := false, role := "plain", left := false) -> Button:
	var b := Ui.button(page,line,box,callback,18)
	if mode in COMPACT_PAGES or left or role!="plain":
		MenuStyle.action(b,role,left)
	b.disabled = disabled
	actions.append(b)
	Ui.bound_focus(actions)
	if not disabled and get_viewport().gui_get_focus_owner() == null:
		b.grab_focus()
	return b

func offer(key:String,preview:=true)->void:
	_begin("bargain" if preview else "rite","")
	view=preload("res://scripts/expedition/ritual.gd").new()
	page.add_child(view)
	view.build(self,key,preview)

func after_rite(key:String)->void:
	if mode!="rite" or view.key!=key:return
	close()
	world.hero.safety_timer=maxf(world.hero.safety_timer,.71)
	var color:Color=preload("res://scripts/expedition/ritual.gd").Rows[key][1]
	Art.sparks(world.stage,world.hero.position-Vector2(0,7),color,22,106)
	world.camera.shake(2.3,.17)
	world.lens.punch(world.hero.position,.49,color)
	match key:
		"vision":
			world.hud.tell("石眼睁开了    ·    沿着灯火往上走")
			world.story._talk("voice","altar")
		"graft","regulator":
			GameManager.play_sfx("steam")
			world.hud.tell("矿车已通汽    ·    在地面按 Shift 高跳" if key=="graft" else "矿车已通汽    ·    按 Shift 冲刺")
		"alliance","covenant":
			world.hud.tell("得到护心铜片    ·    新房间抵挡一次伤害" if key=="alliance" else "接受共生    ·    第三击和下劈增强")

func traveller(side:=0,confirm:=false)->void:
	_begin("traveller","")
	view=preload("res://scripts/expedition/fork.gd").new()
	page.add_child(view)
	view.present(self,side,confirm)

func _back() -> void:
	if mode=="traveller":
		view.back()
	elif mode in ["settings","return","controls"]:
		pause_page()
	elif mode=="letters" or (mode in ["map","tasks"] and from_bag):
		pack()
	elif mode in ["bag","map","tasks","fires"] and by_fire:
		hearth_page()
	elif mode in ["map","bag","tasks"] and from_pause:
		pause_page()
	else:
		close()

func _input(event: InputEvent) -> void:
	if returning_to_menu or not event is InputEventKey or not event.pressed or event.echo or world == null:
		return
	if mode in ["waking","rite"]:
		get_viewport().set_input_as_handled()
		return
	if page and page.has_node("KeyBindings"):return
	var code:int=Settings.keys.code(event)
	var keys=Settings.keys.codes
	if mode == "":
		if world.travelling or world.hud.opening or world.dying:
			return
		if code==KEY_ESCAPE:pause_page()
		elif code==keys.bag:pack()
		elif code==keys.map:map_page()
		elif code==keys.tasks:tasks()
		elif code==keys.pointer:Settings.toggle_pointer()
		else:return
	elif code == KEY_ESCAPE:
		if mode not in ["pact","lost"]:
			_back()
	elif mode=="talk" and reader and reader.active and code in [keys.interact,KEY_ENTER,KEY_SPACE]:
		reader.finish()
	elif code == keys.interact:
		var viewport := get_viewport()
		var b := viewport.gui_get_focus_owner() as Button
		# 确认键先消费，再执行可换页或换场景的回调。
		viewport.set_input_as_handled()
		if b and not b.disabled and page.is_ancestor_of(b):
			b.pressed.emit()
		return
	elif code == keys.map and mode in ["bag","map"]:
		if mode=="map": _back()
		else: map_page()
	elif code == keys.tasks and mode in ["bag","tasks"]:
		if mode=="tasks":_back()
		else:tasks()
	elif code == keys.bag and mode=="bag":
		_back()
	else:
		return
	get_viewport().set_input_as_handled()

func pact() -> void:
	_begin("pact","")
	get_tree().paused=false
	view=preload("res://scripts/expedition/last_breath.gd").new()
	page.add_child(view)
	view.present(self)

func _refuse() -> void:
	if mode!="pact":return
	_begin("lost","")
	GameManager.state = GameManager.GameState.ENDING
	GameManager.play_sfx("last_beat")
	var fade:=Ui.fill(page,Rect2(0,0,1280,720),Color("010305"))
	Ui.unveil(fade,Vector2.ZERO,0,1.73)
	var last:=Ui.heading(page,"雨声停了。",Rect2(120,248,1040,82),54,Ui.PAPER,Ui.CENTER)
	Ui.unveil(last,Vector2(0,4),1.01,1.1)
	var word:=Ui.label(page,"落 钟 井       /       旅 途 终 止",Rect2(220,365,840,34),18,Ui.GOLD,Ui.CENTER)
	Ui.unveil(word,Vector2.ZERO,1.58,.94)
	var home:=_option("返回主菜单",Rect2(506,495,268,58),_main.bind(false))
	Ui.unveil(home,Vector2.ZERO,1.97,.42)

func ask(title: String, text: String, choices: Array, portrait: String, speech := "story") -> void:
	_begin("talk","")
	dialogue = speech
	EventBus.dialogue_started.emit(dialogue)
	reader=TalkPanel.new()
	page.add_child(reader)
	reader.present(title,text,portrait,speech=="knock")
	var span:=minf(273.,835./maxi(1,choices.size()))
	for i in range(choices.size()):
		var b:=_option(choices[i][0],Rect2(377+i*span,608,span-24,49),world.story.choose.bind(choices[i][1]))
		if speech!="knock":Ui.unveil(b,Vector2(0,8),.08+i*.04,.23,.23)
	_row(actions)
	Ui.label(page,"K 确认     Esc 离开",Rect2(885,665,305,25),14,Color(Ui.FOG,.74),Ui.RIGHT)

func _row(items:Array[Button])->void:
	for b in items:
		if b.disabled:continue
		b.focus_neighbor_right=b.focus_next
		b.focus_neighbor_left=b.focus_previous

func shop(message := "") -> void:
	_begin("shop","工坊货架")
	_resources()
	for i in range(Shop.STOCK.size()):
		var id: String = Shop.STOCK.keys()[i]
		var info: Dictionary = Shop.item_info(id,book)
		var y := 153 + 83*i
		Ui.picture(page,Icons.get_icon(info.icon),Rect2(103,y+8,50,50))
		Ui.label(page,info.name,Rect2(174,y,214,64),21)
		Ui.label(page,info.desc,Rect2(394,y,478,64),17,Ui.FOG)
		var reason := Shop.reject(id,book)
		var price := Shop.price(id,book)
		var shortage := reason in ["缺少灯芯","晶矿不足","铜币不足","残肢不足"]
		if shortage:
			Ui.label(page,price,Rect2(902,y+1,278,31),17,Ui.PAPER,Ui.CENTER)
		var bounds := Rect2(902,y+32,278,29) if shortage else Rect2(902,y+9,278,46)
		var button := _option(price if reason=="" else reason,bounds,_buy.bind(id),reason!="")
		if shortage:
			button.add_theme_font_size_override("font_size",15)
			button.add_theme_color_override("font_disabled_color",Ui.DANGER)
		Ui.fill(page,Rect2(97,y+74,1083,1),Ui.LINE)
	Ui.label(page,message,Rect2(315,602,650,46),18,Ui.SEA)
	_option("离开",Rect2(99,602,161,46),close)

func _buy(id: String) -> void:
	var bought_name := str(Shop.item_info(id,book).name)
	if Shop.buy(id,book):
		world.checkpoint()
		GameManager.play_sfx("coins",-4.)
		var note := "换得四枚铜币" if id=="sell" else "已锻造为 "+bought_name if id=="forged" else "收下了"+bought_name
		shop(note)
		var index:=Shop.STOCK.keys().find(id)
		if not actions[index].disabled:actions[index].grab_focus()

func _resources() -> void:
	var rows := [["coins","铜币",book.coins],["ore","晶矿",book.ore],["limb","残肢",GameManager.monster_limb_count],["wick","灯芯",book.wick]]
	var end := 1187.0
	for i in range(rows.size()-1,-1,-1):
		var row: Array = rows[i]
		var line := "%s  %d" % [row[1], row[2]]
		var width := ceilf(Ui.FONT.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x)+4.
		Ui.label(page,line,Rect2(end-width,59,width,40),17,Ui.GOLD,Ui.RIGHT)
		Ui.picture(page,Icons.get_icon(row[0]),Rect2(end-width-42,61,35,35))
		end -= maxf(130.,width+63.)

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

func _fire_audio(active:bool)->void:
	var audio:=GameManager.get_node_or_null("AudioDirector")
	if audio:audio.set_hearth(active)

func hearth_page()->void:
	_fire_audio(true)
	by_fire=true
	from_bag=false
	_begin("hearth","")
	Ui.label(page,"歇  脚     /     "+Atlas.area(book.room),Rect2(103,75,421,41),17,Ui.GOLD)
	var nameplate:=Ui.heading(page,Atlas.title(book.room),Rect2(92,113,543,90),67)
	Ui.unveil(nameplate,Vector2(-12,3),.04)
	var effect:="生命已回满。"
	if book.has("echo"):effect+="  铜片又暖了起来。"
	elif book.has("ember"):effect+="  灯草药剂已经补足。"
	Ui.label(page,effect,Rect2(104,214,493,41),19,Ui.PAPER)
	for i in world.hero.MAX_HP:
		Ui.picture(page,Icons.get_icon("life"),Rect2(104+30*i,261,23,31))
	Ui.label(page,"药剂   %d / 5"%book.tonics,Rect2(277,259,176,34),17,Ui.SEA)
	var choices:=[["继续旅程",close],["打开行囊",pack],["查看地图",map_page],["选择复生点",_fires],["保存进度",_save]]
	for i in choices.size():
		var row:Array=choices[i]
		var b:=_option(row[0],Rect2(139,315+i*53,274,44),row[1],false,"primary" if i==0 else "plain",true)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size",22)
		Ui.unveil(b,Vector2(-15,0),.047*i,.34,.13)
	status=Ui.label(page,"复生点　"+Atlas.title(book.hearth if book.hearth!="" else book.room),Rect2(105,590,477,43),17,Ui.GOLD)
	Ui.label(page,"Esc  离开火堆",Rect2(104,643,314,33),15,Ui.FOG)

func _fires()->void:
	_begin("fires","")
	Ui.label(page,"火 堆     /     旅 记",Rect2(103,75,421,41),17,Ui.GOLD)
	Ui.heading(page,"选择复生点",Rect2(95,111,552,90),61)
	Ui.label(page,"第一次遇见新火堆时，会改在新火堆旁醒来。",Rect2(104,218,583,41),18,Ui.PAPER)
	var i:=0
	for room in Journal.FIRES:
		if not book.knows_fire(room):continue
		var chosen:bool=room==book.hearth
		var caption:=Atlas.title(room)+("    ·    当前" if chosen else "")
		var b:=_option(caption,Rect2(126,285+54*i,441,48),_select_fire.bind(room),chosen,"primary" if chosen else "plain",true)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		Ui.unveil(b,Vector2(-13,0),.041*i)
		i+=1
	_option("返回",Rect2(126,581,210,47),hearth_page,false,"plain",true)
	Ui.label(page,"只改变复生地点，留在原地。",Rect2(105,647,441,34),16,Ui.FOG)

func _select_fire(room:String)->void:
	if mode!="fires" or not book.choose_fire(room):return
	world.checkpoint()
	GameManager.play_sfx("first_light",-5.)
	hearth_page()

func pack(rest:=false)->void:
	if rest:
		hearth_page()
		return
	from_pause=from_pause or mode=="pause"
	from_bag=false
	_begin("bag","")
	var inventory:=Inventory.new()
	page.add_child(inventory)
	inventory.populate(self)
	_option("返回",Rect2(97,589,152,51),_back)
	_option("查看地图",Rect2(293,589,166,51),map_page)
	_option("饮用药剂",Rect2(499,589,166,51),_drink,book.tonics<=0 or world.hero.hp>=world.hero.MAX_HP or world.heal_delay>0)
	_option("保存进度",Rect2(702,589,172,51),_save)
	status=Ui.label(page,"",Rect2(904,589,275,51),16,Ui.SEA)
	Ui.label(page,"L  任务线索        K  使用或阅读        Esc  返回",Rect2(376,658,762,33),15,Ui.FOG,Ui.RIGHT)
	inventory.connect_row(actions)

func show_letters()->void:
	_begin("letters","交班残页","守灯街的旧事")
	var slips:Dictionary=world.story.SLIPS
	for i in Journal.SLIPS.size():
		var id:String=Journal.SLIPS[i]
		var owned:=book.has(id)
		var y:=144+i*146
		Ui.picture(page,Icons.get_icon("letter"),Rect2(115,y+26,71,67)).modulate=Color.WHITE if owned else Color("5a6064")
		Ui.label(page,slips[id][0] if owned else "尚未找到",Rect2(224,y,859,42),23,Ui.GOLD if owned else Ui.FOG)
		Ui.label(page,slips[id][1] if owned else ["井底","街灯下","空矿车里"][i],Rect2(224,y+40,873,77),19,Ui.PAPER,HORIZONTAL_ALIGNMENT_LEFT,true)
	_option("收起残页",Rect2(105,600,192,51),pack)

func _drink() -> void:
	close()
	world.drink()

func tasks()->void:
	from_bag=mode=="bag"
	from_pause=from_pause or mode=="pause"
	_begin("tasks","")
	GameManager.play_sfx("ink",-7.)
	view=preload("res://scripts/expedition/quest_log.gd").new()
	page.add_child(view)
	view.build(self)

func map_page() -> void:
	from_bag=mode=="bag"
	from_pause=from_pause or mode=="pause"
	_begin("map","井下舆图","已探索    %d / %d" % [book.visited.size(),Atlas.ROOMS.size()])
	view=Chart.new()
	page.add_child(view)
	book.trail.explore(world.stage.plan,world.hero.position,not book.has("vision"))
	view.build(book,world.hero.position)
	_option(Settings.keys.name_for("map")+"  收起",Rect2(1091,641,136,47),_back)

func pause_page()->void:
	from_pause=false
	from_bag=false
	_begin("pause","暂停")
	var mark:=Ui.heading(page,"暂停",Rect2(93,51,380,103),76)
	Ui.unveil(mark,Vector2(-28,0),0,.29,.08)
	Ui.label(page,"第 一 幕     落 钟 井",Rect2(106,152,325,43),16,MenuStyle.COPPER)
	var rows:=[["继续游戏",close],["保存进度",_save],["查看旅记",pack],["井下舆图",map_page],["任务线索",tasks],["操作提示",_controls],["画面和声音",settings],["返回主菜单",_return_prompt]]
	for i in rows.size():
		var b:=_option(rows[i][0],Rect2(135,207+i*51,279,42),rows[i][1],false,"primary" if i==0 else "quiet" if i>=5 else "plain",true)
		b.add_theme_font_size_override("font_size",22 if i<5 else 20)
		Ui.unveil(b,Vector2(-36,0),.018*i,.24,.12)
	var loc:=Ui.heading(page,Atlas.title(book.room),Rect2(628,409,546,99),59,Ui.PAPER,Ui.RIGHT)
	Ui.unveil(loc,Vector2(0,-14),.02)
	Ui.label(page,Atlas.area(book.room)+"      "+MenuStyle.time_label(book.elapsed),Rect2(623,507,543,42),18,Ui.GOLD,Ui.RIGHT)
	Ui.shade(page,Rect2(607,565,559,1),Color(Ui.GOLD,0.),Color(Ui.GOLD,.62),Vector2.RIGHT)
	Ui.label(page,book.objective(),Rect2(524,575,642,52),18,Ui.FOG,Ui.RIGHT,true)
	status=Ui.label(page,"存档 %02d"%(GameManager.active_slot+1),Rect2(104,630,446,41),16,Ui.SEA)
	MenuStyle.footer(page,"Esc 继续      K 确认")

func _controls() -> void:
	_begin("controls","操作提示")
	MenuStyle.header(page,"操作提示")
	MenuStyle.controls(page)
	_option("返回",Rect2(112,616,170,48),pause_page,false,"quiet")
	MenuStyle.footer(page,"Esc 返回")

func settings() -> void:
	_begin("settings","画面和声音")
	MenuStyle.header(page,"画面和声音")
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
	_begin("ending","")
	StillLife.install(page,preload("res://assets/art/hollows/lantern_title.png"),StillLife.TITLE,Vector2(822,455))
	Ui.fill(page,Rect2(0,0,1280,720),Color("040a0ed8"))
	Ui.unveil(page,Vector2.ZERO,0,.58)
	GameManager.play_sfx("echo_answer")
	GameManager.state = GameManager.GameState.ENDING
	Ui.label(page,"第 一 幕    /    落 钟 井",Rect2(340,125,600,42),18,Ui.GOLD,Ui.CENTER)
	Ui.rule(page,Vector2(501,192),278)
	var lead := "最后一扇铁门升起时，守灯街的灯一盏接一盏地亮了。"
	if book.has("covenant"):
		lead = "汽笛没有响。礼堂的石眼，倒是一齐朝我转了过来。"
	if book.has("relic"):
		lead = "我把三块名牌摁进井壁。升降机里传出了第四个人的脚步声。"
	var last := "隔着铁栅，有人用父亲的声音叫了我的小名。"
	if book.has("echo"): last="父亲的声音叫我开门。隔着铁栅，我听见了三声短响。"
	Ui.label(page,lead+"\n"+last,Rect2(169,225,942,122),23,Ui.PAPER,Ui.CENTER,true)
	Ui.label(page,"后续内容敬请期待",Rect2(215,373,850,77),36,Ui.GOLD,Ui.CENTER)
	Ui.label(page,"已探索 %d 处      交班残页 %d / 3      %s" % [book.visited.size(),book.tally(Journal.SLIPS),Ui.clock(book.elapsed)],Rect2(265,465,750,50),17,Ui.FOG,Ui.CENTER)
	_option("返回井下",Rect2(388,553,231,52),close)
	_option("返回主菜单",Rect2(661,553,231,52),_main.bind(false))
