extends RefCounted
## 一个存档对应一册旅记。只记录游戏内时间，暂停和主菜单不推进怪物刷新。

const Atlas = preload("res://scripts/expedition/atlas.gd")
const ABSENCE := 95.0
const SLIPS := ["shift_well","shift_lamp","shift_rail"]
const TAGS := ["tag_bones", "tag_bridge", "tag_deep"]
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
var visited: Dictionary = {}
var marks: Dictionary = {}
var absent: Dictionary = {}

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
	if not has("sword"): return "沿井底向右，拾起石堆旁的旧剑"
	if not has("vision"): return "击败黏菌，把残肢献给井底石眼"
	if not has("vine"): return "从石眼左侧登上高台，斩断右上的藤蔓"
	if not has("ram"):
		if room == "well": return "从右上洞口前往回水廊"
		if room == "pool": return "跨过河水，沿右壁向上，再向左折返"
		return "沿白骨栈道向东，穿过撞角巢"
	if not has("commission"): return "到守灯街的工坊找机械师"
	if not has("part"):
		if room != "cistern": return "顺工坊右边的管道登上高架，向东进泵房"
		if not has("west"): return "转动靠近泵房入口的进水阀"
		if not has("east"): return "登上泵房东侧高台，转动排气阀"
		return "在泵房右下方取走调压器"
	if not has("regulator"): return "回守灯街找夏弥，决定怎么过断桥"
	if not has("sky_fuse") or not has("deep_fuse"):
		if not visited.has("junction"): return "从守灯街东口进入矿井"
		if has("sky_fuse"): return "走转辙站下轨，取回地轮齿芯"
		if has("deep_fuse"): return "走转辙站上轨，取回天轮齿芯"
		return "沿上轨和下轨寻找两枚齿芯"
	if not has("oath"): return "乘矿车回村，在机械师和祭司之间作出选择"
	if not has("power"): return "回双轮绞盘，装入两枚齿芯"
	if not has("warden"): return "穿过升井闸门，击败鸣钟守卫"
	if has("release"): return "第一幕已完成，可以回到各地继续探索"
	if has("relic"): return "带着本心回到升降机"
	return "乘升降机离开，或带三块名牌回落钟井"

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
		"absent": absent.duplicate(),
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
	var saved_level := int(data.get("weapon_level", -1))
	if saved_level < 0:
		weapon_level = 1 if has("forged") else 0
	else:
		weapon_level = clampi(saved_level, 0, MAX_WEAPON_LEVEL)
	if weapon_level > 0:
		set_mark("forged")
	absent = data.get("absent", {}).duplicate()
	visit(room, entry)
