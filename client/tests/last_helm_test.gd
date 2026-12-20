extends SceneTree
## 倒地、眼火、蜕盔与复生跨房间，使用游戏里的真实碰撞，不替换角色对象。
var errors:=0
var out:=OS.get_environment("SYMBIONT_SHOTS")

func _initialize()->void:
	OS.set_environment("SYMBIONT_NO_AUTOSAVE","1")
	OS.set_environment("SYMBIONT_NETWORK_OFF","1")
	call_deferred("run")

func check(ok:bool,label:String)->void:
	if ok:return
	errors+=1
	push_error("last helm "+label)

func shot(file:String)->void:
	if out.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(file+".png"))

func frames(n:int)->void:
	for i in n: await physics_frame

func run()->void:
	root.get_node("GameManager").start_new_game()
	change_scene_to_file("res://scenes/world/hollows.tscn")
	await scene_changed
	var w=current_scene
	var hero=w.hero
	w.book.set_mark("vision")
	w.book.set_mark("sword")
	w.book.discover_fire("pool")
	w.hud.darkness=0.
	w.enter("village")
	hero.position=Vector2(596,588)
	hero._facing=1
	w.hud.location_time=0.
	w._snap()
	await frames(20)
	hero.safety_timer=0
	hero.take_damage(18)
	var pulses:=0
	var on:=false
	var highest:=1.e6
	var rising:=false
	var falling:=false
	var final_height:=.0
	var spots:={13:"reel",35:"collapse",58:"flame",83:"fade",108:"unbound",119:"iron",144:"ashes",163:"soot",208:"still",273:"return"}
	for i in 295:
		await physics_frame
		if i>46 and i<106:
			if not on and hero._body.glow.energy>.16:pulses+=1
			on=hero._body.glow.energy>.16
		if i==95:check(not is_instance_valid(w.last_helm),"detaches too soon")
		if i>=100 and i<143 and is_instance_valid(w.last_helm):
			rising=rising or (w.last_helm is RigidBody2D and w.last_helm.linear_velocity.y < -60.)
			falling=falling or w.last_helm.linear_velocity.y>55.
		if i>=112 and i<198 and is_instance_valid(w.last_helm): highest=minf(highest,w.last_helm.position.y)
		if i==212:
			check(w.last_helm.touched and w.last_helm.linear_velocity.length()<6,"iron did not settle")
			check(w.last_helm.position.y>hero.position.y-17 and w.last_helm.position.y<hero.position.y+14,"iron floor contact")
			final_height=w.last_helm.position.y
			print("iron ",w.last_helm.position," minimum ",highest," actor ",hero.position)
		if i in spots:await shot(spots[i])
	check(rising and falling,"no physical release")
	check(pulses>=3 and highest<final_height-3,"eye beats or helmet trajectory")
	check(not hero._is_dead and hero.hp==5 and w.book.room=="pool","wrong rest point")
	check(hero._body.glow.energy>.12 and not hero._body.material,"stale ash shader")
	check(get_nodes_in_group("lost_helm").is_empty(),"shell in wrong room")
	w.enter("village")
	await frames(12)
	check(get_nodes_in_group("lost_helm").size()==1,"no grounded relic")
	if is_instance_valid(w.last_helm):check(absf(w.last_helm.position.y-final_height)<3,"floating relic")
	var audio=root.get_node_or_null("GameManager/AudioDirector")
	if audio:audio.stop_all()
	w.queue_free()
	await frames(30)
	print("[last_helm] ", "FAIL" if errors else "PASS")
	quit(int(errors!=0))
