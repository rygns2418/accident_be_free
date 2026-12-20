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
	check_flow()
	g.begin(g.Route.INDEX)
	await physics_frame
	road=g.course
	var r:=road.route
	var adjacent:=road.vehicles.find_custom(func(car): return car.lane==&"adjacent")
	var truck:=road.vehicles.find_custom(func(car): return car.lane==&"local" and car.kind==&"flatbed")
	var oncoming:=road.vehicles.find_custom(func(car): return car.lane==&"opposite")
	var queue:=road.vehicles[adjacent]
	var first:=road.traffic_point(queue,r.marks[2])
	var second:=road.traffic_point(queue,r.marks[3]+34.0)
	check(first.distance_to(r.spot(r.marks[2],-3.6))<.01 and second.distance_to(r.at(r.marks[3]+34))>15,"left stream follows the first right and continues straight at the second")
	check(road.traffic_point(road.vehicles[2],r.marks[6]+25).distance_to(r.at(r.length))>18,"a station lead continues straight past the car park")
	for s in [2581.0,2760.0,3080.0]:
		var p:=road.traffic_point(road.vehicles[oncoming],s)
		var x: float=-24.65 if s<2800 else -7.84
		check(p.distance_to(r.spot(s,x))<.02,"oncoming traffic remains on the return street at %.0f m"%s)
	check(r.main_height(2760)<-4 and r.return_bay(2690)>3.5 and r.return_bay(2800)==0,"surface bus bay above the sunken through road")
	check(is_zero_approx(r.main_height(3110)),"opposing carriageway at rail fence is level")
	var connected:=true
	for s in range(2518,3310):
		var start:=road.traffic_point(road.vehicles[oncoming],s)
		var finish:=road.traffic_point(road.vehicles[oncoming],s+1)
		if start.distance_to(finish)>1.65: connected=false
	check(connected,"opposing vehicles do not jump across the deck transitions")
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
	check_school_queue()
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
	check(waiting==5,"four vehicles and a city bus line up on the opposite side of the ramp")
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

func check_flow() -> void:
	var r:=road.route
	var suv:=road.vehicles[1]
	var through:=road.vehicles[2]
	var inside:=road.vehicles[road.vehicles.find_custom(func(c): return c.lane==&"inner")]
	var side:=road.vehicles[road.vehicles.find_custom(func(c): return c.lane==&"adjacent")]
	var oncoming:=road.vehicles[road.vehicles.find_custom(func(c): return c.lane==&"opposite")]
	var departure:=road.traffic_point(oncoming,r.school-47)
	var lateral: float=(departure-r.at(r.school)).dot(r.right(r.school))
	check(lateral< -55 and road.road_speed(oncoming,r.school)<6,"oncoming drivers turn down the school cross street before leaving view")
	var city_speed:=road.road_speed(through,2430)
	check(city_speed*3.6>50 and road.road_speed(through,3710)<city_speed and road.road_speed(through,4280)<road.road_speed(through,3710),"clear road, school and station have distinct free-flow speeds")
	check(road.road_speed(inside,r.marks[2])>9 and road.road_speed(side,r.marks[3])>9 and road.road_speed(oncoming,r.marks[2])>9,"through streams do not brake for another lane's turn")
	check(road.road_speed(suv,r.marks[2])<6 and road.road_speed(suv,735)>10 and road.road_speed(suv,1396)<6,"the SUV brakes into both turns and accelerates out")
	check(road.indicator(suv,1356)==1 and road.track(suv,1386)>3.55 and road.track(suv,1425)>30,"the first SUV clears the yellow shuttle and leaves the through route")
	check(road.follow_speed(18,12)>road.follow_speed(18,0) and road.follow_speed(6.5,0)==0,"a moving lead car and a standing queue require different approach speeds")
	var destinations: Dictionary={}
	var speeds: Dictionary={}
	for car in road.vehicles:
		if car.entry!=963: continue
		destinations[car.right_at if car.right_at<INF else car.lane]=true
		speeds[car.cruise]=true
	check(destinations.size()>=4 and speeds.size()>=4,"the school queue disperses with individual speeds and routes")
	# A moving surface vehicle joining a clear lane near the underpass
	# should not have to start from a standstill.
	var n:=road.vehicles.find_custom(func(c): return c.lane==&"surface" and c.entry==2345)
	advance(2350,0,.05)
	check(road.vehicles[n].visible and road.vehicles[n].speed>13,"surface traffic is moving when it enters a clear lane")
	# The amber starts while the car is only two metres from the bar.
	# A second approach from farther back must brake and wait for green.
	var line:=r.stop_line(2520)-2.85
	var j:=r.lights.find(2520.0)
	var amber:=fposmod(20.1-r.cycle(j,0),34)
	road.offsets[n]=line-2
	road.vehicles[n].speed=14.5
	for k in 5: advance(2380,amber+.05*k,.05)
	check(road.offsets[n]>line+1 and road.vehicles[n].speed>13,"no instantaneous stop when amber begins inside the braking distance")
	road.offsets[n]=line-46
	road.vehicles[n].speed=14.5
	for k in 130: advance(2380,amber+.05*k,.05)
	check(absf(road.offsets[n]-line)<.06 and road.vehicles[n].speed<.1,"brake to the line when amber starts with room to stop")
	road.offsets[n]=line-.01
	road.vehicles[n].speed=.26
	for k in 45: advance(2380,amber+.05*k,.05)
	check(absf(road.offsets[n]-line)<.01 and road.vehicles[n].speed==0,"a car completing its stop stays put through the rest of amber")
	road.distance=r.marks[6]-10
	g.driver.speed=4
	check(road.turn_clearance(oncoming,r.marks[6]+20)<15,"approaching traffic leaves space for a car entering the parking area")
	road.distance=r.marks[6]+10
	check(is_inf(road.turn_clearance(oncoming,r.marks[6]+20)),"the oncoming lane reopens after the turn")
	g.driver.speed=0
	var turn:=road.vehicles[road.vehicles.find_custom(func(c): return c.lane==&"left")]
	turn.speed=4.8
	road.offsets[road.vehicles.find(oncoming)]=r.COACH_JUNCTION+70
	oncoming.speed=15.4
	oncoming.show()
	check(is_equal_approx(road.turn_clearance(turn,r.COACH_JUNCTION-11),5.0),"allow for the time to reach the left turn when yielding to an oncoming car")

