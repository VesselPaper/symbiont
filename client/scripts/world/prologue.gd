extends Node2D
## 交班钟、失落的名牌、落井。井底最后一段下落交给可操作角色的物理系统。
const Art = preload("res://scripts/expedition/illustrations.gd")
const Atlas = preload("res://scripts/expedition/atlas.gd")
const Ui = preload("res://components/folio.gd")
const LENGTH := 15.6
const HOLD := 1.2
const CUES := [
	[0.72, "bell", -3, 0.68], [3.2, "chain", -6, 0.93],
	[4.9, "transition", -8, 0.74], [6.4, "drum", -5, 0.73],
	[7.0, "drum", -9, 0.88], [8.0, "voice_whisper", -7, 0.84],
	[10.9, "drum", -5, 0.73], [11.45, "drum", -9, 0.88],
	[12.3, "whisper", -5, 0.88], [14.2, "transition", -6, 0.75]
]
const LINES := [
	[1.0, 4.8, "每次交班，守灯人都要照着铜牌，逐个点名。"],
	[5.1, 8.3, "那天，钟只响了一声。"],
	[8.5, 11.7, "我听见有人在井里，叫了我的名字。"],
	[12.0, 15.15, "「别闭眼。借我一口气，我带你下去。」"]
]
var age := 0.0
var held := 0.0
var finished := false
var cue := 0
var words: Label
var skip: ColorRect
var veil: ColorRect
var bell := Art.cutout("bell")
var tag := Art.cutout("tag")
var glow := Art._light()

func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	Ui.shade(layer,Rect2(0,474,1280,246),Color("050a1600"),Color("050a16ec"))
	words = Ui.label(layer,"",Rect2(60,571,1160,72),26,Color("fff1cf"),Ui.CENTER)
	Ui.label(layer,"长按 Esc   跳过",Rect2(1040,635,183,41),16,Ui.FOG,Ui.RIGHT)
	Ui.fill(layer,Rect2(1114,678,108,2),Color("52626e"))
	skip = Ui.fill(layer,Rect2(1114,678,0,2),Ui.GOLD)
	veil = Ui.fill(layer,Rect2(0,0,1280,720),Color("040913"))
	_process(0)

func _process(dt: float) -> void:
	if finished:
		return
	age += dt
	held = held + dt if Input.is_action_pressed("ui_cancel") else 0.0
	skip.size.x = 108 * minf(1, held / HOLD)
	if held >= HOLD or age >= LENGTH:
		finished = true
		GameManager.set_flag("enter_from_well")
		get_tree().change_scene_to_file(Atlas.PLAY_SCENE)
		return
	while cue < CUES.size() and age >= CUES[cue][0]:
		var hit: Array = CUES[cue]
		GameManager.play_sfx(hit[1],hit[2],hit[3])
		cue += 1
	words.modulate.a = 0
	for line in LINES:
		if age >= line[0] and age < line[1]:
			words.text = line[2]
			words.modulate.a = smoothstep(line[0],line[0]+0.42,age)*(1-smoothstep(line[1]-0.45,line[1],age))
	veil.modulate.a = maxf(1-smoothstep(0,0.85,age),maxf(smoothstep(14.85,LENGTH,age),smoothstep(0.94,HOLD,held)))
	queue_redraw()

func _draw() -> void:
	var fall := maxf(0,age-3.2)
	var travel := fall*fall*24
	var green := smoothstep(8,15,age)
	draw_rect(Rect2(0,0,1280,720),Color("28354a").lerp(Color("37635c"),green))
	var y := 218 - travel * 0.47
	draw_circle(Vector2(640,y),202,Color("d5dbbd"))
	draw_circle(Vector2(640,y),187,Color("afc5b8"))
	draw_circle(Vector2(640,y),179,Color("dae5bc"))
	draw_colored_polygon([Vector2(490,y),Vector2(790,y),Vector2(1010,720),Vector2(233,720)],Color("bfdac33a"))
	for layer in range(3):
		_walls(layer,travel)
	var tower := -travel * 1.28
	draw_set_transform(Vector2(640,tower),0,Vector2.ONE*(1+0.14*smoothstep(0,4,age)))
	draw_colored_polygon([Vector2(-425,68),Vector2(390,40),Vector2(390,72),Vector2(-427,95)],Color("101c2b"))
	draw_line(Vector2(0,69),Vector2(0,113),Color("191d29"),8)
	var ring := maxf(0,age-0.7)
	var swing := sin(ring*4.5)*exp(-ring*0.67)*0.32
	draw_set_transform(Vector2(640,113+15*smoothstep(0,4,age)+tower),swing,Vector2.ONE)
	draw_texture_rect(bell,Rect2(-102,-8,204,226),false)
	draw_line(Vector2(0,205),Vector2(-4,249),Color("352837"),5)
	draw_set_transform(Vector2.ZERO)
	for i in range(3):
		var v := ring-i*0.21
		if v>0 and v<2:
			draw_arc(Vector2(640,275+tower),105+v*155,0,TAU,85,Color(1,0.89,0.6,0.42*(1-v/2)),2,true)
	var drop := smoothstep(3.18,6.85,age)
	var track := Vector2(640+sin(swing)*-249+sin(fall*1.4)*114+347*smoothstep(4.5,8.3,age),379+drop*94+maxf(0,age-7.1)*77)
	var scale_tag := (1+1.27*sin(PI*drop))*Vector2(0.24+0.76*absf(cos(fall*1.54)),1)
	draw_set_transform(track,sin(fall*2.3)*0.75,scale_tag)
	draw_texture_rect(tag,Rect2(-24,-34,48,68),false)
	draw_set_transform(Vector2.ZERO)
	if age>5:
		var arrival := smoothstep(5,7.9,age)
		var leave := smoothstep(13.4,15.7,age)
		var center := Vector2(648+sin(fall*1.4)*52-204*leave, -213+arrival*558+leave*469)
		var size := 0.68+smoothstep(6,10.5,age)*0.9-leave*1.12
		var turn := lerpf(-1.16,0.0,smoothstep(5.1,10,age))+0.09*sin(fall*2.8)
		draw_set_transform(center,turn,Vector2.ONE*size)
		_diver(fall)
		draw_set_transform(Vector2.ZERO)
	for i in range(87):
		var x := fposmod(i*137.4+20*sin(i+age),1280)
		var py := fposmod(i*71.38-age*18-travel*(0.25+float(i%7)*0.25),757)
		var p := Vector2(x,py)
		draw_line(p,p+Vector2(0.6,2+fall*0.54),Color("f7e8ae88"),1+i%2,true)

