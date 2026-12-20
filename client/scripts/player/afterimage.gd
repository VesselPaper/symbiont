extends Node2D
## 先让肩膀触地，等最后一口气断了，布下的黑影才开始散。
const TEXTURE=preload("res://assets/art/hollows/cinders.png")
const Art=preload("res://scripts/expedition/illustrations.gd")
const RELEASE:=1.78
const LENGTH:=4.26
const CLIP:=.95
const SEEDS:=36
var elapsed:=0.
var charcoal:=ShaderMaterial.new()
var loose:=false
var cold:Texture2D
var seeds:=PackedVector2Array()
var audible:=0

func bind(body:Node2D,facing:int)->void:
	charcoal.shader=preload("res://scripts/player/embers.gdshader")
	body.material=charcoal
	name="LastBreath"
	scale.x=facing
	z_index=1
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	cold=Art._light()
	for n in SEEDS:
		seeds.append(Vector2(sin(n*91.3),fposmod(7.32+n*.618034,1.)))

func advance(t:float,body:Node2D)->bool:
	elapsed=t
	var spark:=1.-smoothstep(.51,.91,t)
	for beat in [.93,1.205,1.51]:
		var dx:=absf(t-beat)
		spark=maxf(spark,(1.-smoothstep(.014,.102,dx))*(.61 if beat>1.42 else .96))
	if audible<3 and t>float([.935,1.19,1.51][audible]):
		GameManager.play_sfx("heartbeat",-7.-3.*audible,1.-.155*audible)
		audible+=1
	body.glow.energy=spark*.52
	charcoal.set_shader_parameter("flame",spark)
	charcoal.set_shader_parameter("ash",smoothstep(RELEASE,RELEASE+.89,t))
	queue_redraw()
	if not loose and t>=RELEASE:
		loose=true
		GameManager.play_sfx("cloth",-4.,.74)
		GameManager.play_sfx("last_beat",-7.,.82)
		return true
	return false

func _draw()->void:
	var u:=elapsed-RELEASE
	if elapsed>.77 and elapsed<RELEASE:
		var k:float=charcoal.get_shader_parameter("flame")
		var eye:=Vector2(-15.2,4.2)
		draw_texture_rect(cold,Rect2(eye-Vector2(13,11),Vector2(26,22)),false,Color(.1,.73,1,.53*k))
		for s in [-1.,1.]:
			var p:Vector2=eye+Vector2(.62,-1.89)*s
			draw_line(p-Vector2(.36,-.77),p+Vector2(.36,-.77),Color(.57,1.,1.,.94*k),1.25,true)
	if u<-.045 or u>1.9:return
	var light:=smoothstep(-.05,.29,u)*(1.-smoothstep(.39,1.62,u))
	draw_texture_rect(cold,Rect2(-57,-93,114,144),false,Color(.14,.47,.76,.42*light))
	for i in 5:
		var f:float=(u-[.0,.097,.28,.46,.59][i])/1.04
		if f<0. or f>=1.:continue
		var r:=floori(f*7.)
		var stage:int=[0,0,1,1,2,2,3][r]
		var src:=Rect2(stage*313.5+2,946,307,291)
		var x:float=[-7,13,-18,-5,4][i]
		var h:=float([54,35,38,53,31][i])
		var pos:=Vector2(x+10*sin(f*3.2+i)*f,13.-f*f*(47.+i*3.))
		var dest:=Rect2(pos-Vector2(h*.52,h),Vector2(h*1.04,h))
		draw_texture_rect_region(TEXTURE,dest,src,Color(.28,.33,.51,.97*smoothstep(.0,.095,f)*(1.-smoothstep(.65,.99,f))))
	for i in SEEDS:
		var seed:=seeds[i]
		var age:=clampf((u-seed.y*.65)/(.76+.47*seed.y),0.,1.)
		if age<=0 or age>=1:continue
		var rise:=age*(58.+43.*seed.y)
		var p:=Vector2(seed.x*(16.+age*9.)+cos(age*6.+i)*5.,10.-rise)
		var color:=Color("080b15") if i%7 else Color("7fcedc")
		color.a=sin(age*PI)*.95
		draw_line(p,p+Vector2(seed.x,1.7+seed.y*2.),color,1.78-seed.y*.91,true)
