extends "res://scripts/street.gd"

const Route = preload("res://scripts/dongtan_route.gd")
const Scenery = preload("res://scripts/course_scenery.gd")
const Traffic = preload("res://scripts/traffic.gd")
const LAMP_COLORS := [Color("#12eb6e"),Color("#ffb115"),Color("#ff2315")]
const STOP := 19.0
var route:=Route.new()
var distance:=0.0
var violations:=0
var lamps: Array[Array]=[]
var vehicles: Array[Traffic]=[]
var offsets: Array[float]=[]
var crossing: Array[Traffic]=[]
var passed:=0
var off_route:=0.0

func build(stage: int) -> void:
	stage_index=stage
	start=route.at(0)
	goal=route.at(route.length)
	signal_red=false
	barriers()
	if DisplayServer.get_name()=="headless": return
	build_sky(85)
	Scenery.new().build(self,route)
	for j in route.lights:
		var arm:=Node3D.new()
		add_child(arm)
		arm.transform=route.frame(j-16).translated_local(Vector3(0,0,-21))
		Art.box(arm,Vector3(2.84,2.91,0),Vector3(.18,5.82,.18),Color("#515961"))
		Art.box(arm,Vector3(-1.34,5.8,0),Vector3(8.54,.14,.14),Color("#515961"))
		var heads: Array=[]
		for x in [0.0,-4.68]:
			Art.box(arm,Vector3(x,5.5,0),Vector3(2.24,.76,.33),Color("#13181d"))
			for k in 3:
				var bulb:=Art.oval(arm,Vector3(x+.67*(1-k),5.51,.19),Vector3(.55,.55,.17),Color("#212428"))
				heads.append(bulb)
		lamps.append(heads)
	refresh_lights(0)

func barriers() -> void:
	# Match the solid gate pillars, bus separators, school fence and retaining
	# wall. Keep crosswalks and intersection mouths open for turning vehicles.
	for x in [-5.7,3.1]:
		Art.solid(self,route.spot(10,x,2.36),Vector3(1.2,4.72,1.56))
	for s in range(0,int(route.length),6):
		if absf(route.signed_distance(s))<22: continue
		var edges: Array[float]=[]
		if s>route.marks[0] and s<route.marks[1]:
			edges=[route.inner(s)-.31,route.outer(s)+.31]
		elif s>route.marks[1] and s<route.marks[2]:
			edges=[-12.65,-5.35]
		if s>route.marks[5] and s<route.marks[6]: edges.append(route.median(s))
		if s>route.marks[5]-55 and s<route.marks[5]+130: edges.append(2.21)
		for x in edges:
			var a:=route.spot(s-3,x,.55)
			var b:=route.spot(s+3,x,.55)
			var rail:=Art.solid(self,(a+b)*.5,Vector3(.14,1.1,a.distance_to(b)+.02))
			rail.basis=Basis.looking_at(a.direction_to(b))

func refresh_lights(t: float) -> void:
	for i in lamps.size():
		var phase:=route.phase(i,t)
		for j in lamps[i].size():
			var bulb: MeshInstance3D=lamps[i][j]
			var active:=phase==j%3
			var mat:=Art.emissive(LAMP_COLORS[phase],1.05) if active else Art.material(Color("#242a2c"))
			if bulb.material_override!=mat: bulb.material_override=mat

func populate(game) -> void:
	# The same cars persist through pause, replay and rewind.
	for i in 11:
		var ahead:=i<5
		var s:=215.0+i*815 if ahead else 58.0*(i-5)+18.0
		var speed:=9.2+(i%3)*1.25 if ahead else 11.3+i%3
		var car: Traffic=game.add_car(route.at(s),route.forward(s),speed,(i+2)%6,&"local" if ahead else &"opposite")
		vehicles.append(car)
		offsets.append(s)
	for i in 2:
		crossing.append(game.add_car(Vector3.ZERO,Vector3.RIGHT,11.0,i+2,&"cross"))
	move_traffic(game,0.0)

func snapshot() -> Array:
	return [distance,violations,passed,off_route,offsets.duplicate()]

func restore_state(values: Array) -> void:
	distance=values[0]
	violations=values[1]
	passed=values[2]
	off_route=values[3]
	offsets.assign(values[4])

