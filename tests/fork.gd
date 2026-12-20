extends "res://tests/controls.gd"

const Station = preload("res://scripts/dongtan.gd")
const Route = preload("res://scripts/dongtan_route.gd")
const District = preload("res://scripts/byeongjeom_streets.gd")
const Lanes = preload("res://scripts/practice_lanes.gd")

# Inspect the actual paint. A correct route rule alone would not catch a stop
# bar drawn through the blue guide, or a single-lane bar on the two-lane deck.
class Survey extends District:
	var bars: Array[Transform3D]=[]
	var posts: Array[Vector3]=[]

	func bollard(x: float) -> void:
		posts.append(mount*Vector3(x,0,0))

	func block(p: Vector3,size: Vector3,tint: Color,yaw:=0.0,rounded:=false) -> void:
		if rounded or tint!=LINE or size.y>.05: return
		var tr:=mount*Transform3D(Basis(Vector3.UP,yaw).scaled_local(size),p)
		var local:=route.frame(route.marks[5]).affine_inverse()*tr
		if absf(local.origin.z)<3 and maxf(absf(local.basis.x.x),absf(local.basis.z.x))>2:
			bars.append(local)

var road: Station
var r: Route
var nose: float
var survey:=Survey.new()

func run() -> void:
	g=load("res://main.tscn").instantiate()
	g.profile.persist=false
	root.add_child(g)
	g.set_physics_process(false)
	g.profile.values.auto_replay=false
	await load_drive(true)
	check_layout()
	check_guides()
	check_clearance()
	check_traffic_paths()
	check_branch()
	await physics_frame
	check_queue()
	check_signal()
	for lane in 2:
		await load_drive(lane==1)
		follow(lane,8)
		check(g.state==Game.State.CRASHED and g.report.title=="경로 이탈" and "병점역" in g.report.detail
			and road.distance>=nose-3 and road.distance<nose+20,
			"ramp lane %d is a missed station fork at %+.1f m, %s"%[lane,road.distance-nose,g.report.get("title","")])
	g.sound.shutdown()
	g.free()
	quit(1 if failed else 0)

func load_drive(practice: bool) -> void:
	g.practice_mode=practice
	g.begin(Game.Route.INDEX,1)
	await physics_frame
	road=g.course
	r=road.route
	nose=r.marks[5]
	survey.route=r
	survey.city=r

# A negative lane follows the station road at ground level.
func point(s: float,lane: int) -> Vector3:
	if lane<0: return r.spot(s,survey.guide_offset(s,2))
	return r.spot(s,r.ramp_lane(s,lane),r.ramp_height(s))

func pose(s: float,lane: int) -> Transform3D:
	var p:=point(s,lane)
	return Transform3D(Basis.looking_at(p.direction_to(point(s+.25,lane))),p)

func check_layout() -> void:
	# Each bend consumes part of both adjoining straights. Overlap reverses
	# the road frame, sending far-off lanes across the median for one tick.
	var overlaps: Array[Vector2]=[]
	for i in range(1,Route.POINTS.size()):
		var from: Vector3=Route.POINTS[i-1]
		var to: Vector3=Route.POINTS[i]
		if Vector2(from.x-to.x,from.y-to.y).length()<from.z+to.z:
			overlaps.append(Vector2(from.x,to.x))
	check(overlaps.is_empty(),"adjacent road curves never overlap %s"%[overlaps])
	var split:=true
	for k in range(-2,61):
		var s:=nose+k
		var width:=point(s,0).distance_to(point(s,1))
		if width<3.1 or width>4.1 or r.ramp_lane(s,1)>-2.9: split=false
	check(split and r.ramp_height(nose+50)>1 and absf(r.ramp_height(nose))<.1,
		"two parallel ramp lanes separate to the left and climb beyond the fork")
	var start:=nose-10.2
	var end:=nose-10
	var a:=(r.ramp_lane(start,0)+r.ramp_lane(start,1))*.5
	var b:=(r.ramp_lane(end,0)+r.ramp_lane(end,1))*.5
	check(Lanes.event(r,start,a-.06,end,b+.06)==1 and Lanes.event(r,start,a+.06,end,b-.06)==-1
		and Lanes.event(r,start,a+.06,end,b+.06)==0,
		"changing through lanes crosses their moving divider in either direction")
	survey.world=Node3D.new()
	survey.ramp()
	var lamps:=survey.fork_lamps
	var synced:=lamps.size()==6
	for t in [8,21,25]:
		Station.ForkSignal.set_phase(survey,r.ramp_phase(t))
		for i in lamps.size():
			var material:=lamps[i].material_override as StandardMaterial3D
			if material.emission_enabled!=(i%3==r.ramp_phase(t)): synced=false
	check(synced,"both signal heads follow the ramp green, amber and red phases")
	survey.world.free()
	var covered:=[false,false]
	var clear:=true
	for bar in survey.bars:
		var reach:=(absf(bar.basis.x.x)+absf(bar.basis.z.x))*.5
		var left:=bar.origin.x-reach
		var right:=bar.origin.x+reach
		if right>-1.5: clear=false
		for lane in 2:
			var x:=r.ramp_lane(nose-bar.origin.z,lane)
			if left<x-1.1 and right>x+1.1: covered[lane]=true
	check(clear and covered.all(func(value): return value),"stop bar spans both ramp lanes and ends before the blue guide")

