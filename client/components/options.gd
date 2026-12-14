extends RefCounted
const Ui=preload("res://components/folio.gd")
static func build(page: Control) -> void:
	for i in range(3):
		var y := 198+100*i
		Ui.label(page,["总音量","背景音乐","游戏音效"][i],Rect2(205,y,185,55),21)
		var slider := HSlider.new()
		slider.position=Vector2(402,y+10)
		slider.size=Vector2(554,36)
		slider.value=round([Settings.master_volume,Settings.bgm_volume,Settings.sfx_volume][i]*100)
		page.add_child(slider)
		var line:=Ui.label(page,str(int(slider.value))+"%",Rect2(978,y,122,53),18,Ui.GOLD)
		slider.value_changed.connect(_adjust.bind(i,line))

static func _adjust(value: float,index: int,label: Label) -> void:
	label.text=str(int(value))+"%"
	match index:
		0: Settings.set_master_volume(value/100)
		1: Settings.set_bgm_volume(value/100)
		2: Settings.set_sfx_volume(value/100)
	Settings.save_settings()
