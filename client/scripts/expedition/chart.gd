extends Control
## 开启后先容纳已经描过的地区。缩放以鼠标所在的岩层为中心。
const Leads=preload("res://scripts/expedition/leads.gd")
const Ui=preload("res://components/folio.gd")
const Art=preload("res://components/art_util.gd")
const Icons=preload("res://components/relic_icons.gd")
const Survey=preload("res://scripts/expedition/survey.gd")
const Atlas=preload("res://scripts/expedition/atlas.gd")
const Ink=preload("res://scripts/expedition/cave_ink.gd")
const PRINTS=preload("res://assets/art/hollows/etchings.png")
# 铜版图案记在河谷、钟门、桥墩和各条支路的空白处。
const PRINT_LAYOUT={
	"well":[0,72,376,42],"pool":[1,232,247,49],"gallery":[2,220,67,87],"shell":[3,417,107,47],
	"ossuary":[4,403,261,79],"village":[5,569,81,107],"smithy":[6,553,358,73],"shed":[7,695,393,64],
	"cistern":[8,626,30,52],"chapel":[9,268,38,63],"junction":[10,777,128,62],"trestle":[11,931,36,59],
	"sump":[12,900,284,86],"winch":[13,996,289,65],"warden":[14,1174,118,76]}
const PAPER=preload("res://assets/art/hollows/ledger.png")
const SMOKE=Color("030910")
const COPPER=Color("ffa771")
const TIDE=Color("8bf9f4")
const MAX_ZOOM:=7.6
const LABELS={"pool":"回水廊","gallery":"白骨栈道","smithy":"铁匠铺","shed":"矿车棚","warden":"鸣钟深处"}
const SIGNS=["fire","cart","keeper","priest","engineer","altar","lift","lever","console","bell"]
const NAMES={"memory":"卷页","fire":"火堆","cart":"矿车站","keeper":"守灯人","priest":"祭司","engineer":"机械师","altar":"石眼","lift":"升降机","fuse":"齿芯","lever":"扳柄","sword":"旧剑","part":"调压器","console":"绞盘","bell":"钟绳","tonic":"药剂","tag":"名牌","valve":"阀轮"}
var map:Survey
var book
var player_pos:Vector2
var label:Label
var detail:Label
var percent:Label
var origin:=Vector2.ZERO
var zoom:=1.
var dragging:=false
var hovered:=""
var ink:=Ink.new()
var layer:=Control.new()
var glow:Texture2D
var age:=0.
var entries:Array[Dictionary]=[]
var mouse_enabled:=false
var foot:Label
var opening:=false
var overview_zoom:=1.
var overview_origin:=Vector2.ZERO
const SCREEN_MID:=Vector2(640.,360.)

