extends Node2D
## 存档的读取、校验和备份均由 SaveSystem 负责，菜单只选择目标。
const Ui=preload("res://components/folio.gd")
const Options=preload("res://components/options.gd")
const MenuStyle=preload("res://components/menu_style.gd")
const Atlas=preload("res://scripts/expedition/atlas.gd")
const Ambience=preload("res://components/still_life.gd")
const Icons=preload("res://components/relic_icons.gd")
const PROLOGUE="res://scenes/world/prologue.tscn"
var _leaving:=false
var ui:=CanvasLayer.new()
var menu: Control
var buttons: Array[Button]=[]
var page:=""

func _ready() -> void:
	Settings.show_pointer(true)
	GameManager.state=GameManager.GameState.MAIN_MENU
	EventBus.log_event("boot",{"state":"main_menu"})
	ui.name="MenuUI"
	add_child(ui)
	Ambience.install(ui,preload("res://assets/art/hollows/lantern_title.png"),Ambience.TITLE,Vector2(902,514))
	_home()

func _show(key:String) -> void:
	if menu:
		ui.remove_child(menu)
		menu.queue_free()
	buttons.clear()
	menu=Control.new()
	menu.name="Menu"
	ui.add_child(menu)
	page=key
	if key!="home":
		Ui.shade(menu,Rect2(0,0,1280,720),Color("04090af7"),Color("01080cd7"),Vector2.RIGHT)
		Ui.unveil(menu,Vector2(0,8),0,.23,.28)

func _button(line:String,box:Rect2,action:Callable,disabled:=false,role:="plain",left:=false) -> Button:
	var b:=Ui.button(menu,line,box,action,19)
	MenuStyle.action(b,role,left)
	b.disabled=disabled
	if page=="home":
		b.add_theme_font_size_override("font_size",22 if role!="quiet" else 19)
		Ui.unveil(b,Vector2(-19,0),.054+.031*buttons.size(),.31,.28)
	buttons.append(b)
	Ui.bound_focus(buttons)
	if not disabled and get_viewport().gui_get_focus_owner()==null:
		b.grab_focus()
	return b

func _home()->void:
	_show("home")
	var latest:=_latest_save_slot()
	Ui.shade(menu,Rect2(0,0,630,720),Color("04060998"),Color("03090b00"),Vector2.RIGHT)
	var title:=Ui.heading(menu,"共生之缚",Rect2(76,71,505,130),105,Color("fff1d1"))
	title.name="Title"
	Ui.unveil(title,Vector2(0,13),0.,.61,.24)
	var logo:=Ui.label(menu,"S   Y   M   B   I   O   N   T",Rect2(103,195,378,35),16,MenuStyle.COPPER,Ui.CENTER)
	logo.add_theme_font_override("font",Ui.inscription())
	Ui.rule(menu,Vector2(117,241),350)
	var y:=279
	var cont:=_button("继续游戏",Rect2(145,y,263,46),_on_continue_pressed,latest<0,"primary",true)
	cont.name="ContinueButton"
	cont.visible=latest>=0
	if latest>=0:
		var data:=SaveSystem._peek(latest)
		Ui.label(menu,Atlas.title(data.game_progress.expedition.room),Rect2(283,y+6,230,35),16,MenuStyle.COPPER)
		y+=53
	_button("开始新游戏",Rect2(145,y,265,46),_on_start_pressed,false,"plain" if latest>=0 else "primary",true).name="StartButton"
	_button("存档管理",Rect2(145,y+53,265,46),_slots,false,"plain",true).name="SlotsButton"
	_button("画面和声音",Rect2(145,y+106,265,46),_settings,false,"plain",true)
	var guide:=_button("井下手册",Rect2(145,y+159,130,46),_guide,false,"quiet",true)
	guide.name="GuideButton"
	var leave:=_button("退出",Rect2(336,y+159,90,46),_on_quit_pressed,false,"quiet",true)
	leave.name="QuitButton"
	guide.focus_neighbor_right=guide.get_path_to(leave)
	leave.focus_neighbor_left=leave.get_path_to(guide)
	Ui.bound_focus(buttons)
	Ui.label(menu,"第 一 幕     落 钟 井",Rect2(99,627,350,42),17,MenuStyle.COPPER)
	Ui.label(menu,"方向键  选择      K  确认",Rect2(872,646,345,36),15,Ui.FOG,Ui.RIGHT)

