extends SceneTree
## 新手区真实物理回归。每一处跳黏菌均验证预警、腾空、落点和恢复周期。
var errors:=0
var w
var hero

func _initialize()->void:
	OS.set_environment("SYMBIONT_NETWORK_OFF","1")
	OS.set_environment("SYMBIONT_NO_AUTOSAVE","1")
	call_deferred("_run")

func check(ok:bool,message:String)->void:
	if not ok:
		push_error("[onboarding] "+message)
		errors+=1

func wait_steps(n:int)->void:
	for i in n:await physics_frame

func _run()->void:
	root.get_node("GameManager").start_new_game()
	change_scene_to_file("res://scenes/world/hollows.tscn")
	await scene_changed
	w=current_scene
	hero=w.hero
	for key in ["vision","vine","sword"]:w.book.set_mark(key)
	w.hud.darkness=0
	for room in ["well","pool","ossuary"]:
		for e in w.Atlas.make(room).enemies:
			if e.kind!="sprout":continue
			w.enter(room)
			var enemy=w.stage.get_node(e.id.get_file())
			for other in w.stage.get_children():
				if other!=enemy and other.is_in_group("enemy"):other.queue_free()
			hero.position=e.pos-Vector2(32,13)
			hero.safety_timer=5.
			var airtime:=0
			var fired:=0
			var tells:=0
			var rise:=0.
			var landed:=false
			var cooldown:=0
			for n in 139:
				await physics_frame
				if enemy.state=="aim":tells+=1
				if enemy.state=="leap":
					if airtime==0:fired+=1
					airtime+=1
					rise=maxf(rise,enemy.home.y-enemy.position.y)
				elif enemy.state=="recover" and fired>0:
					landed=landed or (enemy.is_on_floor() and absf(enemy.home.y-enemy.position.y)<.4)
					cooldown+=1
					airtime=0
			print(e.id," tell=",tells," rise=",rise," rest=",cooldown)
			check(tells>=30 and rise>10 and landed and fired==1 and cooldown>36,e.id+" launch / land / recover")
	w.enter("gallery")
	var sentry=w.stage.get_node("sentry")
	hero.position=Vector2(1376,577)
	hero.safety_timer=0.
	hero.hp=5
	for n in 160:
		await physics_frame
		if sentry.state!="patrol" or hero.hp<5:
			check(false,"top step unsafe")
			break
	check(sentry.west-1347>=190,"landing runway")
	hero.position=Vector2(sentry.position.x-66,548)
	hero.velocity=Vector2(0,184)
	await wait_steps(15)
	check(sentry.state=="patrol","new player gets a beat")
	await wait_steps(26)
	check(sentry.state=="aim" and sentry.timer>.32,"time to see the pick")
	var director=root.get_node_or_null("GameManager/AudioDirector")
	if director:director.stop_all()
	w.queue_free()
	await wait_steps(30)
	print("[onboarding] ", "FAIL" if errors else "PASS")
	quit(int(errors>0))
