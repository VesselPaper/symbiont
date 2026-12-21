extends Node
## 音频总监（M4-05 / M4-10 / M4-14）
##
## 不作为 autoload 新增，避免打乱现有六个单例；由 GameManager 在 _ready 里实例化。
## BGM 按“游戏状态 + 当前场景”轮询切换，SFX 用播放器池轮换，环境音单独一层。
## 采样和分轨配方见 tools/audio。音效在第一次出招前预热。
## 火堆留一条独立的发声通道，避免键盘连续操作抢走尾音。

const BGM_DIR := "res://assets/audio/"
const Atlas = preload("res://scripts/expedition/atlas.gd")
const BGM_TRACKS := {
	"menu": "bgm_menu.wav",
	"tutorial": "bgm_tutorial.wav",
	"floor1": "bgm_floor1.wav",
	"floor2": "bgm_floor2.wav",
	"floor3": "bgm_floor3.wav",
	"combat": "bgm_combat.wav",
	"warden": "bgm_warden.wav",
	"ending": "bgm_ending.wav",
}
## 一次性音乐层：不循环，叠在 BGM 上，播完把 BGM 抬回来。
const MUSIC_TRACKS := {
	"transition": "music_transition.wav",
	"sacrifice": "music_sacrifice.wav",
	"death": "music_death.wav",
}
const AMB_TRACKS := {
	"pit": "amb_pit.wav", "pump": "amb_pump.wav", "quiet": "amb_quiet.wav",
	"bridge": "amb_bridge.wav", "chapel": "amb_chapel.wav", "smithy": "amb_smithy.wav",
	"menu": "amb_menu.wav",
	"pool": "amb_pool.wav",
	"coals": "amb_coals.wav",
	"tutorial": "amb_floor1.wav",
	"floor1": "amb_floor1.wav",
	"floor2": "amb_floor2.wav",
	"floor3": "amb_floor3.wav",
}
const SFX_NAMES := [
	"crown", "air_tell", "slime_takeoff", "hurt_heavy", "ink", "pin", "unfold",
	"water_fall", "valve_in", "valve_out", "tread_wood1", "tread_wood2",
	"tread_wet1", "tread_wet2", "tread_crystal1", "tread_crystal2", "tread_iron1", "tread_iron2",
	"altar", "bell", "bind_start", "boots_pickup", "boss_break", "boss_charge", "boss_down",
	"boss_hit", "boss_roar", "boss_slam", "burrow", "carapace", "chain", "checkpoint",
	"chest_open", "cloth", "coins", "crumble", "dash", "death", "dialogue",
	"double_jump", "drum", "echo_answer", "ending", "enemy_die", "enemy_hit", "eye_opens",
	"finisher", "first_light", "furnace", "gate", "heal", "heart_opens", "heartbeat",
	"helm", "hit", "hit_flesh", "hit_metal", "hit_wood", "hurt", "inhale",
	"jump", "land", "last_beat", "leap", "limb_pickup", "paper", "parry",
	"pause", "pick_cut", "pick_raise", "pickup", "plunge", "pogo", "relic_pickup",
	"rising_cut", "root_binds", "sacrifice", "shockwave", "slime_voice", "spore_charge", "spore_fire",
	"spore_voice", "steam", "steam_bind", "step", "step2", "step3", "step4",
	"swing", "syllable", "thrust", "transition", "true_he", "ui", "ui_hover",
	"voice_engineer", "voice_keeper", "voice_murmur", "voice_priest", "voice_whisper", "weapon_pickup", "whisper",
	"wing_dive", "wings",
]
## 同一音效连续触发时给一点随机音高，避免“电子音复读机”。
const PITCH_RANGE := {
	"hit": 0.08, "swing": 0.06, "step": 0.10, "enemy_hit": 0.10,
	"enemy_die": 0.08, "hurt": 0.06, "ui_hover": 0.04,
	"voice_murmur": 0.03, "slime_voice": 0.08, "spore_voice": 0.10, "limb_pickup": 0.06,
}
const SFX_PLAYERS := 14
# 对话期间保留配乐，旁白的动态范围留在各自轨道。
const BGM_VOLUME_DB := -14.0
const BGM_DUCK_DB := BGM_VOLUME_DB - 3.5
const AMB_VOLUME_DB := -12.0
const MUSIC_VOLUME_DB := -7.0
const SFX_VOLUME_DB := -5.0
const POLL_INTERVAL := 0.2
## 对话早结束了还在压低、音乐层早停了还当它在播，超过这个时间就判定为卡住
const STUCK_DUCK_SECONDS := 3.0
const STUCK_MUSIC_SECONDS := 1.5

