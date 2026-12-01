extends SceneTree

const PLAYER_SCENE := "res://scenes/player/player.tscn"

var _failed := false

func _initialize() -> void:
	_run()

func _run() -> void:
	await process_frame
	var world := Node2D.new()
	root.add_child(world)

	var spring: Node2D = load("res://scenes/entities/spring.tscn").instantiate()
	spring.position = Vector2(0, 300)
	world.add_child(spring)
	var p1: CharacterBody2D = load(PLAYER_SCENE).instantiate()
	world.add_child(p1)
	p1.global_position = spring.global_position + Vector2(0, -37)
	await _wait(0.3)
	_check(float(p1.get("_jump_boost")) > 1.3, "spring boost not applied")
	Input.action_press("jump")
	await _wait(0.1)
	Input.action_release("jump")
	_check(p1.velocity.y < -600.0, "spring jump not boosted: %.1f" % p1.velocity.y)
	p1.queue_free()
	spring.queue_free()
	await _wait(0.1)

	var ladder: Node2D = load("res://scenes/entities/ladder.tscn").instantiate()
	ladder.position = Vector2(600, 500)
	world.add_child(ladder)
	var p2: CharacterBody2D = load(PLAYER_SCENE).instantiate()
	world.add_child(p2)
	p2.global_position = ladder.global_position + Vector2(0, -80)
	await _wait(0.3)
	_check(p2.get("_ladder") != null, "ladder not entered")
	var y0: float = p2.global_position.y
	Input.action_press("move_up")
	await _wait(0.2)
	Input.action_release("move_up")
	_check(p2.global_position.y < y0 - 5.0, "ladder climb failed")
	Input.action_press("jump")
	await _wait(0.1)
	Input.action_release("jump")
	_check(p2.get("_ladder") == null, "ladder not left on jump")
	_check(p2.velocity.y < -300.0, "ladder jump failed: %.1f" % p2.velocity.y)
	p2.call("enter_ladder", ladder)
	p2.call("exit_ladder", true)
	var top_y := ladder.global_position.y - float(ladder.get("ladder_height")) - 14.0
	_check(absf(p2.global_position.y - top_y) < 1.0, "ladder exit position failed")

	var torch: Node2D = load("res://scenes/entities/torch.tscn").instantiate()
	torch.position = Vector2(-600, 600)
	world.add_child(torch)
	var slime: CharacterBody2D = load("res://scenes/entities/slime.tscn").instantiate()
	world.add_child(slime)
	slime.global_position = torch.global_position + Vector2(0, -50)
	var hp0: int = int(slime.get("hp"))
	await _wait(0.3)
	_check(int(slime.get("hp")) < hp0, "torch did not damage enemy: %d" % int(slime.get("hp")))

	var mp1: AnimatableBody2D = load("res://scenes/entities/moving_platform.tscn").instantiate()
	mp1.position = Vector2(-400, 200)
	mp1.set("axis", 0)
	mp1.set("move_distance", 40.0)
	mp1.set("move_speed", 4.0)
	world.add_child(mp1)
	var mp2: AnimatableBody2D = load("res://scenes/entities/moving_platform.tscn").instantiate()
	mp2.position = Vector2(-200, 200)
	mp2.set("axis", 1)
	mp2.set("move_distance", 40.0)
	mp2.set("move_speed", 4.0)
	mp2.set("direction", -1)
	world.add_child(mp2)
	var m1: Vector2 = mp1.position
	var m2: Vector2 = mp2.position
	await _wait(0.3)
	_check(absf(mp1.position.x - m1.x) > 1.0 and absf(mp1.position.y - m1.y) < 0.01, "horizontal platform axis failed")
	_check(absf(mp2.position.y - m2.y) > 1.0 and absf(mp2.position.x - m2.x) < 0.01, "vertical platform axis failed")

	if _failed:
		push_error("[mechanics_smoke] FAIL")
	else:
		print("[mechanics_smoke] PASS")
	quit()

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _check(ok: bool, msg: String) -> void:
	if not ok:
		_failed = true
		push_error("[mechanics_smoke] " + msg)
