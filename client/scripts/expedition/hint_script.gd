extends Control
## 开场指引和物件短签使用同样的铜片。按键字符和叙事文字分开排，改键后重新量取长度。
const Ui=preload("res://components/folio.gd")
var spans:Array[Dictionary]=[]
var width:=.0
var elapsed:=.0
var text:=""
var shadow:TextureRect

func _ready()->void:
	mouse_filter=MOUSE_FILTER_IGNORE
	size=Vector2(1280,62)
	position=Vector2(0,625)
	shadow=Ui.shade(self,Rect2(0,-9,450,84),Color("02060beb"),Color("02060b00"))
	shadow.show_behind_parent=true
	var tex:=shadow.texture as GradientTexture2D
	tex.fill=GradientTexture2D.FILL_RADIAL
	tex.fill_from=Vector2(.5,.5)
	tex.fill_to=Vector2(1.,.5)
	tex.gradient.set_color(0,Color("020509ec"))
	tex.gradient.add_point(.57,Color("03080dc9"))
	shadow.hide()
	Settings.keys.changed.connect(_compose)
	set_process(false)

func say(value:String)->void:
	if value==text:return
	text=value
	_compose()

func _compose()->void:
	spans.clear()
	width=0.
	elapsed=0.
	if text=="":
		shadow.hide()
		set_process(false)
		queue_redraw()
		return
	var index:=0
	for m in Settings.keys.pattern.search_all(text):
		if m.get_start()>index:_part(text.substr(index,m.get_start()-index))
		_part(Settings.keys.render(m.get_string()),true)
		index=m.get_end()
	_part(text.substr(index))
	shadow.size.x=width+259
	shadow.position.x=(1280.-shadow.size.x)*.5
	shadow.show()
	modulate.a=1. if Settings.reduced_motion else 0.
	position.y=625.
	set_process(not Settings.reduced_motion)
	queue_redraw()

func _part(word:String,key:=false)->void:
	var piece:=word.strip_edges()
	if piece.is_empty():return
	if not spans.is_empty():width+=9
	var font:Font=Ui.FONT if key else Ui.inscription()
	var size_px:=16 if key else 20
	var px:=ceilf(font.get_string_size(piece,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px).x)
	var box:=maxf(33.,px+16.) if key else px
	spans.append({"key":key,"label":piece,"x":width,"span":box,"px":px})
	width+=box

func _process(dt:float)->void:
	elapsed+=dt
	var t:=smoothstep(0.,.23,elapsed)
	position.y=625.+(1.-t)*6.
	modulate.a=t
	if t>=1.:set_process(false)

static func keyplate(canvas:Control,box:Rect2)->void:
	var p:=box.position
	var w:=box.size.x
	var h:=box.size.y
	var path:=PackedVector2Array([p+Vector2(0,5),p+Vector2(5,0),p+Vector2(w-4,0),p+Vector2(w,4),p+Vector2(w,h-5),p+Vector2(w-5,h),p+Vector2(4,h),p+Vector2(0,h-4),p+Vector2(0,5)])
	canvas.draw_colored_polygon(path,Color("111b22fa"))
	canvas.draw_polyline(path,Color("c5985fbf"),1.12,true)
	canvas.draw_line(p+Vector2(6,0),p+Vector2(w-6,0),Ui.GOLD,1.45,true)
	canvas.draw_line(p+Vector2(6,h-3),p+Vector2(w-5,h-3),Color("a7835266"),1.,true)

func _draw()->void:
	if spans.is_empty():return
	var start:=roundf((1280.-width)*.5)
	for item in spans:
		var x:float=start+item.x
		if item.key:
			keyplate(self,Rect2(x,16,item.span,31))
			draw_string(Ui.FONT,Vector2(x+(item.span-item.px)*.5,37),item.label,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("ffe1a1"))
		else:
			draw_string_outline(Ui.inscription(),Vector2(x,39),item.label,HORIZONTAL_ALIGNMENT_LEFT,-1,20,3,Color("030709cc"))
			draw_string(Ui.inscription(),Vector2(x,39),item.label,HORIZONTAL_ALIGNMENT_LEFT,-1,20,Ui.PAPER)
	for side in [-1,1]:
		var s:=Vector2(start-19 if side<0 else start+width+19,32)
		var axis:=Vector2(side,0)
		draw_colored_polygon(PackedVector2Array([s-axis*4,s-Vector2(0,3),s+axis*4,s+Vector2(0,3)]),Ui.GOLD)
		for n in 12:
			draw_line(s+axis*(5+n*4),s+axis*(9+n*4),Color(Ui.GOLD,.78-.061*n),1.,true)
