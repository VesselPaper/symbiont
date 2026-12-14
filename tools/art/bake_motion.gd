extends SceneTree
## 在 Godot 的透明视口中逐帧渲染角色。只写 motion 目录，保留原始待机和行走。
const Pose = preload("res://scripts/player/poses.gd")
const Anim = preload("res://components/frame_anim.gd")
const OUTPUT := "res://assets/art/player/motion/"
const SCALE := 2
var stage: SubViewport
var rig: Node2D
var key: String
var index: int
var helmet := preload("res://assets/art/player/retained/idle_1.png")
const INK := Color("090912")
const CAPE := Color("726768")
const DARK := Color("49434b")
const TRIM := Color("817675")

func _initialize() -> void:
	call_deferred("_bake")

func _bake() -> void:
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	stage = SubViewport.new()
	stage.transparent_bg = true
	stage.size = Anim.FRAME_CANVAS * SCALE
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	rig = Node2D.new()
	stage.add_child(rig)
	rig.position = Pose.ORIGIN * SCALE
	rig.scale = Vector2.ONE * SCALE
	rig.draw.connect(_pose)
	var baked := 0
	for clip in Anim.SHEETS:
		key = clip
		for i in range(Anim.SHEETS[key].count):
			index = i
			var source := Anim.frame_path(key,index)
			if not source.begins_with(OUTPUT+key+"_"):
				continue
			rig.queue_redraw()
			await RenderingServer.frame_post_draw
			var img := stage.get_texture().get_image()
			img.resize(Anim.FRAME_CANVAS.x,Anim.FRAME_CANVAS.y,Image.INTERPOLATE_BILINEAR)
			img.fix_alpha_edges()
			if img.save_png(source) != OK:
				quit(1)
				return
			baked += 1
	print("Motion frames ",baked)
	quit()

func _poly(points: Array, color: Color) -> void:
	rig.draw_colored_polygon(PackedVector2Array(points),color)

func _limb(a: Vector2, b: Vector2, c: Vector2, radius: float, color: Color) -> void:
	var up := (b-a).normalized().orthogonal()*radius
	var low := (c-b).normalized().orthogonal()*radius*0.77
	_poly([a+up,b+up*0.78,b-up*0.78,a-up],color)
	rig.draw_circle(b,radius*0.78,color)
	var end := Vector2(1.7,0) if radius>10 else low*0.15
	_poly([b+low,c+end,c-end,b-low],color)

func _leg(hip: Vector2, toe: Vector2, color: Color) -> void:
	var mid := hip.lerp(toe,0.49)
	var bend := sqrt(maxf(0,37.0*37.0-hip.distance_squared_to(toe)*0.25))
	var knee := mid+(toe-hip).normalized().orthogonal()*bend
	_limb(hip,knee,toe,12.5,color)

func _cape(p: Vector2, lift: float, ripple: float) -> void:
	# 衣领固定，越接近下摆越滞后。每个缺口始终使用原来的布边序号。
	var tail := Vector2(-57,99).rotated(lift*1.13)+Vector2(-5,ripple)
	var seam := Vector2(10,98).rotated(lift*0.94)+Vector2(0,ripple*0.52)
	var rear := p+Vector2(-25,-13)
	var front := p+Vector2(25,-6)
	var a := p+tail
	var b := p+seam
	var fringe: Array = []
	for pair in [[0,0],[0.14,5],[0.23,1],[0.26,17],[0.28,1],[0.59,3],[0.65,22],[0.68,6],[0.81,3],[0.89,15],[1,1]]:
		var u := float(pair[0])
		var end := a.lerp(b,u)
		fringe.append(end+end.direction_to(rear.lerp(front,u))*float(pair[1]))
	var edge := rear.lerp(a,0.54)+Vector2(3,-4)
	_poly([rear,edge]+fringe+[front],CAPE)
	_poly([rear,edge,a,edge+Vector2(6,3)],Color("665c60"))
	_poly([front,b,front.lerp(b,0.72)+Vector2(-6,0)],Color("645960"))
	_poly([p+Vector2(-26,-24),p+Vector2(29,-17),p+Vector2(36,-7),front,p+Vector2(-33,-8)],DARK)
	_poly([p+Vector2(-31,-15),p+Vector2(27,-7),p+Vector2(34,-11),p+Vector2(24,1),p+Vector2(-29,-10)],TRIM)