@export var force_audio := false
# 审计日志：组长连续三次说“BGM 放一会儿就没了”，光靠无头测试查不出来，
# 把每次换曲/停播/改音量都写进 user://audio_log.txt，出问题直接看这个文件。
var _audit_file: FileAccess
var _audit_heartbeat := 0.0

var _bgm: AudioStreamPlayer
var _amb: AudioStreamPlayer
var _music: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_index := 0
var _current_track := ""
var _current_amb := ""
var _poll_timer := 0.0
var _ducked := false
var _music_ducked := false
var _combat := false
var _fight_track := "combat"
var _hearth := false
var _kindling:AudioStreamPlayer
var _bed_tail:AudioStreamPlayer
var _air_tail:AudioStreamPlayer
var _air_fade:Tween
var _shut_down := false
# 压低状态挂了多久：事件成对时用不上，漏掉 finished 时靠它兜底
var _ducked_for := 0.0
var _music_ducked_for := 0.0
var _vol_tween: Tween
var _cache: Dictionary = {}
var _bgm_db := BGM_VOLUME_DB
var _duck_db := BGM_DUCK_DB
var _amb_db := AMB_VOLUME_DB
var _music_db := MUSIC_VOLUME_DB
var _sfx_db := SFX_VOLUME_DB

func _ready() -> void:
	# 火堆、旁白及菜单声音必须在物理暂停时继续混音。
	process_mode=Node.PROCESS_MODE_ALWAYS
	# 无头回归不启动音频：AudioServer 是 dummy，硬播只会在退出时留下
	# “resources still in use”噪声。audio_test 用 force_audio 单独实例化一份。
	if DisplayServer.get_name() == "headless" and not force_audio:
		set_process(false)
		return
	_open_audit()
	_bgm = AudioStreamPlayer.new()
	_bgm.name = "Bgm"
	_bgm.volume_db = _bgm_db
	add_child(_bgm)
	_amb = AudioStreamPlayer.new()
	_amb.name = "Ambience"
	_amb.volume_db = _amb_db
	add_child(_amb)
	_music = AudioStreamPlayer.new()
	_music.name = "Music"
	_music.volume_db = _music_db
	add_child(_music)
	_music.finished.connect(_on_music_finished)
	_kindling=_channel("Kindling")
	_bed_tail=_channel("PreviousMusic")
	_air_tail=_channel("PreviousAir")
	for i in range(SFX_PLAYERS):
		var p := AudioStreamPlayer.new()
		p.name = "Sfx%d" % i
		p.volume_db = _sfx_db
		add_child(p)
		_sfx_players.append(p)
	# 预加载，避免第一次命中才读盘卡一下
	for name in SFX_NAMES:
		_get_stream("sfx_" + name + ".wav")
	_apply_mix()
	# GameManager 比 Settings 先 ready，不能在这里假设 Settings 已经入树；
	# 延后一帧再接音量信号，窗口模式和 --script 测试都能拿到同一个单例。
	call_deferred("_connect_settings")
	# 战斗/剧情/场景事件统一在这里发声，业务脚本不用各自加载音频
	EventBus.item_picked.connect(_on_item_picked)
	EventBus.player_hurt.connect(_on_player_hurt)
	EventBus.player_died.connect(_on_player_died)
	EventBus.sacrifice_done.connect(_on_sacrifice)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	EventBus.boss_defeated.connect(_on_boss_defeated)
	EventBus.dialogue_started.connect(_on_dialogue_started)
	EventBus.dialogue_finished.connect(_on_dialogue_finished)
	EventBus.player_moved_between_floors.connect(_on_floor_changed)
	EventBus.ending_reached.connect(_on_ending_reached)
	EventBus.boss_encounter_started.connect(_on_boss_encounter_started)

func _channel(id:String) -> AudioStreamPlayer:
	var p:=AudioStreamPlayer.new()
	p.name=id
	p.process_mode=Node.PROCESS_MODE_ALWAYS
	add_child(p)
	return p

