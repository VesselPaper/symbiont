extends RefCounted
## 菜单共用的纸墨与铜边。只影响菜单，不替换 HUD 和对话样式。
const Ui = preload("res://components/folio.gd")
const COPPER := Color("d9ad72")
const QUIET := Color("b7c4c3")
const CARD := Color("13202bec")
const EDGE := Color("75634c")
const DECK := Color("0b131de8")

static func plate(parent: Node, box: Rect2, tint := CARD, border := EDGE, _radius := 7) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.position = box.position
	panel.size = box.size
	var ink := Ui.style(Color(tint.darkened(.26),.95 if tint==DECK else .15),Color(border,.58),0,0)
	ink.border_width_top = 1 if tint==DECK else 0
	ink.border_width_bottom = 1
	panel.add_theme_stylebox_override("panel",ink)
	parent.add_child(panel)
	return panel

static func header(parent: Node, title: String, lead: String = "") -> void:
	Ui.heading(parent,title,Rect2(104,40,705,82),59)
	if lead != "":
		Ui.label(parent, lead, Rect2(113, 119, 690, 30), 17, QUIET)
	Ui.rule(parent, Vector2(112, 162), 1056, Color("b79a6d75"))

static func action(button: Button, role := "plain", left := false) -> void:
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_CENTER
	Ui.lettering(button,role=="primary",role=="danger")
	if role=="quiet":
		button.add_theme_color_override("font_color",QUIET)

static func footer(parent: Node, hint: String) -> void:
	Ui.label(parent, hint, Rect2(799, 646, 368, 34), 16, QUIET, Ui.RIGHT)

static func time_label(seconds: float) -> String:
	var minutes := maxi(0, floori(seconds / 60.0))
	if minutes == 0:
		return "游玩不足 1 分钟"
	if minutes < 60:
		return "游玩 %d 分钟" % minutes
	return "游玩 %d 小时 %02d 分" % [floori(float(minutes) / 60.0), minutes % 60]

static func date_label(stamp: String) -> String:
	if stamp.length() < 16:
		return ""
	var month := stamp.substr(5, 2)
	var day := stamp.substr(8, 2)
	if not month.is_valid_int() or not day.is_valid_int():
		return ""
	return "%d 月 %d 日 %s" % [int(month), int(day), stamp.substr(11, 5)]


static func controls(parent: Node) -> void:
	var rows := [
		["走跳","A / D  移动　　空格  跳跃","按住 S 再跳，可下穿薄台。"],
		["出招","J  连击　　W ＋ J  上劈","地面和空中均可上劈。空中按 S ＋ J 下劈借力。"],
		["补给","K  互动　　Q  饮药","初遇火堆会记下复生点。按 K 休息或另选火堆。"],
		["移动能力","Shift  使用能力","把调压器交给机械师，再选冲刺或跃足。"],
		["探索","M  地图　　Tab  旅记","L 打开任务册，翻阅或选择追踪线索。"],
		["暂停","Esc  暂停","方向键或 WASD 选择，K 确认。F1 唤出指针。"]]
	for i in rows.size():
		var x := 112 + (i % 2) * 536
		var y := 186 + floori(float(i) / 2) * 138
		Ui.fill(parent,Rect2(x+20,y+119,460,1),Color(COPPER,.21))
		Ui.picture(parent,preload("res://components/relic_icons.gd").get_icon(["regulator","sword","tonic","graft","letter","lamp"][i]),Rect2(x+17,y+3,29,34))
		Ui.label(parent,rows[i][0],Rect2(x+64,y+3,433,34),22)
		Ui.label(parent,rows[i][1],Rect2(x+21,y+41,471,31),18,COPPER)
		Ui.label(parent,rows[i][2],Rect2(x+21,y+74,478,34),16,QUIET)
