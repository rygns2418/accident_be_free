extends Node3D

const Street = preload("res://scripts/street.gd")
const Driver = preload("res://scripts/driver.gd")
const Traffic = preload("res://scripts/traffic.gd")
const BayCar = preload("res://scripts/bay_car.gd")
const Hud = preload("res://scripts/hud.gd")
const PALETTE := ["#e0b45d", "#78a6a5", "#e8e5d5", "#6387a7", "#b86c57", "#93a478"]
const ALLEY_CLEAR_X := Street.ALLEY_HALF + Traffic.CAR_LENGTH/2.0
const CHECK_ZONE_Z := 10.6
const STOP_LINE_Z := 6.2
const THROUGH_LANE_Z := 2.55
const THROUGH_SPEED := 16.0
const THROUGH_SIGHT_DISTANCE := 44.0
const ONCOMING_SPEED := 24.0
const CENTERLINE_MARGIN := 0.35
const S2_CRUISE_SPEED := 10.0
const S2_MIN_PACE := 6.5
const S2_SAFE_LEAD_GAP := 15.8
const S2_MAX_LEAD_GAP := 30.5
const S2_LEAD_BRAKE_DELAY := 0.50
const S2_LEAD_BRAKE_RATE := 12.5
const S2_AUTO_CRUISE_TIME := 1.4
const S2_GRACE_TIME := 2.0
const S2_CHECK_ZONE_MAX_Z := 88.0
const S2_CHECK_ZONE_MIN_Z := 38.0
const S2_RIGHT_LANE_X := 4.28
const S2_DIVIDER_X := 2.13
const S2_RIGHT_SPEED := 21.0
const S2_RIGHT_BLIND_SPEED := 24.0
enum State { MENU, DRIVING, PAUSED, CRASHED, CLEAR }

var state := State.MENU
var stage := 0
var preferred_view := 0
var street: Street
var driver: Driver
var traffic: Array[Traffic] = []
var hud := Hud.new()
var preview := Camera3D.new()
var elapsed := 0.0
var used_right_lane := false
var turned := false
var bay_car: BayCar
var crossing_car: Traffic
var crossing_started := false
var saw_crossing_car := false
var approach_accel := 0.0
var bay_released := false
var entered_road := false
var turn_started_at := -1.0
var ambient_opposing: Traffic
var oncoming_car: Traffic
var oncoming_triggered := false
var s2_lead_car: Traffic
var s2_tail_car: Traffic
var s2_right_car: Traffic
var s2_manual_pedal := false
var s2_tail_attacking := false
var s2_right_started := false
var s2_saw_right := false
var s2_saw_right_at := -1.0
var s2_right_passed := false
var s2_lead_braked := false
var s2_lead_braked_at := -1.0
var s2_gap_at_brake := 0.0
var s2_lead_stop_z := 0.0
const RED_AFTER_TURN := 6.8

func _ready() -> void:
	add_child(preview)
	add_child(hud)
	hud.stage_chosen.connect(show_menu)
	hud.primary_pressed.connect(primary)
	hud.menu_pressed.connect(func(): show_menu(stage))
	hud.pause_pressed.connect(toggle_pause)
	hud.camera_pressed.connect(func(): change_view(preferred_view+1))
	show_menu(0)

func load_stage(index: int) -> void:
	if street:
		remove_child(street)
		street.queue_free()
	traffic.clear()
	bay_car = null
	crossing_car = null
	crossing_started = false
	saw_crossing_car = false
	approach_accel = 0.0
	bay_released = false
	entered_road = false
	turn_started_at = -1.0
	ambient_opposing = null
	oncoming_car = null
	oncoming_triggered = false
	s2_lead_car = null
	s2_tail_car = null
	s2_right_car = null
	s2_manual_pedal = false
	s2_tail_attacking = false
	s2_right_started = false
	s2_saw_right = false
	s2_saw_right_at = -1.0
	s2_right_passed = false
	s2_lead_braked = false
	s2_lead_braked_at = -1.0
	s2_gap_at_brake = 0.0
	s2_lead_stop_z = 0.0
	stage = index
	elapsed = 0
	used_right_lane = stage == 0
	turned = false
	street = Street.new()
	add_child(street)
	street.build(stage)
	driver = Driver.new()
	street.add_child(driver)
	driver.position = street.start
	driver.cockpit_for_glances = true
	if stage == 0:
		street.set_signal(false)
		prepare_inbound_car()
		bay_car = BayCar.new()
		street.add_child(bay_car)
		bay_car.prepare(Color(PALETTE[1]))
		traffic.append(bay_car)
		ambient_opposing = add_car(Vector3(63, 0, -2.55), Vector3.LEFT, 7.0, 2, &"opposing")
	else:
		add_car(Vector3(0, 0, -0.6), Vector3.FORWARD, 0.0, 0, &"middle")
		s2_lead_car = add_car(Vector3(0, 0, Street.S2_START_Z - 14.5), Vector3.FORWARD, S2_CRUISE_SPEED, 1, &"middle")
		prepare_s2_right_car()
		add_car(Vector3(-4.28, 0, Street.S2_START_Z - 10.0), Vector3.FORWARD, 9.0, 2, &"left")
		s2_tail_car = add_car(Vector3(0, 0, Street.S2_START_Z + 18.5), Vector3.FORWARD, S2_CRUISE_SPEED, 5, &"tail")
	prepare_oncoming_car()

