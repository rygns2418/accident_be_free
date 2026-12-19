extends "res://tests/controls.gd"

func run() -> void:
	g=load("res://main.tscn").instantiate()
	g.profile.persist=false
	root.add_child(g)
	g.set_physics_process(false)
	press_key(KEY_N)
	var preview:=g.course
	check(g.hud.mode_buttons.size()==2 and not g.practice_mode,"free drive is the default")
	g.hud.mode_buttons[1].pressed.emit()
	check(g.practice_mode and g.hud.mode_brief.text.contains("방향") and preview==g.course,"mouse selects practice without reloading the city")
	press_key(KEY_LEFT)
	check(not g.practice_mode,"arrow selects free mode")
	press_key(KEY_RIGHT)
	g.profile.values.auto_replay=true
	press_key(KEY_ENTER)
	await physics_frame
	check(g.course.practice_enabled and g.hud.practice_panel.visible and g.hud.limit_label.text.contains("30"),"practice starts with the gate speed display")
	for i in 300:
		if g.state!=Game.State.DRIVING: break
		g.simulate(DT,true,false,false,0,0)
	check(g.state==Game.State.CRASHED and g.report.title.contains("방향지시등") and not g.recorder.active,"missing gate signal fails before the turn, even with auto replay")
	press_key(KEY_T)
	press_key(KEY_Z)
	for i in 300:
		g.simulate(DT,true,false,false,0,0)
		if g.course.distance>12: break
	check(g.state==Game.State.DRIVING and g.course.distance>12,"rewind and correct left signal allow gate entry")
	press_key(KEY_R)
	await physics_frame
	check(g.course.practice_enabled and g.course.rules.slow_time==0 and g.driver.turn_signal==0,"restart retains mode but resets assessment")
	check_signal_history()
	await check_lane_changes()
	await check_contacts()
	await check_red()
	g.show_menu(g.Route.INDEX)
	check(g.practice_mode and g.hud.mode_brief.text.contains("방향"),"returning to course menu retains practice selection")
	g.hud.mode_buttons[0].pressed.emit()
	press_key(KEY_ENTER)
	await physics_frame
	check(not g.course.practice_enabled and not g.hud.practice_panel,"free drive restores ungraded controls")
	for i in 300:
		g.simulate(DT,true,false,false,0,0)
		if g.course.distance>12: break
	check(g.state==Game.State.DRIVING and g.course.distance>12,"free drive permits gate entry without a signal")
	var profile:=g.Profile.new()
	var cfg:=ConfigFile.new()
	cfg.set_value("score","practice",{5:94})
	cfg.set_value("score","course",{5:69})
	profile.apply_config(cfg)
	check(profile.best(5)==69 and profile.best(5,true)==94,"practice and legacy free drive scores load separately")
	g.sound.shutdown()
	quit(1 if failed else 0)

func check_signal_history() -> void:
	var car:=g.driver
	var rules:=g.course.rules
	car.signal_turn(1)
	for i in 42:
		car.drive(DT,false,false,true,1,false)
		rules.update_signal(car,DT)
	g.recorder.capture(g,true)
	check(car.signal_armed and rules.signalled(car,1),"wheel is turned with a steady right signal")
	var at:=g.recorder.frames.size()-1
	for i in 30:
		car.drive(DT,false,false,true,0,false)
		rules.update_signal(car,DT)
	check(car.turn_signal==0 and rules.signalled(car,1) and not rules.signalled(car,-1),"brief automatic cancellation grace is directional")
	rules.update_signal(car,1.1)
	check(not rules.signalled(car,1),"automatic grace expires")
	g.recorder.apply(g,0,true)
	check(at==1 and car.signal_armed and rules.auto_side==0 and car.turn_signal==1,"rewind restores wheel and cancellation state")
	car.signal_turn(1)
	rules.update_signal(car,DT)
	check(not rules.signalled(car,1),"manual cancellation has no grace")

