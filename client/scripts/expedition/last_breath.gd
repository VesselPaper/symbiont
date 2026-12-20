extends Control
## 契约还没有成立，井底一直在动。线的一头跟着画面中的胸口。
const Ui=preload("res://components/folio.gd")
const Art=preload("res://components/art_util.gd")
const COLD=Color("91e7f1")
const WARM=Color("ee9670")
var menu
var age:=0.
var resonance:=0.
var pulse_age:=1.46
var side:=0
var veil:=Control.new()
var ink:=Control.new()
var glow:Texture2D
var wake:=false
var wake_clock:=0.
var location:=Vector2(640,380)
var waking_strength:=0.

func present(overlay)->void:
	menu=overlay
	size=Vector2(1280,720)
	mouse_filter=MOUSE_FILTER_IGNORE
	glow=Art.radial_texture(64)
	for c in [veil,ink]:
		c.size=size
		c.mouse_filter=MOUSE_FILTER_IGNORE
		add_child(c)
	Ui.shade(veil,Rect2(0,0,1280,325),Color("010407f2"),Color("00050900"))
	Ui.shade(veil,Rect2(0,392,1280,328),Color("00060800"),Color("000104fe"))
	Ui.label(ink,"有 人 在 我 胸 口 敲 了 两 下",Rect2(190,75,900,39),17,Color("afaea1"),Ui.CENTER)
	var whisper:=Ui.label(ink,"「 还想见你父亲吗？把下一口气借给我。」",Rect2(54,116,1172,84),32,Ui.PAPER,Ui.CENTER)
	whisper.add_theme_font_override("font",Ui.inscription())
	Ui.rule(ink,Vector2(493,216),294)
	Ui.label(ink,"←  →   选择                     K   回应",Rect2(190,655,900,34),16,Color("929d99"),Ui.CENTER)
	for i in 2:
		var b:Button=menu._option("",Rect2(314+i*370,493,282,136),menu._refuse if i else menu.world.accept)
		b.set_meta("silent",true)
		var glyph:=Ui.heading(b,"生" if i==0 else "死",Rect2(0,0,282,82),65,COLD if i==0 else WARM,Ui.CENTER)
		Ui.label(b,"把下一口气借给它" if i==0 else "让心跳停在这里",Rect2(0,86,282,37),19,Ui.PAPER,Ui.CENTER)
		b.focus_entered.connect(_choose.bind(i))
		Ui.unveil(glyph,Vector2(0,10),.16+i*.06,.29)
		Ui.unveil(b,Vector2.ZERO,.1,.32)
	menu._row(menu.actions)
	Ui.unveil(ink,Vector2.ZERO,0,.48)
	Ui.unveil(veil,Vector2.ZERO,0,.48)
	_choose(0)
	GameManager.play_sfx("voice_whisper",-4.0,.76)

func _choose(which:int)->void:
	side=which
	for i in menu.actions.size():
		menu.actions[i].self_modulate.a=1.
		for text in menu.actions[i].get_children():
			text.self_modulate.a=1. if which==i else .62

func awaken()->void:
	wake=true
	for b in menu.actions:
		b.disabled=true
		b.hide()
	ink.hide()
	pulse_age=1.46

func _process(dt:float)->void:
	age+=dt
	pulse_age+=dt
	if pulse_age>=1.46 and (not wake or wake_clock<1.7):
		pulse_age=0
		GameManager.play_sfx("heartbeat",-4. if not wake else -1.,1. if not wake else 1.11)
	var beat:=exp(-pulse_age*6.3)
	if pulse_age>.19:beat+=.59*exp(-(pulse_age-.19)*10.)
	resonance=beat*(.18 if Settings.reduced_motion else 1.)
	if wake:
		wake_clock+=dt
		waking_strength=smoothstep(.08,.64,wake_clock)*(1.-smoothstep(.65,1.84,wake_clock))
		veil.modulate.a=1.-smoothstep(.35,2.5,wake_clock)
	var hero=menu.world.hero
	location=hero.get_global_transform_with_canvas()*Vector2(-6,2)
	queue_redraw()

func _light(point:Vector2,spread:Vector2,tone:Color,alpha:float)->void:
	draw_texture_rect(glow,Rect2(point-spread*.5,spread),false,Color(tone,alpha))

func _draw()->void:
	if not is_instance_valid(menu):return
	var t:=minf(1.,age*2.)
	var close:=smoothstep(.14,.79,wake_clock)
	var tone:=COLD if side==0 else WARM
	var heart:=location
	if not wake or wake_clock<1.19:
		_light(heart,Vector2(190,98)*(1.+resonance*.34),tone,(.13+.19*resonance)*t*(1.-close))
		for i in 2:
			var target:=Vector2(455+370*i,488)
			var strength:=(1. if i==side else .23)*t*(1.-close)
			var hue:=COLD if i==0 else WARM
			var ray:=PackedVector2Array()
			for j in 77:
				var f:=j/76.*(1.-close)
				var p:=heart.bezier_interpolate(heart+Vector2(130*(2*i-1),-59),target-Vector2(3,47),target,f)
				var sway:=sin(f*PI)*(sin(f*17.-age*2.)*2.+sin(f*32.+age)*.9)
				p.y+=sway*(.18 if Settings.reduced_motion else 1.)
				ray.append(p)
			draw_polyline(ray,Color(hue,strength*.12),4.,true)
			draw_polyline(ray,Color(hue,strength*.7),.84,true)
			var travel:=clampf(pulse_age*.93,.0,1.)
			var pt:=ray[mini(76,int(76*travel))]
			_light(pt,Vector2(39,39),hue,strength*(1.-travel))
			draw_circle(pt,2.3,Color(hue,strength*(1.-travel)),true,-1,true)
			if i==side and not wake:
				draw_colored_polygon(PackedVector2Array([target-Vector2(4,0),target-Vector2(0,6),target+Vector2(4,0),target+Vector2(0,6)]),hue)
				_light(target+Vector2(0,45),Vector2(232,137),hue,.16+.12*resonance)
	if wake and wake_clock<1.84:
		var energy:=(.24 if Settings.reduced_motion else 1.)*waking_strength
		_light(heart,Vector2(480,203),COLD,.57*energy)
		_light(heart,Vector2(1000,790),COLD,.27*energy)
		for j in 64:
			var direction:=Vector2.from_angle(j*2.4)*Vector2(1.,.53)
			var r:=(j%13*19+148)*(1.-smoothstep(.0+float(j%9)*.082,.99+j%9*.06,wake_clock))
			var dot:=heart+direction*r
			draw_line(dot,dot+direction*r*.084,Color(COLD,energy*.86),1.34,true)
			_light(dot,Vector2(12,12),COLD,energy*.65)
