extends "res://tests/controls.gd"

const City=preload("res://scripts/dongtan_route.gd")
const District=preload("res://scripts/byeongjeom_streets.gd")
const Edge=City.BusEdge
var query:=PhysicsShapeQueryParameters3D.new()
var space: PhysicsDirectSpaceState3D

func blocked(point: Vector3) -> bool:
	query.transform=Transform3D(Basis.IDENTITY,point)
	return not space.intersect_shape(query,1).is_empty()

# Roof corners, signs and benches are visual geometry, not collision bodies.
# Check their footprints against the actual return-side kerb as well.
class Interchange extends District:
	var intrusions: Array=[]
	var roofs:=0
	func text(_words: String,_pos: Vector3,_size: float,_tint:=LINE,_yaw:=0.0) -> void:
		pass

	func block(p: Vector3,size: Vector3,_color: Color,yaw:=0.0,_round:=false) -> void:
		if p.y+size.y*.5<.25: return
		if size.z>18 and size.x>3 and size.y>.25: roofs+=1
		var tr:=mount*Transform3D(Basis(Vector3.UP,yaw),p)
		for x in [-.5,.5]:
			for z in [-.5,.5]:
				var corner:=tr*Vector3(x*size.x,0,z*size.z)
				var d:=route.curve.get_closest_offset(corner)
				var offset:=(corner-route.at(d)).dot(route.right(d))
				if offset>route.inner(d)+.04: intrusions.append([d,offset])

func check_station(r: City) -> void:
	for s in [4140,4180,4200,4254,4280,4324,4358]:
		check(r.median(s)-r.inner(s)>=7.2 and (s<4180 or r.lanes(s)==1),
			"return carriageway stays two lanes across outbound taper at %d m"%s)
	for s in [4254,4324,4358]:
		var found:=false
		for w in r.walks:
			if w.center!=s: continue
			found=w.left<=r.inner(s)+.2 and w.right>=r.outer(s)-.2
		for x in [-1.8,-5.98]:
			for ds in [-1.7,0,1.7]: found=found and not blocked(r.spot(s+ds,x,.53))
		check(found,"full-width station crossing without barriers at %d m"%s)
	check(blocked(r.spot(4315,-5.98,.5)) and not blocked(r.spot(4315,-1.8,.5)),
		"separate station boarding rail and open median at pharmacy street")
	check(blocked(r.spot(4335,-1.8,.5)) and not blocked(r.spot(4335,-5.98,.5)),
		"metal median and flexible posts on the station-side hatching")
	check(r.station_access(4263) and not blocked(r.spot(4263,-1.8,.5)),
		"access to the station forecourt before the central railing")
	var exchange:=Interchange.new()
	exchange.route=r
	exchange.city=r
	exchange.station_exchange()
	check(exchange.roofs==3 and exchange.intrusions.is_empty(),
		"station shelters and seats clear the bus lane %s"%[exchange.intrusions.slice(0,4)])
	var coach:=BoxShape3D.new()
	coach.size=Vector3(District.BUS_WIDTH,3.11,10.8)
	var ball:=query.shape
	query.shape=coach
	var hits: Array=[]
	for s in range(4140,4356):
		for outer in [false,true]:
			var x: float=-7.2-r.station_taper(s) if outer else -3.6
			var p:=r.spot(s,x,1.61)
			var q:=r.spot(s-1,-7.2-r.station_taper(s-1) if outer else x,1.61)
			query.transform=Transform3D(Basis.looking_at(p.direction_to(q)),p)
			if not space.intersect_shape(query,1).is_empty(): hits.append([s,x])
	query.shape=ball
	check(hits.is_empty(),"two clear return paths for a full-size bus %s"%[hits.slice(0,4)])