func clean_road(s: float,x: float) -> void:
	g.begin(g.Route.INDEX,42)
	await physics_frame
	var road:=g.course
	g.driver.transform=road.route.frame(s).translated_local(Vector3(x,0,0))
	road.distance=s
	road.display_distance=s
	g.elapsed=8
	for car in road.vehicles:
		car.hide()
		car.collision_layer=0
		car.speed=0
		car.entry=9000
	g.recorder.frames.clear()
	g.recorder.capture(g,true)

func place_traffic(gap: float,x: float,v: float) -> void:
	var road:=g.course
	var other:=road.vehicles[2]
	var s:=road.distance+gap
	other.track=x
	road.offsets[2]=s
	other.speed=v
	road.place_car(g,other,road.route.spot(s,x),road.route.forward(s),2)

func check_lane_changes() -> void:
	for direction in [-1,1]:
		for signal_side in [0,-direction,direction,2]:
			await clean_road(2330,-1.8-.08*direction)
			if signal_side==2: g.driver.set_hazards(true)
			elif signal_side!=0: g.driver.signal_turn(signal_side)
			g.driver.speed=10
			g.driver.rotate_y(-direction*.18)
			for tick in 7: g.simulate(DT,false,false,false,0,0)
			var accepted: bool=signal_side==direction
			check((accepted and g.state==Game.State.DRIVING) or (not accepted and g.state==Game.State.CRASHED and g.report.title.contains("방향지시등")),"actual lane crossing direction %d, signal %d"%[direction,signal_side])
	await clean_road(2330,-1.72)
	place_traffic(-11,-3.6,17)
	g.driver.signal_turn(-1)
	g.driver.speed=10
	g.driver.rotate_y(.18)
	for tick in 7: g.simulate(DT,false,false,false,0,0)
	check(g.state==Game.State.CRASHED and g.report.title.contains("간격") and g.report.detail.contains("뒤차"),"fast overtaking car makes even a signalled cut-in unsafe")
	await clean_road(2330,0)
	place_traffic(10,-3.6,2)
	check(g.course.rules.merge_risk(g.course,2330,-3.6,13).contains("앞차"),"watch the destination lane's front bumper gap")
	check(g.course.rules.merge_risk(g.course,2330,3.6,13).is_empty(),"other lanes do not interfere")
	place_traffic(-28,-3.6,14)
	check(g.course.rules.merge_risk(g.course,2330,-3.6,12).is_empty(),"adequate rear gap permits lane change")

func check_contacts() -> void:
	await clean_road(2330,0)
	place_traffic(-4.5,0,0)
	await physics_frame
	g.driver.speed=-2.0
	for i in 30:
		g.simulate(DT,false,true,false,0,0)
		await physics_frame
	check(g.state==Game.State.CRASHED and g.report.title.contains("후진") and g.report.impact_kmh>6,"backing into a vehicle is a collision even when impact sets speed to zero")
	await clean_road(2330,0)
	place_traffic(-4.13,0,0)
	g.driver.course_contact(Vector3.FORWARD,g.course.vehicles[2])
	check(not g.course.rules.contact(g),"a car striking the stopped driver from behind is exempt")
	g.driver.course_contact(Vector3.LEFT,g.street)
	check(not g.course.rules.contact(g),"roadside objects retain the original shake-only response")
	await clean_road(1536,3.9)
	check(g.course.rules.needs_caution(g,1536,3.9),"do not demand acceleration behind a parked coach")
	check(g.course.rules.merge_risk(g.course,1536,3.6,10).contains("버스"),"watch the entire length of a parked coach before merging")
	g.driver.speed=5
	for i in 70:
		g.simulate(DT,true,false,false,0,0)
		await physics_frame
	check(g.state==Game.State.CRASHED and g.report.title.contains("버스 충돌"),"static coaches count as vehicles, not roadside furniture")

func check_red() -> void:
	await clean_road(345.6,0)
	g.driver.speed=13
	g.elapsed=24
	for i in 3: g.simulate(DT,false,false,false,0,0)
	check(g.state==Game.State.CRASHED and g.report.title.contains("신호") and g.course.violations==1,"red is assessed when the front bumper crosses the stop line")
	await clean_road(1100,-.98)
	g.simulate(DT,false,false,true,0,0)
	check(g.state==Game.State.CRASHED and g.report.title.contains("버스전용"),"bus lane still fails immediately in practice")
