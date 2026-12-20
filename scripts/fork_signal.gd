extends RefCounted

# The two heads cover the rising lanes. The pole stands beside the lower
# station road, which bypasses their stop bar.
const Art = preload("res://scripts/art.gd")
const GALVANIZED := Color("#858b8b")
const COLLAR := Color("#485158")
const HOUSING := Color("#181e21")
const CABLE := Color("#353a40")
const LIT := [Color("#08db95"),Color("#ffb523"),Color("#ff291d")]
const DARK := Color("#192224")

static func build(scene,station: float) -> void:
	var saved: Transform3D=scene.mount
	var road=scene.city
	var pole: Vector3=road.spot(station,2.44)
	var basis:=Basis.looking_at(road.forward(road.marks[5]-16))
	scene.mount=Transform3D(basis,pole)
	var lenses:=Node3D.new()
	lenses.name="FlyoverSignals"
	scene.world.add_child(lenses)
	lenses.transform=scene.mount
	# The road curves away from the ramp under this arm. Project the two
	# lane centres back onto the straight approach to space the lanterns.
	var left: float=(road.spot(station,road.ramp_lane(station,0))-pole).dot(basis.x)
	var right: float=(road.spot(station,road.ramp_lane(station,1))-pole).dot(basis.x)
	_mast(scene)
	var end:=left-.61
	_arm(scene,end,1.1)
	for x in [left,right]:
		var at:=_arm_point(x/end,end,1.1)
		_head(scene,lenses,at)
	var board_x:=left+1.23
	var board:=_arm_point(board_x/end,end,1.1)+Vector3(0,-.04,.12)
	scene.block(board,Vector3(1.04,.90,.08),COLLAR)
	scene.block(board+Vector3(0,0,.05),Vector3(.99,.85,.04),Color("#ffb731"))
	scene.text("신호준수",board+Vector3(0,0,.08),.245,Color("#371f19"))
	# The second cantilever angles away over the vehicles facing us.
	_rear_arm(scene,right-1.1)
	scene.mount=road.frame(station-2).translated_local(Vector3(2.87,0,0))
	_streetlight(scene)
	set_phase(scene,0)
	scene.mount=saved

static func _mast(scene) -> void:
	for angle in [0.0,PI*.25]:
		scene.block(Vector3(0,3.84,0),Vector3(.206,7.68,.206),GALVANIZED,angle)
		scene.block(Vector3(0,.54,0),Vector3(.31,1.08,.31),COLLAR,angle)
	for y in [1.1,4.94,5.87,6.08,7.62]:
		scene.block(Vector3(0,y,0),Vector3(.29,.083,.29),COLLAR)
	scene.block(Vector3(0,7.7,0),Vector3(.29,.15,.29),GALVANIZED,0,true)
	# Street-name plate below the joint.
	scene.block(Vector3(-1.04,4.99,0),Vector3(2.1,.065,.094),COLLAR)
	scene.block(Vector3(-1.19,4.63,0),Vector3(1.8,.55,.08),Color("#f5f4e8"))
	scene.block(Vector3(-1.19,4.63,.047),Vector3(1.76,.51,.026),Color("#143e74"))
	scene.text("떡 전 골 로",Vector3(-1.32,4.735,.07),.229)
	scene.text("Tteokjeongol-ro",Vector3(-1.32,4.508,.07),.172)
	scene.text("154",Vector3(-.50,4.77,.07),.115)
	scene.text("↑",Vector3(-.50,4.63,.07),.136)
	scene.text("2",Vector3(-.50,4.49,.07),.115)

