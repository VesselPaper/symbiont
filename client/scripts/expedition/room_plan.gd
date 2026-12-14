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
	exits[target] = {"pos": Vector2(x, y), "rule": rule}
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
