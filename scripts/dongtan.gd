extends "res://scripts/drive_course.gd"

const Route = preload("res://scripts/dongtan_route.gd")
const ForkSignal = preload("res://scripts/fork_signal.gd")
const Scenery = preload("res://scripts/byeongjeom_streets.gd")
const Vehicle = preload("res://scripts/dongtan_vehicle.gd")
const StationBus = preload("res://scripts/city_bus.gd")
const Hazards = preload("res://scripts/dongtan_hazards.gd")
const WHITE := Color("#ece9dd")
const DARK := Color("#25282c")
const BLUE := Color("#25557c")
const SCHOOL_QUEUE_ENTRY:=963.0
# Hysteresis keeps distant cars from flickering on the draw boundary.
const ACTIVATE_AT:=252.0
const RETIRE_AT:=322.0
var crossing: Array[Traffic]=[]
var prompt_index:=0
var gate_arrow: Label3D
var gate_arm: Node3D
const Streetscape = preload("res://scripts/course_scenery.gd")
var scenery: Streetscape
var driver: Node3D
var hazards: Hazards
# One scheduled median service per course, separate from kerbside buses.
var platforms:=PackedFloat32Array()
var next_platform:=0
var depart_at:=INF

func _init() -> void:
	route=Route.new()

func configure_practice(enabled: bool,run_seed: int) -> void:
	super.configure_practice(enabled,run_seed)
	hazards=Hazards.new(run_seed) if enabled else null

func hazard_active() -> bool:
	return hazards!=null and hazards.active()

func hazard_vehicle() -> Traffic:
	return hazards.actor(vehicles) if hazards else null

func batch_static() -> void:
	# Scenery is already batched by CourseScenery. Clustering the remaining
	# boxes here would freeze the parking barrier and pedestrians' legs.
	pass

func build_scenery() -> void:
	setup_lighting()
	install_scenery(Scenery.new(),route.marks[0])

func setup_lighting() -> void:
	var sky:=ProceduralSkyMaterial.new()
	sky.sky_top_color=Color("#6286ab")
	sky.sky_horizon_color=Color("#f4eddb")
	sky.sky_curve=.27
	sky.ground_horizon_color=Color("#d6ccc0")
	sky.ground_bottom_color=Color("#786f66")
	build_sky(114,sky)
	for child in get_children():
		if child is DirectionalLight3D:
			child.rotation_degrees=Vector3(-26,118,0)
			child.light_color=Color("#ffe4be")
			child.light_energy=.58
		elif child is WorldEnvironment:
			child.environment.ambient_light_color=Color("#d9e3ee")
			child.environment.ambient_light_energy=.41

func install_scenery(scene,turn: float) -> void:
	scenery=scene
	scenery.build(self,route)
	gate_arm=scenery.boom
	gate_arrow=Art.sign_text(self,"←",Vector3.ZERO,.75,Color("#62ff99"))
	gate_arrow.transform=signal_mount(turn).translated_local(Vector3(-1.53,5.49,.21))
	gate_arrow.visibility_range_end=55
	var back:=Art.box(self,gate_arrow.position,Vector3(.94,.76,.32),Color("#14191b"))
	back.transform=gate_arrow.transform.translated_local(Vector3(0,0,-.21)).scaled_local(Vector3(.94,.76,.32))

func build(stage: int) -> void:
	super.build(stage)
	if not scenery: return
	for i in lamps.size():
		var arm: Node3D=lamps[i][0].get_parent()
		var j:=route.lights[i]
		var school:=school_mast(j)
		var tint:=Color("#d78a23") if school else Color("#717476")
		for n in [0,1]: arm.get_child(n).material_override=Art.material(tint)
		for y in [.23,1.36,4.57]:
			Art.box(arm,Vector3(2.84,y,0),Vector3(.24,.165,.24),Color("#363738"))
		for x in [0,-4.68]:
			Art.box(arm,Vector3(x,5.91,.16),Vector3(2.3,.07,.59),Color("#111619"))
			for side in [-1,1]:
				Art.box(arm,Vector3(x+side*.81,5.94,0),Vector3(.073,.31,.073),tint)

func school_mast(j: float) -> bool:
	return j==route.marks[0] or j in [route.marks[2],route.marks[3],route.school,route.school+91]

func signal_mount(j: float) -> Transform3D:
	if j==route.marks[0]: return route.frame(5).translated_local(Vector3(-.56,-.36,-21.5))
	if j==route.marks[2] or j==route.marks[3]:
		return route.approach(j).translated_local(Vector3(1.48,0,6.4))
	if j==route.school: return route.frame(j+11).translated_local(Vector3(3.6,0,0))
	if j==route.school+91: return route.frame(j+10).translated_local(Vector3(3.6,0,0))
	# Keep masts on the far sidewalk, outside the transverse roadway.
	var s:=j+(-11.0 if route.crossing_only(j) else 11.0)
	return route.frame(s).translated_local(Vector3(route.driving_edge(s)-2.14,0,0))

func refresh_lights(t: float) -> void:
	super.refresh_lights(t)
	if not scenery: return
	refresh_gate(t)
	if not scenery.fork_lamps.is_empty(): ForkSignal.set_phase(scenery,route.ramp_phase(t))
	scenery.animate(t,display_distance)
	if not driver: return
	scenery.show_speed(display_distance,driver.speed)
	refresh_indicators(t)

func refresh_gate(t: float) -> void:
	protected_left(lamps.size()-1,t)
	gate_arm.rotation.z=-1.48*smoothstep(route.marks[6]-3,route.marks[6]+5,display_distance)

