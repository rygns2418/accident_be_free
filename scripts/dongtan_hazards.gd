extends RefCounted

# Only practice drives instantiate this controller. All random choices are
# made once, before the first recorder frame. No decision uses wall time.
const Traffic = preload("res://scripts/traffic.gd")
const BRAKE_RATE:=6.4
const CROSS_LANE:=5.25
const CROSS_START:=16.5
const CROSS_TOP_SPEED:=12.0
const RECOVERY:=4.0
var brake_after: float
var second_brake_after: float
var after_walk: float
var first_junction: float
var reaction_time: float
var color: int
var runner: Traffic
var crossings: Array[float]=[]
var brake_until:=4020.0
var zebra_signals: Array[float]=[1776.0,2076.0,3160.0]

var brake_index:=-1
var brake_count:=0
var last_brake_s:=0.0
var brake_remaining:=0.0
var junction:=0.0
var runner_x:=CROSS_START
var acceleration:=0.0
var clear_x:=0.0
var recovery:=0.0

func _init(run_seed: int) -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=run_seed
	brake_after=[1230.0,1418.0,1640.0][rng.randi_range(0,2)]+rng.randf_range(0,24)
	# Starting a search at a different junction changes the order, even
	# on two drives which happen to hit exactly the same signal phases.
	first_junction=[368.0,1400.0,368.0,1620.0][posmod(run_seed,4)]
	reaction_time=rng.randf_range(3.55,4.12)
	color=rng.randi_range(2,4)
	second_brake_after=rng.randf_range(2660,3730) if rng.randf()<.55 else INF
	after_walk=rng.randf_range(10,34)

func bind(game) -> void:
	# Register before recorder.bind(), including frames before a car appears.
	runner=game.add_car(Vector3.ZERO,Vector3.LEFT,0,color,&"red_runner")
	hide_runner()

func hide_runner() -> void:
	runner.hide()
	runner.collision_layer=0

func snapshot() -> Array:
	return [brake_index,brake_remaining,junction,runner_x,acceleration,recovery,brake_count,clear_x,last_brake_s]

func restore(values: Array) -> void:
	brake_index=values[0]
	brake_remaining=values[1]
	junction=values[2]
	runner_x=values[3]
	acceleration=values[4]
	recovery=values[5]
	brake_count=values[6]
	clear_x=values[7]
	last_brake_s=values[8]

func crossing() -> bool:
	return acceleration>0 and runner_x>clear_x

func active() -> bool:
	return brake_remaining>0 or crossing() or recovery>0

func actor(cars: Array[Traffic]) -> Traffic:
	if brake_remaining>0: return cars[brake_index]
	if crossing(): return runner
	return null

func advance(road,game,dt: float,player_x: float) -> void:
	recovery=maxf(0,recovery-dt)
	if brake_remaining>0:
		brake_remaining=maxf(0,brake_remaining-dt)
		if brake_remaining==0: recovery=RECOVERY
	var speed: float=game.driver.speed
	var s: float=road.distance
	if acceleration>0:
		# A lane change toward the inside must not end the reaction window
		# while the runner still has to cross the player's lane.
		if crossing(): clear_x=minf(clear_x,player_x-4.2)
		if runner.visible: drive_across(road,game,dt)
	elif not active() and s>=first_junction-115:
		stage_crossing(road,game,s,speed,player_x)
	var next:=brake_after if brake_count==0 else maxf(last_brake_s+550,second_brake_after)
	if brake_count<2 and not active() and s>=next and s<brake_until and speed>=7.5 and not game.driver.braking:
		try_brake(road,s,speed,player_x)

# Do not create the incident on top of a driver being overtaken or tailgated.
func clear_behind(road,s: float,player_x: float) -> bool:
	for n in road.vehicles.size():
		var other: Traffic=road.vehicles[n]
		if not other.visible or other.lane==&"opposite": continue
		var back: float=s-road.offsets[n]
		if back< -3 or back>maxf(12,other.speed*1.3+4): continue
		if absf(road.track(other,road.offsets[n])-player_x)<2.25: return false
	return true

