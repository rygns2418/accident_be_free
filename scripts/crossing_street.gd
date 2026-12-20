extends "res://scripts/street.gd"

# Local metres. The right-turn lane approaches along -Z and exits along +X.
const LANE := 3.5
const START_Z := 60.0
const STOP_Z := 4.5
const WALK_Z := 1.0
const CURB_X := LANE*.5
const MEDIAN_X := CURB_X-3*LANE
const WEST := MEDIAN_X-3*LANE
const EXIT_Z := -7.5
const SOUTH := EXIT_Z+LANE*.5
const MEDIAN_Z := SOUTH-2*LANE
const NORTH := MEDIAN_Z-2*LANE
const CROSS_X := 8.5
const GOAL_X := 36.0
const CORNER := 4.5
const STEEL := Color("#505b62")
const BLACK := Color("#192329")

var red_led := _led(Color("#ff0000"))
var green_led := _led(Color("#00ff08"))
var walk_lights: Array[Node3D] = []
var wait_lights: Array[Node3D] = []

static func _led(tint: Color) -> StandardMaterial3D:
	# Keep the red and green states legible through the daytime fog. Separate
	# emissive parts also remain outside the static pavement and prop batches.
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = tint
	mat.disable_fog = true
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = .2
	return mat

func build(stage: int) -> void:
	stage_index = stage
	start = Vector3(0, 0, START_Z)
	goal = Vector3(GOAL_X, 0, EXIT_Z)
	cross_z = EXIT_Z
	turn_entry=RoadSpan.new(Vector2(0,START_Z),Vector2(0,NORTH))
	for x in [-LANE*.5,-LANE*1.5]:
		lane_dividers.append(RoadSpan.new(Vector2(x,START_Z),Vector2(x,WALK_Z+2)))
	var exit_line:=EXIT_Z-LANE*.5
	lane_dividers.append(RoadSpan.new(Vector2(CROSS_X+2,exit_line),Vector2(GOAL_X,exit_line)))
	signal_red = true
	build_sky(135)
	road(Vector3(MEDIAN_X,-.05,MEDIAN_Z),Vector3(330,.1,330))
	for sx: float in [-1.0,1.0]:
		for sz: float in [-1.0,1.0]:
			var corner := Vector3(CURB_X if sx>0 else WEST,0,SOUTH if sz>0 else NORTH)
			_sidewalk(corner,sx,sz)
			if DisplayServer.get_name()!="headless":
				_block(corner,sx,sz)
	if DisplayServer.get_name()!="headless":
		_skyline()
	_approach(Vector3(CURB_X,0,WALK_Z),0,3)
	_approach(Vector3(WEST,0,2*MEDIAN_Z-WALK_Z),PI,3)
	_approach(Vector3(CROSS_X,0,NORTH),PI/2,2)
	_approach(Vector3(2*MEDIAN_X-CROSS_X,0,SOUTH),-PI/2,2)
	set_walk_signal(true)
	_destination()

func set_walk_signal(green: bool) -> void:
	# The red lenses facing the four vehicle queues stay on during the turn.
	for light in walk_lights: light.visible = green
	for light in wait_lights: light.visible = not green

func _sidewalk(origin: Vector3, sx: float, sz: float) -> void:
	# Draw the stone kerb and build its collision hull from the same arc.
	var points := PackedVector3Array([origin+Vector3(0,0,sz*145)])
	for i in 13:
		var t := i*PI/24.0
		points.append(origin+Vector3(sx*(1.0-cos(t)),0,sz*(1.0-sin(t)))*CORNER)
	points.append(origin+Vector3(sx*145,0,0))
	if sx*sz<0: points.reverse()
	var pavers := SurfaceTool.new()
	pavers.begin(Mesh.PRIMITIVE_TRIANGLES)
	var back := origin+Vector3(sx*145,0,sz*145)
	for i in range(1,points.size()):
		var a := points[i-1]
		var b := points[i]
		sloped_strip(a+Vector3.UP*.08,b+Vector3.UP*.08,.17,.18,Color("#c4c1b8"))
		for p: Vector3 in [back,a,b]:
			pavers.set_normal(Vector3.UP)
			pavers.add_vertex(p+Vector3.UP*.16)
	var path := MeshInstance3D.new()
	path.mesh = pavers.commit()
	pave(path,WALK,1)
	add_child(path)
	var vertices := PackedVector3Array()
	points.append(back)
	for p in points:
		vertices.append(p)
		vertices.append(p+Vector3.UP*.16)
	var body := StaticBody3D.new()
	var hit := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	hull.points = vertices
	hit.shape = hull
	body.add_child(hit)
	add_child(body)