func protected_left(gate: int,t: float) -> void:
	gate_arrow.visible=route.phase(gate,t)==0
	if gate_arrow.visible:
		# Protected left. The through signals stay red.
		for k in [0,3]:
			lamps[gate][k].material_override=Art.material(Color("#242a2c"))
			lamps[gate][k+2].material_override=Art.emissive(LAMP_COLORS[2],1.05)

func refresh_indicators(t: float) -> void:
	for i in vehicles.size():
		var car: Vehicle=vehicles[i]
		if not car.visible or car.indicators.is_empty(): continue
		# Read the rendered position so replay and rewind show the same blink.
		var s:=offsets[i] if display_distance==distance else route.curve.get_closest_offset(car.position)
		car.signal_lamps(indicator(car,s),fposmod(t+.15*i,.82)<.41)

func snapshot() -> Array:
	var state:=super.snapshot()
	state.append(prompt_index)
	if hazards: state.append(hazards.snapshot())
	state.append(next_platform)
	state.append(depart_at)
	return state

func restore_state(values: Array) -> void:
	super.restore_state(values)
	prompt_index=values[5]
	if hazards: hazards.restore(values[6])
	next_platform=values[-2]
	depart_at=values[-1]
	display_distance=distance

func advance_guidance(game) -> void:
	while prompt_index<route.prompts.size() and distance>=route.cue_distance(prompt_index,game.driver.speed):
		var prompt: Array=route.prompts[prompt_index]
		prompt_index+=1
		if distance-prompt[0]<5: game.sound.guide(prompt[1])

func barriers() -> void:
	for x in [-5.7,3.1]:
		Art.solid(self,route.spot(10,x,2.36),Vector3(1.2,4.72,1.56))
	for s in range(2584,2640,6): barrier_segment(s,-5.46,-5.46,3)
	for spec: Vector4 in Scenery.BUSES.values():
		var pose:=Scenery.bus_frame(route,spec)
		var size:=Vector3(Scenery.BUS_WIDTH,spec.w,spec.z)
		var coach:=Art.solid(self,pose*(Vector3.UP*.5*spec.w),size)
		coach.basis=pose.basis
		coach.add_to_group(&"parked_coach")
		if spec.y>0: parked_coaches.append(Vector3(spec.x,spec.y,size.z*.5))
	var bus_size:=Vector3(2.46,2.92,10.15)
	parked_coaches.append(Vector3(2602,3.83,bus_size.z*.5))
	var parked_bus:=Art.solid(self,route.spot(2602,3.83,bus_size.y*.5),bus_size)
	parked_bus.basis=route.frame(2602).basis
	parked_bus.add_to_group(&"parked_coach")
	for j in [route.fork,route.bridge-20]:
		var w: float=route.island_width(j)
		var nose:=Art.solid(self,route.spot(route.island(j),2.11+w*.5,.45),Vector3(w,.89,2.8))
		nose.basis=route.frame(route.island(j)).basis
		for k in range(-9 if j==route.fork else 1,12,6):
			barrier_segment(j+k,2.16,2.16,3)
	for s in range(0,int(route.length),6):
		if route.has_wall(s): barrier_segment(s,2.21,2.21,3)
		if not route.rail_clear(s,3.01): continue
		if route.school_street(s):
			barrier_segment(s,route.inner(s)-.31,route.inner(s)-.31,3)
			if not route.curb_open(s): barrier_segment(s,route.outer(s)+.31,route.outer(s)+.31,3)
	for s in range(2640,int(route.length),3):
		if route.center_rail(s) and not route.center_posts(s) and route.rail_clear(s,1.56):
			barrier_segment(s,route.median(s-1.5),route.median(s+1.5),1.5)
	# A painted line, soft post or low separator is not a continuous wall.
	# Match the geometry of the metal rail, crash cushion and raised islands.
	for piece: Route.BusFixture in route.bus_fixtures:
		if piece.kind in [Route.BusEdge.POST, Route.BusEdge.KERB]: continue
		var body:=Art.solid(self,piece.axis*Vector3(0,piece.size.y*.5,0),piece.size)
		body.basis=piece.axis.basis

func barrier_segment(s: float,x1: float,x2: float,half: float) -> void:
	var a:=route.spot(s-half,x1,.55)
	var b:=route.spot(s+half,x2,.55)
	var rail:=Art.solid(self,(a+b)*.5,Vector3(.14,1.1,a.distance_to(b)+.02))
	rail.basis=Basis.looking_at(a.direction_to(b))

func make_vehicle(kind: StringName) -> Vehicle:
	return StationBus.new() if kind in [&"city_bus",&"shuttle"] else Vehicle.new()

func extra_half_length(car: Vehicle) -> float:
	if car.kind==&"city_bus": return StationBus.HALF-Traffic.CAR_LENGTH*.5
	if car.kind==&"shuttle": return (7.2-Traffic.CAR_LENGTH)*.5
	return 0.0

func add_vehicle(game,role: StringName,kind: StringName,s: float,x: float,paint: Color,pace: float,entry:=0.0,right_at:=INF) -> void:
	var car:=make_vehicle(kind)
	car.kind=kind
	car.track=x
	car.entry=entry
	car.right_at=right_at
	add_child(car)
	car.setup(route.spot(s,x),route.forward(s),pace,paint,role)
	car.accel_rate=1.95 if kind in [&"box",&"flatbed"] else (2.45 if kind==&"suv" else 2.7)
	car.queued_start=role in [&"left",&"school_turn",&"passing"] or entry==SCHOOL_QUEUE_ENTRY
	if role==&"bus_lane":
		platforms=bus_stops()
		next_platform=0
		depart_at=INF
		car.accel_rate=1.35
	if entry>0: car.speed=0
	car.hide()
	car.collision_layer=0
	game.traffic.append(car)
	vehicles.append(car)
	offsets.append(s)