func try_brake(road,s: float,speed: float,player_x: float) -> void:
	# The isolated zebras are 16 m before their signals. Allow the whole
	# car to clear the walk, varying the remaining run on the straight.
	var relative: float=road.route.signed_distance(s)
	if absf(relative)<21:
		var near:=s-relative
		if near not in zebra_signals or relative+16<after_walk: return
	var best:=-1
	var gap:=49.0
	for n in road.vehicles.size():
		var car: Traffic=road.vehicles[n]
		if not car.visible or car.lane==&"opposite": continue
		var d: float=road.offsets[n]-s
		if d<=0 or d>=gap: continue
		if absf(road.track(car,s+d)-player_x)>2.1: continue
		gap=d
		best=n
	if best<0 or best==brake_index or gap<17: return
	var lead: Traffic=road.vehicles[best]
	if lead.braking or lead.speed<7 or lead.lane not in [&"local",&"slip",&"exit",&"surface"]: return
	# Avoid a turning car, a stop line or a change of lane during the stop.
	var at:=s+gap
	var travel:=lead.speed*lead.speed/(2.0*BRAKE_RATE)
	if absf(road.track(lead,at)-player_x)>.8 or absf(road.track(lead,at+travel+7)-player_x)>.8: return
	var j: float=at-road.route.signed_distance(at)
	if at>j-40-travel and at<j+23: return
	# Centre spacing minus both half-lengths, plus the lead's own travel.
	# Reserve time to notice the lamps and build service-brake pressure.
	var remaining:=gap+travel-4.25
	if remaining<speed*1.35+speed*speed/12.5+2 or remaining>speed*4.6: return
	if not clear_behind(road,s,player_x): return
	brake_index=best
	brake_count+=1
	last_brake_s=s
	brake_remaining=maxf(lead.speed/BRAKE_RATE+1.25,remaining/speed+.65)

func stage_crossing(road,game,s: float,speed: float,player_x: float) -> void:
	var r=road.route
	if junction>0 and (s>junction+15 or s<junction-140):
		hide_runner()
		junction=0
	if junction==0:
		var candidates:=crossings
		if candidates.is_empty():
			candidates=[368.0,1400.0,r.COACH_JUNCTION,2191.0,2520.0,r.GARAGE_SIGNAL,r.length-343]
		for j in candidates:
			if j<first_junction or j-s>115 or j-s<36: continue
			var i: int=r.lights.find(j)
			if i<0 or r.phase(i,game.elapsed)!=0: continue
			junction=j
			runner_x=CROSS_START
			runner.speed=0
			road.place_car(game,runner,r.frame(j)*Vector3(runner_x,0,-CROSS_LANE),-r.right(j))
			runner.set_braking(true)
			break
		if junction==0: return
	var gap:=junction+CROSS_LANE-s
	if speed<7.5 or game.driver.braking or gap<speed*1.35+speed*speed/12.5+5: return
	var eta:=gap/speed
	if eta>reaction_time or eta<3.3: return
	var index: int=r.lights.find(junction)
	# Our through signal must be green both at departure and at conflict.
	# Never change the phase or chase a driver who has already reacted.
	if r.cycle(index,game.elapsed)+eta>19.7: return
	if not clear_behind(road,s,player_x): return
	for n in road.vehicles.size():
		var other: Traffic=road.vehicles[n]
		if not other.visible or other.lane==&"opposite": continue
		var along: float=road.offsets[n]
		if along<s or along>junction+11: continue
		var x: float=road.track(other,along)
		if absf(x-player_x)<2.1 and along<s+gap*.75: return
		if x>player_x+2.1 and x<CROSS_START+3 and along>junction-18: return
	clear_x=player_x-4.2
	var lateral:=CROSS_START-player_x
	acceleration=2.0*lateral/(eta*eta)
	if acceleration*eta>CROSS_TOP_SPEED:
		acceleration=CROSS_TOP_SPEED*CROSS_TOP_SPEED/(2*(CROSS_TOP_SPEED*eta-lateral))
	runner.set_braking(false)

func drive_across(road,game,dt: float) -> void:
	var was_crossing:=crossing()
	runner.speed=minf(CROSS_TOP_SPEED,runner.speed+acceleration*dt)
	var axis: Transform3D=road.route.frame(junction)
	var target:=axis*Vector3(runner_x-runner.speed*dt,0,-CROSS_LANE)
	road.place_car(game,runner,target,-axis.basis.x)
	# Use actual travel after a contact, never advance through the player.
	runner_x=(axis.affine_inverse()*runner.position).x
	if runner.braking: runner.speed=0
	if was_crossing and not crossing(): recovery=RECOVERY
	if runner_x< -52: hide_runner()

# Keep through traffic out of the red runner's swept path. Cars which
# have time to clear it continue, including those beyond the intersection.
func cross_clearance(car: Traffic,s: float,x: float,overhang:=0.0) -> float:
	var dir: float=-1 if car.lane==&"opposite" else 1
	var gap: float=(junction+CROSS_LANE-s)*dir-4.6-overhang
	if gap<-.03 or gap>80 or x>runner_x+3.6: return INF
	var free:=maxf(runner_x-x-3.2,0)
	var eta: float=(sqrt(runner.speed*runner.speed+2*acceleration*free)-runner.speed)/acceleration
	if (gap+9+2*overhang)/maxf(car.speed,.1)<eta: return INF
	return maxf(0,gap)
