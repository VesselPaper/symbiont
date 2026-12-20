extends SceneTree
## 在实际战斗房间跑完两阶段。截帧时用 SYMBIONT_SHOTS 指定目标目录。
var w
var hero
var boss
var errors:=0
var drawings:=false
var out:=OS.get_environment("SYMBIONT_SHOTS")
var Pulse

func _initialize()->void:
	OS.set_environment("SYMBIONT_NETWORK_OFF","1")
	OS.set_environment("SYMBIONT_NO_AUTOSAVE","1")
	call_deferred("_run")

func verify(ok:bool,label:String)->void:
	if ok:return
	errors+=1
	push_error("encounter "+label)

func frames(n:int)->void:
	for i in n:await physics_frame

func shot(file:String)->void:
	if not drawings:return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(file+".png"))

func place(p:Vector2)->void:
	hero.position=p
	hero.velocity=Vector2.ZERO
	w._snap()
	hero.safety_timer=300
	w.hud.location_time=0

func _run()->void:
	drawings=not out.is_empty() and DisplayServer.get_name()!="headless"
	root.get_node("GameManager").start_new_game()
	Pulse=load("res://scripts/expedition/pulse.gd")
	change_scene_to_file("res://scenes/world/hollows.tscn")
	await scene_changed
	w=current_scene
	hero=w.hero
	hero.has_weapon=true
	w.book.set_mark("vision")
	w.book.set_mark("sword")
	w.hud.darkness=0
	for r in ["shell","warden"]:
		w.enter(r)
		place(Vector2(599,457 if r=="shell" else 509))
		await frames(4)
		boss=w.stage.boss
		var seen:={}
		var threshold:=1620 if r=="shell" else 2000
		var second:={}
		for i in threshold*2:
			if boss.pattern>=5 and r=="shell" or boss.pattern>=7 and r=="warden":
				if boss.enraged: break
				if boss.hp*2>boss.max_hp: boss.take_damage(boss.hp/2+1)
			var st:String=boss.state
			var logbook:Dictionary=second if boss.enraged else seen
			if not logbook.has(st) and (boss.duration-boss.timer>.11 or st=="rush"):
				logbook[st]=true
				if drawings and st in ["rush","slam","vault","salvo","brand","stun","counter","lift","wind","aim"]:
					await shot(r+"_"+st+("_late" if boss.enraged else ""))
			if drawings and st=="brand" and absf(boss.timer-.61)<.009:await shot("brand")
			if drawings and st=="salvo" and absf(boss.timer-.48)<.009:await shot("salvo")
			if drawings and st=="slam" and absf(boss.timer-.42)<.009:await shot("quake")
			await physics_frame
		print("[pattern] ",r," ",seen.keys()," > ",second.keys())
		for key in (["rush","stun","vault"] if r=="shell" else ["wind","slam","salvo","brand","drop"]):
			verify(seen.has(key) and second.has(key),r+" "+key)
		boss.guards=false
		boss.take_damage(999)
		await frames(3)
		verify(get_nodes_in_group("expedition_pulses").is_empty(),"leftover hitboxes")
	w.enter("shell")
	place(Vector2(554,457))
	await frames(4)
	var floor_contact:=Vector2(554,470)
	hero.safety_timer=0
	hero.hp=5
	hero._invincible_timer=0
	Pulse.vent(w.stage,hero,floor_contact,null,.57)
	await frames(30)
	verify(hero.hp==5,"vent hurt before warning")
	await frames(14)
	verify(hero.hp==4,"vent damage")
	place(Vector2(600,457))
	hero.safety_timer=0
	hero._invincible_timer=0
	Pulse.vent(w.stage,hero,floor_contact,null,.52)
	await frames(60)
	verify(hero.hp==4,"wrong damage outside lane")
	# 不依赖首领的 AI，在两人之间向左抛孢子。
	var dummy=load("res://scripts/expedition/foe.gd").new()
	w.stage.add_child(dummy)
	dummy.configure({"id":"dummy","kind":"spitter","pos":Vector2(741,470),"left":700,"right":755},hero)
	dummy.set_physics_process(false)
	place(Vector2(600,457))
	hero._facing=1
	hero._start_side_slash()
	Pulse.cast(w.stage,hero,Vector2(641,453),hero.position,dummy)
	await frames(32)
	verify(dummy.hp==dummy.max_hp-hero.ATTACK_DAMAGE-2,"return a spore")
	var director=root.get_node_or_null("GameManager/AudioDirector")
	if director:director.stop_all()
	w.queue_free()
	await frames(32)
	print("[encounter] ", "PASS" if not errors else "FAIL")
	quit(int(errors!=0))
