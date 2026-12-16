extends SceneTree

const Game = preload("res://scripts/game.gd")
const DT := 1.0/60.0
var g: Game
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if ok: print("PASS ",message)
	else:
		failed+=1
		push_error(message)

func start(stage: int, attempt:=0) -> void:
	# Use the same seed transition and initial recording as a real retry.
	g.state=Game.State.MENU if attempt==0 else Game.State.CRASHED
	g.preferred_view=0
	g.stage=stage
	g.attempt=attempt-1
	g.begin(stage)
	await physics_frame

func build_path(section: int) -> Curve3D:
	var path:=Curve3D.new()
	path.bake_interval=.22
	var begin:=g.street.start
	begin.y=0
	path.add_point(begin)
	if section==2:
		var slip:=g.Street.s3_slip_curve()
		for i in 44:
			var p:=slip.sample_baked(slip.get_baked_length()*i/43)
			path.add_point(Vector3(p.x,0,p.y))
	elif section<=1:
		var x:=0.0 if section==0 else 4.28
		if section==1:
			path.add_point(Vector3(0,0,64))
			path.add_point(Vector3(x,0,39))
		var r:=7.1
		for i in 19:
			var a:=PI*i/36.0
			path.add_point(Vector3(x+r*(1-cos(a)),0,g.street.goal.z+r*(1-sin(a))))
	path.add_point(g.street.goal)
	return path

func steer(path: Curve3D) -> float:
	var p:=g.driver.position
	p.y=0
	var target:=path.sample_baked(minf(path.get_closest_offset(p)+3.55,path.get_baked_length()))
	var diff:=target-p
	var lateral:=diff.dot(Vector3.RIGHT.rotated(Vector3.UP,g.driver.rotation.y))
	var k:=2.0*lateral/maxf(diff.length_squared(),.1)
	var lock:=deg_to_rad(32.0)/(1.0+.013*g.driver.speed*g.driver.speed)
	var ratio:=clampf(atan(2.51*k)/lock,-1,1)
	return signf(ratio)*(sqrt(.62*.62+4*.38*absf(ratio))-.62)/.76

func complete(section: int, attempt:=0) -> void:
	await start(section,attempt)
	if section==0: g.change_view(attempt)
	var path:=build_path(section)
	var released:=false
	var stop_start:=-1.0
	for i in 3600:
		if g.state!=Game.State.DRIVING: break
		var pos:=g.driver.position
		var speed:=g.driver.speed
		var target:=4.35
		var brake:=false
		var look:=0.0
		if section==0:
			if not released and pos.z<10.15:
				brake=true
				look=-1.0
				released=g.saw_crossing_car and g.crossing_car.position.x>=g.ALLEY_CLEAR_X
			elif released and g.bay_car.position.x<g.BayCar.JOIN.x+2.0:
				look=1.0 if g.turn_started_at<0 or g.elapsed-g.turn_started_at<.55 else 0.0
				brake=g.turn_started_at>=0 and g.elapsed-g.turn_started_at>=.26
		elif section==1:
			# Mirror, brake lights, one last look at the passing car, then merge.
			if g.elapsed<2.13: target=g.S2_CRUISE_SPEED
			elif pos.z>30: target=10.6
			elif pos.z>9: target=7.8
			else: target=4.5
			if (g.elapsed>1.27 and g.elapsed<1.92) or (g.elapsed>2.67 and g.elapsed<3.07): look=1.0
		elif section==2:
			if pos.z<3 and not released:
				brake=true
				look=-1.0
				if g.s3_phase()==&"ped_green" and g.s3_phase_remaining()>4.0 and not g.s3_has_clearing_car(pos.x):
					released=true
		elif section==3:
			target=15.0
			if g.s4_granny_active and not g.s4_granny_cleared:
				if stop_start<0: stop_start=g.elapsed
				brake=g.elapsed-stop_start>.48
		elif section==4:
			target=4.6 if g.s5_lead_active else 7.6
			if g.s5_straggler_active and not g.s5_straggler_cleared:
				if stop_start<0: stop_start=g.elapsed
				brake=g.elapsed-stop_start>.32
		g.simulate(DT,not brake and speed<target,not brake and speed>target+.45,brake,steer(path),look)
		await physics_frame
	if section==0:
		check(g.turn_started_at>=0 and not g.street.signal_red and g.bay_car.lane==&"queue" and g.driver.active_view==attempt,"yielding to both vehicles clears the original alley sequence, view %d"%attempt)
	if section==1:
		check(g.recorder.front_return>g.s2_lead_braked_at and g.recorder.pass_checked,"check front and right again while the blue car passes")
		check(g.s2_tail_car.position.z>g.s2_lead_car.position.z+4.13,"follower stays behind the lead after changing lanes")
	check(g.flow.variant==attempt and g.state==Game.State.CLEAR,"simulation %d variant %d completes at %s / %.2f s %s"%[section+1,attempt,pos_string(),g.elapsed,str(g.report.get("title",""))])

