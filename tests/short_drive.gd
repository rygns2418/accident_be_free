extends "res://tests/controls.gd"

# Exercise real roads and moving hazards. Only the inputs vary between the
# successful drive and the missing-indicator or missing-glance attempts.
enum Omit { NONE, LANE_SIGNAL, TURN_SIGNAL, TURN_LEFT_CHECK, TURN_RIGHT_CHECK, ALL_RAMP_INPUTS }

func turn_path() -> Curve3D:
	var path:=Curve3D.new()
	path.add_point(g.street.start)
	if g.stage==2:
		for pt in Game.Street.s3_slip_curve().get_baked_points():
			path.add_point(Vector3(pt.x,0,pt.y))
	else:
		var lane:=Game.S2_RIGHT_LANE_X if g.stage==1 else 0.0
		if g.stage==1:
			path.add_point(g.driver.position)
			path.add_point(Vector3(lane,0,g.driver.position.z-12.5))
		for i in 13:
			var a:=PI*i/24.0
			path.add_point(Vector3(lane+7.1*(1-cos(a)),0,g.street.goal.z+7.1*(1-sin(a))))
	path.add_point(g.street.goal)
	return path

func steering(path: Curve3D) -> float:
	var pos:=g.driver.position
	pos.y=0
	var target:=path.sample_baked(path.get_closest_offset(pos)+3.8)
	var delta:=(target-pos).rotated(Vector3.UP,-g.driver.rotation.y)
	return clampf(2*delta.x/maxf(.01,delta.length_squared())*(1+g.driver.speed*.037)/.204,-1,1)

func approach_alley() -> void:
	while g.elapsed<12 and g.state==Game.State.DRIVING:
		var stop:=g.driver.position.z<=10
		var look:=g.driver.position.z<12
		g.simulate(DT,not stop and g.driver.speed<4.5,false,stop,0,-1 if look else 0)
		await physics_frame
		if g.saw_crossing_car and g.crossing_car.position.x>Game.ALLEY_CLEAR_X and g.driver.speed==0: break
	check(g.saw_crossing_car and g.bay_released and g.driver.speed==0,"01 looks left and yields for crossing traffic")

func approach_lane(omit: Omit) -> void:
	if omit!=Omit.LANE_SIGNAL: press_key(KEY_X)
	while g.elapsed<6 and g.state==Game.State.DRIVING and not g.s2_right_passed:
		var preparing:=g.driver.position.z>78
		var since:=g.elapsed-g.s2_saw_right_at
		var look:=not preparing and (not g.s2_saw_right or since<.28 or since>.90)
		g.simulate(DT,preparing and g.driver.speed<11.8,preparing and g.driver.speed>12.2,false,0,1 if look else 0)
		await physics_frame
	check(g.s2_right_passed and g.s2_lead_braked and g.recorder.front_return>0 and g.recorder.pass_checked,
		"02 checks right, returns to the braking lead car and checks right again")

