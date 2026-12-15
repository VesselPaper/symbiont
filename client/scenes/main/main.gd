extends Node2D
## 存档的读取、校验和备份均由 SaveSystem 负责，菜单只选择目标。
const Ui=preload("res://components/folio.gd")
const Options=preload("res://components/options.gd")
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
		Ui.fill(menu,Rect2(0,0,1280,720),Color("050d19e6"))

func _button(line:String,box:Rect2,action:Callable,disabled:=false) -> Button:
	var b:=Ui.button(menu,line,box,action,20)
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
	var latest:=_latest_save_slot()
	var title:=Ui.label(menu,"共生之缚",Rect2(114,96,495,101),72)
	title.name="Title"
	Ui.label(menu,"S  Y  M  B  I  O  N  T",Rect2(121,200,396,41),20,Ui.GOLD)
	Ui.rule(menu,Vector2(122,264),284,Color("dcc18c99"))
	var cont:=_button("继续游戏",Rect2(120,300,284,50),_on_continue_pressed,latest<0)
	cont.name="ContinueButton"
	cont.visible=latest>=0
	var y:=356 if latest>=0 else 301
	_button("开始新游戏",Rect2(120,y,284,50),_on_start_pressed).name="StartButton"
	_button("存档管理",Rect2(120,y+54,284,50),_slots).name="SlotsButton"
	_button("声音设置",Rect2(120,y+108,284,50),_settings)
	_button("井下手册",Rect2(120,y+162,284,50),_guide).name="GuideButton"
	_button("退出",Rect2(120,y+216,284,50),_on_quit_pressed).name="QuitButton"
	Ui.label(menu,"第一幕     落钟井",Rect2(122,635,384,47),16,Ui.FOG)
	Ui.label(menu,"↑ ↓  选择       K  确认",Rect2(832,642,375,37),15,Ui.FOG,Ui.RIGHT)
	for b in buttons:
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_stylebox_override("normal",Ui.style(Color.TRANSPARENT,Color.TRANSPARENT))
		b.add_theme_stylebox_override("hover",Ui.style(Color("b0945722"),Color.TRANSPARENT))
		var focus:=Ui.style(Color("e1b77d15"),Ui.GOLD,0,0)
		focus.border_width_left=3
		b.add_theme_stylebox_override("focus",focus)

func _guide() -> void:
	_show("guide")
	Ui.label(menu,"井下手册",Rect2(115,59,650,73),42)
	Ui.label(menu,"第一幕    落钟井",Rect2(811,72,351,52),19,Ui.GOLD,Ui.RIGHT)
	Ui.rule(menu,Vector2(118,148),1044)
	var rows := [
		["A  D    /    空格","移动和跳跃","在薄台上按 S 加空格穿到下层。"],
		["J    /    S  +  J","出招","连按三次接横劈、上挑、前刺。按住 S 可向下劈。"],
		["空中按 J","借力弹起","落向敌人时出手。命中后会向上弹起。"],
		["K    /    Q","互动和补给","靠近火堆按 K 休息。按 Q 饮用一瓶药剂。"],
		["Shift","移动能力","修好泵房后可获得冲刺，或选择改造双腿高跳。"],
		["M    /    Tab    /    Esc","查看旅途","查看地图、翻开旅记，或暂停后保存进度。"]]
	for i in rows.size():
		var y := 171+i*62
		Ui.label(menu,rows[i][0],Rect2(122,y,235,49),20,Ui.SEA)
		Ui.label(menu,rows[i][1],Rect2(385,y,180,49),21,Ui.GOLD)
		Ui.label(menu,rows[i][2],Rect2(563,y,610,49),19)
	Ui.rule(menu,Vector2(118,557),1044)
	_button("返回",Rect2(117,591,216,50),_home)
	Ui.label(menu,"初次落井，沿右侧的灯火寻找旧剑。",Rect2(551,593,612,48),18,Ui.FOG,Ui.RIGHT)

func _settings() -> void:
	_show("settings")
	Ui.label(menu,"声音设置",Rect2(159,75,422,69),38)
	Options.build(menu)
	_button("返回",Rect2(175,546,227,50),_home)

func _slots() -> void:
	_show("slots")
	Ui.label(menu,"存档管理",Rect2(107,64,618,65),35)
	_button("切换到单存档" if Settings.multi_save else "启用三存档",Rect2(910,70,254,50),_toggle)
	Ui.rule(menu,Vector2(110,151),1054)
	for i in range(SaveSystem.slot_count()):
		var data:=SaveSystem._peek(i)
		var y:=183+i*124
		var taken:=SaveSystem.occupied(i)
		var label:="空槽位" if not taken else "存档损坏"
		var info:=""
		if not data.is_empty():
			var progress:Dictionary=data.game_progress
			var exp:Dictionary=progress.expedition
			label=Atlas.title(exp.room)
			info=SaveSystem.slot_summary(i)
			info+="     "+Ui.clock(float(exp.get("elapsed",0)))
			if SaveSystem._file_data(SaveSystem._save_path(i)).is_empty(): label+="  ·  从备份恢复"
		Ui.label(menu,"%02d     %s"%[i+1,label],Rect2(114,y,526,41),22,Ui.GOLD)
		Ui.label(menu,info,Rect2(114,y+41,525,34),16,Ui.FOG)
		_button("读取",Rect2(658,y+8,142,48),_load_game.bind(i),data.is_empty())
		_button("新旅程",Rect2(832,y+8,146,48),_confirm.bind(i,false))
		_button("删除",Rect2(1010,y+8,145,48),_confirm.bind(i,true),not taken)
	_button("返回",Rect2(106,587,189,50),_home)
	Ui.label(menu,"手动保存和自动保存都使用当前槽位。切换模式不会删除其他槽位。",Rect2(357,585,833,51),16,Ui.FOG)

func _toggle() -> void:
	Settings.set_multi_save(not Settings.multi_save)
	_slots()

func _confirm(slot:int,erase:bool) -> void:
	if not SaveSystem.occupied(slot):
		_new(slot)
		return
	_show("confirm")
	var msg:="删除本地存档和备份" if erase else "新旅程将覆盖这个槽位的进度"
	Ui.label(menu,msg,Rect2(181,197,992,80),33)
	Ui.label(menu,SaveSystem.slot_summary(slot),Rect2(185,288,906,41),20,Ui.GOLD)
	_button("取消",Rect2(185,395,236,56),_slots)
	_button("确认删除" if erase else "确认开始",Rect2(455,395,236,56),_delete.bind(slot) if erase else _new.bind(slot))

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
		_home()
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
