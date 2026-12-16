extends RefCounted

# Course 2 deliberately couples a mirror check to the lead car's emergency stop.
var history: Array[float] = []
var release_at := 0.0
var clearance_time := -1.0
var next_pass := 0.0
var variant := 0
var over_line := 0.0

func setup(g, seed_index: int) -> void:
	history.clear()
	over_line=0
	variant=seed_index%3
	clearance_time=-1
	release_at=4.25+variant*.43
	next_pass=11.6+variant*.8
	if g.stage==0:
		var car = g.crossing_car
		car.position.x=-62.0-variant*5.0
		car.speed=15.5
		car.cruise=15.5
		car.lane=&"stream"
		car.collision_layer=2
		car.show()
		g.crossing_started=true
	elif g.stage==1:
		var right=g.s2_right_car
		# Keep the blue car just off the right rear quarter, visible in the mirror.
		right.position.z=g.driver.position.z+5.15+variant*.3
		right.speed=g.S2_CRUISE_SPEED+1.85
		right.cruise=right.speed
		right.accel_rate=4.9
		right.brake_rate=8.0
		right.collision_layer=2
		right.show()
		g.s2_right_started=true
		g.s2_lead_car.position.z=g.driver.position.z-23.0-variant*.55
		g.s2_tail_car.position.z=g.driver.position.z+26
		g.s2_tail_car.speed=g.S2_CRUISE_SPEED
		g.s2_tail_car.lane=&"follower"
	if g.stage==2:
		g.s3_cycle_time=variant*1.1
		g.update_s3_signal_visuals()
	if g.stage in [1,2]:
		g.oncoming_car.position=Vector3(78,0,g.street.cross_z-2.55)
		g.oncoming_car.speed=12.8
		g.oncoming_car.cruise=12.8
		g.oncoming_car.lane=&"opposing"
		g.oncoming_car.collision_layer=2
		g.oncoming_car.show()

func alley(g, nose: float) -> void:
	var car = g.crossing_car
	g.bay_released=g.elapsed>=release_at-.8
	if car.position.x>7.65:
		g.saw_crossing_car=true
		if clearance_time<0: clearance_time=g.elapsed
	if g.saw_crossing_car and car.position.x>20.7:
		g.street.set_signal(g.elapsed<next_pass)
	if nose<=g.STOP_LINE_Z: g.entered_road=true
	if g.turn_started_at<0.0 and g.driver.position.x>.45: g.turn_started_at=g.elapsed
	if g.elapsed>=next_pass and not car.visible:
		car.position.x=-88
		car.speed=13.0
		car.cruise=13.0
		car.collision_layer=2
		car.show()
		next_pass=g.elapsed+14.5

func lane_change(g, dt: float) -> void:
	var pos: Vector3=g.driver.position
	var right = g.s2_right_car
	if pos.z > g.Street.S2_MERGE_DEADLINE_Z:
		g.observe_stage2_right()
	g.stage2_start_braking()
	if g.s2_saw_right:
		# The pass takes time. A driver who starts steering at first sight
		# meets the blue car alongside rather than a scripted collision.
		right.cruise=g.S2_CRUISE_SPEED+7.4+variant*.45
	else:
		var lag: float=right.position.z-pos.z
		right.cruise=clampf(-g.driver.velocity.z+(lag-3.0)*.92,0,g.S2_CRUISE_SPEED+2.5)
	g.s2_right_passed=right.position.z < pos.z-5.1
	if not g.used_right_lane and pos.x<g.S2_DIVIDER_X and pos.z<=g.Street.S2_MERGE_DEADLINE_Z:
		g.finish_missed_merge()
		return
	follow(g,g.s2_tail_car,dt,absf(pos.x)<2.05)

func follow(g,car,dt: float,same_lane:=true) -> bool:
	# A delayed speed observation, finite braking and actual bumper clearance.
	var v: float=maxf(0.0,-g.driver.velocity.z)
	var gap: float=car.position.z-g.driver.position.z-4.13
	history.append(v)
	if history.size()>48: history.pop_front()
	var wait := 12 if g.driver.hazards_on else 26+variant*3
	var observed := history[maxi(0,history.size()-1-wait)]
	if not same_lane and g.stage==1:
		# Once the player changes lanes, follow the vehicle left in the middle lane.
		gap=car.position.z-g.s2_lead_car.position.z-4.14
		v=g.s2_lead_car.speed
		observed=v
		same_lane=true
	var wanted: float = 3.8+1.12*car.speed
	var target := clampf(observed+(gap-wanted)*.47,0.0,g.driver.max_speed+2.0) if same_lane else 9.0
	if same_lane and gap<maxf(4.0,car.speed*.68):
		target=minf(target,sqrt(maxf(0.0,v*v+14.2*(gap-2.35))))
	var old: float=car.speed
	car.speed=move_toward(old,target,(8.7 if old>target else 3.0)*dt)
	car.set_braking(car.speed<old-.01 or car.speed<.12)
	var hit: KinematicCollision3D=car.move_and_collide(Vector3.FORWARD*car.speed*dt)
	if hit and hit.get_collider()==g.driver:
		g.finish_crash(car,-hit.get_normal())
		return true
	return false

func boundary(g,dt: float,nose: float) -> void:
	var beyond: bool = nose<g.street.cross_z-.35
	if g.stage==4:
		beyond=g.driver.position.x-absf(g.driver.basis.x.x)*.94-absf(g.driver.basis.z.x)*2.06<-.25
	elif g.stage==3: return
	over_line=over_line+dt if beyond else 0.0
	if over_line>.2: g.end_route("중앙선 침범","차량이 반대편 차로로 넘어갔습니다. 회전 전 속도와 진입 각도를 확인하세요.")

func night(g) -> void:
	var nose: float=g.driver.position.z-g.Driver.HALF_LENGTH
	var v: float=maxf(0.0,-g.driver.velocity.z)
	if not g.s4_granny_active:
		var crossing_z: float=g.Street.S4_GAPS[variant]
		var range_m := clampf(12.0+v*1.35,15.0,35.0)
		if nose-crossing_z<=range_m:
			g.s4_launch_granny(crossing_z,v,nose-crossing_z,&"street")
			g.s4_granny_speed=1.84+variant*.09
		return
	if g.driver.braking and g.s4_brake_started_at<0: g.s4_brake_started_at=g.elapsed
	if g.driver.hazards_on: g.s4_hazard_warned=true
	if nose>g.s4_granny_z and g.driver.speed<.35: g.s4_yielded=true
	if g.s4_granny_cleared and nose>g.s4_granny_z: g.s4_yielded=true
	if nose<g.s4_granny_z-.15 and not g.s4_granny_cleared: g.finish_s4_no_yield()
