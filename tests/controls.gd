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
	old.set_value("score","course",{g.Route.INDEX:92})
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
