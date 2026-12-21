extends SceneTree
var failures:=0
var out:=OS.get_environment("SYMBIONT_SHOTS")
var prefs
var path:String="user://qa_keys_"+str(OS.get_process_id())+".cfg"

func _initialize()->void:
	OS.set_environment("SYMBIONT_NETWORK_OFF","1")
	OS.set_environment("SYMBIONT_NO_AUTOSAVE","1")
	call_deferred("_run")

func verify(value:bool,msg:String)->void:
	if not value:
		failures+=1
		push_error(msg)

func key(k:Key)->void:
	var event:=InputEventKey.new()
	event.keycode=k
	event.physical_keycode=k
	event.pressed=true
	root.push_input(event,true)
	var up:=event.duplicate() as InputEventKey
	up.pressed=false
	root.push_input(up,true)

func shot(label:String)->void:
	if not out or DisplayServer.get_name()=="headless":return
	for i in 26:await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(label+".png"))

func _run()->void:
	prefs=root.get_node("Settings")
	prefs.key_settings_path=path
	prefs.keys.restore({})
	prefs.fullscreen=false
	prefs.apply_display()
	change_scene_to_file("res://scenes/main/main.tscn")
	await scene_changed
	var main=current_scene
	verify(prefs.menu_pointer,"Menu pointer hidden")
	main._settings()
	await shot("options")
	main.menu.get_node("Keyboard").pressed.emit()
	var board=main.menu.get_node("KeyBindings")
	await shot("bindings")
	board.cells.attack.pressed.emit()
	await shot("capture")
	key(KEY_ESCAPE)
	verify(board.waiting=="" and prefs.keys.codes.attack==KEY_J and main.page=="settings","Cancel exited the menu")
	board.cells.attack.pressed.emit()
	key(KEY_X)
	verify(prefs.keys.codes.attack==KEY_X and board.waiting=="","Attack not rebound")
	var e:=InputEventKey.new()
	e.physical_keycode=KEY_X
	e.pressed=true
	verify(e.is_action_pressed("attack"),"Attack is not in InputMap")
	e.physical_keycode=KEY_J
	verify(not e.is_action_pressed("attack"),"Old J still bound")
	board.cells.interact.pressed.emit()
	key(KEY_X)
	verify(board.waiting=="interact" and prefs.keys.codes.attack==KEY_X,"Silent conflict")
	await shot("duplicate")
	key(KEY_X)
	verify(prefs.keys.codes.attack==KEY_K and prefs.keys.codes.interact==KEY_X,"Confirm swap")
	board.cells.tasks.pressed.emit()
	key(KEY_G)
	board.cells.map.pressed.emit()
	key(KEY_F)
	board.cells.move_up.pressed.emit()
	key(KEY_I)
	verify(prefs.keys.render("W＋J 上劈　K 确认　L　M")=="I＋K 上劈　X 确认　G　F","Stale prompts")
	await shot("remapped")
	key(KEY_ESCAPE)
	verify(not main.menu.has_node("KeyBindings") and main.page=="settings","Return to settings")
	prefs.keys.restore({})
	prefs.load_settings(path)
	verify(prefs.keys.codes.tasks==KEY_G and prefs.keys.codes.move_up==KEY_I,"Bindings did not survive restart")
	main._guide()
	await shot("new_guide")
	root.get_node("GameManager").start_new_game()
	change_scene_to_file("res://scenes/world/hollows.tscn")
	await scene_changed
	var world=current_scene
	verify(not prefs.menu_pointer and not prefs.pointer_in_play,"Pointer visible during play")
	key(KEY_F1)
	verify(prefs.pointer_in_play,"F1 did not show cursor")
	key(KEY_F1)
	key(KEY_L)
	verify(not paused,"Old journal key consumes input")
	key(KEY_G)
	verify(paused and world.overlay.mode=="tasks" and prefs.menu_pointer,"New task hotkey")
	key(KEY_G)
	key(KEY_F)
	key(KEY_F)
	verify(not paused and not prefs.menu_pointer,"Map shortcut must beat locate shortcut")
	key(KEY_ESCAPE)
	world.overlay.settings()
	world.overlay.page.get_node("Keyboard").pressed.emit()
	board=world.overlay.page.get_node("KeyBindings")
	board.cells.move_up.pressed.emit()
	key(KEY_L)
	verify(prefs.keys.codes.move_up==KEY_L and paused,"Pause menu capture")
	board.revert.pressed.emit()
	verify(prefs.keys.codes==prefs.keys.DEFAULTS,"Reset")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	verify(world.overlay.mode=="pause","Back to pause menu")
	key(KEY_ESCAPE)
	verify(not paused and not prefs.menu_pointer,"Return to action")
	prefs.key_settings_path=prefs.SETTINGS_PATH
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var director:=root.get_node_or_null("GameManager/AudioDirector")
	if director:director.call("stop_all")
	world.queue_free()
	for i in 30:await process_frame
	print("[keymap] ","PASS" if failures==0 else "FAIL")
	quit(int(failures>0))
