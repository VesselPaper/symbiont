extends CanvasLayer
## 旅行时只常驻生命、物资和位置。任务说明放在地图和背包里，屏幕下沿让给临近交互。
const Ui = preload("res://components/folio.gd")
const Art = preload("res://scripts/expedition/illustrations.gd")
const Atlas = preload("res://scripts/expedition/atlas.gd")
const Journal = preload("res://scripts/expedition/journal.gd")
const SIGHT = preload("res://scripts/expedition/sight.gdshader")
var book: Journal
var hero
var shade := ShaderMaterial.new()
var darkness := 0.0
var attack_flash := 0.0
var curtain: ColorRect
var panel := Control.new()
var heading := Control.new()
var marks: Array[ColorRect] = []
var heal: Label
var coin: Label
var area: Label
var title: Label
var region: Label
var note: Label
var prompt: Label
var notice: Label
var power: ColorRect
var power_name: Label
var boss_ui := Control.new()
var boss_bar: ColorRect
var boss_text: Label
var boss_pattern: Label
var location_time := 0.0
var message_time := 0.0
var save_line: Label
var save_time := 0.0
var boss
var progress := 1.0
var opening := false

func build(player, journal: Journal) -> void:
	layer = 8
	hero = player
	book = journal
	darkness = 0.0 if book.has("vision") else 1.0
	var mask := Ui.fill(self, Rect2(0, 0, 1280, 720), Color.WHITE)
	shade.shader = SIGHT
	shade.set_shader_parameter("obscurity", darkness)
	mask.material = shade
	add_child(panel)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Ui.shade(panel, Rect2(0, 0, 1280, 124), Color("050916ad"), Color("05091600"))
	Ui.shade(panel, Rect2(0, 607, 1280, 113), Color("05091600"), Color("05091690"))
	_health()
	area = Ui.label(panel, "", Rect2(891, 23, 351, 34), 21, Ui.PAPER, Ui.RIGHT)
	Ui.label(panel, "M  地图       Tab  旅记       Esc  暂停", Rect2(835, 59, 408, 27), 15, Ui.FOG, Ui.RIGHT)
	note = Ui.label(panel, "", Rect2(135, 631, 1010, 56), 20, Ui.PAPER, Ui.CENTER)
	note.add_theme_color_override("font_outline_color", Color("0c111cda"))
	note.add_theme_constant_override("outline_size", 5)
	prompt = Ui.label(panel, "", Rect2(0, 0, 260, 40), 17, Color("ffedc7"), Ui.CENTER)
	prompt.add_theme_stylebox_override("normal", Ui.style(Color("070d19ec"), Color("c4a373c9"), 1, 9))
	prompt.hide()
	notice = Ui.label(panel, "", Rect2(280, 95, 720, 41), 20, Ui.GOLD, Ui.CENTER)
	notice.add_theme_color_override("font_outline_color", Color("060c16"))
	notice.add_theme_constant_override("outline_size", 4)
	save_line = Ui.label(panel, "", Rect2(920, 641, 320, 41), 16, Ui.SEA, Ui.RIGHT)
	_build_boss()
	panel.add_child(heading)
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Art.halo(heading, Vector2(640, 137), Vector2(594, 237), Color("050c1de0"))
	region = Ui.label(heading, "", Rect2(375, 72, 530, 40), 17, Ui.GOLD, Ui.CENTER)
	title = Ui.label(heading, "", Rect2(375, 111, 530, 65), 39, Ui.PAPER, Ui.CENTER)
	Ui.rule(heading, Vector2(533, 189), 214, Color("c6a16fbe"))
	curtain = Ui.fill(self, Rect2(0, 0, 1280, 720), Color.BLACK)
	curtain.modulate.a = 0
	EventBus.player_hurt.connect(_flinch)
	SaveSystem.save_completed.connect(_saved)
	EventBus.save_failed.connect(_failed)

func _health() -> void:
	for i in range(hero.MAX_HP):
		var origin := Vector2(45 + i * 32, 38)
		var rim := Ui.fill(panel, Rect2(origin - Vector2(10, 10), Vector2(20, 20)), Color("141820"))
		rim.pivot_offset = Vector2(10, 10)
		rim.rotation = PI / 4
		Ui.fill(rim, Rect2(0.7, 0.7, 18.6, 18.6), Color("c9b187"))
		Ui.fill(rim, Rect2(2, 2, 16, 16), Color("1a202c"))
		var mark := Ui.fill(rim, Rect2(3.8, 3.8, 12.4, 12.4), Color("a5fff0"))
		Ui.fill(mark, Rect2(1, 6, 11, 6), Color("4eb6b1"))
		Ui.fill(mark, Rect2(1, 1, 4, 4), Color.WHITE)
		marks.append(mark)
	Ui.picture(panel, Art.cutout("coins"), Rect2(35, 65, 26, 26))
	coin = Ui.label(panel, "", Rect2(68, 61, 80, 33), 18, Ui.GOLD)
	Ui.picture(panel, Art.cutout("tonic"), Rect2(129, 63, 23, 28))
	heal = Ui.label(panel, "", Rect2(158, 61, 125, 33), 17, Ui.FOG)
	power_name = Ui.label(panel, "", Rect2(209, 20, 161, 31), 15, Ui.SEA)
	power = Ui.fill(panel, Rect2(210, 52, 99, 2), Ui.SEA)