func add_car(at: Vector3, direction: Vector3, pace: float, color_index: int, lane: StringName) -> Traffic:
	var car := Traffic.new()
	street.add_child(car)
	car.setup(at, direction, pace, Color(PALETTE[color_index]), lane)
	traffic.append(car)
	return car

func show_menu(index: int) -> void:
	state = State.MENU
	load_stage(index)
	driver.exterior.visible = true
	driver.cockpit.visible = false
	var focus := Vector3(-8.0, 0.0, street.cross_z+13.0)
	preview.position = focus + Vector3(-18, 35, 31)
	preview.look_at(focus)
	preview.projection = Camera3D.PROJECTION_ORTHOGONAL
	preview.size = 43
	preview.make_current()
	hud.show_menu(stage)

func begin(index: int) -> void:
	load_stage(index)
	state = State.DRIVING
	if stage == 1:
		driver.speed = S2_CRUISE_SPEED
		driver.velocity = Vector3.FORWARD * S2_CRUISE_SPEED
	driver.set_view(preferred_view)
	hud.show_drive(stage)
	update_hud()

func primary() -> void:
	match state:
		State.MENU, State.CRASHED:
			begin(stage)
		State.CLEAR:
			if stage == 0:
				begin(1)
			else:
				show_menu(0)
		State.PAUSED:
			toggle_pause()

func change_view(index: int) -> void:
	if state == State.DRIVING:
		preferred_view = posmod(index, Driver.CAMERA_NAMES.size())
		driver.set_view(preferred_view)
		update_hud()

func toggle_pause() -> void:
	if state == State.DRIVING:
		state = State.PAUSED
		hud.show_result("잠시 정차", "Enter 또는 Esc를 누르면 주행을 이어갑니다.", "계속 주행", false, true)
	elif state == State.PAUSED:
		state = State.DRIVING
		hud.show_drive(stage, false)
		update_hud()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and state == State.DRIVING:
		toggle_pause()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = event.physical_keycode
	if key == KEY_ESCAPE:
		if state == State.CRASHED or state == State.CLEAR:
			show_menu(stage)
		else:
			toggle_pause()
	elif key == KEY_ENTER or key == KEY_KP_ENTER:
		primary()
	elif key == KEY_R and state != State.MENU:
		begin(stage)
	elif state == State.MENU and key in [KEY_1, KEY_2]:
		show_menu(0 if key == KEY_1 else 1)
	elif state == State.DRIVING:
		if key == KEY_C:
			change_view(preferred_view+1)
		elif key in [KEY_1, KEY_2, KEY_3]:
			change_view(key-KEY_1)

func _physics_process(dt: float) -> void:
	if state == State.MENU:
		elapsed += dt
		advance_traffic(dt, false)
		if elapsed > 32:
			show_menu(stage)
		return
	if state != State.DRIVING:
		return
	var gas := pressed(KEY_W) or pressed(KEY_UP)
	var brake_reverse := pressed(KEY_S) or pressed(KEY_DOWN)
	var turn := float(pressed(KEY_D) or pressed(KEY_RIGHT)) - float(pressed(KEY_A) or pressed(KEY_LEFT))
	var glance := float(pressed(KEY_E)) - float(pressed(KEY_Q))
	simulate(dt, gas, brake_reverse, pressed(KEY_SPACE), turn, glance)

func pressed(key: Key) -> bool:
	return Input.is_physical_key_pressed(key)

func prepare_inbound_car() -> void:
	crossing_car = add_car(Vector3(-92, 0, THROUGH_LANE_Z), Vector3.RIGHT, THROUGH_SPEED, 0, &"inbound")
	crossing_car.hide()
	crossing_car.collision_layer = 0
	crossing_started = false

func reset_inbound_car() -> void:
	crossing_car.position = Vector3(-92, 0, THROUGH_LANE_Z)
	crossing_car.speed = THROUGH_SPEED
	crossing_car.cruise = THROUGH_SPEED
	crossing_car.hide()
	crossing_car.collision_layer = 0
	crossing_started = false

