extends SceneTree
## 验证手册入口、三处支线的重复阅读和存档恢复。
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var atlas = load("res://scripts/expedition/atlas.gd")
	var journal = load("res://scripts/expedition/journal.gd")
	var menu = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	menu._guide()
	assert(menu.page=="guide" and menu.buttons.size()==1)
	menu.buttons[0].pressed.emit()
	assert(menu.page=="home")
	menu.queue_free()
	await process_frame
	var book = journal.new()
	var count := 0
	for key in atlas.ROOMS:
		var plan = atlas.make(key)
		for site in plan.sites:
			if site.id not in journal.SLIPS:
				continue
			assert(site.kind=="memory")
			count += 1
			var rewarded: bool = book.read_slip(site.id)
			assert(rewarded==(count==3))
			assert(not book.read_slip(site.id))
	assert(count==3 and book.coins==12)
	var saved: Dictionary = book.to_dict()
	var resumed = journal.new()
	resumed.restore(saved)
	assert(resumed.tally(journal.SLIPS)==3)
	for key in journal.SLIPS:
		assert(not resumed.read_slip(key))
	assert(resumed.coins==12)
	print("[shift] PASS")
	quit()