func pos_string() -> String:
	return str(g.driver.position)

func press_key(key: Key, logical_only:=false) -> void:
	var ev:=InputEventKey.new()
	ev.keycode=key
	if not logical_only: ev.physical_keycode=key
	ev.pressed=true
	root.push_input(ev,true)
	ev.pressed=false
	root.push_input(ev,true)

func alley_checks() -> void:
	for view in 3:
		await start(0,view)
		g.change_view(view)
		# Wait longer than the old timed pass, including an early glance far up the alley.
		for i in 540:
			g.simulate(DT,false,false,true,0,-1 if i<70 else 0)
			await physics_frame
		check(not g.crossing_started and not g.saw_crossing_car and not g.bay_released and g.bay_car.distance==0,"waiting at spawn preserves both alley cars, view %d"%view)
		for i in 600:
			if g.driver.position.z<=10.15 or g.state!=Game.State.DRIVING: break
			g.simulate(DT,g.driver.speed<4.35,false,false,0,0)
			await physics_frame
		for i in 380:
			g.simulate(DT,false,false,true,0,0)
			await physics_frame
		check(g.driver.position.z<=g.CHECK_ZONE_Z and not g.crossing_started and g.bay_car.distance==0,"waiting at the mouth does not spend the encounter, view %d"%view)
		g.simulate(DT,false,false,true,0,-1)
		await physics_frame
		check(g.crossing_started and absf(g.crossing_car.position.x+44.0)<.4 and not g.bay_released,"first glance brings the yellow car from 44 m, view %d"%view)
		for i in 55:
			g.simulate(DT,false,false,true,0,-1)
			await physics_frame
		check(g.driver.active_view==view and g.bay_released and is_equal_approx(g.bay_car.distance,g.BayCar.NOSE_OUT) and g.crossing_car.position.x<0,"mint car edges out during the left glance without switching cameras, view %d"%view)
		for i in 193:
			g.simulate(DT,false,false,true,0,-1)
			await physics_frame
		check(g.saw_crossing_car and g.crossing_car.position.x>g.ALLEY_CLEAR_X and is_equal_approx(g.bay_car.distance,g.BayCar.ACROSS_TURN),"yellow clears before mint occupies the turn, view %d"%view)
		for i in 320:
			g.simulate(DT,false,false,true,0,1 if i<50 else 0)
			await physics_frame
		check(g.turn_started_at<0 and g.bay_car.lane==&"bay" and is_equal_approx(g.bay_car.distance,g.BayCar.ACROSS_TURN),"the hold starts at turn-in even after a long wait, view %d"%view)
		if view==0:
			var path:=build_path(0)
			for i in 240:
				if g.state!=Game.State.DRIVING: break
				g.simulate(DT,true,false,false,steer(path),0)
				await physics_frame
			check(g.state==Game.State.CRASHED and g.turn_started_at>0 and g.driver.position.distance_to(g.bay_car.position)<5,"accelerating through the turn makes contact with the mint car")
	await start(0)
	for i in 600:
		if g.state!=Game.State.DRIVING: break
		var z:=g.driver.position.z
		g.simulate(DT,g.driver.speed<4.5 or z<13.0,false,false,1 if z<10.1 else 0,0)
		await physics_frame
	check(g.state==Game.State.CRASHED and not g.saw_crossing_car and g.driver.position.distance_to(g.crossing_car.position)<5,"blind pull-out makes contact with the left-hand car")
	g.start_replay()
	g.seek_replay(.16)
	g.rewind()
	check(g.state==Game.State.DRIVING and not g.crossing_started and not g.crossing_car.visible and not g.bay_released and g.bay_car.distance==0,"rewind before the approach restores both alley cars")

	# A missed pass can leave the map while the original approach is still rewindable.
	await start(0)
	var original:=g.crossing_car
	original.position.x=g.ALLEY_CLEAR_X+.5
	original.show()
	original.collision_layer=2
	g.crossing_started=true
	for i in 350:
		g.simulate(DT,false,false,true,0,0)
		await physics_frame
	check(g.crossing_car!=original and not original.visible,"an unnoticed car clears the road for the next approach")
	g.recorder.apply(g,0,true)
	check(g.crossing_car==original and g.traffic.has(original) and not g.crossing_started,"rewind restores the original through car even after a replacement")
	g.driver.position.z=9.25
	for i in 30:
		g.simulate(DT,false,false,true,0,-1)
		await physics_frame
	check(g.saw_crossing_car and original.visible and original.position.x>-40 and original.position.x<-34,"the original car moves again on a fresh glance after rewind")