func populate(game) -> void:
	driver=game.driver
	if driver.camera: driver.camera.far=365.0
	# The black sedan in the roadworks, then the white SUVs on the school
	# approaches. Release each group beyond the bend or well up the road.
	add_vehicle(game,&"district",&"sedan",181,0,DARK,13.7,88)
	add_vehicle(game,&"local",&"suv",656,0,WHITE,14.8,501,1400.0)
	add_vehicle(game,&"local",&"suv",1807,0,WHITE,15.2,1652)
	# Beyond the second right the white SUV is the tail of a line of cars.
	# Feed them in together, while the bend still hides the approach. The
	# signal and the ordinary following gaps determine where each one stops.
	# The queue disperses at the corner by the shuttle, the bakery,
	# the next right turn and the two slip roads.
	for i in 6:
		var paint: Color=[WHITE,DARK,Color("#c0c4c3"),DARK,WHITE,WHITE][i]
		var role: StringName=[&"local",&"slip",&"local",&"local",&"exit",&"local"][i]
		var right_at: float=[2191.0,INF,1400.0,1895.0,INF,1895.0][i]
		var speed: float=[15.6,15.2,14.6,15.9,14.9,15.4][i]
		add_vehicle(game,role,&"suv" if i in [2,5] else &"sedan",1102-18.25*i,0,paint,speed,SCHOOL_QUEUE_ENTRY,right_at)
	add_vehicle(game,&"slip",&"suv",2406,0,WHITE,15.4,2248)
	for s in Route.WORK:
		add_vehicle(game,&"parked",&"flatbed",s,3.6,BLUE if s==323 else WHITE,0)
	# The school shuttle stays by the fence as the camera passes it.
	add_vehicle(game,&"shuttle",&"shuttle",1354,4.18,Color("#f6c232"),0)
	# At the second school approach the right lane continues to fill while
	# the white SUV waits. The last sedan moves left before the parked bus.
	add_vehicle(game,&"school_turn",&"sedan",1068,3.6,Color("#c4c8c7"),12.3,1102)
	add_vehicle(game,&"school_turn",&"suv",1048,3.6,WHITE,12.1,1102)
	add_vehicle(game,&"school_turn",&"suv",1028,3.6,Color("#b32532"),11.7,1102)
	add_vehicle(game,&"passing",&"sedan",1008,3.6,DARK,11.6,1102)
	add_vehicle(game,&"exit",&"suv",route.bridge-108,0,Color("#999d9e"),12.9,route.bridge-236)
	add_vehicle(game,&"kerb",&"sedan",route.school-101,3.6,WHITE,11.8,route.school-245)
	add_vehicle(game,&"local",&"flatbed",route.school+167,3.6,BLUE,9.9,route.school+51)
	add_vehicle(game,&"local",&"suv",route.length-184,0,WHITE,8.3,route.length-334)
	# The delivery truck is unloading on the right beyond the crossing.
	# Keep it separate from the moving flatbed that leaves at the next drive.
	add_vehicle(game,&"delivery",&"box",4139,3.95,Color("#0869a6"),0)
	# The adjacent stream follows the first right and goes straight at the
	# second, before the bus-only lane starts. These actors can come up
	# behind the player at a light instead of waiting for a distance trigger.
	for i in 9:
		var s: float=[70,89,139,157,181,206,223,268,285][i]
		var paint: Color=[WHITE,DARK,Color("#9da5a7"),WHITE,Color("#394553")][i%5]
		add_vehicle(game,&"adjacent",&"suv" if i%3==0 else &"sedan",s,-3.6,paint,14.5+i%4*.65,71)
	# Two short left pockets are separated by the bus lane. The observed
	# queue is in the second one, abreast of the parked coaches.
	for i in 3:
		var paint: Color=[DARK,WHITE,Color("#a3a7a9")][i]
		add_vehicle(game,&"left",&"sedan",Route.COACH_JUNCTION-26-18*i,-3.6,paint,8.5,Route.COACH_JUNCTION-198)
	# A second queue beside the bus road continues straight at Geumgok.
	for s in [175,203,238,274,301]:
		add_vehicle(game,&"inner",&"suv" if s==203 else &"sedan",s,-7.2,WHITE if s%2 else DARK,14.8+s%3*.87,71)
	for s in [1830,1850,2020,2110,2270,2530,2850]:
		add_vehicle(game,&"surface",&"sedan" if s%3 else &"suv",s,-3.6,DARK if s%4 else WHITE,15.3+s%3*.82,s-(132 if s<1900 else 185))
	# After the left pocket opens into a through lane, some cars arrive
	# from behind. Keep them behind the mirrors' near field at release.
	for s in [1810,2080,2390,2710]:
		add_vehicle(game,&"surface",&"sedan",s,-3.6,WHITE if s==2080 else DARK,16.4,s+92)
	for i in 8:
		add_vehicle(game,&"opposite",&"box" if i==2 else (&"taxi" if i==4 else &"sedan"),52.0*i+25.0,0,WHITE if i%2 else DARK,13.5+i%3*.94)
	# A red sedan, dark sedan and light truck approach the sunken road in
	# the outer opposing lane. The normal flow occupies its inner lane.
	for i in 3:
		var paint: Color=[Color("#893334"),DARK,WHITE][i]
		add_vehicle(game,&"opposite",&"box" if i==2 else &"sedan",route.fork+137+i*19,-3.6,paint,14.6,route.fork-170)
	# Separate waiting pocket between the ramp and the through carriageway.
	# The bus waits behind the white car in the outer lane.
	add_vehicle(game,&"opposite",&"sedan",3404,-1.8,WHITE,0)
	add_vehicle(game,&"opposite",&"sedan",3403,-5.4,WHITE,0)
	add_vehicle(game,&"opposite",&"sedan",3411,-1.8,Color("#903838"),0)
	add_vehicle(game,&"opposite",&"city_bus",Route.WAITING_BUS,-5.4,Color("#bed7d6"),0)
	add_vehicle(game,&"opposite",&"box",3430,-5.4,WHITE,0)
	# The median service comes from the left of the gate and carries
	# straight on at Geumgok after the blue line ends.
	add_vehicle(game,&"bus_lane",&"city_bus",68,-12.8,WHITE,13.4,71)
	# At Humansia there is only one ordinary through lane beside the
	# reservation. Keep cross-street arrivals in the real queue after
	# they pass the corner, including during a long red at the school.
	for n in 2:
		add_vehicle(game,&"humansia",&"sedan",route.marks[3]-50-23*n,0,WHITE if n else DARK,13.5+n,SCHOOL_QUEUE_ENTRY-1,1400)
	bind_traffic(game,4)

