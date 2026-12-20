extends SceneTree
## 在落钟井检验脚印留在地面、地形遮挡、远处灯光和恢复视力后的停止采样。
var errors := 0
var out := OS.get_environment("SYMBIONT_SHOTS")
var world

func _initialize() -> void:
	OS.set_environment("SYMBIONT_NO_AUTOSAVE","1")
	OS.set_environment("SYMBIONT_NETWORK_OFF","1")
	call_deferred("_run")

func check(ok: bool, where: String) -> void:
	if not ok:
		errors += 1
		push_error("hearing " + where)

func step(n: int) -> void:
	for i in n:
		await physics_frame

func shot(label: String) -> void:
	if out.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(label + ".png"))

func stand(x: float, y := 647.) -> void:
	world.hero.position=Vector2(x,y)
	world.hero.velocity=Vector2.ZERO
	world._snap()
	await step(5)

func _run() -> void:
	var gm=root.get_node("GameManager")
	gm.start_new_game()
	change_scene_to_file("res://scenes/world/hollows.tscn")
	await scene_changed
	world=current_scene
	var hud=world.hud
	var sound=hud.hearing
	hud.location_time=0.
	await step(16)
	check(sound.active and hud.veil.visible, "blind on entry")
	var start:int=sound.scans
	await step(12)
	check(start>0 and start==sound.scans,"no repeat probes while idle")
	var spring:Vector4=sound.sources[0]
	check(spring.x==103. and spring.w>0.,"stream position")
	Input.action_press("move_right")
	await step(7)
	var point:Vector4=sound.trace[0]
	check(point.w>0. and point.z>0., "movement signal")
	await step(15)
	var found:=false
	for f in sound.trace:
		if f.w>0 and is_equal_approx(f.x, point.x) and f.y==point.y and f.z>point.z:found=true
	check(found and world.hero.position.x>point.x+30., "stationary afterimage")
	check(sound.sources[0]==spring, "stream moves")
	await shot("walk")
	Input.action_release("move_right")
	await stand(316.)
	await step(58)
	var distance:float=sound.distance_map.get_pixel(sound.BINS/2,0).r
	check(distance>22. and distance<26., "rock in front %f"%distance)
	for f in sound.trace:check(f.w==0., "print expired")
	await shot("wall")
	await stand(686.,706.)
	await shot("ditch")
	await stand(837.,603.)
	check(sound.sources[1].x==905., "lamp placement")
	await shot("lamp")
	await stand(998.)
	await shot("sword")
	await stand(1295.)
	check(sound.sources[2].x==1332., "altar position")
	world.book.set_mark("sword")
	world.hero.has_weapon=true
	gm.monster_limb_count=1
	await step(27)
	await shot("altar")
	world.book.set_mark("vision")
	await step(78)
	var scans:int=sound.scans
	await stand(956.)
	check(not hud.veil.visible and not sound.active and sound.scans==scans, "no cost after ritual")
	world.enter("pool")
	await step(7)
	check(not sound.active, "restored vision")
	for f in sound.trace:check(f.w==0., "stale room")
	var audio=root.get_node_or_null("GameManager/AudioDirector")
	if audio:audio.stop_all()
	world.queue_free()
	await step(32)
	print("[hearing] ", "FAIL" if errors else "PASS")
	quit(int(errors>0))
