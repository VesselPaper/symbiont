extends RefCounted
const Ui = preload("res://components/folio.gd")
const MenuStyle = preload("res://components/menu_style.gd")
static var _knob: ImageTexture

static func build(page: Control) -> Array[HSlider]:
	var sliders: Array[HSlider] = []
	var volumes := [Settings.master_volume,Settings.bgm_volume,Settings.sfx_volume]
	for i in range(3):
		var y := 173+91*i
		var panel := MenuStyle.plate(page,Rect2(112,y,1056,84))
		Ui.label(page,["总音量","背景音乐","游戏音效"][i],Rect2(138,y+12,202,56),23)
		var slider := HSlider.new()
		slider.position = Vector2(377,y+19)
		slider.size = Vector2(580,48)
		slider.step = 1
		slider.value = round(volumes[i]*100)
		slider.focus_mode = Control.FOCUS_ALL
		slider.add_theme_stylebox_override("slider",Ui.style(Color("090e16"),Color("726048"),1,3))
		slider.add_theme_stylebox_override("grabber_area",Ui.style(Color("795b3b"),Color("795b3b"),0,3))
		slider.add_theme_stylebox_override("grabber_area_highlight",Ui.style(Color("a78354"),Color("a78354"),0,3))
		for icon in ["grabber","grabber_highlight"]:
			slider.add_theme_icon_override(icon,_diamond())
		page.add_child(slider)
		slider.focus_entered.connect(func(): panel.add_theme_stylebox_override("panel",Ui.style(Color(MenuStyle.CARD,.32),MenuStyle.COPPER,1,0)))
		slider.focus_exited.connect(func(): panel.add_theme_stylebox_override("panel",Ui.style(Color(MenuStyle.CARD,.15),Color(MenuStyle.EDGE,.32),0,0)))
		sliders.append(slider)
		var line:=Ui.label(page,str(int(slider.value))+"%",Rect2(996,y+12,141,56),21,MenuStyle.COPPER,Ui.RIGHT)
		slider.value_changed.connect(_adjust.bind(i,line))
	Ui.label(page,"显示模式",Rect2(138,463,202,46),23)
	var display:=Ui.button(page,"全屏" if Settings.fullscreen else "窗口",Rect2(967,459,169,49),func():pass)
	display.name="Fullscreen"
	display.pressed.connect(_fullscreen.bind(display))
	Ui.label(page,"减弱冲击",Rect2(138,518,202,46),23)
	Ui.label(page,"降低震动、光闪和菜单位移",Rect2(377,522,518,42),18,Ui.FOG)
	var motion:=Ui.button(page,"已开启" if Settings.reduced_motion else "已关闭",Rect2(967,514,169,49),func():pass)
	motion.name="ReducedMotion"
	motion.pressed.connect(_motion.bind(motion))
	var bindings:=Ui.button(page,"键位设置",Rect2(366,604,195,50),func():pass)
	bindings.name="Keyboard"
	bindings.pressed.connect(_bindings.bind(page,bindings))
	return sliders

static func _bindings(page:Control,opener:Button)->void:
	if page.has_node("KeyBindings"):return
	var board:=preload("res://components/key_bindings.gd").new()
	board.open(page,opener)

static func _fullscreen(b:Button)->void:
	Settings.set_fullscreen(not Settings.fullscreen)
	b.text="全屏" if Settings.fullscreen else "窗口"

static func _motion(b:Button)->void:
	Settings.reduced_motion=not Settings.reduced_motion
	b.text="已开启" if Settings.reduced_motion else "已关闭"
	Settings.save_settings()

static func _diamond() -> ImageTexture:
	if _knob:
		return _knob
	var art := Image.create_empty(23,23,false,Image.FORMAT_RGBA8)
	art.fill(Color.TRANSPARENT)
	for y in range(23):
		for x in range(23):
			var d := absi(x-11)+absi(y-11)
			if d<=10:
				art.set_pixel(x,y,Color("f3d5a0") if d<8 else Color("b98651"))
	_knob = ImageTexture.create_from_image(art)
	return _knob

static func wire_focus(sliders: Array[HSlider], back: Button) -> void:
	var order: Array[Control] = []
	for slider in sliders:
		order.append(slider)
	order.append(back.get_parent().get_node("Fullscreen"))
	order.append(back.get_parent().get_node("ReducedMotion"))
	order.append(back.get_parent().get_node("Keyboard"))
	order.append(back)
	for i in order.size():
		var item := order[i]
		var prev := item.get_path_to(order[i-1])
		var next := item.get_path_to(order[(i+1)%order.size()])
		item.focus_neighbor_top = prev
		item.focus_neighbor_bottom = next
		item.focus_previous = prev
		item.focus_next = next
	if not sliders.is_empty():
		sliders[0].grab_focus()

static func _adjust(value: float,index: int,label: Label) -> void:
	label.text = str(int(value))+"%"
	match index:
		0: Settings.set_master_volume(value/100)
		1: Settings.set_bgm_volume(value/100)
		2: Settings.set_sfx_volume(value/100)
	Settings.save_settings()
