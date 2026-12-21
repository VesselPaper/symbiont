extends Control
## 旅记短笺。战斗时收起，按线索键打开整册。
const Ui=preload("res://components/folio.gd")
const Leads=preload("res://scripts/expedition/leads.gd")
signal requested
var head:Label
var clue:Label
var other:Label
var key:Label
var shade:TextureRect
var folded:=false
var book
var update_left:=.0
var accent:=.0
var fight:=false
var opening:=false
var manual:=false

func setup(journal)->void:
	name="FieldNotes"
	mouse_filter=MOUSE_FILTER_IGNORE
	position=Vector2(846,69)
	size=Vector2(410,151)
	book=journal
	shade=Ui.shade(self,Rect2(-41,-8,485,160),Color("03091300"),Color("050912b2"),Vector2.RIGHT)
	head=Ui.label(self,"",Rect2(40,2,327,32),20,Ui.GOLD,Ui.RIGHT)
	head.add_theme_font_override("font",Ui.inscription())
	key=Ui.label(self,"L",Rect2(371,3,30,29),13,Ui.FOG,Ui.CENTER)
	clue=Ui.label(self,"",Rect2(0,39,391,56),17,Ui.PAPER,Ui.RIGHT)
	clue.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	clue.add_theme_constant_override("line_spacing",5)
	other=Ui.label(self,"",Rect2(0,96,391,30),16,Ui.SEA,Ui.RIGHT)
	var tab:=Control.new()
	tab.position=Vector2(44,0)
	tab.size=Vector2(363,39)
	tab.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	tab.gui_input.connect(_click)
	add_child(tab)
	_refresh()

func _click(event:InputEvent)->void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE:
		requested.emit()
		accept_event()

func show_story(in_fight:bool,prologue:bool)->void:
	if in_fight!=fight:manual=false
	fight=in_fight
	opening=prologue
	visible=not prologue and (not fight or manual)

func toggle()->void:
	if fight: manual=not manual
	else:folded=not folded
	_refresh()
	show_story(fight,opening)

func _refresh()->void:
	key.text=Settings.keys.name_for("tasks")
	key.add_theme_font_size_override("font_size",13 if key.text.length()<3 else 10)
	var data:=Leads.pinned(book,GameManager.monster_limb_count)
	if head.text!=data.title or clue.text!=data.clue:
		accent=.71
		head.text=data.title
		clue.text=data.clue
		# 手写断行留给主线，其余长地名按字自动换行。
		clue.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	other.text=Leads.errand(book) if data.id=="main" else ""
	var open:bool=not folded or fight
	clue.visible=open
	other.visible=open and other.text!=""
	other.position.y=95 if clue.text.contains("\n") else 69
	shade.size.y=47 if not open else other.position.y+(40. if other.visible else 11.)
	key.tooltip_text="展开旅记，选择追踪的线索"
	queue_redraw()

func _process(dt:float)->void:
	if not visible:return
	update_left-=dt
	if update_left<=0:
		_refresh()
		update_left=.14
	if accent>0:
		accent=maxf(0.,accent-dt)
		clue.modulate=Color.WHITE.lerp(Color("ffdf97"),accent)
		if not Settings.reduced_motion:clue.position.x=13.*accent*accent
		queue_redraw()

func _draw()->void:
	var p:=Vector2(386,18)
	draw_arc(p,10,0,TAU,24,Color("ab906cbb"),1.,true)
	draw_line(Vector2(390,36),Vector2(340,36),Ui.GOLD,1.,true)
	draw_line(Vector2(340,36),Vector2(171,36),Ui.LINE,1.,true)
	var d:=Vector2(339-72*accent,36)
	draw_colored_polygon(PackedVector2Array([d-Vector2(4,0),d-Vector2(0,2),d+Vector2(4,0),d+Vector2(0,2)]),Ui.GOLD)