func check_school_queue() -> void:
	var bus:=road.vehicles.find_custom(func(c): return c.lane==&"shuttle")
	var lead:=road.vehicles.find_custom(func(c): return c.lane==&"school_turn")
	var rear:=road.vehicles.find_custom(func(c): return c.lane==&"passing")
	var passing:=road.vehicles[rear]
	var front:=road.vehicles.find_custom(func(c): return c.lane==&"local" and c.entry==963)
	var tail:=front+5
	var order: Array[int]=[]
	# Start before the right turn. Jumping straight to the waiting point
	# bypasses the lead vehicles' entry and can't verify the through lane.
	var s:=950.0
	var speed:=7.6
	for i in 1000:
		if i<570:
			speed=minf(move_toward(speed,7.6 if s<1002 else 12.5,.125),sqrt(maxf(0,1149-s)*6))
			s=minf(1149,s+speed*.05)
		else:
			speed=move_toward(speed,9.4,.071)
			s+=speed*.05
		g.driver.speed=speed
		advance(s,.4+i*.05,.05)
		if i==460:
			var stopped:=absf(road.offsets[front]-road.route.stop_line(1215)+2.85)<.05
			for n in range(front+1,tail+1):
				var gap:=road.offsets[n-1]-road.offsets[n]
				stopped=stopped and road.vehicles[n].braking and gap>6.3 and gap<7.1
			check(stopped and road.vehicles[tail].kind==&"suv" and road.offsets[tail]>1158 and road.offsets[tail]<1166,"six vehicles queue with the white SUV just ahead of the driver")
		if i==500:
			check(road.vehicles[front].speed>2 and road.vehicles[tail].speed==0,"the school queue releases from the stop line")
		if i==620:
			check(road.vehicles[tail].speed>3 and road.offsets[tail]>s+6,"the SUV moves away after the vehicles ahead")
		for n in range(lead,rear+1):
			if road.vehicles[n].visible and road.offsets[n]>s and n not in order: order.append(n)
	check(order==[lead,lead+1,lead+2,rear],"four cars pass in order in the right lane")
	check(road.vehicles[bus].visible and road.vehicles[bus].cruise==0 and road.vehicles[bus].get_child(0).shape.size.z>7,"the yellow school bus remains parked beside the fence")
	check(road.indicator(passing,1250)==-1 and road.track(passing,1250)>3.5 and road.track(passing,1340)<.05,"the last sedan signals and moves left before the yellow bus")
	check(road.indicator(passing,1360)==1 and road.track(passing,1362)<.05 and road.track(passing,1377)>3 and is_equal_approx(road.track(passing,1388),3.6),"the sedan clears the bus and returns to the outside lane before the right turn")
	check(road.offsets[rear]>s+6 and road.offsets[rear]>1321 and road.offsets[tail]>road.offsets[rear]+6 and not road.vehicles[lead].visible,"the right turn clears and the sedan merges between the driver and SUV")
	check_left_pocket()
	# During a long wait two vehicles can leave the visible area at nearly
	# the same distance. They must return with a gap when the driver moves.
	road.offsets[front]=1953.1
	road.offsets[front+1]=1953.0
	advance(1953.0-road.RETIRE_AT,70.5,.05)
	advance(1700,70.55,.05)
	check(not road.vehicles[front].visible and not road.vehicles[front+1].visible,"offscreen traffic stays hidden until returning well inside the draw distance")
	advance(1702,70.60,.05)
	check(road.vehicles[front].visible and not road.vehicles[front+1].visible,"a second car cannot reappear inside the first at the visibility boundary")
	g.driver.speed=0