func lane_change_checks() -> void:
	await start(1)
	for i in 12:
		g.simulate(DT,false,true,false,0,0)
		await physics_frame
	var braked:=g.driver.speed
	for i in 12:
		g.simulate(DT,false,false,false,0,0)
		await physics_frame
	check(braked<g.S2_CRUISE_SPEED and g.driver.speed<braked,"braking cancels the rolling start even after the pedal is released")
	await start(1)
	for i in 24:
		g.simulate(DT,false,false,false,0,0)
		await physics_frame
	check(is_equal_approx(g.driver.speed,g.S2_CRUISE_SPEED) and not g.s2_manual_pedal,"no-input rolling start maintains 60 km/h")
	for i in 60:
		g.simulate(DT,true,false,false,0,0)
		await physics_frame
	var accelerated:=g.driver.speed
	check(g.state==Game.State.DRIVING and accelerated>g.S2_CRUISE_SPEED and g.hud.dash.speed>60 and not g.s2_lead_braked,"throttle overrides initial cruise and accelerates past 60 (%.1f km/h)"%(accelerated*3.6))
	for i in 60:
		g.simulate(DT,true,false,false,0,0)
		await physics_frame
	check(g.state==Game.State.DRIVING and g.driver.speed>accelerated and g.driver.speed>g.s2_lead_car.speed and not g.s2_lead_braked,"continued acceleration closes on the unbraked lead car (%.1f km/h)"%(g.driver.speed*3.6))
	for view in 3:
		await start(1)
		g.change_view(view)
		check(is_equal_approx(g.driver.speed*3.6,60.0) and g.driver.gear==3,"60 km/h rolling start, camera %d"%view)
		for i in 74+view*44:
			g.simulate(DT,true,false,false,0,0)
			await physics_frame
		check(not g.s2_lead_braked and not g.s2_lead_car.braking and not g.s2_saw_right,"no scripted stop before mirror check, camera %d"%view)
		for i in 8:
			g.simulate(DT,true,false,false,0,1)
			await physics_frame
		check(g.driver.active_view==0 and g.s2_saw_right and not g.s2_lead_car.braking and g.driver.mirrors[1].get_camera_3d().is_position_in_frustum(g.s2_right_car.position+Vector3.UP*.74),"mirror reveals the blue car before the brake lights, camera %d"%view)
		for i in 24:
			g.simulate(DT,true,false,false,0,1 if view!=2 else 0)
			await physics_frame
		check(g.s2_lead_car.braking and g.s2_lead_car.speed<g.S2_CRUISE_SPEED and absf(g.s2_lead_braked_at-g.s2_saw_right_at-g.S2_LEAD_BRAKE_DELAY)<DT,"braking is tied to the first glance, even on a short look, camera %d"%view)
		for i in 28:
			g.simulate(DT,false,true,false,0,0)
			await physics_frame
		check(g.driver.active_view==view and g.recorder.front_return>0,"release look to see the braking car, camera %d"%view)
	# Discrete keys only, with no throttle, no automatic steering or path assistance.
	await start(1)
	var slowest:=g.driver.speed
	for i in 390:
		if g.state!=Game.State.DRIVING: break
		var peek:=(i>=76 and i<115) or (i>=158 and i<185)
		var steering:=1.0 if i>=187 and i<217 else (-1.0 if i>=265 and i<294 else 0.0)
		g.simulate(DT,false,i>=128 and i<179,false,steering,1.0 if peek else 0.0)
		slowest=minf(slowest,g.driver.speed)
		await physics_frame
	check(g.state==Game.State.DRIVING and g.used_right_lane and absf(g.driver.position.x-g.S2_RIGHT_LANE_X)<.6 and absf(g.driver.rotation.y)<.04 and slowest>5.0,"two brief mirror checks, S and D/A complete a rolling keyboard lane change")
	for mode in ["rush","linger","blind"]:
		await start(1)
		for i in 360:
			if g.state!=Game.State.DRIVING: break
			var right: bool=i>=84 and mode!="blind"
			g.simulate(DT,true,false,false,1.0 if mode!="linger" and i>=96 else 0.0,1.0 if right else 0.0)
			await physics_frame
		var obstacle=g.s2_lead_car if mode=="linger" else g.s2_right_car
		check(g.state==Game.State.CRASHED and g.driver.position.distance_to(obstacle.position)<5.0,"real contact with the correct car on "+mode+" "+str(g.report.get("detail","")))
		if mode=="linger":
			g.start_replay()
			g.seek_replay(.15)
			g.rewind()
			check(not g.s2_saw_right and not g.s2_lead_braked and not g.s2_lead_car.braking,"rewind before the glance restores the original traffic")
			for i in 39:
				g.simulate(DT,true,false,false,0,1)
				await physics_frame
			check(g.s2_lead_braked,"another glance triggers braking after rewind")

