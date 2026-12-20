extends "res://tests/controls.gd"

const City=preload("res://scripts/dongtan_route.gd")
const Vehicle=preload("res://scripts/dongtan_vehicle.gd")
const Traffic=preload("res://scripts/traffic.gd")
const Station=preload("res://scripts/dongtan.gd")
const TILE:=8.0
const STEP:=.10
var tiles:={}
var violations:={}
var observed:={}
var dwell:={}
var arrivals: Array[int]=[]
var followed:=false

# Independent of the player's one-direction FAIL condition. Build a 2D
# footprint of both reserved lanes and test the actual cars against it,
# including the corners of the front and rear bumpers in a bend.
class Strip:
	var s: float
	var area: Rect2
	var poly: PackedVector2Array

func flat(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)

func tile(p: Vector2) -> Vector2i:
	return Vector2i((p/TILE).floor())

func map_bus_lanes(r: City) -> void:
	tiles.clear()
	for i in ceili(r.length*2):
		var s:=i*.5
		var mid:=s+.25
		# A zebra or a break in the paint does not open a lane.
		if not r.bus_lane(mid) or not r.clear_of_junction(mid,0): continue
		var strip:=Strip.new()
		strip.s=mid
		for sign_x in [-1,1]:
			for d in ([s,s+.5] if sign_x>0 else [s+.5,s]):
				var x: float=r.bus_edge_x(d,sign_x)-sign_x*City.BUS_LINE_HALF_WIDTH
				strip.poly.append(flat(r.spot(d,x)))
		strip.area=Rect2(strip.poly[0],Vector2.ZERO)
		for p in strip.poly: strip.area=strip.area.expand(p)
		# Index by vehicle centre. Include the longer shuttle as well.
		var bounds:=strip.area.grow(4)
		var a:=tile(bounds.position)
		var b:=tile(bounds.end)
		for x in range(a.x,b.x+1):
			for y in range(a.y,b.y+1):
				var key:=Vector2i(x,y)
				if not tiles.has(key): tiles[key]=[]
				tiles[key].append(strip)

func invasion(tr: Transform3D,half: Vector3) -> float:
	var pos:=flat(tr.origin)
	var key:=tile(pos)
	if not tiles.has(key): return -1
	var right:=flat(tr.basis.x)*half.x
	var back:=flat(tr.basis.z)*half.z
	var extent:=right.abs()+back.abs()
	var area:=Rect2(pos-extent,extent*2)
	var corners:=PackedVector2Array([pos+right+back,pos+right-back,pos-right-back,pos-right+back])
	for strip: Strip in tiles[key]:
		if not strip.area.intersects(area): continue
		if Geometry2D.intersect_polygons(strip.poly,corners):
			return strip.s
	return -1

# A route bus must travel on our side of the median, even when a bay
# widens or the curve turns under its long body.
func bus_error(r: City,tr: Transform3D,half: Vector3) -> float:
	var s:=r.curve.get_closest_offset(tr.origin)
	if not r.bus_lane(s): return -1
	if r.clear_of_junction(s,0) and -tr.basis.z.dot(r.forward(s))<.8: return s
	for x in [-half.x,half.x]:
		for z in [-half.z,half.z]:
			var p:=tr*Vector3(x,0,z)
			var d:=r.curve.get_closest_offset(p)
			if not r.bus_lane(d) or not r.clear_of_junction(d,0): continue
			var lateral:=(p-r.at(d)).dot(r.right(d))
			if lateral<r.median(d)-City.BUS_LINE_HALF_WIDTH or lateral>r.bus_edge_x(d,1)+City.BUS_LINE_HALF_WIDTH:
				return d
	if r.clear_of_junction(s,0):
		observed[&"city_bus"]=observed.get(&"city_bus",0)+1
	return -1

func inspect_car(car: Traffic,r: City) -> void:
	if not car.visible: return
	var body: CollisionShape3D=car.get_child(0)
	var box: BoxShape3D=body.shape
	var s: float
	if car is Vehicle and car.kind==&"city_bus":
		if car.lane!=&"bus_lane": return
		s=bus_error(r,car.transform*body.transform,box.size*.5)
		if car.braking and car.speed<.05:
			var stop:=roundi(r.curve.get_closest_offset(car.position))
			dwell[stop]=dwell.get(stop,0.0)+STEP
	else:
		if not tiles.has(tile(flat(car.position))): return
		observed[car.lane]=observed.get(car.lane,0)+1
		s=invasion(car.transform*body.transform,box.size*.5)
	if s<0: return
	var key:=[car.lane,int(s/100)]
	if not violations.has(key): violations[key]=[s,s,0]
	violations[key][0]=minf(s,violations[key][0])
	violations[key][1]=maxf(s,violations[key][1])
	violations[key][2]+=1