func build(journal,where:Vector2)->void:
	book=journal
	map=Survey.new(book)
	player_pos=Survey.at(book.room,where)
	glow=Art.radial_texture(40)
	var page:=get_parent()
	var art:=Ui.picture(page,PAPER,Rect2(0,0,1280,720))
	art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	page.move_child(art,0)
	art.modulate=Color("dddad5")
	size=Vector2(1280,488)
	position=Vector2(0,93)
	clip_contents=true
	mouse_default_cursor_shape=Control.CURSOR_DRAG
	mouse_filter=MOUSE_FILTER_STOP
	ink.map=map
	ink.book=book
	add_child(ink)
	ink.trace_rooms()
	var drawings:=Node2D.new()
	ink.add_child(drawings)
	drawings.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var blend:=ShaderMaterial.new()
	blend.shader=preload("res://scripts/expedition/seal.gdshader")
	drawings.material=blend
	drawings.draw.connect(_prints.bind(drawings))
	layer.mouse_filter=MOUSE_FILTER_IGNORE
	layer.size=size
	add_child(layer)
	layer.draw.connect(_pins)
	Ui.shade(page,Rect2(0,0,1280,114),Color("01050a8a"),Color("06080c00"))
	Ui.shade(page,Rect2(0,538,1280,182),Color("040a0c00"),Color("02060bf2"))
	Ui.heading(page,"井下舆图",Rect2(103,16,320,73),46)
	Ui.rule(page,Vector2(449,46),382)
	Ui.label(page,"足 迹    %02d   /   %02d"%[book.visited.size(),Atlas.ROOMS.size()],Rect2(872,25,281,38),18,Ui.GOLD,Ui.RIGHT)
	percent=Ui.label(page,"",Rect2(975,60,175,26),14,Ui.FOG,Ui.RIGHT)
	label=Ui.label(page,"",Rect2(335,578,886,42),19,Ui.PAPER,Ui.RIGHT)
	label.add_theme_font_override("font",Ui.inscription())
	detail=Ui.label(page,Atlas.area(book.room)+"    /    "+Atlas.title(book.room),Rect2(63,578,308,45),19,TIDE)
	foot=Ui.label(page,"滚轮 / ±   缩放      拖动 / 方向键   移动      F   定位      R   全览",Rect2(411,646,657,37),16,Ui.FOG,Ui.RIGHT)
	Ui.rule(page,Vector2(66,630),1150)
	var legend:=Control.new()
	legend.mouse_filter=MOUSE_FILTER_IGNORE
	page.add_child(legend)
	legend.draw.connect(_legend.bind(legend))
	for id in map.plans:
		for site in map.plans[id].sites:
			if site.kind not in SIGNS or not book.trail.knows(id,site.pos-Vector2(0,14)):continue
			if site.kind=="fire" and not book.knows_fire(id):continue
			if site.kind in ["engineer","keeper","priest"] and Leads.actor(book,site.kind)==Leads.Mark.NONE:continue
			entries.append({"pos":Survey.at(id,site.pos)-Vector2(0,3),"type":site.kind,"id":site.id,"room":id})
	fit()
	overview_zoom=zoom
	overview_origin=origin
	if Settings.reduced_motion:locate()
	else:opening=true

func fit()->void:
	opening=false
	var box:=map.known.grow(30)
	for id in map.plans:
		if book.trail.counters[id]<96:continue
		var a:Array=PRINT_LAYOUT[id]
		box=box.merge(Rect2(Vector2(a[1],a[2])-Vector2.ONE*a[3]*.5,Vector2.ONE*a[3]))
	zoom=clampf(minf(1224./box.size.x,465./box.size.y),.88,5.1)
	origin=size*.5-box.get_center()*zoom
	_redraw_map()

func locate()->void:
	opening=false
	zoom=maxf(3.2,zoom)
	origin=SCREEN_MID-position-player_pos*zoom
	_redraw_map()

func zoom_at(point:Vector2,factor:float)->void:
	opening=false
	var new_value:=clampf(zoom*factor,.88,MAX_ZOOM)
	origin=point-(point-origin)*(new_value/zoom)
	zoom=new_value
	_redraw_map()

func _redraw_map()->void:
	var space:=map.known.grow(84)
	for i in 2:
		var lo:float=size[i]*.55-space.end[i]*zoom
		var hi:float=size[i]*.45-space.position[i]*zoom
		origin[i]=clampf(origin[i],lo,hi)
	ink.scale=Vector2.ONE*zoom
	ink.position=origin
	percent.text="缩放   %d %%"%int(zoom*100)
	layer.queue_redraw()

func _input(event:InputEvent)->void:
	if not is_visible_in_tree():return
	if event is InputEventKey and event.pressed:
		if Settings.keys.matches(event,"map") or Settings.keys.matches(event,"interact"):return
		match event.keycode:
			KEY_PLUS,KEY_EQUAL,KEY_KP_ADD:zoom_at(size*.5,1.21)
			KEY_MINUS,KEY_KP_SUBTRACT:zoom_at(size*.5,1./1.21)
			KEY_F:locate()
			KEY_R:fit()
			_:return
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		dragging=false

