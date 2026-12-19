extends "res://scripts/drive_course.gd"

const Route = preload("res://scripts/dongtan_route.gd")
const Scenery = preload("res://scripts/byeongjeom_streets.gd")
const Vehicle = preload("res://scripts/dongtan_vehicle.gd")
const WHITE := Color("#ece9dd")
const DARK := Color("#25282c")
const BLUE := Color("#25557c")
var crossing: Array[Traffic]=[]
var prompt_index:=0
var gate_arrow: Label3D
var gate_arm: Node3D
var scenery: Scenery
var driver: Node3D

func _init() -> void:
	route=Route.new()

func batch_static() -> void:
	# Scenery is already batched by CourseScenery. Clustering the remaining
	# boxes here would freeze the parking barrier and pedestrians' legs.
	pass

func build_scenery() -> void:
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
	scenery=Scenery.new()
	scenery.build(self,route)
	gate_arm=scenery.boom
	gate_arrow=Art.sign_text(self,"←",Vector3.ZERO,.75,Color("#62ff99"))
	gate_arrow.transform=signal_mount(route.marks[0]).translated_local(Vector3(-1.53,5.49,.21))
	gate_arrow.visibility_range_end=55
	var back:=Art.box(self,gate_arrow.position,Vector3(.94,.76,.32),Color("#14191b"))
	back.transform=gate_arrow.transform.translated_local(Vector3(0,0,-.21)).scaled_local(Vector3(.94,.76,.32))

func build(stage: int) -> void:
	super.build(stage)
	if not scenery: return
	for i in lamps.size():
		var arm: Node3D=lamps[i][0].get_parent()
		var j:=route.lights[i]
		var school:=j==route.marks[0] or j in [route.marks[2],route.marks[3],route.school,route.school+91]
		var tint:=Color("#d78a23") if school else Color("#717476")
		for n in [0,1]: arm.get_child(n).material_override=Art.material(tint)
		for y in [.23,1.36,4.57]:
			Art.box(arm,Vector3(2.84,y,0),Vector3(.24,.165,.24),Color("#363738"))
		for x in [0,-4.68]:
			Art.box(arm,Vector3(x,5.91,.16),Vector3(2.3,.07,.59),Color("#111619"))
			for side in [-1,1]:
				Art.box(arm,Vector3(x+side*.81,5.94,0),Vector3(.073,.31,.073),tint)

func signal_mount(j: float) -> Transform3D:
	if j==route.marks[0]: return route.frame(5).translated_local(Vector3(-.56,-.36,-21.5))
	if j==route.marks[2] or j==route.marks[3]:
		return route.approach(j).translated_local(Vector3(1.48,0,6.4))
	if j==route.school: return route.frame(j+11).translated_local(Vector3(3.6,0,0))
	if j==route.marks[5]+7:
		return route.frame(j+4).translated_local(Vector3(-.23,0,0))
	if j==route.fork or j==route.bridge-62:
		return route.frame(j+3).translated_local(Vector3(route.driving_edge(j+3)-2.11,0,0))
	var tr:=super.signal_mount(j)
	tr.origin+=route.right(j-16)*(route.outer(j-16)-2.14)
	return tr

func refresh_lights(t: float) -> void:
	super.refresh_lights(t)
	if not scenery: return
	var gate:=lamps.size()-1
	gate_arrow.visible=route.phase(gate,t)==0
	if gate_arrow.visible:
		# Protected left. The through signals stay red.
		for k in [0,3]:
			lamps[gate][k].material_override=Art.material(Color("#242a2c"))
			lamps[gate][k+2].material_override=Art.emissive(LAMP_COLORS[2],1.05)
	# A distance-driven gate also works while scrubbing a replay.
	gate_arm.rotation.z=-1.48*smoothstep(route.marks[6]-3,route.marks[6]+5,display_distance)
	scenery.animate(t,display_distance)
	if not driver: return
	scenery.show_speed(display_distance,driver.speed)
	for i in vehicles.size():
		var car: Vehicle=vehicles[i]
		if not car.visible or car.indicators.is_empty(): continue
		# Read the rendered position so replay and rewind show the same blink.
		var s:=offsets[i] if display_distance==distance else route.curve.get_closest_offset(car.position)
		car.signal_lamps(indicator(car,s),fposmod(t+.15*i,.82)<.41)

func snapshot() -> Array:
	var state:=super.snapshot()
	state.append(prompt_index)
	return state

func restore_state(values: Array) -> void:
	super.restore_state(values)
	prompt_index=values[5]
	display_distance=distance

func advance_guidance(game) -> void:
	while prompt_index<route.prompts.size() and distance>=route.cue_distance(prompt_index,game.driver.speed):
		var prompt: Array=route.prompts[prompt_index]
		prompt_index+=1
		if distance-prompt[0]<5: game.sound.guide(prompt[1])