func bind_traffic(game,count: int) -> void:
	for i in count:
		var car=game.add_car(Vector3.ZERO,Vector3.RIGHT,11.0,i+2,&"cross")
		car.hide()
		car.collision_layer=0
		crossing.append(car)
	if hazards: hazards.bind(game)
	move_traffic(game,0.0)

func indicator(car: Vehicle,s: float) -> int:
	if car.lane==&"parked": return 2
	if car.lane==&"district" and s>304: return 1
	if car.lane==&"slip" and s>route.fork-92: return 1
	if car.lane==&"school_turn" and s>1164: return 1
	if car.lane==&"passing":
		if s>1356: return 1
		if s>1240 and s<1321: return -1
	if car.lane==&"left" and s>Route.COACH_JUNCTION-60: return -1
	if car.lane==&"exit" and s>route.bridge-111: return 1
	if car.lane==&"kerb" and s>3950 and s<4030: return -1
	if car.lane==&"surface" and s>route.marks[5]-48: return -1
	if car.lane==&"adjacent": return int(s>route.marks[2]-51 and s<route.marks[2]+6)
	if car.lane in [&"local",&"humansia"]:
		if s>car.right_at-(45 if car.right_at==1895 else 78): return 1
		if car.lane==&"humansia": return 0
		if car.kind==&"flatbed":
			if s>route.school+213 and s<route.school+296: return -1
			if s>route.length-268: return 1
		for k in [2,3]:
			if s>route.marks[k]-51 and s<route.marks[k]+6: return 1
	return 0

# A turning car travels metres along the arc, then along the side
# street. Increasing the lateral offset alone made it accelerate sideways.
const TURN_RADIUS:=11.0
func turn_start(car: Vehicle) -> float:
	match car.lane:
		&"local",&"humansia": return car.right_at-12
		&"district": return 368-12
		&"school_turn": return 1215-12
		&"passing": return 1400-12
		&"left": return Route.COACH_JUNCTION-9
	return INF

func turn_x(s: float,car: Vehicle) -> float:
	var run:=maxf(0,s-turn_start(car))
	var arc:=minf(run,TURN_RADIUS*PI*.5)
	return TURN_RADIUS*(1.0-cos(arc/TURN_RADIUS))+(run-arc)

# Follow the first general lane beyond the reservation and the platform.
# Look a few metres along the same lane on each side of a taper so that
# the car steers into it progressively. Never smooth across a junction.
func opposite_edge(s: float) -> float:
	return route.bus_edge_x(s,-1)-route.bus_widen(s,-1)

func track(car: Vehicle,s: float) -> float:
	if car.lane==&"bus_lane":
		return route.median(clampf(s,route.marks[1]+18,route.marks[2]-18))+Route.LANE*.5
	if car.lane==&"district":
		return 3.6*smoothstep(338,356,s)+turn_x(s,car)
	if car.lane==&"school_turn": return 3.6*route.right_bay(s)+turn_x(s,car)
	if car.lane==&"passing":
		# Return to the outside lane after clearing the bus, before turning.
		var outside:=1.0-smoothstep(1260,1321,s)+smoothstep(1362,1382,s)
		return 3.6*route.right_bay(s)*outside+turn_x(s,car)
	if car.right_at<INF:
		# The bakery corner has a shared straight/right lane. The other
		# turns use the outer lane after the parked shuttle or bus stop.
		var outside:=0.0
		if car.right_at==1400: outside=3.6*smoothstep(1362,1382,s)
		if car.right_at==2191: outside=3.6*smoothstep(2120,2163,s)
		return outside+turn_x(s,car)
	if car.lane==&"slip": return route.exit_offset(s,route.fork)
	if car.lane==&"exit": return route.exit_offset(s,route.bridge-20)
	if car.lane==&"surface" and s>route.marks[5]+Route.RAMP_START: return route.ramp_offset(s)
	if car.lane==&"left": return -3.6-turn_x(s,car)
	if car.lane==&"kerb":
		return 3.6*(1.0-smoothstep(3972,4030,s))
	if car.lane==&"opposite":
		s=clampf(s,route.marks[1]+18,route.marks[6]-18)
		if car.cruise==0: return route.median(s)+car.track
		if s>=Route.SURFACE and s<=route.flyover_signal: return route.return_lane(s)+car.track
		if route.service_road(s): return route.main_edge(s)-10.8+car.track
		if s>2520 and s<Route.SURFACE: return lerpf(route.median(s)-Route.LANE*.5,route.return_lane(Route.SURFACE),smoothstep(2520,Route.SURFACE,s))
		# At Humansia the median moves one lane as the reservation
		# begins. The first regular through lane stays at the same x.
		var first:=route.marks[2]
		if absf(s-first)<18:
			return lerpf(route.bus_edge_x(first-18,-1),route.median(first+18),smoothstep(first-18,first+18,s))-Route.LANE*.5
		if s<first or s>=route.marks[3]:
			var end:=Route.SECOND_BUS_RUN.y
			var edge:=opposite_edge(s)
			if s<Route.FIRST_BUS_END or (s>route.marks[3]+18 and s<end+32):
				edge=(opposite_edge(s-8)+2*edge+opposite_edge(s+8))*.25
			return lerpf(edge,route.median(s),smoothstep(end+4,end+44,s))-Route.LANE*.5
		return route.median(s)-Route.LANE*.5
	if car.lane==&"local" and car.kind==&"flatbed":
		var turn:=clampf((s-4185.0)/14,0,1.1)
		return car.track*(1.0-smoothstep(route.school+240,route.school+296,s))+14*turn*turn
	return car.track

