extends Control
const Ui=preload("res://components/folio.gd")
const Atlas=preload("res://scripts/expedition/atlas.gd")
var book
var links: Array
var known := {}
func _at(id: String) -> Vector2:
	return Vector2(162,186)+Atlas.ROOMS[id][5]*Vector2(158,134)

func build(journal) -> void:
	book=journal
	links=Atlas.edges()
	for id in book.visited:
		known[id]=true
		for adjacent in Atlas.make(id).exits:
			known[adjacent]=true
	for id in known:
		var p:=_at(id)
		var seen:bool=book.visited.has(id)
		var here:bool=id==book.room
		Ui.label(self,Atlas.title(id) if seen else "？",Rect2(p.x-66,p.y-20,132,40),18,Ui.INK if here else Atlas.tone(id) if seen else Ui.FOG,Ui.CENTER)
		var line:="当前位置" if here else ""
		if seen and id in Atlas.STATIONS: line+="  矿车"
		if id==book.hearth: line+="  篝火"
		Ui.label(self,line,Rect2(p.x-83,p.y+27,166,31),14,Ui.GOLD,Ui.CENTER)
	queue_redraw()

func _draw() -> void:
	for pair in links:
		if not book.visited.has(pair[0]) and not book.visited.has(pair[1]):
			continue
		var a:=_at(pair[0])
		var b:=_at(pair[1])
		var rule:String=Atlas.make(pair[0]).exits[pair[1]].rule
		if rule=="tunnel":
			var u:=Vector2(a.x,531)
			var v:=Vector2(b.x,531)
			for edge in [[a,u],[u,v],[v,b]]:
				if book.has("tunnel"):
					draw_line(edge[0],edge[1],Ui.GOLD,1.6,true)
				else:
					draw_dashed_line(edge[0],edge[1],Color("bc7868"),1.5,7)
		elif book.lock_reason(rule)!="":
			draw_dashed_line(a,b,Color("bc7868"),1.5,7)
		else:
			draw_line(a,b,Ui.GOLD,1.6,true)
	for id in known:
		var p:=_at(id)
		var box:=Rect2(p-Vector2(65,23),Vector2(130,46))
		draw_rect(box,Ui.SEA if book.room==id else Color("101b29"))
		draw_rect(box,Atlas.tone(id) if book.visited.has(id) else Ui.LINE,false,1.4)
