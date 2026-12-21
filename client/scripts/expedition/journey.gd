extends Node2D
## 主世界在房间之间保留同一个玩家、镜头和界面，房间的物理对象单独替换。
const Atlas = preload("res://scripts/expedition/atlas.gd")
const Journal = preload("res://scripts/expedition/journal.gd")
const Stage = preload("res://scripts/expedition/stage.gd")
const Vista = preload("res://scripts/expedition/vista.gd")
const Hud = preload("res://scripts/expedition/field_hud.gd")
const Traversal = preload("res://scripts/expedition/traversal.gd")
const Art = preload("res://scripts/expedition/illustrations.gd")
const Camera = preload("res://scripts/world/camera_follow.gd")
const Hero = preload("res://scenes/player/player.tscn")
const Story = preload("res://scripts/expedition/story.gd")
const Overlay = preload("res://scripts/expedition/overlay.gd")
var lens:=preload("res://scripts/expedition/contact_lens.gd").new()
var overlay := Overlay.new()
var story: Story

var book: Journal
var hero
var stage: Stage
var camera := Camera.new()
var vista := Vista.new()
var hud := Hud.new()
var safe: Vector2
var travelling := false
var entry_hold := 0
var dying := false
var falling := false
var discarded_helm:Sprite2D
const Helm=preload("res://scripts/player/last_helm.gd")
var last_helm:Helm
var remains:Dictionary={}
var dying_zoom:Tween
var heal_delay := 0.0
var save_delay := 0.0

func _ready() -> void:
	Settings.pointer_in_play=false
	Settings.show_pointer(false)
	book = GameManager.journal
	GameManager.current_floor = "hollows"
	GameManager._change_state(GameManager.GameState.PLAYING)
	hero = Hero.instantiate()
	hero.traversal = Traversal.new(book)
	hero.z_index = 5
	add_child(hero)
	camera.name = "Camera"
	camera.target_path = NodePath("../Player")
	camera.zoom = Vector2.ONE * 2.21
	camera.player_screen_offset = 24.0
	camera.limit_left = 0
	camera.limit_top = 0
	add_child(camera)
	add_child(vista)
	add_child(lens)
	add_child(hud)
	hud.build(hero, book)
	add_child(overlay)
	overlay.setup(self)
	hud.leads.requested.connect(overlay.tasks)
	story = Story.new(self, overlay)
	EventBus.player_died.connect(_on_death)
	hero.shell_released.connect(_drop_helm)
	falling = GameManager.flags.get("enter_from_well", false) and book.room == Atlas.START
	GameManager.flags.erase("enter_from_well")
	var loaded := not SaveSystem.pending_player.is_empty()
	enter(book.room, book.entry)
	if loaded:
		SaveSystem.apply_pending_player(hero)
		if not stage.safe_position(hero.position) or _unbeaten():
			hero.position = safe
		hero.hp = clampi(hero.hp, 1, hero.MAX_HP)
		safe = hero.position
		_snap()
	elif falling:
		hud.curtain.modulate.a = 1
		create_tween().tween_property(hud.curtain,"modulate:a",0,0.32)
		camera.zoom=Vector2.ONE*(4.8 if Settings.reduced_motion else 3.52)
		camera.player_screen_offset=3.
		# 只在开场演出中放在湿石上，拿起的第一帧就由完整人物接手。
		discarded_helm=Sprite2D.new()
		discarded_helm.name="HelmetOnStone"
		discarded_helm.texture=preload("res://assets/art/player/folio/hollow_helm.png")
		discarded_helm.position=Atlas.START_POINT+Vector2(35,-10.2)
		discarded_helm.scale=Vector2.ONE*.065
		discarded_helm.z_index=4
		discarded_helm.modulate=Color("9aadc4")
		add_child(discarded_helm)
		hero._input_locked = true
		hero.opening_pose("well_fall")
		hero.position = Vector2(Atlas.START_POINT.x, 90)
		hero.velocity.y = 235
		_snap()
	else:
		checkpoint()

func _last_breath() -> void:
	hero.opening_pose("well_breath")
	await get_tree().create_timer(1.18,false).timeout
	overlay.pact()

