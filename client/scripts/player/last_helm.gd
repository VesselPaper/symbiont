extends RigidBody2D
## 只有空头盔留在现场，刚体不与玩家、敌人或物品感应区相撞。
const IRON=preload("res://assets/art/player/folio/hollow_helm.png")
const PIVOT:=Vector2(145,244)
const RATIO:=.075
var touched:=false
var still:=0.
var knocks:=0

func throw_from(origin:Vector2,side:int)->void:
	name="FallenHelm"
	add_to_group("lost_helm")
	collision_layer=0
	collision_mask=1
	z_index=6
	mass=.83
	gravity_scale=.77
	linear_damp=.82
	angular_damp=1.35
	contact_monitor=true
	max_contacts_reported=5
	continuous_cd=RigidBody2D.CCD_MODE_CAST_SHAPE
	var iron:=PhysicsMaterial.new()
	iron.bounce=.33
	iron.friction=.81
	physics_material_override=iron
	var hull:=ConvexPolygonShape2D.new()
	var points:=PackedVector2Array()
	for v in [Vector2(23,253),Vector2(37,152),Vector2(74,33),Vector2(171,65),Vector2(236,152),Vector2(269,236),Vector2(269,323),Vector2(237,332),Vector2(31,332)]:
		points.append((v-PIVOT)*RATIO*Vector2(side,1))
	hull.points=points
	var shape:=CollisionShape2D.new()
	shape.shape=hull
	add_child(shape)
	var shell:=Sprite2D.new()
	shell.name="ColdIron"
	shell.texture=IRON
	shell.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	shell.centered=false
	shell.offset=-PIVOT
	shell.scale=Vector2(side,1)*RATIO
	shell.modulate=Color("94a6c5")
	add_child(shell)
	position=origin
	rotation=-1.22*side
	linear_velocity=Vector2(-58*side,-119)
	angular_velocity=-4.8*side
	body_entered.connect(_contact)

func _contact(_body:Node)->void:
	touched=true
	if knocks<3:
		GameManager.play_sfx("helm",-6.-6.*knocks,1.14-.095*knocks)
		knocks+=1

func _physics_process(dt:float)->void:
	if touched and linear_velocity.length()<2.8 and absf(angular_velocity)<.3:
		still+=dt
		if still>.18:
			sleeping=true
			set_physics_process(false)
	else:still=0