func update_through_car(dt: float, nose_z: float, checking_left: bool) -> void:
	if saw_crossing_car:
		return
	var pos := driver.position
	var distance_to_lane := nose_z - (THROUGH_LANE_Z + Driver.HALF_WIDTH)
	var in_through_lane := distance_to_lane <= 0.0 and pos.z >= THROUGH_LANE_Z - Driver.HALF_WIDTH - Driver.HALF_LENGTH
	var entry_speed := maxf(0.0, -driver.velocity.z)
	var forward_accel := maxf(0.0, approach_accel)
	var near_lane := maxf(0.0, distance_to_lane)
	var arrival_speed := sqrt(entry_speed*entry_speed + 2.0*forward_accel*near_lane)
	var time_to_lane := 2.0*near_lane / maxf(0.01, entry_speed + arrival_speed)
	var impact_x := pos.x + maxf(0.0, driver.velocity.x) * time_to_lane
	var passed_ahead := crossing_car.position.x > pos.x + Driver.HALF_WIDTH + Traffic.CAR_LENGTH * 0.5
	if crossing_started and ((crossing_car.position.x > ALLEY_CLEAR_X and distance_to_lane > 0.0) or (in_through_lane and not checking_left and passed_ahead)):
		# An unobserved pass continues out of the scene. The next entry attempt
		# gets its own inbound vehicle, even after an indefinite blind stop or
		# slipping directly behind an unobserved car's bumper.
		crossing_car.lane = &"passing"
		prepare_inbound_car()
	var looking := driver.look_yaw > deg_to_rad(5) and pos.z <= CHECK_ZONE_Z
	if not crossing_started:
		var arrival := near_lane / maxf(entry_speed, 0.01)
		var committed_blind := entry_speed >= 0.1 and ((nose_z <= STOP_LINE_Z + 2.2 and arrival <= 0.85) or (entry_speed >= 8.0 and arrival <= 1.45))
		if not looking and not committed_blind and not in_through_lane:
			return
		# Looking left reveals traffic far down the street. Entering blind holds
		# the spawn until the player actually commits past the alley mouth so the
		# car never clears early across their windshield while slowing to turn.
		var blind_distance := maxf(Traffic.CAR_LENGTH + 0.6, THROUGH_SPEED*(time_to_lane+0.17))
		var distance := THROUGH_SIGHT_DISTANCE if looking else blind_distance
		crossing_car.position.x = (pos.x if looking or not in_through_lane else impact_x) - distance
		if not looking and in_through_lane:
			crossing_car.speed = maxf(THROUGH_SPEED, maxf(0.0, driver.velocity.x) + 14.0)
			crossing_car.cruise = crossing_car.speed
		crossing_car.collision_layer = 2
		crossing_car.show()
		crossing_started = true
	elif not checking_left:
		var front_probe := crossing_car.position + Vector3(Traffic.CAR_LENGTH * 0.5, 1.0, 0.0)
		var in_view := driver.camera.is_position_in_frustum(crossing_car.position + Vector3.UP) or driver.camera.is_position_in_frustum(front_probe)
		if distance_to_lane > 0.0 and not in_view:
			if entry_speed < 0.8 or time_to_lane > 1.15:
				reset_inbound_car()
			else:
				var hold_x := pos.x - maxf(Traffic.CAR_LENGTH + 0.6, THROUGH_SPEED*(time_to_lane+0.16))
				if crossing_car.position.x > hold_x:
					crossing_car.position.x = hold_x
					crossing_car.speed = THROUGH_SPEED
					crossing_car.cruise = THROUGH_SPEED
				else:
					var pace := (pos.x - crossing_car.position.x) / (time_to_lane + 0.17)
					crossing_car.cruise = clampf(pace, 12.0, 22.0)
		elif in_through_lane and pos.x > 3.2 and crossing_car.position.x < pos.x:
			crossing_car.cruise = maxf(THROUGH_SPEED, maxf(0.0, driver.velocity.x) + 18.0)
			crossing_car.speed = move_toward(crossing_car.speed, crossing_car.cruise, 26.0 * dt)
		elif entry_speed > 0.1 and distance_to_lane > 0.0:
			var pace := (pos.x - crossing_car.position.x) / (time_to_lane + 0.17)
			crossing_car.cruise = clampf(pace, 12.0, 22.0)
	if checking_left and pos.z <= CHECK_ZONE_Z:
		var target := crossing_car.position + Vector3.UP
		if driver.camera.is_position_in_frustum(target):
			var ray := PhysicsRayQueryParameters3D.create(driver.camera.global_position, target, 1)
			saw_crossing_car = get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
			if saw_crossing_car:
				crossing_car.lane = &"queue"
				crossing_car.cruise = THROUGH_SPEED

