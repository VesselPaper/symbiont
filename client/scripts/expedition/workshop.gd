extends RefCounted
## 工坊价格和效果同时用于对话预览和成交校验。
const Journal = preload("res://scripts/expedition/journal.gd")
const STOCK := {
	"tonic": ["灯草药剂", "按 Q 饮用，恢复两点生命。", "tonic", 7, 0, 0],
	"forged": ["晶矿锻刃", "旧剑每次命中敌人多造成一点伤害。", "sword", 21, 2, 0],
	"flask": ["精炼药瓶", "每次饮用药剂多恢复一点生命。", "tonic", 12, 0, 2],
	"ember": ["余烬灯芯", "每次在篝火休息时，补足一瓶药剂。", "lantern", 15, 1, 0],
	"sell": ["交付残肢", "换取四枚铜币。", "coins", 0, 0, 1]
}

static func price(id: String) -> String:
	var offer: Array = STOCK[id]
	var parts: PackedStringArray = []
	for i in range(3):
		if offer[3 + i] > 0:
			parts.append("%d %s" % [offer[3 + i], ["铜币", "晶矿", "残肢"][i]])
	return "   ".join(parts)

static func reject(id: String, book: Journal) -> String:
	if not STOCK.has(id):
		return "这件货品已经下架。"
	if book.has(id):
		return "已获得"
	if id == "tonic" and book.tonics >= Journal.MAX_TONICS:
		return "药瓶已满"
	var cost: Array = STOCK[id]
	if book.coins < cost[3]: return "铜币不足"
	if book.ore < cost[4]: return "晶矿不足"
	if GameManager.monster_limb_count < cost[5]: return "残肢不足"
	return ""

static func buy(id: String, book: Journal) -> bool:
	if not reject(id, book).is_empty():
		return false
	var cost: Array = STOCK[id]
	book.coins -= int(cost[3])
	book.ore -= int(cost[4])
	for i in range(cost[5]):
		GameManager.try_consume_monster_limb()
	match id:
		"tonic": book.tonics += 1
		"sell": book.coins += 4
		_: book.set_mark(id)
	GameManager.play_sfx("pickup")
	return true
