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
	_check(target.hits==0,"下劈起手不提前伤害")
	Input.action_release("attack")
	Input.action_release("move_down")
	await _wait(12)
	_check(target.hits==1 and hero.is_on_floor(),"地面下劈命中一次且不反弹")
	hero.reset_motion()
	hero.position = Vector2(0,-154)
	await _wait(3)
	target.position = Vector2(3,-84)
	Input.action_press("attack")
	await _wait(2)
	Input.action_release("attack")
	await _wait(14)
	_check(target.hits==2 and hero.velocity.y<0,"空中下劈命中脚下目标后向上反弹")
	target.position.x = 600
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
