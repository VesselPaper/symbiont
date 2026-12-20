extends Node2D
## 石圈和柴火共用地面线。火星从炭心向上卷，落灰在地面两侧渐暗。
const CELS=preload("res://assets/art/hollows/cinders.png")
const Art=preload("res://scripts/expedition/illustrations.gd")
const ORDER:=[0,1,2,3,4,5,6,5,6,7,0,1,3,2,1,0,7,6]
var time:=0.
var flare:=0.
var heat:Sprite2D
var home:=false
var pins:=PackedVector2Array()

func _ready()->void:
	name="Brazier"
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	heat=Art.halo(self,Vector2(0,-14),Vector2(153,113),Color("ff984c56"))
	heat.show_behind_parent=true
	time=fposmod(global_position.x*.17,19.)
	var rng:=RandomNumberGenerator.new()
	rng.seed=int(global_position.x)+433
	for n in 21: pins.append(Vector2(rng.randf_range(-1.,1.),rng.randf_range(0.,1.)))

func kindle()->void:
	flare=.95
	Art.sparks(self,Vector2(0,-16),Color("ffb256"),17,74)

func _process(dt:float)->void:
	time+=dt
	flare=maxf(0.,flare-dt)
	heat.modulate.a=.32+.043*sin(time*12.)+.034*sin(time*23.1)+flare*.45
	queue_redraw()

func _draw()->void:
	var cell:int=ORDER[int(time*11.)%ORDER.size()]
	var src:=Rect2((cell%4)*313.5+3,(cell/4)*313.5+2,307,298)
	draw_set_transform(Vector2(0,-.4),0.,Vector2(1.,.16))
	draw_circle(Vector2.ZERO,28,Color("100907ba"))
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect_region(CELS,Rect2(-30,-50,60,58.25),src)
	for i in pins.size():
		var p:=pins[i]
		var t:=fposmod(time*(.53+p.y*.41)+p.y*2.3,1.)
		var rising:=Vector2(p.x*(8.+t*9.)+sin(time*5.+p.x*33.)*t*6.+t*t*9.,-13.-t*(31.+p.y*37.))
		var spark:=Color("ffda8c") if i%3 else Color("ff8d3e")
		spark.a=sin(t*PI)*(.53+flare*.47)
		draw_line(rising,rising+Vector2(.05,-1.-p.y*1.7),spark,.72+p.y*.39,true)
	if not home:return
	var v:=Vector2(21.,-7.)
	var k:=Vector2(2.,0)
	var h:=Vector2(0,3.)
	draw_colored_polygon(PackedVector2Array([v-h,v-k,v+h,v+k]),Color("aef9fa"))
	draw_polyline(PackedVector2Array([v-h,v-k,v+h,v+k,v-h]),Color("395872"),.7,true)