func _gui_input(event:InputEvent)->void:
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			dragging=event.pressed
			if dragging:opening=false
		elif event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_UP:zoom_at(event.position,1.22)
		elif event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_DOWN:zoom_at(event.position,1./1.22)
		elif event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:fit()
	elif event is InputEventMouseMotion:
		mouse_enabled=true
		if dragging:
			origin+=event.relative
			_redraw_map()
	accept_event()

func _process(dt:float)->void:
	age+=dt
	var axis:=Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	if opening and age>.28:
		var t:=smoothstep(.28,1.09,age)
		var focus:=minf(overview_zoom*1.53,MAX_ZOOM)
		zoom=lerpf(overview_zoom,focus,t)
		origin=overview_origin.lerp(SCREEN_MID-position-player_pos*focus,t)
		_redraw_map()
		if t>=1.:opening=false
	if axis.length_squared()>.1:
		opening=false
		origin-=axis*dt*448.
		mouse_enabled=false
		_redraw_map()
	layer.queue_redraw()

func _prints(node:Node2D)->void:
	var span:=PRINTS.get_width()/4.
	for id in map.plans:
		if book.trail.counters[id]<96:continue
		var a:Array=PRINT_LAYOUT[id]
		var diameter:float=a[3]
		var region:=Rect2(Vector2(int(a[0])%4,floori(a[0]/4.))*span+Vector2.ONE*5.,Vector2.ONE*(span-10.))
		var pos:=Vector2(a[1],a[2])
		var cell:=Rect2(pos-Vector2.ONE*diameter*.5,Vector2.ONE*diameter)
		node.draw_texture_rect_region(PRINTS,cell,region,Color(1.,1.,1.,.73 if id==book.room else .47))

func _legend(node:Control)->void:
	for i in 5:
		var p:=Vector2(72+i*84,665)
		if i==4:Leads.draw_mark(node,p,Leads.Mark.ASK,1.51)
		else:_badge(node,p,["self","fire","cart","lock"][i])
		node.draw_string(Ui.FONT,p+Vector2(14,6),["自己","火堆","矿车","未通","交谈"][i],HORIZONTAL_ALIGNMENT_LEFT,-1,15,Ui.FOG)

