extends SceneTree
## 用实际碰撞检测升井踏板、两次震波、失衡阈值和对空反击。
var w
var hero
var boss
var errors:=0
var out:=OS.get_environment("SYMBIONT_SHOTS")

func _initialize()->void:
	OS.set_environment("SYMBIONT_NO_AUTOSAVE","1")
	OS.set_environment("SYMBIONT_NETWORK_OFF","1")
	call_deferred("run")

func check(ok:bool,info:String)->void:
	if ok:return
	errors+=1
	push_error("bell "+info)

func frames(n:int)->void:
	for i in n:await physics_frame

func shot(file:String)->void:
	if not out.is_empty() and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(file+".png"))

func stand(x:float)->void:
	hero.reset_motion()
	hero.position=Vector2(x,509.)
	hero.hp=5
	hero.safety_timer=0.
	hero.travel_guard=false
	hero._invincible_timer=0.
	w.hud.location_time=0.
	w._snap()

func run()->void:
	root.get_node("GameManager").start_new_game()
	change_scene_to_file("res://scenes/world/hollows.tscn")
	await scene_changed
	w=current_scene
	hero=w.hero
	hero.has_weapon=true
	w.book.set_mark("vision")
	w.book.set_mark("sword")
	w.hud.darkness=0
	w.enter("warden")
	stand(674)
	await frames(6)
	boss=w.stage.boss
	boss.enraged=true
	boss._prepare_strike()
	await frames(51)
	print("lift y ",hero.position," count ",get_nodes_in_group("bell_lifts").size())
	check(hero.position.y<446 and hero.is_on_floor(),"standing on the moving tread")
	await shot("lift")
	await frames(19)
	await shot("hammer")
	await frames(19)
	await shot("cover")
	await frames(47)
	check(hero.hp==5 and hero.position.y<449,"safe footing through both waves")
	for tick in 90:
		if get_nodes_in_group("bell_lifts").is_empty() and hero.is_on_floor(): break
		await physics_frame
	print("return ",hero.position," floor ",hero.is_on_floor()," state ",boss.state)
	check(hero.is_on_floor() and absf(hero.position.y-509.)<1.,"returned to floor")
	boss.set_physics_process(false)
	boss.position=Vector2(903.,boss.home.y)
	stand(845)
	await frames(2)
	boss._smash(true)
	check(hero.hp==2,"three-heart inner bell")
	await frames(8)
	stand(674)
	boss._quake(390,770,2)
	await frames(42)
	check(hero.hp==3,"two-heart quake")
	for p in get_nodes_in_group("expedition_pulses"): p.queue_free()
	await frames(3)
	var Foe=load("res://scripts/expedition/foe.gd")
	stand(544)
	for kind in ["skeleton","crab","moth","spitter","sprout"]:
		var foe=Foe.new()
		foe.configure({"id":kind,"kind":kind,"pos":Vector2(563,522),"left":480,"right":788},hero)
		w.stage.add_child(foe)
		foe.set_physics_process(false)
		foe._phase("aim",.65)
		foe.take_damage(5)
		foe.apply_knockback(hero.position,400.)
		check(foe.state=="aim" and foe.stagger==0,"light hit "+kind)
		foe.take_damage(int(foe.limit)-6)
		check(foe.state=="aim","one below threshold "+kind)
		foe.take_damage(1)
		check(foe.shattered and foe.state in ["recover","return"],"poise break "+kind)
		foe.queue_free()
	boss.guards=true
	boss.direction=-1.
	boss._phase("aim",.55)
	var old:int=boss.hp
	boss.take_damage(13)
	check(boss.hp==old and boss.pressure==0,"no blocked pressure")
	hero._pogo_active=true
	boss.take_damage(5)
	hero._pogo_active=false
	check(not boss.guards and boss.hp==old-5 and boss.state=="aim","pierce, no instant interruption")
	boss.take_damage(int(boss.limit)-5)
	check(boss.state=="stun" and boss.pressure==0,"boss poise")
	boss.set_physics_process(true)
	await frames(59)
	print("after break ",boss.cooldown," floor ",boss.is_on_floor()," state ",boss.state)
	check(boss.state=="track","boss recovered naturally")
	stand(903)
	boss.recent_dive=0.
	boss.high_cooldown=0.
	boss._phase("track",1.1)
	hero.position=boss.position+Vector2(-30,-125)
	hero.velocity=Vector2(0,55)
	await frames(9)
	check(boss.state=="track" and boss.overhead_time==0.,"jumping alone never triggers uppercut")
	hero.position=boss.position+Vector2(-24,-86)
	hero._start_pogo()
	boss.take_damage(5)
	hero._end_pogo()
	for i in 15:
		hero.position=boss.position+Vector2(-24,-105)
		hero.velocity=Vector2.ZERO
		await physics_frame
	check(boss.state=="high_ready" and boss.timer>.40,"diver has time to evade")
	await shot("high")
	for i in 34:
		hero.position=boss.position+Vector2(-24,-115)
		hero.velocity=Vector2.ZERO
		if i==15:check(hero.hp==5,"no damage during tell")
		await physics_frame
	check(hero.hp==3,"anti air contact")
	await shot("hook")
	boss._prepare_strike()
	boss.guards=false
	boss.take_damage(900)
	await frames(5)
	check(get_nodes_in_group("expedition_pulses").is_empty(),"no abandoned lifts")
	var audio=root.get_node_or_null("GameManager/AudioDirector")
	if audio:audio.stop_all()
	await frames(66)
	w.queue_free()
	await frames(45)
	print("[bell] ", "FAIL" if errors else "PASS")
	quit(int(errors!=0))
