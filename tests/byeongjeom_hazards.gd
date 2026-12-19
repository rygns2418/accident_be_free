extends "res://tests/course.gd"

const Road = preload("res://scripts/dongtan.gd")
const TRIAL_SPEED:=13.3
var road: Road

func run() -> void:
	g=load("res://main.tscn").instantiate()
	g.profile.persist=false
	root.add_child(g)
	g.set_physics_process(false)
	g.practice_mode=false
	g.begin(Game.Route.INDEX,803)
	await physics_frame
	road=g.course
	check(not road.hazards and not road.hazard_active() and road.hazard_vehicle()==null and
		not g.traffic.any(func(car): return car.lane==&"red_runner"),"free drive has no practice actors or events")
	var first:=Road.Hazards.new(803)
	var same:=Road.Hazards.new(803)
	var other:=Road.Hazards.new(804)
	check(first.brake_after==same.brake_after and first.reaction_time==same.reaction_time and
		first.brake_after!=other.brake_after and first.reaction_time!=other.reaction_time,
		"events vary between runs and repeat for the same seed")
	await setup_run(false)
	check_guards()
	await setup_run(true)
	check_crossing()
	for cross in [false,true]:
		for reacts in [true,false]:
			await setup_run(cross)
			await exercise(cross,reacts)
	g.sound.shutdown()
	quit(1 if failed else 0)

# Isolate a straight segment and let the normal steering, pedal, light,
# collision, scoring and replay systems run from the initial conditions.
func setup_run(cross: bool) -> void:
	g.practice_mode=true
	g.begin(Game.Route.INDEX,803)
	await physics_frame
	road=g.course
	var r:=road.route
	var start:=2381.0 if cross else 2260.0
	g.elapsed=fposmod(2-r.cycle(r.lights.find(2520.0),0),34)
	g.driver.transform=r.frame(start)
	g.driver.speed=TRIAL_SPEED
	road.distance=start
	road.display_distance=start
	road.passed=4
	for car in road.vehicles:
		car.hide()
		car.collision_layer=0
		car.entry=9000
		car.speed=0
	if not cross: lead_at(31)
	g.recorder.frames.clear()
	g.recorder.capture(g,true)

func lead_at(gap: float) -> void:
	var idx:=2
	var car:=road.vehicles[idx]
	var s:=road.distance+gap
	road.offsets[idx]=s
	car.speed=TRIAL_SPEED
	road.place_car(g,car,road.route.at(s),road.route.forward(s),idx)

func check_guards() -> void:
	lead_at(10)
	road.move_traffic(g,DT)
	check(road.hazards.brake_index<0,"no surprise stop inside the driver's reaction distance")
	lead_at(31)
	var car:=road.vehicles[7]
	car.speed=14
	road.offsets[7]=road.distance-8
	road.place_car(g,car,road.route.at(road.offsets[7]),road.route.forward(road.offsets[7]),7)
	road.move_traffic(g,DT)
	check(road.hazards.brake_index<0,"a close following vehicle defers the brake event")
	car.hide()
	car.collision_layer=0
	road.move_traffic(g,DT)
	check(road.hazards.brake_index==2 and road.vehicles[2].braking,"the original lead brakes and illuminates its lamps once safe")