func accept() -> void:
	if overlay.mode!="pact" or book.has("pact"):return
	overlay.mode="waking"
	overlay.view.awaken()
	book.set_mark("pact")
	hero.opening_pose("well_wake")
	GameManager.play_sfx("inhale")
	var t:float=hero.WAKE_SECONDS
	await get_tree().create_timer(t*.16,false).timeout
	Art.sparks(self,hero.position-Vector2(7,0),Color("64c6df"),22,64)
	GameManager.play_sfx("first_light",-2.)
	await get_tree().create_timer(t*.32,false).timeout
	GameManager.play_sfx("cloth",-3.)
	await get_tree().create_timer(t*.265,false).timeout
	GameManager.play_sfx("helm",-3.)
	await get_tree().create_timer(t*.255,false).timeout
	if is_instance_valid(discarded_helm):discarded_helm.queue_free()
	hero.opening_pose("")
	hero._input_locked = false
	hero.safety_timer = 1.0
	hud.opening = false
	hud.awakening=0
	overlay.close()
	var pull:=create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	pull.tween_property(camera,"zoom",Vector2.ONE*2.21,1.03)
	pull.tween_property(camera,"player_screen_offset",24.,1.03)
	checkpoint()

func _wake_focus()->void:
	var age:float=hero.opening_age
	var part:float=age/hero.WAKE_SECONDS
	if is_instance_valid(discarded_helm):
		discarded_helm.visible=hero._body.current_frame()<7
	var lift:=smoothstep(.2,.62,part)
	var pull:=smoothstep(.71,1.,part)
	var bloom:=smoothstep(.06,.18,part)*(1.-smoothstep(.21,.49,part))
	hud.awakening=bloom
	camera.player_screen_offset=lerpf(3.,13.,lift)
	if not Settings.reduced_motion:
		camera.zoom=Vector2.ONE*(6.12+bloom*.48-.51*lift-1.62*pull)

func _unbeaten() -> bool:
	return (book.room == "shell" and not book.has("ram")) or (book.room == "warden" and not book.has("warden"))

func enter(id: String, entry := "") -> void:
	hero.reset_motion()
	lens.clear()
	if is_instance_valid(stage):
		remove_child(stage)
		stage.queue_free()
	book.visit(id, entry)
	var plan := Atlas.make(id)
	stage = Stage.new()
	add_child(stage)
	stage.smashed.connect(_on_smashed)
	stage.killed.connect(_on_killed)
	stage.build(plan, book)
	safe = stage.spawn_point(entry)
	entry_hold = 0
	if travelling and entry.begins_with("to_"):
		var arrival: Dictionary = plan.exits.get(entry.trim_prefix("to_"),{})
		entry_hold = int(arrival.get("side",0))
	hero.position = safe
	hero._spawn_point = safe
	hero.safety_timer = 0.68
	hero.travel_guard = book.has("alliance") or (book.has("echo") and hero.travel_guard)
	hero._facing = -1 if safe.x > plan.size.x * 0.72 else 1
	hero.velocity = Vector2.ZERO
	camera.limit_right = int(plan.size.x)
	camera.limit_bottom = int(plan.size.y)
	camera.zoom = Vector2.ONE * (1.89 if id in ["shell", "warden"] else 2.21)
	_snap()
	vista.place(plan, camera)
	hud.arrive(id, falling)
	hud.hearing.place(plan, stage.get_node("Surfaces"), not book.has("vision"))
	stage.populate(hero)
	if remains.get("room","")==id:
		# 换房后再来，只保留上一次确实落稳的空盔。
		_drop_helm(remains.point,remains.side)
		last_helm.rotation=remains.angle
		last_helm.linear_velocity=Vector2.ZERO
		last_helm.angular_velocity=0.
		last_helm.knocks=3
	hud.boss = stage.boss
	EventBus.player_moved_between_floors.emit(id)

func _snap() -> void:
	camera._snap_to_target()
	camera.reset_smoothing()
	camera.force_update_scroll()

func travel(id: String, entry := "") -> void:
	if travelling or dying or not Atlas.ROOMS.has(id):
		return
	travelling = true
	hero.safety_timer = 0.65
	hero._input_locked = true
	hero.velocity = Vector2.ZERO
	var out := create_tween()
	out.tween_property(hud.curtain, "modulate:a", 1.0, 0.21)
	await out.finished
	enter(id, entry)
	checkpoint()
	var fade := create_tween()
	fade.tween_property(hud.curtain, "modulate:a", 0.0, 0.33)
	await fade.finished
	travelling = false
	hero._input_locked = false