func traffic_point(car: Vehicle,s: float) -> Vector3:
	# The return street ends at the school. Turn onto the cross street
	# before the separate elevated road, maintaining speed along the arc.
	if car.lane==&"opposite" and car.cruise>0 and s>route.school-65 and s<route.school+16:
		var start: float=route.school+16
		var run:=start-s
		var arc:=minf(run,TURN_RADIUS*PI*.5)
		var lateral:=TURN_RADIUS*(1.0-cos(arc/TURN_RADIUS))+run-arc
		return route.frame(start)*Vector3(track(car,start)-lateral,0,TURN_RADIUS*sin(arc/TURN_RADIUS))
	var x:=track(car,s)
	var start:=turn_start(car)
	if s>start:
		var angle:=minf(PI*.5,(s-start)/TURN_RADIUS)
		return route.spot(start+TURN_RADIUS*sin(angle),x)
	# At either end traffic continues along the street, not through the
	# apartment gate or into the station car park.
	if car.lane==&"humansia" and s<route.marks[3]+18:
		return route.frame(route.marks[3]+18)*Vector3(x,0,route.marks[3]+18-s)
	if s<route.marks[1]+18:
		return route.frame(route.marks[1]+18)*Vector3(x,0,route.marks[1]+18-s)
	if s>route.marks[6]-18:
		return route.approach(route.marks[6])*Vector3(x,0,route.marks[6]-s)
	if car.lane==&"adjacent" and s>route.marks[3]-18:
		return route.approach(route.marks[3])*Vector3(x,0,route.marks[3]-s)
	if car.lane in [&"inner",&"bus_lane"] and s>route.marks[2]-18:
		return route.approach(route.marks[2])*Vector3(x,0,route.marks[2]-s)
	if car.lane==&"surface" and s>route.marks[5]+9:
		return route.spot(s,x,route.ramp_height(s))
	if car.lane==&"opposite" and car.cruise>0 and route.service_road(s) and s>route.flyover_signal:
		return route.spot(s,x,route.main_height(s))
	return route.spot(s,x)

# Recycle only beyond the visible road. Find the tail, even if a signal
# has bunched up every car in this stream. Offsets and speed are recorded.
func stream_tail(lane: StringName,dir: float) -> float:
	var tail:=distance-182*dir
	for k in vehicles.size():
		if vehicles[k].lane==lane and vehicles[k].cruise>0 and (lane!=&"opposite" or vehicles[k].entry==0) and (offsets[k]-tail)*dir<0:
			tail=offsets[k]
	return tail-34*dir

# Desired through speeds are in m/s. The dashcam reaches about 50 km/h on
# the open avenue, then slows in two stages for the bridge and the school.
# Keep each vehicle's own pace within that flow, in either direction.
func road_speed(car: Vehicle,s: float) -> float:
	var pace:=car.cruise
	if s<1420:
		var school_zone:=smoothstep(675,742,s)-smoothstep(1305,1402,s)
		pace=lerpf(pace,minf(pace,10.9+(pace-14.0)*.38),school_zone)
	elif s>3080:
		pace=lerpf(pace,minf(pace,11.6+(pace-14.0)*.39),smoothstep(3080,3250,s))
		pace=lerpf(pace,minf(pace,9.3+(pace-11.0)*.45),smoothstep(3510,3600,s))
		pace=lerpf(pace,minf(pace,7.3+(pace-9.0)*.43),smoothstep(4080,4240,s))
	# Only cars actually following a turning arc slow to cornering speed.
	# The inner lane continues straight at Geumgok and the adjacent one at
	# Humansia. Neither should brake as if turning across the crosswalk.
	if s>690 and s<1030:
		if car.lane==&"opposite":
			pace=minf(pace,bend_speed(s,route.marks[2],9.1))
			pace=minf(pace,bend_speed(s,route.marks[3],8.2))
		if car.lane in [&"adjacent",&"local"]:
			pace=minf(pace,bend_speed(s,route.marks[2],5.8))
		if car.lane==&"local":
			pace=minf(pace,bend_speed(s,route.marks[3],5.5))
	if car.lane==&"opposite" and s>1710 and s<1860:
		# The outer platform and the extra lane open together.
		pace=minf(pace,bend_speed(s,1786,11.0,18))
	if car.lane==&"opposite" and s>route.school-64 and s<route.school+56:
		pace=minf(pace,bend_speed(s,route.school+16-TURN_RADIUS*PI*.25,5.4,TURN_RADIUS*PI*.25))
	var start:=turn_start(car)
	if start<INF and s>start-62:
		var corner:=4.8 if car.lane==&"left" else 5.6
		pace=minf(pace,bend_speed(s,start+TURN_RADIUS*PI*.25,corner,TURN_RADIUS*PI*.25))
	if car.lane==&"slip" and s>route.fork-95:
		pace=minf(pace,sqrt(6.8*6.8+5.4*maxf(0,route.fork-44-s)))
	if car.lane==&"exit" and s>route.bridge-70:
		pace=minf(pace,sqrt(7.6*7.6+5.4*maxf(0,route.bridge-35-s)))
	if car.kind==&"flatbed" and s>4140:
		pace=minf(pace,sqrt(3.2*3.2+5.4*maxf(0,4185-s)))
	return pace

