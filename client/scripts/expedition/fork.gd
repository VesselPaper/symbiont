extends Control
## 同一张工作台，选中只比较。第二次确认才把调压器和材料交给夏弥。
const Ui=preload("res://components/folio.gd")
const StillLife=preload("res://components/still_life.gd")
const BACKDROP=preload("res://assets/art/hollows/fork.png")
const SIDES=["regulator","graft"]
var chosen:=""
var menu
var still
var indicators:Array[Control]=[]

func present(overlay,focus_side:int,confirm:bool)->void:
	menu=overlay
	mouse_filter=MOUSE_FILTER_IGNORE
	size=Vector2(1280,720)
	still=StillLife.install(self,BACKDROP,StillLife.FORK,Vector2(1192,250))
	Ui.shade(self,Rect2(0,0,1280,155),Color("03040899"),Color("08070900"))
	Ui.shade(self,Rect2(0,348,1280,372),Color("02030400"),Color("030305f0"))
	Ui.label(self,"守 灯 街      /      夏 弥 的 工 坊",Rect2(200,25,880,34),15,Ui.GOLD,Ui.CENTER)
	var headline:="你打算怎么过断桥？"
	if confirm:
		chosen=SIDES[focus_side]
		headline="把左脚伸过来，我给你扣紧。" if focus_side==0 else "你听见了吗？它在学你的脚步。"
	Ui.heading(self,headline,Rect2(80,59,1120,64),40,Ui.PAPER,Ui.CENTER)
	Ui.rule(self,Vector2(476,134),328)
	for i in 2:
		var x:=332.+615*i
		var blue:=i==0
		var tint:=Color("93d8df") if blue else Color("faba79")
		var block:=Control.new()
		block.size=Vector2(536,148)
		block.position=Vector2(x-268,431)
		block.mouse_filter=MOUSE_FILTER_IGNORE
		add_child(block)
		Ui.heading(block,"蒸 汽 冲 刺" if blue else "跃  足",Rect2(0,0,536,51),33,tint,Ui.CENTER)
		Ui.label(block,"按 Shift 向前冲。半空也能用一次。" if blue else "站稳再按 Shift，跃上高台。",Rect2(0,57,536,37),19,Ui.PAPER,Ui.CENTER)
		var words:="穿上钢靴，双腿仍归自己。"
		if not blue:words="献出一截残肢，让它在双腿里生根。"
		Ui.label(block,words,Rect2(0,96,536,30),16,Ui.FOG,Ui.CENTER)
		var mark:=Control.new()
		block.add_child(mark)
		Ui.rule(mark,Vector2(65,145),406)
		indicators.append(mark)
		if not confirm:
			var b:Button=menu._option("",Rect2(x-274,146,548,445),menu.traveller.bind(i,true))
			b.set_meta("silent",true)
			b.focus_entered.connect(_select.bind(i))
		elif i!=focus_side:block.modulate.a=.43
	if not confirm:
		menu.actions[focus_side].grab_focus()
		Ui.label(self,"两条路只能选一条。确认后无法改选。",Rect2(80,606,1120,37),16,Ui.GOLD,Ui.CENTER)
		Ui.label(self,"←  →   选择             K   查看详情             Esc   稍后决定",Rect2(80,659,1120,38),15,Ui.FOG,Ui.CENTER)
	else:
		var ready:bool=focus_side==0 or GameManager.monster_limb_count>0
		var effect:="交回调压器，装上蒸汽靴。以后无法再选跃足。"
		if focus_side==1:
			effect="交回调压器，消耗残肢 1 枚。以后无法再穿蒸汽靴。"
			if not ready:effect="还缺一截残肢。到泵房石眼旁找找，或去井下猎取。"
		Ui.label(self,effect,Rect2(65,592,1150,39),18,Ui.GOLD if ready else Ui.DANGER,Ui.CENTER)
		menu._option("再想想",Rect2(355,644,244,51),menu.traveller.bind(focus_side,false))
		menu._option("穿上蒸汽靴" if focus_side==0 else "献出残肢",Rect2(681,644,244,51),menu.world.story.choose.bind(chosen),not ready,"primary")
	menu._row(menu.actions)
	_select(focus_side)
	Ui.unveil(self,Vector2.ZERO,0,.17,.72 if confirm else .23)

func _select(side:int)->void:
	still.selection=-1. if side==0 else 1.
	for i in indicators.size():
		indicators[i].visible=i==side

func back()->void:
	if chosen.is_empty():menu.close()
	else:menu.traveller(SIDES.find(chosen),false)