func prepare_s2_right_car() -> void:
	s2_right_car = add_car(Vector3(S2_RIGHT_LANE_X, 0, Street.S2_ROAD_END - 2.0), Vector3.FORWARD, S2_RIGHT_SPEED, 3, &"right")
	s2_right_car.hide()
	s2_right_car.collision_layer = 0
	s2_right_started = false

func reset_s2_right_car() -> void:
	s2_right_car.position = Vector3(S2_RIGHT_LANE_X, 0, Street.S2_ROAD_END - 2.0)
	s2_right_car.speed = S2_RIGHT_SPEED
	s2_right_car.cruise = S2_RIGHT_SPEED
	s2_right_car.hide()
	s2_right_car.collision_layer = 0
	s2_right_started = false

func update_stage2_encounter(dt: float) -> void:
	var pos := driver.position
	var right_x := pos.x + absf(driver.basis.x.x) * Driver.HALF_WIDTH + absf(driver.basis.z.x) * Driver.HALF_LENGTH
	var dist_to_right := S2_DIVIDER_X - right_x
	var in_middle_lane := pos.x < S2_DIVIDER_X and pos.x > -S2_DIVIDER_X and pos.z > street.cross_z + 5.2
	var in_right_lane := right_x >= S2_DIVIDER_X and pos.z > street.cross_z + 5.2 and pos.x < 6.65
	var in_check_zone := pos.z <= S2_CHECK_ZONE_MAX_Z and pos.z >= S2_CHECK_ZONE_MIN_Z
	var looking_right := driver.look_yaw < deg_to_rad(-5.0) and in_check_zone
	var checking_right := driver.active_view == 0 and driver.look_yaw <= deg_to_rad(-15.0) and in_check_zone
	var lat_speed := maxf(0.0, driver.velocity.x)
	var forward_speed := maxf(0.0, -driver.velocity.z)
	if not s2_saw_right and pos.z > street.cross_z + 5.2:
		var passed_ahead := s2_right_car.position.z < pos.z - Driver.HALF_LENGTH - Traffic.CAR_LENGTH * 0.5
		if s2_right_started and passed_ahead and (dist_to_right > 0.0 or (in_right_lane and not checking_right)):
			s2_right_car.lane = &"passing"
			prepare_s2_right_car()
		if not s2_right_started:
			var committed_blind := lat_speed >= 0.45 and dist_to_right > 0.0 and dist_to_right <= 0.65
			if looking_right:
				s2_right_car.position = Vector3(S2_RIGHT_LANE_X, 0.0, minf(Street.S2_ROAD_END - 4.0, pos.z + 15.5))
				s2_right_car.speed = maxf(S2_RIGHT_SPEED, forward_speed + 13.0)
				s2_right_car.cruise = s2_right_car.speed
				s2_right_car.collision_layer = 2
				s2_right_car.show()
				s2_right_started = true
			elif committed_blind or in_right_lane:
				var lane_x := clampf(right_x + 0.45, 3.15, 4.45)
				s2_right_car.position = Vector3(lane_x, 0.0, pos.z + maxf(Traffic.CAR_LENGTH + 0.7, 9.2))
				s2_right_car.speed = maxf(S2_RIGHT_BLIND_SPEED, forward_speed + 16.0)
				s2_right_car.cruise = s2_right_car.speed
				s2_right_car.collision_layer = 2
				s2_right_car.show()
				s2_right_started = true
		elif not checking_right:
			var front_probe := s2_right_car.position + Vector3(0.0, 1.0, -Traffic.CAR_LENGTH * 0.5)
			var in_view := driver.camera.is_position_in_frustum(s2_right_car.position + Vector3.UP) or driver.camera.is_position_in_frustum(front_probe)
			if dist_to_right > 0.0 and not in_view and (lat_speed < 0.25 or dist_to_right > 0.80):
				reset_s2_right_car()
			else:
				var rush := maxf(S2_RIGHT_BLIND_SPEED, forward_speed + 16.0)
				s2_right_car.cruise = rush
				s2_right_car.speed = rush
				if in_right_lane:
					var target_x := clampf(right_x + 0.40, 3.15, 4.45)
					s2_right_car.position.x = move_toward(s2_right_car.position.x, target_x, 6.0 * dt)
		if s2_right_started and checking_right:
			var mirror_cam := driver.mirrors[1].get_camera_3d()
			var target := s2_right_car.global_position + Vector3.UP * 0.7
			if mirror_cam.is_position_in_frustum(target) or driver.camera.is_position_in_frustum(target):
				s2_saw_right = true
				s2_saw_right_at = elapsed
				s2_gap_at_brake = pos.z - s2_lead_car.position.z
				s2_tail_attacking = false
	elif s2_saw_right and not s2_right_passed:
		var pass_speed := maxf(S2_RIGHT_SPEED, forward_speed + 13.0)
		s2_right_car.cruise = pass_speed
		s2_right_car.speed = maxf(s2_right_car.speed, pass_speed)
		if s2_right_car.position.z < pos.z - Traffic.CAR_LENGTH - 0.5:
			s2_right_passed = true
	if s2_saw_right and not s2_lead_braked and (elapsed - s2_saw_right_at >= S2_LEAD_BRAKE_DELAY or s2_right_passed):
		s2_lead_braked = true
		s2_lead_braked_at = elapsed
		s2_lead_stop_z = s2_lead_car.position.z
	if not s2_lead_braked:
		s2_lead_car.cruise = S2_CRUISE_SPEED
	else:
		var easing_forward := s2_gap_at_brake >= S2_SAFE_LEAD_GAP and s2_right_passed and is_zero_approx(driver.speed) and elapsed - s2_lead_braked_at >= 2.2 and s2_lead_car.position.z > maxf(6.5, s2_lead_stop_z - 5.5)
		if easing_forward:
			s2_lead_car.cruise = 4.5
		else:
			s2_lead_car.cruise = 0.0
			s2_lead_car.speed = move_toward(s2_lead_car.speed, 0.0, S2_LEAD_BRAKE_RATE * dt)
			s2_lead_car.set_braking(true)
			s2_lead_stop_z = s2_lead_car.position.z
	var tail_gap := s2_tail_car.position.z - pos.z
	var lead_sep := pos.z - s2_lead_car.position.z
	if in_middle_lane and elapsed >= S2_GRACE_TIME:
		if not s2_saw_right:
			if forward_speed < S2_MIN_PACE or lead_sep > S2_MAX_LEAD_GAP:
				s2_tail_attacking = true
			elif tail_gap > 14.0:
				s2_tail_attacking = false
		elif s2_gap_at_brake < S2_SAFE_LEAD_GAP and forward_speed < 5.5:
			# Tailgating leaves no safe buffer for a panic slam in lane 2.
			s2_tail_attacking = true
	if not in_middle_lane or (s2_saw_right and s2_gap_at_brake >= S2_SAFE_LEAD_GAP):
		s2_tail_attacking = false
	if s2_tail_attacking:
		var chase := maxf(21.0, forward_speed + 13.5)
		s2_tail_car.cruise = chase
		s2_tail_car.speed = move_toward(s2_tail_car.speed, chase, 28.0 * dt)
	elif s2_lead_braked:
		s2_tail_car.cruise = 0.0 if in_middle_lane else S2_CRUISE_SPEED
	else:
		var desired_tail := clampf(forward_speed + (tail_gap - 15.5) * 0.65, 6.0, 14.0)
		s2_tail_car.cruise = desired_tail
	var actively_merging := s2_saw_right and s2_right_passed and right_x >= S2_DIVIDER_X + 0.4
	if not used_right_lane and not actively_merging and pos.x < S2_DIVIDER_X and pos.z <= Street.S2_MERGE_DEADLINE_Z:
		finish_missed_merge()