func move_traffic(game, dt: float) -> bool:
	for i in vehicles.size():
		var car:=vehicles[i]
		var s:=offsets[i]
		var opposite:=car.lane==&"opposite"
		var sign_dir: float=-1 if opposite else 1
		var pace:=car.cruise
		# Recycle oncoming cars beyond the mirror range, outside the driving view.
		if opposite and s<distance-125:
			s+=415.0
			car.speed=pace
		for j in route.lights.size():
			var gap: float=(route.lights[j]-s)*sign_dir-STOP-3
			if gap<-.25 or gap>38: continue
			if route.phase(j,game.elapsed)!=0:
				pace=minf(pace,sqrt(7.0*maxf(0,gap)))
		for k in vehicles.size():
			if i==k or vehicles[k].lane!=car.lane: continue
			var space: float=(offsets[k]-s)*sign_dir
			if space>0 and space<38: pace=minf(pace,sqrt(7.0*maxf(space-7,0)))
		if not opposite:
			var gap:=distance-s
			if gap>0 and gap<44 and absf((game.driver.position-route.at(distance)).dot(route.right(distance)))<2:
				pace=minf(pace,sqrt(8.0*maxf(0,gap-7)))
		for bend in [2,3]:
			if absf(s-route.marks[bend])<24: pace=minf(pace,5.0)
		var before:=car.speed
		car.speed=move_toward(car.speed,pace,dt*(5.8 if pace<before else 2.2))
		car.set_braking(car.speed<before-.01 or car.speed<.2)
		s+=dt*car.speed*sign_dir
		offsets[i]=s
		var active:=s>route.marks[1]+7 and s<route.marks[6]-12 and absf(s-distance)<295
		if not active:
			car.hide()
			car.collision_layer=0
			continue
		var offset:=0.0
		if opposite:
			offset=2*route.median(s)
			for k in [2,3,5]:
				var d:=route.marks[k]
				if absf(s-d)<14:
					offset=lerpf(2*route.median(d-16),2*route.median(d+16),smoothstep(d-14,d+14,s))
		var target:=route.spot(s,offset)
		var heading:=route.forward(s)*sign_dir
		if place_car(game,car,target,heading): return true
	return move_crossing(game)

func place_car(game,car: Traffic,target: Vector3,heading: Vector3) -> bool:
	car.direction=heading
	car.rotation.y=atan2(-heading.x,-heading.z)
	if car.visible and car.position.distance_squared_to(target)<4 and car.position.distance_squared_to(game.driver.position)<72:
		var hit:=car.move_and_collide(target-car.position)
		if hit:
			game.finish_crash(car,-hit.get_normal())
			return true
	else: car.position=target
	car.show()
	car.collision_layer=2
	return false

func move_crossing(game) -> bool:
	# Only straight intersections have a crossing stream. Keep the final part
	# of the red phase clear before releasing the waiting lane.
	for k in crossing.size():
		var car:=crossing[k]
		var present:=false
		for i in route.lights.size():
			var j:=route.lights[i]
			if absf(distance-j)>135 or route.marks.has(j): continue
			var t:=route.cycle(i,game.elapsed)-28.0-k*1.8
			if absf(t)>4.4: continue
			var side:=1.0 if k==0 else -1.0
			var heading:=route.right(j)*side
			var p:=route.spot(j,route.median(j)+side*t*car.speed)-route.forward(j)*side*2.1
			if place_car(game,car,p,heading): return true
			present=true
			break
		if not present:
			car.hide()
			car.collision_layer=0
	return false

func tick(game,dt: float) -> void:
	var car=game.driver
	var prev:=distance
	distance=route.curve.get_closest_offset(car.position)
	var delta: Vector3=car.position-route.at(distance)
	var side:=delta.dot(route.right(distance))
	var ahead:=route.forward(distance)
	var near_turn:=absf(route.signed_distance(distance))<15
	var outside:=side<route.inner(distance)+.64 or side>route.outer(distance)-.64
	var wrong_way: bool=-car.basis.z.dot(ahead)<-.05
	if distance>=route.length-.2 and (delta.dot(ahead)>5 or (car.speed<.08 and delta.dot(ahead)>2.6)):
		game.end_route("도착 구역 통과","병점역 앞 민트색 구역 안에 정차하세요. T로 진입 직전부터 다시 운전할 수 있습니다.")
		return
	var against_flow:=side<route.median(distance)+.45 and not near_turn
	if ((outside or against_flow) and not near_turn) or (delta.length()>9 and near_turn) or wrong_way:
		off_route+=dt
	else:
		off_route=0
	if off_route>.85 or (outside and not near_turn and (side>route.outer(distance)+.3 or side<route.inner(distance)-.3)):
		game.end_route("중앙선 침범" if against_flow else "경로 이탈","주행 차로를 벗어났습니다. T로 직전부터 다시 운전할 수 있습니다.")
		return
	if dt>0:
		for i in route.lights.size():
			var line:=route.lights[i]-STOP-2.06
			if prev<line and distance>=line and route.phase(i,game.elapsed)==2: violations+=1
		if passed<route.marks.size()-1 and distance>=route.marks[passed]+4:
			passed+=1
	refresh_lights(game.elapsed)
	if move_traffic(game,dt): return
	game.update_hud()
	game.recorder.capture(game)
	if passed==route.marks.size()-1 and distance>route.length-4.5 and absf(side)<1.49 and delta.dot(ahead)<2.6 and car.speed<.08 and not wrong_way:
		game.state=game.State.CLEAR
		game.record_result("병점역 도착","정문에서 병점역까지 주행을 마쳤습니다.","코스 메뉴",true)
		game.profile.complete(Route.INDEX,game.report.points)
		game.display_result()
