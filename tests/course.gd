extends "res://tests/controls.gd"

func check_menu(course: bool) -> void:
	var tabs:=g.hud.menu_tabs
	var current:=int(course)
	var name:="일반 코스" if course else "단편 모드"
	var target:="단편 모드로 이동" if course else "일반 코스로 이동"
	check(tabs.size()==2 and tabs[current].disabled and tabs[current].text.contains("현재")
		and tabs[current].text.contains(name) and not tabs[1-current].disabled
		and tabs[1-current].text.contains(target),"current section and destination are distinct in "+name)
	var headings:=""
	for item in g.hud.root.find_children("*","Label",true,false):
		if item.is_visible_in_tree(): headings+=item.text+"\n"
	check(headings.contains("사각지대")!=course and headings.contains("코스 선택")==course,
		"section-specific heading in "+name)

func run() -> void:
	g=load("res://main.tscn").instantiate()
	g.profile.persist=false
	root.add_child(g)
	g.set_physics_process(false)
	press_key(KEY_2)
	check_menu(false)
	press_key(KEY_N)
	check(g.course!=null and not g.driver.short_drive,"N enters the continuous course")
	check_menu(true)
	var station:=g.course
	for key in [KEY_1,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_PAGEUP,KEY_PAGEDOWN]:
		press_key(key)
	check(g.course==station and g.stage==g.Route.INDEX,"changing the drive mode keeps the same course preview")
	var pad:=InputEventJoypadButton.new()
	pad.pressed=true
	for direction in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_B]:
		pad.button_index=direction
		g._unhandled_input(pad)
	check(g.course==station,"gamepad mode selection keeps the same station preview")
	g.show_menu(99)
	g.begin(99)
	check(g.course==station and g.state==Game.State.MENU,"invalid course index cannot open or start a drive")
	press_key(KEY_N)
	check(g.stage==1 and g.driver.short_drive,"N returns to the selected short drive")
	press_key(KEY_N)
	press_key(KEY_TAB)
	check(g.course!=null,"Tab leaves course selection unchanged")
	press_key(KEY_ENTER)
	await physics_frame
	var route:=g.course.route
	print("Route ",route.length," m, junctions ",route.marks)
	check(route.length>4390 and route.length<4440,"4.4 km from the apartment gate to the station")
	check(g.sound.station_course and route.lights.has(route.marks[0]) and route.stop_line(route.marks[0])>7,"gate left signal has a reachable stop line")
	check(route.lights.size()==21 and route.lights.has(route.fork) and route.lights.has(route.school) and route.lights.has(2076.0),"signals include the pedestrian crossing before the bus platform, the slip road and school")
	var previous:=-1.0
	var valid:=true
	for cue in route.prompts:
		valid=valid and cue[0]>previous and cue[0]<route.length and g.sound.GUIDANCE.has(cue[1])
		previous=cue[0]
	check(valid and route.prompts.size()==10 and g.sound.GUIDANCE.size()==18,"ordered navigation events all have synthesized cues")
	check(route.outer(323)>5 and route.outer(640)<2.3 and route.bus_lane(518),"the work lane tapers before the pedestrian bridge")
	check(route.at(1276).y>3.1 and route.at(route.bridge).y<.1,"terrain follows the approach to the overpass")
	check(route.instruction(route.fork-86)[3]==route.fork and route.instruction(route.school-65)[1]=="직진","screen guidance distinguishes both straight crossings")
	var city:=route as Game.Route
	var hints_clean:=true
	for d in range(0,int(route.length),5):
		var words:=city.lane_hint(d)+str(city.instruction(d))
		for word in ["작업","주의","공사","합류","차단기","단속"]:
			if words.contains(word): hints_clean=false
	check(hints_clean and not g.sound.GUIDANCE.has("work") and not g.sound.GUIDANCE.has("merging"),"navigation cannot reveal road events")
	check(not city.lights.has(city.marks[4]) and city.lights.has(3835.0) and city.lights.has(3160.0) and not city.lights.has(city.marks[5]+7),"surface junction signals match the approach, the garage and the unsignalled station bypass")
	check(city.instruction(city.bridge-70)[2]=="↑" and city.lane_hint(city.bridge-70)=="우측 차로에서 직진" and city.lane_hint(city.bridge-5)=="파란색 유도선","keep the through lane before following the blue line under the flyover")
	check(city.split_at(city.flyover_signal-16)<0 and city.island(city.bridge-20)>city.bridge-25 and city.lanes(3100)==2,"two lanes stay open to the flyover crossing before the right fork")
	check(city.marks[4]==city.SURFACE and city.instruction(2550)[3]==city.SURFACE and city.instruction(2586)[3]==city.fork and city.prompts[6][0]==city.SURFACE-182,"the spoken cue, HUD and divided roadway use the same decision point")
	check(city.lanes(3435)==1 and city.lanes(3515)==2 and city.lanes(3881)==3 and city.lanes(4012)==2,"station branch, school approach and car park pocket lane counts")
	check(city.cue_distance(4,22)<city.cue_distance(4,6) and city.cue_distance(3,22)==route.marks[2]-300,"approach lead varies, exact distance cues stay fixed")
	check(city.split_at(city.bridge-33)>0 and city.has_wall(city.bridge+8) and city.lanes(city.bridge)==2,"right slip road opens before two marked bridge lanes")
	# Beside the interchange the same fixture drives the mesh and collision,
	# with measured breaks rather than the repeating roadside fence.
	for s in [4188,4304,4315,4334]:
		var p:=city.spot(s,city.median(s))
		var metal:=city.bus_fixtures.any(func(piece):
			if piece.kind!=city.BusEdge.STATION_RAIL or piece.side!=0: return false
			var offset: Vector3=piece.axis.affine_inverse()*p
			return absf(offset.z)<=piece.size.z*.5 and absf(offset.x)<.1)
		check(not city.center_rail(s) and metal==(s in [4304,4334]),"station median follows the rail and access gaps at %d m"%s)
	var exit_car
	var truck
	for vehicle in g.course.vehicles:
		if vehicle.lane==&"exit": exit_car=vehicle
		if vehicle.lane==&"local" and vehicle.kind==&"flatbed": truck=vehicle
	check(exit_car and g.course.indicator(exit_car,city.bridge-83)==1 and g.course.track(exit_car,city.bridge-29)>2.5 and g.course.track(exit_car,city.island(city.bridge-20))>5.5,"lead SUV signals and takes the branch outside the through lane")
	check(truck and g.course.indicator(truck,city.school+232)==-1 and g.course.indicator(truck,city.length-250)==1 and g.course.track(truck,4198.5)>11,"station truck merges then clears the through lane")
	check(city.driving_edge(city.fork-30)>5 and city.driving_edge(city.fork-10)<2.2,"slip lane is drivable up to the splitter island")
	var old:=g.course.snapshot()
	g.course.distance=205
	g.course.advance_guidance(g)
	var played: int=g.course.prompt_index
	g.course.distance=160
	g.course.advance_guidance(g)
	check(played==3 and g.course.prompt_index==played,"backing up does not chatter navigation instructions")
	g.course.restore_state(old)
	check(g.course.prompt_index==0,"rewind restores the audio cue cursor")
	check(g.driver.speed==0 and g.hud.cue.visible and g.hud.guide.visible,"start parked with navigation and controls")
	check(g.hud.objective_label.text.contains("좌회전"),"leave the gate by turning left")
	press_key(KEY_ESCAPE)
	press_key(KEY_ESCAPE)
	check(g.hud.cue.visible and g.state==Game.State.DRIVING,"resume preserves navigation")
	press_key(KEY_M)
	g.update_hud()
	check(g.hud.map_panel.visible and g.hud.minimap.route==route,"course overview follows the current course")
	for i in 3:
		press_key(KEY_C)
		check(g.hud.cue.visible and g.driver.active_view==(i+1)%3,"course camera %d"%i)
	for i in 330:
		g.simulate(DT,true,false,false,0,0)
		await physics_frame
	check(g.state==Game.State.CRASHED and g.recorder.can_resume,"driving straight past the gate leaves the route and allows rewind")
	if g.state==Game.State.CRASHED:
		press_key(KEY_P)
		g.seek_replay(.5)
		press_key(KEY_T)
		check(g.state==Game.State.DRIVING and g.course.distance<16 and g.course.passed==0,"rewind restores guidance and player progress")
		var lead:=g.course.vehicles[0]
		check(lead.position.distance_to(route.at(g.course.offsets[0]))<.05 and g.course.offsets[0]<250,"rewind restores traffic to its recorded route distance")
	hold_restart()
	await physics_frame
	route=g.course.route
	check(g.course.distance==0 and g.course.violations==0,"restart clears progress")
	g.driver.transform=route.frame(156)
	g.elapsed=26.0
	g.simulate(DT,false,false,true,0,0)
	await physics_frame
	var stored_time: float=g.elapsed
	g.driver.transform=route.frame(458)
	g.elapsed+=21.0
	g.simulate(DT,false,false,true,0,0)
	press_key(KEY_ESCAPE)
	var practice: Button
	for item in g.hud.pause_layer.find_children("*","Button",true,false):
		if item.text=="동탄중앙로": practice=item
	check(practice and g.recorder.practice_frames.size()==2,"pause offers each visited approach beyond the replay window")
	if practice: practice.pressed.emit()
	check(g.state==Game.State.DRIVING and absf(g.course.distance-156)<.1 and g.elapsed==stored_time and g.recorder.frames.size()==1,"revisit restores the checkpoint with a fresh continuous replay")
	hold_restart()
	await physics_frame
	check(g.recorder.practice_frames.is_empty() and g.course.distance==0,"holding Backspace performs a full restart")
	route=g.course.route
	var crossing:=route.stop_line(368.0)
	g.driver.transform=route.frame(crossing-2.2)
	g.course.distance=crossing-2.2
	g.elapsed=24.0
	g.driver.speed=26
	g.simulate(DT,true,false,false,0,0)
	check(g.course.violations==1 and g.driver.speed>26 and g.state==Game.State.DRIVING,"a red signal records the crossing without capping acceleration")
	hold_restart()
	await physics_frame
	var junction:=crossing+g.course.STOP-2.1
	g.driver.transform=route.frame(junction)
	g.course.distance=junction
	g.elapsed=28.44
	var cross_car=g.course.crossing[0]
	var side_shake:=false
	for i in 252:
		g.simulate(DT,false,false,true,0,0)
		if absf(g.driver.camera.h_offset)>.0001: side_shake=true
		await physics_frame
	check(side_shake and g.state==Game.State.DRIVING and cross_car.visible and cross_car.braking and cross_car.position.distance_to(g.driver.position)>2.9,"cross traffic waits at the player's side even after the scheduled crossing interval")
	var blocked_at: Vector3=cross_car.position
	for i in 125:
		g.simulate(DT,true,false,false,0,0)
		await physics_frame
	check(g.state==Game.State.DRIVING and cross_car.visible and not cross_car.braking and cross_car.position.distance_to(blocked_at)>2,"cross traffic continues from the point of contact when the player drives away")
	hold_restart()
	await physics_frame
	var wall:=route.marks[5]-36
	g.driver.transform=route.frame(wall)
	g.course.distance=wall
	g.driver.speed=6
	var contact_at:=-1.0
	g.change_view(1)
	for i in 60:
		g.simulate(DT,false,false,false,1,0)
		if contact_at<0 and absf(g.driver.camera.h_offset)+absf(g.driver.camera.v_offset)>0:
			contact_at=g.course.distance
		await physics_frame
	check(contact_at>=wall and g.state==Game.State.DRIVING and g.driver.active_view==1 and g.report.is_empty(),"a wall scrape shakes the selected camera without a report")
	check(g.driver.speed>0 and g.course.distance>contact_at+.8 and (g.driver.position-route.at(g.course.distance)).dot(route.right(g.course.distance))<1.3,"glancing contact slides along the solid retaining wall")
	for i in 24:
		g.simulate(DT,true,false,false,-1,0)
		await physics_frame
	check(g.state==Game.State.DRIVING and g.course.distance>contact_at+2 and g.driver.camera.h_offset==0 and g.driver.camera.v_offset==0,"steering away continues the drive and the shake settles")
	g.change_view(0)
	hold_restart()
	await physics_frame
	route=g.course.route
	g.driver.transform=route.frame(route.length-2)
	g.course.distance=route.length-2
	g.course.passed=route.marks.size()-1
	g.driver.speed=3
	g.simulate(DT,false,false,false,0,0)
	check(g.state==Game.State.DRIVING,"rolling into the pickup bay does not finish the course")
	g.driver.transform=route.frame(route.length+5.2)
	g.driver.speed=0
	g.simulate(DT,false,false,false,0,0)
	check(g.state==Game.State.CRASHED and g.report.title=="도착 구역 통과","passing the station apron still ends the drive")
	hold_restart()
	await physics_frame
	route=g.course.route
	g.driver.transform=route.frame(route.length+3.5)
	g.course.distance=route.length
	g.course.passed=route.marks.size()-1
	for i in 68:
		g.simulate(DT,false,true,false,0,0)
		await physics_frame
	check(g.state==Game.State.DRIVING and g.driver.reversing and (g.driver.position-route.at(route.length)).dot(route.forward(route.length))<2.6,"reverse into the bay without completing while moving")
	for i in 32:
		g.simulate(DT,false,false,true,0,0)
		await physics_frame
	check(g.state==Game.State.CLEAR,"stopping after reversing into the bay completes the course")
	var back: Button
	for item in g.hud.root.find_children("*","Button",true,false):
		if item.text=="단편 모드로 이동": back=item
	check(back!=null,"course result offers a direct return to short drives")
	if back:
		back.pressed.emit()
		check(g.course==null and g.stage==1 and not g.sound.station_course,"course result returns to selected short drive and its original audio")
	g.begin(g.Route.INDEX)
	await physics_frame
	await drive()
	g.sound.shutdown()
	quit(1 if failed else 0)

