extends RefCounted
## 双节骨链在模型空间求解。所有旋转绕髋、肩、颈发生，轮廓不随动作整体缩放。
const Poses = preload("res://scripts/player/poses.gd")
const MODEL_MULT := 1.5
const SCALE := (38.0 * MODEL_MULT) / 270.0
const FOOT := 125.0
const OFFSET := Vector2(0,13.0-FOOT*SCALE)
const THIGH := 39.0
const UPPER_ARM := 35.0
const SEGMENTS := 6
const HEM := [0.0,0.09,0.14,0.16,0.18,0.33,0.39,0.44,0.68,0.74,0.78,0.86,0.9,1.0]
const TEARS := [1.0,0.94,0.93,0.80,0.91,0.92,0.72,0.99,1.0,0.87,0.91,0.97,0.84,0.96]

class Chain:
	var base := Vector2.ZERO
	var hinge := Vector2.ZERO
	var end := Vector2.ZERO
	var length: float
	func _init(segment: float) -> void:
		length = segment
	func solve(start: Vector2, target: Vector2, bend: float) -> void:
		base = start
		var span := (target-start).limit_length(2*length-0.001)
		if span.length_squared() < 0.001:
			span = Vector2(0,0.04)
		end = base + span
		var height := sqrt(maxf(0.0,length*length-span.length_squared()*0.25))
		hinge = base + span*0.5 + span.normalized().orthogonal() * height * bend

var front_leg := Chain.new(THIGH)
var back_leg := Chain.new(THIGH)
var front_arm := Chain.new(UPPER_ARM)
var back_arm := Chain.new(UPPER_ARM)
var pelvis := Vector2.ZERO
var neck := Vector2.ZERO
var head_angle := 0.0
var tilt := 0.0
var gait := 0.0
var age := 0.0
var clock := 0.0
var clip := ""
var weight := 0.0
var strike := 0.0
var forward := Vector2.ZERO
var heel := Vector2.ZERO
var wind := 0.0
var tail: Array[float] = []
var tension: Array[float] = []
var spine := PackedVector2Array()
var opening := PackedVector2Array()

func _init() -> void:
	for i in range(SEGMENTS):
		tail.append(0.0)
		tension.append(0.0)
	reset()

func reset() -> void:
	gait = 0
	clock = 0
	clip = ""
	wind = 0
	tail.fill(0.0)
	tension.fill(0.0)
	sample("idle",0.0,Vector2.ZERO,0.0)

func sample(action: String, phase: float, velocity: Vector2, dt: float) -> void:
	age = age+dt if clip == action else 0.0
	clock += dt
	clip = action
	strike = phase
	var frame: Array = Poses.STAND.duplicate()
	var breath := sin(clock*3.1)
	frame[1] = 2.0+breath*1.9
	frame[3] = breath*0.6
	var speed := clampf(absf(velocity.x)/250.0,0,1)
	weight = 0.0
	if clip in ["walk","run"]:
		gait = fposmod(gait+dt*lerpf(0.98,2.36,speed),1.0)
		frame = Poses.between(Poses.TROT,gait*8)
		var stride := 0.39+speed*0.61
		for i in Poses.STAND.size():
			frame[i] = lerpf(Poses.STAND[i],frame[i],stride)
	elif clip == "jump_land":
		frame = Poses.between(Poses.LAND,phase*3.0)
	elif clip.begins_with("jump_"):
		frame = Poses.between(Poses.LEAP,3.0+velocity.y/188.0)
	elif clip == "rest":
		frame = Poses.LAND[1]
	elif clip == "hurt":
		frame = Poses.between(Poses.HURT,phase*3.0)
	elif clip == "dash":
		frame = [17,21,29,13, 29,121,-46,113, -16,31,-59,22, 1.22]
	elif Poses.STRIKES.has(clip):
		frame = Poses.between(Poses.STRIKES[clip],phase)
		weight = smoothstep(0,1,phase)*(1.0-smoothstep(Poses.STRIKES[clip].size()-2,Poses.STRIKES[clip].size()-1,phase))
	var lean: float = frame[0]
	var crouch: float = frame[1]
	tilt = deg_to_rad(frame[2])
	head_angle = deg_to_rad(frame[3])
	forward = Vector2(frame[4],frame[5])
	heel = Vector2(frame[6],frame[7])
	var hand := Vector2(frame[8],frame[9])
	var free := Vector2(frame[10],frame[11])
	var lift: float = frame[12]

	# 支撑腿需要加长时让髋部随之下沉，避免拉长腿或让脚离地。
	pelvis = Vector2(lean,49+crouch)
	for foot in [forward-Vector2(9,0),heel+Vector2(10,0)]:
		var dx: float = foot.x-pelvis.x
		var limit := sqrt(maxf(0,4*THIGH*THIGH-dx*dx-1.0))
		pelvis.y = maxf(pelvis.y,foot.y-limit)
	var top := pelvis+Vector2(0,-73).rotated(tilt)
	neck = top
	front_leg.solve(pelvis+Vector2(9,0),forward,1)
	back_leg.solve(pelvis-Vector2(10,0),heel,1)
	var shoulder := neck+Vector2(13,19)
	hand += neck+Vector2(0,23)
	front_arm.solve(shoulder,hand,-1)
	back_arm.solve(neck+Vector2(-17,18),free+neck+Vector2(0,23),1)
	_drape(clampf(lift,0,1.24),dt)

func _drape(target: float, dt: float) -> void:
	# 领口先动，下摆逐节跟随。角速度限幅，阻尼项抑制急停反振。
	var step := minf(dt,1.0/30.0)
	# 抡身时肩线带起布料上沿，衣角继续受阻尼控制。
	var pull := clampf((pelvis.y-54.0)/30.0,0,1)*0.32 + weight*0.16
	wind = lerpf(wind,target,1-exp(-19*step))
	spine.clear()
	opening.clear()
	var back := neck+Vector2(-32,12)
	var front := neck+Vector2(26,13)
	spine.append(back)
	opening.append(front)
	for i in SEGMENTS:
		var amount := (i+1.0)/SEGMENTS
		var goal := wind+pull*(1-amount)+amount*(0.018+wind*0.07)*sin(clock*7.2-i*0.86)
		if i>0:
			goal = lerpf(goal,tail[i-1],0.53)
		var stiffness := 33.0-amount*15
		tension[i] = (tension[i]+(goal-tail[i])*stiffness*stiffness*step)/(1+2*stiffness*step+stiffness*stiffness*step*step)
		tail[i] = clampf(tail[i]+tension[i]*step,-0.055,1.34)
		back += Vector2(-7.6,18.8).rotated(tail[i]*0.99+pull*(1.0-amount)*0.59)
		front += Vector2(-2.25,18.8).rotated(tail[i]*0.93+pull*(1.0-amount)*0.50)
		spine.append(Vector2(back.x,minf(back.y,FOOT-8)))
		opening.append(Vector2(front.x,minf(front.y,FOOT-8)))

func fabric(u: float, v: float) -> Vector2:
	var h := clampf(v,0,1)*SEGMENTS
	var i := mini(floori(h),SEGMENTS-1)
	var a := spine[i].lerp(spine[i+1],h-i)
	var b := opening[i].lerp(opening[i+1],h-i)
	return a.lerp(b,u)