func check_guides() -> void:
	var separated:=true
	for k in range(-57,-11):
		var s:=nose+k
		if not survey.guide_visible(s,0): continue
		var left:=survey.guide_offset(s,0)
		var right:=survey.guide_offset(s,1)
		var divider:=r.ramp_divider(s)
		if left+.3>=divider or right-.3<=divider or right+.5>=survey.guide_offset(s,2):
			separated=false
	check(separated,"both green ribbons keep their own lanes and stay clear of the blue guide")
	var gap:=true
	for k in range(4,17):
		if survey.guide_visible(nose+k,2): gap=false
	check(gap and survey.guide_visible(nose+2,2) and survey.guide_visible(nose+18,2),
		"blue paint pauses across the station lettering and straight arrow, then resumes")
	var ribbons:=SurfaceTool.new()
	ribbons.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(-9,3): survey.bridge_ribbons(ribbons,nose+k,nose+k+1)
	var mesh:=ribbons.commit_to_arrays()
	var vertices: PackedVector3Array=mesh[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray=mesh[Mesh.ARRAY_COLOR]
	var blue:=vertices.size()==12*6
	for i in vertices.size():
		var s:=r.curve.get_closest_offset(vertices[i])
		if colors[i].b<=colors[i].g or vertices[i].distance_to(r.at(s))>.43: blue=false
	check(blue,"only the blue station ribbon crosses the nose on the lower road")
	var rows:=[0,0]
	var clear:=true
	for post in survey.posts:
		var s:=r.curve.get_closest_offset(post)
		if s<nose: continue
		var x:=(post-r.at(s)).dot(r.right(s))
		if x>-1.4 or x<r.ramp_lane(s,1)+1.4: clear=false
		rows[0 if x>-2.2 else 1]+=1
	check(clear and mini(rows[0],rows[1])>=5,"the refuge has two rows of posts clear of both paths")

func check_clearance() -> void:
	var state:=road.get_world_3d().direct_space_state
	var query:=PhysicsShapeQueryParameters3D.new()
	query.collision_mask=1
	var body: CollisionShape3D=g.driver.get_child(0)
	query.shape=body.shape
	query.transform=r.frame(nose-18).translated_local(Vector3(2.25,0,0))*body.transform
	check(not state.intersect_shape(query,1).is_empty(),"fork clearance sweep detects the retaining wall")
	for lane in [-1,0,1]:
		var blocked: Array[float]=[]
		for i in range(-70,121):
			var s:=nose+i*.5
			query.transform=pose(s,lane)*body.transform
			if state.intersect_shape(query,1): blocked.append(i*.5)
		check(blocked.is_empty(),"lane %d has static vehicle clearance through the fork, conflicts %s"%[lane,blocked.slice(0,5)])

func check_traffic_paths() -> void:
	var incoming:=road.vehicles.find_custom(func(car): return car.lane==&"opposite" and car.cruise>0 and car.entry==0)
	var surface:=road.vehicles.find_custom(func(car): return car.lane==&"surface")
	var max_step:=0.0
	var min_step:=INF
	var aligned:=incoming>=0 and surface>=0
	for i in [incoming,surface]:
		var car:=road.vehicles[i]
		for k in range(-46,90 if i==incoming else 68):
			var s:=nose+k
			var p:=road.traffic_point(car,s)
			var step:=p.distance_to(road.traffic_point(car,s+1))
			max_step=maxf(max_step,step)
			min_step=minf(min_step,step)
			if i==surface and p.distance_to(point(s,0))>.05: aligned=false
			if i==incoming and (p-r.at(s)).dot(r.right(s))>r.ramp_lane(s,0)-3: aligned=false
	check(aligned and max_step<1.65 and min_step>.35,
		"opposing and climbing streams stay on separate roads, %.2f–%.2f m per route metre"%[min_step,max_step])

func check_branch() -> void:
	var bypass:=true
	for light in r.lights:
		if absf(r.stop_line(light)-nose)<6: bypass=false
	check(bypass and r.ramp_phase(25)==2,"the ramp has its own red phase and no station stop")
	follow(-1,25)
	check(g.state==Game.State.DRIVING and road.passed==6 and road.distance>nose+55 and road.violations==0,
		"practice follows the guide on ramp red without a turn, glance, bus or signal fault %s"%g.report.get("title",""))

func check_queue() -> void:
	var state:=road.get_world_3d().direct_space_state
	var query:=PhysicsShapeQueryParameters3D.new()
	query.collision_mask=3
	var leaders: Array[Vector3]=[]
	var count:=0
	var buses:=0
	var clear:=true
	for i in road.vehicles.size():
		var car:=road.vehicles[i]
		if not car.visible or car.lane!=&"opposite" or car.cruise!=0: continue
		var s:=road.offsets[i]
		if s<nose or s>nose+65: continue
		count+=1
		if s<nose+33: leaders.append(car.position)
		var shape: CollisionShape3D=car.get_child(0)
		query.shape=shape.shape
		query.transform=shape.global_transform
		query.exclude=[car.get_rid()]
		if state.intersect_shape(query,1): clear=false
		if car is Station.StationBus and shape.shape.size.z>9: buses+=1
		if car.direction.dot(r.forward(s))>-.9 or not car.braking: clear=false
		var x:=(car.position-r.at(s)).dot(r.right(s))
		if x>r.median(s)-1.2 or x<r.ramp_lane(s,1)+3.1: clear=false
	check(clear and count==5 and buses==1 and leaders.size()==2 and leaders[0].distance_to(leaders[1])>3,
		"four vehicles and a full-size bus queue in two opposing lanes without contact")

func check_signal() -> void:
	var index:=road.vehicles.find_custom(func(car): return car.lane==&"surface")
	var lead:=road.vehicles[index]
	var target:=nose-.75-2.85
	road.offsets[index]=target-16
	lead.speed=8
	for i in 120:
		g.elapsed=25+i*.05
		road.move_traffic(g,.05)
	check(lead.visible and lead.braking and absf(road.offsets[index]-target)<.06
		and lead.position.distance_to(point(target,0))<.1,
		"surface traffic stops before the ramp bar on red")
	for i in 120:
		g.elapsed=34+i*.05
		road.move_traffic(g,.05)
	check(lead.speed>0 and road.offsets[index]>nose+12
		and lead.position.distance_to(point(road.offsets[index],0))<.1,
		"surface traffic climbs the left lane when the ramp light turns green")

# Use the production course tick, including geometry projection, traffic and
# practice assessment. No indicator or look input is supplied on either path.
func follow(lane: int,at_nose: float) -> void:
	const SPEED:=8.0
	road.distance=nose-36
	road.passed=5
	g.driver.transform=pose(road.distance,lane)
	g.driver.speed=SPEED
	for step in range(-179,301):
		var old:=g.driver.position
		var s:=nose+step*.2
		g.driver.transform=pose(s,lane)
		g.driver.velocity=-g.driver.basis.z*SPEED
		g.elapsed=at_nose+(s-nose)/SPEED
		road.tick(g,.2/SPEED,old)
		if g.state!=Game.State.DRIVING: break