func _guide() -> void:
	_show("guide")
	MenuStyle.header(menu,"井下手册","初次落井，沿灯火寻找旧剑。")
	MenuStyle.controls(menu)
	_button("返回",Rect2(112,616,160,48),_home,false,"quiet")
	MenuStyle.footer(menu,"Esc 返回")

func _settings() -> void:
	_show("settings")
	MenuStyle.header(menu,"画面和声音")
	var sliders := Options.build(menu)
	var back := _button("返回",Rect2(112,604,170,50),_home,false,"quiet")
	Options.wire_focus(sliders,back)
	MenuStyle.footer(menu,"← → / A D 调节  ·  自动保存")

func _slots() -> void:
	_show("slots")
	MenuStyle.header(menu,"存档","选择一段旅程，或从空位出发。")
	var recent := _latest_save_slot()
	var grid: Array[Array] = []
	for i in range(SaveSystem.slot_count()):
		var row_start := buttons.size()
		var data := SaveSystem._peek(i)
		var occupied := SaveSystem.occupied(i)
		var y := 185 + i*125
		MenuStyle.plate(menu,Rect2(112,y,1056,110),MenuStyle.CARD,MenuStyle.COPPER if i==recent else MenuStyle.EDGE)
		Ui.picture(menu,Icons.get_icon("lamp" if occupied else "spent"),Rect2(121,y+28,35,47)).modulate=Color.WHITE if occupied else Color("94999a")
		Ui.label(menu,"%02d" % (i+1),Rect2(157,y+23,51,60),25,MenuStyle.COPPER,Ui.CENTER)
		var heading := "空存档" if not occupied else "无法读取"
		var detail := "还没有开始旅程。" if not occupied else "可清除这份记录，或从头开始。"
		var tag := ""
		if not data.is_empty():
			var exp: Dictionary = data.game_progress.expedition
			var place := Atlas.title(exp.room)
			var label := str(data.get("name","")).strip_edges()
			heading = place if label.is_empty() else (label.left(16)+"…" if label.length()>16 else label)
			var elapsed := MenuStyle.time_label(float(exp.get("elapsed",0)))
			var stamp := MenuStyle.date_label(str(data.get("saved_at","")))
			detail = (place+"   ·   " if not label.is_empty() else "")+elapsed+("   ·   "+stamp if stamp!="" else "")
			if SaveSystem._file_data(SaveSystem._save_path(i)).is_empty():
				tag="备份可用"
			elif i==recent:
				tag="最近游玩"
		var name_label := Ui.label(menu,heading,Rect2(215,y+15,440,43),25)
		name_label.clip_text = true
		var meta := Ui.label(menu,detail,Rect2(216,y+61,550,28),16,MenuStyle.QUIET)
		meta.clip_text = true
		if tag!="":
			Ui.label(menu,tag,Rect2(655,y+16,101,31),14,MenuStyle.COPPER,Ui.CENTER)
		if not data.is_empty():
			_button("读档",Rect2(776,y+34,111,44),_load_game.bind(i),false,"primary")
		if occupied:
			_button("新旅程",Rect2(898,y+34,115,44),_confirm.bind(i,false))
			_button("删除",Rect2(1024,y+34,120,44),_confirm.bind(i,true),false,"quiet")
		else:
			_button("开始新游戏",Rect2(959,y+34,185,44),_confirm.bind(i,false),false,"primary")
		grid.append(buttons.slice(row_start))
	var toggle := _button("仅显示 1 份" if Settings.multi_save else "显示 3 份存档",Rect2(934,82,234,49),_toggle,false,"quiet")
	var back := _button("返回",Rect2(112,594,168,50),_home,false,"quiet")
	_slot_focus(grid,toggle,back)
	Ui.label(menu,"切换显示数量不会删除存档。",Rect2(299,597,600,45),17,MenuStyle.QUIET)
	MenuStyle.footer(menu,"方向键 / WASD 选择  ·  K 确认")

