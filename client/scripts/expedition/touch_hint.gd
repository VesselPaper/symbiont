extends Control
## 只有进入交互范围，场景上才出现带按键的短签。标记跟随物品，不追随相机的震动补间。
const Ui=preload("res://components/folio.gd")
const Hint=preload("res://scripts/expedition/hint_script.gd")
var plate_width:=31.
var caption:Label
var cap:Label
var previous:=0
var shade:TextureRect
var elapsed:=0.

func _ready()->void:
	name="TouchHint"
	mouse_filter=MOUSE_FILTER_IGNORE
	caption=Ui.label(self,"",Rect2(41,-1,168,40),19,Ui.PAPER)
	caption.add_theme_font_override("font",Ui.inscription())
	cap=Ui.label(self,"K",Rect2(6,1,28,34),16,Ui.GOLD,Ui.CENTER)
	shade=Ui.shade(self,Rect2(-24,-11,220,60),Color("060a11e8"),Color("07091200"))
	shade.show_behind_parent=true
	var t:=shade.texture as GradientTexture2D
	t.fill=GradientTexture2D.FILL_RADIAL
	t.fill_from=Vector2(.5,.5)
	t.fill_to=Vector2(1.015,.5)
	hide()

func locate(point,zoom:float)->void:
	if not is_instance_valid(point):
		hide()
		previous=0
		return
	if previous!=point.get_instance_id():
		elapsed=0.
		previous=point.get_instance_id()
	var line:String=point.prompt()
	var binding:String=Settings.keys.name_for("interact")
	if caption.text!=line or cap.text!=binding:
		caption.text=line
		cap.text=binding
		plate_width=maxf(30.,ceilf(Ui.FONT.get_string_size(binding,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)+15.)
		cap.position=Vector2(4.,2.)
		cap.size=Vector2(plate_width,34.)
		caption.position.x=plate_width+16.
		caption.size.x=ceilf(Ui.inscription().get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x)+6.
		size=Vector2(caption.size.x+plate_width+22.,39.)
		shade.size.x=size.x+58.
		queue_redraw()
	show()
	var at:Vector2=point.get_global_transform_with_canvas().origin
	var y:float=at.y+point.marker_y*zoom-54.
	position=Vector2(clampf(at.x-size.x*.5,18.,1262.-size.x),clampf(y,99.,576.))
	if not Settings.reduced_motion:position.y+=5.*(1.-smoothstep(.0,.18,elapsed))

func _process(dt:float)->void:
	if not visible:return
	elapsed+=dt
	modulate.a=smoothstep(.0,.13,elapsed)

func _draw()->void:
	var w:=size.x
	var points:=PackedVector2Array([Vector2(-1,7),Vector2(9,1),Vector2(w-7,1),Vector2(w,8),Vector2(w,32),Vector2(w-12,37),Vector2(6,37),Vector2(-1,30)])
	draw_colored_polygon(points,Color("080c14de"))
	draw_line(Vector2(plate_width+11,36),Vector2(w-9,36),Color("d6b77f7e"),1.,true)
	Hint.keyplate(self,Rect2(4,4,plate_width,30))
	var mid:=Vector2(w*.5,38.)
	draw_polyline(PackedVector2Array([mid+Vector2(-6,1),mid+Vector2(0,6),mid+Vector2(6,1)]),Ui.GOLD,1.6,true)
