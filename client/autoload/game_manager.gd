extends Node
## 全局游戏状态机（GameManager，autoload 单例）
##
## 负责：全局状态流转（BOOT → MAIN_MENU → PLAYING → ENDING）、
## 献祭计数、当前楼层、阵营路线（faction）等元进度。
## 详细状态机与结局结算见 docs/design/GDD.md。

enum GameState { BOOT, MAIN_MENU, PLAYING, PAUSED, ENDING, GAME_OVER }

var state: GameState = GameState.BOOT
var sacrifice_count: int = 0          # 献祭次数（结局结算依据，见 GDD）
var monster_limb_count: int = 0       # 怪物肢体持有数（拾取记账、献祭消耗，见 M1-04）
var current_floor: String = "floor_1"
var _autosave_delay := 0.0
## 本次游玩写哪个槽：新游戏挑空槽，继续沿用读到的那个
var active_slot := 0
var has_weapon: bool = false          # 跨层/复活保留铁剑；不能只存在 Player 实例里
var has_steam_boots: bool = false     # 蒸汽靴（二段跳）；宝箱开启后跨层/复活保留
var faction: String = ""              # "" / "heretic" / "engineer"（第二层抉择）
var flags: Dictionary = {}            # 通用剧情旗标（flag_<名称> = true）
## 章节选择重进某层时为 true：不写主存档，避免覆盖原进度
var replay_mode: bool = false
## 每层入口快照（章节选择用）：floor_id -> {"progress": {...}, "player": {...}}
var floor_checkpoints: Dictionary = {}

# ---- 节奏埋点（组长需要知道每层实际玩多久，才能在"20 分钟"上做校准）----
## 上一次进入某层的时间戳（毫秒）；换层时把上一层用时写进日志。
var _pacing_mark_ms: int = 0
var _pacing_floor: String = ""
## 已结束楼层的用时（秒），floor_id → seconds；测试和结算都能读
var floor_seconds: Dictionary = {}

## 进入某层时调用（每个关卡 _ready 里一次）。会先把上一层用时落日志再重新计时。
func mark_floor_start(floor_id: String) -> void:
	# 进层排队一次自动存档：玩家不需要记得手动存，退出重进能回到本层开头。
	# 序章是过场，不存——否则"继续"又把人送回虚空。
	if floor_id != "prologue" and OS.get_environment("SYMBIONT_NO_AUTOSAVE") != "1":
		_autosave_delay = 0.8
	var now := Time.get_ticks_msec()
	if _pacing_floor != "" and _pacing_mark_ms > 0:
		var seconds := float(now - _pacing_mark_ms) / 1000.0
		floor_seconds[_pacing_floor] = seconds
		EventBus.log_event("floor_time", {"floor": _pacing_floor, "seconds": seconds})
		if DisplayServer.get_name() != "headless":
			print("[pacing] %s 用时 %.1f 秒（%.1f 分钟）" % [_pacing_floor, seconds, seconds / 60.0])
	_pacing_floor = floor_id
	_pacing_mark_ms = now
	_record_floor_checkpoint(floor_id)

## 当前所在层的已用秒数（HUD / 结算可用）
func current_floor_seconds() -> float:
	if _pacing_mark_ms <= 0:
		return 0.0
	return float(Time.get_ticks_msec() - _pacing_mark_ms) / 1000.0

func _process(delta: float) -> void:
	if _autosave_delay > 0.0:
		_autosave_delay = maxf(_autosave_delay - delta, 0.0)
		if _autosave_delay <= 0.0:
			autosave()

## 自动存档：只在关卡里、玩家已存在时写本地 + 推云端
## 无头回归会设 SYMBIONT_NO_AUTOSAVE=1 关掉，避免测试互相覆盖存档
func autosave() -> void:
	if state != GameState.PLAYING or replay_mode:
		return
	if get_tree().get_first_node_in_group("player") == null:
		return
	SaveSystem.save(active_slot)

func _ready() -> void:
	state = GameState.MAIN_MENU
	# M4-05：音频总监挂在 GameManager 下，不新增 autoload，避免打乱单例顺序。
	# 无头回归不创建（AudioServer 是 dummy，退出时会留下资源占用报告）。
	if DisplayServer.get_name() != "headless" and OS.get_environment("SYMBIONT_NO_AUDIO") != "1":
		var audio_scene := load("res://scenes/audio/audio_director.tscn") as PackedScene
		if audio_scene != null:
			var audio := audio_scene.instantiate()
			audio.name = "AudioDirector"
			add_child(audio)
	# M1-04：肢体拾取物广播 item_picked 时统一记账；只认 monster_limb，避免误加其它物品
	EventBus.item_picked.connect(_on_item_picked)

## 拾取事件记账：只有怪物肢体才累加计数（其它物品由各自系统处理）
func _on_item_picked(item_id: String, count: int) -> void:
	if item_id == "monster_limb":
		add_monster_limb(count)