func _pins()->void:
	var pos:=get_local_mouse_position() if mouse_enabled else Vector2(-600,-600)
	var player:=origin+player_pos*zoom
	var tip:String=book.objective()
	var place:String=book.room
	for id in map.plans:
		var cut:Rect2=book.trail.bounds[id]
		var rect:=Rect2(Survey.ORIGIN[id]+cut.position*Survey.S,cut.size*Survey.S)
		if rect.has_point((pos-origin)/zoom):place=id
		var at:=origin+Vector2(rect.get_center().x,rect.position.y)*zoom
		var name_line:String=LABELS.get(id,Atlas.title(id)) if zoom<1.4 else Atlas.title(id)
		var color:=Atlas.tone(id)
		if id==book.room:color=TIDE
		at.y-=11.
		if at.y<19 and at.y>-30:at.y=19
		if at.distance_to(player)<55.:at.y-=26
		if id=="well":at+=Vector2(0,-6)
		_inscribe(name_line,at,color,16 if zoom<1.28 else 19)
	for link in map.links:
		var point:Vector2=origin+link.pin*zoom
		if not link.lock.is_empty():
			_badge(layer,point,"lock")
			if point.distance_to(pos)<27.:tip=link.lock
		elif link.stub:
			_inscribe("?",point+Vector2(0,6),Ui.GOLD,18)
	for mark in entries:
		var kind:String=mark.type
		var p:Vector2=origin+mark.pos*zoom
		var task:=Leads.actor(book,kind)
		if zoom<1.8 and kind not in ["fire","cart"] and task==Leads.Mark.NONE:continue
		if task!=Leads.Mark.NONE:p.y-=13.
		if player.distance_to(p)<18.:p.y-=20.
		var near:=pos.distance_to(p)<18.
		if near:
			tip=NAMES[kind]+"    /    "+Atlas.title(mark.room)
			if task!=Leads.Mark.NONE:tip+="      "+["","可以交谈","可以交付","听取提议"][task]
		if kind=="cart" and zoom<=1.3:p.x-=3.
		if kind=="fire" and mark.room==book.hearth:
			layer.draw_circle(p,11.,Ui.GOLD,false,1.25,true)
		if task!=Leads.Mark.NONE:Leads.draw_mark(layer,p,task,1.75)
		else:_badge(layer,p,kind)
		if near:layer.draw_arc(p,12.,0.,TAU,24,Ui.PAPER,1.,true)
	var beat:=.52 if Settings.reduced_motion else .5+.5*sin(age*3.8)
	var halo:=Vector2.ONE*(51.+beat*20.)
	layer.draw_texture_rect(glow,Rect2(player-halo*.5,halo),false,Color(TIDE,.48))
	layer.draw_circle(player,11.+beat*5.,Color(TIDE,.78-beat*.55),false,1.2,true)
	_badge(layer,player,"self")
	if player.distance_to(pos)<15.:tip="你在这里。"
	mouse_default_cursor_shape=Control.CURSOR_MOVE if dragging else Control.CURSOR_DRAG
	if place!=hovered:
		hovered=place
		detail.text=Atlas.area(hovered)+"    /    "+Atlas.title(hovered)
	if tip!=label.text:label.text=Settings.keys.render(tip)

func _inscribe(line:String,p:Vector2,tint:Color,pixels:int)->void:
	var font:=Ui.inscription()
	var start:=p.round()-Vector2(ceilf(font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x*.5),0.)
	layer.draw_string_outline(font,start,line,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,5,Color("060d16ef"))
	layer.draw_string(font,start,line,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,tint)

func _badge(node:Control,p:Vector2,kind:String)->void:
	p=p.round()
	node.draw_circle(p,9.,Color("06101cea"),true,-1,true)
	match kind:
		"self":
			var gem:=PackedVector2Array([p-Vector2(0,8),p+Vector2(5,0),p+Vector2(0,8),p-Vector2(5,0)])
			node.draw_colored_polygon(gem,TIDE)
			node.draw_line(p-Vector2(0,3),p+Vector2(0,3),Color("fffbe1"),1.8,true)
		"lock":
			node.draw_arc(p-Vector2(0,1),3.3,PI,TAU,14,COPPER,1.7,true)
			node.draw_rect(Rect2(p+Vector2(-4.5,-1),Vector2(9,6)),COPPER)
			node.draw_line(p,p+Vector2(0,3),SMOKE,1.29)
		"cart":
			node.draw_colored_polygon(PackedVector2Array([p+Vector2(-6,-5),p+Vector2(6,-5),p+Vector2(4,2),p+Vector2(-4,2)]),Ui.PAPER)
			for i in [-1,1]:node.draw_circle(p+Vector2(i*3,4.5),1.5,Ui.GOLD,true,-1,true)
		"fire":
			var fire:=PackedVector2Array([p+Vector2(-1,5),p+Vector2(-5,2),p+Vector2(-4,-4),p+Vector2(-2,-2),p+Vector2(1,-8),p+Vector2(5,0),p+Vector2(4,4)])
			node.draw_colored_polygon(fire,Color("ff8837"))
			node.draw_circle(p+Vector2(0,2),2.66,Color("ffed9a"),true,-1,true)
		_:
			var icon:Texture2D=Icons.get_icon({"lift":"guard","console":"valve","altar":"vision"}.get(kind,"lamp"))
			node.draw_texture_rect(icon,Rect2(p-Vector2(9,9),Vector2(18,18)),false)
