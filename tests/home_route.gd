extends "res://tests/course.gd"

const Home = preload("res://scripts/home_route.gd")
const Lanes = preload("res://scripts/practice_lanes.gd")

func check_directions(home: bool) -> void:
	var directions:=g.hud.direction_buttons
	check(g.hud.course_title and g.hud.course_title.text.contains("시범한빛금호어울림 정문 ↔ 병점역")
		and directions.size()==2 and directions[0].text.contains("금호어울림 → 병점역")
		and directions[1].text.contains("병점역 → 금호어울림")
		and directions[0].disabled!=home and directions[1].disabled==home,
		"both journeys belong to the same course with the current direction marked, home="+str(home))

func run() -> void:
	g=load("res://main.tscn").instantiate()
	g.profile.persist=false
	root.add_child(g)
	g.set_physics_process(false)
	var old:=ConfigFile.new()
	old.set_value("score","course",{5:72,6:99})
	g.profile.apply_config(old)
	press_key(KEY_3)
	press_key(KEY_N)
	check(g.stage==5 and g.hud.mode_score.text.contains("72"),"N defaults to the original station drive")
	check_directions(false)
	if g.hud.direction_buttons.size()==2: g.hud.direction_buttons[1].pressed.emit()
	check(g.stage==6 and g.hud.mode_score.text=="미완주","click inbound tab ignores the former circuit score")
	check_directions(true)
	press_key(KEY_RIGHT)
	var preview:=g.course
	press_key(KEY_PAGEDOWN)
	check(g.course==preview and g.stage==6,"with one registered course, paging keeps the selected direction")
	press_key(KEY_1)
	check(g.stage==5 and g.practice_mode and not g.course.route.homebound,"changing direction keeps the selected mode")
	press_key(KEY_2)
	check(g.stage==6 and g.practice_mode and g.course.route.homebound,"number key selects return course")
	var pad:=InputEventJoypadButton.new()
	pad.pressed=true
	pad.button_index=JOY_BUTTON_LEFT_SHOULDER
	g._unhandled_input(pad)
	check(g.stage==5,"controller changes direction")
	press_key(KEY_2)
	press_key(KEY_ENTER)
	await physics_frame
	var road:=g.course
	var r:=road.route as Home
	check(r and road.practice_enabled and g.sound.station_course and g.hud.dash.route==r,"return route loaded with navigation and practice")
	check(absf(r.length-4450)<.5 and r.lights.size()==24 and r.walks.size()==39,"inbound road length and crossings")
	var prev:=-1.0
	var valid:=true
	for cue in r.prompts:
		valid=valid and cue[0]>prev and cue[0]<r.length and g.sound.GUIDANCE.has(cue[1])
		prev=cue[0]
	check(valid and r.prompts.size()==11,"return navigation has complete ordered voice assets")
	check(r.instruction(2700)[0]=="마당뫼사거리" and r.instruction(3730)[0]=="은행사거리" and r.instruction(4200)[0]=="학동초사거리","actual detour at three named junctions")
	check(r.instruction(4410)[1]=="좌회전" and r.instruction(4440)[0]=="금호어울림","gate and destination")
	var inside:=true
	for point in r.overview:
		inside=inside and Rect2(4,4,256,101).has_point(point)
	check(inside,"full path fits overview")
	var bends:=[1,21,24,29,30]
	var n:=0
	for i in [0,3,4,5,6]:
		var p: Vector3=r.AXIS[bends[n]]
		var s:=r.curve.get_closest_offset(Vector3(p.x,0,p.y))
		var trigger:=Lanes.turn_at(r,i)
		var action:=Lanes.event(r,trigger-.1,0,trigger,0)
		check(absf(s-r.marks[i])<.32 and action==[2,-2,2,2,-2][n] and Lanes.event(r,trigger,0,trigger-.1,0)==0,"turn geometry and indicator direction "+str(i))
		n+=1
	var warnings:=0
	var reversals:=0
	var dashes:=0
	for m in range(1,int(r.length)):
		if Lanes.event(r,m-1,0,m,0)!=0: warnings+=1
		if r.forward(m).dot(r.forward(m-1))<.93: reversals+=1
		if m%8: continue
		for line: float in [-1.8,1.8,5.4]:
			if not r.home_divider(m,line) or not r.paint_clear(m,2) or not r.clear_of_junction(m,2): continue
			dashes+=1
			if Lanes.event(r,m-.1,line-.1,m+.1,line+.1)!=1: warnings+=1
	check(warnings==5 and dashes>450 and reversals==0,"no spurious turns, lane change triggers for %d white dashes"%dashes)
	check(Lanes.event(r,2420,-1.7,2420.1,-1.9)==0 and Lanes.event(r,2980,1.7,2980.1,1.9)==1,"bus boundary and general divider have separate rules")
	var half:=Vector2(g.driver.HALF_WIDTH,g.driver.HALF_LENGTH)
	var broken: Array=[]
	for m in range(1990,2810):
		if r.invades_bus_lane(m,0,r.frame(m),half): broken.append(m)
		if not r.bus_lane(m) or not r.clear_of_junction(m,3): continue
		var x:=r.bus_edge_x(m,1)+.72
		if not r.invades_bus_lane(m,x,r.frame(m).translated_local(Vector3(x,0,0)),half): broken.append(m)
	check(broken.is_empty(),"bus lane including platforms, bad offsets "+str(broken.slice(0,4)))
	for m in [2178,2530,2760]:
		check(not r.invades_bus_lane(m,-2,r.frame(m).translated_local(Vector3(-2,0,0)),half),"open crossing "+str(m))
	for i in 270:
		if g.state!=Game.State.DRIVING: break
		g.simulate(DT,true,false,false,steer(r.curve),0)
	check(g.state==Game.State.CRASHED and g.report.title.contains("방향지시등") and g.report.detail.contains("우회전"),"no signal leaving the station fails in practice")
	check(g.report.journey=="병점역 → 금호어울림","result keeps the correct direction")
	press_key(KEY_T)
	check(g.stage==6 and g.course.practice_enabled and g.state==Game.State.DRIVING,"rewind keeps return course assessment")
	for practice in [false,true]:
		g.practice_mode=practice
		g.begin(Game.HOME_INDEX,1)
		await physics_frame
		g.course.distance=2369.9
		g.driver.transform=r.frame(2370).translated_local(Vector3(-1.24,0,0))
		g.simulate(DT,false,false,false,0,0)
		check(g.state==Game.State.CRASHED and g.report.title.contains("버스전용차로"),"immediate bus lane failure, practice "+str(practice))
		g.profile.complete(6,87 if practice else 96,practice)
	check(g.profile.best(5)==72 and g.profile.best(5,true)<0 and g.profile.best(6)==96 and g.profile.best(6,true)==87,"four separate score records")
	g.show_menu(6)
	check(g.hud.mode_score.text.contains("87"),"return menu displays the practice record")
	press_key(KEY_N)
	check(g.stage==2 and g.course==null,"return to previously selected lesson")
	check_menu(false)
	press_key(KEY_N)
	check(g.stage==6 and g.practice_mode and g.hud.mode_score.text.contains("87"),"N restores the last journey and its practice score")
	g.hud.menu_tabs[0].pressed.emit()
	check(g.stage==2 and not g.course,"click returns to the last lesson")
	g.hud.menu_tabs[1].pressed.emit()
	check(g.stage==6 and g.practice_mode,"click restores the inbound practice drive")
	await physics_frame
	pad.button_index=JOY_BUTTON_DPAD_LEFT
	g._unhandled_input(pad)
	check(g.stage==2 and not g.course,"gamepad returns to the last lesson")
	pad.button_index=JOY_BUTTON_DPAD_RIGHT
	g._unhandled_input(pad)
	check(g.stage==6 and g.practice_mode and g.hud.mode_score.text.contains("87"),"gamepad restores the inbound practice drive")
	check_menu(true)
	g.sound.shutdown()
	quit(1 if failed else 0)
