extends SceneTree
## 用真实场景验证两条成长路线和返程，测试不操作用户存档。
var world
var gm
var hero
var failures := 0

func _initialize() -> void:
	OS.set_environment("SYMBIONT_NO_AUTOSAVE","1")
	OS.set_environment("SYMBIONT_NETWORK_OFF","1")
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("hollows " + label)

func _frames(count: int) -> void:
	for i in range(count):
		await physics_frame

func _place(x: float,y: float) -> void:
	hero.position=Vector2(x,y-13.1)
	hero.velocity=Vector2.ZERO
	world._snap()
	await _frames(4)

func _action(action: String) -> void:
	Input.action_press(action)
	await _frames(3)
	Input.action_release(action)
	await _frames(18)

func _use(id: String) -> void:
	world.activate(world.stage.plan.site(id))

func _start() -> void:
	gm.start_new_game()
	world=load("res://scenes/world/hollows.tscn").instantiate()
	root.add_child(world)
	current_scene=world
	hero=world.hero
	await _frames(6)

func _run() -> void:
	gm=root.get_node("GameManager")
	await _start()
	var atlas=world.Atlas
	for id in atlas.ROOMS:
		var plan=atlas.make(id)
		for other in plan.exits:
			_check(atlas.make(other).exits.has(id),id+" missing return")
		world.enter(id)
		for site in plan.sites:
			if site.kind in ["exit","fire","cart"]:
				_check(world.stage.safe_position(world.stage.spawn_point(site.id)),id+"/"+site.id)
		await _frames(2)
	world.enter("well")
	await _place(980,660)
	_check(world.stage.closest(hero)!=null,"sword range")
	_use("sword")
	for _hit in range(3):
		await _place(1129,660)
		await _action("attack")
	_check(gm.monster_limb_count==1 and world.book.kills==1,"first kill")
	_use("vision")
	_check(paused and world.overlay.mode=="bargain" and not world.book.has("vision"),"read cost")
	world.overlay.actions[0].pressed.emit()
	_check(not paused and gm.monster_limb_count==1,"no payment on refusal")
	_use("vision")
	world.overlay.actions[1].pressed.emit()
	world.story.choose("vision")
	_check(paused and world.book.has("vision") and world.overlay.mode=="rite" and gm.monster_limb_count==0 and gm.sacrifice_count==1,"only one payment")
	await _frames(277)
	_check(paused and world.overlay.mode=="talk","revelation")
	world.overlay.close()
	await _place(1807,216)
	await _action("attack")
	_check(world.book.has("vine"),"vine")
	_use("to_pool")
	await _frames(46)
	_check(world.book.room=="pool","door")
	for n in range(2):
		hero.hp=2
		_use("pool_fire")
		_check(hero.hp==5 and paused and world.book.hearth=="pool","rest")
		world.overlay.close()
	await _place(772,733)
	hero.safety_timer=0
	await _place(884,779)
	_check(hero.hp==4 and hero.position.x<816,"river")
	world.enter("shell")
	await _place(500,470)
	hero.safety_timer=20
	await _frames(282)
	_check(world.stage.boss.state=="stun","ram stun")
	world.stage.boss.take_damage(999)
	_check(world.book.has("ram"),"ram")
	await _route(false)
	world.enter("warden")
	await _place(600,522)
	hero.safety_timer=20
	await _frames(207)
	_check(world.stage.boss.state=="slam","warden slam")
	world.stage.boss.take_damage(999)
	_check(world.book.has("warden"),"warden")
	_use("lift")
	world.story.choose("release")
	_check(world.overlay.mode=="ending","ending")
	world.overlay.close()
	hero.safety_timer=0
	hero.take_damage(99)
	await _frames(ceili(hero.DEATH_ANIM_TIME*60)+20)
	_check(world.book.room=="pool" and hero.hp==5,"return")
	world.queue_free()
	await _frames(3)
	await _start()
	await _route(true)
	print("[hollows] ", "PASS" if failures==0 else "FAIL ", failures)
	quit(int(failures>0))

func _route(graft: bool) -> void:
	var j=world.book
	world.enter("village")
	world.enter("shed")
	_use("station")
	_check(world.overlay.mode=="","cart blocked before regulator")
	world.enter("smithy")
	_use("mechanic")
	world.story.choose("commission")
	_check(j.has("commission"),"commission")
	world.enter("cistern")
	_use("part")
	_check(not j.has("part"),"part lock")
	_use("west")
	gm.monster_limb_count=0
	_use("graft")
	world.story.choose("graft")
	_check(not j.has("graft") and gm.monster_limb_count==0,"cistern cannot apply graft")
	world.story.choose("sample")
	world.story.choose("sample")
	_check(gm.monster_limb_count==1,"only one sample")
	_use("east")
	_use("part")
	world.enter("smithy")
	_use("mechanic")
	_check(world.overlay.mode=="traveller" and world.overlay.actions.size()==2,"simultaneous choice")
	world.story.choose("regulator")
	_check(not j.has("regulator") and not hero.has_steam_boots,"no silent default")
	world.overlay.actions[1].pressed.emit()
	world.overlay._back()
	world.overlay._back()
	_check(not paused and not j.has("regulator") and gm.monster_limb_count==1,"free to leave")
	_use("mechanic")
	world.overlay.actions[int(graft)].pressed.emit()
	world.overlay.actions[1].pressed.emit()
	_check(j.has("regulator") and hero.has_steam_boots!=graft and j.has("graft")==graft,"boots")
	world.story.choose("regulator" if graft else "graft")
	await _frames(277)
	_check(not paused,"new movement ready")
	_check(j.has("dash")!=graft and gm.monster_limb_count==int(not graft),"exclusive, consume only for leap")
	world.enter("shed")
	_use("station")
	_check(world.overlay.mode=="cart","cart unlocked after regulator")
	world.overlay.close()
	world.enter("junction")
	await _place(669,578)
	Input.action_press("move_right")
	if not graft:
		Input.action_press("jump")
		await _frames(16)
		Input.action_release("jump")
	Input.action_press("traverse")
	await _frames(2)
	Input.action_release("traverse")
	await _frames(37 if graft else 31)
	Input.action_release("move_right")
	_check(hero.position.x>760 and hero.position.y<430 if graft else hero.position.x>968 and hero.position.y<580,"movement "+str(hero.position))
	world.enter("trestle")
	_use("sky_fuse")
	world.enter("sump")
	_use("deep_fuse")
	world.enter("smithy" if graft else "chapel")
	_use("mechanic" if graft else "prior")
	world.story.choose("human_offer" if graft else "shadow_offer")
	_check(paused and world.overlay.mode=="bargain" and not j.has("oath"),"cost of steam")
	world.overlay.actions[1].pressed.emit()
	await _frames(277)
	_check(not paused,"oath returned")
	_check(j.has("oath") and j.has("alliance")==graft,"oath independent")
	world.enter("winch")
	_use("console")
	world.story.choose("power")
	_check(j.has("power"),"gate")