func prepare_oncoming_car() -> void:
	oncoming_car = add_car(Vector3(92, 0, street.cross_z - 2.55), Vector3.LEFT, ONCOMING_SPEED, 4, &"oncoming")
	oncoming_car.hide()
	oncoming_car.collision_layer = 0
	oncoming_triggered = false

func update_oncoming_car(dt: float, north_z: float) -> void:
	var pos := driver.position
	if oncoming_triggered:
		if oncoming_car.position.x < pos.x - 6.0:
			oncoming_car.lane = &"passing"
			prepare_oncoming_car()
			return
		var rush := maxf(ONCOMING_SPEED, maxf(0.0, -driver.velocity.x) + 26.0)
		oncoming_car.cruise = rush
		oncoming_car.speed = rush
		var track_z := clampf(north_z - 0.30, street.cross_z - 4.1, street.cross_z - 0.98)
		oncoming_car.position.z = move_toward(oncoming_car.position.z, track_z, 5.0 * dt)
		return
	if north_z >= street.cross_z - CENTERLINE_MARGIN:
		return
	if pos.z >= street.cross_z + 5.2 or pos.z <= street.cross_z - 5.2:
		return
	if stage == 0 and not saw_crossing_car and pos.x <= ALLEY_CLEAR_X:
		return
	if stage == 1 and not used_right_lane and pos.x <= 6.65 and -driver.basis.z.x <= 0.25:
		return
	var predicted_north := north_z + clampf(driver.velocity.z, -2.0, 2.0) * 0.22
	var lane_z := clampf(predicted_north - 0.30, street.cross_z - 4.1, street.cross_z - 0.98)
	var spawn_dist := clampf(12.5 + maxf(0.0, driver.velocity.x) * 0.42, 12.5, 18.0)
	var spawn_x := minf(pos.x + spawn_dist, 86.0)
	if ambient_opposing and is_instance_valid(ambient_opposing) and ambient_opposing.visible and ambient_opposing.position.x > pos.x + Traffic.CAR_LENGTH + 0.6 and ambient_opposing.position.x <= spawn_x + Traffic.CAR_LENGTH + 2.0 and absf(ambient_opposing.position.z - lane_z) < 0.6:
		oncoming_car.lane = &"passing"
		retire_passer.call_deferred(oncoming_car)
		oncoming_car = ambient_opposing
		ambient_opposing = null
		oncoming_car.lane = &"oncoming"
	else:
		oncoming_car.position = Vector3(spawn_x, 0.0, lane_z)
		oncoming_car.collision_layer = 2
		oncoming_car.show()
	oncoming_car.speed = maxf(ONCOMING_SPEED, maxf(0.0, -driver.velocity.x) + 26.0)
	oncoming_car.cruise = oncoming_car.speed
	oncoming_triggered = true

