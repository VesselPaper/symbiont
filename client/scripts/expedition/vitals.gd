extends Control
## 心火以真实生命为准。动画只保留上一格的碎片和增减量，绝不等待演出才更新可用状态。
const Ui=preload("res://components/folio.gd")
const Relic=preload("res://components/relic_icons.gd")
const Art=preload("res://scripts/expedition/illustrations.gd")
var hero
var book
var hp:=0
var last_coins:=0
var last_tonics:=0
var shown:=0.
var coin_change:=0
var tonic_change:=0
var coin_time:=0.
var tonic_time:=0.
var recharge:=0.
var could_travel:=true
var travel:=0.
var jump:=0.
var on_ground:=false
var time:=0.
var pop:Array[float]=[]
var mended:Array[bool]=[]
var was_guarded:=false
var break_time:=0.
var eye_closed:=.0
var glow:Texture2D

func init(player,journal)->void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter=MOUSE_FILTER_IGNORE
	size=Vector2(355,159)
	hero=player
	book=journal
	glow=Art._light()
	hp=hero.hp
	last_coins=book.coins
	last_tonics=book.tonics
	shown=last_coins
	for i in hero.MAX_HP:
		pop.append(0.)
		mended.append(false)
	on_ground=hero.is_on_floor()

func _process(delta:float)->void:
	if not is_instance_valid(hero):return
	time+=delta
	coin_time=maxf(0,coin_time-delta)
	tonic_time=maxf(0,tonic_time-delta)
	jump=maxf(0,jump-delta)
	recharge=maxf(0,recharge-delta)
	break_time=maxf(0,break_time-delta)
	if was_guarded and not hero.travel_guard:break_time=.51
	was_guarded=hero.travel_guard
	eye_closed=move_toward(eye_closed,0. if book.has("vision") else 1.,delta*.91)
	if hero.hp!=hp:
		for i in range(mini(hp,hero.hp),maxi(hp,hero.hp)):
			mended[i]=hero.hp>hp
			pop[i]=.64+(.085*(i-hp) if mended[i] else 0.)
		hp=hero.hp
	for i in pop.size():pop[i]=maxf(0,pop[i]-delta)
	if last_coins!=book.coins:
		coin_change=(coin_change if coin_time>.76 else 0)+book.coins-last_coins
		coin_time=1.32
		last_coins=book.coins
	shown=move_toward(shown,book.coins,delta*maxf(16,absf(book.coins-shown)*9.5))
	if last_tonics!=book.tonics:
		tonic_time=1.25
		tonic_change=book.tonics-last_tonics
		last_tonics=book.tonics
	var movement=hero.traversal
	if movement:
		travel=clampf(1.-movement.cooldown/movement.RECOVERY,0,1)
		var available:bool=travel>=.999 and (not movement.aerial or hero.is_on_floor()) and (not book.has("graft") or hero.is_on_floor() or hero._coyote_timer>0)
		if not could_travel and available:recharge=.36
		could_travel=available
	if on_ground and not hero.is_on_floor() and hero.velocity.y < -100:jump=.38
	on_ground=hero.is_on_floor()
	queue_redraw()

func _relic(key:String,p:Vector2,long_edge:float,c:=Color.WHITE)->void:
	var icon:=Relic.get_icon(key)
	var dims:=icon.get_size()
	dims*=long_edge/maxf(dims.x,dims.y)
	draw_texture_rect(icon,Rect2(p-dims*.5,dims),false,c)

func _shine(p:Vector2,diameter:float,c:Color)->void:
	draw_texture_rect(glow,Rect2(p-Vector2.ONE*diameter*.5,Vector2.ONE*diameter),false,c)

func _num(value:String,p:Vector2,color:Color,pixels:int)->void:
	draw_string_outline(Ui.FONT,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,4,Color("070b12ab"))
	draw_string(Ui.FONT,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,color)

