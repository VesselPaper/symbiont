extends RefCounted
## 菜单共用的纸墨与铜边。只影响菜单，不替换 HUD 和对话样式。
const Ui = preload("res://components/folio.gd")
const COPPER := Color("d9ad72")
const QUIET := Color("b7c4c3")
const CARD := Color("13202bec")
const EDGE := Color("75634c")
const DECK := Color("0b131de8")

static func plate(parent: Node, box: Rect2, tint := CARD, border := EDGE, radius := 7) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.position = box.position
	panel.size = box.size
	panel.add_theme_stylebox_override("panel", Ui.style(tint, border, 1, radius))
	parent.add_child(panel)
	return panel

static func header(parent: Node, title: String, lead: String = "") -> void:
	Ui.label(parent, title, Rect2(110, 61, 670, 61), 42)
	if lead != "":
		Ui.label(parent, lead, Rect2(113, 119, 690, 30), 17, QUIET)
	Ui.rule(parent, Vector2(112, 162), 1056, Color("b79a6d75"))

static func action(button: Button, role := "plain", left := false) -> void:
	var fill := Color("172632")
	var edge := Color("645643")
	var focus := Color("30424c")
	if role == "primary":
		fill = Color("4b3828")
		edge = COPPER
		focus = Color("6b5135")
	elif role == "danger":
		fill = Color("38272a")
		edge = Color("9f6657")
		focus = Color("543638")
	elif role == "quiet":
		fill = Color("111b25ba")
		edge = Color("584c3b9a")
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_stylebox_override("normal", Ui.style(fill, edge, 1, 5))
	button.add_theme_stylebox_override("hover", Ui.style(focus, COPPER, 1, 5))
	button.add_theme_stylebox_override("focus", Ui.style(Color.TRANSPARENT, COPPER, 2, 5))
	button.add_theme_stylebox_override("pressed", Ui.style(focus.darkened(0.2), COPPER, 1, 5))
	button.add_theme_stylebox_override("disabled", Ui.style(Color("0e1721a8"), Color("39434e"), 1, 5))
	button.add_theme_color_override("font_focus_color", Color("fff2d9"))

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
		["移动与跳跃","A / D  移动　　空格  跳跃","按住 S 再跳，可下穿薄台。"],
		["出招","J  攻击　　S + J  下劈","连按接三段攻击。空中下劈命中会弹起。"],
		["互动与补给","K  互动　　Q  饮药","靠近火堆可休息。"],
		["移动能力","Shift  使用能力","修好泵房后，可选择冲刺或跃足。"],
		["探索","M  地图　　Tab  旅记","旅记会记下接下来要做的事。"],
		["暂停","Esc  暂停","菜单里用方向键或 WASD 选择。"]]
	for i in rows.size():
		var x := 112 + (i % 2) * 536
		var y := 186 + floori(float(i) / 2) * 138
		plate(parent,Rect2(x,y,520,120))
		Ui.label(parent,rows[i][0],Rect2(x+21,y+7,466,31),23)
		Ui.label(parent,rows[i][1],Rect2(x+21,y+41,471,31),18,COPPER)
		Ui.label(parent,rows[i][2],Rect2(x+21,y+74,478,34),16,QUIET)