func bend_speed(s: float,junction: float,corner: float,half_arc:=12.0) -> float:
	return sqrt(corner*corner+5.4*maxf(0,absf(s-junction)-half_arc))

func follow_speed(gap: float,leader_speed: float) -> float:
	# A reaction gap at rest, then respond to the leader pulling away.
	# The braking bound also works when closing on a stationary queue.
	var free:=maxf(gap-6.5,0)
	if free<.12: return 0
	return minf(free*.84+leader_speed*.22,sqrt(leader_speed*leader_speed+5.6*free))

# Left turns yield to an approaching through stream. Keep the waiting point
# on the approach side of the crossing, not in the oncoming lane.
func turn_clearance(car: Vehicle,s: float) -> float:
	# Cars on the far side of the forecourt can see a driver committing
	# to the car park turn. Leave the entrance clear until the tail passes.
	var gate:=route.marks[6]
	if car.lane==&"opposite" and s>=gate+6 and s<gate+45 and distance<gate+8:
		if distance>gate-7 or (distance>gate-16 and driver.speed>2):
			return s-gate-6
	var incoming: StringName
	var line: float
	var target: float
	if car.lane==&"opposite" and s>=route.marks[2]+10 and s<route.marks[2]+27:
		incoming=&"inner"
		line=s-route.marks[2]-10
		target=route.marks[2]+6
	elif car.lane==&"opposite" and s>=route.marks[3]+10 and s<route.marks[3]+27:
		incoming=&"adjacent"
		line=s-route.marks[3]-10
		target=route.marks[3]+6
	elif car.lane==&"humansia" and s<=route.marks[3]-16 and s>route.marks[3]-50:
		# A car still clearing the intersection takes precedence even
		# after the cross-street light has turned green.
		incoming=&"adjacent"
		line=route.marks[3]-16-s
		target=route.marks[3]+2
	elif car.lane==&"left" and s<=Route.COACH_JUNCTION-6 and s>Route.COACH_JUNCTION-29:
		incoming=&"opposite"
		line=Route.COACH_JUNCTION-6-s
		target=Route.COACH_JUNCTION+2
	else:
		return INF
	for k in vehicles.size():
		var other:=vehicles[k]
		if not other.visible: continue
		if other.lane!=incoming and not (incoming==&"inner" and other.lane==&"bus_lane"): continue
		var gap: float=(offsets[k]-target)*(1 if incoming==&"opposite" else -1)
		# Account for the time still needed to reach the give-way point.
		# Otherwise a fast oncoming car can first count as a conflict only
		# centimetres before the turning driver must stop.
		var approach:=minf(1.8,line/maxf(4.0,car.speed))
		var margin:=6.0+extra_half_length(other)
		if gap> -margin and gap<maxf(12,other.speed*(3.3+approach)+margin): return line
	return INF

# A preceding group can reach a later release point on a slow drive.
# Delay entry until the gap opens; don't introduce a new car near the driver.
func release_clear(car: Vehicle,s: float) -> bool:
	if distance<car.entry or (distance>car.entry+48 and s-distance<80): return false
	if car.lane==&"opposite": return true
	for k in vehicles.size():
		var other:=vehicles[k]
		if not other.visible or other.lane==&"opposite": continue
		if absf(offsets[k]-s)<18 and absf(track(other,offsets[k])-car.track)<2.05: return false
	return true

func traffic_active(car: Vehicle,s: float,horizon: float) -> bool:
	if absf(s-distance)>=horizon or s<=route.marks[1]-58 or s>=route.marks[6]+57: return false
	if s>=car.right_at+36: return false
	match car.lane:
		&"opposite":
			if s>3466 and s<route.school-54: return false
			if car.entry>0 and s<route.fork-176: return false
		&"district": return s<404
		&"school_turn": return s<1251
		&"passing": return s<1436
		&"inner",&"bus_lane": return s<=route.marks[2]+63
		&"slip": return s<route.fork+12
		&"exit": return s<route.bridge-8
		&"surface": return s<=route.marks[5]+68
		&"left": return s<Route.COACH_JUNCTION+36
		&"local": return car.kind!=&"flatbed" or s<=4199
		&"adjacent": return s<=route.marks[3]+63
	return true

# Left-turning traffic can be waiting for the last through car even
# after its nose has passed the stop bar. Wait until its tail is clear.
func turn_clearing(j: float) -> bool:
	for i in vehicles.size():
		var other:=vehicles[i]
		if not other.visible or other.lane!=&"opposite": continue
		var d:=offsets[i]-j
		if d> -11 and d<STOP+Traffic.CAR_LENGTH*.5: return true
	return false

func signal_line(car: Vehicle,s: float,light: float) -> float:
	if car.lane==&"opposite":
		if route.service_road(s) and s>route.bridge+30: return INF
		# Both directions use the same zebra by the overpass.
		return light-11.8 if light==route.flyover_signal else light+STOP
	if car.lane==&"exit" and light>route.flyover_signal: return INF
	return route.stop_line(light)

func traffic_merging(car: Vehicle,s: float) -> bool:
	var truck:=car.kind==&"flatbed" and car.lane==&"local"
	return (truck and s>route.school+216 and s<route.school+296) or (car.lane==&"kerb" and s>3950 and s<4030) or (car.lane==&"passing" and s>1240 and s<1321)

