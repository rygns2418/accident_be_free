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

func start(stage: int) -> void:
	g.preferred_view=0
	g.begin(stage)
	await physics_frame

func press_key(key: Key, logical_only:=false) -> void:
	var ev:=InputEventKey.new()
	ev.keycode=key
	if not logical_only: ev.physical_keycode=key
	ev.pressed=true
	root.push_input(ev,true)
	ev.pressed=false
	root.push_input(ev,true)

func steer_at_rest(ticks: int,side: float) -> void:
	for i in ticks: g.simulate(DT,false,false,true,side,0)

func check_short_controls() -> void:
	# Exercise the real steering loop at fixed speed without traffic or walls.
	var d:=Game.Driver.new()
	root.add_child(d)
	d.collision_mask=0
	d.short_drive=true
	for side in [-1,1]:
		d.update_camera(1.0,side)
		var yaw: float=-side*rad_to_deg(d.look_yaw)
		check(yaw>57 and yaw<60,"a full side glance settles at %.1f degrees"%yaw)
	d.update_camera(.4,0)
	check(absf(d.look_yaw)<deg_to_rad(1),"releasing the glance returns to the road")
	d.speed=12.0/3.6
	for i in 6: d.drive(DT,false,false,false,1,true)
	var slow_travel:=d.steering
	for i in 6: d.drive(DT,false,false,false,0,true)
	d.transform=Transform3D.IDENTITY
	d.speed=Game.S2_CRUISE_SPEED
	for i in 6: d.drive(DT,false,false,false,1,true)
	check(d.steering>0 and d.steering<slow_travel,"the same tap turns the wheel less at 60 than at 12 km/h")
	for i in 6: d.drive(DT,false,false,false,0,true)
	var heading:=absf(rad_to_deg(d.rotation.y))
	check(is_zero_approx(d.steering) and heading>1 and heading<2.5,"a 100 ms tap at 60 km/h settles after %.2f degrees"%heading)
	d.transform=Transform3D.IDENTITY
	for i in 84:
		var steer:=1 if i<18 else (-1 if i>=52 and i<70 else 0)
		d.drive(DT,false,false,false,steer,true)
	check(absf(d.position.x-Game.S2_RIGHT_LANE_X)<.25 and absf(d.rotation.y)<deg_to_rad(1),
		"two opposite 300 ms inputs change lanes %.2f m and straighten at 60 km/h"%d.position.x)
	d.speed=3
	for i in 24: d.drive(DT,false,false,false,-1,true)
	check(is_equal_approx(tan(-d.wheel_angle)/d.WHEELBASE,.204/(1+3*.037)),"low speed corners retain the full steering lock")
	d.free()

