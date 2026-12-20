extends "res://tests/controls.gd"

# Public key 6 selects the sixth short drive. Saved course IDs 5 and 6 stay put.
const STAGE := 7
const SPEED := 40.0/3.6
const LINE := 4.5
var sample: Vector3

func bumper_gap() -> float:
	return g.driver.position.z-Game.Driver.HALF_LENGTH-LINE

func blocked(from: Vector3, to: Vector3) -> bool:
	var ray:=PhysicsRayQueryParameters3D.create(from,to,2,[g.crossing.walker.get_rid()])
	return not g.street.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func check_approach() -> void:
	press_key(KEY_6)
	check(g.stage==STAGE and g.course==null and g.driver.short_drive,"6 previews the final short drive")
	press_key(KEY_DOWN)
	check(g.stage==0,"the next selection after 06 is 01")
	press_key(KEY_UP)
	press_key(KEY_N)
	check(g.course!=null and g.stage==5,"the general course keeps its original ID")
	press_key(KEY_N)
	check(g.stage==STAGE and g.last_short==STAGE,"returning from the course restores 06")
	press_key(KEY_ENTER)
	await physics_frame
	check(g.state==Game.State.DRIVING and g.crossing!=null and not g.sound.station_course
		and is_equal_approx(g.driver.speed,SPEED),"the approach starts at 40 km/h with short drive audio")
	var instruction:=g.hud.objective_label.text+g.hud.hint_label.text
	check(not instruction.contains("보행자") and not instruction.contains("사람"),"the starting HUD does not announce the pedestrian")
	var p:=g.driver.position+Vector3.UP
	check(g.street.signal_red and not blocked(p,Vector3(0,1,LINE)),"the right turn lane is clear at the red signal")
	check(not g.crossing.road.walk_lights.is_empty() and g.crossing.road.walk_lights[0].visible
		and not g.crossing.road.wait_lights[0].visible,"the pedestrian signal starts green")
	for x in [-7.0,-3.5]:
		check(blocked(Vector3(x,1,p.z),Vector3(x,1,LINE)),"stopped traffic beside the player at x=%.1f"%x)

func check_visibility_and_replay() -> void:
	var walker: CharacterBody3D=g.crossing.walker
	var first:=walker.position
	var hidden:=0.0
	var reveal:=-1.0
	var head_reveal:=-1.0
	var continuous:=true
	while g.state==Game.State.DRIVING and g.elapsed<7:
		var last:=walker.position
		g.simulate(DT,g.driver.speed<SPEED-.03,false,false,0,0)
		if g.state!=Game.State.DRIVING: break
		var step:=walker.position-last
		continuous=continuous and walker.is_visible_in_tree() and step.x>0 and step.x<.05 and absf(walker.position.z-1.0)<.1
		var eye:=g.driver.camera.global_position
		var occluded:=blocked(eye,walker.global_position+Vector3.UP)
		if head_reveal<0 and not blocked(eye,walker.global_position+Vector3.UP*1.6):
			head_reveal=g.elapsed
		if occluded: hidden+=DT
		elif hidden>1 and reveal<0: reveal=g.elapsed
		if is_equal_approx(g.elapsed,2.0): sample=walker.position
		await physics_frame
	check(continuous and first.x<-7 and sample.x>first.x+2 and sample.x<-3.5,
		"the same pedestrian walks across the queued lanes from frame one")
	check(hidden>2 and reveal>2 and reveal<g.elapsed,
		"driver's line of sight is blocked for %.2f s before the walker emerges at %.2f s"%[hidden,reveal])
	check(head_reveal>3.5 and absf(head_reveal-reveal)<.3,
		"the head stays below the queue roofline until %.2f s"%head_reveal)
	check(g.state==Game.State.CRASHED and g.report.title.contains("보행자")
		and absf(walker.position.x)<1.25 and absf(bumper_gap()+3.5)<.6,
		"maintaining speed reaches physical pedestrian contact at %.2f s, %s"%[g.elapsed,g.driver.position])
	var end:=walker.position
	# The impact camera shakes until its result tween settles.
	if g.pending and g.pending.is_valid(): await g.pending.finished
	var report_view:=g.driver.camera.global_transform
	press_key(KEY_P)
	check(g.replay_view==2 and g.driver.camera.is_position_in_frustum(walker.global_position)
		and g.driver.camera.is_position_in_frustum(g.driver.global_position),
		"the replay opens above both the pedestrian and the approaching car")
	g.seek_replay(2.0/g.recorder.span)
	check(g.recorder.active and walker.position.distance_to(sample)<.02 and g.street.signal_red and g.crossing.road.walk_lights[0].visible,
		"replay restores the occluded walker at the same time")
	g.replay_command("view")
	g.seek_replay(2.0/g.recorder.span)
	check(g.replay_view==0 and blocked(g.driver.camera.global_position,walker.global_position+Vector3.UP),
		"switching to the driver's replay view restores the blind spot")
	press_key(KEY_ESCAPE)
	check(g.driver.camera.global_transform.is_equal_approx(report_view),"the report returns to the contact view")
	check(not g.recorder.active and not g.recorder.can_resume and walker.position.distance_to(end)<.02,
		"closing replay restores the encounter (%.4f m error) and offers short-drive retry"%walker.position.distance_to(end))

