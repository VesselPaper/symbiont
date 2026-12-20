extends Node2D
## 斩击、踏击、格挡和地波共用四套瞬时手绘帧。落点属于房间，反弹时不跟着人飞走。
const SHEET=preload("res://assets/art/hollows/shatter.png")
const Art=preload("res://scripts/expedition/illustrations.gd")
enum { CUT, CRUSH, GUARD, WAVE }
var age:=0.0
var row:int
var ink:Color
var radius:float
var facing:float
var duration:float
var motes:=PackedVector2Array()
var halo:Texture2D
var center:Vector2

static func emit(parent:Node,at:Vector2,kind:int,tint:Color,reach:float,side:=1.0,strength:=0.0):
	if not is_instance_valid(parent) or not parent.is_inside_tree(): return
	var burst:=new()
	burst.name="Impact"
	burst.row=kind
	burst.ink=tint
	burst.radius=reach
	burst.facing=side
	burst.duration=.34 if kind==CRUSH else .25 if kind==WAVE else .27
	parent.add_child(burst)
	burst.global_position=at
	if strength>0:
		var lens:=parent.get_tree().get_first_node_in_group("contact_lens")
		if lens: lens.call("punch",at,strength,tint)

func _ready()->void:
	z_index=12
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	halo=Art._light()
	center=Vector2(.5,.794 if row==CRUSH else .49)
	var add:=CanvasItemMaterial.new()
	add.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	material=add
	for i in (15 if row==CRUSH else 10):
		var angle:=randf_range(-2.91,-.23) if row==CRUSH else TAU*(i+.33)/10.0
		var v:=Vector2.from_angle(angle)*radius*randf_range(.49,1.2)
		if row==WAVE: v.y*=.27
		motes.append(v)

func _process(dt:float)->void:
	age+=dt
	if age>=duration:
		queue_free()
		return
	queue_redraw()

func _draw()->void:
	var t:=clampf(age/duration,0,1)
	var frame:=0 if t<.096 else 1 if t<.27 else 2 if t<.51 else 3
	var dims:=Vector2(2,1.61) if row==CUT else Vector2(1.55,1.93) if row==CRUSH else Vector2(2.4,1.55) if row==WAVE else Vector2(2,2)
	var extent:=dims*radius
	var fade:=(1-smoothstep(.38,.98,t))*(.74 if Settings.reduced_motion else 1.0)
	var src:=Rect2(Vector2(frame,row)*313.5+Vector2(2,4),Vector2(309,305))
	draw_texture_rect(halo,Rect2(-extent*.68,extent*1.36),false,Color(ink,(.33 if row==CRUSH else .27)*fade))
	draw_set_transform(Vector2.ZERO,0,Vector2(facing,1))
	draw_texture_rect_region(SHEET,Rect2(-extent*center,extent),src,Color(ink.lerp(Color.WHITE,.23),fade))
	draw_set_transform(Vector2.ZERO)
	var k:=1-pow(1-t,3)
	for v in motes:
		var p:=v*k+Vector2(0,radius*.33*t*t)
		var normal:=v.normalized().orthogonal()*(1.4-t)
		var length:=v*(.2*(1-k)+.043)
		draw_colored_polygon(PackedVector2Array([p-length,p+normal,p+length*.59,p-normal]),Color(ink,1-t))