static func _streetlight(scene) -> void:
	# Galvanised standard with a pedestrian lantern above the wall mural.
	var silver:=Color("#afb4b5")
	for angle in [0.0,PI*.25]:
		scene.block(Vector3(0,4.58,0),Vector3(.15,9.16,.15),silver,angle)
		scene.block(Vector3(0,1.65,0),Vector3(.213,3.3,.213),GALVANIZED,angle)
	for i in 5:
		scene.block(Vector3(0,3.26+i*.073,0),Vector3(.27,.035,.27),silver)
	scene.span(Vector3(0,8.93,0),Vector3(-.72,9.29,0),.089,.098,silver)
	scene.block(Vector3(-1.74,9.29,0),Vector3(2.1,.11,.083),silver)
	scene.block(Vector3(-2.8,9.22,0),Vector3(1.16,.195,.55),GALVANIZED,0,true)
	scene.block(Vector3(-2.8,9.16,0),Vector3(1.04,.093,.51),Color("#dddaca"),0,true)
	scene.block(Vector3(.44,6.48,0),Vector3(.89,.075,.086),COLLAR)
	scene.span(Vector3(0,6.17,0),Vector3(.61,6.48,0),.069,.069,COLLAR)
	scene.block(Vector3(.81,6.35,0),Vector3(.06,.29,.06),COLLAR)
	scene.block(Vector3(.81,6.19,0),Vector3(.68,.19,.68),COLLAR,0,true)
	scene.block(Vector3(.81,6,0),Vector3(.43,.38,.43),Color("#dddaca"),0,true)
	for x in [-.19,.19]:
		scene.block(Vector3(.81+x,6,0),Vector3(.029,.34,.028),COLLAR)
	scene.block(Vector3(.81,5.84,0),Vector3(.43,.055,.43),COLLAR,0,true)

static func _arm_point(t: float,end: float,depth: float) -> Vector3:
	return Vector3(end*t,5.94+.19*sin(PI*t),depth*t)

static func _arm(scene,end: float,depth: float) -> void:
	for k in 6:
		var a:=_arm_point(k/6.0,end,depth)
		var b:=_arm_point((k+1)/6.0,end,depth)
		var diameter:=lerpf(.145,.073,k/5.0)
		scene.span(a,b,diameter,diameter,GALVANIZED)
		if k in [2,5]:
			scene.span(Vector3(0,7.58,0),b,.017,.017,CABLE)

static func _head(scene,lenses: Node3D,at: Vector3) -> void:
	var centre:=at-Vector3.UP*.284
	for dir in [-1,1]:
		scene.block(at+Vector3(dir*.39,-.074,0),Vector3(.067,.24,.075),COLLAR)
	scene.block(centre,Vector3(1.18,.438,.242),HOUSING)
	scene.block(centre+Vector3(0,.213,.09),Vector3(1.2,.045,.38),CABLE)
	for i in 3:
		var x: float=(1-i)*.38
		scene.block(centre+Vector3(x,0,.12),Vector3(.364,.364,.065),CABLE,0,true)
		scene.block(centre+Vector3(x,.175,.245),Vector3(.35,.037,.28),HOUSING)
		var bulb:=Art.oval(lenses,centre+Vector3(x,0,.153),Vector3(.30,.30,.088),DARK)
		bulb.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bulb.visibility_range_end=290
		scene.fork_lamps.append(bulb)

static func _rear_arm(scene,end: float) -> void:
	var saved: Transform3D=scene.mount
	var depth:=-5.6
	_arm(scene,end,depth)
	var yaw:=-atan(depth/end)
	for t in [.74,.94]:
		var pos:=_arm_point(t,end,depth)
		scene.mount=saved.translated_local(pos).rotated_local(Vector3.UP,yaw)
		scene.block(Vector3(0,-.29,0),Vector3(1.18,.438,.26),HOUSING)
		for side in [-1,1]:
			scene.block(Vector3(side*.42,-.07,0),Vector3(.072,.28,.096),GALVANIZED)
		for x in [-.38,0,.38]:
			scene.block(Vector3(x,-.116,-.21),Vector3(.35,.059,.26),CABLE)
	scene.mount=saved.translated_local(_arm_point(.56,end,depth)).rotated_local(Vector3.UP,yaw)
	scene.block(Vector3(0,0,-.103),Vector3(.92,.92,.085),GALVANIZED,0,true)
	scene.block(Vector3(1.06,0,-.103),Vector3(.87,.77,.071),GALVANIZED)
	for x in [0,1.06]:
		scene.block(Vector3(x,0,-.054),Vector3(.075,.68,.044),COLLAR)
	scene.mount=saved

static func set_phase(scene,phase: int) -> void:
	if scene.fork_lamps.is_empty(): return
	var off:=Art.material(DARK)
	if scene.fork_lamps[phase].material_override!=off: return
	var on:=Art.emissive(LIT[phase],1.25)
	for i in scene.fork_lamps.size():
		var lamp: MeshInstance3D=scene.fork_lamps[i]
		var mat:=on if phase==i%3 else off
		if lamp.material_override!=mat: lamp.material_override=mat
