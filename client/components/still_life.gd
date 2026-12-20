extends Control
## 主菜单和火边共用灯火。火点、尘粒和透过井口的光线各自运动，保留画稿的透视。
const Ui=preload("res://components/folio.gd")
const Art=preload("res://components/art_util.gd")
enum { TITLE, HEARTH, FORK }
var age:=.0
var scene:int
var origin:Vector2
var light:=ShaderMaterial.new()
var brand:=.0
var selection:=.0
var smoke:Texture2D
var motes:=Control.new()
var rng:=RandomNumberGenerator.new()
var speeds:Array[Vector4]=[]

static func install(parent:Node,img:Texture2D,kind:int,flame_pos:Vector2):
	var still=new()
	still.scene=kind
	still.origin=flame_pos
	still.name="Atmosphere"
	parent.add_child(still)
	still._build(img)
	return still

func _build(img:Texture2D)->void:
	mouse_filter=MOUSE_FILTER_IGNORE
	size=Vector2(1280,720)
	var tex:=Ui.picture(self,img,Rect2(Vector2.ZERO,size))
	tex.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	light.shader=preload("res://components/lamplight.gdshader")
	light.set_shader_parameter("flame",origin/size)
	light.set_shader_parameter("scene",scene)
	tex.material=light
	smoke=Art.radial_texture(32)
	motes.size=size
	motes.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(motes)
	motes.draw.connect(_glints)
	rng.seed=41981
	for i in 92:
		speeds.append(Vector4(rng.randf_range(-1,1),rng.randf_range(2.7,6.9),rng.randf_range(0,10),rng.randf_range(.63,1.73)))

func _process(delta:float)->void:
	age+=delta
	brand=lerpf(brand,selection,1.-exp(-delta*7.5))
	light.set_shader_parameter("age",age)
	light.set_shader_parameter("pulse",brand)
	light.set_shader_parameter("motion",.27 if Settings.reduced_motion else 1.)
	motes.queue_redraw()

func _glints()->void:
	var reduced:=Settings.reduced_motion
	var t:=age*.40 if reduced else age
	for i in (32 if reduced else speeds.size()):
		var p:=speeds[i]
		var q:=fposmod(t+p.z,p.y)/p.y
		var alpha:=sin(PI*q)
		var drift:=p.x*42+cos(t*1.23+p.z)*13.
		var at:=origin+Vector2(p.x*9.+drift*q,-q*p.y*27.)
		var ink:=Color("ffbb5b")
		if i%3==0:
			if scene==HEARTH: at-=Vector2(0,10)
			if scene==FORK: at+=Vector2(143,-65)
		else:
			at=Vector2(813+p.x*428+drift*q,737.-q*769.+sin(p.z)*26.)
			if scene==FORK:at.x-=171.
			ink=Color("ffeab5") if scene==HEARTH or (scene==FORK and at.x>640) else Color("abdee2")
			alpha*=.52
		if at.y<0 or at.y>736:continue
		var r:=p.w*(.7+alpha*.42)
		motes.draw_texture_rect(smoke,Rect2(at-Vector2.ONE*r*5,Vector2.ONE*r*10),false,Color(ink,alpha*.39))
		motes.draw_line(at,at+Vector2(.52,-r*1.36),Color(ink,alpha*.84),r,true)
