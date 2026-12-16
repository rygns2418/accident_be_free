extends RefCounted

# Rewind uses snapshots instead of running physics backwards. State belonging to the
# current scene is retained for eight seconds and dropped on every scene change.
const SECONDS := 8.0
const HZ := 20.0
const DRIVER_FIELDS := ["speed","velocity","steering","look_yaw","distance","wheel_angle","head_roll","head_pitch","slope_pitch","drive_load","free_pitch","turn_signal","signal_armed","gear","rpm","throttle","brake_pressure","braking","hard_braking","hazards_on","hazard_timer","hazard_lit"]
const CAR_FIELDS := ["direction","speed","cruise","lane","braking","odometer"]
const FLOW_FIELDS := ["over_line"]
const GAME_FIELDS := ["used_right_lane","entered_road","turned","turn_started_at","crossing_car","crossing_started","approach_accel","saw_crossing_car","bay_released","s2_manual_pedal","s2_saw_right","s2_saw_right_at","s2_lead_stop_z","s2_lead_braked","s2_lead_braked_at","s2_gap_at_brake","s2_right_passed","s3_cycle_time","s3_entered_ramp","s3_safe_committed","s4_no_yield_fail","s4_granny_mode","s4_granny_active","s4_granny_done","s4_granny_cleared","s4_granny_z","s4_granny_speed","s4_granny_phase","s4_granny_trigger_speed","s4_granny_trigger_dist","s4_granny_trigger_at","s4_brake_started_at","s4_hazard_warned","s4_yielded","s5_no_yield_fail","s5_lead_active","s5_lead_cleared","s5_lead_speed","s5_straggler_active","s5_straggler_done","s5_straggler_cleared","s5_straggler_speed","s5_straggler_trigger_speed","s5_yielded","hazard_enabled_at"]
var frames: Array[Dictionary] = []
var actors: Array[Node3D] = []
var players: Array = []
var span := 0.0
var cursor := 0.0
var rate := .65
var index := 0
var active := false
var going := true
var checked_left := false
var checked_right := false
var front_return := -1.0
var pass_checked := false
var max_speed := 0.0
var discomfort := 0.0
var close_time := 0.0
var min_gap := INF
var brake_at := -1.0
var danger_at := -1.0
var used_signal := false
var can_resume := false
const METRICS := ["checked_left","checked_right","front_return","pass_checked","max_speed","discomfort","close_time","min_gap","brake_at","danger_at","used_signal"]

func bind(g) -> void:
	actors.append(g.driver)
	for car in g.traffic: actors.append(car)
	if g.bay_car: actors.append(g.bay_car.indicator)
	for node in g.s3_walkers+g.s4_granny_limbs: actors.append(node)
	for legs in g.s3_walker_legs:
		for leg in legs: actors.append(leg)
	if g.s4_granny:
		actors.append(g.s4_granny)
		actors.append(g.s4_granny_rig)
	players.assign(g.s5_lead_pack)
	if g.s5_straggler: players.append(g.s5_straggler_data)
	for rider in players:
		actors.append(rider.body)
		actors.append(rider.rig)
		for leg in rider.legs: actors.append(leg)
		for wheel in rider.wheels: actors.append(wheel)

func measure(g,dt: float) -> void:
	var d=g.driver
	max_speed=maxf(max_speed,absf(d.speed))
	if d.look_yaw>.35: checked_left=true
	if g.stage!=1 and d.look_yaw<-.35: checked_right=true
	if g.stage==1 and g.s2_lead_braked and not g.used_right_lane:
		if front_return<0 and absf(d.look_yaw)<.23 and d.camera.is_position_in_frustum(g.s2_lead_car.position+Vector3.UP*.8):
			front_return=g.elapsed
		if front_return>=0 and d.look_yaw<-.5 and g.s2_right_car.visible:
			var target: Vector3=g.s2_right_car.global_position+Vector3.UP*.8
			if d.camera.is_position_in_frustum(target) or d.mirrors[1].get_camera_3d().is_position_in_frustum(target):
				pass_checked=true
	if d.turn_signal==1: used_signal=true
	var lateral: float = d.speed*d.speed*absf(tan(d.wheel_angle))/d.WHEELBASE
	if lateral>4.2 or absf(d.drive_load)>7.5: discomfort+=dt
	var danger: bool = [g.crossing_started and d.position.z<13,g.s2_lead_braked,g.s3_entered_ramp,g.s4_granny_active,g.s5_lead_active,false][g.stage]
	if danger and danger_at<0: danger_at=g.elapsed
	if danger and d.braking and brake_at<0: brake_at=g.elapsed
	for car in g.traffic:
		if not car.visible: continue
		var rel: Vector3=d.to_local(car.position)
		if rel.z>=0 or absf(rel.x)>1.76 or absf(d.basis.z.dot(car.basis.z))<.76: continue
		var gap: float=maxf(0,-rel.z-4.13)
		min_gap=minf(min_gap,gap)
		if d.speed>3 and gap<d.speed*.8: close_time+=dt

func grade(stage: int) -> int:
	var penalty := mini(18,roundi(discomfort*5.0))+mini(22,roundi(close_time*7.0))
	if stage in [0,2] and not checked_left: penalty+=14
	if stage in [0,1] and not checked_right: penalty+=10
	if stage==1 and front_return<0: penalty+=14
	if stage==1 and not pass_checked: penalty+=6
	if stage<3 and not used_signal: penalty+=8
	if stage==4 and max_speed*3.6>30.5: penalty+=12
	return maxi(0,100-penalty)

