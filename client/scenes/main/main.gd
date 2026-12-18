extends Node2D
## 存档的读取、校验和备份均由 SaveSystem 负责，菜单只选择目标。
const Ui=preload("res://components/folio.gd")
const Options=preload("res://components/options.gd")
const MenuStyle=preload("res://components/menu_style.gd")
const Atlas=preload("res://scripts/expedition/atlas.gd")
const Art=preload("res://components/art_util.gd")
const PROLOGUE="res://scenes/world/prologue.tscn"
var _leaving:=false
var ui:=CanvasLayer.new()
var menu: Control
var buttons: Array[Button]=[]
var page:=""
var last_focus: Button
var mist: Sprite2D
var age:=0.0

func _ready() -> void:
	GameManager.state=GameManager.GameState.MAIN_MENU
	EventBus.log_event("boot",{"state":"main_menu"})
	ui.name="MenuUI"
	add_child(ui)
	Ui.picture(ui,preload("res://assets/art/hollows/title.png"),Rect2(0,0,1280,720)).stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	Ui.shade(ui,Rect2(0,0,832,720),Color("030c17d1"),Color("030c1700"),Vector2.RIGHT)
	mist=Sprite2D.new()
	mist.texture=Art.radial_texture(256)
	mist.scale=Vector2(3.3,1.4)
	mist.modulate=Color("9fdcda2c")
	ui.add_child(mist)
	var motes:=CPUParticles2D.new()
	motes.position=Vector2(857,541)
	motes.emission_shape=CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	motes.emission_rect_extents=Vector2(432,239)
	motes.amount=57
	motes.lifetime=8
	motes.preprocess=8
	motes.texture=Art.radial_texture(8)
	motes.scale_amount_min=0.26
	motes.scale_amount_max=0.72
	motes.direction=Vector2(-0.6,-1)
	motes.gravity=Vector2.ZERO
	motes.initial_velocity_min=11
	motes.initial_velocity_max=34
	motes.color=Color("ffdda2c0")
	ui.add_child(motes)
	_home()

func _process(delta: float) -> void:
	age+=delta
	mist.position=Vector2(798+sin(age*0.23)*81,475+cos(age*0.38)*23)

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
		Ui.fill(menu,Rect2(0,0,1280,720),Color("07101be8"))

func _button(line:String,box:Rect2,action:Callable,disabled:=false,role:="plain",left:=false) -> Button:
	var b:=Ui.button(menu,line,box,action,19)
	MenuStyle.action(b,role,left)
	b.disabled=disabled
	b.focus_entered.connect(_focus.bind(b))
	buttons.append(b)
	Ui.bound_focus(buttons)
	if not disabled and get_viewport().gui_get_focus_owner()==null:
		b.grab_focus()
	return b

func _focus(b:Button) -> void:
	if is_instance_valid(last_focus) and last_focus!=b:
		GameManager.play_sfx("ui_hover",-11)
	last_focus=b

func _home() -> void:
	_show("home")
	var latest := _latest_save_slot()
	MenuStyle.plate(menu,Rect2(82,70,416,571),Color("0d1823e8"),Color("927858a8"))
	Ui.fill(menu,Rect2(108,92,45,2),MenuStyle.COPPER)
	var title := Ui.label(menu,"共生之缚",Rect2(112,111,360,96),64)
	title.name = "Title"
	var chapter := "第一幕 · 落钟井"
	if latest >= 0:
		var data := SaveSystem._peek(latest)
		chapter = "上次停在 · " + Atlas.title(data.game_progress.expedition.room)
	Ui.label(menu,chapter,Rect2(116,209,348,40),18,MenuStyle.COPPER)
	var y := 268
	var cont := _button("继续游戏",Rect2(116,y,348,48),_on_continue_pressed,latest<0,"primary",true)
	cont.name = "ContinueButton"
	cont.visible = latest >= 0
	if latest >= 0:
		y += 55
	_button("开始新游戏",Rect2(116,y,348,48),_on_start_pressed,false,"plain" if latest>=0 else "primary",true).name="StartButton"
	_button("存档管理",Rect2(116,y+55,348,48),_slots,false,"plain",true).name="SlotsButton"
	_button("声音设置",Rect2(116,y+110,348,43),_settings,false,"quiet",true)
	var guide := _button("井下手册",Rect2(116,y+160,166,43),_guide,false,"quiet")
	guide.name = "GuideButton"
	var quit_btn := _button("退出",Rect2(298,y+160,166,43),_on_quit_pressed,false,"quiet")
	quit_btn.name = "QuitButton"
	guide.focus_neighbor_right = guide.get_path_to(quit_btn)
	quit_btn.focus_neighbor_left = quit_btn.get_path_to(guide)
	Ui.bound_focus(buttons)
	Ui.label(menu,"方向键 / WASD 选择  ·  K 确认",Rect2(116,588,348,27),15,MenuStyle.QUIET)

func _guide() -> void:
	_show("guide")
	MenuStyle.header(menu,"井下手册","初次落井，沿灯火寻找旧剑。")
	MenuStyle.controls(menu)
	_button("返回",Rect2(112,616,160,48),_home,false,"quiet")
	MenuStyle.footer(menu,"Esc 返回")

func _settings() -> void:
	_show("settings")
	MenuStyle.header(menu,"声音设置")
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
		MenuStyle.plate(menu,Rect2(131,y+22,62,62),Color("222c35"),Color("a1855e"))
		Ui.label(menu,"%02d" % (i+1),Rect2(132,y+23,60,60),25,MenuStyle.COPPER,Ui.CENTER)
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
			MenuStyle.plate(menu,Rect2(654,y+16,103,31),Color("302a26"),Color("867055"))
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
	if event.keycode==KEY_ESCAPE and page!="home":
		if page=="confirm": _slots()
		else: _home()
	elif event.keycode==KEY_K:
		var b:=get_viewport().gui_get_focus_owner() as Button
		if b and not b.disabled: b.pressed.emit()
	else: return
	get_viewport().set_input_as_handled()

func _enter_scene(path:String) -> void:
	_leaving=true
	for b in buttons: b.disabled=true
	GameManager.play_sfx("ui",-7)
	var curtain:=Ui.fill(ui,Rect2(0,0,1280,720),Color.BLACK)
	curtain.modulate.a=0.0
	var tw:=create_tween()
	tw.tween_property(curtain,"modulate:a",1,0.36)
	tw.tween_callback(get_tree().change_scene_to_file.bind(path))
