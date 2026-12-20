extends RefCounted
## 工坊价格和效果同时用于对话预览和成交校验。
const Journal = preload("res://scripts/expedition/journal.gd")
const WEAPON_TIERS := [
	{"name": "晶矿锻刃 · 一阶", "desc": "将旧剑锻至一阶，每次攻击伤害提升至 8 点。", "coins": 100, "ore": 2, "damage": 8},
	{"name": "晶矿锻刃 · 二阶", "desc": "将锻刃再淬至二阶，每次攻击伤害提升至 11 点。", "coins": 200, "ore": 3, "damage": 11},
	{"name": "晶矿锻刃 · 三阶", "desc": "以高纯晶矿重铸至三阶，每次攻击伤害提升至 14 点。", "coins": 400, "ore": 6, "damage": 14},
]
const STOCK := {
	"tonic": ["灯草药剂", "按 Q 饮用，恢复两点生命。", "tonic", 7, 0, 0, 0],
	"forged": ["晶矿锻刃 · 一阶", "将旧剑锻至一阶，每次攻击伤害提升至 8 点。", "sword", 100, 2, 0, 0],
	"flask": ["精炼药瓶", "每次饮用药剂多恢复一点生命。", "tonic", 300, 0, 0, 0],
	"ember": ["余烬灯芯", "在火堆歇脚时，空药瓶里会多出一剂。", "wick", 150, 0, 0, 1],
	"sell": ["交付残肢", "换取四枚铜币。", "limb", 0, 0, 1, 0]
}

static func item_info(id: String, book: Journal = null) -> Dictionary:
	if id == "forged":
		var level := clampi(book.weapon_level if book != null else 0, 0, WEAPON_TIERS.size())
		if level >= WEAPON_TIERS.size():
			return {
				"name": "晶矿锻刃 · 三阶",
				"desc": "旧剑已锻造至最高三阶，当前每次攻击造成 14 点伤害。",
				"icon": "sword",
				"coins": 0, "ore": 0, "limbs": 0, "wick": 0,
			}
		var tier: Dictionary = WEAPON_TIERS[level]
		return {
			"name": tier.name,
			"desc": tier.desc,
			"icon": "sword",
			"coins": int(tier.coins), "ore": int(tier.ore), "limbs": 0, "wick": 0,
		}
	var offer: Array = STOCK[id]
	return {
		"name": offer[0],
		"desc": offer[1],
		"icon": offer[2],
		"coins": int(offer[3]), "ore": int(offer[4]), "limbs": int(offer[5]), "wick": int(offer[6]),
	}

static func price(id: String, book: Journal = null) -> String:
	var info := item_info(id, book)
	var parts: PackedStringArray = []
	if info.wick > 0: parts.append("%d 灯芯" % info.wick)
	if info.ore > 0: parts.append("%d 晶矿" % info.ore)
	if info.coins > 0: parts.append("%d 铜币" % info.coins)
	if info.limbs > 0: parts.append("%d 残肢" % info.limbs)
	return "   ".join(parts)

static func reject(id: String, book: Journal) -> String:
	if not STOCK.has(id):
		return "这件货品已经下架。"
	if id == "forged":
		if book.weapon_level >= WEAPON_TIERS.size():
			return "已满级"
	elif id not in ["tonic", "sell"] and book.has(id):
		return "已获得"
	if id == "tonic" and book.tonics >= Journal.MAX_TONICS:
		return "药瓶已满"
	var info := item_info(id, book)
	if book.wick < info.wick: return "缺少灯芯"
	if book.ore < info.ore: return "晶矿不足"
	if book.coins < info.coins: return "铜币不足"
	if GameManager.monster_limb_count < info.limbs: return "残肢不足"
	return ""

static func buy(id: String, book: Journal) -> bool:
	if not reject(id, book).is_empty():
		return false
	var info := item_info(id, book)
	book.coins -= int(info.coins)
	book.ore -= int(info.ore)
	book.wick -= int(info.wick)
	for i in range(int(info.limbs)):
		GameManager.try_consume_monster_limb()
	match id:
		"tonic": book.tonics += 1
		"sell": book.coins += 4
		"forged":
			book.weapon_level = mini(Journal.MAX_WEAPON_LEVEL, book.weapon_level + 1)
			book.set_mark("forged")
		_: book.set_mark(id)
	GameManager.play_sfx("pickup")
	return true