func update_alley_encounter(dt: float, nose_z: float) -> void:
	var pos := driver.position
	var checking_left := driver.active_view == 0 and driver.look_yaw >= deg_to_rad(15.0) and driver.camera.global_basis.z.x >= 0.25
	update_through_car(dt, nose_z, checking_left)
	if not bay_released and turn_started_at < 0 and pos.z <= CHECK_ZONE_Z and pos.x < Street.ALLEY_HALF:
		if checking_left and bay_car.out_of_view(driver.camera):
			bay_released = true
	if not entered_road:
		if nose_z <= STOP_LINE_Z or (pos.x > Street.ALLEY_HALF and pos.z < 11):
			entered_road = true
	if entered_road and turn_started_at < 0:
		if pos.x >= 0.5 and -driver.basis.z.x > 0.20 and crossing_car.position.x >= ALLEY_CLEAR_X:
			turn_started_at = elapsed

func simulate(dt: float, gas: bool, brake_reverse: bool, brake: bool, turn: float, glance: float) -> void:
	elapsed += dt
	if stage == 1:
		if gas or brake_reverse or brake:
			s2_manual_pedal = true
		elif not s2_manual_pedal and elapsed <= S2_AUTO_CRUISE_TIME:
			driver.speed = S2_CRUISE_SPEED
			gas = true
	var previous_speed := driver.speed
	var hit := driver.drive(dt, gas, brake_reverse, brake, turn)
	driver.update_camera(dt, glance)
	if hit:
		finish_crash(hit.get_collider(), hit.get_normal())
		return
	var north_z := driver.position.z - absf(driver.basis.z.z)*Driver.HALF_LENGTH - absf(driver.basis.x.z)*Driver.HALF_WIDTH
	if stage == 0:
		approach_accel = lerpf(approach_accel, (driver.speed - previous_speed)/dt, 1.0-exp(-8.0*dt))
		update_alley_encounter(dt, north_z)
	else:
		update_stage2_encounter(dt)
		if state != State.DRIVING:
			return
	update_oncoming_car(dt, north_z)
	if advance_traffic(dt, true):
		return
	var pos := driver.position
	if stage == 1 and pos.x > 2.6 and pos.x < 5.8 and pos.z > street.cross_z+4.9 and pos.z < street.start.z:
		used_right_lane = true
	turned = used_right_lane and pos.x > 7.5 and absf(pos.z-street.goal.z) < 2.6
	update_hud()
	if inside_goal() and used_right_lane and (stage != 0 or entered_road):
		state = State.CLEAR
		var next_text := "다음 구간   →" if stage == 0 else "처음으로   →"
		hud.show_result("목적지 도착", "%s   ·   주행 시간 %.1f초" % [Hud.TITLES[stage], elapsed], next_text, true, false)
	elif inside_goal() and not used_right_lane:
		hud.objective_label.text = "우회전 전 3차로 경유"
		hud.hint_label.text = "오른쪽 끝 차로를 거친 뒤 진입하세요"

func finish_missed_merge() -> void:
	state = State.CRASHED
	driver.speed = 0.0
	driver.velocity = Vector3.ZERO
	driver.show_crash_view(s2_lead_car)
	hud.show_result("우회전 타이밍 놓침", "실선 구간을 지나 이미 우회전하기 늦었어요.\n주행 중 점선 구간에서 E로 오른쪽 거울을 미리 확인하세요.", "다시 주행   ↻", false, false)