func check_no_stop() -> void:
	press_key(KEY_ENTER)
	await physics_frame
	check(g.state==Game.State.DRIVING and not g.crossing.stopped and not g.crossing.cleared,
		"retry clears the previous encounter")
	while g.state==Game.State.DRIVING and g.elapsed<7:
		g.simulate(DT,false,false,false,0,0)
		await physics_frame
	check(g.state==Game.State.CRASHED and g.report.title.contains("충돌") and g.report.brake_distance<0,
		"coasting into the crosswalk without braking also reaches the pedestrian")
	await start(STAGE)
	while g.state==Game.State.DRIVING and g.elapsed<7:
		var panic:=bumper_gap()<1.5
		g.simulate(DT,not panic and g.driver.speed<SPEED-.03,false,panic,0,0)
		await physics_frame
	check(g.state==Game.State.CRASHED and g.report.title.contains("보행자") and g.report.brake_distance>0,
		"waiting until the final 1.5 m before emergency braking still produces a collision")
	await start(STAGE)
	while g.state==Game.State.DRIVING and g.elapsed<6:
		g.simulate(DT,true,false,false,0,0)
		await physics_frame
	check(g.recorder.max_speed>SPEED+3.0,"the accelerator cancels the rolling start without a speed cap")
	check(g.state==Game.State.CRASHED and not g.crossing.stopped and not g.crossing.cleared,
		"accelerating past the queue before the pedestrian arrives fails")
	await start(STAGE)
	while g.state==Game.State.DRIVING and g.elapsed<16:
		g.simulate(DT,g.driver.speed<4,g.driver.speed>4.1,false,0,0)
		if is_equal_approx(g.elapsed,2.0):
			check(g.crossing.walker.position.distance_to(sample)<.02,"early braking does not move or delay the pedestrian")
		await physics_frame
	check(g.state==Game.State.CRASHED and not g.crossing.stopped and g.crossing.cleared,
		"rolling over the stop line after the crossing empties also fails")
	check(not g.crossing.road.walk_lights[0].visible and g.crossing.road.wait_lights[0].visible,
		"the pedestrian signal changes after the crossing clears")
	g.start_replay()
	g.seek_replay(0)
	check(g.crossing.road.walk_lights[0].visible,"the replay window rewinds the pedestrian signal along with the walker")
	g.stop_replay()

func stop_before_line(early:=false) -> void:
	await start(STAGE)
	press_key(KEY_X)
	var braking_frames:=0
	while g.state==Game.State.DRIVING and g.elapsed<6.8 and not g.crossing.stopped:
		var easing:=g.driver.position.z<(25.0 if early else 14.2)
		if easing and early and braking_frames==0:
			check(blocked(g.driver.camera.global_position,g.crossing.walker.global_position+Vector3.UP),
				"the defensive drive begins braking before the walker is visible")
		var gas:=not easing and g.driver.speed<SPEED-.03
		var brake:=easing and (not early or braking_frames%3==0)
		g.simulate(DT,gas,brake and g.driver.speed>0,g.driver.speed==0,0,0)
		if easing: braking_frames+=1
		await physics_frame
	check(g.crossing.stopped and is_zero_approx(g.driver.speed) and bumper_gap()>0 and bumper_gap()<(4.0 if early else 1.0)
		and not g.crossing.cleared,"complete stop %.2f m before the line while the pedestrian is crossing"%bumper_gap())

