extends Control
## 旅记直接读当前进度。光标停留时显示来历、用途和收集提示。
const Ui=preload("res://components/folio.gd")
const Icons=preload("res://components/relic_icons.gd")
const Atlas=preload("res://scripts/expedition/atlas.gd")
const Journal=preload("res://scripts/expedition/journal.gd")
const Art=preload("res://scripts/expedition/illustrations.gd")
const COLS:=5
var book:Journal
var owner_menu
var grid:Array[Button]=[]
var records:Array=[]
var big:TextureRect
var nameplate:Label
var source:Label
var purpose:Label
var hint:Label
var selection:=-1
var flare:=.0
var time:=0.
var flourish:Control

func populate(menu)->void:
	size=Vector2(1280,720)
	mouse_filter=MOUSE_FILTER_IGNORE
	owner_menu=menu
	book=menu.book
	var walking:bool=book.has("regulator")
	var graft:bool=book.has("graft")
	var slips:=book.tally(Journal.SLIPS)
	var tags:=book.tally(Journal.TAGS)
	var both:=book.tally(["sky_fuse","deep_fuse"])
	var limb_count:int=GameManager.monster_limb_count
	var bond:bool=book.has("covenant")
	var defended:bool=book.has("alliance") or book.has("echo")
	var sword_tier:String=["旧剑","晶矿锻刃 · 一阶","晶矿锻刃 · 二阶","晶矿锻刃 · 三阶"][clampi(book.weapon_level,0,Journal.MAX_WEAPON_LEVEL)]
	records=[
	["sword",sword_tier,int(book.has("sword")),"井底捡来的。剑柄上的布，和我的披风一样旧。","当前攻击伤害 %d 点。J 连击。W＋J 上劈，空中 S＋J 下劈借力，单按 J 横斩。"%book.weapon_damage(),"井底的碎石堆里有一截剑柄。"],
	["tonic","灯草药剂",book.tonics,"灯草捣烂，兑进烧开的井水。咽下去以后，连指尖都是暖的。","按 Q 恢复 %d 点生命，最多携带五瓶。"%(3 if book.has("flask") else 2),"工坊架子上还留着几瓶。"],
	["graft" if graft else "regulator","跃足" if graft else "蒸汽靴" if walking else "行路",int(walking),"有时，脚比我先知道我要往哪走。" if graft else "把蒸汽攒在靴跟里。放气时，小腿会发烫。","踩稳地面，按 Shift 向上跃起。" if graft else "按 Shift 冲刺。落地后恢复空中冲刺。","找机械师，帮他把泵房修好。"],
	["vision","石眼",int(book.has("vision")),"那层黑暗退去的时候，我听见了另一个人的呼吸。","用一截残肢换回了视力。","它在井壁中等着。"],
	["coins","铜币",book.coins,"铜面有一圈凹痕。小时候，父亲教我用指甲辨假钱。","交给机械师换取补给，或支付锻刃工钱。","矿道里偶尔能捡到。"],
	["ore","晶矿",book.ore,"背过光，石缝里还透着一点蓝。","带去工坊，可以用来锻造升级武器。","敲碎岩壁边的矿簇。"],
	["limb","魔物残肢",limb_count,"包在布里时，还能感觉到它在动。","可献给石眼，也能交给工坊。","击败井底的黏菌可以取得。"],
	["part","调压器",int(book.has("part")),"指针回到了刻线以内。","已经装回水泵，矿车重新通汽。" if walking else "去守灯街，把它交给机械师。","旧泵房里的两只阀控制着缸压。"],
	["valve","绞盘齿芯",both,"一枚刻着天轮，一枚刻着地轮。","上轨和下轨各有一枚，双轮绞盘要两枚才能启动。","顺矿车轨道找找。"],
	["tag","矿工名牌",tags,"手指抹掉煤灰，名字就露了出来。","无名骨龛、悬索桥、沉晶井各有一块。集齐后先给守灯人看，再带回落钟井。","先听听守灯人怎么说。"],
	["letter","交班残页",slips,"最后一班矿工没等到第二声钟。","三张纸拼起了一份迟来的工钱。" if slips==3 else "井底的油纸、街灯下的纸条、矿车里的回信。","留意井底、街灯和空矿车。"],
	["vision" if bond else "guard","共生" if bond else "护心铜片" if defended else "誓约",int(book.has("oath") or defended),"余汽流进了石眼。" if bond else "铜片上还留着余温。","三连击的最后一击和空中下劈额外加 3 点伤害。" if bond else "进入新房间时抵挡一次伤害。" if book.has("alliance") else "在火堆旁读父亲的信，能挡下一次伤害。","听听工坊和礼堂各自的打算。"],
	["wick","灯芯",book.wick,"守灯人交出的旧灯芯，布纹里还留着灯油的气味。","带去工坊，配合 150 枚铜币可兑换余烬灯芯。","帮守灯人找齐三块矿工名牌后可以取得。"]]
	Ui.heading(self,"行囊",Rect2(90,45,302,78),59)
	Ui.label(self,Atlas.title(book.room),Rect2(424,73,190,36),20,Ui.GOLD,Ui.RIGHT)
	Ui.rule(self,Vector2(93,132),527)
	Ui.shade(self,Rect2(652,74,1,429),Color("d8ad6e00"),Color("d8ad6e77"))
	Ui.shade(self,Rect2(665,35,510,430),Color("1d272b33"),Color("03050700"))
	Art.halo(self,Vector2(921,208),Vector2(485,366),Color("b180483b"))
	big=Ui.picture(self,Icons.get_icon("sword"),Rect2(819,85,199,199))
	nameplate=Ui.heading(self,"",Rect2(688,304,458,64),45,Ui.PAPER,Ui.CENTER)
	Ui.rule(self,Vector2(761,387),326)
	source=Ui.label(self,"",Rect2(710,405,430,65),18,Ui.FOG,Ui.CENTER,true)
	purpose=Ui.label(self,"",Rect2(705,479,440,67),18,Ui.GOLD,Ui.CENTER,true)
	for i in records.size():
		var data:Array=records[i]
		var x:=94+i%COLS*108
		var y:=157+floori(i/float(COLS))*111
		var slot:=Ui.button(self,"",Rect2(x,y,100,102),_activate.bind(i))
		slot.set_meta("silent",true)
		slot.tooltip_text=data[1]
		slot.focus_entered.connect(_select.bind(i))
		grid.append(slot)
		var icon:=Ui.picture(slot,Icons.get_icon(data[0]),Rect2(25,11,50,50))
		if not data[2]:icon.modulate=Color(.51,.53,.55,.67)
		var label:String="晶矿锻刃" if i==0 and book.weapon_level>0 else data[1]
		if i in [1,4,5,6,12]:label+="  %d"%data[2]
		if i in [8,9,10]:label+="  %d/%d"%[data[2],2 if i==8 else 3]
		Ui.label(slot,label,Rect2(0,72,100,24),14,Ui.PAPER if data[2] else Ui.FOG,Ui.CENTER)
	Ui.label(self,"手记",Rect2(94,506,72,31),18,Ui.GOLD)
	hint=Ui.label(self,book.objective(),Rect2(166,498,469,59),17,Ui.PAPER,HORIZONTAL_ALIGNMENT_LEFT,true)
	flourish=Control.new()
	flourish.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(flourish)
	flourish.draw.connect(_draw_selected)