# On each arm the origin is the right end of the crossing. +Z faces waiting
# drivers, so the stop bar and longitudinal paint never run through the zebra.
func _approach(origin: Vector3, yaw: float, lanes: int) -> void:
	var arm := Node3D.new()
	arm.position = origin
	arm.rotation.y = yaw
	add_child(arm)
	var half := lanes*LANE
	var stop := STOP_Z-WALK_Z
	var bars := roundi(2*half)
	for i in bars:
		Art.box(arm,Vector3(-i-.5,.012,0),Vector3(.5,.018,4),PAINT)
	Art.box(arm,Vector3(-half*.5,.012,stop),Vector3(half-.5,.018,.45),PAINT)
	for side: float in [-1.0,1.0]:
		Art.box(arm,Vector3(-half+side*.14,.012,67),Vector3(.13,.018,129.4),AMBER)
		Art.box(arm,Vector3(-half+side*(half-.26),.012,67),Vector3(.12,.018,129.4),AMBER)
		for k in range(1,lanes):
			var x := -half+side*k*LANE
			if side>0:
				Art.box(arm,Vector3(x,.012,stop+10.15),Vector3(.14,.018,19.7),PAINT)
			for z in range(28 if side>0 else 5,130,8):
				Art.box(arm,Vector3(x,.012,z),Vector3(.14,.018,3),PAINT)
		_walk_post(arm,-half+side*(half+.56),side)
	for i in lanes:
		var x := -(i+.5)*LANE
		for z in [12,42]:
			if i==0:
				_turn_arrow(arm,z)
			else:
				arrow(arm.transform*Vector3(x,0,z),yaw)
	_mast(arm,half,lanes)

func _turn_arrow(arm: Node3D, z: float) -> void:
	# A bent shaft instead of a straight arrow rotated across the lane.
	Art.box(arm,Vector3(-2.22,.012,z+.42),Vector3(.22,.018,3.45),PAINT)
	Art.box(arm,Vector3(-1.54,.012,z-1.25),Vector3(1.58,.018,.23),PAINT)
	for side: float in [-1.0,1.0]:
		var wing := Art.box(arm,Vector3(-1.15,.012,z-1.25+side*.40),Vector3(.22,.018,1.36),PAINT)
		wing.rotation.y = -side*.88

func _mast(arm: Node3D, half: float, lanes: int) -> void:
	# Mounted across the intersection from the queue it controls.
	var pole := Node3D.new()
	pole.position = Vector3(-half*2-.8,0,2.95)
	pole.rotation.y = PI
	arm.add_child(pole)
	Art.box(pole,Vector3(0,3.15,0),Vector3(.19,6.3,.19),STEEL)
	Art.box(pole,Vector3(0,.65,0),Vector3(.31,1.26,.31),Color("#888d89"))
	Art.box(pole,Vector3(-half*.5,6,0),Vector3(half+.5,.16,.17),STEEL)
	var heads := [2.65,9.5] if lanes==3 else [5.8]
	for x: float in heads:
		Art.box(pole,Vector3(-x,5.84,0),Vector3(.09,.46,.11),STEEL)
		Art.box(pole,Vector3(-x,5.38,0),Vector3(1.81,.65,.24),BLACK)
		for i in 3:
			var center := Vector3(-x+(i-1)*.55,5.38,.13)
			Art.box(pole,center+Vector3(0,.245,.09),Vector3(.46,.04,.28),BLACK)
			var lens := Art.oval(pole,center,Vector3(.46,.46,.09),Color("#273037"))
			if i==0: lens.material_override = red_led
	var sign := Vector3(-6.1 if lanes==3 else -2.6,5.42,0)
	for dx in [-.86,.86]:
		Art.box(pole,sign+Vector3(dx,.45,0),Vector3(.065,.32,.06),STEEL)
	Art.box(pole,sign,Vector3(3.15,.68,.075),Color("#235488"))
	Art.sign_text(pole,"서림로" if lanes==3 else "한빛로",sign+Vector3(0,.10,.048),.34,Color.WHITE)
	Art.sign_text(pole,"Seorim-ro" if lanes==3 else "Hanbit-ro",sign+Vector3(0,-.185,.048),.16,PAINT)

