extends Control
## 主菜单、井下暂停共用同一张改键页，捕捉期间按键不穿透到下方的焦点控件。
const Ui=preload("res://components/folio.gd")
const Style=preload("res://components/menu_style.gd")
var waiting:=""
var message:Label
var labels:Dictionary={}
var cells:Dictionary={}
var previous:Array[CanvasItem]=[]
var opener:Button
var curtain:Control
var instruction:Label
var conflict:Key=KEY_NONE
var revert:Button

func open(page:Control,from_button:Button)->void:
	name="KeyBindings"
	size=Vector2(1280,720)
	mouse_filter=MOUSE_FILTER_STOP
	opener=from_button
	for node in page.get_children():
		if node is CanvasItem and node.visible:
			previous.append(node)
			node.hide()
	page.add_child(self)
	Ui.picture(self,preload("res://assets/art/hollows/ledger.png"),Rect2(0,0,1280,720)).stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	Ui.shade(self,Rect2(0,0,1280,720),Color("04080dc7"),Color("0610193f"),Vector2.RIGHT)
	Ui.heading(self,"键位设置",Rect2(100,31,581,74),52)
	Ui.label(self,"选中动作后，按下要使用的键。",Rect2(570,51,590,46),17,Ui.FOG,Ui.RIGHT)
	Ui.rule(self,Vector2(105,124),1061)
	var button_list:Array[Button]=[]
	var names:Array=Settings.keys.DEFAULTS.keys()
	for i in names.size():
		var id:String=names[i]
		var x:=149 if i<7 else 707
		var y:=149+57*(i%7)
		var button:=Ui.button(self,Settings.keys.TITLES[id],Rect2(x,y,405,48),_listen.bind(id),20)
		button.name="Bind_"+id
		button.alignment=HORIZONTAL_ALIGNMENT_LEFT
		var label:=Ui.label(button,"",Rect2(259,1,132,46),18,Ui.GOLD,Ui.RIGHT)
		Ui.shade(button,Rect2(13,47,380,1),Color("967b4f0f"),Color("a98e5a61"),Vector2.RIGHT)
		cells[id]=button
		labels[id]=label
		button_list.append(button)
	Ui.fill(self,Rect2(623,166,1,354),Color("91775a42"))
	message=Ui.label(self,"Esc 保留为返回和暂停键。",Rect2(120,558,1020,39),18,Ui.FOG,Ui.CENTER)
	Ui.rule(self,Vector2(108,613),1064)
	var back:=Ui.button(self,"返回设置",Rect2(136,632,184,51),_dismiss)
	revert=Ui.button(self,"恢复默认键位",Rect2(924,632,223,51),_restore)
	for i in names.size():
		var btn:=button_list[i]
		var down:Button=button_list[i+1] if i not in [6,12] else back if i==6 else revert
		var up:Button=button_list[i-1] if i not in [0,7] else back if i==0 else revert
		var across:Button=button_list[i-7] if i>=7 else button_list[mini(i+7,12)]
		btn.focus_neighbor_bottom=btn.get_path_to(down)
		btn.focus_neighbor_top=btn.get_path_to(up)
		btn.focus_neighbor_left=btn.get_path_to(across)
		btn.focus_neighbor_right=btn.get_path_to(across)
	back.focus_neighbor_top=back.get_path_to(button_list[6])
	back.focus_neighbor_bottom=back.get_path_to(button_list[0])
	back.focus_neighbor_right=back.get_path_to(revert)
	revert.focus_neighbor_top=revert.get_path_to(button_list[12])
	revert.focus_neighbor_bottom=revert.get_path_to(button_list[7])
	revert.focus_neighbor_left=revert.get_path_to(back)
	curtain=Control.new()
	curtain.size=size
	curtain.mouse_filter=MOUSE_FILTER_STOP
	add_child(curtain)
	Ui.fill(curtain,Rect2(Vector2.ZERO,size),Color("02060bea"))
	Ui.rule(curtain,Vector2(321,230),638)
	instruction=Ui.label(curtain,"",Rect2(162,257,956,141),28,Ui.PAPER,Ui.CENTER,true)
	Ui.label(curtain,"Esc  取消",Rect2(412,419,456,47),18,Ui.GOLD,Ui.CENTER)
	Ui.rule(curtain,Vector2(321,494),638)
	curtain.hide()
	_sync()
	button_list[0].grab_focus()
	Ui.unveil(self,Vector2(0,8))

func _listen(id:String)->void:
	waiting=id
	conflict=KEY_NONE
	curtain.show()
	instruction.text="按下想要的键\n"+str(Settings.keys.TITLES[id])

func _sync()->void:
	for id in labels:labels[id].text=Settings.keys.name_for(id)

func _restore()->void:
	Settings.keys.restore({})
	_save("已恢复默认键位")

func _save(line:String)->void:
	Settings.save_settings(Settings.key_settings_path)
	_sync()
	message.text=line
	message.add_theme_color_override("font_color",Ui.SEA)
	GameManager.play_sfx("ui",-8.,1.16)

func _dismiss()->void:
	for node in previous:node.show()
	get_parent().remove_child(self)
	opener.grab_focus()
	queue_free()

func _input(event:InputEvent)->void:
	if not is_visible_in_tree():return
	if not waiting.is_empty():
		get_viewport().set_input_as_handled()
		if event is InputEventKey and event.pressed and not event.echo:_capture(Settings.keys.code(event))
		elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:_capture(KEY_ESCAPE)
		return
	if not event is InputEventKey or not event.pressed or event.echo:return
	if event.keycode==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_dismiss()
	elif Settings.keys.matches(event,"interact"):
		var b:=get_viewport().gui_get_focus_owner() as Button
		get_viewport().set_input_as_handled()
		if b and is_ancestor_of(b):b.pressed.emit()

func _capture(k:Key)->void:
	if k==KEY_ESCAPE:
		message.text="已取消修改"
	elif not Settings.keys.allowed(k):
		instruction.text="这个键由系统保留\n请换一个按键"
		conflict=KEY_NONE
		return
	else:
		var other:Variant=Settings.keys.codes.find_key(k)
		if other!=null and other!=waiting and k!=conflict:
			conflict=k
			instruction.text="%s 已用于「%s」\n再按一次交换两项，或按其他键"%[Settings.keys.name_for(other),Settings.keys.TITLES[other]]
			return
		var swapped:=Settings.keys.assign(waiting,k)
		var status:="%s   →   %s"%[Settings.keys.TITLES[waiting],Settings.keys.name_for(waiting)]
		if swapped!="":status+="　　　%s   →   %s"%[Settings.keys.TITLES[swapped],Settings.keys.name_for(swapped)]
		_save("已保存　　　"+status)
	curtain.hide()
	cells[waiting].grab_focus()
	waiting=""