func connect_row(options:Array[Button])->void:
	var total:=grid.size()
	var rows:=ceili(float(total)/COLS)
	for i in total:
		var btn:=grid[i]
		var row:=i/COLS
		var col:=i%COLS
		var row_start:=row*COLS
		var row_len:=mini(COLS,total-row_start)
		btn.focus_neighbor_left=btn.get_path_to(grid[row_start+(col+row_len-1)%row_len])
		btn.focus_neighbor_right=btn.get_path_to(grid[row_start+(col+1)%row_len])
		var up_idx:=i-COLS if row>0 else mini(total-1,(rows-1)*COLS+col)
		btn.focus_neighbor_top=btn.get_path_to(grid[up_idx])
		var opt_idx:=mini(col,options.size()-1)
		var bottom:=options[opt_idx] if not options[opt_idx].disabled else options[0]
		btn.focus_neighbor_bottom=btn.get_path_to(grid[i+COLS] if i+COLS<total else bottom)
	for i in options.size():
		var b:=options[i]
		var top_idx:=(rows-1)*COLS+i
		if top_idx>=total:top_idx-=COLS
		b.focus_neighbor_top=b.get_path_to(grid[top_idx])
		b.focus_neighbor_bottom=b.get_path_to(grid[mini(i,total-1)])
		b.focus_neighbor_left=b.focus_previous
		b.focus_neighbor_right=b.focus_next
	grid[0].grab_focus()

func _activate(i:int)->void:
	_select(i)
	if i==1 and book.tonics>0 and not owner_menu.actions[2].disabled:owner_menu._drink()
	elif i==10 and records[10][2]>0:owner_menu.show_letters()
	elif i==9 and records[9][2]>0:owner_menu.map_page()
	else:flare=.33

func _select(i:int)->void:
	if selection==i:return
	selection=i
	var item:Array=records[i]
	big.texture=Icons.get_icon(item[0])
	big.modulate=Color.WHITE if item[2] else Color("707378")
	source.text=item[3] if item[2] else ("已交予工坊换得余烬灯芯" if i==12 and book.has("ember") else "还未收进囊中" if i not in [1,4,5,6] else "已经用尽")
	purpose.text=item[4] if item[2] else item[5]
	nameplate.text=item[1]
	if i==10 and item[2]>0:purpose.text+="  按 K 重读。"
	purpose.text=Settings.keys.render(purpose.text)
	flare=.32

func _process(dt:float)->void:
	time+=dt
	flare=maxf(0,flare-dt)
	if not Settings.reduced_motion:
		big.position.y=85+sin(time*1.9)*2.5+flare*flare*56
	flourish.queue_redraw()

func _draw_selected()->void:
	if selection<0:return
	var p:=grid[selection].position
	if not grid[selection].has_focus():return
	var box:=Rect2(p,grid[selection].size)
	flourish.draw_rect(box,Color(Ui.GOLD,.049+.06*flare))
	for x in [0,1]:
		for y in [0,1]:
			var a:=p+Vector2(x,y)*box.size
			var d:=Vector2(1-2*x,1-2*y)
			flourish.draw_polyline(PackedVector2Array([a+Vector2(d.x*17,0),a,a+Vector2(0,13*d.y)]),Ui.GOLD,1.15,true)