# These are the same two cars before and after the player's right turn.
# Verify that they reach the school queue with a real following gap.
func observe_arrivals(road: Station) -> void:
	var r:=road.route
	if road.distance<r.marks[3]-60 or followed: return
	if arrivals.size()<2:
		for i in road.vehicles.size():
			var car:=road.vehicles[i]
			if car.lane==&"humansia" and car.visible and road.offsets[i]<r.marks[3]-16 and i not in arrivals:
				arrivals.append(i)
	if arrivals.size()!=2: return
	for i in arrivals:
		var car:=road.vehicles[i]
		var s:=road.offsets[i]
		if not car.visible or s<1140 or s>1215 or car.position.distance_to(r.at(s))>.35: return
	var spacing:=absf(road.offsets[arrivals[0]]-road.offsets[arrivals[1]])
	followed=spacing>Traffic.CAR_LENGTH+1 and spacing<30

# Also hold the player at each approach through a full signal cycle.
# A cross street can be parallel to the bus road beyond a turn.
func sweep_crossings(road: Station,r: City) -> void:
	var crossed:=false
	for j in r.lights:
		if not (r.bus_lane(j) or r.bus_lane(j+50) or r.bus_lane(j-50)): continue
		for car in road.crossing: car.hide()
		road.distance=j-26
		g.driver.transform=r.frame(road.distance)
		for tick in ceili(40/STEP):
			g.elapsed=tick*STEP
			road.move_crossing(g,STEP)
			for car in road.crossing:
				if not car.visible: continue
				if car.position.distance_to(r.at(j))<8: crossed=true
				inspect_car(car,r)
	check(crossed,"cross traffic still passes through open intersections")

func check_corners(r: City) -> void:
	var s:=2344.0 if r.homebound else 2076.0
	var half:=Vector3(.94,.6,2.07)
	for side in [-1,1]:
		var x: float=r.bus_edge_x(s,side)+1.25*side
		var tr:=r.frame(s).translated_local(Vector3(x,0,0))
		if side<0: tr=tr.rotated_local(Vector3.UP,PI)
		var clear:=invasion(tr,half)<0
		var nose:=invasion(tr.rotated_local(Vector3.UP,.32),half)
		var tail:=invasion(tr.rotated_local(Vector3.UP,-.32),half)
		check(clear and nose>0 and tail>0,"front and rear encroachment beside a pedestrian signal, %.0f m side %d"%[s,side])

func sweep(index: int) -> void:
	g.practice_mode=true
	g.begin(index,1)
	await physics_frame
	var road:=g.course as Station
	var r:=road.route as City
	map_bus_lanes(r)
	check_corners(r)
	observed.clear()
	dwell.clear()
	arrivals.clear()
	followed=false
	violations.clear()
	g.driver.collision_layer=0
	g.driver.speed=12
	var rewound:=false
	for tick in ceili(r.length/(STEP*g.driver.speed)):
		g.elapsed=11+tick*STEP
		road.distance=tick*STEP*g.driver.speed
		g.driver.transform=r.frame(road.distance)
		road.move_traffic(g,STEP)
		# Save halfway through the second stop, advance beyond departure,
		# then rewind. The remaining wait must neither vanish nor restart.
		if not rewound and road.next_platform==1 and road.depart_at-g.elapsed<=2.5:
			g.recorder.frames.clear()
			g.recorder.capture(g,true)
			var due:=road.depart_at
			var stop:=road.platforms[1]
			var released:=is_inf(road.bus_stop_clearance(stop,due))
			g.recorder.apply(g,0,true)
			rewound=released and road.next_platform==1 and road.depart_at==due and road.bus_stop_clearance(stop,due-STEP)==0
		for car in g.traffic: inspect_car(car,r)
		if not r.homebound: observe_arrivals(road)
	check(rewound,"rewind preserves the stop index and remaining dwell time, course %d"%index)
	sweep_crossings(road,r)
	if not r.homebound: check(followed,"both Humansia arrivals continue in the through lane with a following gap")
	check(observed.get(&"opposite",0)>100 and observed.get(&"local",0)>100,"traffic on both sides of the bus corridor, course %d"%index)
	check(observed.get(&"city_bus",0)>10,"dedicated service observed on course %d"%index)
	for s in ([2124,2596] if r.homebound else [138,520]):
		check(dwell.get(s,0.0)>4.0,"bus pulls up and waits at the %.0f m platform"%s)
	check(violations.is_empty(),"vehicle bodies respect both bus lanes, course %d %s"%[index,violations])

func run() -> void:
	g=load("res://main.tscn").instantiate()
	g.profile.persist=false
	root.add_child(g)
	g.set_physics_process(false)
	for index in [Game.Route.INDEX,Game.HOME_INDEX]:
		await sweep(index)
	g.sound.shutdown()
	g.free()
	quit(1 if failed else 0)