func drive(stage: int,omit: Omit) -> void:
	await start(stage)
	if stage==1:
		await approach_lane(omit)
	else:
		if stage==0:
			await approach_alley()
			# The left check used to yield at the alley can expire before
			# departure. A fresh right check must not renew the left one.
			if omit==Omit.TURN_LEFT_CHECK:
				for i in 255:
					g.simulate(DT,false,false,true,0,0)
					await physics_frame
		if omit not in [Omit.TURN_SIGNAL,Omit.ALL_RAMP_INPUTS]: press_key(KEY_X)
	var path:=turn_path()
	var scan_at:=g.elapsed if stage==0 else -1.0
	var ramp_waiting:=true
	while g.elapsed<40 and g.state==Game.State.DRIVING:
		var p:=g.driver.position
		var brake:=false
		var speed:=4.8
		var look:=0
		match stage:
			0:
				# Check the curb, turn in, then stop for the car pulling out.
				brake=g.elapsed-scan_at<.65 or (g.turn_started_at>=0 and g.elapsed-g.turn_started_at>.28 and g.street.signal_red)
				if g.elapsed-scan_at<.40: look=1
			1:
				speed=7.5 if p.z>0 else 4.8
				if p.z<8 and scan_at<0:
					scan_at=g.elapsed
					check(g.used_right_lane and g.driver.turn_signal==0,"02 countersteering cancels the lane-change signal before the turn")
					if omit!=Omit.TURN_SIGNAL: press_key(KEY_X)
				if scan_at>=0:
					var dt:=g.elapsed-scan_at
					if dt<.45: look=-1
					elif dt<.9: look=1
			2:
				speed=6.8 if p.z>9.5 else 4.4
				if p.z<39 and p.z>36: look=1
				elif p.z<=36 and p.z>33: look=-1
				if p.z<3.1 and ramp_waiting:
					ramp_waiting=g.s3_phase()!=&"ped_green" or g.s3_phase_remaining()<4 or g.s3_has_clearing_car(p.x)
					brake=ramp_waiting
					look=-1
				if not ramp_waiting: speed=5.8 if p.x<24 else 9.5
		if omit==Omit.ALL_RAMP_INPUTS: look=0
		if omit==Omit.TURN_RIGHT_CHECK and look==1: look=0
		if omit==Omit.TURN_LEFT_CHECK and look==-1: look=0
		g.simulate(DT,not brake and g.driver.speed<speed,false,brake,steering(path),look)
		await physics_frame
	var label:="%02d %s at %.2f s %s (%s)"%[stage+1,Omit.keys()[omit],g.elapsed,g.driver.position,g.report.get("title","unfinished")]
	if stage==2:
		check(g.state==Game.State.CLEAR and g.inside_goal() and g.turned and g.report.get("safe_merge",false)
			and g.short_rules.turn_side==0 and not g.report.has("move_failure"),"yield and merge "+label)
		if omit==Omit.ALL_RAMP_INPUTS:
			check(not g.recorder.checked_left and not g.recorder.checked_right and not g.recorder.used_signal,
				"03 the full drive uses only steering and pedals")
			var score: int=g.report.get("points",-1)
			g.recorder.checked_left=true
			g.recorder.checked_right=true
			g.recorder.used_signal=true
			check(score==g.recorder.grade(stage) and not g.report.get("detail","").contains("왼쪽 확인"),
				"03 no hidden score penalty or missed-check advice for following the lane")
	elif omit==Omit.NONE:
		check(g.state==Game.State.CLEAR and g.inside_goal() and g.turned and g.short_rules.turn_side==1,"drive to the goal "+label)
	else:
		var reason:="방향지시등"
		var key:="X"
		if omit==Omit.TURN_RIGHT_CHECK:
			reason="우측 미확인"
			key="E"
		elif omit==Omit.TURN_LEFT_CHECK:
			reason="좌측 미확인"
			key="Q"
		var title:String=g.report.get("title","")
		check(g.state==Game.State.CRASHED and title.contains("FAIL") and title.contains(reason)
			and g.report.get("detail","").contains(key) and not g.recorder.can_resume,"missing input "+label)
		if stage==1:
			var turning:=omit!=Omit.LANE_SIGNAL
			check(g.used_right_lane==turning and (g.short_rules.turn_side==1)==turning,
				"02 distinguishes the lane change from the later turn")

func run() -> void:
	g=load("res://main.tscn").instantiate()
	g.profile.persist=false
	root.add_child(g)
	g.set_physics_process(false)
	for stage in 3:
		if stage==1: await drive(stage,Omit.LANE_SIGNAL)
		if stage==2: await drive(stage,Omit.ALL_RAMP_INPUTS)
		await drive(stage,Omit.TURN_SIGNAL)
		await drive(stage,Omit.TURN_LEFT_CHECK)
		await drive(stage,Omit.TURN_RIGHT_CHECK)
		await drive(stage,Omit.NONE)
	g.sound.shutdown()
	g.free()
	quit(1 if failed else 0)