func _walls(layer: int, travel: float) -> void:
	var ink: Color = [Color("283848"),Color("182638"),Color("0b1626")][layer]
	var offset := travel * float([0.42,0.84,1.52][layer])
	for side in [-1,1]:
		for n in range(8):
			var idx := n + floori(offset/142)
			var y := n*142 - fposmod(offset,142)-142
			var width := 401-layer*117+sin(idx*82+side+layer*31)*67
			draw_set_transform(Vector2(640+640*side,y),0,Vector2(-side,1))
			draw_colored_polygon([Vector2(0,-65),Vector2(width-66,-50),Vector2(width,24),Vector2(width*0.83,168),Vector2(0,226)],ink)
			draw_colored_polygon([Vector2(width-63,-47),Vector2(width,24),Vector2(width*0.83,168),Vector2(width*0.86,36)],ink.lightened(0.055))
			if (idx + side + layer)%4 == 1:
				draw_line(Vector2(42,26),Vector2(width+63,27),ink,17)
				draw_line(Vector2(width,21),Vector2(width-45,159),ink,10)
				draw_line(Vector2(width+32,29),Vector2(width+33,118),ink,3)
				if layer==1:
					draw_circle(Vector2(width+33,118),6,Color("ffd595"))
			draw_set_transform(Vector2.ZERO)

# 剪影独立绘制。护盔保持刚性，衣角受上升气流牵引，着地前双腿向下收拢。
func _diver(t: float) -> void:
	var wind := sin(t*5)*6
	var lean := 1-smoothstep(8,12,t)
	var black := Color("080e1b")
	draw_texture_rect(glow,Rect2(-185,-202,375,385),false,Color("a5e6d650"))
	for side in [-1,1]:
		var knee := Vector2(side*12+lean*16,46-lean*6)
		var end := Vector2(side*(11+lean*4)-lean*3,81-lean*(11+side*8))
		draw_line(Vector2(side*8,18),knee,black,16,true)
		draw_colored_polygon([knee+Vector2(-8,-4),knee+Vector2(8,-4),end],black)
		draw_line(Vector2(side*15,-4),Vector2(side*(35+lean*11),13+wind*side),black,7,true)
		draw_circle(Vector2(side*(35+lean*11),13+wind*side),3.5,black)
	draw_colored_polygon([Vector2(-24,-22),Vector2(27,-17),Vector2(16,40),Vector2(-14,37)],black)
	draw_colored_polygon([Vector2(24,-19),Vector2(-25,-24),Vector2(-69,-59+wind),Vector2(-65,-35),Vector2(-91,-51+wind),Vector2(-70,0),Vector2(-76,14),Vector2(-30,28),Vector2(-8,16)],Color("625765"))
	draw_colored_polygon([Vector2(-72,-47+wind),Vector2(-27,-9),Vector2(26,-16),Vector2(-14,5),Vector2(-63,-12)],Color("92827c"))
	draw_colored_polygon([Vector2(-35,-24),Vector2(-37,-64),Vector2(-8,-83),Vector2(27,-76),Vector2(45,-52),Vector2(41,-14),Vector2(19,-6)],Color("53576b"))
	draw_colored_polygon([Vector2(-9,-77),Vector2(27,-76),Vector2(45,-52),Vector2(42,-19),Vector2(4,-16),Vector2(1,-54),Vector2(-32,-64)],Color("979eb1"))
	draw_colored_polygon([Vector2(8,-16),Vector2(7,-46),Vector2(23,-57),Vector2(40,-49),Vector2(40,-15),Vector2(29,-9)],black)
	draw_colored_polygon([Vector2(-17,-57),Vector2(-33,-82),Vector2(-33,-118),Vector2(-19,-87),Vector2(-7,-71)],Color("393b51"))
	draw_colored_polygon([Vector2(29,-74),Vector2(28,-113),Vector2(42,-80),Vector2(39,-62)],Color("5e6177"))
	var eye := smoothstep(7.8,8.6,age)
	draw_texture_rect(glow,Rect2(0,-67,62,62),false,Color(0.12,0.58,1,eye))
	draw_circle(Vector2(29,-36),4*eye,Color("a8ffff"))
