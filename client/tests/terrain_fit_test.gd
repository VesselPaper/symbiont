extends SceneTree
## 每次改房间后，连同洞口和岩顶复核。所有坐标用角色能站立的表面。
const Atlas = preload("res://scripts/expedition/atlas.gd")
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	for id in Atlas.ROOMS:
		var room := Atlas.make(id)
		for surface in room.surfaces:
			if surface.type=="rock":
				continue
			var box: Rect2 = surface.box
			var path := Rect2(box.position-Vector2(0,49),Vector2(box.size.x,61))
			for other in room.surfaces:
				if other.type!="rock": continue
				var overlap := path.intersection(other.box)
				checks += 1
				if overlap.size.x>0.5 and overlap.size.y>0.5:
					failures.append("%s 台面 %s 侵入岩层 %s 覆盖 %s" % [id,box,other.box,overlap.size])
		for spec in room.sites+room.decor+room.enemies:
			var p: Vector2=spec.pos
			if spec.kind in ["moth"]: continue
			var floor_found:=false
			if spec.kind=="cascade":
				for h in room.hazards:
					if h.kind=="river" and h.box.has_point(p): floor_found=true
			var clearance:=Rect2(p-Vector2(8,46),Vector2(16,45))
			for s in room.surfaces:
				var rect:Rect2=s.box
				if rect.position.x<=p.x and rect.end.x>=p.x and absf(rect.position.y-p.y)<1:
					floor_found=true
				if s.type=="rock" and rect.intersects(clearance):
					failures.append("%s %s %s 被岩层遮挡" % [id,spec.kind,p])
			checks+=1
			if not floor_found:
				failures.append("%s %s %s 没有支撑" % [id,spec.kind,p])
	for line in failures: print("  ",line)
	print("[floor] ", checks," checks ", failures.size()," failures")
	quit(int(not failures.is_empty()))