func check_crossing() -> void:
	var r:=road.route
	var h:=road.hazards
	var query:=PhysicsShapeQueryParameters3D.new()
	query.collision_mask=1
	var body: CollisionShape3D=h.runner.get_child(0)
	query.shape=body.shape
	var state:=road.get_world_3d().direct_space_state
	var clear:=true
	for j in [368.0,1400.0,r.COACH_JUNCTION,2191.0,2520.0,r.GARAGE_SIGNAL,r.length-343]:
		for x in range(-52,18):
			var p: Vector3=r.frame(j)*Vector3(x,0,-h.CROSS_LANE)
			query.transform=Transform3D(Basis.looking_at(-r.right(j)),p)*body.transform
			if state.intersect_shape(query,1): clear=false
	check(clear,"runner crosses all candidate streets without cutting through a solid island or bus")
	var j:=2520.0
	var idx:=r.lights.find(j)
	var s:=j+h.CROSS_LANE-TRIAL_SPEED*3.45
	var x:=-7.2
	road.distance=s
	g.driver.transform=r.frame(s).translated_local(Vector3(x,0,0))
	g.elapsed=fposmod(25-r.cycle(idx,0),34)
	road.move_traffic(g,DT)
	check(not road.hazard_active(),"no red runner while through traffic is stopped at red")
	g.elapsed=fposmod(6-r.cycle(idx,0),34)
	road.move_traffic(g,DT)
	var wait_at: float=j+h.CROSS_LANE-4.6
	check(h.cross_clearance(road.vehicles[2],wait_at,0)==0 and h.cross_clearance(road.vehicles[2],wait_at+.01,0)==0,
		"waiting traffic keeps its clearance until the runner has crossed")
	var measured:=false
	for i in 275:
		g.elapsed+=DT
		road.move_traffic(g,DT)
		if absf(h.runner_x-x)<.25 and road.hazard_vehicle()==h.runner: measured=true
	check(measured and h.runner_x<x-4 and road.hazard_vehicle()==null and road.hazard_active(),
		"an inner-lane driver remains exposed until the runner actually passes their lane")
	check(h.cross_clearance(road.vehicles[2],wait_at,0)==INF,"the waiting lane reopens after the crossing")

func exercise(cross: bool,reacts: bool) -> void:
	var label:="crossing" if cross else "lead"
	var onset:=-1
	var restored:=false
	var passed:=false
	var stopped:=false
	var before:=0.0
	for i in 1450:
		var elapsed:=(i-onset)*DT if onset>=0 else -1.0
		var avoid:=reacts and elapsed>.95 and road.hazard_vehicle()!=null
		var v:=g.driver.speed
		var target:=TRIAL_SPEED
		if reacts and not cross and onset>=0 and not road.hazard_vehicle():
			target=minf(target,sqrt(maxf(0,road.offsets[2]-road.distance-10)*4.5))
		g.simulate(DT,not avoid and v<target-.06,v>0 and (avoid or v>target+.25),false,steer(road.route.curve),0)
		if g.state!=Game.State.DRIVING: break
		if onset<0 and road.hazard_vehicle():
			onset=i
			before=road.distance
			var car:=road.hazard_vehicle()
			check(road.hazard_active() and car.visible and car.collision_layer==2 and
				(car==road.hazards.runner if cross else car==road.vehicles[2]),label+" is a live physical actor")
			if cross:
				var k:=road.route.lights.find(2520.0)
				check(road.hazards.junction==2520 and road.route.phase(k,g.elapsed)==0 and before<2480,
					"the driver has green and can see the cross street before entering")
		if reacts and onset>=0 and i==onset+34:
			var frame: Dictionary=g.recorder.frames.back()
			var car:=road.hazard_vehicle()
			var saved_position: Vector3=frame.a[g.recorder.actors.find(car)][0].origin
			var expected: Array=frame.course[6].duplicate()
			g.recorder.apply(g,frame.t-g.recorder.frames.front().t,true)
			restored=road.hazards.snapshot()==expected and road.hazard_vehicle()==car and car.visible and car.position.distance_to(saved_position)<.01
		if onset>=0 and g.driver.speed<.1 and road.hazard_active(): stopped=true
		if onset>=0 and road.distance>before+65 and not road.hazard_active():
			passed=true
			break
		if i%60==0: await physics_frame
	check(onset>=0,label+" triggers during an unobstructed approach")
	if reacts:
		check(restored,label+" resumes with the same timer, position and actor on rewind")
		check(stopped and passed and g.state==Game.State.DRIVING and road.rules.hazard_count==1 and
			road.rules.responses==1 and road.rules.slow_time==0 and not g.driver.contact_hold,
			label+" leaves time to react, stop, and clear the incident without penalty")
		if cross:
			g.recorder.revisit(g,"지상 차로")
			check(road.distance<2385 and not road.hazards.runner.visible and not road.hazard_active() and
				road.hazards.acceleration==0 and road.rules.hazard_count==0,"revisit before the hazard rearms it")
	else:
		var expected:="교차 차량 충돌" if cross else "앞차 추돌"
		check(g.state==Game.State.CRASHED and str(g.report.get("title","")).contains(expected),
			label+" causes a real collision if ignored")
