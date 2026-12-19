extends RefCounted

# Practice assessment is deliberately independent of the player's throttle.
# All thresholds are game feedback settings, not real-world enforcement rules.
const City = preload("res://scripts/dongtan_route.gd")
const Lanes = preload("res://scripts/practice_lanes.gd")
const Traffic = preload("res://scripts/traffic.gd")
const Driver = preload("res://scripts/driver.gd")
const OVER_BUFFER := 5
const OVER_SECONDS := 1.5
const SLOW_SECONDS := 9.0
const SIGNAL_GRACE := 1.0
const CHECK_ANGLE := deg_to_rad(30.0)
const FORWARD_ANGLE := deg_to_rad(5.0)
const CHECK_HOLD := .15
const CHECK_WINDOW := 4.0

var over_time:=0.0
var slow_time:=0.0
var auto_side:=0
var auto_time:=0.0
var left_check:=0.0
var right_check:=0.0
var glance_side:=0
var glance_time:=0.0
var glance_used:=false
var crossed_line:=INF
var last_crossing:=-INF
var impact_kmh:=-1.0
var hazard_count:=0
var hazard_live:=false
var responses:=0
var reaction_total:=0.0
const FIELDS:=["over_time","slow_time","auto_side","auto_time","crossed_line","last_crossing",
	"left_check","right_check","glance_side","glance_time","glance_used",
	"hazard_count","hazard_live","responses","reaction_total","impact_kmh"]

static func flow_speed(limit: int) -> int:
	return 25 if limit==60 else (22 if limit==50 else 12)

func fail(game,title: String,detail: String) -> bool:
	game.end_route("FAIL  "+title,detail,false)
	return true

# A real lane change can finish just after the driver has straightened
# the wheel. Manual cancellation and hazards never carry a signal over.
func update_signal(car,dt: float) -> void:
	if auto_side!=car.auto_cancelled_side:
		auto_side=car.auto_cancelled_side
		auto_time=SIGNAL_GRACE if auto_side!=0 else 0.0
	else:
		auto_time=maxf(0,auto_time-dt)

func signalled(car,side: int) -> bool:
	return not car.hazards_on and (car.turn_signal==side or (car.turn_signal==0 and auto_time>0 and auto_side==side))

# Relative yaw is positive to the left. Use the smoothed view shared by
# keyboard, mouse and gamepad so steering alone cannot earn a check.
func update_glance(yaw: float,dt: float) -> void:
	left_check=maxf(0,left_check-dt)
	right_check=maxf(0,right_check-dt)
	# Require a return to the front before repeating a same-side check.
	var side:=0 if absf(yaw)<FORWARD_ANGLE else (-1 if yaw>0 else 1)
	if side!=glance_side:
		glance_used=false
		glance_side=side
		glance_time=0
	if absf(yaw)<CHECK_ANGLE or glance_used:
		glance_time=0
		return
	glance_time+=dt
	if glance_time+.00001<CHECK_HOLD: return
	if side<0: left_check=CHECK_WINDOW
	else: right_check=CHECK_WINDOW

func side_checked(side: int) -> bool:
	return left_check>0 if side<0 else right_check>0