func bus_stops() -> PackedFloat32Array:
	var stops:=PackedFloat32Array()
	for bay in Route.BUS_BAYS:
		if bay[1]==1 and bay[0]<Route.FIRST_BUS_END: stops.append(bay[0])
	return stops

func bus_stop_clearance(s: float,now: float) -> float:
	if next_platform>=platforms.size(): return INF
	var gap:=float(platforms[next_platform])-s
	if gap>.03: return gap
	if is_inf(depart_at): depart_at=now+5.0
	if now<depart_at: return 0.0
	next_platform+=1
	depart_at=INF
	return INF

# s follows the inside of these corners. A metre there can sweep
# almost three metres in an opposing lane. Estimate the local ratio,
# then correct for the actual distance on this part of the baked curve.
func traffic_step(car: Vehicle,s: float,travel: float) -> float:
	if travel==0 or route.homebound or car.lane not in [&"opposite",&"adjacent"]: return travel
	if absf(s-route.marks[2])>=22 and absf(s-route.marks[3])>=22: return travel
	var scale_m:=maxf(1.0,traffic_point(car,s-.5).distance_to(traffic_point(car,s+.5)))
	var scaled:=travel/scale_m
	var arc:=traffic_point(car,s).distance_to(traffic_point(car,s+scaled))
	if arc<=.001: return scaled
	return scaled*minf(scale_m,absf(travel)/arc)

func move_traffic(game,dt: float) -> void:
	if dt>0: advance_guidance(game)
	var player_x: float=(game.driver.position-route.at(distance)).dot(route.right(distance))
	if hazards and dt>0: hazards.advance(self,game,dt,player_x)
	for i in vehicles.size():
		var car: Vehicle=vehicles[i]
		var s:=offsets[i]
		var opposite:=car.lane==&"opposite"
		var dir: float=-1 if opposite else 1
		if car.cruise==0:
			if absf(s-distance)>205:
				car.hide()
				car.collision_layer=0
			elif not car.visible:
				var target:=traffic_point(car,s)
				place_car(game,car,target,target.direction_to(traffic_point(car,s+dir)),i)
				car.set_braking(opposite)
			continue
		if (opposite and car.entry==0 and s<distance-144) or (car.lane==&"adjacent" and s>distance+247 and distance<route.marks[3]-165 and distance>=car.entry):
			s=stream_tail(car.lane,dir)
			offsets[i]=s
			# The old speed and position have no bearing on a new approach.
			car.hide()
			car.collision_layer=0
			car.speed=car.cruise
		if car.entry>0 and not car.visible and car.speed==0:
			if not opposite and s>=distance+ACTIVATE_AT: continue
			if not release_clear(car,s): continue
		var horizon:=RETIRE_AT if car.visible and not opposite else ACTIVATE_AT
		if not traffic_active(car,s,horizon):
			# A long wait can leave several cars parked at the same visibility
			# boundary. Require a fresh gap before each one re-enters the flow.
			if car.visible and not opposite and s>=distance+RETIRE_AT: car.speed=0
			car.hide()
			car.collision_layer=0
			# Newly recycled cars still have to approach the gate. A car
			# dropped behind the view must not catch up through a red queue.
			if opposite or (car.lane==&"adjacent" and s<=route.marks[1]-58) or s>=route.marks[6]-18:
				offsets[i]+=dt*car.cruise*dir
			continue
		var x:=track(car,s)
		var pace:=road_speed(car,s)
		var clearance:=turn_clearance(car,s)
		var overhang:=extra_half_length(car)
		if car.lane==&"surface":
			var bar:=route.marks[5]+Route.RAMP_BAR-s-2.85
			if bar>=Traffic.CAR_LENGTH*.5-2.85 and bar<68:
				var ramp_light: int=route.ramp_phase(game.elapsed)
				if ramp_light==2 or (ramp_light==1 and car.speed*car.speed<=8.0*maxf(0,bar+dt*car.speed)):
					clearance=minf(clearance,maxf(0,bar))
		if car.lane==&"bus_lane":
			clearance=minf(clearance,bus_stop_clearance(s,game.elapsed))
		if hazards and hazards.acceleration>0 and hazards.runner.visible:
			clearance=minf(clearance,hazards.cross_clearance(car,s,x,overhang))
		pace=minf(pace,sqrt(6.0*clearance))
		for j in route.lights.size():
			var light:=route.lights[j]
			if absf(light-s)>110: continue
			var gap: float=(signal_line(car,s,light)-s)*dir-2.85-overhang
			# The desired stand-off is measured from the centre. An actor
			# entering near the bar can still stop until its nose passes it.
			if gap<Traffic.CAR_LENGTH*.5-2.85 or gap>68: continue
			var phase:=route.phase(j,game.elapsed)
			if car.lane==&"humansia" and light==route.marks[3]:
				var cycle: float=route.cycle(j,game.elapsed)
				phase=2 if cycle<23.5 or turn_clearing(light) else (0 if cycle<30.5 else 1)
			if phase==0: continue
			# On amber, avoid snapping a moving car to zero at the line
			# if it is already too close to stop under firm braking.
			# The target speed was computed one integration step ago. Do
			# not turn normal braking into acceleration on the final step.
			if phase==1 and car.speed>1.0 and car.speed*car.speed>8.0*maxf(0,gap+dt*car.speed): continue
			clearance=minf(clearance,maxf(0,gap))
			pace=minf(pace,sqrt(6.0*clearance))
		var merging:=traffic_merging(car,s)
		var blocked:=false
		for k in vehicles.size():
			if i==k or not vehicles[k].visible or (vehicles[k].lane==&"opposite")!=opposite: continue
			var space: float=(offsets[k]-s)*dir
			if space<=0 or space>72: continue
			var other:=vehicles[k].speed
			if opposite and (vehicles[k].cruise==0 or vehicles[k].track!=car.track): continue
			# A red queue can extend to the very end of a visible road.
			# Hold the next arrival outside until its full body fits.
			if opposite and not car.visible and space<6.5:
				blocked=true
				break
			if not opposite:
				# Before the turn the two approaches have independent queues.
				if (car.lane==&"humansia")!=(vehicles[k].lane==&"humansia") and offsets[k]<route.marks[3]-3: continue
				var other_x:=track(vehicles[k],offsets[k])
				var overlap:=2.33 if car.lane==&"bus_lane" or vehicles[k].lane==&"bus_lane" else 2.05
				if absf(other_x-x)>overlap and not (merging and absf(other_x)<overlap): continue
				space-=overhang+extra_half_length(vehicles[k])
			if car.speed<=.05 and space<6.95: pace=0
			else: pace=minf(pace,follow_speed(space,other))
			clearance=minf(clearance,maxf(0,space-5.4))
		if blocked: continue
		var separate:=car.lane==&"humansia" and distance<route.marks[3]-3
		var width:=2.4 if car.lane==&"bus_lane" else 2.12
		if not opposite and not separate and (absf(player_x-x)<width or merging and absf(player_x)<width):
			var gap:=distance-s
			if gap>0 and gap<72: pace=minf(pace,follow_speed(gap-overhang,maxf(0,game.driver.speed)))
			if merging and x>2.12 and gap<=0 and gap> -8 and game.driver.speed>car.speed:
				pace=0
		# Traffic joining a clear road is already moving. Bound its first
		# step by the same signals, merge and following rules as later steps.
		if not car.visible and (not car.queued_start or s>car.entry+ACTIVATE_AT):
			car.speed=pace
		var before:=car.speed
		var acceleration:=car.accel_rate*(1.0-.33*smoothstep(7.0,16.0,before))
		if hazards and hazards.brake_remaining>0 and i==hazards.brake_index:
			car.speed=move_toward(before,0,Hazards.BRAKE_RATE*dt)
		else:
			car.speed=move_toward(before,pace,dt*(5.8 if pace<before else acceleration))
		if dt>0: car.speed=minf(car.speed,clearance/dt)
		car.set_braking(car.lane!=&"parked" and (car.speed<before-.01 or car.speed<.2))
		s+=traffic_step(car,s,dt*car.speed*dir)
		offsets[i]=s
		var target:=traffic_point(car,s)
		var ahead:=traffic_point(car,s+dir)
		place_car(game,car,target,target.direction_to(ahead),i)
	move_crossing(game,dt)

