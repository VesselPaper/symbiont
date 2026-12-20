extends RefCounted
## 横向用左边缘，纵向用可踩表面。地形、美术、复活点和地图共用这一套坐标。

var id: String
var title: String
var region: String
var plate: String
var size: Vector2
var chart: Vector2
var surfaces: Array[Dictionary] = []
var sites: Array[Dictionary] = []
var enemies: Array[Dictionary] = []
var hazards: Array[Dictionary] = []
var guidance: Array[Dictionary] = []
var exits: Dictionary = {}
var decor: Array[Dictionary] = []

func _init(key: String, label: String, zone: String, art: String, width: int, height: int, cell: Vector2) -> void:
	id = key
	title = label
	region = zone
	plate = art
	size = Vector2(width, height)
	chart = cell

func stone(x: int, y: int, width: int, depth: int = 0) -> void:
	var h := depth if depth > 0 else int(size.y) - y + 80
	surfaces.append({"box": Rect2(x, y, width, h), "type": "rock"})

func ledge(x: int, y: int, width: int, style: String = "ledge") -> void:
	surfaces.append({"box": Rect2(x, y, width, 12), "type": style})

func point(key: String, kind: String, x: int, y: int, detail: String = "") -> void:
	sites.append({"id": key, "kind": kind, "pos": Vector2(x, y), "detail": detail})

func exit_to(target: String, x: int, y: int, rule: String = "") -> void:
	var indoor := target in ["smithy", "shed"] or id in ["smithy", "shed"]
	var side := 0 if indoor else (-1 if x < size.x * 0.5 else 1)
	exits[target] = {"pos": Vector2(x, y), "rule": rule, "side": side}
	point("to_" + target, "exit", x, y, target)

func site(key: String) -> Dictionary:
	for value in sites:
		if value.id == key:
			return value
	return {}

func enemy(key: String, kind: String, x: int, y: int, left: int, right: int) -> void:
	enemies.append({"id": id + "/" + key, "kind": kind, "pos": Vector2(x, y),
		"left": float(left), "right": float(right)})

func danger(kind: String, x: int, y: int, width: int, height: int, phase: float = 0.0) -> void:
	hazards.append({"kind": kind, "box": Rect2(x, y, width, height), "phase": phase})

func hint(x: int, y: int, radius: int, line: String, until: String = "") -> void:
	guidance.append({"pos": Vector2(x, y), "range": float(radius), "text": line, "until": until})

func prop(kind: String, x: int, y: int, scale: float = 1.0) -> void:
	decor.append({"kind": kind, "pos": Vector2(x, y), "scale": scale})

# 横断面按关卡手工设定，给起跳、下穿、冲刺和高跳保留净空。
# 每段用横坐标终点和岩顶下沿表示，落钟井左侧保留坠落的竖井。
const VAULTS := {
	"well": [[248,-24],[940,423],[1210,201],[1480,116],[1666,83],[2160,93]],
	"pool": [[341,57],[693,91],[1050,192],[1342,163],[1560,245],[1810,325]],
	"gallery": [[369,397],[548,349],[779,249],[1070,184],[1300,132],[1830,104]],
	"shell": [[167,299],[452,201],[710,143],[973,192],[1170,300]],
	"ossuary": [[285,281],[491,176],[767,102],[1100,143],[1330,274]],
	"village": [[411,89],[683,70],[1018,261],[1320,194],[1650,124],[1980,207]],
	"cistern": [[405,248],[945,181],[1400,165],[1820,183]],
	"chapel": [[254,319],[480,189],[777,74],[1011,112],[1220,168]],
	"junction": [[370,354],[667,252],[1010,153],[1297,191],[1552,103],[1880,87]],
	"trestle": [[308,337],[542,216],[900,58],[1160,136],[1620,39],[1885,212],[2060,321]],
	"sump": [[308,268],[641,192],[916,183],[1340,69],[1651,156],[1980,269]],
	"winch": [[386,151],[600,224],[994,328],[1285,376],[1640,283]],
	"warden": [[183,308],[520,185],[868,119],[1160,190],[1350,311]]
}
const THROAT := 115
const BORDER := 36

func enclose() -> void:
	if not VAULTS.has(id):
		return
	var start := 0
	for slab in VAULTS[id]:
		if slab[1] > 0:
			stone(start,-48,slab[0]-start,slab[1]+48)
		start = slab[0]
	for side in [-1,1]:
		if id == "well" and side == -1:
			continue
		var floors: Array[int] = []
		var x := 0 if side == -1 else int(size.x) - BORDER
		for door in exits.values():
			if door.side == side:
				floors.append(int(door.pos.y))
		floors.sort()
		var top := -40
		for level in floors:
			if level - THROAT > top:
				stone(x,top,BORDER,level-THROAT-top)
			# 粗短的岩檐在通道上方伸出。不在薄台下面制造可卡住角色的窄缝。
			stone(0 if side == -1 else int(size.x)-64,level-THROAT-33,64,33)
			top = level
		if top < size.y:
			stone(x,top,BORDER,int(size.y)-top+20)
