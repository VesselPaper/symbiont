extends Control
## 焦点只翻阅，不换任务。点击或确认才把当前页夹到屏幕角落。
const Ui=preload("res://components/folio.gd")
const Leads=preload("res://scripts/expedition/leads.gd")
const Icons=preload("res://components/relic_icons.gd")
var overlay
var rows:Array[Dictionary]
var chapter:Label
var nameplate:Label
var body:Label
var clue:Label
var pinned:Label
var marker:TextureRect
var preview:=-1
var row_notes:Array[Label]=[]
var choices:Array[Button]=[]

func build(menu)->void:
	overlay=menu
	var book=menu.book
	size=Vector2(1280,720)
	mouse_filter=MOUSE_FILTER_IGNORE
	rows=Leads.available(book,GameManager.monster_limb_count)
	var paper:=Ui.picture(self,preload("res://assets/art/hollows/ledger.png"),Rect2(0,0,1280,720))
	paper.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	paper.modulate=Color("e3dfd9aa")
	Ui.shade(self,Rect2(98,110,1092,518),Color("0811163a"),Color("04090e96"),Vector2.RIGHT)
	Ui.heading(self,"井下手记",Rect2(101,35,448,82),56)
	Ui.label(self,"尚 在 追 寻     %02d"%rows.size(),Rect2(682,69,472,35),17,Ui.GOLD,Ui.RIGHT)
	Ui.rule(self,Vector2(103,130),1074)
	Ui.shade(self,Rect2(539,173,1,404),Color("cca16874"),Color("9a795506"))
	Ui.shade(self,Rect2(540,174,1,401),Color("0306069a"),Color("03060600"))
	chapter=Ui.label(self,"",Rect2(601,175,405,29),16,Ui.GOLD)
	nameplate=Ui.heading(self,"",Rect2(596,215,466,70),39)
	marker=Ui.picture(self,null,Rect2(1054,177,88,97))
	body=Ui.label(self,"",Rect2(603,309,537,119),21,Ui.PAPER,HORIZONTAL_ALIGNMENT_LEFT,true)
	body.add_theme_font_override("font",Ui.inscription())
	body.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	body.add_theme_constant_override("line_spacing",11)
	Ui.shade(self,Rect2(601,443,558,1),Color("97d3c289"),Color("d7c69600"),Vector2.RIGHT)
	clue=Ui.label(self,"",Rect2(603,461,529,77),19,Ui.SEA,HORIZONTAL_ALIGNMENT_LEFT,true)
	pinned=Ui.label(self,"",Rect2(603,549,530,37),16,Ui.FOG)
	var current:=0
	for i in rows.size():
		var row:=rows[i]
		var y:=160+104*i
		row_notes.append(Ui.label(self,"",Rect2(154,y+2,353,28),15,Ui.FOG))
		var b:Button=menu._option(row.title,Rect2(142,y+30,375,54),_track.bind(i),false,"plain",true)
		b.add_theme_font_size_override("font_size",23)
		b.focus_entered.connect(_show.bind(i))
		choices.append(b)
		Ui.unveil(b,Vector2(-15,0),.03*i)
		if row.id==book.tracked:current=i
	Ui.rule(self,Vector2(99,606),1082)
	menu._option("返回",Rect2(109,631,144,48),menu._back,false,"quiet")
	Ui.label(self,"方向键  翻阅        K  追踪        L  收起",Rect2(456,632,703,46),16,Ui.FOG,Ui.RIGHT)
	choices[current].grab_focus()
	_show(current)

func _show(index:int)->void:
	if preview==index:return
	preview=index
	var row:=rows[index]
	chapter.text="第 %02d 页      /      %s"%[index+1,row.kind]
	nameplate.text=row.title
	body.text=row.note
	clue.text=row.clue
	marker.texture=Icons.get_icon(row.icon)
	Ui.unveil(marker,Vector2(0,-8),.0,.22,.26)
	_status()

func _track(index:int)->void:
	_show(index)
	var next:String=rows[index].id
	if next!=overlay.book.tracked:
		overlay.book.tracked=next
		overlay.world.hud.leads.folded=false
		overlay.world.hud.leads._refresh()
		overlay.world.save_delay=.4
		GameManager.play_sfx("pin",-6.)
	_status()

func _status()->void:
	var current:String=Leads.pinned(overlay.book).id
	for i in rows.size():
		var followed:bool=rows[i].id==current
		row_notes[i].text=rows[i].kind+("　　　正追踪" if followed else "")
		row_notes[i].add_theme_color_override("font_color",Ui.SEA if followed else Ui.FOG)
	pinned.text="已在屏幕右侧显示" if current==rows[preview].id else Settings.keys.render("按 K 追踪这条线索")
	pinned.add_theme_color_override("font_color",Ui.GOLD if current==rows[preview].id else Ui.FOG)
