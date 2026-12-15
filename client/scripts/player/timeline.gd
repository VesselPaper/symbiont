extends RefCounted
## 逻辑时间驱动姿势。命中停顿期间调用者冻结时间，不依赖渲染帧率。
const STARTUP := 0.066
const AIR_STARTUP := 0.033
const STRIKE := 3.0
const AIR_STRIKE := 2.0
const LAND := 0.155
const TAKEOFF := 0.104
var airborne := 0.0
var landing := 0.0
var running := false
var was_flying := false

func reset() -> void:
	airborne = 0.0
	landing = 0.0
	running = false
	was_flying = false

func travel(ground: bool, speed: Vector2, dt: float, threshold: float) -> String:
	if not ground:
		was_flying = true
		landing = 0
		airborne += dt
		if speed.y < -180:
			return "jump_start" if airborne <= TAKEOFF else "jump_rise"
		if absf(speed.y) <= 180:
			return "jump_apex"
		return "jump_fall"
	if was_flying:
		landing = LAND
	was_flying = false
	airborne = 0.0
	landing = maxf(0.0,landing-dt)
	var vx := absf(speed.x)
	running = vx > (threshold-20 if running else threshold)
	if landing > (0.09 if vx > 40 else 0.0):
		return "jump_land"
	return "run" if running else "walk" if vx>12 else "idle"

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