func _draw()->void:
	if not is_instance_valid(hero):return
	var origin:=Vector2(60,55)
	draw_line(Vector2(75,46),Vector2(254,46),Color("c2996187"),1.,true)
	draw_line(Vector2(94,50),Vector2(228,50),Color("c2996147"),.8,true)
	_shine(origin,103,Color("090b12e0"))
	if hero.travel_guard:
		_shine(origin,99,Color("9debf770"))
		draw_arc(origin,32,.26,TAU-.26,46,Ui.SEA,1.3,true)
		_relic("guard",origin,65)
	else:
		_relic("vision",origin,66,Color.WHITE.lerp(Color("464045"),eye_closed))
	if break_time>0:
		var q:=1.-break_time/.51
		draw_arc(origin,30+q*34,-.9,5.,43,Color(Ui.GOLD,1-q),1.7,true)
	if hp<=1 and hp>0:
		_shine(origin,113,Color("ff8660",.19+.15*sin(time*5.)))
	if jump>0:
		var j:=1.-jump/.38
		draw_arc(origin,32+6*j,PI*.5-2.4*j,PI*.5+2.4*j,32,Color(Ui.SEA,1-j),1.5,true)
	for i in pop.size():_vial(i)
	var p:=Vector2(111,83)
	_relic("coins",p,24+3*smoothstep(1.,1.31,coin_time))
	_num(str(roundi(shown)),p+Vector2(18,7),Ui.GOLD,18)
	if coin_time>0:_delta(p,coin_change,coin_time)
	p.x=204
	_relic("tonic",p,27+3*smoothstep(.94,1.25,tonic_time),Color.WHITE if last_tonics>0 else Color("868c91"))
	_num(str(last_tonics),p+Vector2(18,7),Ui.PAPER if last_tonics>0 else Ui.FOG,18)
	_num(Settings.keys.name_for("drink"),p+Vector2(38,6),Color(Ui.GOLD,.87),14)
	if tonic_time>0:_delta(p,tonic_change,tonic_time)
	if book.has("regulator"):_ability()

func _vial(i:int)->void:
	var p:=Vector2(110+i*32,42)
	var q:=clampf(1.-pop[i]/.64,0,1)
	var lit:=i<hp and pop[i]<=.64
	_relic("spent",p,36)
	if lit:
		_shine(p,46,Color("4fdef6",.17+.04*sin(time*2+i)))
		_relic("life",p,36+sin(q*PI)*5)
	if q>=1. or pop[i]>.64:return
	var fill:=mended[i]
	var tone:=Ui.SEA if fill else Ui.DANGER
	_shine(p,74,Color(tone,.77*(1.-q)))
	if not Settings.reduced_motion:
		for k in 9:
			var u:=1.-q if fill else q
			var d:=Vector2.from_angle(TAU*k/9+.24)
			var pt:=p+d*(16+k%3*7)*sqrt(u)+Vector2(0,25*u*u)
			var diag:=d.orthogonal()*(1.-q)*2
			draw_colored_polygon(PackedVector2Array([pt-d*4,pt+diag,pt+d*3,pt-diag]),Color(tone,1.-q))
	draw_arc(p,12.+q*14.,.0,TAU,25,Color(tone,1.-q),1.2,true)

func _delta(p:Vector2,n:int,t:float)->void:
	if not n:return
	var offset:=13.*smoothstep(.0,.44,t)
	var color:=Ui.SEA if n>0 else Ui.DANGER
	_num(("%+d"%n),p+Vector2(16,18+offset),Color(color,smoothstep(.0,.4,t)),15)

func _ability()->void:
	var p:=Vector2(60,121)
	var graft:bool=book.has("graft")
	var tint:=Color("ffc27b") if graft else Color("91e5f6")
	var r:=20.5
	draw_circle(p,r,Color("10101ccb"),true,-1,true)
	draw_arc(p,r,-PI*.5,PI*1.5,45,Color("886e51"),1.5,true)
	_relic("graft" if graft else "regulator",p,32,Color.WHITE if could_travel else Color(.43,.43,.5))
	draw_arc(p,r,-PI*.5,-PI*.5+TAU*travel,51,tint if could_travel or travel<1. else Color(tint,.23),1.9,true)
	if recharge>0 and could_travel:
		var k:=recharge/.36
		draw_arc(p,r+12*(1.-k),0.,TAU,36,Color(tint,k),1.4,true)
		_shine(p,64,Color(tint,.41*k))
	_num(Settings.keys.name_for("traverse"),Vector2(41,163),tint if could_travel else Ui.FOG,14)
