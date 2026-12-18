extends RefCounted
const Ui = preload("res://components/folio.gd")
const MenuStyle = preload("res://components/menu_style.gd")
static var _knob: ImageTexture

static func build(page: Control) -> Array[HSlider]:
	var sliders: Array[HSlider] = []
	var volumes := [Settings.master_volume,Settings.bgm_volume,Settings.sfx_volume]
	for i in range(3):
		var y := 189+117*i
		var panel := MenuStyle.plate(page,Rect2(112,y,1056,96))
		Ui.label(page,["总音量","背景音乐","游戏音效"][i],Rect2(138,y+19,202,56),23)
		var slider := HSlider.new()
		slider.position = Vector2(377,y+24)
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
		slider.focus_entered.connect(func(): panel.add_theme_stylebox_override("panel",Ui.style(MenuStyle.CARD,MenuStyle.COPPER,2,7)))
		slider.focus_exited.connect(func(): panel.add_theme_stylebox_override("panel",Ui.style(MenuStyle.CARD,MenuStyle.EDGE,1,7)))
		sliders.append(slider)
		var line:=Ui.label(page,str(int(slider.value))+"%",Rect2(996,y+19,141,56),21,MenuStyle.COPPER,Ui.RIGHT)
		slider.value_changed.connect(_adjust.bind(i,line))
	return sliders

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