func drive() -> void:
	var r:=g.course.route
	var longest:=0
	var peak:=0.0
	var previous:=0
	var max_error:=0.0
	var max_pitch:=0.0
	var final_prompt:=0
	for i in 42000:
		if g.state!=Game.State.DRIVING: break
		var s:=g.course.distance
		var v:=g.driver.speed
		var goal:=13.3
		if s>r.length-160: goal=7.4
		if s<r.marks[1]+12: goal=6
		for turn in [0,1,2,3,6]:
			if r.marks[turn]-s<46 and r.marks[turn]-s>-13:
				goal=minf(goal,3.7 if turn==0 else 4.45)
		for k in r.lights.size():
			var gap: float=r.stop_line(r.lights[k])-s-4
			# Signal indices preserve independent cycles, not route order.
			if gap>=-.5 and gap<=60 and r.phase(k,g.elapsed)!=0:
				goal=minf(goal,sqrt(maxf(gap,0)*5.0))
		for n in g.course.vehicles.size():
			var other:=g.course.vehicles[n]
			if not other.visible or other.lane==&"opposite": continue
			if absf((other.position-r.at(g.course.offsets[n])).dot(r.right(g.course.offsets[n])))>2.1: continue
			var gap: float=g.course.offsets[n]-s
			if gap>0 and gap<48:
				goal=minf(goal,sqrt(maxf(gap-11,0)*4.5))
		goal=minf(goal,sqrt(maxf(r.length-s-1.2,0)*4))
		var accel:=v<goal-.08
		var brake:=v>goal+.25 or goal<.6
		if s>r.length-3.9: brake=true
		g.simulate(DT,accel,brake and v>0,false,steer(r.curve),0)
		max_error=maxf(max_error,g.driver.position.distance_to(r.at(g.course.distance)))
		peak=maxf(peak,v)
		max_pitch=maxf(max_pitch,absf(g.driver.slope_pitch))
		final_prompt=g.course.prompt_index
		longest=maxi(longest,g.recorder.frames.size())
		if g.course.passed!=previous or i%3000==0:
			print("drive t=",snappedf(g.elapsed,.1)," s=",s," v=",v," turns=",g.course.passed," deviation=",max_error)
			previous=g.course.passed
		await physics_frame
	print("finish ",g.state," ",g.course.distance," ",g.report," ",g.driver.position)
	check(g.state==Game.State.CLEAR and g.course.passed==7,"continuous pedal and steering run reaches the station and stops")
	check(g.recorder.practice_frames.size()==5,"all five practice approaches captured on the complete run")
	check(max_pitch>.03 and final_prompt==r.prompts.size(),"hill physics and final parking guidance are reached")
	check(g.course.violations==0,"safe run obeys the traffic lights")
	check(max_error<1.75 and peak>12,"the lane can be driven within the road edges")
	check(longest<165,"the eight second recorder stays bounded for an entire trip")
	if g.state==Game.State.CLEAR:
		check(g.profile.best(g.Route.INDEX)>=0 and g.profile.best(1)<0,"course grading is separate from short drives")
		g.primary()
		check(g.course!=null and g.state==Game.State.MENU,"finish leads back to the course menu")
		press_key(KEY_N)
		check(g.course==null and g.stage==1 and g.driver.short_drive,"short drive settings survive the whole trip")

func steer(path: Curve3D) -> float:
	var p:=g.driver.position
	p.y=0
	var target:=path.sample_baked(minf(path.get_closest_offset(p)+3.55,path.get_baked_length()))
	var diff:=target-p
	var lateral:=diff.dot(Vector3.RIGHT.rotated(Vector3.UP,g.driver.rotation.y))
	var k:=2.0*lateral/maxf(diff.length_squared(),.1)
	var lock:=g.driver.steering_lock(absf(g.driver.speed))
	var ratio:=clampf(atan(g.driver.WHEELBASE*k)/lock,-1,1)
	return signf(ratio)*(sqrt(.62*.62+4*.38*absf(ratio))-.62)/.76
