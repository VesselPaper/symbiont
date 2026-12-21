extends SceneTree
## 输入和空间检测使用真实物理帧，靶子只记录实际命中次数。
class Target extends StaticBody2D:
	var hits := 0
	var hit_material := "metal"
	var knockback_weight := 1.0

	func _init() -> void:
		collision_layer = 4
		collision_mask = 0
		add_to_group("damageable")
		var box := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(14,20)
		box.shape = shape
		add_child(box)

	func take_damage(_amount: int) -> void:
		hits += 1

var hero
var failed := false

func _initialize() -> void:
	OS.set_environment("SYMBIONT_NETWORK_OFF","1")
	call_deferred("_run")

func _wait(steps: int) -> void:
	for tick in range(steps):
		await physics_frame

func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)

func _run() -> void:
	var floor_body := StaticBody2D.new()
	var box := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(1800,40)
	box.shape = shape
	floor_body.add_child(box)
	floor_body.position.y = 20
	root.add_child(floor_body)
	var target := Target.new()
	root.add_child(target)
	target.position = Vector2(30,-10)
	hero = load("res://scenes/player/player.tscn").instantiate()
	hero.position = Vector2(0,-13)
	root.add_child(hero)
	await _wait(8)
	hero.has_weapon = true
	Input.action_press("move_down")
	Input.action_press("attack")
	await _wait(2)
	_check(target.hits==0,"地面出招起手不提前伤害")
	_check(hero._attack_anim_kind==hero.AttackAnimation.SIDE and not hero._pogo_active,"地面按 S 加攻击不会触发下劈")
	Input.action_release("attack")
	Input.action_release("move_down")
	await _wait(12)
	_check(target.hits==1 and hero.is_on_floor(),"地面 S 加攻击改为横斩命中一次且不反弹")
	target.position=Vector2(700,-10)
	for side in [-1,1]:
		hero.reset_motion()
		hero.position=Vector2(0,-13)
		hero._facing=side
		await _wait(3)
		var lofts:Array[Target]=[]
		for offset in [Vector2(0,-56),Vector2(42,-36),Vector2(-40,-34),Vector2(32,8)]:
			var dummy:=Target.new()
			root.add_child(dummy)
			dummy.position=hero.position+Vector2(side*offset.x,offset.y)
			lofts.append(dummy)
		Input.action_press("move_up")
		Input.action_press("attack")
		await _wait(2)
		Input.action_release("move_up")
		Input.action_release("attack")
		_check(hero._body.current_sheet()=="attack_crown" and not hero._aerial_swing,"地面 W 加攻击为驻足上劈")
		await _wait(14)
		_check(lofts[0].hits==1 and lofts[1].hits==1 and lofts[2].hits==0 and lofts[3].hits==0,"地面上劈只打正上方和前上方")
		_check(hero.is_on_floor() and hero._combo_window==0.0 and not hero._pogo_active,"上劈不离地也不占三连段数")
		for dummy in lofts: dummy.queue_free()
	hero.reset_motion()
	hero.position = Vector2(0,-154)
	await _wait(3)
	target.position = Vector2(3,-84)
	Input.action_press("attack")
	await _wait(2)
	_check(hero._attack_anim_kind==hero.AttackAnimation.SIDE and not hero._pogo_active,"空中只按攻击键不会触发下劈")
	_check(hero._body.current_sheet()=="attack_glide","空中横斩有独立的收腿帧")
	Input.action_release("attack")
	await _wait(14)
	_check(target.hits==1 and hero.velocity.y>0,"空中普通攻击不会击中脚下目标并弹起")
	hero.reset_motion()
	hero.position = Vector2(0,-154)
	await _wait(3)
	Input.action_press("move_down")
	Input.action_press("attack")
	await _wait(2)
	_check(hero._pogo_active,"空中按住 S 再按攻击才进入下劈")
	Input.action_release("attack")
	Input.action_release("move_down")
	await _wait(14)
	_check(target.hits==2 and hero.velocity.y<0,"空中下劈命中脚下目标后向上反弹")
	target.position.x = 600
	for facing in [-1,1]:
		hero.reset_motion()
		hero.position = Vector2(0,-248)
		hero._facing = facing
		await _wait(2)
		hero.velocity.y = -159
		var marks: Array[Target] = []
		for offset in [Vector2(0,-53),Vector2(41,-34),Vector2(-40,-36),Vector2(27,22)]:
			var post := Target.new()
			root.add_child(post)
			post.position = hero.position + Vector2(offset.x*facing,offset.y)
			marks.append(post)
		Input.action_press("move_up")
		Input.action_press("attack")
		await _wait(2)
		Input.action_release("attack")
		Input.action_release("move_up")
		_check(hero._attack_anim_kind==hero.AttackAnimation.OVERHEAD and hero._body.current_sheet()=="attack_high","W 加攻击播放空中上劈")
		await _wait(14)
		_check(marks[0].hits==1 and marks[1].hits==1,"正上和斜前上方各命中一次")
		_check(marks[2].hits==0 and marks[3].hits==0,"上劈不会打到背后或脚下的目标")
		_check(hero.velocity.y>=0 and hero._combo_window==0.0,"上劈不反弹，不推进地面连击")
		for post in marks:
			post.queue_free()
	hero.reset_motion()
	hero.position = Vector2(0,-224)
	await _wait(3)
	hero._attack_cooldown_timer = .086
	Input.action_press("move_up")
	Input.action_press("attack")
	await _wait(1)
	Input.action_release("attack")
	Input.action_release("move_up")
	await _wait(6)
	_check(hero._attack_anim_kind==hero.AttackAnimation.OVERHEAD,"缓存出手保留按下攻击时的 W 方向")
	hero.reset_motion()
	hero.position = Vector2(0,-36)
	hero.velocity.y = 260
	await _wait(2)
	_check(not hero.is_on_floor(),"提前输入跳跃时仍悬空")
	Input.action_press("jump")
	await _wait(1)
	Input.action_release("jump")
	await _wait(8)
	_check(hero.velocity.y < -320,"提前按跳在落地时生效")
	hero.reset_motion()
	hero.position = Vector2(0,-13)
	await _wait(5)
	Input.action_press("attack")
	await _wait(2)
	Input.action_release("attack")
	hero.take_damage(1)
	await _wait(3)
	_check(hero._attack_active_timer==0 and hero._body.current_sheet()=="hurt","受击立即终止出招")
	await _wait(35)
	Input.action_press("move_left")
	Input.action_press("attack")
	await _wait(2)
	Input.action_release("attack")
	Input.action_release("move_left")
	_check(hero._attack_dir==-1,"转身同帧出招使用新方向")
	await _wait(11)
	Input.action_press("attack")
	await _wait(1)
	Input.action_release("attack")
	await _wait(6)
	_check(hero._combo_step==1,"冷却末尾的轻点能接下一段")
	hero.reset_motion()
	_check(hero._combo_window==0 and hero.controls.strike==0 and not hero._pogo_active,"换房清理残留动作")
	print("[player_actions] ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)
