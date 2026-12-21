extends RefCounted
## 动作、手册、现场刻字共用物理键。只替换键盘事件，手柄、鼠标和菜单方向键另留。
signal changed
const DEFAULTS:={
	"move_left":KEY_A, "move_right":KEY_D, "move_up":KEY_W, "move_down":KEY_S,
	"jump":KEY_SPACE,"traverse":KEY_SHIFT,"attack":KEY_J,"interact":KEY_K,
	"drink":KEY_Q,"bag":KEY_TAB,"map":KEY_M,"tasks":KEY_L,"pointer":KEY_F1
}
const TITLES:={
	"move_left":"向左走","move_right":"向右走","move_up":"上劈方向","move_down":"下劈方向 / 下穿",
	"jump":"跳跃","traverse":"冲刺 / 跃足","attack":"挥剑","interact":"互动 / 确认",
	"drink":"喝药","bag":"行囊","map":"井下舆图","tasks":"任务线索","pointer":"显示 / 隐藏指针"
}
const DIRECTIONS:={"move_left":"ui_left","move_right":"ui_right","move_up":"ui_up","move_down":"ui_down"}
const NAMES:={KEY_SPACE:"空格",KEY_LEFT:"←",KEY_RIGHT:"→",KEY_DOWN:"↓",KEY_UP:"↑",KEY_TAB:"Tab",KEY_SHIFT:"Shift",
	KEY_CTRL:"Ctrl",KEY_ALT:"Alt",KEY_BACKSPACE:"退格",KEY_DELETE:"Del",KEY_INSERT:"Ins",KEY_PAGEUP:"PgUp",KEY_PAGEDOWN:"PgDn",
	KEY_ENTER:"回车", KEY_KP_ENTER:"小回车"}
const WORDS:={"A":"move_left","D":"move_right","W":"move_up","S":"move_down","J":"attack","K":"interact","L":"tasks","M":"map","Q":"drink","Shift":"traverse","空格":"jump","Tab":"bag","F1":"pointer"}
var codes:Dictionary=DEFAULTS.duplicate()
var pattern:=RegEx.create_from_string("(?<![A-Za-z0-9])(WASD|Shift|Tab|空格|F1|[ADWSJKLMQ])(?![A-Za-z0-9])")
var custom:=false
var _navigation:Dictionary={}

static func code(event:InputEventKey)->Key:
	return event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode

static func allowed(k:int)->bool:
	return k>KEY_NONE and k<KEY_UNKNOWN and k not in [KEY_META,KEY_ESCAPE] and not OS.get_keycode_string(k).is_empty()

func matches(event:InputEventKey,action:String)->bool:
	return codes[action]==code(event)

func name_for(action:String)->String:
	var k:int=codes[action]
	if NAMES.has(k):return NAMES[k]
	return OS.get_keycode_string(k).replace("Kp ","Num")

func render(line:String)->String:
	if not custom or line.is_empty():return line
	var output:=""
	var at:=0
	# 一次扫描后替换，交换 J、K 时不能把已经替换过的字再换回去。
	for hit in pattern.search_all(line):
		output+=line.substr(at,hit.get_start()-at)
		var token:String=hit.get_string()
		if token=="WASD":
			for dir in ["move_up","move_left","move_down","move_right"]:output+=name_for(dir)
		else:output+=name_for(WORDS[token])
		at=hit.get_end()
	return output+line.substr(at)

func restore(raw:Variant)->void:
	codes=DEFAULTS.duplicate()
	if raw is Dictionary:
		for id in DEFAULTS:
			if not raw.has(id) or not raw[id] is int or not allowed(raw[id]):continue
			codes[id]=raw[id]
		# 配置损坏也必须能进入菜单。
		for k in codes.values():
			if codes.values().count(k)>1:
				codes=DEFAULTS.duplicate()
				break
	_apply()

func assign(id:String,k:Key)->String:
	if not DEFAULTS.has(id) or not allowed(k):return ""
	var swapped:Variant=codes.find_key(k)
	if swapped==id:return ""
	if swapped!=null:codes[swapped]=codes[id]
	codes[id]=k
	_apply()
	return str(swapped) if swapped!=null else ""

func _apply()->void:
	custom=codes!=DEFAULTS
	for id in codes:
		if not InputMap.has_action(id):InputMap.add_action(id)
		for e in InputMap.action_get_events(id):
			if e is InputEventKey:InputMap.action_erase_event(id,e)
		var key:=InputEventKey.new()
		if codes[id] in [KEY_SHIFT,KEY_ALT,KEY_CTRL]:key.keycode=codes[id]
		else:key.physical_keycode=codes[id]
		InputMap.action_add_event(id,key)
	for id in DIRECTIONS:
		var arrow:String=DIRECTIONS[id]
		if _navigation.has(id):
			InputMap.action_erase_event(arrow,_navigation[id])
			_navigation.erase(id)
		if codes[id] in [KEY_LEFT,KEY_RIGHT,KEY_DOWN,KEY_UP]:continue
		var key:=InputEventKey.new()
		key.physical_keycode=codes[id]
		InputMap.action_add_event(arrow,key)
		_navigation[id]=key
	changed.emit()
