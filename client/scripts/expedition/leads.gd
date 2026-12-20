extends RefCounted
## 字条和世界里的人物标记只读旅记。探过的房间、已经拿到的物品都不等同于接了委托。
const TAGS:=["tag_bones","tag_bridge","tag_deep"]
enum Mark { NONE, ASK, RETURN, CHOICE }

static func actor(book,kind:String)->int:
	match kind:
		"engineer":
			if not book.has("commission"):return Mark.ASK
			if book.has("part") and not book.has("regulator"):return Mark.RETURN
			if book.has("regulator") and book.has("sky_fuse") and book.has("deep_fuse") and not book.has("oath"):return Mark.CHOICE
		"keeper":
			if book.has("names"):return Mark.NONE
			if book.tally(TAGS)==3:return Mark.RETURN
			if not book.has("request"):return Mark.ASK
		"priest":
			if book.has("echo") and not book.has("warned"):return Mark.ASK
			if book.has("sky_fuse") and book.has("deep_fuse") and not book.has("oath"):return Mark.CHOICE
	return Mark.NONE

static func lead(book,limbs:int=-1)->Array:
	if not book.has("sword"):return ["井底的声音","往右走。石缝里有金属碰撞的声音。"]
	if not book.has("vision"):
		if limbs>0:return ["借一双眼","把捡来的残肢交给石眼。"]
		return ["借一双眼","斩下黏菌的残肢，带到石眼前。"]
	if not book.has("vine"):return ["井壁透进了风","从石眼左侧登上高台，砍开藤蔓。"]
	if not book.has("ram"):
		match book.room:
			"well":return ["水声","从井壁上方出去，去回水廊。"]
			"pool":return ["水声","借浮石过河，沿右壁爬上去。"]
			"shell":return ["撞角 · 白壳","让它的角撞进石壁。"]
		return ["撞痕","顺着白骨栈道往东走。"]
	if not book.has("commission"):
		return ["最后一台泵","去守灯街的铁匠铺，找机械师夏弥。" if book.room!="smithy" else "问问夏弥，怎么过那座断桥。"]
	if not book.has("part"):
		if book.room!="cistern" and not book.has("west"):
			return ["夏弥的钥匙","沿街东的管子上高架，往右进泵房。\n卸下调压器，带回铁匠铺。"]
		if not book.has("west"):return ["泵房卸压　0 / 2","先开西边的进水阀，再往东排气。"]
		if not book.has("east"):return ["泵房卸压　1 / 2","进水声停了。去东边开排气阀。"]
		return ["泵房卸压　2 / 2","缸里的压力散了。取下调压器，\n交给铁匠铺里的夏弥。"]
	if not book.has("regulator"):
		return ["交还调压器","回铁匠铺找夏弥，挑一种过桥的办法。"]
	if not book.has("sky_fuse") or not book.has("deep_fuse"):
		if book.has("sky_fuse"):return ["双轮绞盘　1 / 2","地轮齿芯还在井下。换乘下轨。"]
		if book.has("deep_fuse"):return ["双轮绞盘　1 / 2","还缺天轮齿芯。沿上轨过悬索桥。"]
		return ["双轮绞盘　0 / 2","转辙站有两条路。上轨通往悬索桥，\n下轨通往沉晶井。各找一枚齿芯。"]
	if not book.has("oath"):return ["两枚齿芯","铁匠铺的夏弥、礼堂的祭司，\n都在等这口余汽。只能分给一方。"]
	if not book.has("power"):return ["给绞盘送汽","回双轮绞盘，装入两枚齿芯。"]
	if not book.has("warden"):return ["最后一班升降机","穿过升井闸门，去找鸣钟守卫。"]
	if book.has("release"):return ["钟声停了","第一幕已结束。可以回井下再走走。"]
	if book.has("relic"):return ["归途","带着本心回到升降机。"]
	return ["归途","升降机可以走了。也可以先把\n三块名牌带回落钟井。"]

static func errand(book)->String:
	if book.has("names"):return "" if book.has("relic") else "守灯人抄下了名字。把名牌带回落钟井。"
	var n:int=book.tally(TAGS)
	if n==3:return "名牌已集齐，交给守灯人。"
	if not book.has("request"):return "守灯人好像有话要说。" if book.room=="village" else ""
	var remaining:PackedStringArray=[]
	for i in TAGS.size():
		if not book.has(TAGS[i]):remaining.append(["骨龛","悬索桥","沉晶井"][i])
	return "名牌 %d / 3　%s"%[n,"、".join(remaining)]

# 人物头顶和地图共用图形，记号的轮廓也能区分交谈、交付和抉择。
static func draw_mark(canvas: CanvasItem, p: Vector2, task: int, scale := 1.0) -> void:
	if task == Mark.NONE:
		return
	var color := Color("91e7dc") if task == Mark.RETURN else Color("eeb6ff") if task == Mark.CHOICE else Color("ffcf79")
	canvas.draw_set_transform(p,0.0,Vector2.ONE*scale)
	var border := PackedVector2Array([Vector2(0,-7),Vector2(4.55,-1),Vector2(0,6.4),Vector2(-4.55,-1),Vector2(0,-7)])
	canvas.draw_colored_polygon(border,Color("0e1020ed"))
	canvas.draw_polyline(border,color,1.03,true)
	if task == Mark.RETURN:
		canvas.draw_polyline(PackedVector2Array([Vector2(-2,-.6),Vector2(-.4,1.4),Vector2(2.3,-2.3)]),color,.99,true)
	elif task == Mark.CHOICE:
		canvas.draw_polyline(PackedVector2Array([Vector2(-2,-3),Vector2.ZERO,Vector2(2,-3)]),color,1.,true)
		canvas.draw_line(Vector2.ZERO,Vector2(0,2.6),color,1.,true)
	else:
		canvas.draw_line(Vector2(0,-3.6),Vector2.ZERO,color,1.36,true)
		canvas.draw_circle(Vector2(0,2.1),.73,color)
	canvas.draw_set_transform(Vector2.ZERO)