func finish_crash(collider: Object, normal: Vector3) -> void:
	state = State.CRASHED
	var relative_velocity := driver.velocity
	if collider is Traffic:
		var traffic_velocity: Vector3 = -collider.basis.z * collider.speed
		relative_velocity -= traffic_velocity
	driver.show_crash_view(collider)
	var impact := driver.play_impact(normal, -relative_velocity.dot(normal))
	var title := "접촉 사고"
	var detail := "주변 차량이나 도로 시설물에 닿았습니다.\n같은 구간에서 다시 출발할 수 있어요."
	if collider == oncoming_car:
		detail = "우회전 중 중앙선을 넘어 반대 차로를 침범했어요.\n진행 차로 안쪽으로 좁게 돌아 진입하세요."
	elif collider == bay_car:
		detail = "왼쪽을 보는 사이 오른쪽 차가 합류했어요.\n가속하기 전에 우회전 공간을 다시 보세요."
	elif collider == s2_right_car:
		detail = "오른쪽 거울을 확인하지 않고 3차로로 바꿨어요.\nE로 오른쪽 거울을 보고 파란 차가 지난 뒤 이동하세요."
	elif collider == s2_tail_car:
		if s2_lead_braked and s2_gap_at_brake < S2_SAFE_LEAD_GAP:
			detail = "안전거리 없이 바짝 따라가다 급제동해 뒤차와 추돌했어요.\n뒤차가 박지 않는 속도로 앞차와 거리를 띄운 뒤 E를 확인하세요."
		else:
			detail = "주행 흐름보다 너무 느리거나 앞차와 멀어져 뒤차와 추돌했어요.\n적정 속도(25~33 km/h)를 유지하며 안전거리를 잡으세요."
	elif collider == s2_lead_car and s2_lead_braked:
		if s2_gap_at_brake < S2_SAFE_LEAD_GAP:
			detail = "앞차와 거리가 너무 가까운 상태에서 급정거를 맞았어요.\n살짝 거리를 벌린 뒤 오른쪽 차를 보내고 3차로로 피하세요."
		else:
			detail = "오른쪽 거울을 보는 사이 앞차가 급정거했어요.\n파란 차가 지나가자마자 오른쪽 3차로로 빠르게 피하세요."
	elif collider == crossing_car and (not saw_crossing_car or crossing_car.position.x < BayCar.JOIN.x):
		detail = "왼쪽 본선에서 직진하던 차량과 부딪혔어요.\n차가 지나간 뒤 우회전할 공간을 확인하세요."
	impact.tween_callback(hud.show_result.bind(title, detail, "다시 주행   ↻", false, false))

func inside_goal() -> bool:
	var delta := driver.position - street.goal
	var along_x := absf(driver.basis.z.x)*Driver.HALF_LENGTH + absf(driver.basis.x.x)*Driver.HALF_WIDTH
	var along_z := absf(driver.basis.z.z)*Driver.HALF_LENGTH + absf(driver.basis.x.z)*Driver.HALF_WIDTH
	return absf(delta.x)+along_x <= 5.0 and absf(delta.z)+along_z <= 2.0

func update_hud() -> void:
	var goal_pos := street.goal
	var pos := driver.position
	var remaining := pos.distance_to(goal_pos) if turned else maxf(0.0, pos.z - goal_pos.z) + maxf(0.0, goal_pos.x - pos.x)
	if inside_goal():
		remaining = 0.0
	var objective: String = Hud.OBJECTIVES[stage]
	var hint: String = Hud.HINTS[stage]
	if turned:
		objective = "도착 구역 안으로 진입"
		hint = "차체 전체가 들어가면 완료"
	elif stage == 0:
		if crossing_car.position.x >= ALLEY_CLEAR_X:
			objective = "앞·오른쪽 확인 후 우회전"
			hint = "우회전해 민트색 도착 구역으로 이동"
	elif used_right_lane:
		objective = "3차로 따라 우회전"
		hint = "노란 중앙선을 넘지 않게 우회전"
	elif s2_right_passed:
		objective = "지금 오른쪽 3차로로 회피 →"
		hint = "앞차 추돌 전 빠르게 3차로 진입"
	elif s2_lead_braked:
		objective = "앞차 급정거 · 파란 차 통과 대기"
		hint = "파란 차 지나면 바로 오른쪽으로 회피"
	elif s2_saw_right:
		objective = "오른쪽 파란 차 확인 중"
		hint = "차가 지나는지 살피고 전방 주시 준비"
	elif pos.z < S2_CHECK_ZONE_MIN_Z:
		objective = "차로 변경 시기 놓침"
		hint = "실선 구간 · 이미 우회전 진입 불가"
	elif pos.z - s2_lead_car.position.z < S2_SAFE_LEAD_GAP:
		objective = "앞차 안전거리 확보"
		if pos.z <= S2_CHECK_ZONE_MAX_Z:
			hint = "실선 %d m 앞 · 25~33 km/h로 살짝 띄우기" % maxi(0, roundi(pos.z - Street.S2_MERGE_DEADLINE_Z))
		else:
			hint = "25~33 km/h 유지 · 너무 느리면 뒤차 추돌"
	elif pos.z <= S2_CHECK_ZONE_MAX_Z:
		objective = "안전거리 확보 · 지금 E 확인"
		hint = "실선 %d m 앞 · 파란 차 보내고 회피" % maxi(0, roundi(pos.z - Street.S2_MERGE_DEADLINE_Z))
	else:
		objective = "안전거리 유지 · 곧 E 확인"
		hint = "뒤차 주의 · 전방 구간에서 오른쪽 거울"
	hud.update_drive(driver.speed, Driver.CAMERA_NAMES[driver.active_view], objective, hint, remaining)
	hud.update_minimap(pos, -driver.basis.z, -driver.camera.global_basis.z, street.cross_z, goal_pos, street.signal_red, used_right_lane, elapsed)

