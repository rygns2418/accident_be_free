extends "res://tests/controls.gd"

const Station = preload("res://scripts/dongtan.gd")
var road: Station

func run() -> void:
	g=load("res://main.tscn").instantiate()
	g.profile.persist=false
	root.add_child(g)
	g.set_physics_process(false)
	g.begin(g.Route.INDEX)
	await physics_frame
	road=g.course
	check_corridors()
	var r:=road.route
	var adjacent:=road.vehicles.find_custom(func(car): return car.lane==&"adjacent")
	var truck:=road.vehicles.find_custom(func(car): return car.lane==&"local" and car.kind==&"flatbed")
	var oncoming:=road.vehicles.find_custom(func(car): return car.lane==&"opposite")
	var queue:=road.vehicles[adjacent]
	var first:=road.traffic_point(queue,r.marks[2])
	var second:=road.traffic_point(queue,r.marks[3]+34.0)
	check(first.distance_to(r.spot(r.marks[2],-3.6))<.01 and second.distance_to(r.at(r.marks[3]+34))>15,"left stream follows the first right and continues straight at the second")
	check(road.traffic_point(road.vehicles[1],r.marks[6]+25).distance_to(r.at(r.length))>18,"a station lead continues straight past the car park")
	for s in [2581.0,2760.0,3080.0]:
		var p:=road.traffic_point(road.vehicles[oncoming],s)
		check(p.distance_to(r.spot(s,r.main_edge(s)-10.8,r.main_height(s)))<.01,"oncoming traffic follows the main carriageway at %.0f m"%s)
	check(road.indicator(road.vehicles[0],323)==1 and road.track(road.vehicles[0],372)>11,"dark sedan signals by the work truck and takes the right turn")
	var surface:=road.vehicles.find_custom(func(car): return car.lane==&"surface")
	var ramp:=r.marks[5]+46
	check(road.traffic_point(road.vehicles[surface],ramp).distance_to(r.spot(ramp,r.ramp_offset(ramp),r.ramp_height(ramp)))<.01,"left traffic continues up the separate ramp")
	var stop:=r.stop_line(368.0)-2.85
	for i in 3:
		var n:=adjacent+i
		road.offsets[n]=stop-10*i
		road.vehicles[n].speed=0
		road.vehicles[n].show()
	for i in 120:
		advance(310,21+i*.08,.08)
	var spacing:=road.offsets[adjacent]-road.offsets[adjacent+1]
	check(absf(road.offsets[adjacent]-stop)<.05 and spacing>6.3 and spacing<7 and queue.braking,"red queue stops behind the bar with bumper clearance")
	advance(310,34.1,.1)
	check(queue.speed>0 and road.vehicles[adjacent+1].speed==0,"following drivers wait for the leader to pull away")
	for i in 60: advance(310,34.2+i*.08,.08)
	check(road.vehicles[adjacent+2].speed>2 and road.offsets[adjacent+2]>stop-13,"all three cars release in order")
	# The middle road has a separate stream below the green signal,
	# then a short waiting pocket on the surface, not on the flyover.
	for i in 100: advance(r.fork-170+i*.84,51+i*.08,.08)
	var group:=0
	for car in road.vehicles:
		if car.visible and car.lane==&"opposite" and car.entry>0: group+=1
	check(group==3,"an opposing platoon approaches the fork in the second lane")
	advance(3400,71,.05)
	var waiting:=0
	for n in road.vehicles.size():
		var car:=road.vehicles[n]
		if not car.visible or car.lane!=&"opposite" or car.cruise!=0: continue
		var s:=road.offsets[n]
		var x: float=(car.position-r.at(s)).dot(r.right(s))
		if car.braking and absf(car.position.y-r.at(s).y)<.02 and x<r.median(s)-1.5 and x>r.median(s)-r.opposing_width(s)+1.2:
			waiting+=1
	check(waiting==4,"four vehicles line up on the opposite side of the ramp")
	var school: float=r.school
	var merge:=school+245
	var lorry:=road.vehicles[truck]
	road.offsets[truck]=merge
	lorry.speed=6
	g.driver.speed=11
	for i in 18: advance(merge-3.0+i*.55,6.0+i*.05,.05)
	check(lorry.speed<2 and road.track(lorry,road.offsets[truck])>2.2,"truck yields in its lane with an overtaking car alongside")
	for i in 380: advance(merge+7+i*.6,6.9+i*.05,.05)
	check(road.track(lorry,road.offsets[truck])<.1,"truck completes its merge once the gap opens")
	g.sound.shutdown()
	quit(1 if failed else 0)

func advance(s: float,t: float,dt: float) -> void:
	g.driver.transform=road.route.frame(s)
	g.elapsed=t
	road.distance=s
	road.move_traffic(g,dt)

func check_corridors() -> void:
	var r:=road.route
	var state:=road.get_world_3d().direct_space_state
	var query:=PhysicsShapeQueryParameters3D.new()
	query.collision_mask=1
	query.shape=road.vehicles[0].get_child(0).shape
	query.transform=r.frame(2602).translated_local(Vector3(3.83,.72,0))
	check(not state.intersect_shape(query,1).is_empty(),"clearance sweep detects the parked bus")
	var paths: Array=[
		[&"district",181,381],[&"adjacent",70,r.marks[3]+63],
		[&"left",1288,1579],[&"shuttle",1314,1789],[&"surface",1830,r.marks[5]+68],
		[&"slip",2406,r.fork+12],[&"exit",r.bridge-108,r.bridge-8],
		[&"kerb",r.school-101,r.marks[6]+57],[&"opposite",70,3466],
		[&"opposite",r.school-3,r.marks[6]+57],[&"local",r.school+167,4199],
	]
	for path in paths:
		var n:=road.vehicles.find_custom(func(c): return c.lane==path[0] and (c.lane!=&"local" or c.kind==&"flatbed"))
		var car:=road.vehicles[n]
		var shape: CollisionShape3D=car.get_child(0)
		query.shape=shape.shape
		var blocked: Array=[]
		for s in range(int(path[1]),int(path[2])):
			var p:=road.traffic_point(car,s)
			var dir:=p.direction_to(road.traffic_point(car,s+(-1 if car.lane==&"opposite" else 1)))
			query.transform=Transform3D(Basis.looking_at(dir),p)*shape.transform
			if state.intersect_shape(query,1): blocked.append(s)
		check(blocked.is_empty(),"static clearance for %s at %d m, conflicts %s"%[path[0],path[1],blocked.slice(0,8)])
