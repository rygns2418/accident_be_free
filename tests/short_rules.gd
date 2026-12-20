extends "res://tests/controls.gd"

func missed(what: String) -> bool:
	return g.state==Game.State.CRASHED and g.report.get("title","").begins_with("FAIL") and g.report.get("move_failure","").contains(what)

func hold(ticks: int,glance:=0.0) -> void:
	for i in ticks:
		g.simulate(DT,false,false,true,0,glance)

# Start just before the paint to isolate the signal decision from the
# moving traffic, parked cars and pedestrian encounters in drive_smoke.
func cross_line(stage: int,at: Vector3,side: int,indicator: int,east:=false) -> void:
	await start(stage)
	if east:
		g.short_rules.turn_side=1
		g.elapsed=12.0
		g.crossing.entered=true
		g.crossing.stopped=true
		g.crossing.cleared=true
	g.driver.position=at
	g.driver.rotation.y=(-PI/2 if east else 0.0)-side*deg_to_rad(16)
	g.driver.speed=4.0
	if indicator==2: press_key(KEY_F)
	elif indicator: press_key(KEY_X if indicator==1 else KEY_Z)
	for i in 8: g.simulate(DT,false,false,false,0,0)

func check_lines() -> void:
	for side in [-1,1]:
		for indicator in [0,side,-side,2]:
			await cross_line(1,Vector3(side*2.06,0,107),side,indicator)
			var expected:="우측" if side>0 else "좌측"
			check((g.state==Game.State.DRIVING and g.short_rules.last_crossing>0) if indicator==side else missed(expected+" 방향지시등"),
				"02 divider %d with indicator %d"%[side,indicator])
	await cross_line(3,Vector3(3.58,0,132),1,0)
	check(missed("우측 방향지시등"),"04 changing into the parking lane requires an indicator")
	await cross_line(3,Vector3(3.72,0,132),-1,0)
	check(missed("좌측 방향지시등"),"04 moving back left is a separate manoeuvre")
	await cross_line(4,Vector3(.07,0,104),-1,0)
	check(missed("좌측 방향지시등"),"05 entering the opposing lane without signalling fails")
	await cross_line(7,Vector3(-1.68,0,60),-1,0)
	check(missed("좌측 방향지시등"),"06 entering the left queue fails for the missing left signal")
	for side in [-1,1]:
		await cross_line(7,Vector3(19,0,-9.25-.07*side),side,0,true)
		check(missed("좌측" if side<0 else "우측"),"06 after turning, the exit divider uses the new road direction %d"%side)

func check_turns() -> void:
	for test: String in ["none","wrong","brief","late","expired","good","no indicator"]:
		await start(0)
		g.driver.position.z=10
		if test!="no indicator": press_key(KEY_Z)
		match test:
			"wrong": hold(25,1)
			"brief": hold(5,-1)
			"expired","good","no indicator": hold(25,-1)
		hold(260 if test=="expired" else 20)
		g.driver.speed=3
		for i in 65:
			var late:=test=="late" and g.driver.rotation.y>deg_to_rad(6)
			g.simulate(DT,g.driver.speed<3,false,false,-1,-1 if late else 0)
			if g.state!=Game.State.DRIVING or g.short_rules.turn_side: break
		if test=="good":
			check(g.state==Game.State.DRIVING and g.short_rules.turn_side==-1 and not g.short_rules.side_checked(-1),
				"01 left turn accepts Z and Q, then consumes the check")
			# A left turn cannot authorize a later turn to the right.
			g.driver.rotation.y=-deg_to_rad(16)
			g.simulate(DT,true,false,false,1,0)
			check(missed("우측 방향지시등"),"01 a changed turn direction is evaluated again")
		else:
			check(missed("좌측 방향지시등" if test=="no indicator" else "좌측 미확인"),
				"01 left turn rejects "+test)
			if test=="late": check(g.recorder.checked_left,"01 looking only mid-turn still records the late input")
	press_key(KEY_R)
	await physics_frame
	check(g.short_rules.turn_side==0 and not g.short_rules.side_checked(-1) and g.driver.turn_signal==0
		and g.report.is_empty(),"retry clears turn, view and signal")
	g.driver.position.z=10
	for i in 36: g.simulate(DT,false,false,true,1,0)
	check(g.state==Game.State.DRIVING and g.short_rules.turn_side==0,"stationary steering is not a turn")
	for i in 20: g.simulate(DT,false,true,false,1,0)
	check(g.driver.reversing and g.state==Game.State.DRIVING,"backing out does not count as a new turn")