func advance_traffic(dt: float, check_driver: bool) -> bool:
	if stage == 0 and saw_crossing_car and not street.signal_red and turn_started_at < 0 and crossing_car.position.x > 20.7:
		var clearing_light := traffic.any(func(car: Traffic) -> bool: return car.lane == &"passing" and car.position.x < 23.0)
		if not clearing_light:
			street.set_signal(true)
	if stage == 0 and street.signal_red and turn_started_at >= 0 and elapsed-turn_started_at >= RED_AFTER_TURN:
		street.set_signal(false)
	for car in traffic:
		if not car.visible:
			continue
		if car.lane == &"bay":
			var lead_clear := saw_crossing_car and crossing_car.position.x > maxf(ALLEY_CLEAR_X, bay_car.position.x)
			bay_car.pull_out(dt, bay_released, elapsed, lead_clear, turn_started_at)
			continue
		var gap := 1000.0
		var lead_holding := s2_lead_braked and is_zero_approx(s2_lead_car.cruise)
		var emergency_brake := (car == s2_lead_car and lead_holding) or (car == s2_tail_car and s2_lead_braked and not s2_tail_attacking)
		if car.lane == &"queue" and street.signal_red and car.position.x <= 18.25:
			gap = 18.25-car.position.x
		for ahead in traffic:
			if ahead == car or not ahead.visible or (ahead.lane != car.lane and not (car == s2_tail_car and ahead.lane == &"middle")):
				continue
			var separation := (ahead.position-car.position).dot(car.direction)
			if separation > 0:
				gap = minf(gap, separation-Traffic.CAR_LENGTH-1.9)
		if check_driver:
			var relative := driver.position-car.position
			var lateral := car.direction.cross(Vector3.UP)
			var player_side := absf(driver.basis.x.dot(lateral))*Driver.HALF_WIDTH + absf(driver.basis.z.dot(lateral))*Driver.HALF_LENGTH
			if relative.dot(car.direction) > 0 and absf(relative.dot(lateral)) < player_side+Driver.HALF_WIDTH+0.15:
				var player_length := absf(driver.basis.z.dot(car.direction))*Driver.HALF_LENGTH + absf(driver.basis.x.dot(car.direction))*Driver.HALF_WIDTH
				var player_gap := relative.dot(car.direction)-player_length-Traffic.CAR_LENGTH/2-1.25
				if car == oncoming_car or (car == s2_right_car and not s2_right_passed) or (car == s2_tail_car and s2_tail_attacking):
					pass
				elif car == crossing_car and (not saw_crossing_car or car.position.x < ALLEY_CLEAR_X):
					var stop_distance := car.speed*car.speed/(2.0*Traffic.BRAKE_RATE)
					var brake_trigger := stop_distance if (saw_crossing_car or driver.position.x <= 3.2) else 0.0
					emergency_brake = player_gap < brake_trigger
				elif car == s2_tail_car and s2_lead_braked and not s2_tail_attacking:
					gap = minf(gap, player_gap - 2.6)
				else:
					gap = minf(gap, player_gap)
		var hit := car.advance(dt, gap, emergency_brake)
		if hit and check_driver and hit.get_collider() == driver:
			finish_crash(car, -hit.get_normal())
			return true
		if absf(car.position.x) > 89 or car.position.z < -68:
			car.hide()
			car.collision_layer = 0
			if car.lane == &"passing":
				retire_passer.call_deferred(car)
	return false

func retire_passer(car: Traffic) -> void:
	traffic.erase(car)
	car.queue_free()
