extends SceneTree
## 验证 M 页的洞道图、锁、缩放和进出来源。可选实机截图。
var world
var errs:=0
var out:=OS.get_environment("SYMBIONT_SHOTS")
func _initialize()->void:
	OS.set_environment("SYMBIONT_NO_AUTOSAVE","1")
	OS.set_environment("SYMBIONT_NETWORK_OFF","1")
	call_deferred("_run")

func check(ok:bool,message:String)->void:
	if not ok:
		push_error(message)
		errs+=1

func shot(label:String)->void:
	for i in (21 if out!="" else 3):await process_frame
	if out!="" and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(label+".png"))

func _run()->void:
	var manager=root.get_node("GameManager")
	manager.start_new_game()
	change_scene_to_file("res://scenes/world/hollows.tscn")
	await scene_changed
	world=current_scene
	world.enter("well")
	var ui=world.overlay
	var book=world.book
	var atlas=world.Atlas
	ui.map_page()
	await shot("start")
	check(ui.view.map.plans.size()==1,"Unvisited caves leaked")
	check(ui.view.map.links.size()==1 and ui.view.map.links[0].stub and not ui.view.map.links[0].lock.is_empty(),"Locked entrance")
	ui._back()
	check(not paused,"Empty origin")
	for id in ["well","pool","gallery","shell","village","chapel","cistern","smithy","shed","ossuary"]:
		book.visited[id]=true
	for mark in ["sword","vision","vine","ram","commission"]:book.set_mark(mark)
	world.enter("village")
	world.hero.position=Vector2(900,546)
	ui.pause_page()
	ui.map_page()
	await shot("village")
	ui._back()
	check(paused and ui.mode=="pause","Return to pause")
	ui.close()
	for id in atlas.ROOMS:book.visited[id]=true
	for mark in ["part","regulator","bell","tunnel","sky_fuse","deep_fuse","power"]:book.set_mark(mark)
	book.hearth="junction"
	world.enter("junction")
	world.hero.position=Vector2(645,565)
	ui.pack()
	ui.map_page()
	await shot("atlas")
	var v=ui.view
	for e in atlas.edges():
		var found:=0
		for edge in v.map.links:
			if e[0] in [edge.a,edge.b] and e[1] in [edge.a,edge.b]:
				found+=1
				check(edge.lock.is_empty() and not edge.stub,"open "+str(e))
		check(found==1,"edges "+str(e))
	check(v.map.links.size()==atlas.edges().size(),"All map links")
	var pointer:=Vector2(537,249)
	var point:Vector2=(pointer-v.origin)/v.zoom
	v.zoom_at(pointer,1.45)
	check(point.distance_to((pointer-v.origin)/v.zoom)<.001,"zoom around cursor")
	v.locate()
	await shot("close")
	check((v.origin+v.player_pos*v.zoom).distance_to(v.size*.5)<2.,"player follows")
	v.zoom_at(v.size*.5,1.3)
	await shot("zoom")
	ui._back()
	check(paused and ui.mode=="bag","Return to bag")
	ui.close()
	var director:=root.get_node_or_null("GameManager/AudioDirector")
	if director:director.call("stop_all")
	world.queue_free()
	world=null
	for i in 41:await process_frame
	print("[chart] ", "PASS" if errs==0 else "FAIL")
	quit(int(errs>0))
