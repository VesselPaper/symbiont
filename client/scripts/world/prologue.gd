extends Node2D
## 雨幕。视频内含环境声和动作音，独立乐轨遵循游戏的音乐音量。
const Atlas = preload("res://scripts/expedition/atlas.gd")
const Ui = preload("res://components/folio.gd")
const FILM := "res://assets/cinematics/rain.ogv"
const SCORE := "res://assets/cinematics/rain_score.ogg"
const HOLD := 1.2
const LENGTH := 104.0

var film := VideoStreamPlayer.new()
var music := AudioStreamPlayer.new()
var age := 0.0
var held := 0.0
var finished := false
var prompt: Control
var skip: ColorRect
var veil: ColorRect
var director: Node
var previous_mode := Node.PROCESS_MODE_INHERIT
var sync_timer := 0.0
var tail := false

func _ready() -> void:
	Settings.pointer_in_play=false
	Settings.show_pointer(false)
	var layer := CanvasLayer.new()
	add_child(layer)
	Ui.fill(layer, Rect2(0, 0, 1280, 720), Color.BLACK)
	film.name = "Rain"
	film.expand = true
	film.size = Vector2(1280, 720)
	film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(film)
	add_child(music)
	prompt = Control.new()
	layer.add_child(prompt)
	Ui.label(prompt, "长按 Esc   跳过", Rect2(1060, 656, 181, 42), 16, Ui.FOG, Ui.RIGHT)
	Ui.fill(prompt, Rect2(1127, 696, 110, 2), Color("52626e"))
	skip = Ui.fill(prompt, Rect2(1127, 696, 0, 2), Ui.GOLD)
	veil = Ui.fill(layer, Rect2(0, 0, 1280, 720), Color.BLACK)
	veil.modulate.a = 0
	if not ResourceLoader.exists(FILM):
		push_warning("缺失序章视频，直接进入落钟井")
		_finish.call_deferred()
		return
	film.stream = load(FILM) as VideoStream
	if film.stream == null:
		_finish.call_deferred()
		return
	if ResourceLoader.exists(SCORE):
		music.stream = load(SCORE) as AudioStream
	# 暂停已有的菜单和关卡混音。离开场景时恢复，避免重复播放。
	director = GameManager.get_node_or_null("AudioDirector")
	if director:
		previous_mode = director.process_mode
		director.process_mode = Node.PROCESS_MODE_DISABLED
	Settings.audio_changed.connect(_mix)
	film.finished.connect(_end_of_stream)
	_mix()
	film.play()
	if music.stream and OS.get_environment("SYMBIONT_NO_AUDIO") != "1" and DisplayServer.get_name() != "headless":
		music.play()

func _mix() -> void:
	var gain := 0.0 if OS.get_environment("SYMBIONT_NO_AUDIO") == "1" else 1.0 - smoothstep(0.62, HOLD, held)
	film.volume_db = linear_to_db(maxf(0.00001, gain * Settings.sfx_volume))
	music.volume_db = linear_to_db(maxf(0.00001, gain * Settings.bgm_volume))

func _process(dt: float) -> void:
	if finished:
		return
	age += dt
	var last := held
	held = held + dt if Input.is_action_pressed("ui_cancel") else 0.0
	if held != last:
		_mix()
	prompt.modulate.a = 1.0 if held > 0.0 else 1.0 - smoothstep(3.0, 4.25, age)
	skip.size.x = 110.0 * minf(1.0, held / HOLD)
	veil.modulate.a = smoothstep(0.85, HOLD, held)
	# 音轨是 104 秒，但相同的黑帧会被 Theora 合并。无需等解码器清空缓冲。
	if held >= HOLD or age >= LENGTH:
		_finish()
		return
	if tail:
		veil.modulate.a = 1.0
		return
	# 视频解码出错也不能卡住新游戏入口。
	if age > 1.0 and not film.is_playing():
		push_warning("序章视频播放中断，进入落钟井")
		_finish()
		return
	sync_timer += dt
	if sync_timer >= 1.0:
		sync_timer = 0.0
		if music.playing and film.stream_position > 0.0 and absf(music.get_playback_position() - film.stream_position) > 0.35:
			music.seek(film.stream_position)

func _end_of_stream() -> void:
	# Theora 可能省略片尾完全相同的黑帧，保留原片的静默时长。
	if age >= 102.0 and age < LENGTH:
		tail = true
		veil.modulate.a = 1.0
	else:
		_finish()

func _finish() -> void:
	if finished:
		return
	finished = true
	music.stop()
	film.stop()
	GameManager.set_flag("enter_from_well")
	get_tree().change_scene_to_file(Atlas.PLAY_SCENE)

func _exit_tree() -> void:
	music.stop()
	music.stream = null
	film.stop()
	film.stream = null
	if is_instance_valid(director):
		director.process_mode = previous_mode
