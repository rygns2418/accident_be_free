extends "res://tests/course.gd"

const HomeTraffic = preload("res://scripts/home_traffic.gd")
const Car = HomeTraffic.Traffic
var road: HomeTraffic

func run() -> void:
	g=load("res://main.tscn").instantiate()
	g.profile.persist=false
	root.add_child(g)
	g.set_physics_process(false)
	await begin_run(false)
	check(not road.hazards and not g.traffic.any(func(car): return car.lane==&"red_runner"),
		"home free drive has no practice incidents")
	check_corridors()
	check_left_turn()
	flow(13.3)
	if "--extended" in OS.get_cmdline_user_args():
		for pace in [9.2,16.1]:
			await begin_run(false)
			g.elapsed=11.0
			flow(pace)
	for cross in [false,true]:
		for avoid in [false,true]:
			await begin_run(true)
			await hazard(cross,avoid)
	g.sound.shutdown()
	quit(1 if failed else 0)

func begin_run(practice: bool) -> void:
	g.practice_mode=practice
	g.begin(Game.HOME_INDEX,803)
	await physics_frame
	road=g.course
	if not practice:
		check(g.recorder.actors.size()>g.traffic.size() and g.traffic.all(func(car): return g.recorder.actors.has(car)),
			"all return actors are registered before the first frame")

func check_corridors() -> void:
	var state:=road.get_world_3d().direct_space_state
	var query:=PhysicsShapeQueryParameters3D.new()
	query.collision_mask=1
	var tested:={}
	for n in road.vehicles.size():
		var car: HomeTraffic.Vehicle=road.vehicles[n]
		var key:=[car.lane,car.track,car.right_at]
		if tested.has(key): continue
		tested[key]=true
		var body: CollisionShape3D=car.get_child(0)
		query.shape=body.shape
		var finish:=minf(car.right_at+41,road.straight_exit(car)+50)
		if car.lane==&"station_bus": finish=road.STATION_STOP
		var first:=int(road.offsets[n]) if car.lane!=&"opposite" else 12
		var collisions: Array=[]
		for s in range(first,int(finish)+1):
			road.distance=s
			if not road.traffic_active(car,s,100): continue
			var a:=road.traffic_point(car,s)
			var b:=road.traffic_point(car,s+1)
			query.transform=Transform3D(Basis.looking_at(a.direction_to(b)),a)*body.transform
			if state.intersect_shape(query,1) and collisions.size()<6: collisions.append(s)
		check(collisions.is_empty(),"clear path for %s from %d m, conflicts %s"%[car.lane,first,collisions])
	road.distance=0
	var cross_body: CollisionShape3D=road.crossing[0].get_child(0)
	query.shape=cross_body.shape
	var blocked:={}
	for j in road.route.lights:
		for k in 2:
			if not road.crossing_open(j,k): continue
			var axis:=road.crossing_axis(j,1.0 if k==0 else -1.0)
			for d in range(-48,49):
				query.transform=axis.translated_local(Vector3(0,0,d))*cross_body.transform
				if state.intersect_shape(query,1): blocked[[j,k]]=d
	check(blocked.is_empty(),"side vehicles clear the guardrails, conflicts %s"%[blocked])

func check_left_turn() -> void:
	var j:=road.route.marks[3]
	var local:=road.vehicles[road.vehicles.find_custom(func(car): return car.lane==&"local")]
	var through:=road.vehicles[road.vehicles.find_custom(func(car): return car.lane==&"through")]
	var opposite:=road.vehicles[road.vehicles.find_custom(func(car): return car.lane==&"opposite")]
	var nearest:=INF
	for d in range(-33,33):
		var a:=road.traffic_point(opposite,j+d)
		for k in range(-33,33):
			nearest=minf(nearest,a.distance_to(road.traffic_point(local,j+k)))
			nearest=minf(nearest,a.distance_to(road.traffic_point(through,j+k)))
	check(nearest>3.1,"oncoming path clears both protected-left and through traffic (%.2f m)"%nearest)
	check(road.indicator(local,j-26)==-1 and road.indicator(through,j-26)==0 and
		road.traffic_point(through,j+45).distance_to(road.route.at(j+45))>32,
		"adjacent lane continues straight at the protected left")

