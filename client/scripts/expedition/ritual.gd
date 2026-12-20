extends Control
## 以同一本整帧画册作近景。演出期间世界暂停，时间只推进一次。
const Ui=preload("res://components/folio.gd")
const Art=preload("res://components/art_util.gd")
const SEALS=preload("res://assets/art/hollows/seals.png")
const Rows={
	"vision":[0,Color("64eee7"),"石    眼","闭上眼。告诉我，那盏灯是什么颜色？","献出一截残肢，恢复视野。它也将借你的眼睛看东西。","我闭上了眼。灯还亮着。","eye_opens"],
	"graft":[1,Color("ffad59"),"跃    足","","","我没动。灰尘里却多了半个脚印。","root_binds"],
	"covenant":[2,Color("ff795d"),"共    生","要是我开了口，你听得出是谁在说话吗？","余汽交给石眼。第三击和下劈各多造成三点伤害，放弃护心铜片。","这一回，两颗心一起跳了。","heart_opens"],
	"regulator":[3,Color("f3ce81"),"试    靴","","","夏弥拧开气阀。隔壁的老磨转了。","steam_bind"],
	"alliance":[3,Color("f7db95"),"守    灯","我把这条管子接回去，整条街的炉子今晚就能生火。","余汽留给守灯街。每次进房抵挡一次伤害，放弃共生增幅。","隔墙传来了孩子数灯的声音。","steam_bind"]
}
const MARK:=Vector2(838,325)
const OFFER_TIME:=4.46
var key:String
var row:int
var ink:Color
var view_only:bool
var menu
var seconds:=0.
var duration:=OFFER_TIME
var light:=ShaderMaterial.new()
var flare:=ShaderMaterial.new()
var glow:Texture2D
var emblem:=Sprite2D.new()
var crest:=Control.new()
var actor:Node2D
var caption:Label
var dim:=0.
var pulse:=0.
var seal_at:=MARK
var heat:=0.
var sounded:=false
var reached:=false
var soft:=false
var done:=false

class CloseUp extends "res://components/frame_anim.gd":
	func display(part:float)->void:
		var beats:Array=sheet_info("offer").beats
		var index:=0
		while index+1<beats.size() and part>=beats[index+1]:
			index+=1
		select_frame("offer",index,false)
	func _draw()->void:
		paint_frame(current_frame())

func build(host,id:String,preview:=false)->void:
	name="Offering"
	menu=host
	key=id
	row=Rows[key][0]
	ink=Rows[key][1]
	view_only=preview
	soft=Settings.reduced_motion
	size=Vector2(1280,720)
	mouse_filter=MOUSE_FILTER_IGNORE
	if row==3:duration=3.18
	glow=Art.radial_texture(64)
	light.shader=preload("res://scripts/expedition/incense.gdshader")
	light.set_shader_parameter("tint",ink)
	light.set_shader_parameter("quiet",.1 if soft else 1.)
	var wash:=Ui.fill(self,Rect2(Vector2.ZERO,size),Color.WHITE)
	wash.material=light
	flare.shader=preload("res://scripts/expedition/seal.gdshader")
	emblem.material=flare
	emblem.texture=SEALS
	emblem.hframes=4
	emblem.vframes=4
	emblem.frame=row*4
	emblem.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	emblem.position=MARK
	add_child(emblem)
	crest.mouse_filter=MOUSE_FILTER_IGNORE
	crest.size=size
	add_child(crest)
	crest.draw.connect(_threads)
	if preview:_question()
	else:_sequence()
	_process(0.)