## 左右选同一份存档的操作，上下移到相邻存档的最近按键。
func _slot_focus(grid: Array[Array], top: Button, bottom: Button) -> void:
	for i in grid.size():
		var row := grid[i]
		for j in row.size():
			var button: Button = row[j]
			var up: Button = top if i==0 else _near_button(grid[i-1],button.position.x)
			var down: Button = bottom if i==grid.size()-1 else _near_button(grid[i+1],button.position.x)
			button.focus_neighbor_left = button.get_path_to(row[maxi(0,j-1)])
			button.focus_neighbor_right = button.get_path_to(row[mini(row.size()-1,j+1)])
			button.focus_neighbor_top = button.get_path_to(up)
			button.focus_neighbor_bottom = button.get_path_to(down)
	top.focus_neighbor_bottom = top.get_path_to(_near_button(grid[0],top.position.x))
	bottom.focus_neighbor_top = bottom.get_path_to(_near_button(grid[-1],bottom.position.x))

func _near_button(row: Array, x: float) -> Button:
	var best: Button = row[0]
	for candidate: Button in row:
		if absf(candidate.position.x-x) < absf(best.position.x-x):
			best = candidate
	return best

func _toggle() -> void:
	Settings.set_multi_save(not Settings.multi_save)
	_slots()

func _confirm(slot:int,erase:bool) -> void:
	if not SaveSystem.occupied(slot):
		if erase:
			_slots()
		else:
			_new(slot)
		return
	_show("confirm")
	MenuStyle.plate(menu,Rect2(297,179,686,346),MenuStyle.DECK,MenuStyle.COPPER)
	Ui.label(menu,"删除这段旅程？" if erase else "覆盖这段旅程？",Rect2(336,212,600,59),34)
	Ui.label(menu,"存档 %02d" % (slot+1),Rect2(338,275,553,31),18,MenuStyle.COPPER)
	Ui.rule(menu,Vector2(339,320),601)
	var line := "这份存档的进度和备份都会被删除。" if erase else "新的旅程会替换这份存档。"
	Ui.label(menu,line,Rect2(338,336,593,61),20,MenuStyle.QUIET)
	_button("取消",Rect2(338,428,185,51),_slots,false,"quiet")
	_button("确认删除" if erase else "开始新旅程",Rect2(730,428,209,51),_delete.bind(slot) if erase else _new.bind(slot),false,"danger")
	MenuStyle.footer(menu,"Esc 返回")

func _delete(slot:int) -> void:
	SaveSystem.delete_slot(slot)
	_slots()

func _latest_save_slot() -> int:
	return SaveSystem.latest()

func _on_start_pressed() -> void:
	if _leaving: return
	for i in range(SaveSystem.slot_count()):
		if not SaveSystem.occupied(i):
			_new(i)
			return
	if Settings.multi_save: _slots()
	else: _confirm(0,false)

func _new(slot:int) -> void:
	GameManager.active_slot=slot
	GameManager.start_new_game()
	_enter_scene(PROLOGUE)

func _on_continue_pressed() -> void:
	if not _leaving and _latest_save_slot()>=0:
		_load_game(_latest_save_slot())

func _load_game(slot:int) -> void:
	if not SaveSystem.load(slot):
		_slots()
		return
	GameManager.state=GameManager.GameState.PLAYING
	_enter_scene(Atlas.PLAY_SCENE)

func _on_quit_pressed() -> void:
	get_tree().quit()

func _input(event:InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or _leaving: return
	if menu and menu.has_node("KeyBindings"):return
	if event.keycode==KEY_ESCAPE and page!="home":
		if page=="confirm": _slots()
		else: _home()
	elif Settings.keys.matches(event,"interact"):
		var b:=get_viewport().gui_get_focus_owner() as Button
		if b and not b.disabled: b.pressed.emit()
	else: return
	get_viewport().set_input_as_handled()

func _enter_scene(path:String) -> void:
	_leaving=true
	for b in buttons: b.disabled=true
	var curtain:=Ui.fill(ui,Rect2(0,0,1280,720),Color.BLACK)
	curtain.modulate.a=0.0
	var tw:=create_tween()
	tw.tween_property(curtain,"modulate:a",1,0.36)
	tw.tween_callback(get_tree().change_scene_to_file.bind(path))