func movement(game,previous: float,old_x: float,s: float,x: float) -> bool:
	var car=game.driver
	if car.reversing: return false
	var route: City=game.course.route
	var event:=Lanes.event(route,previous,old_x,s,x)
	if event==0: return false
	var side:=signi(event)
	var turn:=absi(event)==2
	if not turn:
		# Repeated crossings within centimetres of the same paint are a
		# single manoeuvre. A second divider is always a fresh decision.
		var line:=snappedf(x-1.8,3.6)+1.8
		if absf(line-crossed_line)<.1 and game.elapsed-last_crossing<.7: return false
		crossed_line=line
		last_crossing=game.elapsed
	var action:=("좌회전" if side<0 else "우회전") if turn else ("왼쪽 차로로 이동" if side<0 else "오른쪽 차로로 이동")
	if not signalled(car,side):
		var key:="Z" if side<0 else "X"
		return fail(game,"방향지시등 미사용","%s 전에 %s 키로 %s 방향지시등을 켜세요. 거울과 옆 창으로 주변 차량을 확인한 뒤 움직이세요."%[action,key,"왼쪽" if side<0 else "오른쪽"])
	if not side_checked(side):
		var direction:="좌측" if side<0 else "우측"
		var key:="Q" if side<0 else "E"
		return fail(game,direction+" 미확인","%s 전에 %s 키로 %s을 살피고 전방을 다시 확인하세요. 옆을 본 기록은 %d초 동안 유효합니다. 차로를 바꾸거나 회전할 때마다 다시 살펴야 합니다."%[action,key,direction,int(CHECK_WINDOW)])
	# Each manoeuvre needs a new look. Holding the same view across
	# two dividers must not automatically credit a second check.
	left_check=0
	right_check=0
	glance_used=glance_side!=0
	auto_time=0.0
	if not turn:
		var warning:=merge_risk(game.course,s,crossed_line+side*1.8,car.speed)
		if not warning.is_empty(): return fail(game,"진입 간격 부족",warning)
	return false

# Only the destination lane counts. Compare bumper clearance and closing
# speed along the road, not the driver's temporary steering direction.
func merge_risk(course,s: float,lane_x: float,speed: float) -> String:
	var r: City=course.route
	for bus: Vector3 in course.parked_coaches:
		if absf(bus.y-lane_x)>1.62: continue
		var space:=absf(bus.x-s)-bus.z-Driver.HALF_LENGTH
		if space<maxf(1.0,1.4*speed if bus.x>=s else 0.0):
			return "진입할 차로에 정차한 버스가 있습니다. 버스의 앞뒤 공간을 확인하고 충분히 거리를 두세요."
	for i in course.vehicles.size():
		var other: Traffic=course.vehicles[i]
		if not other.visible or other.lane==&"opposite": continue
		var at: float=course.offsets[i]
		var gap:=at-s
		if absf(gap)>45: continue
		var lateral: float=(other.position-r.at(at)).dot(r.right(at))
		if absf(lateral-lane_x)>1.62 or other.direction.dot(r.forward(at))<.72: continue
		var body: BoxShape3D=other.get_child(0).shape
		var space:=absf(gap)-Driver.HALF_LENGTH-body.size.z*.5
		var closing:=speed-other.speed if gap>=0 else other.speed-speed
		var following:=speed if gap>=0 else other.speed
		if space>=maxf(1.0+.48*following,1.4*closing): continue
		if gap<0: return "옮기려는 차로의 뒤차와 간격이 부족합니다. 사이드미러와 옆 창으로 접근 속도를 확인하고 차를 먼저 보내세요."
		return "진입할 차로의 앞차에 너무 가깝습니다. 속도를 줄여 앞차와 거리를 확보한 뒤 차로를 바꾸세요."
	return ""

# Don't ask for speed when waiting, turning, yielding to a crossing,
# following a queue around a bend or recovering from an emergency stop.
func needs_caution(game,s: float,x: float) -> bool:
	var course=game.course
	var r: City=course.route
	if s<140 or s>r.length-343 or game.driver.reversing or course.hazard_active(): return true
	for index in r.signal_turns:
		if s>r.marks[index]-55 and s<r.marks[index]+18: return true
	for bus: Vector3 in course.parked_coaches:
		if absf(x-bus.y)<2.35 and s>=bus.x-bus.z-37 and s<=bus.x+bus.z: return true
	for point in r.caution_points:
		if absf(s-point.x)<point.y: return true
	for i in r.lights.size():
		var gap:=r.stop_line(r.lights[i])-s
		if gap>=-3 and gap<=65 and r.phase(i,game.elapsed)!=0: return true
	for i in course.vehicles.size():
		var other: Traffic=course.vehicles[i]
		if not other.visible or other.lane==&"opposite": continue
		var at: float=course.offsets[i]
		if at<s-1 or at>s+37: continue
		var axis:=r.right(at)
		var dx:=x-(other.position-r.at(at)).dot(axis)
		if absf(dx)<2.35 or (absf(dx)<4.5 and other.direction.dot(axis)*dx>.1): return true
	for other in course.crossing:
		if other.visible and other.position.distance_squared_to(game.driver.position)<32*32: return true
	return false