func check_cross_paths() -> void:
	var state:=road.get_world_3d().direct_space_state
	var query:=PhysicsShapeQueryParameters3D.new()
	query.collision_mask=1
	var body: CollisionShape3D=road.hazards.runner.get_child(0)
	query.shape=body.shape
	var blocked:={}
	for j in road.hazards.crossings:
		var axis:=road.route.frame(j)
		for x in range(-52,18):
			var p:=axis*Vector3(x,0,-road.hazards.CROSS_LANE)
			query.transform=Transform3D(Basis.looking_at(-axis.basis.x),p)*body.transform
			if state.intersect_shape(query,1): blocked[j]=x
	check(blocked.is_empty(),"practice crossing paths avoid fixed scenery %s"%[blocked])

func overlap(a: Car,b: Car) -> bool:
	if a.position.distance_squared_to(b.position)>94: return false
	var box_a: CollisionShape3D=a.get_child(0)
	var box_b: CollisionShape3D=b.get_child(0)
	var size_a: Vector3=box_a.shape.size*.5
	var size_b: Vector3=box_b.shape.size*.5
	var d:=a.position-b.position
	for axis in [a.basis.x,a.basis.z,b.basis.x,b.basis.z]:
		var ra:=absf(a.basis.x.dot(axis))*size_a.x+absf(a.basis.z.dot(axis))*size_a.z
		var rb:=absf(b.basis.x.dot(axis))*size_b.x+absf(b.basis.z.dot(axis))*size_b.z
		if absf(d.dot(axis))>=ra+rb-.04: return false
	return true

# Exercise the continuous flow with a moving observer. The observer follows
# the route centre and respects signals and queues. The separate impact
# trials below use actual player physics, pedals and collision callbacks.
func flow(pace: float) -> void:
	var r:=road.route
	var s:=0.0
	var v:=0.0
	var dt:=.1
	var stopped:={}
	var released:={}
	var overlaps:={}
	var crossed:={}
	var red_runs:={}
	var sensor:=road.vehicles[0]
	var bus_at_stop:=false
	var service:=road.vehicles.find_custom(func(car): return car.lane==&"bus_lane")
	var dwell:={2124:0.0,2596:0.0}
	var turned:=false
	var departure_time:=-1.0
	for tick in 8500:
		g.elapsed+=dt
		var target:=pace
		for i in r.lights.size():
			var gap:=r.stop_line(r.lights[i])-s-3.4
			if gap>=0 and gap<55 and r.phase(i,g.elapsed)!=0: target=minf(target,sqrt(6*gap))
		for i in road.vehicles.size():
			var car:=road.vehicles[i]
			var space:=road.offsets[i]-s
			if not car.visible or car.lane==&"opposite" or space<=0 or space>=65: continue
			if absf(road.track(car,road.offsets[i]))<2: target=minf(target,road.follow_speed(space,car.speed))
		v=move_toward(v,target,dt*(2.5 if v<target else 5.8))
		s+=dt*v
		g.driver.transform=r.frame(s)
		g.driver.speed=v
		road.distance=s
		var before:=road.offsets.duplicate()
		road.move_traffic(g,dt)
		var departing:=road.vehicles[1]
		if departure_time<0 and departing.visible and departing.position.x>=0 and departing.direction.x>.95:
			departure_time=(tick+1)*dt
		var visible: Array[Car]=[]
		for i in road.vehicles.size():
			var car:=road.vehicles[i]
			if not car.visible: continue
			visible.append(car)
			if car==sensor:
				if road.offsets[i]>=road.STATION_STOP-.05 and car.braking: bus_at_stop=true
				continue
			if i==service:
				for stop in dwell:
					if absf(road.offsets[i]-stop)<.05 and car.speed<.1 and car.braking:
						dwell[stop]+=dt
				if road.offsets[i]>r.marks[3]+30 and absf(road.track(car,road.offsets[i]))<.5:
					turned=true
			if car.speed<.1 and car.braking: stopped[i]=true
			if stopped.has(i) and car.speed>2: released[i]=true
			for k in r.lights.size():
				var light:=r.lights[k]
				if absf(light-before[i])>38 or r.phase(k,g.elapsed)!=2: continue
				var dir:= -1 if car.lane==&"opposite" else 1
				var stop:=road.signal_line(car,before[i],light)-(road.extra_half_length(car)+2.07)*dir
				if (before[i]-stop)*dir<0 and (road.offsets[i]-stop)*dir>0: red_runs[[i,light]]=[s,before[i],stop,road.offsets[i],car.speed,r.cycle(k,g.elapsed)]
		for car in road.crossing:
			if car.visible:
				visible.append(car)
				for k in r.lights.size():
					if car.position.distance_squared_to(r.at(r.lights[k]))<14*14:
						crossed[k]=true
		for i in visible.size():
			for j in i:
				if overlap(visible[i],visible[j]):
					var pair:=[g.traffic.find(visible[i]),g.traffic.find(visible[j])]
					if not overlaps.has(pair):
						overlaps[pair]=roundi(s)
						print("conflict ",pair," s ",s," t ",g.elapsed," ",visible[i].position," ",visible[j].position)
						for item in pair:
							if item<road.offsets.size(): print("car ",item," lane ",road.vehicles[item].lane," offset ",road.offsets[item]," speed ",road.vehicles[item].speed)
		if s>=r.marks[6]+9: break
	check(s>r.marks[6],"traffic clears through the apartment turn, %.0f m / %.1f s"%[s,g.elapsed])
	check(absf(departure_time-2.5)<.2,"grey SUV passes left to right in front of the exit after %.1f seconds"%departure_time)
	check(bus_at_stop,"city bus brakes into the station-side stop")
	check(dwell[2124]>=4.9 and dwell[2596]>=4.9 and turned,
		"reserved-lane bus serves both platforms before joining the protected left, dwell %s"%[dwell])
	check(released.size()>=10,"moving queues stop then release on green (%d actors)"%released.size())
	check(crossed.size()>=4,"side traffic moves through several intersections (%d)"%crossed.size())
	check(red_runs.is_empty(),"no red stop-bar crossings %s"%[red_runs])
	check(overlaps.is_empty(),"no intersecting vehicle bodies %s"%[overlaps])