func crossing_open(j: float,k: int) -> bool:
	if route.crossing_only(j) or route.service_road(j): return false
	if k>=2 and j!=route.school: return false
	return j==route.marks[2] or not route.marks.has(j)

func crossing_axis(j: float,side: float) -> Transform3D:
	# At Geumgok use the inner through lane. The middle lane receives
	# right turns and at Humansia the through service has its own actors.
	var heading:=route.right(j)*side
	var origin:=route.spot(j,route.median(j))-route.forward(j)*side*2.1
	if j==route.marks[2]:
		heading=route.forward(j+18)
		origin=route.spot(j+18,route.median(j+18)+Route.LANE*.5)-heading*18
	return Transform3D(Basis.looking_at(heading),origin)

# Both arrivals use the same lane here. Respect the clearing left
# turn and the preceding car, even across a phase change.
func geumgok_arrival(k: int,axis: Transform3D,t: float,dt: float) -> Vector3:
	var car:=crossing[k]
	var heading:=-axis.basis.z
	var at:=(car.position-axis.origin).dot(heading) if car.visible else t*car.cruise
	var limit:=INF
	if (not car.visible or at<=-22) and turn_clearing(route.marks[2]): limit=-22
	if k>0 and crossing[k-1].visible:
		limit=minf(limit,(crossing[k-1].position-axis.origin).dot(heading)-6.6)
	at=minf(at,limit)
	var pace:=minf(car.cruise,sqrt(6*maxf(0,limit-at)))
	if car.visible:
		car.speed=move_toward(car.speed,pace,dt*(5.8 if pace<car.speed else 2.7))
		at=minf(limit,at+car.speed*dt)
	else:
		car.speed=pace
	return axis.origin+heading*at

func move_crossing(game,dt: float) -> void:
	for k in crossing.size():
		var car:=crossing[k]
		var present:=false
		for i in route.lights.size():
			var j:=route.lights[i]
			if absf(distance-j)>118 or not crossing_open(j,k): continue
			var axis:=crossing_axis(j,1.0 if k%2==0 else -1.0)
			var heading:=-axis.basis.z
			var origin:=axis.origin
			var t: float=route.cycle(i,game.elapsed)-[28.0,29.8,30.3,31.6][k]
			var p:=origin+heading*t*car.cruise
			var braking:=false
			# Once in the intersection a blocked car continues from its real
			# position until it has cleared the road, even on the next green.
			if car.visible:
				if car.position.distance_squared_to(origin)>=60*60: continue
				p=car.position+heading*car.speed*dt
				if (p-origin).dot(heading)>4.4*car.cruise: continue
			elif absf(t)>4.4: continue
			if not route.homebound and j==route.marks[2]:
				var before:=car.speed
				p=geumgok_arrival(k,axis,t,dt)
				braking=car.speed<.2 or car.speed<before-.01
			elif not car.visible:
				car.speed=car.cruise
			if k>=2 and crossing[k-2].visible:
				var front: Vector3=crossing[k-2].position
				if (front-p).dot(heading)<6.6: p=front-heading*6.6
			place_car(game,car,p,heading)
			if braking: car.set_braking(true)
			present=true
			break
		if not present:
			car.hide()
			car.collision_layer=0
