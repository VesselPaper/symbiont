extends SceneTree
## 真实声卡及 Dummy 驱动都必须用墙上时间跑完点火声，不能加速引擎。
var failures:=0
var done:=0
var world
var book
var hero
var audio

func _initialize()->void:
	OS.set_environment("SYMBIONT_NO_AUTOSAVE","1")
	OS.set_environment("SYMBIONT_NETWORK_OFF","1")
	call_deferred("_run")

func check(ok:bool,note:String)->void:
	if ok:return
	failures+=1
	push_error("fire "+note)

func frames(n:int)->void:
	for i in n:await physics_frame

func walk_to(id:String)->void:
	world.enter(id)
	hero.position=world.stage.spawn_point(id+"_fire")
	hero.velocity=Vector2.ZERO
	hero.safety_timer=10.
	world.hud.location_time=0.
	world._snap()
	await frames(6)

func _run()->void:
	var manager=root.get_node("GameManager")
	manager.start_new_game()
	audio=manager.get_node_or_null("AudioDirector")
	if audio==null:
		audio=load("res://scenes/audio/audio_director.tscn").instantiate()
		audio.name="AudioDirector"
		audio.force_audio=true
		manager.add_child(audio)
	change_scene_to_file("res://scenes/world/hollows.tscn")
	await scene_changed
	world=current_scene
	hero=world.hero
	book=world.book
	world.hud.darkness=0
	book.set_mark("vision")
	hero.hp=3
	await walk_to("gallery")
	check(book.hearth=="gallery" and hero.hp==3,"first contact doesn't heal")
	await walk_to("pool")
	check(book.hearth=="pool","new hearth")
	await walk_to("gallery")
	check(book.hearth=="pool","old fire must not steal respawn")
	check(not book.choose_fire("winch"),"no arbitrary fast travel")
	var fire:AudioStreamPlayer=audio.get_node("Kindling")
	fire.finished.connect(func():done+=1)
	world.story.open(world.stage.plan.site("gallery_fire"))
	check(paused and world.overlay.mode=="hearth" and hero.hp==5 and book.hearth=="gallery","rest")
	check(fire.playing and not fire.stream_paused and audio._current_amb=="coals","hearth bus")
	var clip:float=fire.stream.get_length()
	check(clip>1.2,"complete fire clip")
	var saved:float=fire.get_playback_position()
	await create_timer(.31,true).timeout
	for i in 25:
		audio.play_sfx("ui",-22.)
		if i%4==0:await process_frame
	check(fire.get_playback_position()>saved+.12,"playback advances while paused")
	world.overlay._fires()
	check(world.overlay.actions.size()==3,"known fires and exit")
	world.overlay._select_fire("pool")
	check(book.hearth=="pool" and book.room=="gallery" and world.overlay.mode=="hearth","select in place")
	await create_timer(clip+.2,true).timeout
	print("fire clip ",clip," s, endings ",done)
	check(done==1 and not fire.playing,"natural completion")
	world.overlay.close()
	check(not paused and audio._current_amb!="coals","back to room tone")
	var restored=load("res://scripts/expedition/journal.gd").new()
	restored.restore(book.to_dict())
	check(restored.knows_fire("gallery") and restored.hearth=="pool","remember manual choice")
	await walk_to("junction")
	check(book.hearth=="junction","unexpected new fire overrides selection")
	await walk_to("pool")
	check(book.hearth=="junction","existing fire remains manual")
	audio._on_boss_encounter_started("warden")
	await frames(18)
	check(audio._current_track=="warden","second boss track survives poll")
	audio.stop_all()
	world.queue_free()
	await create_timer(.45,true).timeout
	print("[fire_sound] ", "FAIL" if failures else "PASS")
	quit(int(failures!=0))