func _head(at: Vector2, angle: float) -> void:
	# 将原稿头盔作为刚性部件，保留角尖、面罩和眼睛。绕颈部旋转。
	var vertices := PackedVector2Array()
	var uv := PackedVector2Array()
	for point in [Vector2(226,140),Vector2(333,140),Vector2(333,263),Vector2(308,270),Vector2(282,269),Vector2(229,257)]:
		uv.append(point/helmet.get_size())
		vertices.append(at+(point-Vector2(275,267)).rotated(angle))
	rig.draw_polygon(vertices,PackedColorArray([Color.WHITE]),uv,helmet)

func _pose() -> void:
	var i := index
	var root_at := Vector2.ZERO
	var tilt := 0.0
	var lift := 0.0
	var ripple := 0.0
	var left := Vector2(-9,124.8)
	var right := Vector2(12,124.8)
	var reach := Pose.grip(key,i)
	var arm := Vector2(34,42)
	match key:
		"run":
			var phase := TAU*i/8
			var drive := cos(phase)
			left = Vector2(-8+drive*30,124.8-maxf(0,sin(phase))*29)
			right = Vector2(9-drive*30,124.8-maxf(0,-sin(phase))*29)
			root_at = Vector2(6,6+cos(phase*2)*2)
			tilt = 0.094
			lift = 0.52+0.046*sin(phase*2-0.8)
			ripple = 5*sin(phase*2-1.3)
			arm = Vector2(30-drive*10,40)
		"dash":
			root_at = Vector2(12,14)
			tilt = 0.27
			left = Vector2(-46,120)
			right = Vector2(28,119)
			lift = 1.03
			ripple = sin(i*PI/2)*6
		"jump_start","jump_land":
			var fold := float([0,12,23,9][i] if key=="jump_start" else [13,27,11,0][i])
			root_at = Vector2(fold*0.22,fold)
			tilt = fold*0.008
			left.x -= fold*0.6
			right.x += fold*0.33
			lift = fold*0.014 + (0.41 if key=="jump_land" and i==0 else 0.0)
		"jump_rise","jump_apex","jump_fall":
			var phase := i + (0 if key=="jump_rise" else 4 if key=="jump_apex" else 8)
			var tuck := sin(clampf(phase/9.0,0,1)*PI)
			root_at = Vector2(4,-2)
			tilt = -0.085+phase*0.019
			left = Vector2(-14-tuck*14,120-43*tuck)
			right = Vector2(12+23*tuck,115-57*tuck-28*smoothstep(5,9,phase))
			lift = 0.12+smoothstep(0,9,phase)*0.99
			ripple = sin(phase*1.65)*5
			arm = Vector2(39+12*tuck,33-tuck*24)
		"hurt":
			var kick := float([0,0.5,1,0.92,0.74,0.42,0.18,0][i])
			root_at = Vector2(-13*kick,10*kick)
			tilt = -0.22*kick
			lift = kick*0.44
			right.x += kick*17
		_:
			var air := key=="attack_air"
			var strength := float([0,0.5,1,0.7,0.33,0][i] if air else [0,0.34,0.68,1,0.88,0.42,0][i])
			var drive := float([0,-5,-7,14,10,4,0][i])
			if air:
				root_at = Vector2(4,5)
				left = Vector2(-25,104)
				right = Vector2(0,77)
				lift = 0.96
				tilt = 0.14*strength
			else:
				root_at = Vector2(drive,10*strength)
				left.x -= strength*17
				right.x += strength*26
				lift = 0.53*strength
				tilt = 0.13*strength
				if key=="attack_rise":
					tilt = -0.10*strength
			arm = Vector2(reach.x,reach.y)
	var neck := root_at+Vector2(tilt*32,-24)
	_leg(root_at+Vector2(-10,51),left,Color("12121a"))
	_leg(root_at+Vector2(9,51),right,INK)
	_poly([neck+Vector2(-24,0),neck+Vector2(24,0),root_at+Vector2(20,59),root_at+Vector2(-21,59)],INK)
	_poly([neck+Vector2(19,4),neck+Vector2(30,6),root_at+Vector2(42,84-lift*65),root_at+Vector2(32,92-lift*70)],DARK)
	var shoulder := root_at+Vector2(15,-5)
	var elbow := shoulder.lerp(arm,0.5)+Vector2(6,8)
	_limb(shoulder,elbow,arm,8.6,INK)
	rig.draw_circle(arm,4.4,INK)
	_cape(root_at,lift,ripple)
	_head(neck,tilt)