func fields(obj, names: Array) -> Array:
	var values := []
	for key in names: values.append(obj.get(key))
	return values

func restore(obj, names: Array, values: Array) -> void:
	for i in names.size(): obj.set(names[i],values[i])

func capture(g,force:=false) -> void:
	if active: return
	if not force and not frames.is_empty() and g.elapsed-float(frames.back().t)<1.0/HZ-.00001: return
	var f: Dictionary={"t":g.elapsed,"d":fields(g.driver,DRIVER_FIELDS),"a":[],"r":[],"red":g.street.signal_red,"phase":g.s3_cycle_time,"cars":[],"stats":fields(self,METRICS)}
	if g.course: f["course"]=g.course.snapshot()
	if g.stage==2:
		f["turn_lights"]=[]
		for d in g.s3_left_dists: f.turn_lights.append(d<56 and int(g.elapsed/.34)%2==0)
	for actor in actors:
		if not is_instance_valid(actor):
			f.a.append([])
		else:
			f.a.append([actor.transform,actor.visible,actor.collision_layer if actor is CollisionObject3D else 0])
	for car in g.traffic:
		f.cars.append([car,fields(car,CAR_FIELDS)])
	for rider in players: f.r.append([rider.phase,rider.done])
	if not g.training:
		f["game"]=fields(g,GAME_FIELDS)
		f["flow"]=fields(g.flow,FLOW_FIELDS)
		f["history"]=g.flow.history.duplicate()
		f["dists"]=g.s3_left_dists.duplicate()
		f["bay"]=g.bay_car.distance if g.bay_car else 0.0
	frames.append(f)
	while frames.size()>2 and g.elapsed-float(frames[0].t)>SECONDS: frames.pop_front()
	span=g.elapsed-float(frames[0].t)

func start() -> void:
	active=true
	going=true
	cursor=0.0
	index=0

func apply(g, t: float, rewind:=false) -> void:
	if frames.is_empty(): return
	cursor=clampf(t,0.0,span)
	var stamp: float=frames[0].t+cursor
	index=clampi(index,0,frames.size()-1)
	while index>0 and frames[index].t>stamp: index-=1
	while index+1<frames.size() and frames[index+1].t<=stamp+.000001: index+=1
	var f:=frames[index]
	var b:=frames[mini(index+1,frames.size()-1)]
	var alpha:=0.0 if rewind else clampf((stamp-f.t)/maxf(.001,b.t-f.t),0,1)
	for i in actors.size():
		var actor=actors[i]
		if not is_instance_valid(actor): continue
		if i>=f.a.size() or f.a[i].is_empty():
			actor.hide()
			if actor is CollisionObject3D: actor.collision_layer=0
			continue
		var at: Transform3D=f.a[i][0]
		if alpha>0 and not b.a[i].is_empty() and at.origin.distance_squared_to(b.a[i][0].origin)<25:
			at=at.interpolate_with(b.a[i][0],alpha)
		actor.transform=at
		actor.visible=f.a[i][1]
		if actor is CollisionObject3D: actor.collision_layer=f.a[i][2]
	restore(g.driver,DRIVER_FIELDS,f.d)
	g.driver.apply_hazard_visuals(g.driver.hazard_lit)
	g.driver.apply_brake_lamps()
	g.driver.exterior.rotation.x=g.driver.head_pitch*.65
	g.driver.exterior.rotation.z=-g.driver.head_roll*.8
	g.driver.steering_wheel.rotation.z=-g.driver.wheel_angle*6.8
	g.Street.Art.animate_wheels(g.driver.exterior,g.driver.distance,g.driver.wheel_angle)
	for entry in f.cars:
		var car=entry[0]
		if not is_instance_valid(car): continue
		restore(car,CAR_FIELDS,entry[1])
		if car==g.bay_car: car.collision_mask=7 if car.lane==&"bay" else 4
		car.braking=not car.braking
		car.set_braking(not car.braking)
		g.Street.Art.animate_wheels(car,car.odometer)
	if g.course: g.course.refresh_lights(stamp)
	g.street.set_signal(f.red)
	g.s3_cycle_time=f.phase
	if g.stage==2:
		g.update_s3_signal_visuals()
		for i in g.s3_left_blinkers.size():
			var blink: bool=f.turn_lights[i]
			for lamp in g.s3_left_blinkers[i]:
				lamp.material_override=g.Street.Art.emissive(Color("#ffb833"),1.5) if blink else g.Street.Art.material(Color("#7a5c24"))
	if g.stage==3: g.street.set_s4_hazards(fmod(f.t,.92)<.46)
	if g.stage==4: g.street.set_s5_hazards(fmod(f.t,.88)<.44)
	if rewind and not g.training:
		if g.course: g.course.restore_state(f.course)
		restore(g,GAME_FIELDS,f.game)
		restore(g.flow,FLOW_FIELDS,f.flow)
		restore(self,METRICS,f.stats)
		g.flow.history.assign(f.history)
		g.s3_left_dists.assign(f.dists)
		if g.bay_car: g.bay_car.distance=f.bay
		for i in players.size():
			players[i].phase=f.r[i][0]
			players[i].done=f.r[i][1]
		g.elapsed=f.t
		frames.resize(index+1)
		span=f.t-frames.front().t
		active=false
