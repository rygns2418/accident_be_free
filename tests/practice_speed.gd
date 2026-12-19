extends "res://tests/controls.gd"

const City = preload("res://scripts/dongtan_route.gd")

func reset_drive() -> void:
	g.begin(City.INDEX,42)
	await physics_frame
	# Remove incidental traffic for the clock tests. Each exception below
	# reintroduces just the actor responsible for the driver's decision.
	for other in g.traffic: other.hide()

# Repeated observations at a fixed road section separate the speed rules
# from steering, signal entry and collisions. The clock still advances.
func sample(s: float,kmh: float,ticks: int) -> bool:
	g.driver.transform=g.course.route.frame(s)
	g.course.distance=s
	g.driver.speed=kmh/3.6
	for i in ticks:
		g.elapsed+=DT
		if g.course.rules.check_speed(g,s,0,DT): return true
	return false

func limits(r: City) -> void:
	var zones:=[Vector3(r.marks[1]+13,30,60),Vector3(710,60,30),Vector3(1414,30,50),Vector3(r.flyover_signal-25,50,30)]
	for zone in zones:
		check(r.speed_limit(zone.x-.05)==zone.y and r.speed_limit(zone.x+.05)==zone.z,
			"posted speed switches at %.1f m"%zone.x)
	check(r.next_speed_drop(650).is_equal_approx(Vector2(60,30))
		and r.next_speed_drop(r.flyover_signal-60).is_equal_approx(Vector2(35,30))
		and is_inf(r.next_speed_drop(3850).x),"lower limits can be announced before each approach")

func thresholds(s: float,limit: int,minimum: int) -> void:
	await reset_drive()
	check(not sample(s,limit+5,120) and is_zero_approx(g.course.rules.over_time),
		"%d km/h zone permits exactly the displayed 5 km/h buffer"%limit)
	check(not sample(s,limit+6,89) and not sample(s,limit,1) and is_zero_approx(g.course.rules.over_time),
		"returning to %d km/h clears a brief overshoot"%limit)
	check(not sample(s,limit+6,89) and sample(s,limit+6,1) and g.state==Game.State.CRASHED
		and g.report.title=="FAIL  제한속도 초과","%d km/h repeated overspeed fails at 1.5 continuous seconds"%limit)
	await reset_drive()
	check(not sample(s,minimum,600) and is_zero_approx(g.course.rules.slow_time),
		"exactly %d km/h meets the flow threshold"%minimum)
	check(not sample(s,minimum-1,539) and not sample(s,minimum,1) and is_zero_approx(g.course.rules.slow_time),
		"recovering to %d km/h clears the low-speed timer"%minimum)
	check(not sample(s,minimum-1,539) and sample(s,minimum-1,1) and g.state==Game.State.CRASHED
		and g.report.title=="FAIL  주행 속도 부족","below %d km/h on a clear road fails at 9 continuous seconds"%minimum)

func waiting() -> void:
	await reset_drive()
	var r: City=g.course.route
	var rules:=g.course.rules
	for s in [138,r.marks[2]-36,r.marks[3]+8,r.SCHOOL_TABLE,r.GARAGE_ENTRY,4100]:
		check(not sample(s,0,565) and is_zero_approx(rules.slow_time),"slow manoeuvre exempt at %.1f m"%s)
	check(not sample(236,-3,560) and is_zero_approx(rules.slow_time),"reversing is not a slow forward drive")
	# This signal's amber and red together outlast the nine second timer.
	var stop:=r.stop_line(368)-4
	g.elapsed=20
	check(not sample(stop,0,839) and is_zero_approx(rules.slow_time),"amber and red wait at the stop line is exempt")
	check(not sample(stop,0,125) and rules.slow_time>1.9,"a clear green restarts the timer from zero")
	var s:=236.0
	var lead:=g.course.vehicles[0]
	lead.show()
	g.course.offsets[0]=s+17
	lead.position=r.at(s+17)
	lead.direction=r.forward(s+17)
	check(not sample(s,0,600) and is_zero_approx(rules.slow_time),"a queue ahead resets the timer even on a green road")
	lead.position=r.spot(s+17,-3.6)
	check(not sample(s,0,120) and rules.slow_time>1.9,"an unrelated parallel car does not hide slow driving")
	lead.direction=(r.forward(s+17)+r.right(s+17)*.3).normalized()
	check(not sample(s,0,5) and is_zero_approx(rules.slow_time),"a neighbouring vehicle merging toward the driver is exempt")
	lead.hide()
	var crossing=g.course.crossing[0]
	crossing.show()
	crossing.position=r.at(s+24)
	check(not sample(s,0,550) and is_zero_approx(rules.slow_time),"cross traffic still clearing a green light permits yielding")
	crossing.hide()
	g.course.hazards.recovery=2.0
	check(not sample(s,0,60) and is_zero_approx(rules.slow_time),"allow the driver to recover from a sudden hazard")
	g.course.hazards.recovery=0.0
	check(not sample(s,0,120) and rules.slow_time>1.9,"normal assessment resumes once the conflict clears")

func integrated_speed() -> void:
	await reset_drive()
	g.course.distance=1100
	g.driver.transform=g.course.route.frame(1100)
	g.driver.speed=37/3.6
	for i in 89: g.simulate(DT,true,false,false,0,0)
	check(g.state==Game.State.DRIVING and g.driver.speed>37/3.6,"practice still lets the driver accelerate beyond the limit")
	g.simulate(DT,true,false,false,0,0)
	check(g.state==Game.State.CRASHED and g.report.title=="FAIL  제한속도 초과","the simulation reports overspeed on tick ninety")
	press_key(KEY_T)
	check(g.state==Game.State.DRIVING and is_zero_approx(g.course.rules.over_time),"rewinding before acceleration clears the recorded overspeed")

func run() -> void:
	g=load("res://main.tscn").instantiate()
	g.profile.persist=false
	root.add_child(g)
	g.set_physics_process(false)
	g.practice_mode=true
	await reset_drive()
	limits(g.course.route)
	await thresholds(236,60,25)
	await thresholds(1100,30,12)
	await thresholds(2380,50,22)
	await waiting()
	await integrated_speed()
	g.sound.shutdown()
	g.free()
	quit(1 if failed else 0)
