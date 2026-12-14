extends RefCounted
## 逻辑时间驱动姿势。命中停顿期间调用者冻结时间，不依赖渲染帧率。
const STARTUP := 0.05
const AIR_STARTUP := 0.033
const STRIKE := 3
const AIR_STRIKE := 2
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

static func contact_frame(age: float, total: float, active: float, air: bool, diving: bool, stopped: bool) -> int:
	if air:
		if stopped or diving and age >= AIR_STARTUP:
			return AIR_STRIKE
		if diving:
			return 0 if age < 0.012 else 1
		return clampi(3+floori((age-AIR_STARTUP)*3.0/(total-AIR_STARTUP)),3,5)
	if stopped:
		return STRIKE
	if age < STARTUP-0.00001:
		return clampi(floori(age*3/STARTUP),0,2)
	if age < active:
		return STRIKE
	var recovery := (age-active)/maxf(0.01,total-active)
	return 4 if recovery < 0.38 else 5 if recovery < 0.76 else 6
