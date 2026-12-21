extends Node2D
## 刀锋的亮部按挥砍方向显露。这里不参与伤害判定，也没有剑的独立模型。
const BRUSH := preload("res://assets/art/hollows/slashes.png")
const CUTS := {
	"attack_side":[0,Rect2(-4,-39,78,55)],
	"attack_high":[0,Rect2(-30,-37,62,74)],
	"attack_glide":[0,Rect2(-4,-39,76,54)],
	"attack_rise":[1,Rect2(0,-56,63,67)],
	"attack_thrust":[2,Rect2(9,-26,83,43)],
	"attack_down":[3,Rect2(-6,-45,72,62)],
	"attack_air":[0,Rect2(-27,-21,57,43)]}
var cut := ShaderMaterial.new()
var rect:Rect2
var src:Rect2

func _ready()->void:
	cut.shader=preload("res://scripts/player/cut.gdshader")
	material=cut
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index=1
	visible=false

func paint(key:String,dt:float,moving:bool,alpha:float)->void:
	if key == "attack_crown":key = "attack_high"
	var data:Array=CUTS[key]
	var index:int=data[0]
	rotation=-PI*.65 if key=="attack_high" else PI*.5 if key=="attack_air" else -.12 if moving else 0.0
	position=Vector2(17,-37) if key=="attack_high" else Vector2(5,9) if key=="attack_air" else Vector2(1,6) if moving else Vector2.ZERO
	rect=data[1]
	src=Rect2(Vector2(index%2,index/2)*Vector2(768,512),Vector2(768,512))
	cut.set_shader_parameter("kind",index)
	cut.set_shader_parameter("phase",dt)
	modulate=Color(1,1,1,alpha*(.71 if Settings.reduced_motion else .96))
	visible=alpha>0
	queue_redraw()

func _draw()->void:
	if src.has_area(): draw_texture_rect_region(BRUSH,rect,src)
