extends Control
## 讲述和阅读用相同布局，重复敲击信匣时不重复开场和朗读。
const Ui=preload("res://components/folio.gd")
const Art=preload("res://scripts/expedition/illustrations.gd")
const Icons=preload("res://components/relic_icons.gd")
var speech:Label
var elapsed:=0.
var duration:=.8
var speaker:String
var glow:Sprite2D
var last_tick:=.0
var pitch:=1.
var active:=true

func present(who:String,script:String,person:String,repeating:bool)->void:
	size=Vector2(1280,720)
	mouse_filter=MOUSE_FILTER_IGNORE
	speaker=person
	var large:=person in ["engineer","priest","keeper"]
	var tint:=Color("a2d7df") if person=="keeper" else Color("bcacfc") if person=="priest" else Ui.GOLD
	Ui.shade(self,Rect2(0,164,1280,310),Color("02061300"),Color("04080cf5"))
	Ui.shade(self,Rect2(0,474,1280,246),Color("04080cf5"),Color("04080b"))
	Ui.shade(self,Rect2(0,0,1280,97),Color("00040bd4"),Color("00040b00"))
	Ui.fill(self,Rect2(0,0,1280,26),Color("030406"))
	Ui.fill(self,Rect2(0,701,1280,19),Color("030406"))
	glow=Art.halo(self,Vector2(196,473),Vector2(555,551),Color(tint,.21))
	var box:=Rect2(18,238,348,491) if large else Rect2(96,397,187,187)
	var image:Texture2D=Art.cutout(person)
	if person=="tag":image=Icons.get_icon("letter")
	if person=="fuse":image=Icons.get_icon("valve")
	if person=="altar":image=Icons.get_icon("vision")
	var avatar:=Ui.picture(self,image,box)
	avatar.flip_h=large and person!="priest"
	if large:
		Ui.shade(self,Rect2(0,570,385,150),Color("06090b00"),Color("030608"))
	Ui.heading(self,who,Rect2(376,342,812,65),43,tint)
	Ui.shade(self,Rect2(378,420,810,1),Color(tint,.75),Color(tint,0.),Vector2.RIGHT)
	speech=Ui.label(self,script,Rect2(380,433,800,152),20,Ui.PAPER,HORIZONTAL_ALIGNMENT_LEFT,true)
	speech.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	speech.add_theme_constant_override("line_spacing",5)
	var count:=script.length()
	if count>115:speech.add_theme_font_size_override("font_size",18)
	duration=clampf(float(count)*.031,.38,3.65)
	pitch={"keeper":.84,"engineer":1.22,"priest":.71}.get(person,.83)
	if not repeating:
		Ui.unveil(avatar,Vector2(-18,9),0,.33,.17)
		Ui.unveil(speech,Vector2(0,7),0,.16,.12)
		if large:GameManager.play_sfx("voice_"+person,-5.,pitch)
		elif person=="altar":GameManager.play_sfx("voice_whisper",-6,.79)
		else:GameManager.play_sfx("paper",-8)
	active=not repeating and not Settings.reduced_motion
	speech.visible_ratio=0 if active else 1

func finish()->void:
	active=false
	speech.visible_ratio=1.

func _process(dt:float)->void:
	elapsed+=dt
	if glow:glow.modulate.a=.15+.021*sin(elapsed*2.)+.008*sin(elapsed*13.8)
	if not active or speech==null:return
	var u:=clampf(elapsed/duration,0,1)
	speech.visible_ratio=u
	if elapsed-last_tick>.205 and u<.97 and speaker in ["keeper","engineer","priest"]:
		last_tick=elapsed
		var letter:=speech.text.substr(mini(speech.text.length()-1,int(u*speech.text.length())),1)
		if not letter in ["，","。","？","\n"," "]:GameManager.play_sfx("syllable",-20,pitch*randf_range(.96,1.05))
	if u==1.:finish()