func hazard(cross: bool,avoid: bool) -> void:
	if cross and not avoid: check_cross_paths()
	var start:=2470.0 if cross else 1608.0
	var r:=road.route
	var label:="crossing" if cross else "lead"
	road.distance=start
	road.display_distance=start
	road.passed=3
	g.elapsed=fposmod(3-r.cycle(r.lights.find(2530.0),0),34)
	g.driver.transform=r.frame(start)
	g.driver.speed=12.6
	for car in road.vehicles:
		car.hide()
		car.collision_layer=0
		car.entry=9000
		car.speed=0
	var lead:=road.vehicles.find_custom(func(car): return car.lane==&"local" and car.kind==&"suv")
	if not cross:
		road.offsets[lead]=start+32
		road.vehicles[lead].speed=12.6
		road.place_car(g,road.vehicles[lead],r.at(start+32),r.forward(start+32),lead)
	g.recorder.frames.clear()
	g.recorder.capture(g,true)
	var onset:=-1
	var restored:=false
	for i in 1100:
		var brake:=avoid and onset>=0 and i-onset>54 and road.hazard_vehicle()!=null
		var target:=12.6
		if avoid and not cross and onset>=0:
			target=minf(target,sqrt(4.8*maxf(0,road.offsets[lead]-road.distance-10)))
		var v:=g.driver.speed
		g.simulate(DT,not brake and v<target-.08,v>0 and (brake or v>target+.2),false,steer(r.curve),0)
		if g.state!=Game.State.DRIVING: break
		if onset<0 and road.hazard_vehicle(): onset=i
		if onset>=0 and i==onset+21:
			var frame: Dictionary=g.recorder.frames.back()
			var actor:=road.hazard_vehicle()
			var pose: Transform3D=frame.a[g.recorder.actors.find(actor)][0]
			g.recorder.apply(g,frame.t-g.recorder.frames.front().t,true)
			restored=road.hazards.snapshot()==frame.course[6] and actor==road.hazard_vehicle() and actor.visible and actor.collision_layer==2 and actor.transform.is_equal_approx(pose)
		if road.distance>start+81 and not road.hazard_active(): break
		if i%60==0: await physics_frame
	check(onset>=0 and restored,label+" replay restores actor identity, position, timing and contact layer")
	if avoid:
		check(g.state==Game.State.DRIVING and road.distance>start+81 and road.rules.responses==1,label+" avoidable by pedal braking")
		if cross:
			g.recorder.revisit(g,"마당뫼")
			check(not road.hazards.runner.visible and road.distance<2471 and not road.hazard_active(),"checkpoint restores the approach before the incident")
	else:
		var expected:="교차 차량 충돌" if cross else "앞차 추돌"
		check(g.state==Game.State.CRASHED and str(g.report.get("title","")).contains(expected),label+" real body contact if ignored")
