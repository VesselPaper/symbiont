extends SceneTree
var failed:=0
var out:=OS.get_environment("SYMBIONT_SHOTS")
func _initialize()->void:
	OS.set_environment("SYMBIONT_NO_AUTOSAVE","1")
	OS.set_environment("SYMBIONT_NETWORK_OFF","1")
	call_deferred("_run")
func check(ok:bool,line:String)->void:
	if not ok:
		push_error(line)
		failed+=1
func key(k:Key)->void:
	var e:=InputEventKey.new()
	e.keycode=k
	e.physical_keycode=k
	e.pressed=true
	root.push_input(e,true)
	e.pressed=false
	root.push_input(e,true)
func shot()->void:
	if out=="" or DisplayServer.get_name()=="headless":return
	for i in 32:await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join("quests.png"))
func _run()->void:
	var prefs=root.get_node("Settings")
	prefs.fullscreen=false
	prefs.apply_display()
	root.get_node("GameManager").start_new_game()
	change_scene_to_file("res://scenes/world/hollows.tscn")
	await scene_changed
	var world=current_scene
	var b=world.book
	var menu=world.overlay
	key(KEY_L)
	check(paused and menu.mode=="tasks","L opens the notebook")
	check(menu.view.rows.size()==1,"Unknown errands in notebook")
	key(KEY_L)
	check(not paused,"Close tasks")
	for flag in ["pact","sword","vision","ram","vine","commission","request","shift_well","name_cut"]:b.set_mark(flag)
	world.enter("village")
	menu.pause_page()
	menu.tasks()
	check(menu.view.rows.size()==4,"Missing simultaneous tasks")
	menu.actions[1].grab_focus()
	await process_frame
	check(b.tracked=="main" and menu.view.preview==1,"Preview should not track")
	key(KEY_K)
	check(b.tracked=="tags" and b.objective().contains("骨龛") and world.hud.leads.head.text.contains("等灯"),"Wrong selected task")
	await shot()
	var restored=world.Journal.new()
	restored.restore(JSON.parse_string(JSON.stringify(b.to_dict())))
	check(restored.tracked=="tags" and restored.objective()==b.objective(),"Restore track")
	key(KEY_ESCAPE)
	check(menu.mode=="pause","Return to pause")
	menu.pack()
	key(KEY_L)
	key(KEY_L)
	check(menu.mode=="bag","Return to inventory")
	menu.close()
	for id in b.TAGS:b.set_mark(id)
	b.set_mark("relic")
	check(b.objective().contains("守灯人"),"Tags may be placed before a conversation")
	b.set_mark("names")
	check(b.objective()==b.Leads.lead(b)[1].replace("\n",""),"Completed task should return to the main story")
	b.tracked="echo"
	b.set_mark("echo")
	check(b.objective().contains("祭司"),"Letter follow-up")
	b.set_mark("warned")
	check(not b.objective().contains("祭司"),"Completed letter")
	var director:=root.get_node_or_null("GameManager/AudioDirector")
	if director:director.call("stop_all")
	world.queue_free()
	for i in 15:await process_frame
	print("[quest_log] ", "PASS" if failed==0 else "FAIL")
	quit(int(failed>0))
