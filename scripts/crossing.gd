extends RefCounted

const Road = preload("res://scripts/crossing_street.gd")
const Walker = preload("res://scripts/crossing_walker.gd")
const Traffic = preload("res://scripts/traffic.gd")
const START_SPEED := 40.0/3.6
const COAST_AFTER := 3.7
const WALK_FROM := -9.90
const WALK_SPEED := 1.75
const PAVEMENT := Road.CURB_X+.45
const STOP_ZONE := 6.0

var road := Road.new()
var walker := Walker.new()
var stopped := false
var cleared := false
var brake_distance := -1.0
var stop_margin := -1.0
var entered := false
var failed_yield := false
var contact_view := false

# The first two rows need a real roof line above the driver's eye. These
# vehicles share the normal collision and brake-light code with the queue.
class HighRoof extends Traffic:
	const LENGTH := 4.72

	func build_body(paint: Color) -> void:
		var hit: CollisionShape3D = get_child(0)
		hit.shape.size=Vector3(1.94,1.84,LENGTH)
		hit.position.y=1.05
		Art.utility_body(self,paint,LENGTH)
		lamps.append(Art.box(self,Vector3(0,1.861,1.858),Vector3(.52,.045,.065),Color.RED))
		for side: float in [-1.,1.]:
			for axle: float in [-1.414,1.414]:
				Art.wheel(self,Vector3(side*.90,.38,axle),.38,.21,Color("#171c20"))
			Art.box(self,Vector3(side*.69,.861,2.355),Vector3(.444,.189,.07),Color("#5c1922"))
			lamps.append(Art.box(self,Vector3(side*.68,.903,2.394),Vector3(.396,.066,.023),Color.RED))
			lamps.append(Art.box(self,Vector3(side*.84,.813,2.394),Vector3(.076,.12,.023),Color.RED))
			Art.box(self,Vector3(side*.676,.854,-2.348),Vector3(.387,.131,.047),Color("#e4ebeb"))

func populate_queue(traffic: Array[Traffic]) -> void:
	# Slightly staggered gaps preserve the two distinct queues. Keep the entire
	# right-turn lane empty. No traffic is spawned by a glance or a pedal input.
	for row in [
		[-3.12,7.17,"#e5e1d5",true],[-3.56,13.53,"#506474",true],
		[-3.42,19.66,"#b1b6bb",false],[-3.65,26.30,"#384652",true],
		[-3.54,32.70,"#ecede9",false],[-3.39,38.85,"#874437",false],
		[-7.08,7.80,"#41494f",true],[-6.92,14.53,"#f1f0ea",true],
		[-7.12,20.76,"#81433e",false],[-6.87,26.72,"#9cabb0",false],
		[-7.10,33.18,"#2f343c",false],[-7.03,39.62,"#e7e6df",true],
		[-6.89,46.68,"#455065",false]]:
		queue(traffic,Vector3(row[0],0,row[1]),Vector3.FORWARD,Color(row[2]),row[3])
	for x: float in [-10.5,-14.,-17.5]:
		queue(traffic,Vector3(x,0,-32.8),Vector3.BACK,Color("#435668") if x==-14 else Color("#dbdee0"))
	for i in 2:
		queue(traffic,Vector3(15+i*.55,0,-14.5-i*Road.LANE),Vector3.LEFT,Color("#8b959f") if i else Color("#eee8dd"))
		queue(traffic,Vector3(-32.8+i*.56,0,Road.EXIT_Z-i*Road.LANE),Vector3.RIGHT,Color("#cfcfc9") if i else Color("#3c454e"))

func start_walk() -> void:
	road.add_child(walker)
	walker.position=location(0.0)
	update_visuals(0.0)

func queue(traffic: Array[Traffic], at: Vector3, direction: Vector3, paint: Color, tall:=false) -> void:
	var car: Traffic = HighRoof.new() if tall else Traffic.new()
	road.add_child(car)
	car.setup(at,direction,0.0,paint,&"waiting")
	car.set_braking(true)
	traffic.append(car)

