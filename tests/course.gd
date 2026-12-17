extends "res://tests/controls.gd"

func run() -> void:
	g=load("res://main.tscn").instantiate()
	g.profile.persist=false
	root.add_child(g)
	g.set_physics_process(false)
	press_key(KEY_2)
	press_key(KEY_N)
	check(g.course!=null and not g.driver.short_drive,"N enters the continuous course")
	press_key(KEY_N)
	check(g.stage==1 and g.driver.short_drive,"N returns to the selected short drive")
	press_key(KEY_N)
	press_key(KEY_TAB)
	check(g.course!=null,"Tab leaves course selection unchanged")
	press_key(KEY_ENTER)
	await physics_frame
	var route:=g.course.route
	print("Route ",route.length," m, junctions ",route.marks)
	check(route.length>4250 and route.length<4350,"4.3 km from the apartment gate to the station")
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
	press_key(KEY_R)
	await physics_frame
	route=g.course.route
	check(g.course.distance==0 and g.course.violations==0,"restart clears progress")
	var crossing:=route.lights[0]-g.course.STOP
	g.driver.transform=route.frame(crossing-2.2)
	g.course.distance=crossing-2.2
	g.elapsed=24.0
	g.driver.speed=26
	g.simulate(DT,true,false,false,0,0)
	check(g.course.violations==1 and g.driver.speed>26 and g.state==Game.State.DRIVING,"a red signal records the crossing without capping acceleration")
	press_key(KEY_R)
	await physics_frame
	var junction:=route.lights[0]-2.1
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
	press_key(KEY_R)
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
	press_key(KEY_R)
	await physics_frame
	route=g.course.route
	g.driver.transform=route.frame(route.length-2)
	g.course.distance=route.length-2
	g.course.passed=7
	g.driver.speed=3
	g.simulate(DT,false,false,false,0,0)
	check(g.state==Game.State.DRIVING,"rolling into the pickup bay does not finish the course")
	g.driver.transform=route.frame(route.length+5.2)
	g.driver.speed=0
	g.simulate(DT,false,false,false,0,0)
	check(g.state==Game.State.CRASHED and g.report.title=="도착 구역 통과","passing the station apron still ends the drive")
	press_key(KEY_R)
	await physics_frame
	route=g.course.route
	g.driver.transform=route.frame(route.length+3.5)
	g.course.distance=route.length
	g.course.passed=7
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
		if item.text=="단편 모드": back=item
	check(back!=null,"course result offers a direct return to short drives")
	if back:
		back.pressed.emit()
		check(g.course==null and g.stage==1,"course result returns to selected short drive")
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
	for i in 42000:
		if g.state!=Game.State.DRIVING: break
		var s:=g.course.distance
		var v:=g.driver.speed
		var goal:=13.3
		if s<r.marks[1]+12: goal=6
		for turn in [0,1,2,3,6]:
			if r.marks[turn]-s<46 and r.marks[turn]-s>-13:
				goal=minf(goal,3.7 if turn==0 else 4.45)
		for k in r.lights.size():
			var gap: float=r.lights[k]-g.course.STOP-s-4
			if gap<-.5: continue
			if r.phase(k,g.elapsed)!=0:
				goal=minf(goal,sqrt(maxf(gap,0)*5.0))
			break
		for n in 5:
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
		longest=maxi(longest,g.recorder.frames.size())
		if g.course.passed!=previous or i%3000==0:
			print("drive t=",snappedf(g.elapsed,.1)," s=",s," v=",v," turns=",g.course.passed," deviation=",max_error)
			previous=g.course.passed
		await physics_frame
	print("finish ",g.state," ",g.course.distance," ",g.report," ",g.driver.position)
	check(g.state==Game.State.CLEAR and g.course.passed==7,"continuous pedal and steering run reaches the station and stops")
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
	var lock:=deg_to_rad(32.0)/(1.0+.013*g.driver.speed*g.driver.speed)
	var ratio:=clampf(atan(2.51*k)/lock,-1,1)
	return signf(ratio)*(sqrt(.62*.62+4*.38*absf(ratio))-.62)/.76