func _physics_process(delta: float) -> void:
	if travelling:
		return
	if dying:
		if hero.position.y>stage.plan.size.y+40:
			hero.position=safe
			hero.velocity=Vector2.ZERO
		if not hero._is_dead:
			_return_to_fire()
		return
	book.elapsed += delta
	if falling:
		if hero.is_on_floor():
			falling = false
			hero.opening_pose("well_impact")
			if not Settings.reduced_motion:
				var dolly:=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
				dolly.tween_property(camera,"zoom",Vector2.ONE*6.12,1.67)
			Art.sparks(self, hero.position+Vector2(0,11), Color("c0ae8d"), 18, 86)
			GameManager.play_sfx("boss_slam",-7.0,0.69)
			create_tween().tween_interval(0.49).finished.connect(_last_breath)
			camera.shake(4.3, 0.24)
		return
	if hero._input_locked:
		if hero.opening_cel=="well_wake":_wake_focus()
		return
	if Input.get_axis("move_left","move_right") * entry_hold < .35:
		entry_hold = 0
	for passage in stage.passages:
		if passage.side != entry_hold and passage.crossing(hero):
			travel(passage.destination, "to_" + book.room)
			return
	hero.position.x = clampf(hero.position.x, 8.0, stage.plan.size.x - 8)
	if hero.position.y > stage.plan.size.y + 40:
		hero.position = safe
		hero.velocity = Vector2.ZERO
	if hero.is_on_floor() and stage.safe_position(hero.position):
		safe = hero.position
	stage.hazards.step(delta, hero, safe)
	book.trail.explore(stage.plan,hero.position,not book.has("vision"))
	_discover_fire()
	heal_delay = maxf(0, heal_delay - delta)
	hud.refresh(stage.guidance(hero.position), stage.closest(hero))
	if save_delay > 0:
		save_delay = maxf(0.0, save_delay - delta)
		if save_delay <= 0.0:
			checkpoint()

func _discover_fire()->void:
	if hero._is_dead or not book.room in Journal.FIRES or book.knows_fire(book.room):return
	var hearth:=stage.get_node_or_null(book.room+"_fire")
	if not hearth:return
	var gap:Vector2=hero.position-hearth.position
	if absf(gap.x)>37 or absf(gap.y+13)>26:return
	if book.discover_fire(book.room):
		hearth.brazier.kindle()
		GameManager.play_sfx("first_light",-6.0,1.12)
		checkpoint()
		hud.tell("记住了这堆火　　"+Atlas.title(book.room),2.6)

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo() or travelling or dying or hud.opening:
		return
	if event.is_action_pressed("interact"):
		var site := stage.closest(hero)
		if site != null:
			activate(site.site)
			get_viewport().set_input_as_handled()
		elif not hero.is_on_floor():
			hud.tell("落地后按 K 互动",1.4)
	elif event is InputEventKey and Settings.keys.matches(event,"drink"):
		drink()
		get_viewport().set_input_as_handled()

func _on_killed(foe) -> void:
	book.note_kill(foe.id, foe.kind)
	var limbs := int(foe.drops.get("limbs", 0))
	var amount := int(foe.drops.get("coins", 0))
	var ore := int(foe.drops.get("ore", 0))
	book.coins += amount
	book.ore += ore
	if limbs > 0:
		EventBus.item_picked.emit("monster_limb", limbs)
	if foe.boss:
		for child in stage.get_children():
			if child.is_in_group("expedition_pulses"):
				child.queue_free()
		stage.renew()
		hero.heal_full()
		hud.tell("钟声停了    ·    升降机已开启" if foe.kind == "warden" else "白壳碎裂    ·    通往村庄的路已打开", 3.4)
		camera.shake(5, 0.32)
	else:
		var loot := "铜币  +%d" % amount
		if limbs > 0:
			loot += "      残肢  +%d" % limbs
		if ore > 0:
			loot += "      晶矿  +%d" % ore
		hud.tell(loot, 1.85)
	save_delay = 0.29