func check_turn_signals() -> void:
	await start(g.Route.INDEX)
	var d:=g.driver
	press_key(KEY_X)
	d.sensitivity=1.5
	for tap in 3:
		steer_at_rest(10,1)
		steer_at_rest(24,0)
	steer_at_rest(50,.42)
	steer_at_rest(32,0)
	steer_at_rest(40,-1)
	steer_at_rest(30,0)
	check(d.turn_signal==1 and not d.signal_armed,"brief taps, shallow steering and an opposite turn leave the right indicator on")
	d.sensitivity=1
	steer_at_rest(40,1)
	steer_at_rest(4,0)
	check(d.signal_armed and d.steering>.5 and d.turn_signal==1,"key release alone cannot cancel a turn")
	steer_at_rest(13,0)
	check(is_zero_approx(d.steering) and d.turn_signal==1,"a brief neutral pause between corrections keeps the indicator on")
	g.recorder.capture(g,true)
	var stamp:=g.recorder.span
	var delay:=d.signal_center_time
	steer_at_rest(6,1)
	steer_at_rest(8,0)
	check(d.turn_signal==1 and d.signal_center_time<delay,"a new steering adjustment restarts the neutral delay")
	steer_at_rest(16,0)
	check(d.turn_signal==0 and d.auto_cancelled_side==1 and not d.hazard_lit,"stable straightening cancels the right indicator once")
	g.recorder.apply(g,stamp,true)
	check(d.turn_signal==1 and d.signal_armed and is_equal_approx(d.signal_center_time,delay) and d.auto_cancelled_side==0,
		"rewind restores a pending indicator cancellation")
	steer_at_rest(14,0)
	check(d.turn_signal==0 and d.auto_cancelled_side==1,"return to neutral still cancels after rewind")
	press_key(KEY_Z)
	steer_at_rest(36,-1)
	steer_at_rest(22,1)
	check(d.turn_signal==0 and d.auto_cancelled_side==-1,"crossing through centre into countersteer cancels the left indicator")
	press_key(KEY_X)
	steer_at_rest(36,1)
	press_key(KEY_Z)
	steer_at_rest(32,0)
	check(d.turn_signal==-1 and not d.signal_armed and d.auto_cancelled_side==0,"changing direction discards the old cancellation")
	press_key(KEY_Z)
	check(d.turn_signal==0 and d.auto_cancelled_side==0,"manual cancellation has no automatic grace period")
	press_key(KEY_X)
	steer_at_rest(36,1)
	press_key(KEY_F)
	steer_at_rest(42,0)
	check(d.hazards_on and d.turn_signal==0 and not d.signal_armed and d.auto_cancelled_side==0,"steering return preserves hazards")
	press_key(KEY_F)
	var car:=g.course.vehicles[0]
	d.course_contact(Vector3.RIGHT,g.course)
	d.course_contact(Vector3.RIGHT,car)
	check(d.contact_vehicle==car,"a vehicle hit is recorded even while a wall impact is shaking the camera")
	d.clear_course_shake()
	check(d.contact_vehicle==null,"clearing the shake clears the contact vehicle")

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
	check(g.stage==0 and g.driver.short_drive and g.state==Game.State.MENU,"boot opens short drives directly")
	var old:=ConfigFile.new()
	old.set_value("settings","training",false)
	old.set_value("score","sim",{0:99})
	old.set_value("score","lesson",{0:83})
	old.set_value("score","course",{g.Route.INDEX:92,6:99})
	g.profile.apply_config(old)
	check(not g.profile.values.has("training") and g.profile.best(0)==83 and g.profile.best(g.Route.INDEX)==92,"legacy mode selection is ignored and existing scores remain separate")
	var preview:=g.driver
	var pad:=InputEventJoypadButton.new()
	pad.button_index=JOY_BUTTON_X
	pad.pressed=true
	g._unhandled_input(pad)
	check(preview==g.driver,"gamepad X has no menu action")
	for sample in ["powertrain","air","asphalt","abs","pass"]:
		var sound=load("res://audio/"+sample+".wav")
		check(sound.loop_mode==AudioStreamWAV.LOOP_FORWARD and sound.loop_end>0,"looping audio "+sample)
	press_key(KEY_TAB)
	check(preview==g.driver and g.course==null,"Tab leaves short drive selection unchanged")
	press_key(KEY_ENTER,true)
	check(g.state==Game.State.DRIVING and g.driver.short_drive,"logical Enter starts a short drive")
	press_key(KEY_ESCAPE,true)
	check(g.state==Game.State.PAUSED,"logical Esc pauses")
	press_key(KEY_P)
	check(g.state==Game.State.DRIVING and not g.hud.pause_layer and g.hud.dash.visible,"P resumes without clearing dashboard")
	press_key(KEY_C)
	check(g.driver.active_view==1,"C changes camera")
	g.show_menu(0)
	g.hud.show_settings()
	g.hud.toggle_option("auto_replay")
	g.hud.close_settings()
	check(g.profile.values.auto_replay and not g.hud.settings_open,"settings toggle and close")
	g.profile.values.auto_replay=false
	check_short_controls()
	await check_turn_signals()
	await start(0)
	g.driver.signal_turn(1)
	for i in 65:
		g.simulate(DT,true,false,false,0.0,0.0)
		await physics_frame
	var front:=g.driver.position.z
	for i in 45:
		g.simulate(DT,false,true,false,0,0)
	check(g.driver.position.z<front and is_zero_approx(g.driver.speed) and g.driver.braking,"a forward brake comes to rest before reversing")
	var stopped_at:=g.driver.position
	for i in 48:
		g.simulate(DT,false,true,false,0,0)
	check(g.driver.position.z>stopped_at.z and g.driver.reversing and not g.driver.braking,"holding S through the stop starts reversing")
	check(g.hud.dash.gear=="R" and g.hud.dash.speed>0 and g.driver.reverse_lamps[0].material_override.emission_enabled,"dashboard and white lights indicate reverse")
	var back_at:=g.driver.position
	g.simulate(DT,true,false,false,0,0)
	check(g.driver.braking and g.driver.reversing,"W brakes backward motion first")
	for i in 60:
		g.simulate(DT,true,false,false,0,0)
	check(g.driver.speed>0 and g.driver.position.z<back_at.z and g.hud.dash.gear=="D1","W resumes forward motion in D1")
	for i in 100:
		g.simulate(DT,false,false,true,0,0)
	check(is_zero_approx(g.driver.speed) and not g.driver.reversing and g.driver.hard_braking,"Space always holds at zero")
	press_key(KEY_G)
	g._unhandled_input(pad)
	g.simulate(DT,false,false,false,0,0)
	check(g.driver.speed==0 and g.driver.gear==1,"no manual gear input is needed")
	g.simulate(DT,false,true,false,0,0)
	check(g.driver.speed<0,"a fresh backward input at rest works immediately")
	for i in 27:
		g.simulate(DT,false,true,false,1,0)
	check(g.driver.rotation.y>0 and g.driver.velocity.z>0,"right steering changes yaw in the opposite direction when backing")
	for i in 60:
		g.simulate(DT,false,false,false,0,0)
	check(g.driver.speed==0 and g.hud.dash.gear=="D1" and not g.driver.reverse_lamps[0].material_override.emission_enabled,"releasing reverse rolls to rest and clears the lamps")
	g.toggle_pause()
	var stamp:=g.elapsed
	g._physics_process(DT)
	check(g.elapsed==stamp,"pause freezes motion")
	g.toggle_pause()
	await start(g.Route.INDEX)
	var origin:=g.driver.position
	g.change_view(1)
	g.driver.analog_brake=.55
	for i in 65:
		g.simulate(DT,false,true,false,0,0)
		await physics_frame
	check(g.driver.speed<0 and g.driver.position.z>origin.z and g.hud.speed_label.text.begins_with("R"),"analog LT reverses in a course with an external camera")
	for i in 28: g.simulate(DT,true,false,false,0,0)
	g.recorder.apply(g,.88,true)
	check(g.driver.reversing and g.driver.reverse_lamps[0].material_override.emission_enabled,"rewind restores reverse speed and lights")
	await start(0)
	var obstacle:=g.add_car(g.driver.position+Vector3.BACK*6,Vector3.FORWARD,0.0,2,&"rear")
	await physics_frame
	for i in 140:
		if g.state!=Game.State.DRIVING: break
		g.simulate(DT,false,true,false,0,0)
		await physics_frame
	check(g.state==Game.State.CRASHED and g.driver.position.distance_to(obstacle.position)<4.3,"backing into another vehicle registers a collision")
	await controls_and_speed_checks()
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
	press_key(KEY_T)
	check(g.state==Game.State.CRASHED and not g.recorder.can_resume,"short drive results offer replay and retry")
	press_key(KEY_ENTER)
	check(g.state==Game.State.DRIVING and g.stage==3 and g.driver.short_drive,"Enter retries the same short drive")
	g.sound.shutdown()
	g.free()
	quit(1 if failed else 0)
