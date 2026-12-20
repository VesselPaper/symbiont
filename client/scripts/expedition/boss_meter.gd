extends Control
## 暖白余量比当前血量晚半拍消退。甲壳亮起时保留血色，另用一条蓝线提示格挡。
const Ui=preload("res://components/folio.gd")
var boss
var title:Label
var tell:Label
var front:=1.
var echo:=1.
var stage:=.0
var lag:=0.
var time:=0.
var tremor:=0.
var heat:=0.
var shell:=0.
var pressure:=0.
var closing:=false
var change:=0.
var signal_color:=Ui.GOLD

func _ready()->void:
	mouse_filter=MOUSE_FILTER_IGNORE
	position=Vector2(0,555)
	size=Vector2(1280,165)
	Ui.shade(self,Rect2(0,0,1280,165),Color("07081100"),Color("05060eed"))
	title=Ui.label(self,"",Rect2(300,41,409,43),26,Ui.PAPER)
	tell=Ui.label(self,"",Rect2(696,50,282,33),17,Ui.GOLD,Ui.RIGHT)
	title.name="Name"
	tell.name="Tell"
	var filigree:=Control.new()
	filigree.mouse_filter=MOUSE_FILTER_IGNORE
	filigree.size=size
	add_child(filigree)
	filigree.draw.connect(_gild.bind(filigree))
	filigree.name="Inlay"
	hide()

func observe(target)->void:
	if not is_instance_valid(target) or not target.awake:
		if visible:closing=true
		return
	if boss!=target:
		boss=target
		stage=0
		closing=false
		title.text=target.title
		front=1.
		echo=1.
		lag=0.
		heat=0.
		pressure=0.
		shell=0.
		show()
	if target.is_dying:
		closing=true
	var current:float=float(target.hp)/target.max_hp
	if front>current:
		lag=.23
		tremor=.265
	front=current
	var signal_text:String="倒下了" if closing else target.warning
	if signal_text!=tell.text:
		change=.18
		tell.text=signal_text
	signal_color=Ui.SEA if target.state in ["stun","recover"] else Ui.DANGER if target.enraged else Ui.GOLD

func reset()->void:
	hide()
	boss=null
	stage=0.

func _process(delta:float)->void:
	if not visible:return
	time+=delta
	lag=maxf(0,lag-delta)
	change=maxf(0,change-delta)
	tremor=maxf(0,tremor-delta)
	if lag<=0:echo=move_toward(echo,front,delta*.68)
	if closing and echo<=.006:
		stage=move_toward(stage,0.,delta*1.76)
		if stage==0:reset()
	else:stage=move_toward(stage,1.,delta*2.5)
	if is_instance_valid(boss):
		heat=move_toward(heat,1. if boss.enraged else 0.,delta*2.8)
		pressure=move_toward(pressure,boss.pressure/boss.limit,delta*4.2)
		shell=move_toward(shell,1. if boss.guards else 0.,delta*6.)
	elif closing:front=0.
	modulate.a=smoothstep(0.,1.,stage)
	position.y=555+12*(1.-modulate.a)
	tell.modulate=signal_color.lerp(Color.WHITE,change*3.9)
	tell.position.y=50+change*25
	if not Settings.reduced_motion:position.x=sin(tremor*83)*tremor*9.
	get_node("Inlay").queue_redraw()

func _gild(c:Control)->void:
	var a:=Vector2(300,100)
	var ink:=Color("d86f4f").lerp(Color("fc4b32"),heat)
	var glow:=Color("ffd595").lerp(Color("ffaf5d"),heat)
	var k:=smoothstep(.0,1.,stage)
	for side in [-1,1]:
		var tip:=Vector2(640+side*340*k,100)
		c.draw_line(tip,Vector2(640,100),Color("28191fd7"),11,true)
		for y in [-1,1]:
			var pt:=Vector2(640,100+y*7)
			c.draw_line(pt,tip+Vector2(0,y*7),Color(Ui.GOLD,.54),.92,true)
			c.draw_polyline(PackedVector2Array([tip+Vector2(-side*11,y*10),tip+Vector2(4*side,y*10),tip+Vector2(16*side,0),tip+Vector2(4*side,y*4)]),Ui.GOLD,1.1,true)
	if k<.999:return
	c.draw_line(a,a+Vector2(680*echo,0),glow,6,true)
	c.draw_line(a,a+Vector2(680*front,0),ink,6,true)
	c.draw_line(a-Vector2(0,2),a+Vector2(680*front,-2),Color("ffce8cb0"),1.3,true)
	if pressure>.002:
		var end:=339.*pressure
		for side in [-1,1]:
			var tip:=Vector2(640+side*end,111)
			c.draw_line(Vector2(640,111),tip,Color(Ui.SEA,.88),1.6,true)
			_gem(c,tip,2.5,Ui.SEA)
	if shell>.01:
		c.draw_line(a-Vector2(0,8),a+Vector2(680*front,-8),Color(Ui.SEA,shell),2.1,true)
	for x in [470,810]:c.draw_line(Vector2(x,96),Vector2(x,104),Color("3b191d"),1.6,true)
	_gem(c,Vector2(640,100),9.,Color("553029").lerp(Ui.GOLD,heat))
	_gem(c,Vector2(286,100),5.,glow)
	_gem(c,Vector2(994,100),5.,glow)
	if tremor>0:
		var u:=tremor/.265
		var at:=a+Vector2(680*front,0)
		c.draw_line(at+Vector2(0,-10)*u,at+Vector2(0,10)*u,Color(Color.WHITE,u),3,true)
		for n in 9:
			var d:=Vector2.from_angle(2.45+n*2.13)
			var p:=at+d*(28+n)*(1.-u)
			c.draw_line(p,p+d*6*u,Color(glow,u),1.5,true)

func _gem(c:Control,p:Vector2,r:float,tint:Color)->void:
	var v:=Vector2(0,r)
	var h:=Vector2(r*.64,0)
	var pts:=PackedVector2Array([p-v,p+h,p+v,p-h,p-v])
	c.draw_colored_polygon(pts,tint)
	c.draw_polyline(pts,Ui.GOLD,1.1,true)
