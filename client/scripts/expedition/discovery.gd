extends RefCounted
## 走过的岩段按房间分开记。每格 32 像素，保存一整幕最多约 30 KB。
const Atlas = preload("res://scripts/expedition/atlas.gd")
const CELL := 32
var grids: Dictionary = {}
var bounds: Dictionary = {}
var last := Vector2.INF
var last_room := ""
var last_blind := true
var counters: Dictionary = {}

static func dimensions(id: String) -> Vector2i:
	var row: Array = Atlas.ROOMS[id]
	return Vector2i(ceili(float(row[3])/CELL), ceili(float(row[4])/CELL))

func _extend(id: String, x: int, y: int) -> void:
	var tile := Rect2(x*CELL,y*CELL,CELL,CELL)
	bounds[id] = bounds[id].merge(tile) if bounds.has(id) else tile
	counters[id] = counters.get(id,0)+1

static func _shadow(wall:Rect2,a:Vector2,b:Vector2)->bool:
	var d:=b-a
	var enter:=0.
	var leave:=1.
	for axis in 2:
		if absf(d[axis])<.001:
			if a[axis]<wall.position[axis] or a[axis]>wall.end[axis]:return false
			continue
		var near:float=(wall.position[axis]-a[axis])/d[axis]
		var far:float=(wall.end[axis]-a[axis])/d[axis]
		enter=maxf(enter,minf(near,far))
		leave=minf(leave,maxf(near,far))
		if enter>leave:return false
	return (1.-enter)*d.length()>CELL*.84

func explore(plan, pos: Vector2, blind: bool) -> void:
	if not Rect2(Vector2.ZERO,plan.size).has_point(pos):return
	var id: String = plan.id
	if id==last_room and last_blind==blind and last.distance_squared_to(pos)<144.:return
	last=pos
	last_room=id
	last_blind=blind
	var size:=dimensions(id)
	if not grids.has(id):
		var blank:=PackedByteArray()
		blank.resize(size.x*size.y)
		grids[id]=blank
	var bits:PackedByteArray=grids[id]
	var eye:=pos-Vector2(0,10)
	var radius:=Vector2(102,74) if blind else Vector2(226,143)
	var near:=Rect2(eye-radius,radius*2.)
	var rocks:Array[Rect2]=[]
	for tile in plan.surfaces:
		if tile.type=="rock" and near.intersects(tile.box):rocks.append(tile.box)
	for y in range(maxi(0,floori(near.position.y/CELL)), mini(size.y,ceili(near.end.y/CELL))):
		for x in range(maxi(0,floori(near.position.x/CELL)), mini(size.x,ceili(near.end.x/CELL))):
			var i:=y*size.x+x
			if bits[i] == 255:continue
			var point:=(Vector2(x,y)+Vector2(.5,.5))*CELL
			if ((point-eye)/radius).length_squared()>1.:continue
			var blocked:=false
			for wall in rocks:
				# 把岩面本身描出来，留白藏在石墙后面的支路。
				if _shadow(wall,eye,point):
					blocked=true
					break
			if blocked:continue
			bits[i]=255
			_extend(id,x,y)

func knows(id: String, p: Vector2) -> bool:
	if not grids.has(id):return false
	var size:=dimensions(id)
	var c:=Vector2i((p/float(CELL)).floor())
	return c.x>=0 and c.y>=0 and c.x<size.x and c.y<size.y and grids[id][c.y*size.x+c.x]==255

func image(id:String) -> ImageTexture:
	var size:=dimensions(id)
	var img:=Image.create_from_data(size.x,size.y,false,Image.FORMAT_R8,grids[id])
	return ImageTexture.create_from_image(img)

func pack() -> Dictionary:
	var out:Dictionary={}
	for id in grids:
		out[id]=Marshalls.raw_to_base64(grids[id])
	return out

func restore(raw:Variant, visited:Dictionary) -> void:
	grids.clear()
	bounds.clear()
	counters.clear()
	last=Vector2.INF
	if not raw is Dictionary:return
	for id in raw:
		if not visited.has(id) or not Atlas.ROOMS.has(id) or not raw[id] is String:continue
		var size:=dimensions(id)
		if raw[id].length()>size.x*size.y*2:continue
		var bits:=Marshalls.base64_to_raw(raw[id])
		if bits.size()!=size.x*size.y:continue
		for i in bits.size():
			if bits[i]==255:_extend(id,i%size.x,i/size.x)
		if bounds.has(id):grids[id]=bits
