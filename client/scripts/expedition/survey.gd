extends RefCounted
## 地下剖面。坐标换算、截面和出口都从实际房间读取。只手排房间在纸上的原点和洞间弯道。
const Atlas=preload("res://scripts/expedition/atlas.gd")
const S=.094
const ORIGIN={
	"well":Vector2(44,367), "pool":Vector2(110,244),
	"gallery":Vector2(144,117), "ossuary":Vector2(338,318),
	"shell":Vector2(356,140), "chapel":Vector2(312,25),
	"village":Vector2(517,144), "smithy":Vector2(495,264),
	"shed":Vector2(640,278), "cistern":Vector2(679,21),
	"junction":Vector2(744,148), "trestle":Vector2(903,30),
	"sump":Vector2(823,334), "winch":Vector2(949,153),
	"warden":Vector2(1120,163)
}
const ROUTES={
	"well/pool":[[265,380],[270,351],[175,340],[92,351],[78,319],[90,308]],
	"pool/gallery":[[76,272],[75,237],[91,193],[125,169]],
	"gallery/ossuary":[[130,195],[163,220],[298,224],[322,265],[304,331],[318,360]],
	"gallery/shell":[[327,166],[338,178]],
	"gallery/chapel":[[331,127],[303,115],[278,92],[290,73]],
	"shell/village":[[476,191],[496,204]],
	"chapel/village":[[455,79],[472,131],[489,153]],
	"village/smithy":[[584,235],[498,247],[479,297]],
	"village/shed":[[655,235],[629,259],[618,302]],
	"village/cistern":[[723,164],[701,130],[648,99],[653,66]],
	"village/junction":[[711,203],[730,195]],
	"junction/trestle":[[913,156],[870,128],[877,83]],
	"junction/sump":[[900,238],[813,281],[802,365]],
	"ossuary/sump":[[486,369],[548,423],[738,431],[793,401]],
	"trestle/winch":[[1115,75],[1121,112],[1002,138],[937,163],[935,185]],
	"sump/winch":[[1028,395],[1065,339],[1044,269],[954,247],[933,222]],
	"winch/warden":[[1102,201],[1114,211]]
}
var plans:Dictionary={}
var links:Array[Dictionary]=[]
var known:Rect2

func _init(book)->void:
	for id in book.visited:
		if not ORIGIN.has(id) or not book.trail.bounds.has(id):continue
		var plan=Atlas.make(id)
		plans[id]=plan
		var explored:Rect2=book.trail.bounds[id]
		var paper:=Rect2(ORIGIN[id]+explored.position*S,explored.size*S)
		known=known.merge(paper) if known.has_area() else paper
	for code in ROUTES:
		var a:String=code.get_slice("/",0)
		var b:String=code.get_slice("/",1)
		if not plans.has(a) and not plans.has(b):continue
		var start=plans.get(a) if plans.has(a) else Atlas.make(a)
		var end=plans.get(b) if plans.has(b) else Atlas.make(b)
		var found_a:bool=book.trail.knows(a,start.exits[b].pos-Vector2(0,14))
		var found_b:bool=book.trail.knows(b,end.exits[a].pos-Vector2(0,14))
		if not found_a and not found_b:continue
		var rule:String=start.exits[b].rule
		if rule.is_empty():rule=end.exits[a].rule
		var points:=PackedVector2Array([at(a,start.exits[b].pos)-Vector2(0,4)])
		for p in ROUTES[code]:points.append(Vector2(p[0],p[1]))
		points.append(at(b,end.exits[a].pos)-Vector2(0,4))
		var route:=PackedVector2Array()
		for i in range(1,points.size()):
			for k in 7:
				route.append(points[i-1].cubic_interpolate(points[i],points[maxi(0,i-2)],points[mini(points.size()-1,i+1)],float(k)/7.))
		route.append(points[-1])
		var stub:=not found_a or not found_b
		if stub:
			if not found_a:route.reverse()
			var length:=0.
			for i in range(1,route.size()):
				length+=route[i].distance_to(route[i-1])
				if length>=24.:
					route.resize(i+1)
					break
		var lock:String=book.lock_reason(rule)
		links.append({"path":route,"lock":lock,"rule":rule,"a":a,"b":b,"stub":stub,
			"pin":route[-1] if stub else route[route.size()/2]})

static func at(id:String,pos:Vector2)->Vector2:
	return ORIGIN[id]+pos*S

static func bounds(id:String)->Rect2:
	var info:Array=Atlas.ROOMS[id]
	return Rect2(ORIGIN[id],Vector2(info[3],info[4])*S)
