extends Node2D
## 整帧播放器。图集只存有内容的矩形，每帧用自己的偏移还原同一身体原点。
## 按碰撞盒的脚底线校准，原画中的前倾、抬脚和收腿只计一次。
const ART_SCALE := 1.32
const FOOT_Y := 13.0
const CATALOG := preload("res://assets/art/player/folio/catalog.tres")
var _pages: Array = CATALOG.get_meta("pages")
var _clips: Dictionary = CATALOG.get_meta("clips")
var _drawings: Array = CATALOG.get_meta("frames")
var _current := ""
var _frame := 0
var _sequence: Array = []
var _drawing := -1
var _equipped := false
var _variant := ""

func current_sheet() -> String:
	return _current

func current_frame() -> int:
	return _frame

func sheet_info(clip: String) -> Dictionary:
	return _clips[clip]

func drawing() -> Dictionary:
	return _drawings[_drawing]

func _scaled(v: Vector2) -> Vector2:
	return Vector2(v.x * ART_SCALE, FOOT_Y + (v.y - FOOT_Y) * ART_SCALE)

func marker(key: String) -> Vector2:
	var xy: Array = drawing()[key]
	return _scaled(Vector2(xy[0],xy[1]))

func select_frame(clip: String, index: int, equipped: bool, variant := "") -> void:
	if _current != clip or _equipped != equipped or _variant != variant:
		_current = clip
		_equipped = equipped
		_variant = variant
		var source := sheet_info(clip)
		if not variant.is_empty():
			source = source.variants[variant]
		_sequence = source["equipped" if equipped else "unarmed"]
	_frame = clampi(index,0,_sequence.size()-1)
	var id := int(_sequence[_frame])
	if id != _drawing:
		_drawing = id
		queue_redraw()

func paint_frame(index: int, color := Color.WHITE) -> void:
	if index < 0 or index >= _sequence.size():
		return
	var cel: Dictionary = _drawings[_sequence[index]]
	var src: Array = cel.rect
	var region := Rect2(src[0],src[1],src[2],src[3])
	var pos := _scaled(Vector2(cel.offset[0],cel.offset[1]))
	var size := region.size * float(cel.units) * ART_SCALE
	draw_texture_rect_region(_pages[cel.page], Rect2(pos,size), region, color)
