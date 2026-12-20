extends RefCounted
## 物理帧按键队列。按下只入队一次，启动动作时消费，过期或换房直接清空。
const ATTACK_BUFFER := 0.145
var axis := 0.0
var strike := 0.0
var down := false
var up := false
var jump := 0.0
var held := false

func clear() -> void:
	axis = 0.0
	jump = 0.0
	strike = 0.0
	down = false
	up = false
	held = Input.is_action_pressed("attack")

func sample(dt: float, allow_attack: bool, jump_window: float) -> void:
	axis = Input.get_axis("move_left","move_right")
	jump = maxf(0,jump-dt)
	strike = maxf(0,strike-dt)
	if Input.is_action_just_pressed("jump"):
		jump = jump_window
	var pressed := Input.is_action_pressed("attack")
	if allow_attack and not held and (pressed or Input.is_action_just_pressed("attack")):
		strike = ATTACK_BUFFER
		# 方向随按下的那一帧锁存。双向冲突时回到普通攻击。
		var direction := Input.get_axis("move_up","move_down")
		down = direction > .25
		up = direction < -.25
	held = pressed

func horizontal(speed: float, grounded: bool, dt: float, limit: float) -> float:
	# 转身比起步快。空中允许修正，但松开按键仍保留惯性。
	if is_zero_approx(axis):
		return move_toward(speed,0,(1680 if grounded else 375)*dt)
	var accel := 1680.0 if grounded else 1480.0
	if axis*speed < 0:
		accel = 2980 if grounded else 2050
	return move_toward(speed,axis*limit,accel*dt)