func _build_boss() -> void:
	panel.add_child(boss_ui)
	boss_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Ui.shade(boss_ui, Rect2(0, 559, 1280, 161), Color("0b0b1600"), Color("0b0b16cb"))
	boss_text = Ui.label(boss_ui, "", Rect2(350, 604, 580, 45), 24, Ui.PAPER, Ui.CENTER)
	Ui.fill(boss_ui, Rect2(351, 657, 578, 10), Color("141220f3"))
	boss_bar = Ui.fill(boss_ui, Rect2(353, 659, 574, 6), Color("dd8562"))
	Ui.fill(boss_ui, Rect2(639, 655, 2, 14), Ui.GOLD)
	boss_pattern = Ui.label(boss_ui, "", Rect2(346, 670, 588, 30), 16, Ui.GOLD, Ui.CENTER)
	boss_ui.hide()

func arrive(id: String, from_well := false) -> void:
	opening = from_well
	title.text = " ".join(Atlas.title(id).split(""))
	region.text = Atlas.area(id)
	area.text = Atlas.area(id) + "   /   " + Atlas.title(id)
	location_time = 3.45
	progress = 0 if opening else 1
	heading.modulate.a = 0
	panel.modulate.a = progress
	prompt.hide()
	note.text = ""
	boss = null
	boss_ui.hide()
	shade.set_shader_parameter("shade", 0.44 if id in ["shell", "warden", "chapel"] else 0.34)

func refresh(hint: String, point) -> void:
	if not is_instance_valid(hero):
		return
	for i in range(marks.size()):
		marks[i].visible = i < hero.hp
	coin.text = str(book.coins)
	heal.text = "%d   Q" % book.tonics
	power_name.visible = book.has("regulator") or book.has("graft")
	power.visible = power_name.visible
	if power.visible:
		power_name.text = "Shift   跃足" if book.has("graft") else "Shift   冲刺"
		power.size.x = 88 * (1 - hero.traversal.cooldown / hero.traversal.RECOVERY)
	var fight: bool = is_instance_valid(boss) and not boss.is_dying and boss.awake
	if fight:
		location_time = 0
	boss_ui.visible = fight
	if fight:
		boss_text.text = boss.title
		boss_pattern.text = boss.warning
		boss_bar.size.x = 574.0 * boss.hp / boss.max_hp
	note.visible = not fight
	note.text = hint if point == null else ""
	prompt.visible = is_instance_valid(point) and not hero._is_dead
	if prompt.visible:
		prompt.text = "K     " + point.prompt()
		prompt.size.x = maxf(119.0, Ui.FONT.get_string_size(prompt.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 38)
		var at: Vector2 = point.get_global_transform_with_canvas().origin
		var y: float = at.y + point.marker_y * get_viewport().get_camera_2d().zoom.y - 51
		prompt.position = Vector2(clampf(at.x - prompt.size.x * 0.5, 16, 1264 - prompt.size.x), clampf(y, 106, 577))

func tell(line: String, seconds := 2.7) -> void:
	notice.text = line
	message_time = seconds
	location_time = 0

func _saved(slot: int) -> void:
	save_line.text = "已保存   ·   %02d" % (slot + 1)
	save_line.add_theme_color_override("font_color", Ui.SEA)
	save_time = 1.55

func _failed(_slot: int, _reason: String) -> void:
	save_line.text = "存档失败，请检查存储空间"
	save_line.add_theme_color_override("font_color", Ui.DANGER)
	save_time = 5

func _flinch(_amount: int, _source: Node) -> void:
	attack_flash = 1

func _process(delta: float) -> void:
	if not is_instance_valid(hero):
		return
	if not opening:
		progress = minf(1, progress + delta * 0.62)
	panel.modulate.a = smoothstep(0, 1, progress)
	attack_flash = maxf(0, attack_flash - delta * 2.5)
	var pos: Vector2 = hero.get_global_transform_with_canvas().origin
	shade.set_shader_parameter("player_uv", pos / get_viewport().get_visible_rect().size)
	shade.set_shader_parameter("hurt", attack_flash)
	darkness = move_toward(darkness, 0 if book.has("vision") else 1, delta * 0.72)
	shade.set_shader_parameter("obscurity", darkness)
	if not opening:
		location_time = maxf(0.0, location_time - delta)
	heading.modulate.a = minf(smoothstep(0, 0.72, location_time), smoothstep(0, 0.48, 3.45 - location_time))
	heading.position.y = (1.0 - heading.modulate.a) * 10
	message_time = maxf(0.0, message_time - delta)
	notice.modulate.a = smoothstep(0.0, 0.53, message_time)
	save_time = maxf(0.0, save_time - delta)
	save_line.modulate.a = smoothstep(0, 0.35, save_time)