func _on_smashed(spec: Dictionary) -> void:
	book.set_mark(spec.id)
	match spec.kind:
		"vine":
			hud.tell("盘根已经断开")
			stage.renew()
		"ore":
			book.ore += 1
			hud.tell("晶矿  +1     ·     可在工坊锻造", 1.9)
		"spire":
			book.coins += 3
			hud.tell("石壳里藏着 3 枚铜币", 1.9)
	save_delay = 0.46

func activate(spec: Dictionary) -> void:
	match spec.kind:
		"exit":
			var lock := book.lock_reason(stage.plan.exits[spec.detail].rule)
			if lock.is_empty():
				travel(spec.detail, "to_" + book.room)
			else:
				hud.tell(lock)
			return
		"sword":
			EventBus.item_picked.emit("iron_sword", 1)
			hud.tell("旧剑入手    ·    J 挥剑，连续按可接三连击")
		"altar":
			if book.has("vision"):
				hud.tell("石眼的缝隙里传来第二道心跳。")
				return
			overlay.offer("vision")
			return
		"coins":
			book.coins += int(spec.detail)
			hud.tell("铜币  +" + spec.detail, 1.8)
		"tag", "fuse":
			hud.tell("获得  " + spec.detail)
		"tonic":
			if book.tonics >= Journal.MAX_TONICS:
				hud.tell("药瓶已经装满了。")
				return
			book.tonics += 1
			hud.tell("药剂  +1     ·     按 Q 恢复生命")
		_:
			story.open(spec)
			return
	book.set_mark(spec.id)
	stage.renew()
	Art.sparks(stage, spec.pos - Vector2(0, 16), Color("ffda8b"), 13, 101)
	if spec.kind!="sword":
		GameManager.play_sfx("pickup")
	checkpoint()

func drink() -> void:
	if hero._is_dead or heal_delay > 0.0:
		return
	if book.tonics <= 0:
		hud.tell("没有药剂，去守灯街的工坊补给。", 1.7)
	elif hero.hp == hero.MAX_HP:
		hud.tell("生命已满", 1.4)
	else:
		book.tonics -= 1
		hero.heal(3 if book.has("flask") else 2)
		heal_delay = 1.0
		Art.sparks(stage, hero.position, Color("99f2c7"), 16, 64)
		save_delay = 1.1

func checkpoint() -> void:
	save_delay = 0
	if not dying and not falling and not hud.opening and OS.get_environment("SYMBIONT_NO_AUTOSAVE") != "1":
		GameManager.autosave()

func _drop_helm(at:Vector2,side:int)->void:
	if is_instance_valid(last_helm) and last_helm.is_inside_tree():last_helm.queue_free()
	last_helm=Helm.new()
	last_helm.throw_from(stage.to_local(at),side)
	stage.add_child(last_helm)

func _on_death() -> void:
	if overlay.mode != "":overlay.close()
	dying=true
	remains.clear()
	if is_instance_valid(last_helm):last_helm.queue_free()
	book.deaths+=1
	hud.prompt.hide()
	hud.panel.hide()
	hud.message_time=0.
	if not Settings.reduced_motion:
		dying_zoom=create_tween().set_parallel()
		dying_zoom.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
		dying_zoom.tween_property(camera,"zoom",Vector2.ONE*4.64,1.52)
		dying_zoom.tween_property(camera,"player_screen_offset",14.,1.1)
	var fade:=create_tween()
	fade.tween_interval(hero.DEATH_ANIM_TIME-.57)
	fade.tween_property(hud.curtain,"modulate:a",1.,.51)

func _return_to_fire() -> void:
	if is_instance_valid(last_helm) and last_helm.touched and last_helm.linear_velocity.length()<5.:
		remains={"room":book.room,"point":last_helm.global_position,"angle":last_helm.rotation,"side":hero._facing}
	if dying_zoom and dying_zoom.is_valid():dying_zoom.kill()
	camera.player_screen_offset=24.
	hud.panel.show()
	dying = false
	if book.hearth.is_empty():
		enter(Atlas.START)
	else:
		enter(book.hearth, book.hearth + "_fire")
	var fade := create_tween()
	fade.tween_property(hud.curtain, "modulate:a", 0.0, 0.51)
	checkpoint()