func barriers() -> void:
	for x in [-5.7,3.1]:
		Art.solid(self,route.spot(10,x,2.36),Vector3(1.2,4.72,1.56))
	var parked_bus:=Art.solid(self,route.spot(2602,3.83,1.46),Vector3(2.46,2.92,10.15))
	parked_bus.basis=route.frame(2602).basis
	for j in [route.fork,route.bridge-20]:
		var nose:=Art.solid(self,route.spot(j-Route.NOSE,3.75,.45),Vector3(3.28,.89,2.8))
		nose.basis=route.frame(j-Route.NOSE).basis
		for k in range(-9,12,6):
			barrier_segment(j+k,2.16,2.16,3)
	for s in range(0,int(route.length),6):
		if route.has_wall(s): barrier_segment(s,2.21,2.21,3)
		if not route.rail_clear(s,3.01): continue
		if route.school_street(s):
			barrier_segment(s,route.inner(s)-.31,route.inner(s)-.31,3)
			barrier_segment(s,route.outer(s)+.31,route.outer(s)+.31,3)
		if route.bus_lane(s):
			for x in [-3.6,3.6]: barrier_segment(s,route.median(s-3)+x,route.median(s+3)+x,3)
		if route.center_rail(s): barrier_segment(s,route.median(s-3),route.median(s+3),3)

func barrier_segment(s: float,x1: float,x2: float,half: float) -> void:
	var a:=route.spot(s-half,x1,.55)
	var b:=route.spot(s+half,x2,.55)
	var rail:=Art.solid(self,(a+b)*.5,Vector3(.14,1.1,a.distance_to(b)+.02))
	rail.basis=Basis.looking_at(a.direction_to(b))

func add_vehicle(game,role: StringName,kind: StringName,s: float,x: float,paint: Color,pace: float,entry:=0.0) -> void:
	var car:=Vehicle.new()
	car.kind=kind
	car.track=x
	car.entry=entry
	add_child(car)
	car.setup(route.spot(s,x),route.forward(s),pace,paint,role)
	if entry>0: car.speed=0
	car.hide()
	car.collision_layer=0
	game.traffic.append(car)
	vehicles.append(car)
	offsets.append(s)

func populate(game) -> void:
	driver=game.driver
	# Only nearby vehicles run. A late arrival still sees the work trucks,
	# school traffic and station approach instead of an empty road.
	for i in 5:
		var s: float=[215,676,1584,2496,route.school-44][i]
		add_vehicle(game,&"local",&"suv" if i in [1,2] else &"sedan",s,0,WHITE if i in [1,2,4] else DARK,11.0+i%3,s-84)
	add_vehicle(game,&"local",&"suv",1179,0,WHITE,10.6,1110)
	add_vehicle(game,&"local",&"suv",1863,0,WHITE,12.9,1779)
	add_vehicle(game,&"shuttle",&"shuttle",1327,3.6,Color("#f3b821"),8.9,1244)
	add_vehicle(game,&"exit",&"suv",route.bridge-116,0,Color("#999d9e"),9.6,route.bridge-181)
	for i in 7:
		add_vehicle(game,&"opposite",&"box" if i==2 else &"sedan",58.0*i+18.0,0,WHITE if i%2 else DARK,11.3+i%3)
	for s in Route.WORK:
		add_vehicle(game,&"parked",&"flatbed",s,3.6,BLUE if s==323 else WHITE,0)
	for s in [280,330,340,631,724,737,1256,1450,1860,2260,2500,2780]:
		add_vehicle(game,&"adjacent",&"suv" if s%3 else &"sedan",s,-3.6,DARK if s%4 else WHITE,13.8,s-109)
	add_vehicle(game,&"local",&"flatbed",route.school+167,3.6,BLUE,8.7,route.school+104)
	add_vehicle(game,&"local",&"suv",route.length-160,0,WHITE,5.8,route.length-245)
	for i in 2:
		crossing.append(game.add_car(Vector3.ZERO,Vector3.RIGHT,11.0,i+2,&"cross"))
	move_traffic(game,0.0)

func indicator(car: Vehicle,s: float) -> int:
	if car.lane==&"parked": return 2
	if car.lane==&"exit" and s>route.bridge-111: return 1
	if car.lane==&"local":
		if car.kind==&"flatbed":
			if s>route.school+213 and s<route.school+296: return -1
			if s>route.length-268: return 1
		for k in [2,3]:
			if s>route.marks[k]-51 and s<route.marks[k]+6: return 1
	return 0

func track(car: Vehicle,s: float) -> float:
	if car.lane==&"exit": return route.exit_offset(s,route.bridge-20)
	if car.lane==&"opposite":
		var center:=route.median(s)
		for j in [route.marks[2],route.marks[3],route.school]:
			if absf(s-j)<17: center=lerpf(route.median(j-18),route.median(j+18),smoothstep(j-17,j+17,s))
		return center-1.93-3.6*(smoothstep(1100,1136,s)-smoothstep(1800,1836,s)+1.0-smoothstep(783,806,s))
	if car.lane==&"local" and car.kind==&"flatbed":
		var turn:=clampf((s-4185.0)/14,0,1.1)
		return car.track*(1.0-smoothstep(route.school+240,route.school+296,s))+14*turn*turn
	return car.track

