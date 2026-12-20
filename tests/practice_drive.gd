extends "res://tests/course.gd"

# Closed-loop test driver. Only use the road, signals and visible vehicles
# to choose inputs. No teleporting, clock changes or hazard trigger lookups.
var target_kmh:=48.0
var reacted_at:=-1.0

func run() -> void:
	g=load("res://main.tscn").instantiate()
	g.profile.persist=false
	root.add_child(g)
	g.set_physics_process(false)
	var args:=OS.get_cmdline_user_args()
	var run_seed:=int(args[0]) if args else 1
	if args.size()>1: target_kmh=float(args[1])
	var home:=args.size()>2 and args[2]=="home"
	var stage:=g.HOME_INDEX if home else g.Route.INDEX
	g.practice_mode=args.size()<=3 or args[3]!="free"
	g.begin(stage,run_seed)
	await physics_frame
	var road:=g.course
	var r:=road.route
	var signalled:={}
	var checked:={}
	var scan_started:=-INF
	var slowest:=0.0
	var last_danger:=-1.0
	var max_speed:=0.0
	for tick in 50000:
		if g.state!=Game.State.DRIVING: break
		var s:=road.distance
		var v:=g.driver.speed
		var goal:=minf(target_kmh,r.speed_limit(s))/3.6
		var drop: Vector2=r.next_speed_drop(s)
		if drop.x<70: goal=minf(goal,sqrt(pow(drop.y/3.6,2)+3.8*maxf(0,drop.x-8)))
		if s>r.length-160: goal=minf(goal,7.4)
		if s<r.marks[0 if home else 1]+12: goal=6
		var glance:=0
		for turn in r.signal_turns:
			var ahead:=r.marks[turn]-s
			if ahead<46 and ahead> -13:
				goal=minf(goal,3.7 if turn==0 else 4.45)
				var side:=signi(r.signal_turns[turn])
				if not signalled.has(turn):
					if g.driver.turn_signal!=side: g.driver.signal_turn(side)
					signalled[turn]=s
				# Check the left approach, then the right curb when turning
				# right. Repeat after a wait for traffic or a green light.
				var entry:=ahead-absf(r.signal_turns[turn])
				if g.practice_mode and entry>0 and entry<12 and v>.8:
					if g.elapsed-scan_started>=2.6: scan_started=g.elapsed
					var phase:=g.elapsed-scan_started
					if phase<.32: glance=-1
					elif side>0 and phase>=.55 and phase<.87: glance=1
					if road.rules.side_checked(-1) and road.rules.side_checked(side):
						checked[turn]=s
		for k in r.lights.size():
			var gap:=r.stop_line(r.lights[k])-s-4
			if gap>=-.5 and gap<=68 and r.phase(k,g.elapsed)!=0:
				goal=minf(goal,sqrt(maxf(gap,0)*5.0))
		for n in road.vehicles.size():
			var other:=road.vehicles[n]
			if not other.visible or other.lane==&"opposite": continue
			if absf((other.position-r.at(road.offsets[n])).dot(r.right(road.offsets[n])))>2.1: continue
			var gap:=road.offsets[n]-s
			if gap>0 and gap<55:
				goal=minf(goal,sqrt(maxf(gap-10,0)*4.5+pow(minf(v,other.speed),2)*.55))
		var crossing_now:=false
		for car in g.traffic:
			if not car.visible or car.speed<.3 or absf(car.direction.dot(r.right(s)))<.92: continue
			var delta:=car.position-g.driver.position
			var lateral:=delta.dot(r.right(s))
			var ahead:=delta.dot(r.forward(s))
			if ahead>0 and ahead<65 and absf(lateral)<16 and lateral*car.direction.dot(r.right(s))<3:
				crossing_now=true
				if reacted_at<0: reacted_at=g.elapsed
				if g.elapsed-reacted_at>.7: goal=minf(goal,sqrt(maxf(ahead-10,0)*4))
		if not crossing_now: reacted_at=-1.0
		goal=minf(goal,sqrt(maxf(r.length-s-1.2,0)*4))
		var brake:=v>goal+.25 or goal<.6 or s>r.length-3.9
		g.simulate(DT,v<goal-.08,brake and v>0,false,steer(r.curve),glance)
		slowest=maxf(road.rules.slow_time,slowest)
		max_speed=maxf(max_speed,v)
		if g.recorder.danger_at!=last_danger:
			last_danger=g.recorder.danger_at
			print("Hazard at s=",s," t=",g.elapsed," v=",v*3.6," actor=",road.hazard_vehicle().lane)
		if tick%30==0: await physics_frame
		if tick%4000==0: print("drive ",g.elapsed," s=",s," turns=",road.passed," slowest=",slowest)
	print("Finish ",Game.State.keys()[g.state]," at ",road.distance," seed=",run_seed," peak=",max_speed*3.6," ",g.report)
	check(g.state==Game.State.CLEAR and road.passed==7,r.start_label+" to "+r.end_label+" complete")
	check(road.violations==0 and signalled.size()==5,"signalled all five turns and obeyed lights")
	if g.practice_mode:
		check(checked.size()==5,"checked left before all five turns and right as well before right turns")
	check(g.recorder.practice_frames.size()==5,"saved all five revisit points")
	if g.practice_mode and run_seed==1 and target_kmh==48:
		check(road.rules.hazard_count>=2 and road.rules.responses>=2,"braked for both a crossing vehicle and a stopping lead")
	check(g.profile.best(stage,g.practice_mode)>=0 and g.profile.best(stage,not g.practice_mode)<0,"separate course score")
	g.sound.shutdown()
	quit(1 if failed else 0)
