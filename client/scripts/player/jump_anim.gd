extends RefCounted
## 跳跃五段动画的状态机。它只读物理结果（是否在地面、竖直速度、是否撞顶）决定播哪一段，
## 不写速度，也不决定跳多高；起跳段/最高点段/落地段是一次性段，上升段/下落段循环。
## 状态：GROUND 地面；START 起跳；RISE 上升；APEX 最高点；FALL 下落；LAND 落地缓冲。

enum Phase { GROUND, START, RISE, APEX, FALL, LAND }

const CLIP := ["", "jump_start", "jump_rise", "jump_apex", "jump_fall", "jump_land"]
## 循环段的序列长度（和 catalog 里 jump_rise / jump_fall 的帧数一致），
## rise_fps / fall_fps 按每秒换几帧折算，不能直接拿整段周期当帧率。
const RISE_FRAMES := 3
const FALL_FRAMES := 9
const WINDUP := 4  # 首次下落张开衣摆，稳态时只循环后面的风动帧

var phase: int = Phase.GROUND
var time := 0.0                # 当前段已走的秒数；循环段按倍率累计
var apex_used := false         # 这次腾空已经进过最高点段，只进一次
var _start_pending := false    # 起跳段刚进入的那一帧先停在第一帧，下一帧才开始计时

# 段时长和循环帧率，由 player.gd 的导出参数在启动时写进来
var start_time := 0.08
var apex_time := 0.10
var land_time := 0.13
var rise_fps := 12.0
var fall_fps := 10.0
var apex_threshold := 80.0
var max_rise_speed := 619.0
var max_speed_scale := 1.0
var min_speed_scale := 1.0

func clip() -> String:
	return CLIP[phase]

func active() -> bool:
	return phase != Phase.GROUND

func reset() -> void:
	phase = Phase.GROUND
	time = 0.0
	apex_used = false
	_start_pending = false

## 起跳的瞬间（地面跳、土狼跳、二段跳）调用：立刻从起跳段第一帧开始，不等物理。
func begin_jump() -> void:
	phase = Phase.START
	time = 0.0
	apex_used = false
	_start_pending = true

## 动画在整段里的进度 0..1。一次性段按自身时长归一；循环段按已累计时间取小数。
func phase01() -> float:
	match phase:
		Phase.START:
			return clampf(time / start_time, 0.0, 0.9999)
		Phase.APEX:
			return clampf(time / apex_time, 0.0, 0.9999)
		Phase.LAND:
			return clampf(time / land_time, 0.0, 0.9999)
		Phase.RISE:
			return minf(time * rise_fps / RISE_FRAMES, 0.9999)
		Phase.FALL:
			var f := time * fall_fps
			if f>=FALL_FRAMES:
				f = WINDUP+fposmod(f-WINDUP,FALL_FRAMES-WINDUP)
			return f/FALL_FRAMES
	return 0.0

func _enter(next: int) -> void:
	phase = next
	time = 0.0
	if next == Phase.APEX:
		apex_used = true

## 每物理帧推进。grounded 是这一帧移动后的落地判定，vy 是移动后的竖直速度（下为正）。
func update(delta: float, grounded: bool, vy: float, ceiling: bool, moving: bool) -> void:
	match phase:
		Phase.GROUND:
			# 走出平台边缘：没有起跳和最高点，直接下落
			if not grounded:
				_enter(Phase.FALL)
		Phase.START:
			# 起跳段一次性播放；按下时速度已经由 player 给过了
			if grounded:
				_enter(Phase.LAND)
			elif ceiling:
				_enter(Phase.FALL)
			elif _start_pending:
				_start_pending = false
			else:
				time += delta
				if time >= start_time:
					_pick_flight(vy)
		Phase.RISE:
			if grounded:
				_enter(Phase.LAND)
			elif ceiling or vy > apex_threshold:
				# 撞顶或已经开始下落：不再播上升
				_enter(Phase.FALL)
			elif absf(vy) <= apex_threshold and not apex_used:
				_enter(Phase.APEX)
			else:
				time += delta * _rise_scale(vy)
		Phase.APEX:
			if grounded:
				_enter(Phase.LAND)
			else:
				time += delta
				if time >= apex_time:
					# 到点就按此刻的竖直速度走：开始落了去下落段，仍向上就回上升段
					if vy > 0.0:
						_enter(Phase.FALL)
					elif vy < -apex_threshold:
						_enter(Phase.RISE)
					# 速度还在阈值内：停在最后一帧，等重力把角色带向下一次判定
		Phase.FALL:
			if grounded:
				_enter(Phase.LAND)
			elif vy < -apex_threshold:
				# 被下劈反弹等外力重新向上推：回上升段
				_enter(Phase.RISE)
			else:
				time += delta * _fall_scale(vy)
		Phase.LAND:
			if not grounded:
				_enter(Phase.FALL)
			elif moving:
				# 落地缓冲不锁操作：玩家一推方向立刻让位给走跑
				_enter(Phase.GROUND)
			else:
				time += delta
				if time >= land_time:
					_enter(Phase.GROUND)

func _pick_flight(vy: float) -> void:
	if vy > apex_threshold:
		_enter(Phase.FALL)
	elif vy < -apex_threshold:
		_enter(Phase.RISE)
	elif not apex_used:
		_enter(Phase.APEX)
	else:
		_enter(Phase.FALL)

func _rise_scale(vy: float) -> float:
	var t := clampf((absf(vy) - apex_threshold) / maxf(1.0, max_rise_speed - apex_threshold), 0.0, 1.0)
	return lerpf(min_speed_scale, max_speed_scale, t)

func _fall_scale(vy: float) -> float:
	var t := clampf((vy - apex_threshold) / maxf(1.0, max_rise_speed - apex_threshold), 0.0, 1.0)
	return lerpf(min_speed_scale, max_speed_scale, t)
