extends "res://tests/controls.gd"

func run() -> void:
	g=load("res://main.tscn").instantiate()
	g.profile.persist=false
	root.add_child(g)
	g.set_physics_process(false)
	press_key(KEY_4)
	press_key(KEY_N)
	check(g.stage==g.Route.INDEX,"the original course stays first")
	press_key(KEY_RIGHT)
	check(g.stage==g.TestRoute.INDEX and g.state==Game.State.MENU,"second course selectable by arrow")
	press_key(KEY_N)
	check(g.stage==3 and not g.course,"the course switch keeps the previous short drive")
	press_key(KEY_N)
	press_key(KEY_2)
	press_key(KEY_ENTER)
	await physics_frame
	var r:=g.course.route
	check(r.length>4790 and r.length<4820 and r.marks.size()==11,"only the recorded sections are joined")
	var continuous:=true
	for s in range(1,int(r.length)):
		if r.forward(s-1).dot(r.forward(s))<.995: continuous=false
	check(continuous,"no reversed or kinked sections at the joins")
	check(g.driver.speed==0 and g.hud.guide.visible and not g.driver.short_drive,"starts at rest with the normal course pedals")
	check(g.course.violations==0 and g.hud.objective_label.text.contains("출발 신호"),"original signal and guide")
	press_key(KEY_M)
	g.update_hud()
	check(g.hud.map_panel.visible and g.hud.minimap.route==r,"route overlay uses the recorded shape")
	press_key(KEY_M)
	var lead:=g.traffic[0]
	check(lead.braking and r.phase(0,0)==2 and lead.speed==0,"lead SUV starts with the brakes lit")
	for i in 60*15: g.simulate(DT,false,false,false,0,0)
	check(lead.speed==0 and g.traffic[1].speed>1 and r.phase(0,g.elapsed)==0,"left traffic pulls away before SUV")
	for i in 120: g.simulate(DT,false,false,false,0,0)
	check(lead.speed>0 and not lead.braking,"SUV releases after green")
	press_key(KEY_R)
	await physics_frame
	var jolts:=0
	var shaking:=false
	g.profile.values.auto_replay=true
	for i in 180:
		g.simulate(DT,true,false,false,0,0)
		var moving:=absf(g.driver.camera.v_offset)+absf(g.driver.camera.h_offset)>0
		if moving and not shaking: jolts+=1
		shaking=moving
		await physics_frame
	check(g.state==Game.State.DRIVING and g.report.is_empty() and not g.recorder.active and g.driver.active_view==0,"hitting the stopped SUV stays in the cockpit with no report or automatic replay")
	check(jolts==1 and not shaking and g.driver.impact_pad==-1,"holding against the SUV gives one brief screen shake")
	check(g.elapsed>2.99 and g.recorder.span>2.9 and g.course.distance>3 and g.course.distance<3.3,"the clock and recorder keep running and the car cannot pass through the SUV")
	var at_contact:=g.course.distance
	for i in 60:
		g.simulate(DT,false,true,false,0,0)
		await physics_frame
	check(g.driver.reversing and g.course.distance<at_contact-.5,"the driver can immediately back away from the queue")
	for i in 100:
		g.simulate(DT,true,false,false,0,0)
		if g.driver.shake_left>0: break
		await physics_frame
	check(g.driver.shake_left>0 and g.state==Game.State.DRIVING,"a separate second contact produces a new shake")
	g.elapsed=16.4
	for i in 120:
		g.simulate(DT,true,false,false,0,0)
		await physics_frame
	check(g.state==Game.State.DRIVING and g.driver.speed>3 and g.course.distance>at_contact+3 and g.traffic[0].position.distance_to(g.driver.position)>4,"the same throttle follows the SUV as soon as it pulls away")
	press_key(KEY_R)
	await physics_frame
	g.change_view(2)
	var rear=g.traffic[3]
	rear.release=0
	rear.track=0
	rear.speed=11
	g.course.offsets[3]=-4.35
	rear.transform=g.course.route.frame(-4.35)
	var opposite:=g.traffic.find_custom(func(car): return car.visible and car.lane==&"opposite")
	var start_s:=g.course.offsets[opposite]
	var rear_shake:=false
	for i in 60:
		g.simulate(DT,false,false,true,0,0)
		if absf(g.driver.camera.v_offset)+absf(g.driver.camera.h_offset)>0: rear_shake=true
		await physics_frame
	check(rear_shake and g.state==Game.State.DRIVING and g.driver.active_view==2,"traffic hitting a stopped player only shakes the overhead camera")
	check(g.course.offsets[3]<-4 and rear.position.distance_to(g.driver.position)>4 and g.course.offsets[opposite]<start_s-13,"blocked traffic remains outside the player while other vehicles advance")
	g.change_view(0)
	g.profile.values.auto_replay=false
	for i in 12: g.simulate(DT,false,false,true,0,0)
	g.driver.position.x+=8
	g.simulate(DT,false,false,false,0,0)
	check(g.state==Game.State.CRASHED and g.recorder.can_resume,"actually leaving the route still supports rewind")
	if g.state==Game.State.CRASHED:
		press_key(KEY_P)
		g.seek_replay(.2)
		press_key(KEY_T)
		check(g.state==Game.State.DRIVING and g.course.distance<2 and g.traffic[0].braking,"rewind restores position and queue")
	press_key(KEY_R)
	await physics_frame
	g.driver.transform=g.course.route.frame(1022)
	g.course.distance=1022
	g.driver.speed=26
	g.simulate(DT,true,false,false,0,0)
	check(g.driver.speed>26,"posted speed does not constrain acceleration")
	press_key(KEY_R)
	await physics_frame
	await drive()
	g.sound.shutdown()
	g.free()
	quit(1 if failed else 0)