func move_traffic(game,dt: float) -> void:
	if dt>0: advance_guidance(game)
	var player_x: float=(game.driver.position-route.at(distance)).dot(route.right(distance))
	for i in vehicles.size():
		var car: Vehicle=vehicles[i]
		var s:=offsets[i]
		var opposite:=car.lane==&"opposite"
		var sign_dir: float=-1 if opposite else 1
		if opposite and s<distance-110:
			s+=406
			offsets[i]=s
			car.speed=car.cruise
		var active:=s>route.marks[1]+8 and s<route.marks[6]-8 and absf(s-distance)<256
		if opposite and route.service_road(s) and s<route.bridge+66: active=false
		if (car.lane==&"exit" and s>=route.bridge-8) or (car.lane==&"shuttle" and s>2115): active=false
		if car.lane==&"local" and car.kind==&"flatbed" and s>4199: active=false
		if car.lane==&"adjacent" and (s>route.fork+65 or (s>route.marks[2]-10 and s<route.marks[3]+15)): active=false
		if not active:
			car.hide()
			car.collision_layer=0
			if opposite or (car.lane==&"adjacent" and distance>=car.entry) or s>=route.marks[6]-8:
				offsets[i]+=dt*car.cruise*sign_dir
			continue
		var x:=track(car,s)
		var pace:=car.cruise
		var waiting:=distance<car.entry and car.speed<=.01
		if car.lane==&"local":
			if s>route.school: pace=minf(8.3,pace)
			if s>route.length-250: pace=minf(5.6,pace)
			if car.kind==&"flatbed" and s>4180: pace=3.2
			for bend in [2,3]:
				if absf(s-route.marks[bend])<24: pace=minf(pace,5.0)
		for j in route.lights.size():
			if car.lane==&"exit" and route.lights[j]>=route.bridge-39: continue
			var line:=route.lights[j]+STOP if opposite else route.stop_line(route.lights[j])
			var gap: float=(line-s)*sign_dir-3
			if gap>=-.25 and gap<48 and route.phase(j,game.elapsed)!=0:
				pace=minf(pace,sqrt(7.0*maxf(0,gap)))
		for k in vehicles.size():
			if i==k or (vehicles[k].lane==&"opposite")!=opposite: continue
			if not vehicles[k].visible: continue
			var space: float=(offsets[k]-s)*sign_dir
			if absf(space)>46: continue
			if not opposite and absf(track(vehicles[k],offsets[k])-x)>2.05: continue
			if space<0 and space> -45: waiting=false
			if space>0 and space<46:
				var next_speed:=vehicles[k].speed
				pace=minf(pace,sqrt(next_speed*next_speed+6.0*maxf(space-6.6,0)))
		var merging: bool=car.kind==&"flatbed" and car.lane==&"local" and s>route.school+216 and s<route.school+296
		if not opposite and (absf(player_x-x)<2.12 or merging and absf(player_x)<2.12):
			var gap:=distance-s
			if gap>0 and gap<44: pace=minf(pace,sqrt(8.0*maxf(0,gap-7)))
			if merging and x>2.3 and gap> -5 and gap<=0: pace=0
		var before:=car.speed
		car.speed=0 if waiting else move_toward(car.speed,pace,dt*(5.8 if pace<before else 2.2))
		car.set_braking(car.lane!=&"parked" and (car.speed<before-.01 or car.speed<.2))
		s+=dt*car.speed*sign_dir
		offsets[i]=s
		var target:=route.spot(s,track(car,s))
		var ahead:=route.spot(s+sign_dir,track(car,s+sign_dir))
		place_car(game,car,target,target.direction_to(ahead),i)
	move_crossing(game,dt)

func move_crossing(game,dt: float) -> void:
	# Only straight intersections have a crossing stream. Keep the final part
	# of the red phase clear before releasing the waiting lane.
	for k in crossing.size():
		var car:=crossing[k]
		var present:=false
		for i in route.lights.size():
			var j:=route.lights[i]
			if absf(distance-j)>135 or route.crossing_only(j) or route.marks.has(j) or absf(j-route.bridge)<45 or route.service_road(j) and j!=route.fork: continue
			var t:=route.cycle(i,game.elapsed)-28.0-k*1.8
			var side:=1.0 if k==0 else -1.0
			var heading:=route.right(j)*side
			var origin:=route.spot(j,route.median(j))-route.forward(j)*side*2.1
			var p:=origin+heading*t*car.speed
			# The signal schedules entry. Once in the intersection a blocked
			# car continues from its real position until it has cleared the road.
			if car.visible and car.position.distance_squared_to(origin)<60*60:
				p=car.position+heading*car.speed*dt
				if (p-origin).dot(heading)>4.4*car.speed: continue
			elif absf(t)>4.4: continue
			place_car(game,car,p,heading)
			present=true
			break
		if not present:
			car.hide()
			car.collision_layer=0