func _question()->void:
	seal_at=Vector2(640,182)
	emblem.position=seal_at
	emblem.scale=Vector2.ONE*.85
	light.set_shader_parameter("hearth",seal_at/size)
	var heading:=Ui.heading(self,Rows[key][2],Rect2(110,306,1060,79),51,ink,Ui.CENTER)
	Ui.unveil(heading,Vector2(0,12),.04,.34)
	Ui.rule(self,Vector2(503,393),274)
	var line:=Ui.label(self,Rows[key][3],Rect2(50,409,1180,65),27,Ui.PAPER,Ui.CENTER)
	line.add_theme_font_override("font",Ui.inscription())
	Ui.label(self,Rows[key][4],Rect2(85,478,1110,44),18,Ui.FOG,Ui.CENTER)
	var deliver:="献出残肢" if key=="vision" else "分汽给街坊" if key=="alliance" else "答应它"
	var locked:=key=="vision" and GameManager.monster_limb_count<1
	menu._option("收回手",Rect2(358,564,245,61),menu.close)
	menu._option(deliver,Rect2(677,564,245,61),menu.world.story.choose.bind(key),locked,"primary")
	menu._row(menu.actions)
	var tip:="←  →   选择            K   确认            Esc   离开"
	if locked:tip="还缺一截残肢。石眼左边，潮湿的泥里有东西在动。"
	elif key!="vision":tip="选定后不能反悔。        K   确认            Esc   离开"
	Ui.label(self,tip,Rect2(0,643,1280,48),16,Ui.DANGER if locked else Ui.FOG,Ui.CENTER)
	Ui.unveil(self,Vector2.ZERO,0,.36,.09)
	GameManager.play_sfx("voice_whisper" if row<3 else "voice_engineer",-3.,.88)

func _sequence()->void:
	actor=CloseUp.new()
	actor.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	actor.position=Vector2(439,420)
	actor.scale=Vector2.ONE*7.28
	actor.display(0.)
	add_child(actor)
	caption=Ui.label(self,Rows[key][5],Rect2(70,596,1140,68),24,Ui.PAPER,Ui.CENTER)
	caption.add_theme_font_override("font",Ui.inscription())
	if row<3:GameManager.play_sfx("bind_start")
	else:GameManager.play_sfx("helm",-5.,.82)

func _process(dt:float)->void:
	if done:return
	seconds+=dt
	light.set_shader_parameter("age",seconds)
	if view_only:
		dim=.62
		pulse=.22+.14*sin(seconds*2.07)
		emblem.frame=row*4+int(fposmod(seconds+.86,3.)<1.48)
		crest.queue_redraw()
		return
	var p:=minf(1.,seconds/duration)
	if p>=1.:
		done=true
		menu.after_rite(key)
		return
	dim=smoothstep(.04,.3,p)*(1.-smoothstep(.67,.91,p))
	var peak:=smoothstep(.35,.48,p)*(1.-smoothstep(.49,.69,p))
	var surge:=smoothstep(.455,.49,p)*(1.-smoothstep(.49,.59,p))
	pulse=peak*(.15 if soft else 1.)
	heat=surge*(.12 if soft else 1.)
	light.set_shader_parameter("phase",p)
	light.set_shader_parameter("force",pulse*.8+heat*.62)
	flare.set_shader_parameter("flare",pulse)
	actor.display(p)
	actor.modulate=Color.WHITE.lerp(ink,.31*pulse)
	modulate.a=(.36+.64*smoothstep(0.,.084,p))*(1.-smoothstep(.935,1.,p))
	caption.modulate.a=smoothstep(.53,.64,p)
	emblem.frame=row*4+int(p>.187)+int(p>.34)+int(p>.467)
	emblem.modulate.a=smoothstep(.04,.13,p)*(1.-smoothstep(.79,.98,p))
	emblem.scale=Vector2.ONE*(1.21+(.0 if soft else .16*peak+.36*surge))
	if not sounded and p>.29:
		sounded=true
		GameManager.play_sfx("heartbeat",-3.,.81)
	if not reached and p>.457:
		reached=true
		GameManager.play_sfx(Rows[key][6])
	crest.queue_redraw()

func _aura(pos:Vector2,spread:Vector2,hue:Color,opacity:float)->void:
	crest.draw_texture_rect(glow,Rect2(pos-spread*.5,spread),false,Color(hue,opacity))