func check_yield() -> void:
	await stop_before_line()
	var crossed_early:=false
	while g.state==Game.State.DRIVING and g.elapsed<8:
		g.simulate(DT,true,false,false,0,0)
		if bumper_gap()<0 and not g.crossing.cleared: crossed_early=true
		await physics_frame
	check(g.state==Game.State.CRASHED and g.crossing.stopped and crossed_early,
		"starting again before the pedestrian reaches the pavement fails")
	await stop_before_line(true)
	var crossing_at: Vector3=g.crossing.walker.position
	var margin:=bumper_gap()
	press_key(KEY_ESCAPE)
	g._physics_process(DT)
	check(g.state==Game.State.PAUSED and g.crossing.walker.position==crossing_at,"pause freezes the crossing")
	press_key(KEY_ESCAPE)
	while g.state==Game.State.DRIVING and not g.crossing.cleared and g.elapsed<9:
		g.simulate(DT,false,false,true,0,0)
		await physics_frame
	check(g.crossing.cleared and g.crossing.walker.position.x>1.75 and bumper_gap()>0,
		"holding the brake lets the walker reach the right pavement")
	await drive_corner([-1,1])
	check(g.state==Game.State.CLEAR and g.turned and g.inside_goal(),
		"yielding permits a full right turn and finish at %s"%g.driver.position)
	check(absf(g.report.get("stop_margin",-1)-margin)<.1 and g.report.brake_distance>17,
		"the driving report measures both initial braking distance and stop margin")
	check(g.profile.records.get("lesson",{}).has(STAGE) and g.profile.best(5)<0 and g.profile.best(6)<0,
		"the score belongs to the short drive only")
	press_key(KEY_ENTER)
	check(g.state==Game.State.MENU and g.stage==0 and g.crossing==null,"completion returns to stage selection")

func drive_corner(glances: Array) -> void:
	# Steer through the corner with the same driving physics as a player.
	for glance: int in glances:
		for i in 24:
			g.simulate(DT,false,false,true,0,glance)
			await physics_frame
	var path:=Curve3D.new()
	path.add_point(g.driver.position)
	var z:=g.street.goal.z
	for i in 13:
		var a:=PI*i/24.0
		path.add_point(Vector3(7*(1-cos(a)),0,z+7*(1-sin(a))))
	path.add_point(g.street.goal)
	while g.state==Game.State.DRIVING and g.elapsed<24:
		var s:=path.get_closest_offset(g.driver.position)
		var target:=g.driver.to_local(path.sample_baked(s+3.8))
		var turn:=2*target.x/maxf(.01,target.length_squared())*(1+g.driver.speed*.037)/.204
		g.simulate(DT,g.driver.speed<4.8,false,false,clampf(turn,-1,1),0)
		await physics_frame

func check_turn_rules() -> void:
	# Identical braking and steering on every run. The two scans may be
	# performed in either order and the signal is checked first.
	for test in [
		["cancel",KEY_X,[-1,1],"방향지시등"],
		["wrong",KEY_Z,[-1,1],"방향지시등"],
		["hazards",KEY_F,[0,0],"방향지시등"],
		["no glance",KEY_NONE,[0,0],"좌우 미확인"],
		["only Q",KEY_NONE,[-1,0],"우측 미확인"],
		["only E",KEY_NONE,[0,1],"좌측 미확인"],
		["E then Q",KEY_NONE,[1,-1],""],
	]:
		await stop_before_line()
		while not g.crossing.cleared and g.elapsed<9 and g.state==Game.State.DRIVING:
			g.simulate(DT,false,false,true,0,0)
			await physics_frame
		var action: String=test[0]
		var expected: String=test[3]
		if test[1]!=KEY_NONE: press_key(test[1])
		await drive_corner(test[2])
		if expected.is_empty():
			check(g.state==Game.State.CLEAR and g.turned and g.inside_goal(),
				"06 checking E then Q also permits the full right turn")
			continue
		check(g.state==Game.State.CRASHED and g.report.title.begins_with("FAIL") and g.report.title.contains(expected)
			and g.report.get("move_failure","").contains(expected) and not g.recorder.active,
			"06 after yielding, %s reports the missing input at the corner, even with auto replay"%action)
		check(g.crossing.stopped and g.crossing.cleared and g.driver.position.x<2 and not g.turned,
			"06 fails at turn-in after a valid stop, before the goal (%s)"%action)

func run() -> void:
	g=load("res://main.tscn").instantiate()
	g.profile.persist=false
	root.add_child(g)
	g.set_physics_process(false)
	await check_approach()
	await check_visibility_and_replay()
	await check_no_stop()
	await check_yield()
	g.profile.values.auto_replay=true
	await check_turn_rules()
	g.sound.shutdown()
	g.free()
	quit(1 if failed else 0)
