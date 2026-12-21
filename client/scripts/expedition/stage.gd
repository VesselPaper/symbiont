extends Node2D
## 房间是一次性节点。离开时一并清理地形、互动点、怪物、弹体和场景特效。
const Atlas = preload("res://scripts/expedition/atlas.gd")
const Plan = preload("res://scripts/expedition/room_plan.gd")
const Journal = preload("res://scripts/expedition/journal.gd")
const Dressing = preload("res://scripts/expedition/dressing.gd")
const Stonework = preload("res://scripts/expedition/stonework.gd")
const Landmark = preload("res://scripts/expedition/landmark.gd")
const Breakable = preload("res://scripts/expedition/breakable.gd")
const Hazards = preload("res://scripts/expedition/hazards.gd")
const Foe = preload("res://scripts/expedition/foe.gd")
const Champion = preload("res://scripts/expedition/champion.gd")
signal smashed(spec: Dictionary)
signal killed(foe)
var plan: Plan
var book: Journal
var dressing: Dressing
var fixtures: Array[Landmark] = []
var hazards := Hazards.new()
var silt:=preload("res://scripts/expedition/silt.gd").new()
var hoist:AnimatableBody2D
var boss: Champion
const Passage = preload("res://scripts/expedition/passage.gd")
var passages: Array[Passage] = []

func build(room: Plan, journal: Journal) -> void:
	plan = room
	book = journal
	name = "Room_" + room.id
	dressing = Dressing.new()
	add_child(dressing)
	dressing.arrange(plan, book)
	var relics:=preload("res://scripts/expedition/relics.gd").new()
	add_child(relics)
	relics.build(plan,book)
	var ground := Stonework.new()
	ground.name = "Surfaces"
	ground.z_index = -1
	add_child(ground)
	ground.build(plan)
	for site in plan.sites:
		if site.kind == "exit" and plan.exits[site.detail].side != 0:
			var passage := Passage.new()
			add_child(passage)
			passage.setup(plan,site.detail,book)
			passages.append(passage)
			continue
		if site.kind in ["vine", "spire", "ore"]:
			if not book.has(site.id):
				var block := Breakable.new()
				block.place(site)
				block.broken.connect(smashed.emit)
				add_child(block)
		else:
			var landmark := Landmark.new()
			landmark.place(site, plan, book)
			fixtures.append(landmark)
			add_child(landmark)
	add_child(hazards)
	hazards.configure(plan)
	add_child(silt)
	hazards.splashed.connect(silt.splash)
	_sync_steam()

func _sync_steam() -> void:
	hazards.flooded=plan.id=="cistern" and book.has("west")
	hazards.vented = plan.id=="cistern" and book.has("west") and book.has("east")

func populate(hero) -> void:
	silt.attach(plan,hero)
	if plan.id=="cistern":
		hoist=preload("res://scripts/expedition/hoist.gd").new()
		hoist.prepare(hero,book)
		add_child(hoist)
	if plan.id not in ["smithy","shed"]:
		var near := preload("res://scripts/expedition/cavern.gd").new()
		add_child(near)
		near.prepare(plan,hero)
	for spec in plan.enemies:
		if not book.can_spawn(spec.id, spec.kind):
			continue
		var foe: Foe
		if spec.kind in ["ram", "warden"]:
			boss = Champion.new()
			foe = boss
		else:
			foe = Foe.new()
		foe.configure(spec, hero)
		foe.slain.connect(killed.emit)
		add_child(foe)
		# 黏菌只跳在自己的石床上，落地时也不会挂在头顶的单向薄台上。
		if foe.boss or foe.kind == "sprout":
			for tile in get_node("Surfaces").get_children():
				if tile.is_in_group("thin_floor"):
					foe.add_collision_exception_with(tile)

func renew() -> void:
	_sync_steam()
	if dressing != null:
		dressing.renew()
	for point in fixtures:
		point.renew()
	for passage in passages:
		passage.renew()

func closest(hero: CharacterBody2D) -> Landmark:
	var nearest: Landmark
	var best := INF
	if not hero.is_on_floor():
		return null
	for point in fixtures:
		if not point.can_reach():
			continue
		var d := hero.position.distance_squared_to(point.position)
		if d < best:
			nearest = point
			best = d
	return nearest

func guidance(pos: Vector2) -> String:
	var best := INF
	var line := ""
	for hint in plan.guidance:
		if not hint.until.is_empty() and book.has(hint.until):
			continue
		var dist := pos.distance_to(hint.pos)
		if dist < hint.range and dist < best:
			best = dist
			line = hint.text
	if line == "@mobility":
		return book.mobility_hint()
	return line

func spawn_point(entry: String) -> Vector2:
	var site := plan.site(entry)
	var feet: Vector2 = site.pos if not site.is_empty() else _first_entry()
	return feet - Vector2(0, 13.1)

func _first_entry() -> Vector2:
	if plan.id == Atlas.START:
		return Atlas.START_POINT
	for site in plan.sites:
		if site.kind == "exit":
			return site.pos
	return Atlas.START_POINT

func safe_position(pos: Vector2) -> bool:
	if not Rect2(Vector2.ZERO, plan.size).has_point(pos):
		return false
	for passage in passages:
		if absf(pos.x - passage.position.x) < 39.0:
			return false
	var body := Rect2(pos - Vector2(8.4, 19.9), Vector2(16.8, 32.8))
	for h in plan.hazards:
		if h.box.grow(8).intersects(body):
			return false
	for s in plan.sites:
		if s.kind == "vine" and not book.has("vine") and absf(pos.x - s.pos.x) < 22 and absf(pos.y - s.pos.y) < 120:
			return false
	var valid := false
	for surface in plan.surfaces:
		var box: Rect2 = surface.box
		if surface.type == "rock" and box.intersects(body):
			return false
		if absf(pos.y + 13.0 - box.position.y) <= 1.25 and pos.x > box.position.x + 4 and pos.x < box.end.x - 4:
			valid = true
	return valid
