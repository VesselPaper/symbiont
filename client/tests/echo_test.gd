extends SceneTree
## 用游戏里的选项、阀、受击路径验证第一幕支线。测试不写正式存档。
var errors := 0
var game
var book
var hero

func _initialize() -> void:
	OS.set_environment("SYMBIONT_NETWORK_OFF","1")
	OS.set_environment("SYMBIONT_NO_AUTOSAVE","1")
	call_deferred("_run")

func check(result: bool,context: String) -> void:
	if not result:
		push_error(context)
		errors+=1

func use(id: String) -> void:
	game.activate(game.stage.plan.site(id))

func answer(index: int) -> void:
	game.overlay.actions[index].pressed.emit()

func frames(n: int) -> void:
	for k in n: await physics_frame

func _run() -> void:
	root.get_node("GameManager").start_new_game()
	change_scene_to_file("res://scenes/world/hollows.tscn")
	await scene_changed
	game=current_scene
	book=game.book
	hero=game.hero
	game.enter("gallery")
	use("name_cut")
	check(book.has("name_cut"),"刻痕")
	game.overlay.close()
	game.enter("chapel")
	use("chapel_record")
	for i in [1,0,1]: answer(i)
	check(book.coins==0 and game.story.knocks=="" and not book.has("echo"),"错误回声应重置")
	answer(0)
	game.overlay.close()
	use("chapel_record")
	check(game.story.knocks=="","取消后重置")
	for i in [0,1,1]: answer(i)
	check(book.has("echo") and book.coins==8,"回信")
	game.overlay.close()
	book.restore(book.to_dict())
	use("chapel_record")
	check(book.has("echo") and book.coins==8 and game.overlay.actions.size()==1,"重复领奖")
	game.overlay.close()
	game.enter("village")
	use("village_fire")
	game.overlay.close()
	hero.safety_timer=0
	hero.take_damage(1)
	check(not hero.travel_guard and hero.hp==hero.MAX_HP,"护心一次")
	game.enter("cistern")
	use("east")
	check(not book.has("east") and not game.stage.hazards.vented,"逆序阀门")
	use("west")
	use("east")
	check(game.stage.hazards.vented,"排汽")
	game.enter("cistern")
	check(game.stage.hazards.vented,"泄压保持")
	for id in ["shell","warden"]:
		game.enter(id)
		var boss=game.stage.boss
		boss.wake()
		boss._phase("aim",.85)
		boss.direction=-1
		hero.position=boss.position-Vector2(68,0)
		boss._decide(.01,hero.position-boss.position)
		var hp:int=boss.hp
		boss.take_damage(1)
		check(hp==boss.hp and boss.guards,id+" 护甲")
		hero._pogo_active=id=="shell"
		hero._combo_step=2 if id=="warden" else 0
		hero._attack_anim_timer=.2
		boss.take_damage(1)
		check(hp>boss.hp and not boss.guards and boss.guard_break>0,id+" 破甲")
		hero._pogo_active=false
	game.enter("pool","to_gallery")
	Input.action_press("move_left")
	await frames(95)
	check(book.room=="gallery" and not game.travelling,"同侧通道不反复传送")
	Input.action_release("move_left")
	await frames(5)
	Input.action_press("move_left")
	await frames(52)
	Input.action_release("move_left")
	check(book.room=="pool","松手后可回头")
	print("[echo] ","PASS" if errors==0 else "FAIL")
	quit(int(errors>0))