func _threads()->void:
	var drift:=seconds*(.09 if soft else 1.)
	var phase:=seconds/duration
	var sun:=Color("fff4c7").lerp(ink,.35)
	var center:=seal_at
	_aura(center,Vector2(598,508),ink,.066+.24*pulse)
	for j in 117:
		var angle:=j*2.39994+.06*drift
		var ray:=Vector2.from_angle(angle)*Vector2(1.43,1.)
		var r:=fposmod(614.+j*47.84-drift*(j%11+7.),560.)
		if not view_only and phase>.47:r=fposmod(r+350.*sqrt(phase-.47)*(.17 if soft else 1.),560.)
		var p:=center+r*ray
		var brightness:=sin(clampf(r/560.,0,1.)*PI)*(.56+.44*sin(drift*2.+j))
		brightness*=1.-smoothstep(268.,475.,p.y) if view_only else 1.
		var c:=ink if j%3 else sun
		if j%3==0:_aura(p,Vector2(26,26),c,brightness*.36)
		crest.draw_line(p,p+ray*(1.8+heat*r*.26),Color(c,brightness*.93),1.2 if j%4 else 2.,true)
	if view_only:
		for i in [-1,1]:
			_whisker(center+Vector2(i*109,0),center+Vector2(i*463,28),drift,i)
		return
	var hand:=Vector2(485,375)
	if is_instance_valid(actor):
		hand=actor.position+actor.marker("hand")*actor.scale
	var target:=Vector2(429,350)
	if key=="vision":target=actor.position+actor.marker("eye")*actor.scale
	elif key in ["regulator","graft"]:target=Vector2(465,490)
	var branch:=hand.lerp(target,smoothstep(.19,.39,phase))
	if dim>0.:
		_whisker(branch,center,drift,-1)
		_whisker(branch+Vector2(8,14),center+Vector2(-27,14),drift,1)
	if phase>.44:
		var cross:=smoothstep(.44,.61,phase)
		var trail:=center.lerp(target,cross)
		_aura(trail,Vector2(480,123),ink,heat*.76)
		_aura(trail,Vector2(198,198),sun,pulse*.82)
		if not soft and phase<.7:
			var at:=smoothstep(.46,.72,phase)
			for j in 21:
				var ray:=Vector2.from_angle(j*2.4)*Vector2(1.56,.8)
				var d:=(91+j*11)*at
				var point:=center+ray*d
				crest.draw_line(point,point+ray*(1.-at)*46.,Color(sun,(1.-at)*.66),1.65,true)
	if heat>.005:
		_aura(Vector2(640,331),Vector2(1309,59),ink,heat*.52)
		_aura(center,Vector2(762,20),Color.WHITE,heat*.89)

func _whisker(a:Vector2,b:Vector2,t:float,side:int)->void:
	var w:=dim if not view_only else .23
	var x:=(b.x-a.x)
	for i in 3:
		var curve:=PackedVector2Array()
		var offset:=Vector2(.12*x,side*(23+23*i+sin(t+i)*17))
		for j in 66:
			var u:=float(j)/65.
			var p:=a.bezier_interpolate(a+offset,b-offset*1.63,b,u)
			p.y+=sin(u*PI)*(sin(u*15.+t*2.+i)*5.+sin(u*33.-t*3.+i)*1.4)
			curve.append(p)
		crest.draw_polyline(curve,Color(ink,w*.12),3.9,true)
		crest.draw_polyline(curve,Color(ink.lerp(Color.WHITE,float(i)*.14),w*(.85-.18*i)),.87,true)
		var mote:=curve[int(fposmod(-t*.57+float(i)*.38,1.)*64.)]
		_aura(mote,Vector2(47,47),ink,w*.84)
		crest.draw_circle(mote,1.7,Color(Color("fff4cf"),w),true,-1,true)