func check_speed(game,s: float,x: float,dt: float) -> bool:
	var r: City=game.course.route
	var limit:=r.speed_limit(s)
	var kmh:=roundi(absf(game.driver.speed)*3.6)
	over_time=over_time+dt if kmh>limit+OVER_BUFFER else 0.0
	if over_time+.00001>=OVER_SECONDS:
		return fail(game,"제한속도 초과","%d km/h 구간에서 %d km/h로 주행했습니다. 제한속도보다 %d km/h 넘게 빠른 상태가 %.1f초 이어졌습니다."%[limit,kmh,OVER_BUFFER,OVER_SECONDS])
	var minimum:=flow_speed(limit)
	slow_time=slow_time+dt if kmh<minimum and not needs_caution(game,s,x) else 0.0
	if slow_time+.00001>=SLOW_SECONDS:
		return fail(game,"주행 속도 부족","앞이 트인 구간에서 %d초 동안 %d km/h 미만으로 주행했습니다. 신호와 앞차를 확인한 뒤 교통 흐름에 맞춰 가속하세요."%[int(SLOW_SECONDS),minimum])
	return false

func observe_hazard(game) -> void:
	var rec=game.recorder
	var danger: Traffic=game.course.hazard_vehicle()
	# Record the latest visible conflict, so P shows its onset and the
	# driver's response. Ignore braking after the conflict has passed.
	if danger and not hazard_live:
		hazard_count+=1
		rec.danger_at=game.elapsed
		rec.brake_at=-1.0
	hazard_live=danger!=null
	if hazard_live and rec.brake_at<0 and game.driver.braking:
		rec.brake_at=game.elapsed
		responses+=1
		reaction_total+=maxf(0,rec.brake_at-rec.danger_at)

func contact(game) -> bool:
	var car=game.driver
	var other: Node3D=car.contact_vehicle
	car.contact_vehicle=null
	if not other: return false
	var rel: Vector3=car.to_local(other.position)
	# Driver.drive may already have reduced the reversing speed to zero.
	if car.contact_speed>=0 and rel.z>3.6 and absf(rel.x)<1.25: return false
	impact_kmh=absf(car.contact_speed)*3.6
	if car.contact_speed<0: return fail(game,"후진 중 충돌","후진 경로에 차량이 있었습니다. 후방과 양쪽 거울을 살피고, 충분한 공간을 확인하세요.")
	if other.is_in_group(&"parked_coach"):
		return fail(game,"정차 버스 충돌","정차한 버스와 충돌했습니다. 충분히 감속하고 옆 차로와의 간격을 확인하세요.")
	if other is Traffic and other.lane in [&"cross",&"red_runner"]:
		return fail(game,"교차 차량 충돌","교차로에 진입하는 차와 충돌했습니다. 녹색 신호에도 좌우를 확인하고 차량이 지나갈 때까지 정지하세요.")
	if rel.z< -2.0:
		return fail(game,"앞차 추돌","앞차와 충돌했습니다. 앞차의 제동등을 살피고 급정거에 대응할 거리를 확보하세요.")
	return fail(game,"차량 충돌","차량과 접촉했습니다. 차로를 옮기거나 후진하기 전에 거울과 옆 창으로 차량의 위치와 속도를 확인하세요.")

func evaluate(game,previous: float,old_x: float,s: float,x: float,dt: float) -> bool:
	update_signal(game.driver,dt)
	update_glance(game.driver.look_yaw,dt)
	observe_hazard(game)
	if contact(game): return true
	if movement(game,previous,old_x,s,x): return true
	return check_speed(game,s,x,dt)
