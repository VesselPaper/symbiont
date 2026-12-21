extends SceneTree
## 验证主角基础伤害、三阶武器升级、怪物血量、守卫动态血量、守灯人灯芯奖励以及商店新定价。

var failures := 0

func _initialize() -> void:
	OS.set_environment("SYMBIONT_NO_AUTOSAVE", "1")
	OS.set_environment("SYMBIONT_NETWORK_OFF", "1")
	call_deferred("_run")

func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		push_error("[combat_balance] " + msg)

func _run() -> void:
	var Shop = load("res://scripts/expedition/workshop.gd")
	var Icons = load("res://components/relic_icons.gd")
	var Journal = load("res://scripts/expedition/journal.gd")
	var gm := root.get_node("GameManager")
	gm.start_new_game()
	var world = load("res://scenes/world/hollows.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await physics_frame
	await physics_frame

	var book = world.book
	var hero = world.hero
	_check(hero.ATTACK_DAMAGE == 5, "主角初始伤害应为 5，实际 %d" % hero.ATTACK_DAMAGE)

	# 1. 普通怪物及白壳数据库血量核验
	var expected_hp := {
		"hollow_sprout": 10,
		"hollow_moth": 15,
		"hollow_skeleton": 20,
		"hollow_crab": 25,
		"hollow_spitter": 20,
		"hollow_ram": 120,
		"hollow_warden": 300,
	}
	var db := root.get_node("DataDB")
	for id in expected_hp.keys():
		var row: Dictionary = db.call("get_enemy", id)
		_check(int(row.get("hp", -1)) == int(expected_hp[id]), "%s 血量应为 %d，实际 %s" % [id, expected_hp[id], str(row.get("hp", -1))])

	# 2. 白壳实机生成血量
	world.enter("shell")
	_check(world.stage.boss != null and world.stage.boss.max_hp == 120, "白壳生成血量应为 120")

	# 3. 鸣钟守卫随武器等级动态调整血量 & 武器三阶单栏位替换升级
	var warden_expected := [300, 450, 570, 570]
	var dmg_expected := [5, 8, 11, 14]
	var tier_costs := [[2, 100], [3, 200], [6, 400]]
	for level in range(4):
		_check(book.weapon_level == level, "当前武器等级应为 %d" % level)
		var dmg: int = hero.ATTACK_DAMAGE + hero.traversal.bonus_damage(0, false)
		_check(dmg == dmg_expected[level], "武器 %d 阶普通攻击应为 %d，实际 %d" % [level, dmg_expected[level], dmg])
		world.enter("warden")
		_check(world.stage.boss != null and world.stage.boss.max_hp == warden_expected[level], "武器 %d 阶时守卫血量应为 %d，实际 %d" % [level, warden_expected[level], world.stage.boss.max_hp])
		if level < 3:
			var need_ore: int = tier_costs[level][0]
			var need_coins: int = tier_costs[level][1]
			book.ore = need_ore - 1
			book.coins = need_coins
			_check(Shop.reject("forged", book) == "晶矿不足", "第 %d 阶缺晶矿应拦截" % (level + 1))
			book.ore = need_ore
			book.coins = need_coins - 1
			_check(Shop.reject("forged", book) == "铜币不足", "第 %d 阶缺铜币应拦截" % (level + 1))
			book.coins = need_coins
			var info: Dictionary = Shop.item_info("forged", book)
			_check(int(info.ore) == need_ore and int(info.coins) == need_coins, "第 %d 阶价格不符" % (level + 1))
			_check(Shop.buy("forged", book), "第 %d 阶购买失败" % (level + 1))
			_check(book.ore == 0 and book.coins == 0, "第 %d 阶扣款不准" % (level + 1))
	_check(Shop.reject("forged", book) == "已满级", "升满三阶后应显示已满级")

	# 4. 共生路线第三击和下劈额外加 3 点伤害
	book.set_mark("covenant")
	_check(hero.ATTACK_DAMAGE + hero.traversal.bonus_damage(0, false) == 14, "共生第一击不加伤")
	_check(hero.ATTACK_DAMAGE + hero.traversal.bonus_damage(2, false) == 17, "共生第三击应多加 3 点伤害")
	_check(hero.ATTACK_DAMAGE + hero.traversal.bonus_damage(0, true) == 17, "共生下劈应多加 3 点伤害")

	# 5. 精炼药瓶改为纯 300 铜（不需残肢）
	gm.monster_limb_count = 0
	book.coins = 299
	_check(Shop.reject("flask", book) == "铜币不足", "精炼药瓶 299 铜应拦截")
	book.coins = 300
	_check(Shop.buy("flask", book), "精炼药瓶 300 铜且 0 残肢应可购买")
	_check(book.coins == 0 and book.has("flask"), "精炼药瓶扣款及标记异常")

	# 6. 守灯人任务奖励灯芯 & 空白方块图标 & 1 灯芯 + 150 铜兑换余烬灯芯
	var wick_icon: Texture2D = Icons.get_icon("wick")
	var ore_icon: Texture2D = Icons.get_icon("ore")
	_check(wick_icon is AtlasTexture and wick_icon.get_width() > 240, "灯芯应使用独立的棉绳火苗画稿")
	_check(ore_icon is AtlasTexture and ore_icon.region != wick_icon.region and ore_icon.atlas == Icons.FIRE, "晶矿使用蓝晶簇，不能误用金色碎石")
	book.coins = 150
	book.ore = 0
	_check(Shop.reject("ember", book) == "缺少灯芯", "无灯芯时余烬灯芯应拦截")
	for tag_id in Journal.TAGS:
		book.set_mark(tag_id)
	world.story.choose("names")
	_check(book.wick == 1 and book.has("names"), "守灯人任务应奖励 1 个灯芯")
	book.coins = 149
	_check(Shop.reject("ember", book) == "铜币不足", "有灯芯但 149 铜时应拦截")
	book.coins = 150
	_check(Shop.buy("ember", book), "1 灯芯及 150 铜应成功兑换余烬灯芯")
	_check(book.wick == 0 and book.coins == 0 and book.has("ember"), "兑换余烬灯芯后扣减及标记异常")

	# 7. 存档序列化往返与商店/行囊界面渲染自检
	book.wick = 1
	var snap: Dictionary = book.to_dict()
	var restored = Journal.new()
	restored.restore(snap)
	_check(restored.weapon_level == 3 and restored.wick == 1, "weapon_level 或 wick 存档恢复失败")
	world.overlay.shop()
	await process_frame
	_check(world.overlay.mode == "shop" and world.overlay.actions.size() >= 5, "商店界面打开失败")
	world.overlay.pack()
	await process_frame
	_check(world.overlay.mode == "bag", "行囊界面打开失败")
	world.overlay.close()

	print("[combat_balance] ", "PASS" if failures == 0 else "FAIL %d" % failures)
	quit(int(failures > 0))
