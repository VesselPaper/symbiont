extends RefCounted
## 地面移动的姿势选择，以及攻击用的时间刻度。跳跃姿势不在这里：它由 jump_anim.gd
## 按竖直速度的实时状态机给出，不用计时器猜角色在空中哪一段。
const STARTUP := 0.066
const AIR_STARTUP := 0.033
const STRIKE := 3.0
const AIR_STRIKE := 2.0
var running := false

func reset() -> void:
	running = false

## 只负责脚下的三态：待机、行走、奔跑。空中返回空串，交给 jump_anim 的状态机。
func travel(ground: bool, speed: Vector2, _dt: float, threshold: float) -> String:
	if not ground:
		running = false
		return ""
	var vx := absf(speed.x)
	running = vx > (threshold - 20 if running else threshold)
	return "run" if running else "walk" if vx > 12 else "idle"

static func strike_phase(age: float, total: float, active: float, air: bool, diving: bool, stopped: bool) -> float:
	if air:
		if stopped:
			return AIR_STRIKE
		if diving:
			return minf(AIR_STRIKE,age*AIR_STRIKE/AIR_STARTUP)
		return lerpf(AIR_STRIKE,5,clampf((age-AIR_STARTUP)/(total-AIR_STARTUP),0,1))
	if stopped:
		return STRIKE
	if age < STARTUP:
		var u := age/STARTUP
		return u*2.5 if u<0.8 else 2.0+(u-0.8)*5.0
	if age < active:
		return STRIKE+0.85*ease((age-STARTUP)/(active-STARTUP),0.66)
	return lerpf(3.85,6.0,smoothstep(active,total,age))