func controls_and_speed_checks() -> void:
	await start(4)
	var guide:=g.hud.guide
	var rect:=guide.get_global_rect()
	check(guide.is_visible_in_tree() and is_equal_approx(rect.position.y,g.road.size.y) and not rect.intersects(g.hud.root.get_global_rect()) and rect.end==Vector2(1280,800),"a dedicated controls strip sits below the original road and dashboard")
	var fits:=true
	for child in guide.get_children():
		if child is Label and not rect.encloses(child.get_global_rect()): fits=false
	check(fits and not g.hud.keycaps.has("G") and g.hud.keycaps.has_all(["Space","우클릭","1","2","3"]),"keyboard and mouse controls fit inside the strip")
	var event:=InputEventKey.new()
	event.physical_keycode=KEY_W
	event.pressed=true
	root.push_input(event,true)
	var held: bool=g.hud.keycaps["W"].get_theme_stylebox("normal")==g.hud.key_active
	event.pressed=false
	root.push_input(event,true)
	check(held and g.hud.keycaps["W"].get_theme_stylebox("normal")==g.hud.key_idle,"accelerator key lights up while held and clears on release")
	for view in [1,2,0]:
		g.change_view(view)
		press_key(KEY_F1)
		check(guide.is_visible_in_tree() and guide.get_global_rect()==rect and g.hud.help_panel.visible,"controls remain visible with help in camera %d"%view)
		press_key(KEY_F1)
	g.toggle_pause()
	g.toggle_pause()
	check(guide.is_visible_in_tree() and not g.hud.help_panel.visible,"pause and resume keep the permanent strip")
	for i in 300:
		if g.state!=Game.State.DRIVING: break
		g.simulate(DT,true,false,false,0,0)
		await physics_frame
	check(g.state==Game.State.DRIVING and g.driver.gear==3 and g.hud.dash.gear=="D3" and g.driver.speed>14.0,"school zone accelerates past 50.4 km/h in D3 before the crossing")
	press_key(KEY_R)
	check(guide==g.hud.guide and guide.is_visible_in_tree() and g.driver.gear==1,"restart retains one controls strip and resets to D1")

