extends Node2D
## 靠近岩壁的遗物。所有落地插画直接取房间表面，吊挂装饰从上方实心岩层下垂。
const Art = preload("res://scripts/expedition/illustrations.gd")
const ITEMS := {
	"well":[["spire_bg",510,660,107],["saint",1356,660,142],["spire_bg",1983,660,119],["root",748,600,114],["root",1441,372,98],["root",2031,202,82]],
	"pool":[["root",239,284,103],["root",1128,362,131],["spire_bg",732,733,147],["spire_bg",1246,733,122],["spire_bg",1714,733,107]],
	"gallery":[["ribs",472,798,104],["ribs",887,717,138],["saint",1640,590,133],["skull",986,430,64]],
	"shell":[["ribs",271,470,147],["skull",591,470,167],["ribs",1014,470,118]],
	"ossuary":[["saint",212,489,194],["ribs",567,672,92],["saint",1151,489,196],["skull",852,489,73]],
	"village":[["banner",465,400,131],["crates",1193,611,54],["banner",1472,344,117]],
	"smithy":[["crates",918,480,64]],
	"shed":[["crates",233,340,58],["gantry",582,580,188],["crates",705,580,63],["mouth",1196,580,143]],
	"cistern":[["pump",172,477,142],["pump",1119,687,158],["crates",1294,746,58],["pump",1591,746,171]],
	"chapel":[["glass",608,475,284],["banner",356,482,176],["banner",862,435,174],["saint",464,573,127],["saint",724,573,127]],
	"junction":[["mouth",268,578,121],["crates",549,578,54],["gantry",1071,578,164],["spire_bg",1733,634,111]],
	"trestle":[["crates",432,740,65],["gantry",751,740,183],["gantry",1532,748,163],["crates",1892,515,65]],
	"sump":[["mouth",162,757,124],["spire_bg",386,757,109],["pump",950,757,149],["spire_bg",1260,693,129],["spire_bg",1841,745,131]],
	"winch":[["mouth",663,631,128],["pump",945,631,185],["pump",1036,631,143],["crates",375,683,56]],
	"warden":[["banner",302,423,154],["bell_bg",640,522,215],["banner",963,404,166],["pump",1110,522,129]]
}
var bindings: Array[Array] = []
var clock:=0.0
var book
var room_id: String
var shadow: Sprite2D

func build(plan,journal) -> void:
	room_id=plan.id
	book=journal
	z_index=-7 if room_id not in ["shed","smithy"] else -5
	for row in ITEMS.get(room_id,[]):
		var kind:String=row[0]
		var point:=Vector2(row[1],row[2])
		var height:float=row[3]
		if kind in ["root","banner","glass"]:
			var above:=0.0
			for item in plan.surfaces:
				var box:Rect2=item.box
				if item.type=="rock" and box.position.x<point.x and box.end.x>=point.x and box.end.y<point.y:
					above=maxf(above,box.end.y)
			if kind=="root": point.y=above+height*.72
			if kind=="banner": point.y=above+height-6
		var prop:=Art.grounded_figure(self,kind,height,point)
		prop.flip_h=kind in ["skull","ribs","spire_bg"] and point.x<plan.size.x*.51
		var body_tint:=Color("6a7283ad")
		match kind:
			"banner": body_tint=Color("907b81c2")
			"root": body_tint=Color("758685dd")
			"glass": body_tint=Color("7885abb6")
			"saint": body_tint=Color("7c7d91c2")
			"gantry","mouth","crates": body_tint=Color("8b8790d5")
			"bell_bg": body_tint=Color("8c7164dd")
		prop.modulate=body_tint
		if kind=="glass":
			shadow=Art.halo(self,point-Vector2(0,height*.5),Vector2(430,411),Color("709ce41f"))
		if kind=="saint" and room_id=="well":
			shadow=Art.halo(self,point-Vector2(0,height*.76),Vector2(161,160),Color("7ee4fe12"))
		if kind=="pump":
			bindings.append([Art.halo(self,point+Vector2(.17,-.59)*height,Vector2(47,47),Color("ffcc6030")),point.x])
	set_process(not bindings.is_empty() or shadow!=null)

func _process(delta:float)->void:
	clock+=delta
	if shadow:
		var active:bool=book.has("vision" if room_id=="well" else "echo")
		shadow.modulate.a=(.32 if active else .092)*(.79+.21*sin(clock*1.9))
	for binding in bindings:
		var on:bool=book.has("power")
		if room_id=="cistern": on=book.has("west" if binding[1]<1200 else "east")
		binding[0].modulate=Color("80f5cd") if on else Color("f1915e")
		binding[0].modulate.a=(.33 if on else .14)*(.83+.17*sin(clock*4.8+binding[1]))
