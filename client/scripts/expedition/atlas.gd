extends RefCounted
## 地图的拓扑和区域属性。每条路在两侧都有入口，来路本身就是返回时的出生点。

const Plan = preload("res://scripts/expedition/room_plan.gd")
const Grotto = preload("res://scripts/expedition/grotto.gd")
const Hamlet = preload("res://scripts/expedition/hamlet.gd")
const Mine = preload("res://scripts/expedition/mine.gd")
const PLAY_SCENE := "res://scenes/world/hollows.tscn"
const REGIONS := {
	"moss": {"name": "苔生溶洞", "tint": "b1d993", "music": "tutorial"},
	"karst": {"name": "灰脊岩窟", "tint": "decaaa", "music": "floor1"},
	"village": {"name": "失落村庄", "tint": "acc9e0", "music": "floor2"},
	"mine": {"name": "晶髓矿井", "tint": "82e6de", "music": "floor3"},
	"engine": {"name": "升井机房", "tint": "ffb373", "music": "floor3"},
}
const STATIONS := ["gallery", "shed", "junction", "winch"]
const START := "well"
const START_POINT := Vector2(140, 660)
const ROOMS := {
	"well": ["落钟井", "moss", "moss", 2160, 860, Vector2(0, 2)],
	"pool": ["回水廊", "moss", "falls", 1810, 920, Vector2(0, 1)],
	"gallery": ["白骨栈道", "karst", "karst", 1830, 860, Vector2(1, 1)],
	"shell": ["撞角巢", "karst", "karst", 1170, 660, Vector2(2, 1)],
	"ossuary": ["无名骨龛", "karst", "karst", 1330, 780, Vector2(1, 2)],
	"village": ["守灯街", "village", "village", 1980, 810, Vector2(3, 1)],
	"smithy": ["机械师铁匠铺", "village", "boiler", 1020, 620, Vector2(2, 0)],
	"shed": ["简陋矿车棚", "village", "boiler", 1340, 820, Vector2(2, 2)],
	"cistern": ["旧泵房", "village", "boiler", 1820, 920, Vector2(3, 2)],
	"chapel": ["缄默礼堂", "village", "chapel", 1220, 740, Vector2(3, 0)],
	"junction": ["转辙站", "mine", "mine", 1880, 960, Vector2(4, 1)],
	"trestle": ["悬索桥", "mine", "trestle", 2060, 890, Vector2(4, 0)],
	"sump": ["沉晶井", "mine", "mine", 1980, 930, Vector2(4, 2)],
	"winch": ["双轮绞盘", "engine", "boiler", 1640, 890, Vector2(5, 1)],
	"warden": ["鸣钟深处", "engine", "engine", 1350, 710, Vector2(6, 1)],
}

static func make(key: String) -> Plan:
	assert(ROOMS.has(key), "未登记的房间 " + key)
	var row: Array = ROOMS[key]
	var room := Plan.new(key, row[0], row[1], row[2], row[3], row[4], row[5])
	match room.region:
		"moss", "karst": Grotto.build(room)
		"village": Hamlet.build(room)
		"mine", "engine": Mine.build(room)
	room.enclose()
	return room

static func title(key: String) -> String:
	return str(ROOMS[key][0]) if ROOMS.has(key) else "未知房间"

static func zone(key: String) -> String:
	return str(ROOMS[key][1]) if ROOMS.has(key) else "moss"

static func area(key: String) -> String:
	return REGIONS[zone(key)].name

static func tone(key: String) -> Color:
	return Color(REGIONS[zone(key)].tint)

static func edges() -> Array[Array]:
	var links: Array[Array] = []
	for key in ROOMS:
		for other in make(key).exits:
			if key < other:
				links.append([key, other])
	return links
