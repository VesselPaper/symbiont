extends RefCounted
## 火弹以火核为锚，地波和地火始终与脚下岩石对齐。各行留白不同，单独切分。
const FLAMES := preload("res://assets/art/hollows/embers.png")
const BANDS := [50,311,585,935,1232]

static func cel(canvas:CanvasItem, row:int, frame:int, rect:Rect2, tint:=Color.WHITE) -> void:
	var x:=313.5*clampi(frame,0,3)
	var src:=Rect2(x+3,BANDS[row]+2,307,BANDS[row+1]-BANDS[row]-4)
	canvas.draw_texture_rect_region(FLAMES,rect,src,tint)

static func rake(canvas:CanvasItem, age:float, side:float, reach:float, y:float)->void:
	var u:=clampf(age/.295,0,1)
	canvas.draw_set_transform(Vector2(0,y),0,Vector2(side,1))
	cel(canvas,3,int(u*4),Rect2(-.14*reach,-.72*reach,1.32*reach,1.24*reach),Color(1,1,1,1-smoothstep(.69,1,u)))
	canvas.draw_set_transform(Vector2.ZERO)

static func mark_floor(canvas:CanvasItem, p:Vector2, width:float, t:float, color:Color)->void:
	var strength:=.36+.64*smoothstep(.22,1,t)
	canvas.draw_line(p-Vector2(width,0),p+Vector2(width,0),Color(color,.46*strength),4.2,true)
	canvas.draw_line(p-Vector2(width*t,0),p+Vector2(width*t,0),color,1.25,true)
	for side in [-1,1]:
		var point:=p+Vector2(side*width,-2)
		canvas.draw_colored_polygon(PackedVector2Array([point,point+Vector2(3,-4),point+Vector2(0,-10),point-Vector2(3,4)]),Color(color,strength))
	for i in 9:
		var a:=fposmod(t*2+i*1.312,1)
		var s:=p+Vector2(sin(i*27.)*width*.87,-a*(7+t*14))
		canvas.draw_line(s,s+Vector2(0,-2.7),Color(color,(1.-a)*strength),1,true)