func check_hud() -> void:
	await start(1)
	press_key(KEY_X)
	for i in 23:
		g.simulate(DT,false,false,false,0,1)
		await physics_frame
	check(g.hud.glance_labels[1].visible and g.hud.glance_labels[1].text.contains("우측 확인")
		and not g.hud.glance_labels[0].visible and not g.hud.start_banner.visible,"the view status replaces the driving tip without overlap")
	var width:=g.hud.glance_bars[1].size.x
	for i in 30:
		g.simulate(DT,false,false,false,0,0)
		await physics_frame
	var left:=g.short_rules.right_check
	check(g.hud.glance_bars[1].size.x<width and left>0,"the glance bar counts down")
	press_key(KEY_ESCAPE)
	g._physics_process(DT)
	press_key(KEY_ESCAPE)
	check(g.short_rules.right_check==left,"pause preserves remaining time")
	g.driver.position.x=2.06
	g.driver.rotation.y=-deg_to_rad(16)
	g.driver.speed=4.0
	for i in 8: g.simulate(DT,false,false,false,0,0)
	check(g.state==Game.State.DRIVING and not g.short_rules.side_checked(1)
		and g.hud.glance_labels[1].text.contains("깜빡이"),"lane change consumes the check and preserves an active indicator")

func check_right_prompts() -> void:
	await start(0)
	g.crossing_car.position.x=Game.ALLEY_CLEAR_X+1
	press_key(KEY_X)
	hold(1)
	check(g.hud.hint_label.text.contains("Q") and g.hud.hint_label.text.contains("E"),
		"right turn asks for both checks after indicating")
	hold(22,1)
	check(g.hud.hint_label.text.contains("Q") and g.hud.hint_label.text.contains("왼쪽"),
		"looking right leaves a prompt for the left approach")
	hold(24,-1)
	check(g.hud.glance_labels[0].visible and g.hud.glance_labels[1].visible and g.hud.hint_label.text.contains("전방"),
		"both checks visible before returning attention to the road")
	hold(225)
	check(g.short_rules.side_checked(-1) and not g.short_rules.side_checked(1) and g.hud.hint_label.text.contains("E"),
		"the earlier right check expires independently of the later left check")

func check_road_geometry() -> void:
	await start(2)
	check(not g.street.turn_entry and g.street.lane_dividers.is_empty() and g.street.merge_path!=null,
		"03 a continuous uphill lane ends at a yield, with no divider or junction turn")
	check(not g.driver.panel.is_turn and g.driver.panel.nav_hint=="양보선까지" and g.driver.panel.km>35,
		"03 the instrument cue measures along the rising lane to the yield line")
	press_key(KEY_X)
	hold(30,1)
	check(g.hud.glance_labels.is_empty() and not g.hud.hint_label.text.contains("깜빡이")
		and not g.hud.hint_label.text.contains("Q"),"03 optional controls do not start a turn prompt or expiry timer")
	# Direction comes from each physical divider, even when the whole
	# road is rotated. Its projection beyond either end is not a line.
	var line:=Game.Street.RoadSpan.new(Vector2(2,2),Vector2(6,-2))
	var a:=Vector3(3,0,-1)
	var b:=Vector3(5,0,1)
	check(line.crossing_side(a,b)==1 and line.crossing_side(b,a)==-1,
		"diagonal divider crossings use the direction of travel")
	check(line.crossing_side(a+line.forward*8,b+line.forward*8)==0 and line.crossing_side(a,a+line.forward)==0,
		"following a lane and passing a divider tip are not lane changes")

func run() -> void:
	g=load("res://main.tscn").instantiate()
	g.profile.persist=false
	root.add_child(g)
	g.set_physics_process(false)
	g.profile.values.auto_replay=true
	await check_lines()
	await check_turns()
	await check_hud()
	await check_right_prompts()
	await check_road_geometry()
	g.sound.shutdown()
	g.free()
	quit(1 if failed else 0)