func _walk_post(arm: Node3D, x: float, side: float) -> void:
	var post := Node3D.new()
	post.position = Vector3(x,0,-1.82)
	# Both faces look along the crossing, not up the vehicle approach.
	post.rotation.y = -side*PI/2
	arm.add_child(post)
	Art.box(post,Vector3(0,1.7,0),Vector3(.11,3.4,.11),STEEL)
	Art.box(post,Vector3(0,2.85,.12),Vector3(.56,1.06,.20),BLACK)
	for lip in [-.25,.25]:
		Art.box(post,Vector3(lip,2.85,.255),Vector3(.034,1,.08),BLACK)
	for walk in [false,true]:
		var y := 2.60 if walk else 3.10
		Art.box(post,Vector3(0,y+.221,.31),Vector3(.49,.03,.19),BLACK)
		Art.oval(post,Vector3(0,y,.22),Vector3(.426,.426,.045),Color("#101818"))
		var icon := Node3D.new()
		post.add_child(icon)
		icon.position = Vector3(0,y,.25)
		var lit := green_led if walk else red_led
		Art.oval(icon,Vector3(0,.121,0),Vector3(.078,.078,.02),Color.WHITE).material_override = lit
		Art.box(icon,Vector3(0,.014,0),Vector3(.077,.118,.014),Color.WHITE).material_override = lit
		for k: float in [-1.0,1.0]:
			var leg := Art.box(icon,Vector3(k*(.065 if walk else .022),-.096,0),Vector3(.029,.145,.013),Color.WHITE)
			leg.material_override = lit
			leg.rotation.z = k*.65 if walk else 0.0
			var hand := Art.box(icon,Vector3(k*(.077 if walk else .052),.018,0),Vector3(.024,.113,.013),Color.WHITE)
			hand.material_override = lit
			hand.rotation.z = k*.84 if walk else 0.0
		if walk: walk_lights.append(icon)
		else: wait_lights.append(icon)
	# Tactile paving and flexible bollards leave the crossing itself open.
	for i in 10:
		Art.box(arm,Vector3(x,.166,-1.35+i*.30),Vector3(.45,.018,.286),Color("#e4ae36"))
	for z in [-1.97,2.03]:
		Art.box(arm,Vector3(x+side*.65,.60,z),Vector3(.11,.88,.11),STEEL)
		Art.box(arm,Vector3(x+side*.65,.9,z),Vector3(.12,.12,.12),AMBER)

func _destination() -> void:
	var marker := Node3D.new()
	marker.position = goal
	marker.rotation.y = -PI/2
	add_child(marker)
	for side: float in [-1.0,1.0]:
		Art.box(marker,Vector3(side*1.30,.015,0),Vector3(.14,.021,10),GOAL)
		Art.box(marker,Vector3(0,.015,side*4.94),Vector3(2.74,.021,.12),GOAL)
		for z in [-2,0,2]:
			var chev := Art.box(marker,Vector3(side*.37,.015,z),Vector3(.16,.021,1.06),GOAL)
			chev.rotation.y = side*.71
	Art.box(marker,Vector3(3,1.65,0),Vector3(.095,3.3,.095),STEEL)
	Art.box(marker,Vector3(3,2.95,0),Vector3(2.3,.73,.09),Color("#226154"))
	Art.sign_text(marker,"도착 구역",Vector3(3,2.95,.06),.34,PAINT)

