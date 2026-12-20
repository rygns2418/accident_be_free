extends CharacterBody3D

const Art = preload("res://scripts/art.gd")
const COAT := Color("#dc7132")
const CUFF := Color("#ae4922")
const DENIM := Color("#293749")
const SKIN := Color("#dda279")
const HAIR := Color("#35272a")
const BAG := Color("#244251")
const SHOE := Color("#ebe3cf")

var spine: Node3D
var head: Node3D
var thighs: Array[Node3D] = []
var knees: Array[Node3D] = []
var arms: Array[Node3D] = []

func _ready() -> void:
	collision_layer = 2
	collision_mask = 4
	var hit := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = .27
	capsule.height = 1.71
	hit.shape = capsule
	hit.position.y = .86
	add_child(hit)
	rotation.y = -PI*.5
	if DisplayServer.get_name()=="headless": return
	spine=Node3D.new()
	head=Node3D.new()
	add_child(spine)
	Art.oval(spine,Vector3(0,.076,0),Vector3(.353,.25,.25),DENIM)
	Art.shell(spine,[Vector4(.198,.036,.151,.01),Vector4(.176,.295,.132,0),
		Vector4(.205,.49,.132,0),Vector4(.138,.55,.107,0)],COAT)
	Art.oval(spine,Vector3(0,.52,.074),Vector3(.39,.193,.274),CUFF)
	Art.oval(spine,Vector3(0,.555,0),Vector3(.148,.2,.139),SKIN)
	Art.box(spine,Vector3(0,.263,-.142),Vector3(.016,.43,.018),CUFF)
	# Backpack with webbing over both shoulders.
	Art.shell(spine,[Vector4(.119,.078,.076,.209),Vector4(.166,.148,.103,.209),
		Vector4(.16,.389,.101,.192),Vector4(.113,.472,.087,.171)],BAG)
	Art.oval(spine,Vector3(0,.197,.305),Vector3(.26,.186,.073),BAG.lightened(.09))
	spine.add_child(head)
	head.position.y = .694
	Art.oval(head,Vector3(0,0,-.013),Vector3(.21,.271,.231),SKIN)
	Art.oval(head,Vector3(0,-.013,-.126),Vector3(.046,.053,.047),SKIN)
	Art.oval(head,Vector3(0,.025,.034),Vector3(.231,.249,.216),HAIR)
	Art.oval(head,Vector3(0,.091,-.023),Vector3(.243,.157,.264),HAIR)
	for side: float in [-1.,1.]:
		Art.oval(head,Vector3(side*.103,-.015,-.015),Vector3(.032,.055,.036),SKIN)
		Art.oval(head,Vector3(side*.064,.012,-.102),Vector3(.017,.016,.021),HAIR)
		Art.box(spine,Vector3(side*.145,.423,-.105),Vector3(.049,.256,.049),BAG).rotation.x=.36
		var arm := Node3D.new()
		arm.position = Vector3(side*.218,.463,0)
		spine.add_child(arm)
		arms.append(arm)
		Art.oval(arm,Vector3(0,-.108,0),Vector3(.131,.365,.143),COAT)
		Art.oval(arm,Vector3(0,-.355,-.069),Vector3(.109,.32,.12),COAT).rotation.x=.53
		Art.oval(arm,Vector3(0,-.474,-.14),Vector3(.113,.068,.11),CUFF).rotation.x=.53
		Art.oval(arm,Vector3(0,-.539,-.181),Vector3(.092,.147,.091),SKIN).rotation.x=.53
		var leg := Node3D.new()
		leg.position.x=side*.092
		add_child(leg)
		thighs.append(leg)
		Art.oval(leg,Vector3(0,-.183,0),Vector3(.166,.47,.18),DENIM)
		var knee := Node3D.new()
		knee.position.y=-.39
		leg.add_child(knee)
		knees.append(knee)
		Art.oval(knee,Vector3(0,-.18,0),Vector3(.133,.46,.153),DENIM)
		Art.oval(knee,Vector3(0,-.39,-.06),Vector3(.141,.119,.266),SHOE)
		Art.oval(knee,Vector3(0,-.421,-.066),Vector3(.149,.059,.283),BAG)
	var shadow := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(.97,1.47)
	shadow.mesh = plane
	shadow.position.y = .051
	shadow.material_override = Art.ground_shadow()
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)

# Local -Z is forward. Drive the limbs from distance so replay seeks have
# the same foot placement as a live pass, even while stepping up the curb.
func stride(distance: float, weight: float) -> void:
	if thighs.is_empty(): return
	var phase := TAU*distance/1.64
	var hip := .84-.048*pow(sin(phase),2)*weight
	spine.position.y=hip
	spine.rotation=Vector3(-.06*weight,.095*sin(phase)*weight,.027*cos(phase)*weight)
	head.rotation.y=-spine.rotation.y-.37*smoothstep(6.4,8.4,distance)*(1-smoothstep(10.2,11.7,distance))
	for i in 2:
		var p := phase+i*PI
		var lift := maxf(0.0,cos(p))*weight
		var swing := sin(p)*weight
		var bend := .10+.76*lift
		thighs[i].position.y=hip
		thighs[i].rotation.x=.46*swing+bend*.5
		knees[i].rotation.x=-bend
		arms[i].rotation.x=-.38*swing-.12