func run() -> void:
	g=load("res://main.tscn").instantiate()
	g.profile.persist=false
	root.add_child(g)
	g.set_physics_process(false)
	check(not g.training,"simulation is the default")
	for sample in ["powertrain","air","asphalt","abs","pass"]:
		var sound=load("res://audio/"+sample+".wav")
		check(sound.loop_mode==AudioStreamWAV.LOOP_FORWARD and sound.loop_end>0,"looping audio "+sample)
	press_key(KEY_TAB)
	check(g.training,"Tab switches to training")
	press_key(KEY_TAB)
	press_key(KEY_ENTER,true)
	check(g.state==Game.State.DRIVING and not g.training,"logical Enter starts driving")
	press_key(KEY_ESCAPE,true)
	check(g.state==Game.State.PAUSED,"logical Esc pauses")
	press_key(KEY_P)
	check(g.state==Game.State.DRIVING and not g.hud.pause_layer and g.hud.dash.visible,"P resumes without clearing dashboard")
	press_key(KEY_C)
	check(g.driver.active_view==1,"C changes camera")
	g.show_menu(0)
	g.hud.show_settings()
	g.hud.toggle_option("assist")
	g.hud.close_settings()
	check(g.profile.values.assist and not g.hud.settings_open,"settings toggle and close")
	await start(0)
	g.driver.signal_turn(1)
	for i in 65:
		g.simulate(DT,true,false,false,0.0,0.0)
		await physics_frame
	for control in ["S","G","pad X"]:
		for i in 100:
			g.simulate(DT,false,true,false,0,0)
			await physics_frame
		check(is_zero_approx(g.driver.speed) and g.driver.gear==1,"holding the brake keeps the car stopped in D1 before %s"%control)
		var stopped_at:=g.driver.position
		if control=="G":
			press_key(KEY_G)
		elif control=="pad X":
			var button:=InputEventJoypadButton.new()
			button.button_index=JOY_BUTTON_X
			button.pressed=true
			g._unhandled_input(button)
		for i in 30:
			g.simulate(DT,true,false,false,0,0)
			await physics_frame
		check(g.driver.speed>0 and g.driver.position.z<stopped_at.z and g.hud.dash.gear=="D1","accelerator moves forward after %s"%control)
	g.toggle_pause()
	var stamp:=g.elapsed
	g._physics_process(DT)
	check(g.elapsed==stamp,"pause freezes motion")
	g.toggle_pause()
	await controls_and_speed_checks()
	await alley_checks()
	await lane_change_checks()
	for section in 5: await complete(section)
	for section in 5:
		for i in [1,2]: await complete(section,i)
	await start(4)
	for i in 300:
		g.simulate(DT,false,false,true,0,0)
		await physics_frame
	check(g.state==Game.State.DRIVING and not g.s5_tail_attacking,"a safe stop in school zone does not trigger a chase")
	g.driver.position.z=g.Street.S5_CROSS_Z+g.Driver.HALF_LENGTH+5.0
	g.s5_lead_active=true
	g.s5_lead_cleared=true
	g.update_stage5_encounter()
	check(g.s5_straggler_active,"a stationary driver can see the last cyclist cross before pulling away")
	await start(3)
	for i in 620:
		if g.state!=Game.State.DRIVING: break
		g.simulate(DT,true,false,false,0,0)
		await physics_frame
	check(g.state==Game.State.CRASHED and g.report.get("title")=="무단횡단 보행자 충돌","night scenario still has a collision hazard")
	var end:=g.driver.position
	g.start_replay()
	g.seek_replay(.25)
	check(not g.recorder.going and is_equal_approx(g.recorder.cursor,g.recorder.span*.25),"clicking the replay timeline seeks and pauses")
	g.replay_command("ahead")
	g.replay_command("view")
	g.step_replay(.01)
	check(g.recorder.active and g.driver.position.z>end.z+5 and g.driver.active_view==2,"seek and change replay camera")
	g.stop_replay()
	check(g.driver.position.distance_to(end)<.01,"close replay restores final position")
	g.rewind()
	check(g.state==Game.State.DRIVING and not g.s4_granny_active and g.elapsed<3.0,"rewind restores world and control")
	for i in 1200:
		if g.state!=Game.State.DRIVING: break
		var stop:=g.s4_granny_active and not g.s4_granny_cleared
		g.simulate(DT,not stop,false,stop,0,0)
		await physics_frame
	check(g.state==Game.State.CLEAR and not g.s4_tail_attacking,"complete after rewind without a forced rear impact")
	check(g.profile.best(3)>=0,"success records the best result")
	check(g.recorder.span<=8.0001 and g.recorder.frames.size()<=163,"history remains bounded across a complete drive")
	g.switch_mode()
	check(g.profile.best(3)==-1,"simulated and training records stay separate")
	g.free()
	quit(1 if failed else 0)
