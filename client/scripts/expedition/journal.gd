extends RefCounted
## 一个存档对应一册旅记。只记录游戏内时间，暂停和主菜单不推进怪物刷新。

const Leads=preload("res://scripts/expedition/leads.gd")
const Atlas = preload("res://scripts/expedition/atlas.gd")
const ABSENCE := 95.0
const SLIPS := ["shift_well","shift_lamp","shift_rail"]
const TAGS := Leads.TAGS
const FIRES := ["pool", "gallery", "village", "junction", "winch"]
const MAX_TONICS := 5
const MAX_WEAPON_LEVEL := 3

var room: String = Atlas.START
var entry := ""
var hearth := ""
var coins := 0
var ore := 0
var tonics := 0
var weapon_level := 0
var wick := 0
var elapsed := 0.0
var deaths := 0
var kills := 0
var tracked := "main"
var visited: Dictionary = {}
var trail := preload("res://scripts/expedition/discovery.gd").new()
var marks: Dictionary = {}
var absent: Dictionary = {}

func knows_fire(id:String)->bool:
	return id in FIRES and (has("fire_"+id) or id==hearth)

func discover_fire(id:String)->bool:
	if not id in FIRES or knows_fire(id): return false
	set_mark("fire_"+id)
	hearth=id
	return true

func choose_fire(id:String)->bool:
	if not knows_fire(id):return false
	hearth=id
	return true

func visit(room_id: String, anchor: String) -> void:
	room = room_id
	entry = anchor
	visited[room_id] = true
	for key in absent.keys():
		if float(absent[key]) <= elapsed:
			absent.erase(key)

func has(key: String) -> bool:
	return marks.get(key, false) == true

func set_mark(key: String) -> void:
	marks[key] = true

func tally(keys: Array) -> int:
	var count := 0
	for key in keys:
		if has(key):
			count += 1
	return count

func read_slip(key: String) -> bool:
	if key not in SLIPS or has(key):
		return false
	set_mark(key)
	if tally(SLIPS) < SLIPS.size():
		return false
	coins += 12
	return true

func note_kill(key: String, kind: String) -> void:
	kills += 1
	if kind in ["ram", "warden"]:
		set_mark(kind)
	else:
		absent[key] = elapsed + ABSENCE

func can_spawn(key: String, kind: String) -> bool:
	if kind in ["ram", "warden"]:
		return not has(kind)
	return float(absent.get(key, -1.0)) <= elapsed

func lock_reason(rule: String) -> String:
	match rule:
		"open_roots":
			if not has("vision"): return "把黏菌残肢献给井底的石眼。"
			if not has("vine"): return "盘根缠住了洞口，靠近按 J 斩断。"
		"ram":
			if not has("ram"): return "撞角还在巢里。引它撞向石壁。"
		"commission":
			if not has("commission"): return "泵房锁着。先进亮灯的铁匠铺找机械师拿钥匙。"
		"regulator":
			if not has("regulator"): return "先帮机械师修好水泵，再到工坊交还调压器。"
		"bell":
			if not has("bell"): return "门后有一根钟绳，只能从礼堂拉开。"
		"tunnel":
			if not has("tunnel"): return "轨道塌了，从沉晶井一侧拉动扳柄。"
		"sky_fuse":
			if not has("sky_fuse"): return "上轨缺了天轮齿芯。去悬索桥取回它。"
		"deep_fuse":
			if not has("deep_fuse"): return "下轨缺了地轮齿芯。它在沉晶井东侧高台。"
		"power":
			if not has("power"): return "先在双轮绞盘上装好两枚齿芯。"
	return ""

func objective() -> String:
	return str(Leads.pinned(self).clue).replace("\n","")

func mobility_hint() -> String:
	if has("graft"): return "在边缘按 Shift 跃上高处的木台"
	return "在断轨边缘起跳    ·    最高处按 Shift 向前冲刺"

func weapon_damage(base_damage := 5) -> int:
	return base_damage + clampi(weapon_level, 0, MAX_WEAPON_LEVEL) * 3

func to_dict() -> Dictionary:
	return {
		"room": room, "entry": entry, "hearth": hearth, "coins": coins,
		"ore": ore, "tonics": tonics, "weapon_level": weapon_level, "wick": wick,
		"elapsed": elapsed, "deaths": deaths,
		"kills": kills, "visited": visited.duplicate(), "marks": marks.duplicate(),
		"absent": absent.duplicate(), "explored": trail.pack(), "tracked": tracked,
	}

func restore(data: Dictionary) -> void:
	var id := str(data.get("room", ""))
	room = id if Atlas.ROOMS.has(id) else Atlas.START
	entry = str(data.get("entry", ""))
	hearth = str(data.get("hearth", ""))
	if not hearth in FIRES:
		hearth = ""
	coins = clampi(int(data.get("coins", 0)), 0, 999999)
	ore = clampi(int(data.get("ore", 0)), 0, 9999)
	tonics = clampi(int(data.get("tonics", 0)), 0, MAX_TONICS)
	wick = clampi(int(data.get("wick", 0)), 0, 99)
	elapsed = maxf(0.0, float(data.get("elapsed", 0.0)))
	deaths = maxi(0, int(data.get("deaths", 0)))
	kills = maxi(0, int(data.get("kills", 0)))
	visited = data.get("visited", {}).duplicate()
	marks = data.get("marks", {}).duplicate()
	if hearth!="":set_mark("fire_"+hearth)
	var saved_level := int(data.get("weapon_level", -1))
	if saved_level < 0:
		weapon_level = 1 if has("forged") else 0
	else:
		weapon_level = clampi(saved_level, 0, MAX_WEAPON_LEVEL)
	if weapon_level > 0:
		set_mark("forged")
	absent = data.get("absent", {}).duplicate()
	visit(room, entry)
	trail.restore(data.get("explored", {}), visited)
	tracked = str(data.get("tracked", "main"))
	tracked = Leads.pinned(self).id
