extends CanvasLayer
## 只在重击时对世界图层取样，界面在其上。没有命中时不拷贝屏幕。
var plane:=ColorRect.new()
var filter:=ShaderMaterial.new()
var duration:=.22
var remaining:=0.0
var focus:=Vector2.ZERO
var peak:=0.0

func _ready()->void:
	layer=4
	add_to_group("contact_lens")
	filter.shader=preload("res://scripts/expedition/contact.gdshader")
	plane.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	plane.mouse_filter=Control.MOUSE_FILTER_IGNORE
	plane.material=filter
	add_child(plane)
	clear()

func clear()->void:
	plane.hide()
	remaining=0
	set_process(false)

func punch(at:Vector2,strength:float,tint:Color)->void:
	if Settings.reduced_motion or strength<=0: return
	if remaining>duration*.67 and strength<peak: return
	focus=at
	peak=minf(strength,1.25)
	duration=.12+peak*.12
	remaining=duration
	filter.set_shader_parameter("power",peak)
	filter.set_shader_parameter("ink",tint)
	plane.show()
	set_process(true)
	_process(0)

func _process(dt:float)->void:
	remaining-=dt
	if remaining<=0 or Settings.reduced_motion:
		clear()
		return
	var vp:=get_viewport()
	var pixel:=vp.canvas_transform*focus
	filter.set_shader_parameter("center",pixel/vp.get_visible_rect().size)
	filter.set_shader_parameter("progress",1.0-remaining/duration)