func set_hearth(active:bool)->void:
	if _hearth==active or _shut_down or _amb==null:return
	_hearth=active
	_play_amb(_amb_for_context())

# 换曲时旧旋律从上次采样的位置继续，淡出后立即释放流。
func _overlap(source:AudioStreamPlayer,tail:AudioStreamPlayer,seconds:float)->bool:
	if source.stream==null or not source.playing:return false
	var prior:Tween=tail.get_meta("fade") if tail.has_meta("fade") else null
	if prior and prior.is_valid():prior.kill()
	tail.stop()
	tail.stream=source.stream
	tail.volume_db=source.volume_db
	tail.play(source.get_playback_position())
	var blend:=create_tween()
	tail.set_meta("fade",blend)
	blend.tween_property(tail,"volume_linear",.0,seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	blend.tween_callback(func():
		tail.stop()
		tail.stream=null
		tail.remove_meta("fade"))
	return true

func _connect_settings() -> void:
	var settings := get_node_or_null("/root/Settings")
	if settings == null or not settings.has_signal("audio_changed"):
		return
	if not settings.audio_changed.is_connected(_apply_mix):
		settings.audio_changed.connect(_apply_mix)
	_apply_mix()

## 把 Settings 的 0~1 音量档换算成 dB，叠加到各自基准上。
## 主音量由 Master 总线负责，这里只分别管 BGM/环境音和 SFX，避免两层重复衰减。
func _apply_mix() -> void:
	_audit("apply_mix 音量档重算")
	var bgm_mul := 1.0
	var sfx_mul := 1.0
	var settings := get_node_or_null("/root/Settings")
	if settings != null:
		bgm_mul = clampf(float(settings.get("bgm_volume")), 0.0, 1.0)
		sfx_mul = clampf(float(settings.get("sfx_volume")), 0.0, 1.0)
	_bgm_db = BGM_VOLUME_DB + _volume_db(bgm_mul)
	_duck_db = _bgm_db - (BGM_VOLUME_DB - BGM_DUCK_DB)
	_amb_db = AMB_VOLUME_DB + _volume_db(bgm_mul)
	_music_db = MUSIC_VOLUME_DB + _volume_db(bgm_mul)
	_sfx_db = SFX_VOLUME_DB + _volume_db(sfx_mul)
	if _vol_tween != null and _vol_tween.is_valid():
		_vol_tween.kill()
	if _bgm != null:
		_bgm.volume_db = _duck_db if (_ducked or _music_ducked) else _bgm_db
	if _amb != null:
		_amb.volume_db = _amb_db
	if _music != null:
		_music.volume_db = _music_db
	if _kindling:_kindling.volume_db=_sfx_db
	if _air_fade and _air_fade.is_valid():_air_fade.kill()
	for tail in [_air_tail,_bed_tail]:
		if tail and tail.playing:tail.volume_db=minf(tail.volume_db,_amb_db if tail==_air_tail else _bgm_db)
	for p in _sfx_players:
		p.volume_db = _sfx_db

func _volume_db(multiplier: float) -> float:
	# 0 档用 -60dB 当作“听不见”，避免 linear_to_db(0) = -inf 被音频总线拒掉
	return maxf(linear_to_db(maxf(multiplier, 0.001)), -60.0)


## 测试/退出时统一松手：先停播放再把 stream 置空，最后清缓存。
## 只停节点不置空的话，AudioServer 仍可能持有 playback，退出时报资源未释放。
func stop_all() -> void:
	_audit("stop_all 被调用（谁调的都记一下）")
	# 先让 _process 停手，否则退出等待的几帧里还会重新加载 BGM/环境音
	_shut_down = true
	if _vol_tween != null and _vol_tween.is_valid():
		_vol_tween.kill()
	if _bgm != null:
		_bgm.stop()
		_bgm.stream = null
	if _amb != null:
		_amb.stop()
		_amb.stream = null
	if _music != null:
		_music.stop()
		_music.stream = null
	for p in _sfx_players:
		p.stop()
		p.stream = null
	if _air_fade and _air_fade.is_valid():_air_fade.kill()
	for extra in [_kindling,_bed_tail,_air_tail]:
		if extra:
			if extra.has_meta("fade"):
				var fade:Tween=extra.get_meta("fade")
				if fade and fade.is_valid():fade.kill()
				extra.remove_meta("fade")
			extra.stop()
			extra.stream=null
	_cache.clear()

func _exit_tree() -> void:
	stop_all()

func _process(delta: float) -> void:
	_clock += delta
	if _shut_down:
		return
	_audit_heartbeat += delta
	if _audit_heartbeat >= 5.0:
		_audit_heartbeat = 0.0
		_audit_beat()
	_poll_timer += delta
	if _poll_timer < POLL_INTERVAL:
		return
	_poll_timer = 0.0
	var track := _track_for_context()
	if track != _current_track:
		_play_bgm(track)
	var amb := _amb_for_context()
	if amb != _current_amb:
		_play_amb(amb)
	_guard_stuck_state(POLL_INTERVAL)

## 状态自愈。
##
## 压低本来是成对事件：dialogue_started 压、dialogue_finished 抬；play_music 压、
## music.finished 抬。但切场景、连按 K、一段音乐层被下一段打断，都可能让后半句没来，
## 结果就是 BGM 一直挂在压低档上——玩家听到的是“音乐走着走着就没了”。
## 这里只处理明显卡住的情况，正常的短时压低（对话、转场）不受影响。
func _guard_stuck_state(step: float) -> void:
	if _bgm == null:
		return
	if _ducked:
		_ducked_for += step
		if _ducked_for > STUCK_DUCK_SECONDS and not _dialogue_active():
			_ducked = false
			_fade_bgm(_duck_db if _music_ducked else _bgm_db, 0.4)
	else:
		_ducked_for = 0.0
	if _music_ducked:
		_music_ducked_for += step
		if _music_ducked_for > STUCK_MUSIC_SECONDS and (_music == null or not _music.playing):
			_music_ducked = false
			if not _ducked:
				_fade_bgm(_bgm_db, 0.4)
	else:
		_music_ducked_for = 0.0
	# 长曲子开了循环不会自己停，停了就是被打断了
	if _current_track != "" and _bgm.stream == null:
		# 流被清掉了（资源重载/切换失败）：整条重来，不然就是“音乐突然没了”
		_audit("!! stream 被清空，重放整条")
		_play_bgm(_current_track)
	elif _current_track != "" and not _bgm.playing:
		_audit("!! BGM 停住了，重新 play")
		_bgm.play()
	# 循环保险：只要在播 BGM，就保证流自己是循环的。
	# 有几次“音乐放完就没了/不能循环”的反馈查下来都是流被重新赋值后 loop 丢了，
	# 这里每 0.2 秒补一次，代价可以忽略。
	if _current_track != "":
		_ensure_loop(_bgm)
		# 音量保险：没有补间在跑的时候，BGM 必须停在目标音量。
		# 补间被打断/被别处改过音量时，会停在半路，听感就是“突然变小”。
		if _vol_tween == null or not _vol_tween.is_valid():
			if absf(_bgm.volume_db - _bgm_db) > 0.5:
				_audit("!! 音量被改到 %.1f，拉回 %.1f" % [_bgm.volume_db, _bgm_db])
				_bgm.volume_db = _bgm_db


## 审计：每次调用都刷盘，崩溃/被杀进程也能留下记录
func _audit(msg: String) -> void:
	if _audit_file == null:
		return
	_audit_file.store_line("[%7.2fs] %s" % [_clock, msg])
	_audit_file.flush()

## 心跳：每秒记一次播放器实况，能直接看出“第几秒断的、断的时候是什么状态”
func _audit_beat() -> void:
	if _audit_file == null or _bgm == null:
		return
	_audit("beat track=%s pos=%.1f len=%.1f vol=%.1f playing=%s stream=%s tree_paused=%s ducked=%s music=%s" % [
		_current_track, _bgm.get_playback_position(),
		(_bgm.stream.get_length() if _bgm.stream != null else 0.0),
		_bgm.volume_db, str(_bgm.playing), str(_bgm.stream != null),
		str(get_tree().paused if get_tree() != null else false), str(_ducked),
		str(_music != null and _music.playing)])

func _open_audit() -> void:
	_audit_file = FileAccess.open("user://audio_log.txt", FileAccess.WRITE)
	_audit("=== run start, headless=%s ===" % str(DisplayServer.get_name() == "headless"))

var _clock := 0.0

## 把某个播放器上的 WAV 流强制成从头到尾循环
func _ensure_loop(player: AudioStreamPlayer) -> void:
	if player == null or player.stream == null:
		return
	var wav := player.stream as AudioStreamWAV
	if wav == null:
		return
	var frames := int(wav.get_length() * wav.mix_rate)
	if wav.loop_mode != AudioStreamWAV.LOOP_FORWARD or wav.loop_end <= 0 or wav.loop_end > frames + 1:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = maxi(frames, 1)


func _dialogue_active() -> bool:
	var node := get_tree().get_first_node_in_group("dialogue")
	if node == null or not node.has_method("is_playing"):
		return false
	return bool(node.call("is_playing"))


func _track_for_context() -> String:
	var state := int(GameManager.state)
	if state == GameManager.GameState.ENDING or state == GameManager.GameState.GAME_OVER:
		return "ending"
	if state == GameManager.GameState.MAIN_MENU or state == GameManager.GameState.BOOT:
		return "menu"
	if _combat:
		return _fight_track
	return Atlas.REGIONS[Atlas.zone(GameManager.journal.room)].music

func _amb_for_context() -> String:
	var track := _track_for_context()
	if track in ["ending","combat","warden"]:return ""
	if track=="menu":return "menu"
	if _hearth:return "coals"
	var book=GameManager.journal
	match book.room:
		"well","ossuary":return "pit"
		"pool":return "pool"
		"trestle":return "bridge"
		"chapel":return "chapel"
		"smithy":return "smithy"
		"cistern":return "quiet" if book.has("east") and book.has("west") else "pump"
	return track

func _play_bgm(track: String) -> void:
	if _shut_down:
		return
	var file: String = BGM_TRACKS.get(track, "")
	if file == "":
		return
	var stream := _get_stream(file)
	if stream == null:
		return
	_audit("play_bgm %s file=%s len=%.1f" % [track, file, stream.get_length()])
	_current_track = track
	if _bgm.stream == stream:
		# 同一个流可能在别处被停过，这里补一次播放，不然切回同曲会静音
		if not _bgm.playing:
			_bgm.play()
		return
	var fade:=_overlap(_bgm,_bed_tail,.86)
	_bgm.stop()
	_bgm.stream = stream
	_ensure_loop(_bgm)
	_bgm.volume_db = _bgm_db - (18. if fade else 4.)
	_fade_bgm(_duck_db if (_ducked or _music_ducked) else _bgm_db,.72)
	_bgm.play()

func _play_amb(track: String) -> void:
	if _shut_down or not _amb:return
	_current_amb=track
	var file:String=AMB_TRACKS.get(track,"")
	var stream:AudioStream=_get_stream(file) if file!="" else null
	if stream==_amb.stream:
		if stream and not _amb.playing:_amb.play()
		return
	if _air_fade and _air_fade.is_valid():_air_fade.kill()
	var fade:=_overlap(_amb,_air_tail,.63)
	_amb.stop()
	_amb.stream=stream
	if not stream:return
	_ensure_loop(_amb)
	_amb.volume_db=_amb_db-(18. if fade else 3.)
	_amb.play()
	_air_fade=create_tween()
	_air_fade.tween_property(_amb,"volume_db",_amb_db,.52)

func _fade_bgm(to_db: float, time: float) -> void:
	if _bgm == null:
		return
	if _vol_tween != null and _vol_tween.is_valid():
		_vol_tween.kill()
	_vol_tween = create_tween()
	_vol_tween.tween_property(_bgm, "volume_db", to_db, time)

## 一次性音乐层：转场/献祭/死亡。不循环，播完由 finished 信号把 BGM 抬回来。
func play_music(name: String, volume_db: float = 0.0) -> void:
	if _shut_down:
		return
	var file: String = MUSIC_TRACKS.get(name, "")
	if file == "" or _music == null:
		return
	var stream := _get_stream(file)
	if stream == null:
		return
	_audit("play_music %s file=%s len=%.1f" % [name, file, stream.get_length()])
	_music.stop()
	_music.stream = stream
	_music.volume_db = _music_db + volume_db
	_music.play()
	_music_ducked = true
	_music_ducked_for = 0.0
	_fade_bgm(_duck_db, 0.25)

func _on_music_finished() -> void:
	_audit("music_finished %s" % str(_music.stream != null))
	_music_ducked = false
	_music_ducked_for = 0.0
	if not _ducked:
		_fade_bgm(_bgm_db, 0.6)

func _get_stream(file: String) -> AudioStream:
	var path := BGM_DIR + file
	if _cache.has(path):
		return _cache[path] as AudioStream
	if not ResourceLoader.exists(path):
		return null
	var stream := load(path) as AudioStream
	if stream != null:
		_cache[path] = stream
	return stream

## 一次性音效。volume_db 是相对 SFX 基准的增减；pitch 1.0 为原速。
func play_sfx(name: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if _shut_down:
		return
	var stream := _get_stream("sfx_" + name + ".wav")
	if stream == null or _sfx_players.is_empty():
		return
	if name=="checkpoint":
		if _kindling.playing:return
		_kindling.stream=stream
		_kindling.volume_db=_sfx_db+volume_db
		_kindling.pitch_scale=pitch
		_kindling.play()
		return
	var player := _sfx_players[_sfx_index % _sfx_players.size()]
	_sfx_index += 1
	player.stop()
	player.stream = stream
	player.volume_db = _sfx_db + volume_db
	var spread := float(PITCH_RANGE.get(name, 0.0))
	player.pitch_scale = maxf(0.55, pitch + randf_range(-spread, spread))
	player.play()

func _on_item_picked(item_id: String, _count: int) -> void:
	match item_id:
		"iron_sword":
			play_sfx("weapon_pickup", 1.0)
		"steam_boots":
			play_sfx("boots_pickup", 1.0)
		"origin_relic":
			play_sfx("relic_pickup", 1.0)
		"monster_limb":
			# 残肢是湿的，和金属、布料的拾取分开放，不然捡什么都一样响
			play_sfx("limb_pickup", 0.0)
		_:
			play_sfx("pickup", 0.0)

func _on_player_hurt(amount: int, _source: Node) -> void:
	play_sfx("hurt_heavy" if amount>1 else "hurt")

func _on_player_died() -> void:
	# 死亡会回存档点，Boss 也要重新开场；先清战斗标记，别让复活后直接铺战斗曲
	_combat = false
	play_sfx("death", 1.0)
	play_music("death", -2.0)

func _on_sacrifice(_id: String, _total: int) -> void:
	play_sfx("sacrifice", 0.0)
	play_music("sacrifice", -2.0)

func _on_enemy_killed(enemy: Node, _position: Vector2) -> void:
	# Boss 自己还有 boss_down 长音，不用再叠一个普通小怪的死亡声
	if enemy != null and is_instance_valid(enemy) and enemy.is_in_group("boss"):
		return
	play_sfx("enemy_die")

func _on_boss_encounter_started(boss_id: String) -> void:
	_combat = true
	_fight_track="warden" if boss_id=="warden" else "combat"
	_play_bgm(_fight_track)

func _on_boss_defeated(_boss_id: String) -> void:
	_combat = false
	play_sfx("boss_down", 2.0)
	_play_bgm(_track_for_context())

func _on_dialogue_started(id: String) -> void:
	_audit("dialogue_started")
	_ducked = true
	_ducked_for = 0.0
	_fade_bgm(_duck_db, 0.25)
	# 献祭后/真 HE 归还的低语，给“墙后有东西”一层底；普通对话不铺
	if id.contains("sacrifice") or id.contains("true_he"):
		play_sfx("whisper", -9.0, 0.92)

func _on_dialogue_finished(_id: String) -> void:
	_ducked = false
	_ducked_for = 0.0
	# 音乐层还在播时继续压着 BGM，等 finished 再抬回来
	if not _music_ducked:
		_fade_bgm(_bgm_db, 0.35)

func _on_floor_changed(floor_id: String) -> void:
	_hearth=false
	# 切房后，由新房间的首领触发战斗音乐。
	_combat = false
	play_sfx("transition", 0.0)
	_audit("room_changed %s" % floor_id)

func _on_ending_reached(ending_id: String) -> void:
	play_sfx("true_he" if ending_id == "true_he" else "ending", 2.0)