func _skyline() -> void:
	# Distant apartment rows follow the end of each street. The alternating
	# setbacks leave a corridor between the shops and the taller blocks.
	var center := Vector3(MEDIAN_X,0,MEDIAN_Z)
	for direction in [Vector3.FORWARD,Vector3.RIGHT,Vector3.BACK,Vector3.LEFT]:
		var side: Vector3 = direction.cross(Vector3.UP)
		var half := LANE*(3 if direction.x==0.0 else 2)
		for flank: float in [-1.0,1.0]:
			var verge := center+side*flank*(half+2.3)
			for d in range(89,149,9):
				tree(verge+direction*d)
			for i in 2:
				var distance := 101.0+37*i+flank*6
				var h := 36.0+13*sin(flank*2.0+i*4.0+direction.x)
				var base: Vector3 = verge+direction*distance+side*flank*(11.5-i*2)
				var tone := Color("#a1aebb") if i==1 else Color("#c8c5ba")
				apartment(base+Vector3.UP*h*.5,Vector3(15,h,15),tone)
				Art.box(self,base+Vector3.UP*h*.53,Vector3(15.15,1.35,15.15),tone.darkened(.24))

func _block(origin: Vector3, sx: float, sz: float) -> void:
	var index := (2 if sx<0 else 0)+(3 if sz<0 else 0)
	# The first shop faces both roads. Keep the two kerb ramps at the corner
	# unobstructed and start the planting beyond the crossing on each arm.
	for i in 6:
		var z := sz*(11.7+12*i)
		shop(origin+Vector3(sx*11.1,0,z),-sx*PI/2,index+i,11.73,7.9+sin(i+index))
		if i>0:
			shop(origin+Vector3(sx*(11+12*i),0,sz*11.3),PI if sz>0 else 0,index+i+3,11.7,8.4+cos(i))
		var d := 14.0+i*11.9
		s5_tree(origin+Vector3(sx*2.65,.16,sz*d),i+index)
		s5_tree(origin+Vector3(sx*d,.16,sz*1.76),i+index+1)
		if i%2==0:
			lamp_post(origin+Vector3(sx*.93,.16,sz*(d+5.6)))
			lamp_post(origin+Vector3(sx*(d+5.6),.16,sz*.93))
		var high := 37.0+13*cos(i*2+index)
		var wall := Color("#c6c8c4") if i%2==0 else Color("#e2daca")
		apartment(origin+Vector3(sx*37,high*.5,sz*(12+i*21)),Vector3(14,high,18),wall)
		apartment(origin+Vector3(sx*(63+i*21),high*.5,sz*31),Vector3(17,high,13),wall)
	var flank := Node3D.new()
	flank.position = origin+Vector3(sx*11.1,0,sz*5.82)
	flank.rotation.y = PI if sz>0 else 0
	add_child(flank)
	var accent := Color(AWNINGS[index])
	Art.box(flank,Vector3(0,3.05,0),Vector3(10.88,.9,.19),accent)
	Art.sign_text(flank,SHOP_NAMES[index],Vector3(0,3.06,.105),.48,PAINT)
	Art.box(flank,Vector3(0,2.45,.37),Vector3(10.85,.16,.94),accent.lightened(.13))
	for x in [-4,-2,0,2,4]:
		Art.box(flank,Vector3(x,1.34,0),Vector3(1.85,2.06,.12),Color("#384f58"))
		Art.box(flank,Vector3(x,5.33,0),Vector3(1.53,1.64,.1),Color("#617682"))
		Art.box(flank,Vector3(x,5.33,.06),Vector3(.07,1.64,.07),STEEL)
		Art.box(flank,Vector3(x,4.51,.08),Vector3(1.65,.13,.24),PAINT)
	for i in 4:
		var d := sz*(12+i*2.4)
		Art.box(self,origin+Vector3(sx*.46,.64,d),Vector3(.082,1,.082),STEEL)
		if i>0:
			for y in [.45,.79,1.09]:
				Art.box(self,origin+Vector3(sx*.46,y,d-sz*1.2),Vector3(.056,.056,2.4),STEEL)
