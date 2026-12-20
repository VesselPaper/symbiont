extends CanvasLayer
## 屏幕右侧的短笺复述对话中的线索。底部只显示地形或按键提示。
const Ui = preload("res://components/folio.gd")
const Art = preload("res://scripts/expedition/illustrations.gd")
const Atlas = preload("res://scripts/expedition/atlas.gd")
const Journal = preload("res://scripts/expedition/journal.gd")
const SIGHT = preload("res://scripts/expedition/sight.gdshader")
var book: Journal
var hero
var shade := ShaderMaterial.new()
var darkness := 0.0
var veil:ColorRect
var hearing := preload("res://scripts/expedition/hearing.gd").new()
var awakening:=0.
var attack_flash := 0.0
var curtain: ColorRect
var panel := Control.new()
var heading := Control.new()
var vitals:=preload("res://scripts/expedition/vitals.gd").new()
var boss_ui:=preload("res://scripts/expedition/boss_meter.gd").new()
var controls_help: Label
var discovered := false
var area: Label
var title: Label
var region: Label
var note: Label
var prompt:=preload("res://scripts/expedition/touch_hint.gd").new()
var leads:=preload("res://scripts/expedition/field_notes.gd").new()
var notice: Label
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
	veil=Ui.fill(self,Rect2(0,0,1280,720),Color.WHITE)
	veil.material = hearing.material
	hero.foot_on_stone.connect(hearing.step)
	veil.visible=darkness>0
	var mask := Ui.fill(self, Rect2(0, 0, 1280, 720), Color.WHITE)
	shade.shader = SIGHT
	mask.material = shade
	add_child(panel)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Ui.shade(panel, Rect2(0, 0, 1280, 124), Color("050916ad"), Color("05091600"))
	Ui.shade(panel, Rect2(0, 607, 1280, 113), Color("05091600"), Color("05091690"))
	panel.add_child(vitals)
	vitals.init(hero,book)
	area = Ui.label(panel, "", Rect2(891, 23, 351, 34), 21, Ui.PAPER, Ui.RIGHT)
	controls_help = Ui.label(panel, "M  地图       Tab  旅记       Esc  暂停", Rect2(835, 59, 408, 27), 15, Ui.FOG, Ui.RIGHT)
	note = Ui.label(panel, "", Rect2(135, 631, 1010, 56), 20, Ui.PAPER, Ui.CENTER)
	note.add_theme_color_override("font_outline_color", Color("0c111cda"))
	note.add_theme_constant_override("outline_size", 5)
	note.add_theme_font_override("font",Ui.inscription())
	note.add_theme_font_size_override("font_size",21)
	note.add_theme_constant_override("outline_size",3)
	panel.add_child(leads)
	leads.setup(book)
	panel.add_child(prompt)
	notice = Ui.label(panel, "", Rect2(280, 95, 720, 41), 20, Ui.GOLD, Ui.CENTER)
	notice.add_theme_font_override("font",Ui.inscription())
	notice.add_theme_color_override("font_outline_color", Color("060c16"))
	notice.add_theme_constant_override("outline_size", 4)
	save_line = Ui.label(panel, "", Rect2(920, 641, 320, 41), 16, Ui.SEA, Ui.RIGHT)
	panel.add_child(boss_ui)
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

func arrive(id: String, from_well := false) -> void:
	opening = from_well
	title.text = " ".join(Atlas.title(id).split(""))
	region.text = Atlas.area(id)
	area.text = Atlas.title(id)
	discovered = not book.has("seen_"+id)
	book.set_mark("seen_"+id)
	location_time = 3.45 if discovered else 0.0
	progress = 0 if opening else 1
	heading.modulate.a = 0
	panel.modulate.a = progress
	prompt.hide()
	note.text = ""
	boss = null
	boss_ui.reset()
	shade.set_shader_parameter("shade", 0.44 if id in ["shell", "warden", "chapel"] else 0.34)

func refresh(hint: String, point) -> void:
	if not is_instance_valid(hero):
		return
	var fight:bool=is_instance_valid(boss) and not boss.is_dying and boss.awake
	if fight:location_time=0
	area.visible=not fight
	leads.show_story(fight,opening or hero._is_dead)
	boss_ui.observe(boss)
	note.visible = not fight and not boss_ui.visible
	note.text = hint if point == null else ""
	prompt.locate(null if hero._is_dead else point,get_viewport().get_camera_2d().zoom.y)
	if prompt.visible and prompt.position.x+prompt.size.x>895 and prompt.position.y<223:
		leads.modulate.a=.19
	else:leads.modulate.a=1.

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
	controls_help.modulate.a = smoothstep(0,0.75,location_time) if book.room=="well" else 0
	leads.position.y=67.+24.*controls_help.modulate.a
	area.modulate.a = 1.0-smoothstep(.0,.68,location_time)
	attack_flash = maxf(0, attack_flash - delta * 2.5)
	shade.set_shader_parameter("hurt", attack_flash)
	_sense(delta)
	if not opening:
		location_time = maxf(0.0, location_time - delta)
	heading.modulate.a = minf(smoothstep(0, 0.72, location_time), smoothstep(0, 0.48, 3.45 - location_time))
	heading.position.y = (1.0 - heading.modulate.a) * 10
	message_time = maxf(0.0, message_time - delta)
	notice.modulate.a = smoothstep(0.0, 0.53, message_time)
	save_time = maxf(0.0, save_time - delta)
	save_line.modulate.a = smoothstep(0, 0.35, save_time)

func _physics_process(_delta: float) -> void:
	if veil and veil.visible and is_instance_valid(hero):
		hearing.scan(hero)

func _sense(delta: float) -> void:
	darkness = move_toward(darkness, 0.0 if book.has("vision") else 1.0, delta * .93)
	veil.visible = darkness > .001
	if hearing.active or veil.visible:
		hearing.paint(delta, hero, darkness, awakening, Settings.reduced_motion)
