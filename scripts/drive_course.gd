extends "res://scripts/street.gd"

const DriveRoute = preload("res://scripts/drive_route.gd")
const Traffic = preload("res://scripts/traffic.gd")
const PracticeRules = preload("res://scripts/practice_rules.gd")
var rules:=PracticeRules.new()
const LAMP_COLORS := [Color("#12eb6e"),Color("#ffb115"),Color("#ff2315")]
const STOP := 19.0
var route: DriveRoute
var distance:=0.0
var display_distance:=0.0
var violations:=0
var lamps: Array[Array]=[]
var vehicles: Array[Traffic]=[]
var offsets: Array[float]=[]
# Stationary buses on this side of the street (route offset, lateral, half-length).
var parked_coaches: Array[Vector3]=[]
var passed:=0
var off_route:=0.0
var practice_enabled:=false
var practice_seed:=0

func configure_practice(enabled: bool,run_seed: int) -> void:
	practice_enabled=enabled
	practice_seed=run_seed

func hazard_active() -> bool:
	return false

func hazard_vehicle() -> Traffic:
	return null

func build(stage: int) -> void:
	stage_index=stage
	start=route.at(0)
	goal=route.at(route.length)
	signal_red=false
	barriers()
	if DisplayServer.get_name()=="headless": return
	build_scenery()
	for j in route.lights:
		var arm:=Node3D.new()
		add_child(arm)
		arm.transform=signal_mount(j)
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

func signal_mount(j: float) -> Transform3D:
	return route.frame(j-16).translated_local(Vector3(0,0,-21))

func build_scenery() -> void:
	pass

func barriers() -> void:
	pass

func populate(_game) -> void:
	pass

func move_traffic(_game,_dt: float) -> void:
	pass

func refresh_lights(t: float) -> void:
	for i in lamps.size():
		var phase:=route.phase(i,t)
		for j in lamps[i].size():
			var bulb: MeshInstance3D=lamps[i][j]
			var active:=phase==j%3
			var mat:=Art.emissive(LAMP_COLORS[phase],1.05) if active else Art.material(Color("#242a2c"))
			if bulb.material_override!=mat: bulb.material_override=mat

func snapshot() -> Array:
	return [distance,violations,passed,off_route,offsets.duplicate()]

func restore_state(values: Array) -> void:
	distance=values[0]
	violations=values[1]
	passed=values[2]
	off_route=values[3]
	offsets.assign(values[4])

func place_car(game,car: Traffic,target: Vector3,heading: Vector3,index:=-1) -> void:
	car.direction=heading
	car.rotation.y=atan2(-heading.x,-heading.z)
	car.rotation.x=asin(heading.y)
	var hit: KinematicCollision3D
	if car.visible and car.position.distance_squared_to(game.driver.position)<72:
		hit=car.move_and_collide(target-car.position)
	else:
		car.position=target
	if hit:
		game.driver.course_contact(-hit.get_normal(),car)
		if index>=0:
			# Keep the traffic simulation at the actual bumper, even after
			# several seconds waiting for the player to move out of the way.
			var sign_dir: float=-1 if car.lane==&"opposite" else 1
			offsets[index]-=sign_dir*maxf(0,(target-car.position).dot(heading))
			car.speed=0
		car.set_braking(true)
	elif index<0: car.set_braking(false)
	car.show()
	car.collision_layer=2

func tick(game,dt: float,old_position: Vector3) -> void:
	var car=game.driver
	var prev:=distance
	distance=route.curve.get_closest_offset(car.position)
	var delta: Vector3=car.position-route.at(distance)
	var side:=delta.dot(route.right(distance))
	if route.invades_bus_lane(distance,side,car.transform,Vector2(car.HALF_WIDTH,car.HALF_LENGTH)):
		game.end_route("FAIL  버스전용차로 침범","차체가 파란 경계선을 넘어 버스전용차로에 들어갔습니다. 경계선 오른쪽의 일반 차로로 주행하세요.",false)
		return
	var ahead:=route.forward(distance)
	var near_turn:=absf(route.signed_distance(distance))<15
	var outside:=side<route.inner(distance)+.64 or side>route.driving_edge(distance)-.64
	var wrong_way: bool=-car.basis.z.dot(ahead)<-.05
	if distance>=route.length-.2 and delta.dot(ahead)>5:
		game.end_route("도착 구역 통과",route.end_label+" 도착 지점의 민트색 구역 안에 정차하세요. T로 진입 직전부터 다시 운전할 수 있습니다.")
		return
	var against_flow:=side<route.median(distance)+.45 and not near_turn
	if ((outside or against_flow) and not near_turn) or (delta.length()>maxf(9.0,-route.median(distance)) and near_turn) or wrong_way:
		off_route+=dt
	else:
		off_route=0
	if off_route>.85 or (outside and not near_turn and (side>route.driving_edge(distance)+.3 or side<route.inner(distance)-.3)):
		if route.ramp_departure(distance,side):
			game.end_route("경로 이탈","고가도로 방면으로 진입했습니다. 병점역은 분리봉 오른쪽의 파란 유도선을 따라가세요. T로 분기 전부터 다시 운전할 수 있습니다.")
			return
		game.end_route("중앙선 침범" if against_flow else "경로 이탈","주행 차로를 벗어났습니다. T로 직전부터 다시 운전할 수 있습니다.")
		return
	if dt>0:
		for i in route.lights.size():
			var line:=route.stop_line(route.lights[i])-2.06
			if prev<line and distance>=line and route.phase(i,game.elapsed)==2:
				violations+=1
				if practice_enabled:
					rules.fail(game,"신호 위반","적색 신호에 앞범퍼가 정지선을 넘었습니다. 속도를 미리 줄이고 정지선 앞에 멈추세요.")
					return
		if passed<route.marks.size()-1 and distance>=route.marks[passed]+4:
			passed+=1
	display_distance=distance
	refresh_lights(game.elapsed)
	move_traffic(game,dt)
	if practice_enabled and dt>0:
		var old_x:=(old_position-route.at(prev)).dot(route.right(prev))
		if rules.evaluate(game,prev,old_x,distance,side,dt): return
	car.update_course_shake(dt)
	game.update_hud()
	game.recorder.capture(game)
	if passed!=route.marks.size()-1 or wrong_way: return
	if distance<=route.length-4.5 or absf(side)>=1.49 or delta.dot(ahead)>=2.6 or absf(car.speed)>=.08 or car.reversing: return
	game.state=game.State.CLEAR
	game.record_result(route.end_label+" 도착",route.start_label+"에서 "+route.end_label+"까지 주행을 마쳤습니다.","코스 메뉴",true)
	game.profile.complete(stage_index,game.report.points,practice_enabled)
	game.display_result()
