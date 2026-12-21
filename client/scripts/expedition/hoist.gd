extends AnimatableBody2D
## 卸下调压器后，配重将空舱带回检修层。落地后才识别乘客，台面仍能下穿。
const STOCK=preload("res://assets/art/hollows/timbers.png")
const TOP:=451.
const LOW:=745.
const RIDE:=2.52
enum Motion { WAIT, RISE, TOP_STOP, RETURN }
var state:=Motion.WAIT
var age:=0.
var rider
var book

func prepare(hero,journal)->void:
	rider=hero
	book=journal
	name="ServiceLift"
	# 在物理帧里写入位置，暂停时引擎无需再排一次同步。
	sync_to_physics=false
	position=Vector2(1696,LOW)
	collision_layer=1
	collision_mask=0
	z_index=0
	add_to_group("thin_floor")
	var box:=CollisionShape2D.new()
	var shape:=RectangleShape2D.new()
	shape.size=Vector2(121,10)
	box.position.y=5
	box.shape=shape
	box.one_way_collision=true
	box.one_way_collision_margin=4
	add_child(box)

func _physics_process(dt:float)->void:
	if not book.has("part"):return
	age+=dt
	var aboard:bool=absf(rider.position.x-position.x)<54 and absf(rider.position.y+13-position.y)<4 and rider.is_on_floor() and not rider._is_dead
	match state:
		Motion.WAIT:
			if not aboard:age=0.
			if age>=.38:
				_change(Motion.RISE)
				GameManager.play_sfx("chain",-5.,.88)
		Motion.RISE:
			position.y=lerpf(LOW,TOP,smoothstep(0.,RIDE,age))
			if age>=RIDE:
				_change(Motion.TOP_STOP)
				GameManager.play_sfx("gate",-8.,1.17)
		Motion.TOP_STOP:
			if age>=1.2:_change(Motion.RETURN)
		Motion.RETURN:
			position.y=lerpf(TOP,LOW,smoothstep(0.,RIDE,age))
			if age>=RIDE:_change(Motion.WAIT)
	queue_redraw()

func _change(next:Motion)->void:
	state=next
	age=0.

func _draw()->void:
	var awake:bool=book.has("part")
	for side in [-1.,1.]:
		var x:float=side*53.
		var top:float=TOP-position.y-5
		draw_line(Vector2(x,top),Vector2(x,1),Color("0d0f14"),2.8,true)
		draw_line(Vector2(x-.6,top),Vector2(x-.6,1),Color("83654a"),.78,true)
		for t in range(-3,int(top),-10):
			draw_line(Vector2(x-1,t+1),Vector2(x+1,t-1),Color("bf9263"),1.,true)
	draw_texture_rect_region(STOCK,Rect2(-63,-1.5,126,28),Rect2(10,265,1232,230),Color("ab9a83"))
	for x in [-53,53]:
		draw_rect(Rect2(x-5,-4,10,15),Color("282733"))
		draw_circle(Vector2(x,0),4.8,Color("b3854b"),true,-1,true)
		draw_circle(Vector2(x,0),2.81,Color("87f3eb") if awake else Color("573c23"),true,-1,true)
	if awake:
		draw_line(Vector2(-46,-1),Vector2(46,-1),Color("7ddad991"),1.3,true)