func check_left_pocket() -> void:
	var first:=road.vehicles.find_custom(func(c): return c.lane==&"left")
	var car:=road.vehicles[first]
	var fits:=true
	for n in range(first,first+3):
		var s:=road.offsets[n]
		fits=fits and s>=1510 and s<1597 and car.track-road.route.bus_edge_x(s,1)>1.5
	check(fits and road.route.bus_edge_x(1430,1)>-3.6,"left traffic starts inside the second pocket, beyond the gap occupied by the bus lane")
	for i in 240: advance(1422+i*.49,57.5+i*.05,.05)
	var gap:=road.offsets[first]-road.offsets[first+2]
	check(car.braking and absf(road.offsets[first]-road.route.stop_line(1620)+2.85)<.05 and gap>12.6 and gap<14.2,"three cars queue behind the stop line in the left pocket")
	for i in 11: advance(1540,70+i*.05,.05)
	check(car.speed>0 and road.vehicles[first+2].speed==0,"the pocket releases in order on green")
	var smooth:=true
	for s in range(1610,1656):
		var step:=road.traffic_point(car,s).distance_to(road.traffic_point(car,s+1))
		smooth=smooth and step>.92 and step<1.08
	check(smooth and road.track(car,1655)<-38,"a metre of turning travel remains a metre along the arc and the cross street")

func check_corridors() -> void:
	var r:=road.route
	var state:=road.get_world_3d().direct_space_state
	var query:=PhysicsShapeQueryParameters3D.new()
	query.collision_mask=1
	query.shape=road.vehicles[0].get_child(0).shape
	query.transform=r.frame(2602).translated_local(Vector3(3.83,.72,0))
	check(not state.intersect_shape(query,1).is_empty(),"clearance sweep detects the parked bus")
	for car in road.vehicles:
		if car.right_at==INF: continue
		var clear:=true
		for s in range(int(car.right_at)-78,int(car.right_at)+36):
			var p:=road.traffic_point(car,s)
			var dir:=p.direction_to(road.traffic_point(car,s+1))
			query.transform=Transform3D(Basis.looking_at(dir),p)*car.get_child(0).transform
			if state.intersect_shape(query,1): clear=false
		check(clear,"side street and turn clear at %.0f m"%car.right_at)
	var paths: Array=[
		[&"district",181,404],[&"adjacent",70,r.marks[3]+63],[&"inner",175,r.marks[2]+63],
		[&"school_turn",1028,1251],[&"passing",1008,1436],
		[&"left",1558,1656],[&"shuttle",1354,1355],[&"surface",1830,r.marks[5]+68],
		[&"slip",2406,r.fork+12],[&"exit",r.bridge-108,r.bridge-8],
		[&"kerb",r.school-101,r.marks[6]+57],[&"opposite",70,3466],
		[&"opposite",r.school-54,r.marks[6]+57],[&"local",r.school+167,4199],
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