# Use scenario time for both live motion and scrubbing. Occlusion is entirely
# geometric, including during a pause, a different camera view or an early stop.
func location(time: float) -> Vector3:
	var distance := time*WALK_SPEED
	var x := WALK_FROM+distance
	var y := .16*smoothstep(Road.CURB_X-.20,Road.CURB_X+.23,x)
	# Turn down the sidewalk after stepping out of the road.
	var along := maxf(0,x-PAVEMENT)
	var angle := minf(PI*.5,along/1.25)
	var offset := 1.25*(1-cos(angle))+maxf(0,along-1.25*PI*.5)
	walker.rotation.y=-PI*.5-angle
	return Vector3(minf(x,PAVEMENT)+1.25*sin(angle),y,Road.WALK_Z+offset)

func update_visuals(time: float) -> void:
	# The recorder restores the swept body transform, including an impact
	# between ticks. Only animate the rig and the signal from the clock.
	walker.stride(time*WALK_SPEED,1.0)
	road.set_walk_signal(walker.position.x<PAVEMENT)

func show_contact(car) -> void:
	# Keep the crossing, both front bumpers and the hidden approach together
	# on the right side of the screen, outside the report panel.
	contact_view=true
	car.configure_camera(1)
	car.camera.global_position=Vector3(.1,5.4,-6.2)
	car.camera.look_at(Vector3(3.65,.6,3.5))

func frame_replay(car) -> void:
	# Zoom in as the vehicles approach, leaving room below the car for the
	# playback controls. A fixed north-up view shows the whole hidden path.
	var separation := maxf(0,car.position.z-Road.WALK_Z)
	car.camera.size=maxf(18.0,(separation+8)*1.42)
	car.camera.global_position=Vector3(-3,36,Road.WALK_Z+separation*.5+car.camera.size*.112)
	car.camera.global_rotation=Vector3(-PI/2,0,0)

func tick(g, nose: float) -> void:
	var car = g.driver
	var gap := nose-Road.STOP_Z
	var rest := is_zero_approx(car.speed)
	if not entered:
		if car.braking and brake_distance<0 and gap>=0: brake_distance=gap
		if gap>STOP_ZONE:
			stopped=false
			stop_margin=-1.0
		elif gap>=0 and rest:
			stopped=true
			stop_margin=gap
		elif gap<0:
			entered=true
			failed_yield=not cleared
	# The driver swept against the last pedestrian pose. Sweep the remaining
	# lateral motion against the car too, so a stationary bumper can be hit.
	var next := location(g.elapsed)
	var hit := walker.move_and_collide(next-walker.position)
	cleared=walker.position.x>=PAVEMENT
	update_visuals(g.elapsed)
	if hit and hit.get_collider()==car:
		g.finish_crash(walker,-hit.get_normal())
		return
	if entered and (not stopped or failed_yield):
		# Latch the violation at the line. Let actual contact take precedence
		# over a generic failure whenever the two paths physically intersect.
		if rest or nose<=Road.WALK_Z or (stopped and cleared):
			show_contact(car)
			if failed_yield:
				g.end_route("횡단보도 양보 실패","정차한 차들 앞에서 보행자가 건너고 있었어요. 보행자가 오른쪽 보도에 올라설 때까지 정지선 앞에서 기다리세요.")
			else:
				g.end_route("정지선 일시정지 위반","보행자가 다 건넜지만 차량 신호는 빨간불이었어요. 정지선 앞에서 완전히 멈춘 뒤 우회전하세요.")
		return
	if nose<Road.MEDIAN_Z or car.position.x<-Road.LANE*.5 or car.position.x>Road.GOAL_X+5 or car.position.z>Road.START_Z+18:
		g.end_route("주행 경로 이탈","오른쪽 끝 차로에서 우회전해 민트색 도착 구역으로 진입하세요.")