func run() -> void:
	g=load("res://main.tscn").instantiate()
	g.profile.persist=false
	root.add_child(g)
	g.set_physics_process(false)
	g.begin(City.INDEX)
	await physics_frame
	var r: City=g.course.route
	space=g.course.get_world_3d().direct_space_state
	query.collision_mask=1
	var ball:=SphereShape3D.new()
	ball.radius=.045
	query.shape=ball

	# Anchors from the original front camera, independent of the fixture list.
	# These must distinguish the centre line from the near edge of a bus lane.
	for s in [258,425,1065,1100,1304,1359,1430,1535,1657,1844,1942,2096]:
		var p:=r.spot(s,r.bus_edge_x(s,1),.51)
		check(r.bus_blue(s,1) and r.bus_edge(s,1)==Edge.NONE and not blocked(p),
			"blue paint without a physical wall or near-side posts at %d m"%s)
	check(r.bus_edge(1100,0)==Edge.POST and r.bus_edge(1359,0)==Edge.KERB and r.bus_edge(1535,0)==Edge.POST,
		"separate central posts, low yellow blocks and returning posts")
	for s in [468,1148,1695,2130]:
		check(r.bus_edge(s,1)==Edge.POST and r.bus_edge(s,-1)!=Edge.POST and not r.bus_blue(s,1),
			"outlined safety taper only on the approach at %d m"%s)
	var contact_errors: Array=[]
	var islands:=0
	var platforms:=0
	var posts:=0
	for piece in r.bus_fixtures:
		if piece.kind==Edge.POST: posts+=1
		if piece.kind==Edge.GUARD: islands+=1
		if piece.kind==Edge.PLATFORM: platforms+=1
		var p: Vector3=piece.axis*Vector3(0,clampf(piece.size.y*.52,.23,.68),0)
		if blocked(p)!=(piece.kind not in [Edge.POST,Edge.KERB]):
			contact_errors.append([piece.kind,r.curve.get_closest_offset(p)])
	check(islands==4 and platforms==10 and posts>100,"four crash cushions and ten separate boarding platforms")
	check(contact_errors.is_empty(),"every rendered bus divider matches collision geometry %s"%[contact_errors.slice(0,5)])
	var clear:=true
	for item in District.BUSES.values():
		var tr:=District.bus_frame(r,item)
		clear=clear and blocked(tr*Vector3.UP) and not blocked(r.spot(item.x,0,.8))
	check(clear,"seven parked bus bodies leave the driver's lane open")
	check(r.outer(215)<2.2 and r.outer(310)>5.2 and r.outer(396)<2.2 and r.outer(480)>5.2 and r.outer(640)<2.2,
		"separate stop pockets on Dongtanjungang-ro")
	for s in [1270,1290,1430,1472,1674]:
		check(r.lanes(s)==3 and is_equal_approx(r.bus_edge_x(s,1),-1.8),"two regular lanes alongside blue line at %d m"%s)
	for s in [1325,1360,1518,1554,1580]:
		check(r.lanes(s)==4 and is_equal_approx(r.bus_edge_x(s,1),-5.4),"separate left pocket at %d m"%s)
	check(r.outer(2380)>5.2 and r.outer(2490)>5.2 and r.outer(2534)<2.2 and r.outer(2590)>5.2,
		"right-turn lane closes before the bus bay")
	var conflict: Array=[]
	for j in r.lights:
		if r.crossing_only(j) or j in r.marks or j==r.school: continue
		var p: Vector3=g.course.signal_mount(j)*Vector3(2.84,0,0)
		if absf((p-r.at(j)).dot(r.forward(j)))<8.1: conflict.append(j)
	check(conflict.is_empty(),"signal posts are clear of cross streets %s"%[conflict])
	check(r.bus_edge(1146,1)==Edge.POST and r.bus_edge(1171,1)==Edge.GUARD and r.bus_edge(1186,1)==Edge.RAIL,
		"posts become a crash cushion and boarding rail, in order")
	check(r.bus_edge(1562,0)==Edge.LOW_RAIL and r.bus_edge(1562,1)==Edge.NONE,
		"no false bus stop beside the coach row")
	for s in [165,544,1240,1802]:
		check(not r.bus_blue(s,1) and r.bus_edge(s,1)==Edge.NONE,"unobstructed exit marking at %d m"%s)
	check(not blocked(r.spot(66,r.outer(66)+.31,.72)) and blocked(r.spot(66,r.inner(66)-.31,.72)),
		"only the right driveway has a break in the yellow rail")
	check(r.curb_open(886) and r.curb_open(4315) and not r.curb_open(875),
		"school and station alleys have open pavement")
	check(not r.center_rail(r.school-16) and not blocked(r.spot(r.school-16,r.median(r.school-16),.55)),
		"guard rail ends before the school stop bar")
	check(not blocked(r.spot(3120,r.median(3120),.47)) and blocked(r.spot(3072,r.median(3072),.47)),
		"only the metal median blocks movement on the service road")
	check(r.outer(4139)>5.2 and r.outer(4181)<2.2,"the delivery bay ends after the parked truck")
	check(r.bus_edge(849,0)==Edge.POST and not r.bus_lane(849),"school centre posts do not create a bus lane")
	var station_walks:=r.walks.filter(func(w): return absf(w.center-1776)<30)
	check(r.crossing_only(1776) and station_walks.size()==1 and station_walks[0].center==1760,
		"single signalised crossing between the opposing shelters, no cross traffic")
	var coach_walks:=r.walks.filter(func(w): return absf(w.center-1620)<30)
	check(coach_walks.size()==2 and coach_walks[0].center==1604 and coach_walks[0].stop==r.stop_line(1620)
		and station_walks.size()==1 and station_walks[0].center-coach_walks[1].center==124,
		"124 metres from the far crossing by the parked coaches to the boarding platforms")
	for j in [368.0,1215.0,1620.0,2191.0,r.fork,r.length-343]:
		var far:=r.walks.filter(func(w): return absf(w.center-j-16)<.1 and w.stop<0)
		check(far.size()==1,"far crosswalk with no second stop line at %.0f m"%j)
	check(r.return_red_surface(3670) and r.return_red_surface(3792) and not r.return_red_surface(3796)
		and not r.return_red_surface(r.school+16) and not r.return_red_surface(r.school+98),
		"return school pavement reaches the speed table without covering either crossing")
	var gap:=r.SCHOOL_TABLE-(r.school+98)
	check(gap>=53 and gap<=58 and r.GARAGE_WALK-r.SCHOOL_TABLE==51
		and r.curb_open(3919) and not r.curb_open(3966),"school crossings, speed table and car park follow measured intervals")
	check(r.walks.any(func(w): return w.center==3845 and not w.yellow and w.stop==3825),
		"garage crossing is beyond the side street, 20 m after our stop line")
	check(r.walks.any(func(w): return absf(w.center-(r.bridge-52))<.1 and w.stop<w.center-4)
		and r.split_start(r.bridge-20)>r.bridge-48,"flyover zebra is about 50 m before the span, clear of the slip lane")
	check_station(r)
	g.sound.shutdown()
	quit(1 if failed else 0)