func drive() -> void:
	var route:=g.course.route
	var previous:=-1
	var peak:=0.0
	var max_error:=0.0
	var shift:=false
	var truck:=false
	var sedan:=false
	for i in 42000:
		if g.state!=Game.State.DRIVING: break
		var s:=g.course.distance
		var v:=g.driver.speed
		var target:=19.8
		if s<150: target=11.0
		elif s>4250: target=clampf((4390-s)*.095,5.2,16.0)
		if g.elapsed<18.0: target=0
		for k in g.traffic.size():
			var car:=g.traffic[k]
			if not car.visible or car.lane==&"opposite": continue
			var gap:=g.course.offsets[k]-s
			if gap<=0 or gap>78: continue
			var lateral:=absf((car.position-route.guidance(s+gap)).dot(route.right(s+gap)))
			if lateral<2.24:
				target=minf(target,maxf(0,car.speed+(gap-9-v*.86)*.69))
			if car.lane==&"canvas" and lateral<2.3: truck=true
			if car.lane==&"merge" and lateral<2.3: sedan=true
			if car.lane==&"lead" and lateral>2.65 and s>2650: shift=true
		var p:=g.driver.position
		var diff:=route.guidance(s+maxf(4.15,v*.67))-p
		var bend:=2*diff.dot(g.driver.basis.x)/diff.length_squared()
		var lock:=deg_to_rad(32.0)/(1.0+.013*v*v)
		var ratio:=clampf(atan(2.51*bend)/lock,-1,1)
		var steering:=signf(ratio)*(sqrt(.62*.62+4*.38*absf(ratio))-.62)/.76
		g.simulate(DT,v<target-.06,v>target+.24 or (target<.5 and v>0),false,steering,0)
		peak=maxf(peak,v)
		max_error=maxf(max_error,p.distance_to(route.guidance(s)))
		if previous!=g.course.passed or i%3600==0:
			print("t=",snappedf(g.elapsed,.1)," s=",s," speed=",v," step=",g.course.passed," drift=",max_error)
			previous=g.course.passed
		await physics_frame
	print("finish ",g.course.distance," ",g.report)
	check(g.state==Game.State.CLEAR and g.course.passed==10,"continuous driving through all eleven landmarks finishes in motion")
	check(g.course.violations==0 and g.driver.speed>0,"no red light or artificial parking task")
	check(max_error<1.4 and peak>16,"can follow the recording including its lane change")
	check(shift,"SUV leaves on the pink ramp")
	check(truck,"covered truck visible after the last overpass")
	check(sedan,"the silver sedan merges ahead at the end")
	check(g.profile.best(g.TestRoute.INDEX)>=0 and g.profile.best(g.Route.INDEX)<0,"records stay separate")
	if g.state==Game.State.CLEAR:
		press_key(KEY_ENTER)
		check(g.stage==g.TestRoute.INDEX and g.state==Game.State.MENU,"completion returns to TEST")
		press_key(KEY_1)
		check(g.stage==g.Route.INDEX and g.course.route.stop_required,"original station course still requires a stop")