## 业务脚本统一通过 GameManager 播一次性音效；AudioDirector 不在就不响，不阻断逻辑。
## volume_db 是相对基准的增减，pitch 用于同一种脚步/受击声的细微变化。
func play_sfx(sfx_name: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var audio := get_node_or_null("AudioDirector")
	if audio != null and audio.has_method("play_sfx"):
		audio.call("play_sfx", sfx_name, volume_db, pitch)

## 增加肢体持有数（n 为拾取数量，通常为 1）
func add_monster_limb(n: int) -> void:
	monster_limb_count += n

## 尝试消耗一个肢体（祭坛献祭用）：有肢体才 -1 并返回 true，没有返回 false
func try_consume_monster_limb() -> bool:
	if monster_limb_count <= 0:
		return false
	monster_limb_count -= 1
	return true

func start_new_game() -> void:
	sacrifice_count = 0
	monster_limb_count = 0
	current_floor = "floor_1"
	has_weapon = false
	has_steam_boots = false
	faction = ""
	flags.clear()
	floor_checkpoints.clear()
	replay_mode = false
	_change_state(GameState.PLAYING)

func record_sacrifice(sacrifice_id: String = "generic") -> void:
	sacrifice_count += 1
	EventBus.sacrifice_done.emit(sacrifice_id, sacrifice_count)
	EventBus.log_event("sacrifice", {"id": sacrifice_id, "total": sacrifice_count})

func set_flag(flag_name: String) -> void:
	flags[flag_name] = true
	EventBus.log_event("flag_set", {"flag": flag_name})

func has_flag(flag_name: String) -> bool:
	return flags.get(flag_name, false)

func _change_state(next: GameState) -> void:
	if state == next:
		return
	state = next
	EventBus.log_event("game_state", {"state": GameState.keys()[state]})

func _floor_key(floor_id: String) -> String:
	match floor_id:
		"floor1", "floor_1":
			return "floor_1"
		"floor2", "floor_2":
			return "floor_2"
		"floor3", "floor_3":
			return "floor_3"
	return floor_id

func _progress_dict() -> Dictionary:
	return {
		"sacrifice_count": sacrifice_count,
		"monster_limb_count": monster_limb_count,
		"current_floor": current_floor,
		"has_weapon": has_weapon,
		"has_steam_boots": has_steam_boots,
		"faction": faction,
		"flags": flags.duplicate(true),
	}

## 进入新一层时调用：记下这一层的入口快照（进度 + 玩家位置），供章节选择回跳。
func _record_floor_checkpoint(floor_id: String) -> void:
	var key := _floor_key(floor_id)
	if not ["floor_1", "floor_2", "floor_3"].has(key):
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var player_data: Dictionary = {}
	if player != null:
		player_data = {
			"position": [player.global_position.x, player.global_position.y],
			"hp": int(player.get("hp")),
			"has_weapon": bool(player.get("has_weapon")),
			"has_steam_boots": bool(player.get("has_steam_boots")),
		}
	var snapshot := _progress_dict()
	snapshot["current_floor"] = key
	floor_checkpoints[key] = {"progress": snapshot, "player": player_data}

## 章节选择用：把某一层的快照恢复进当前 GameManager，并返回该层的玩家数据。
## 返回空字典表示这一层没有快照（旧存档），调用方按层入口重新开始。
func restore_floor_checkpoint(floor_id: String) -> Dictionary:
	var key := _floor_key(floor_id)
	var raw = floor_checkpoints.get(key, {})
	if not (raw is Dictionary):
		return {}
	var checkpoint: Dictionary = raw
	var progress = checkpoint.get("progress", {})
	if progress is Dictionary and not progress.is_empty():
		var data: Dictionary = progress
		sacrifice_count = int(data.get("sacrifice_count", sacrifice_count))
		monster_limb_count = int(data.get("monster_limb_count", monster_limb_count))
		has_weapon = bool(data.get("has_weapon", has_weapon))
		has_steam_boots = bool(data.get("has_steam_boots", has_steam_boots))
		faction = str(data.get("faction", faction))
		var saved_flags = data.get("flags", {})
		if saved_flags is Dictionary:
			flags = saved_flags.duplicate(true)
	current_floor = key
	var player_data = checkpoint.get("player", {})
	if player_data is Dictionary:
		return player_data.duplicate(true)
	return {}

# ---- 序列化（SaveSystem 调用） ----
func to_dict() -> Dictionary:
	var data := _progress_dict()
	data["floor_checkpoints"] = floor_checkpoints.duplicate(true)
	return data

func from_dict(data: Dictionary) -> void:
	sacrifice_count = int(data.get("sacrifice_count", 0))
	monster_limb_count = int(data.get("monster_limb_count", 0))
	current_floor = str(data.get("current_floor", "floor_1"))
	has_weapon = bool(data.get("has_weapon", false))
	has_steam_boots = bool(data.get("has_steam_boots", false))
	faction = str(data.get("faction", ""))
	flags = data.get("flags", {})
	var saved_checkpoints = data.get("floor_checkpoints", {})
	if saved_checkpoints is Dictionary:
		floor_checkpoints = saved_checkpoints.duplicate(true)
	else:
		floor_checkpoints = {}
