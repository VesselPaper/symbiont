extends SceneTree
var errors:=0
var game
var out:=OS.get_environment("SYMBIONT_SHOTS")
var director

func _initialize()->void:
	OS.set_environment("SYMBIONT_NETWORK_OFF","1")
	OS.set_environment("SYMBIONT_NO_AUTOSAVE","1")
	call_deferred("_run")

func check(ok:bool,context:String)->void:
	if not ok:
		push_error("[pump] "+context)
		errors+=1

func wait_frames(n:int)->void:
	for i in n:await physics_frame

func capture(name:String)->void:
	if out=="" or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name+".png"))

func move(at:Vector2,n:=28)->void:
	game.hero.position=at-Vector2(0,13.1)
	game.hero.velocity=Vector2.ZERO
	game.hero.safety_timer=60.
	game._snap()
	game.hud.location_time=0.
	await wait_frames(n)

func _run()->void:
	var prefs=root.get_node("Settings")
	prefs.fullscreen=false
	prefs.apply_display()
	root.get_node("GameManager").start_new_game()
	change_scene_to_file("res://scenes/world/hollows.tscn")
	await scene_changed
	game=current_scene
	director=root.get_node_or_null("GameManager/AudioDirector")
	await move(Vector2(171,660),70)
	await capture("lesson")
	for id in ["vision","sword","pact","vine","ram","commission"]:game.book.set_mark(id)
	game.hud.darkness=0.
	game.hero.has_weapon=true
	game.enter("pool")
	await move(Vector2(773,733))
	check(game.stage.silt.material_at(Vector2(915,686))=="wet","Pool footsteps")
	await capture("pool")
	game.hero.position=Vector2(1005,741)
	await wait_frames(3)
	check(not game.stage.silt.rings.is_empty(),"Water collision creates ripples")
	await capture("water")
	game.enter("cistern")
	var stage=game.stage
	var plan=stage.plan
	var vents=stage.hazards
	check(stage.silt.material_at(Vector2(609,620))=="wood","Wood footsteps")
	await move(Vector2(242,477))
	await capture("west")
	if director:check(director._current_amb=="pump","Pump hum")
	check(not vents._cold(plan.hazards[0].box),"West valve initially hot")
	game.activate(plan.site("west"))
	await wait_frames(20)
	await capture("open")
	check(vents._cold(plan.hazards[0].box) and not vents._cold(plan.hazards[1].box),"One warm valve")
	await move(Vector2(817,747))
	await capture("vents")
	await move(Vector2(1646,452))
	game.activate(plan.site("east"))
	await wait_frames(39)
	check(vents.vented,"Both valves")
	if director:check(director._current_amb=="quiet","Drain changes the soundscape")
	await capture("east")
	await move(Vector2(1696,745))
	await capture("lift0")
	check(stage.hoist.state==0,"Do not lift until part is removed")
	game.activate(plan.site("part"))
	await wait_frames(90)
	print("[pump] middle ",game.hero.position," ",stage.hoist.position)
	check(absf(game.hero.position.y+13-stage.hoist.position.y)<4. and game.hero.position.y<701,"Moving platform carries player")
	await capture("lift1")
	var prev:Vector2=stage.hoist.position
	print("[pump] pause start")
	game.overlay.tasks()
	print("[pump] paused")
	await wait_frames(7)
	check(stage.hoist.position==prev,"Hoist kept moving when paused")
	print("[pump] resume")
	game.overlay.close()
	print("[pump] resumed")
	await wait_frames(116)
	print("[pump] top stop")
	await capture("lift2")
	await wait_frames(221)
	print("[pump] landing ",game.hero.position," ",stage.hoist.position)
	check(absf(game.hero.position.y+13-452.)<4. and game.hero.is_on_floor(),"Rider should stay on the catwalk")
	check(stage.hoist.state==0,"Cab returns")
	game.enter("cistern")
	check(game.stage.hazards.vented and is_instance_valid(game.stage.hoist),"Revisit")
	if director:director.stop_all()
	game.queue_free()
	for i in 42:await process_frame
	print("[pump] ","PASS" if not errors else "FAIL")
	quit(int(errors>0))
