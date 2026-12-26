extends Node3D

const Street = preload("res://scripts/street.gd")
const Driver = preload("res://scripts/driver.gd")
const Traffic = preload("res://scripts/traffic.gd")
const BayCar = preload("res://scripts/bay_car.gd")
const Hud = preload("res://scripts/hud.gd")
const PALETTE := ["#e0b45d", "#78a6a5", "#e8e5d5", "#6387a7", "#b86c57", "#93a478"]
const ALLEY_CLEAR_X := Street.ALLEY_HALF + Traffic.CAR_LENGTH/2.0
const CHECK_ZONE_Z := Street.ALLEY_CHECK_Z
const STOP_LINE_Z := 6.2
const THROUGH_LANE_Z := 2.55
const THROUGH_SPEED := 16.0
const THROUGH_SIGHT_DISTANCE := 44.0
const ONCOMING_SPEED := 24.0
const CENTERLINE_MARGIN := 0.35
const S2_CRUISE_SPEED := 60.0 / 3.6
const S2_MIN_PACE := 9.5
const S2_SAFE_LEAD_GAP := 18.0
const S2_MAX_LEAD_GAP := 38.0
const S2_LEAD_BRAKE_DELAY := 0.30
const S2_AUTO_CRUISE_TIME := 1.4
const S2_GRACE_TIME := 2.0
const S2_CHECK_ZONE_MAX_Z := 88.0
const S2_CHECK_ZONE_MIN_Z := 38.0
const S2_RIGHT_LANE_X := 4.28
const S2_DIVIDER_X := Street.S2_DIVIDER_X
const S2_RIGHT_SPEED := 21.0
const S2_RIGHT_BLIND_SPEED := 24.0
const S3_LEFT_DUR := 6.8
const S3_THROUGH_DUR := 5.0
const S3_GREEN_DUR := 8.5
const S3_CYCLE_DUR := S3_LEFT_DUR + S3_THROUGH_DUR + S3_GREEN_DUR
const S3_BLINK_TAIL := 2.7
const S3_YELLOW_TAIL := 1.3
const S3_SAFE_TAIL_MARGIN := 1.1
const S3_LEFT_STOP_DIST := 35.8
const S3_THROUGH_STOP_X := -10.2
const S3_SOUTH_STOP_Z := -20.8
const S4_TRAFFIC_SPEED := 17.5
const S4_ACCEL_RATE := 4.4
const S4_TRIGGER_SPEED := 13.4
const S4_GRANNY_START_X := 4.88
const S4_GRANNY_CLEAR_X := -0.15
const S4_GRANNY_STOP_X := -8.8
const S4_HAZARD_WINDOW := 0.95
const S5_TRAFFIC_SPEED := 14.0
const S5_PACE_GRACE := 3.6
const S5_MIN_EARLY_SPEED := 5.8
const S5_LEAD_TRIGGER_Z := 75.5
const S5_STRAGGLER_START_X := 4.45
const S5_STRAGGLER_CLEAR_X := 0.10
const S5_STRAGGLER_STOP_X := -12.5
const ShortRules = preload("res://scripts/short_rules.gd")
var short_rules: ShortRules
const Shorts = preload("res://scripts/short_stages.gd")
const Crossing = preload("res://scripts/crossing.gd")
var crossing: Crossing
const Catalog = preload("res://scripts/course_catalog.gd")
const HOME_INDEX := Catalog.Home.HOME_INDEX
const Route = preload("res://scripts/dongtan_route.gd")
const Course = preload("res://scripts/drive_course.gd")
var course: Course
var practice_mode:=false
var last_short := 0
var last_course: int=Catalog.COURSES[0].stages[0]
enum State { MENU, DRIVING, PAUSED, CRASHED, CLEAR }

const Profile = preload("res://scripts/profile.gd")
const Recorder = preload("res://scripts/recorder.gd")
const Soundscape = preload("res://scripts/soundscape.gd")
var profile := Profile.new()
var recorder := Recorder.new()
var sound := Soundscape.new()
var mouse_yaw := 0.0
var mouse_drag := false
var report := {}
var pending: Tween
var orbit_clock := 0.0
var replay_view := 1
const RESTART_HOLD_SECONDS := 1.0
var restart_elapsed := -1.0
var glance_keys := {}
var state := State.MENU:
	set(value):
		if state != value: cancel_restart()
		state = value
var stage := 0
var preferred_view := 0
var street: Street
var driver: Driver
var traffic: Array[Traffic] = []
@onready var road: TextureRect = $Road
@onready var world_view: SubViewport = $Road/World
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
var manual_pedal := false
var s2_tail_attacking := false
var s2_right_started := false
var s2_saw_right := false
var s2_saw_right_at := -1.0
var s2_right_passed := false
var s2_lead_braked := false
var s2_lead_braked_at := -1.0
var s2_gap_at_brake := 0.0
var s2_lead_stop_z := 0.0
var s3_cycle_time := 0.0
var s3_entered_ramp := false
var s3_safe_committed := false
var s3_hazard_triggered := false
var s3_hazard_reason := &""
var s3_hazard_car: Traffic
var s3_ambush_car: Traffic
var s3_left_curve: Curve2D
var s3_left_len := 0.0
var s3_left_cars: Array[Traffic] = []
var s3_left_dists: Array[float] = []
var s3_left_blinkers: Array = []
var s3_through_cars: Array[Traffic] = []
var s3_south_cars: Array[Traffic] = []
var s3_walkers: Array[Node3D] = []
var s3_walker_legs: Array = []
var s4_opposing_cars: Array[Traffic] = []
var s4_tail_car: Traffic
var s4_granny: CharacterBody3D
var s4_granny_rig: Node3D
var s4_granny_limbs: Array[Node3D] = []
var s4_granny_active := false
var s4_granny_done := false
var s4_granny_cleared := false
var s4_granny_mode := &""
var s4_granny_z := 0.0
var s4_granny_speed := 2.0
var s4_granny_phase := 0.0
var s4_granny_trigger_speed := 0.0
var s4_granny_trigger_dist := 0.0
var s4_granny_trigger_at := -1.0
var s4_brake_started_at := -1.0
var s4_hazard_warned := false
var s4_tail_attacking := false
var s4_stale_hazard_fail := false
var s4_yielded := false
var s4_no_yield_fail := false
var s5_tail_car: Traffic
var s5_oncoming_car: Traffic
var s5_oncoming_triggered := false
var s5_tail_attacking := false
var s5_lead_pack: Array[Dictionary] = []
var s5_lead_active := false
var s5_lead_cleared := false
var s5_lead_speed := 4.7
var s5_straggler: CharacterBody3D
var s5_straggler_data: Dictionary = {}
var s5_straggler_active := false
var s5_straggler_done := false
var s5_straggler_cleared := false
var s5_straggler_speed := 4.2
var s5_straggler_trigger_speed := 0.0
var s5_yielded := false
var s5_no_yield_fail := false
var hazard_enabled_at := -10.0
const RED_AFTER_TURN := 6.8

func resize_road() -> void:
	# The road keeps its original camera aspect. Render at the actual window scale.
	var window := get_window()
	if DisplayServer.get_name()=="headless" or window.content_scale_size == Vector2i.ZERO: return
	var ratio := Vector2(window.size) / Vector2(window.content_scale_size)
	var pixels := Vector2i((road.size * minf(ratio.x,ratio.y)).round())
	if pixels.x > 0 and pixels.y > 0: world_view.size = pixels

func _ready() -> void:
	if DisplayServer.get_name()!="headless" and not OS.has_feature("web"):
		get_tree().auto_accept_quit=false
	profile.read()
	road.texture = world_view.get_texture()
	get_viewport().size_changed.connect(resize_road)
	resize_road()
	world_view.add_child(sound)
	hud.profile = profile
	hud.short_requested.connect(func(): show_menu(last_short))
	hud.menu_switch_requested.connect(switch_menu)
	hud.options_closed.connect(apply_settings)
	hud.replay_requested.connect(start_replay)
	hud.rewind_requested.connect(rewind)
	hud.replay_action.connect(replay_command)
	hud.replay_seek.connect(seek_replay)
	hud.retry_pressed.connect(func(): begin(stage))
	hud.practice_requested.connect(revisit)
	hud.mode_requested.connect(select_course_mode)
	world_view.add_child(preview)
	add_child(hud)
	hud.stage_chosen.connect(show_menu)
	hud.primary_pressed.connect(primary)
	hud.menu_pressed.connect(func(): show_menu(stage))
	hud.pause_pressed.connect(toggle_pause)
	hud.camera_pressed.connect(func(): change_view(preferred_view+1))
	hud.hazard_pressed.connect(toggle_hazards)
	show_menu(0)

func load_stage(index: int) -> void:
	cancel_restart()
	if pending and pending.is_valid(): pending.kill()
	report.clear()
	sound.activate(false)
	sound.station_course=Catalog.DIRECTIONS.has(index)
	crossing=null
	mouse_drag=false
	mouse_yaw=0
	recorder=Recorder.new()
	if street:
		world_view.remove_child(street)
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
	manual_pedal = false
	s2_tail_attacking = false
	s2_right_started = false
	s2_saw_right = false
	s2_saw_right_at = -1.0
	s2_right_passed = false
	s2_lead_braked = false
	s2_lead_braked_at = -1.0
	s2_gap_at_brake = 0.0
	s2_lead_stop_z = 0.0
	s3_cycle_time = 0.0
	s3_entered_ramp = false
	s3_safe_committed = false
	s3_hazard_triggered = false
	s3_hazard_reason = &""
	s3_hazard_car = null
	s3_ambush_car = null
	s3_left_curve = null
	s3_left_len = 0.0
	s3_left_cars.clear()
	s3_left_dists.clear()
	s3_left_blinkers.clear()
	s3_through_cars.clear()
	s3_south_cars.clear()
	s3_walkers.clear()
	s3_walker_legs.clear()
	s4_opposing_cars.clear()
	s4_tail_car = null
	s4_granny = null
	s4_granny_rig = null
	s4_granny_limbs.clear()
	s4_granny_active = false
	s4_granny_done = false
	s4_granny_cleared = false
	s4_granny_mode = &""
	s4_granny_z = 0.0
	s4_granny_speed = 2.0
	s4_granny_phase = 0.0
	s4_granny_trigger_speed = 0.0
	s4_granny_trigger_dist = 0.0
	s4_granny_trigger_at = -1.0
	s4_brake_started_at = -1.0
	s4_hazard_warned = false
	s4_tail_attacking = false
	s4_stale_hazard_fail = false
	s4_yielded = false
	s4_no_yield_fail = false
	s5_tail_car = null
	s5_oncoming_car = null
	s5_oncoming_triggered = false
	s5_tail_attacking = false
	s5_lead_pack.clear()
	s5_lead_active = false
	s5_lead_cleared = false
	s5_lead_speed = 4.7
	s5_straggler = null
	s5_straggler_data = {}
	s5_straggler_active = false
	s5_straggler_done = false
	s5_straggler_cleared = false
	s5_straggler_speed = 4.2
	s5_straggler_trigger_speed = 0.0
	s5_yielded = false
	s5_no_yield_fail = false
	hazard_enabled_at = -10.0
	stage = index
	elapsed = 0
	used_right_lane = stage in [0,3,4,Shorts.CROSSING]
	turned = false
	course=null
	if Catalog.DIRECTIONS.has(stage):
		last_course=stage
		course=Catalog.DIRECTIONS[stage].world.new()
	# Keep the original project name and user:// profile location.
	get_window().title="일반 코스 · Accident Befree" if course else ProjectSettings.get_setting("application/config/name")
	if stage==Shorts.CROSSING:
		crossing=Crossing.new()
		street=crossing.road
	else:
		street=course if course else Street.new()
	world_view.add_child(street)
	street.build(stage)
	# Stationary queue trim can share the static scenery batches. Keep the
	# articulated pedestrian and player car out of those batches.
	if crossing: crossing.populate_queue(traffic)
	street.finish_world(profile.values.economy)
	driver = Driver.new()
	street.add_child(driver)
	driver.position = street.start
	driver.apply_ground(street.height_at(driver.position), street.slope_pitch_at(driver.position, driver.rotation.y))
	if stage == 3:
		driver.accel_rate = S4_ACCEL_RATE
	driver.set_headlights(stage == 3)
	driver.set_hazards(false)
	short_rules = null if course else ShortRules.new()
	driver.short_drive = course == null
	driver.long_approach = stage == 1
	apply_settings()
	if course: return
	if crossing:
		crossing.start_walk()
		return
	if stage == 0:
		street.set_signal(false)
		prepare_inbound_car()
		bay_car = BayCar.new()
		street.add_child(bay_car)
		bay_car.prepare(Color(PALETTE[1]))
		traffic.append(bay_car)
		ambient_opposing = add_car(Vector3(63, 0, -2.55), Vector3.LEFT, 7.0, 2, &"opposing")
	elif stage == 1:
		add_car(Vector3(0, 0, -39.0), Vector3.FORWARD, 0.0, 0, &"middle")
		s2_lead_car = add_car(Vector3(0, 0, Street.S2_START_Z - 14.5), Vector3.FORWARD, S2_CRUISE_SPEED, 1, &"middle")
		s2_lead_car.brake_rate = 15.0
		# Make the actual high-mounted stop light legible at the starting distance.
		s2_lead_car.lamps[0].scale = Vector3(.64,.054,.072)
		for i in [1,3]: s2_lead_car.lamps[i].scale.y = .091
		prepare_s2_right_car()
		add_car(Vector3(-4.28, 0, Street.S2_START_Z - 10.0), Vector3.FORWARD, S2_CRUISE_SPEED - 1.0, 2, &"left")
		s2_tail_car = add_car(Vector3(0, 0, Street.S2_START_Z + 18.5), Vector3.FORWARD, S2_CRUISE_SPEED, 5, &"tail")
	elif stage == 2:
		setup_stage3()
	elif stage == 3:
		setup_stage4()
	else:
		setup_stage5()
	prepare_oncoming_car()

func add_car(at: Vector3, direction: Vector3, pace: float, color_index: int, lane: StringName) -> Traffic:
	var car := Traffic.new()
	street.add_child(car)
	car.setup(at, direction, pace, Color(PALETTE[color_index]), lane)
	traffic.append(car)
	# A blind entry can schedule another through car after a long wait at the line.
	if not recorder.frames.is_empty(): recorder.actors.append(car)
	return car

func switch_menu() -> void:
	if state!=State.MENU or hud.settings_open: return
	show_menu(last_short if course else last_course)

func choose_direction(slot: int) -> void:
	var choices:=Catalog.directions(stage)
	if slot>=0 and slot<choices.size() and choices[slot]!=stage:
		show_menu(choices[slot])

func show_menu(index: int) -> void:
	if index not in Shorts.IDS and not Catalog.DIRECTIONS.has(index): return
	state = State.MENU
	if index in Shorts.IDS: last_short=index
	load_stage(index)
	driver.exterior.visible = true
	driver.cockpit.visible = false
	orbit_clock=0.0
	preview.projection=Camera3D.PROJECTION_PERSPECTIVE
	preview.fov=43
	preview.near=.08
	preview.far=230.0
	menu_camera()
	preview.make_current()
	hud.show_menu(stage,course.route if course else null,practice_mode)

func select_course_mode(practice: bool) -> void:
	if state!=State.MENU or not course or hud.settings_open: return
	practice_mode=practice
	hud.show_course_mode(practice)

func menu_camera() -> void:
	var base := street.start
	var orbit := sin(orbit_clock*.17)*.23
	var offset := Vector3(-1.86+orbit,1.52+sin(orbit_clock*.16)*.12,6.1)
	if stage in [1,3,4]: offset.x=-2.45+orbit
	if crossing: offset=Vector3(-2.05+orbit,2.12,7.1)
	if course: offset=Vector3(-3.1+orbit,2.35,7.4)
	if stage==2: offset.x=-2.0+orbit
	preview.position=base+offset
	preview.look_at(base+Vector3(-.86,1.22,-1.7))
	preview.h_offset=-.56

func apply_settings() -> void:
	var cfg := profile.values
	sound.volume=cfg.volume
	if not driver: return
	driver.sensitivity=cfg.sensitivity
	driver.field_of_view=cfg.fov
	driver.eye_offset=cfg.height
	driver.comfort=cfg.motion
	driver.low_quality=cfg.economy
	driver.camera.fov=driver.field_of_view if driver.active_view==0 else 59
	var aa := Viewport.MSAA_DISABLED if cfg.economy else Viewport.MSAA_4X
	if world_view.msaa_3d!=aa: world_view.msaa_3d=aa

func begin(index: int,run_seed:=-1) -> void:
	if index not in Shorts.IDS and not Catalog.DIRECTIONS.has(index): return
	load_stage(index)
	state = State.DRIVING
	if course:
		course.configure_practice(practice_mode,randi() if run_seed<0 else run_seed)
		course.populate(self)
	if stage == 1 or crossing:
		driver.start_cruise(Crossing.START_SPEED if crossing else S2_CRUISE_SPEED)
	driver.set_view(preferred_view)
	recorder.bind(self)
	recorder.capture(self,true)
	sound.activate(true)
	hud.show_drive(stage,driver.panel,street)
	update_hud()

func primary() -> void:
	if hud.settings_open: return
	if recorder.active:
		stop_replay()
		return
	match state:
		State.MENU, State.CRASHED:
			begin(stage)
		State.CLEAR:
			if course:
				show_menu(stage)
			elif stage != Shorts.IDS.back():
				begin(Shorts.adjacent(stage,1))
			else:
				show_menu(0)
		State.PAUSED:
			toggle_pause()

func change_view(index: int) -> void:
	if state == State.DRIVING:
		preferred_view = posmod(index, Driver.CAMERA_NAMES.size())
		driver.set_view(preferred_view)
		update_hud()

func toggle_hazards() -> void:
	if state == State.DRIVING:
		driver.toggle_hazards()
		hazard_enabled_at = elapsed if driver.hazards_on else -10.0
		update_hud()

func revisit(section: String) -> void:
	if state!=State.PAUSED or not recorder.practice_frames.has(section): return
	recorder.revisit(self,section)
	driver.set_view(preferred_view)
	driver.update_camera(0,0,true)
	toggle_pause()

func toggle_pause() -> void:
	if state == State.DRIVING:
		state = State.PAUSED
		sound.activate(false)
		mouse_drag=false
		mouse_yaw=0
		hud.show_result("잠시 정차", "Enter 또는 Esc를 누르면 주행을 이어갑니다.", "계속 주행", false, true, recorder.practice_frames.keys())
	elif state == State.PAUSED:
		state = State.DRIVING
		sound.activate(true)
		hud.resume_drive()
		update_hud()

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_inside_tree():
		# Give the mixer a final buffer to release active loops before destroying the scene.
		sound.shutdown()
		set_physics_process(false)
		get_tree().create_timer(.12,true,false,true).timeout.connect(get_tree().quit)
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		glance_keys.clear()
		cancel_restart()
		if state == State.DRIVING: toggle_pause()

func browse_step(step: int) -> void:
	if not course:
		show_menu(Shorts.adjacent(stage,step))

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and event.pressed and state==State.DRIVING:
		mouse_drag=true
	if event is InputEventMouseMotion and mouse_drag and state==State.DRIVING:
		mouse_yaw=clampf(mouse_yaw+event.relative.x*.0035,-1.38,1.38)
		driver.free_pitch=clampf(driver.free_pitch-event.relative.y*.002,-.33,.32)
	if event is InputEventJoypadButton and event.pressed and not hud.settings_open:
		if recorder.active:
			match event.button_index:
				JOY_BUTTON_A: replay_command("pause")
				JOY_BUTTON_B: stop_replay()
				JOY_BUTTON_X: rewind()
				JOY_BUTTON_Y: replay_command("view")
				JOY_BUTTON_DPAD_LEFT: replay_command("back")
				JOY_BUTTON_DPAD_RIGHT: replay_command("ahead")
			return
		if state==State.MENU and event.button_index in [JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_UP]:
			if course: select_course_mode(not practice_mode)
			else: browse_step(1 if event.button_index==JOY_BUTTON_DPAD_DOWN else -1)
		elif state==State.MENU and course and event.button_index in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
			var choices:=Catalog.directions(stage)
			var step:=-1 if event.button_index==JOY_BUTTON_LEFT_SHOULDER else 1
			choose_direction(posmod(choices.find(stage)+step,choices.size()))
		elif state==State.MENU and event.button_index in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]:
			switch_menu()
		elif state==State.DRIVING and event.button_index in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]:
			driver.signal_turn(1 if event.button_index==JOY_BUTTON_DPAD_RIGHT else -1)
		elif state==State.PAUSED and event.button_index==JOY_BUTTON_B: show_menu(stage)
		elif state in [State.CLEAR,State.CRASHED] and event.button_index==JOY_BUTTON_Y: start_replay()
		elif state==State.CRASHED and event.button_index==JOY_BUTTON_X: rewind()
		elif event.button_index==JOY_BUTTON_START: toggle_pause()
		elif event.button_index==JOY_BUTTON_A:
			if state==State.DRIVING: toggle_hazards()
			else: primary()
		elif event.button_index==JOY_BUTTON_Y: change_view(preferred_view+1)
		elif event.button_index==JOY_BUTTON_B and state==State.MENU: browse_step(1)
		elif event.button_index==JOY_BUTTON_BACK and state==State.DRIVING: begin(stage)

func cancel_restart() -> void:
	if restart_elapsed < 0: return
	restart_elapsed = -1.0
	hud.set_restart_progress(0.0)

func _input(event: InputEvent) -> void:
	# A drag can end over a HUD control that consumes the release.
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and not event.pressed:
		mouse_drag=false
		mouse_yaw=0
	if not event is InputEventKey or event.echo: return
	var key: Key = event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
	# Some browser/IME combinations only report the logical name for non-printable keys.
	if event.keycode in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER,KEY_F1,KEY_BACKSPACE]: key=event.keycode
	# A glance cancels a pending restart. Releasing it must not re-arm Backspace.
	if key in [KEY_Q,KEY_E]:
		if event.pressed:
			glance_keys[key] = true
			cancel_restart()
		else: glance_keys.erase(key)
	if key == KEY_BACKSPACE:
		get_viewport().set_input_as_handled()
		if not event.pressed:
			cancel_restart()
		elif state in [State.DRIVING,State.CRASHED,State.CLEAR] and not hud.settings_open \
				and glance_keys.is_empty() and not (event.ctrl_pressed or event.alt_pressed or event.meta_pressed or event.shift_pressed):
			restart_elapsed = 0.0
		return
	if not event.pressed or event.ctrl_pressed or event.alt_pressed or event.meta_pressed: return
	if key in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER,KEY_F1]:
		get_viewport().set_input_as_handled()
	if hud.settings_open:
		if key==KEY_ESCAPE: hud.close_settings()
		return
	if recorder.active:
		match key:
			KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER,KEY_P: stop_replay()
			KEY_SPACE: replay_command("pause")
			KEY_LEFT: replay_command("back")
			KEY_RIGHT: replay_command("ahead")
			KEY_C: replay_command("view")
			KEY_1,KEY_2,KEY_3:
				replay_view=key-KEY_1
				driver.set_view(replay_view)
			KEY_T: rewind()
		return
	if key == KEY_ESCAPE:
		if state in [State.CRASHED,State.CLEAR]: show_menu(stage)
		else: toggle_pause()
	elif key in [KEY_ENTER,KEY_KP_ENTER]: primary()
	elif key==KEY_P and state in [State.CRASHED,State.CLEAR]: start_replay()
	elif key==KEY_P and state in [State.DRIVING,State.PAUSED]: toggle_pause()
	elif key==KEY_T and state==State.CRASHED: rewind()
	elif state==State.MENU:
		match key:
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6:
				if not course: show_menu(Shorts.IDS[key-KEY_1])
				else: choose_direction(key-KEY_1)
			KEY_UP,KEY_LEFT:
				if course: select_course_mode(not practice_mode)
				else: browse_step(-1)
			KEY_DOWN,KEY_RIGHT:
				if course: select_course_mode(not practice_mode)
				else: browse_step(1)
			KEY_PAGEUP,KEY_PAGEDOWN:
				if course:
					var target:=Catalog.adjacent_stage(stage,-1 if key==KEY_PAGEUP else 1)
					if target!=stage: show_menu(target)
			KEY_N: switch_menu()
			KEY_O: hud.show_settings()
	elif state==State.DRIVING:
		match key:
			KEY_C: change_view(preferred_view+1)
			KEY_F: toggle_hazards()
			KEY_1,KEY_2,KEY_3: change_view(key-KEY_1)
			KEY_Z: driver.signal_turn(-1)
			KEY_X: driver.signal_turn(1)
			KEY_H: sound.cue("horn",.44)
			KEY_M: hud.toggle_map()
			KEY_F1: hud.help_visible()

func _physics_process(dt: float) -> void:
	if restart_elapsed >= 0:
		restart_elapsed += dt
		if restart_elapsed >= RESTART_HOLD_SECONDS:
			begin(stage)
			return
		hud.set_restart_progress(restart_elapsed / RESTART_HOLD_SECONDS)
	if recorder.active:
		step_replay(dt)
		return
	if state == State.MENU:
		orbit_clock+=dt
		menu_camera()
		return
	if state != State.DRIVING: return
	var gas := pressed(KEY_W) or pressed(KEY_UP)
	var service := pressed(KEY_S) or pressed(KEY_DOWN)
	var turn := float(pressed(KEY_D) or pressed(KEY_RIGHT)) - float(pressed(KEY_A) or pressed(KEY_LEFT))
	var glance := float(pressed(KEY_E)) - float(pressed(KEY_Q))
	var hard := pressed(KEY_SPACE)
	driver.analog_gas=1.0
	driver.analog_brake=1.0
	var pads:=Input.get_connected_joypads()
	if not pads.is_empty():
		var pad:=pads[0]
		var axis:=Input.get_joy_axis(pad,JOY_AXIS_LEFT_X)
		if is_zero_approx(turn) and absf(axis)>.12: turn=signf(axis)*(absf(axis)-.12)/.88
		if is_zero_approx(glance):
			var head:=Input.get_joy_axis(pad,JOY_AXIS_RIGHT_X)
			if absf(head)>.14: glance=head
			if Input.is_joy_button_pressed(pad,JOY_BUTTON_LEFT_SHOULDER): glance=-1
			if Input.is_joy_button_pressed(pad,JOY_BUTTON_RIGHT_SHOULDER): glance=1
		hard=hard or Input.is_joy_button_pressed(pad,JOY_BUTTON_B)
		var rt:=Input.get_joy_axis(pad,JOY_AXIS_TRIGGER_RIGHT)
		var lt:=Input.get_joy_axis(pad,JOY_AXIS_TRIGGER_LEFT)
		if not gas and rt>.05:
			driver.analog_gas=rt
			gas=true
		if not service and lt>.05:
			driver.analog_brake=lt
			service=true
	if mouse_drag: glance=mouse_yaw
	else: driver.free_pitch=move_toward(driver.free_pitch,0.0,dt*1.9)
	simulate(dt,gas,service,hard,turn,glance)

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

# Start the lead car's stop from the first actual sight of the
# passing car. Looking forward again never cancels or restarts the countdown.
func observe_stage2_right() -> void:
	if s2_saw_right or not s2_right_car.visible or used_right_lane: return
	if driver.active_view != 0 or driver.look_yaw > deg_to_rad(-28.0): return
	var target := s2_right_car.global_position + Vector3.UP * .74
	var mirror := driver.mirrors[1].get_camera_3d()
	var glass := driver.cockpit.get_node("RightMirror/Glass") as MeshInstance3D
	var in_mirror := driver.camera.is_position_in_frustum(glass.global_position) and mirror.is_position_in_frustum(target)
	if not in_mirror and not driver.camera.is_position_in_frustum(target): return
	s2_saw_right = true
	s2_saw_right_at = elapsed
	s2_gap_at_brake = driver.position.z - s2_lead_car.position.z
	s2_tail_attacking = false
	recorder.checked_right = true

func stage2_start_braking() -> void:
	if s2_lead_braked or not s2_saw_right: return
	if elapsed - s2_saw_right_at < S2_LEAD_BRAKE_DELAY - .00001: return
	s2_lead_braked = true
	s2_lead_braked_at = elapsed
	s2_lead_stop_z = s2_lead_car.position.z
	s2_lead_car.cruise = 0.0
	s2_lead_car.set_braking(true)
	recorder.danger_at = elapsed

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
			observe_stage2_right()
	elif s2_saw_right and not s2_right_passed:
		var pass_speed := maxf(S2_RIGHT_SPEED, forward_speed + 13.0)
		s2_right_car.cruise = pass_speed
		s2_right_car.speed = maxf(s2_right_car.speed, pass_speed)
		if s2_right_car.position.z < pos.z - Traffic.CAR_LENGTH - 0.5:
			s2_right_passed = true
	stage2_start_braking()
	if not s2_lead_braked:
		s2_lead_car.cruise = S2_CRUISE_SPEED
	else:
		var easing_forward := s2_gap_at_brake >= S2_SAFE_LEAD_GAP and s2_right_passed and is_zero_approx(driver.speed) and elapsed - s2_lead_braked_at >= 2.2 and s2_lead_car.position.z > maxf(6.5, s2_lead_stop_z - 5.5)
		if easing_forward:
			s2_lead_car.cruise = 4.5
		else:
			s2_lead_car.cruise = 0.0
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
		var desired_tail := clampf(forward_speed + (tail_gap - 15.5) * 0.65, 6.0, S2_CRUISE_SPEED + 1.5)
		s2_tail_car.cruise = desired_tail
	var actively_merging := s2_saw_right and s2_right_passed and right_x >= S2_DIVIDER_X + 0.4
	if not used_right_lane and not actively_merging and pos.x < S2_DIVIDER_X and pos.z <= Street.S2_MERGE_DEADLINE_Z:
		finish_missed_merge()

func setup_stage4() -> void:
	var opp_specs := [
		[-1.95, 22.0, 14.2, 2],
		[-5.35, -34.0, 12.8, 3],
		[-1.95, 96.0, 14.8, 0],
	]
	for spec: Array in opp_specs:
		var car := add_car(Vector3(spec[0], 0.0, spec[1]), Vector3.BACK, spec[2], spec[3], &"s4_opp")
		for side: float in [-1.0, 1.0]:
			var head := Street.Art.box(car, Vector3(side * 0.60, 0.77, -2.05), Vector3(0.47, 0.17, 0.06), Color.WHITE)
			head.material_override = Street.Art.emissive(Color("#fff2c9"), 3.2)
			var tail := Street.Art.box(car, Vector3(side * 0.61, 0.76, 2.06), Vector3(0.43, 0.15, 0.05), Color.WHITE)
			tail.material_override = Street.Art.emissive(Color("#e8382c"), 1.55)
		s4_opposing_cars.append(car)
	s4_tail_car = add_car(Vector3(Street.S4_LANE_X, 0.0, Street.S4_START_Z + 22.0), Vector3.FORWARD, 0.0, 2, &"s4_tail")
	s4_tail_car.cruise = S4_TRAFFIC_SPEED
	for side: float in [-1.0, 1.0]:
		var head := Street.Art.box(s4_tail_car, Vector3(side * 0.60, 0.77, -2.05), Vector3(0.47, 0.17, 0.06), Color.WHITE)
		head.material_override = Street.Art.emissive(Color("#fff2c9"), 3.2)
		var tail := Street.Art.box(s4_tail_car, Vector3(side * 0.61, 0.76, 2.06), Vector3(0.43, 0.15, 0.05), Color.WHITE)
		tail.material_override = Street.Art.emissive(Color("#e8382c"), 1.55)
	build_s4_granny()

func build_s4_granny() -> void:
	var body := CharacterBody3D.new()
	body.collision_layer = 0
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.56, 1.48, 0.56)
	var hit := CollisionShape3D.new()
	hit.shape = shape
	hit.position.y = 0.74
	body.add_child(hit)
	var rig := Node3D.new()
	rig.rotation.x = -0.24
	body.add_child(rig)
	var coat := Color("#171b22")
	var pants := Color("#111319")
	var scarf := Color("#27242a")
	var hair := Color("#302e32")
	var perm_top := Color("#4b494f")
	var skin := Color("#917869")
	var bag_tint := Color("#1d2621")
	# Hunched short torso, padded quilted vest, scarf, and permed bob head
	Street.Art.oval(rig, Vector3(0.0, 0.88, 0.0), Vector3(0.48, 0.61, 0.306), coat)
	Street.Art.oval(rig, Vector3(0.0, 0.71, 0.02), Vector3(0.44, 0.16, 0.30), coat.darkened(0.08))
	Street.Art.oval(rig, Vector3(0.0, 1.15, -0.02), Vector3(0.30, 0.10, 0.24), scarf)
	var head := Node3D.new()
	head.position = Vector3(0.0, 1.31, -0.05)
	head.rotation.x = 0.18
	rig.add_child(head)
	Street.Art.oval(head, Vector3(0.0, 0.0, -0.02), Vector3(0.24, 0.285, 0.236), skin)
	Street.Art.oval(head,Vector3(0,-.015,-.136),Vector3(.06,.062,.057),skin)
	Street.Art.oval(head, Vector3(0.0, 0.07, 0.01), Vector3(0.27, 0.17, 0.26), hair)
	Street.Art.oval(head, Vector3(0.0, 0.14, 0.02), Vector3(0.23, 0.09, 0.22), perm_top)
	Street.Art.oval(head, Vector3(0.0, 0.04, 0.12), Vector3(0.25, 0.16, 0.11), hair)
	var limbs: Array[Node3D] = []
	for side: float in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.11, 0.64, 0.0)
		rig.add_child(leg)
		Street.Art.oval(leg, Vector3(0.0, -0.29, 0.0), Vector3(0.14, 0.58, 0.15), pants)
		Street.Art.oval(leg, Vector3(0.0, -0.59, -0.05), Vector3(0.14, 0.09, 0.24), Color("#18191e"))
		limbs.append(leg)
	for side: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.27, 1.05, -0.01)
		rig.add_child(arm)
		Street.Art.oval(arm, Vector3(0.0, -0.14, 0.02), Vector3(0.12, 0.30, 0.12), coat.lightened(0.04))
		# Bent forearm angled forward for brisk power-walking pump
		Street.Art.oval(arm, Vector3(0.0, -0.27, -0.13), Vector3(0.11, 0.11, 0.28), coat.lightened(0.06))
		Street.Art.oval(arm, Vector3(0.0, -0.27, -0.28), Vector3(0.09, 0.09, 0.09), skin)
		if side > 0.0:
			Street.Art.oval(arm, Vector3(0.03, -0.45, -0.22), Vector3(0.10, 0.28, 0.24), bag_tint)
		limbs.append(arm)
	body.position = Vector3(S4_GRANNY_START_X, 0.0, Street.S4_GAPS[0])
	body.rotation.y = PI * 0.5
	body.hide()
	street.add_child(body)
	s4_granny = body
	s4_granny_rig = rig
	s4_granny_limbs = limbs

func s4_launch_granny(gz: float, fwd_speed: float, bumper_dist: float, mode: StringName) -> void:
	s4_granny_active = true
	s4_granny_mode = mode
	s4_granny_z = gz
	s4_granny_trigger_speed = fwd_speed
	s4_granny_trigger_dist = bumper_dist
	s4_granny_trigger_at = elapsed
	var est_v := minf(S4_TRAFFIC_SPEED, fwd_speed + 0.65) if mode == &"speed" else maxf(fwd_speed, 4.5)
	var tta := maxf(0.85, (bumper_dist - 0.30) / est_v)
	s4_granny_speed = clampf((S4_GRANNY_START_X - (Street.S4_LANE_X - 0.15)) / tta, 1.75, 2.38)
	s4_granny.position = Vector3(S4_GRANNY_START_X, 0.0, gz)
	s4_granny_rig.position = Vector3.ZERO
	s4_granny_rig.rotation = Vector3(-0.24, 0.0, 0.0)
	s4_granny.collision_layer = 2
	s4_granny.show()

func update_stage4_encounter() -> void:
	var pos := driver.position
	var bumper_z := pos.z - Driver.HALF_LENGTH
	var fwd_speed := maxf(0.0, -driver.velocity.z)
	if not s4_granny_active:
		if fwd_speed >= S4_TRIGGER_SPEED:
			var desired := clampf(fwd_speed * 1.56, 20.6, 27.4)
			for gz: float in Street.S4_GAPS:
				var dist := bumper_z - gz
				if dist <= desired and dist >= desired - 3.6:
					s4_launch_granny(gz, fwd_speed, dist, &"speed")
					break
		if not s4_granny_active:
			var last_gz: float = Street.S4_GAPS[Street.S4_GAPS.size() - 1]
			var last_dist := bumper_z - last_gz
			var fallback_desired := clampf(maxf(fwd_speed, 5.5) * 1.56, 10.5, 22.0)
			if fwd_speed > 0.25 and last_dist <= fallback_desired and last_dist >= 2.5:
				s4_launch_granny(last_gz, fwd_speed, last_dist, &"fallback")
		return
	if s4_brake_started_at < 0.0 and (driver.braking or driver.speed <= s4_granny_trigger_speed - 1.8 or (absf(driver.speed) < 3.5 and bumper_z > s4_granny_z)):
		s4_brake_started_at = elapsed
	if s4_brake_started_at >= 0.0 and not s4_tail_attacking and not s4_hazard_warned:
		var fresh_hazard := driver.hazards_on and (hazard_enabled_at >= s4_granny_trigger_at - 1.5 or hazard_enabled_at >= s4_brake_started_at - 3.0)
		if fresh_hazard:
			s4_hazard_warned = true
		elif elapsed - s4_brake_started_at >= S4_HAZARD_WINDOW:
			s4_tail_attacking = true
			s4_stale_hazard_fail = driver.hazards_on
	if not s4_yielded and bumper_z > s4_granny_z + 0.25 and absf(driver.speed) < 1.1:
		s4_yielded = true
	if not s4_granny_cleared and s4_granny.position.x <= S4_GRANNY_CLEAR_X:
		s4_granny_cleared = true
	if bumper_z < s4_granny_z - 0.15 and (not s4_yielded or not s4_granny_cleared):
		finish_s4_no_yield()

func advance_stage4_world(dt: float, check_driver: bool) -> bool:
	street.set_s4_hazards(fmod(elapsed, 0.92) < 0.46)
	var granny_west := s4_granny_active and not s4_granny_done and s4_granny.position.x < 1.1 and s4_granny.position.x > -7.2
	for car in s4_opposing_cars:
		var gap := 1000.0
		if granny_west and car.position.z < s4_granny_z - 1.2:
			gap = (s4_granny_z - 4.4) - car.position.z
		car.advance(dt, gap, gap < 9.0)
		if car.position.z > 148.0:
			car.position.z = -58.0
			car.speed = car.cruise
	if check_driver and s4_tail_car:
		var sep := s4_tail_car.position.z - driver.position.z
		var bumper_gap := sep - (Driver.HALF_LENGTH + Traffic.CAR_LENGTH * 0.5)
		var tail_hit: KinematicCollision3D = null
		if s4_tail_attacking:
			var chase := maxf(23.5, driver.speed + 16.5)
			s4_tail_car.cruise = chase
			s4_tail_car.speed = move_toward(s4_tail_car.speed, chase, 36.0 * dt)
			s4_tail_car.set_braking(false)
			tail_hit = s4_tail_car.move_and_collide(Vector3.FORWARD * s4_tail_car.speed * dt)
		elif s4_brake_started_at >= 0.0 and not s4_hazard_warned:
			# Trailing car closes in steadily until the player flashes hazards or the grace window expires.
			var keep_gap := 7.2
			var closing := maxf(driver.speed + 7.5, s4_granny_trigger_speed)
			var step := minf(closing * dt, maxf(0.0, bumper_gap - keep_gap))
			s4_tail_car.speed = step / maxf(dt, 0.0001)
			s4_tail_car.set_braking(false)
			if step > 0.0001:
				tail_hit = s4_tail_car.move_and_collide(Vector3.FORWARD * step)
		elif s4_hazard_warned and not (s4_granny_cleared and driver.speed > 4.0 and bumper_gap > 10.0):
			var stop_margin := maxf(0.0, bumper_gap - 2.45)
			var decel := maxf(Traffic.BRAKE_RATE * 1.4, (s4_tail_car.speed * s4_tail_car.speed) / maxf(2.0 * stop_margin, 0.35))
			s4_tail_car.speed = move_toward(s4_tail_car.speed, 0.0, decel * dt)
			var step := minf(s4_tail_car.speed * dt, stop_margin)
			s4_tail_car.set_braking(true)
			if step > 0.0001:
				tail_hit = s4_tail_car.move_and_collide(Vector3.FORWARD * step)
		else:
			var desired_tail := clampf(driver.speed + (sep - 22.0) * 0.9, 0.0, S4_TRAFFIC_SPEED + 2.5)
			var accel := 6.5 if desired_tail > s4_tail_car.speed else 11.0
			s4_tail_car.speed = move_toward(s4_tail_car.speed, desired_tail, accel * dt)
			var step := minf(s4_tail_car.speed * dt, maxf(0.0, bumper_gap - 5.0))
			s4_tail_car.set_braking(desired_tail < s4_tail_car.speed - 0.5 or s4_tail_car.speed < 0.2)
			if step > 0.0001:
				tail_hit = s4_tail_car.move_and_collide(Vector3.FORWARD * step)
		if tail_hit and tail_hit.get_collider() == driver:
			finish_crash(s4_tail_car, -tail_hit.get_normal())
			return true
	if check_driver and s4_granny_active and not s4_granny_done:
		var move_speed := maxf(s4_granny_speed, 2.28) if (s4_yielded and absf(driver.speed) < 0.8) else s4_granny_speed
		s4_granny.position.x -= move_speed * dt
		s4_granny_phase += dt * move_speed * 5.6
		var swing := sin(s4_granny_phase)
		s4_granny_rig.position.y = absf(swing) * 0.06
		s4_granny_rig.rotation.x = -0.24
		s4_granny_rig.rotation.z = swing * 0.12
		s4_granny_limbs[0].rotation.x = 0.22 + swing * 0.56
		s4_granny_limbs[1].rotation.x = 0.22 - swing * 0.56
		s4_granny_limbs[2].rotation.x = -swing * 0.96
		s4_granny_limbs[3].rotation.x = swing * 0.96
		if absf(driver.position.z - s4_granny.position.z) < Driver.HALF_LENGTH + 0.28 and absf(driver.position.x - s4_granny.position.x) < Driver.HALF_WIDTH + 0.28:
			finish_crash(s4_granny, Vector3.RIGHT)
			return true
		if not s4_granny_cleared and s4_granny.position.x <= S4_GRANNY_CLEAR_X:
			s4_granny_cleared = true
		if s4_granny.position.x <= S4_GRANNY_STOP_X:
			s4_granny_done = true
			s4_granny.collision_layer = 0
			s4_granny_rig.position.y = 0.0
			s4_granny_rig.rotation.z = 0.0
			for limb in s4_granny_limbs:
				limb.rotation.x = 0.0
	return false

func finish_s4_no_yield() -> void:
	state = State.CRASHED
	s4_no_yield_fail = true
	driver.show_crash_view(s4_granny)
	end_route("양보 정지 미이행", "무단횡단 보행자 앞에서 완전히 멈추지 않고 지나쳤어요.\n할머니가 중앙선 너머로 건너갈 때까지 정지한 뒤 출발하세요.")

func setup_stage5() -> void:
	s5_tail_car = add_car(Vector3(Street.S5_LANE_X, 0.0, Street.S5_START_Z + 19.5), Vector3.FORWARD, 0.0, 2, &"s5_tail")
	s5_tail_car.cruise = S5_TRAFFIC_SPEED
	s5_oncoming_car = add_car(Vector3(-Street.S5_LANE_X, 0.0, -52.0), Vector3.BACK, 22.0, 4, &"s5_opp")
	s5_oncoming_car.hide()
	s5_oncoming_car.collision_layer = 0
	var pack_specs := [
		[4.6, -0.62, Color("#2f6ea2"), Color("#e8eef2"), Color("#2c3844")],
		[5.7, 0.42, Color("#c84d3f"), Color("#f2cf66"), Color("#3b444d")],
		[6.7, -0.20, Color("#3a8a64"), Color("#4f79a4"), Color("#263038")],
		[8.0, 0.48, Color("#d48a29"), Color("#e26f55"), Color("#373f47")],
		[9.2, -0.34, Color("#5b5896"), Color("#d6e2dc"), Color("#2b343d")],
	]
	for i in range(pack_specs.size()):
		var spec: Array = pack_specs[i]
		var entry := build_s5_cyclist(spec[2], spec[3], spec[4], i % 2 == 0)
		var body: CharacterBody3D = entry["body"]
		body.position = Vector3(spec[0], 0.0, Street.S5_CROSS_Z + spec[1])
		entry["phase"] = float(i) * 1.1
		entry["done"] = false
		s5_lead_pack.append(entry)
	s5_straggler_data = build_s5_cyclist(Color("#325e84"), Color("#6d8092"), Color("#2d3640"), true)
	s5_straggler = s5_straggler_data["body"]
	s5_straggler.position = Vector3(S5_STRAGGLER_START_X, 0.0, Street.S5_CROSS_Z)

func build_s5_cyclist(bike_tint: Color, shirt_tint: Color, hair_tint: Color, with_pack: bool) -> Dictionary:
	var body := CharacterBody3D.new()
	body.collision_layer = 0
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.54, 1.32, 1.34)
	var hit := CollisionShape3D.new()
	hit.shape = shape
	hit.position.y = 0.66
	body.add_child(hit)
	var rig := Node3D.new()
	body.add_child(rig)
	var wheels := [Street.Art.bicycle_wheel(rig,-.46),Street.Art.bicycle_wheel(rig,.46)]
	# Frame tubes, fork, saddle, and handlebar oriented toward local -Z
	var top_bar := Street.Art.box(rig, Vector3(0.0, 0.62, -0.04), Vector3(0.055, 0.055, 0.68), bike_tint)
	top_bar.rotation.x = 0.08
	var down_bar := Street.Art.box(rig, Vector3(0.0, 0.45, -0.14), Vector3(0.055, 0.055, 0.60), bike_tint)
	down_bar.rotation.x = -0.58
	var seat_post := Street.Art.box(rig, Vector3(0.0, 0.56, 0.22), Vector3(0.055, 0.48, 0.055), bike_tint)
	seat_post.rotation.x = -0.22
	var fork := Street.Art.box(rig, Vector3(0.0, 0.56, -0.37), Vector3(0.07, 0.58, 0.055), bike_tint)
	fork.rotation.x = -0.24
	Street.Art.box(rig, Vector3(0.0, 0.42, 0.32), Vector3(0.09, 0.045, 0.38), bike_tint)
	Street.Art.box(rig, Vector3(0.0, 0.80, 0.27), Vector3(0.16, 0.06, 0.24), Color("#1e2429"))
	Street.Art.box(rig, Vector3(0.0, 0.86, -0.28), Vector3(0.56, 0.048, 0.048), Color("#262f36"))
	# Kid rider leaning forward pedaling briskly
	var torso := Node3D.new()
	torso.position = Vector3(0.0, 0.82, 0.24)
	torso.rotation.x = -0.26
	rig.add_child(torso)
	Street.Art.oval(torso, Vector3(0.0, 0.23, 0.0), Vector3(0.378, 0.526, 0.261), shirt_tint)
	if with_pack:
		Street.Art.oval(torso, Vector3(0.0, 0.25, 0.14), Vector3(0.26, 0.31, 0.12), Color("#2c3844"))
	var skin := Color("#e8c3a5")
	Street.Art.oval(torso, Vector3(0.0, 0.57, -0.02), Vector3(0.21, 0.22, 0.21), skin)
	Street.Art.oval(torso, Vector3(0.0, 0.65, 0.0), Vector3(0.24, 0.17, 0.25), hair_tint)
	Street.Art.oval(torso,Vector3(0,.69,-.026),Vector3(.292,.17,.343),bike_tint.lightened(.11))
	Street.Art.oval(torso,Vector3(0,.655,-.138),Vector3(.262,.054,.15),Color("#26343a"))
	for side: float in [-1.0, 1.0]:
		var arm := Street.Art.oval(torso, Vector3(side * 0.22, 0.26, -0.22), Vector3(0.095, 0.095, 0.48), shirt_tint.darkened(0.05))
		arm.rotation.x = -0.34
	var legs: Array[Node3D] = []
	for side: float in [-1.0, 1.0]:
		legs.append(Street.Art.oval(rig,Vector3.ZERO,Vector3(.139,.34,.139),Color("#2a3542")))
		legs.append(Street.Art.oval(rig,Vector3.ZERO,Vector3(.111,.332,.113),Color("#324356")))
		legs.append(Street.Art.oval(rig,Vector3.ZERO,Vector3(.126,.08,.208),Color("#e8e9e4")))
		legs.append(Street.Art.box(rig,Vector3.ZERO,Vector3(.036,.154,.025),Color("#242d34")))
	body.rotation.y = PI * 0.5
	body.hide()
	street.add_child(body)
	return {"body": body, "rig": rig, "wheels": wheels, "legs": legs, "phase": 0.0, "done": false}

func animate_s5_cyclist(entry: Dictionary, speed: float, dt: float) -> void:
	var body: CharacterBody3D = entry["body"]
	var rig: Node3D = entry["rig"]
	var legs: Array = entry["legs"]
	var phase: float = entry["phase"] + dt * speed * 1.73
	entry["phase"] = phase
	body.position.x -= speed * dt
	for hub in entry.wheels: hub.rotation.x -= speed*dt/.3
	var swing := sin(phase)
	rig.rotation.z = swing * 0.06
	# Solve each knee in the bicycle frame and keep both shoes on opposing pedals.
	for i in 2:
		var a:=phase+i*PI
		var hip:=Vector3(-.124 if i==0 else .124,.826,.22)
		var axle:=Vector3(hip.x,.407,.081)
		var pedal:=axle+Vector3(0,sin(a),-cos(a))*.138
		var axis:=(pedal-hip).normalized()
		var knee:=(hip+pedal)*.5+Vector3(0,-axis.z,axis.y)*sqrt(maxf(0,.31*.31-hip.distance_squared_to(pedal)*.25))
		for j in 3:
			var link: Node3D=legs[i*4+[0,1,3][j]]
			var src: Vector3=[hip,knee,axle][j]
			var dst: Vector3=[knee,pedal,pedal][j]
			link.position=(src+dst)*.5
			link.rotation.x=atan2(dst.z-src.z,dst.y-src.y)
		legs[i*4+2].position=pedal+Vector3(0,.012,-.042)

func s5_launch_straggler(fwd_speed: float, dist: float) -> void:
	s5_straggler_active = true
	s5_straggler_trigger_speed = fwd_speed
	var tta := maxf(0.45, (dist - 0.30) / maxf(fwd_speed, 4.2))
	s5_straggler_speed = clampf((S5_STRAGGLER_START_X - (Street.S5_LANE_X + 0.14)) / tta, 3.0, 4.2)
	s5_straggler.position = Vector3(S5_STRAGGLER_START_X, 0.0, Street.S5_CROSS_Z)
	var rig: Node3D = s5_straggler_data["rig"]
	rig.position = Vector3.ZERO
	rig.rotation = Vector3.ZERO
	s5_straggler.collision_layer = 2
	s5_straggler.show()

func update_stage5_encounter() -> void:
	var pos := driver.position
	var bumper_z := pos.z - Driver.HALF_LENGTH
	var left_x := pos.x - absf(driver.basis.x.x) * Driver.HALF_WIDTH - absf(driver.basis.z.x) * Driver.HALF_LENGTH
	var fwd_speed := maxf(0.0, -driver.velocity.z)
	if not s5_oncoming_triggered and left_x < -0.45 and pos.z > Street.S5_GOAL_Z - 4.0:
		var spawn_dist := clampf(14.0 + fwd_speed * 0.38, 14.0, 19.5)
		s5_oncoming_car.position = Vector3(clampf(pos.x, -2.65, -1.35), 0.0, pos.z - spawn_dist)
		s5_oncoming_car.speed = maxf(20.0, fwd_speed + 14.0)
		s5_oncoming_car.cruise = s5_oncoming_car.speed
		s5_oncoming_car.collision_layer = 2
		s5_oncoming_car.show()
		s5_oncoming_triggered = true
	if not s5_lead_active and bumper_z <= S5_LEAD_TRIGGER_Z:
		s5_lead_active = true
		s5_tail_attacking = false
		var lead_tta := maxf(2.45, (bumper_z - Street.S5_CROSS_Z - 12.5) / maxf(fwd_speed, 6.2))
		s5_lead_speed = clampf(9.4 / lead_tta, 3.1, 4.0)
		for entry in s5_lead_pack:
			var body: CharacterBody3D = entry["body"]
			body.collision_layer = 2
			body.show()
	if not s5_lead_active and elapsed >= S5_PACE_GRACE and s5_tail_car:
		var sep := s5_tail_car.position.z - pos.z
		if fwd_speed < S5_MIN_EARLY_SPEED:
			s5_tail_attacking = true
		elif sep > 12.5:
			s5_tail_attacking = false
	if s5_lead_cleared and not s5_straggler_active:
		var dist := bumper_z - Street.S5_CROSS_Z
		var trigger_dist := clampf(fwd_speed * 1.55, 4.6, 6.4)
		if dist <= trigger_dist and fwd_speed > 0.2 and dist >= 1.5:
			s5_launch_straggler(fwd_speed, dist)
	if s5_straggler_active:
		if not s5_yielded and bumper_z > Street.S5_CROSS_Z + 0.25 and absf(driver.speed) < 1.8:
			s5_yielded = true
		if not s5_straggler_cleared and s5_straggler.position.x <= S5_STRAGGLER_CLEAR_X:
			s5_straggler_cleared = true
		if bumper_z < Street.S5_CROSS_Z - 0.15 and not s5_straggler_cleared:
			finish_s5_no_yield()

func advance_stage5_world(dt: float, check_driver: bool) -> bool:
	street.set_s5_hazards(fmod(elapsed, 0.88) < 0.44)
	if not check_driver:
		return false
	if s5_oncoming_triggered and s5_oncoming_car:
		var rush := maxf(22.0, driver.speed + 16.0)
		var track_x := clampf(driver.position.x, -2.75, -0.95)
		var next_pos := Vector3(move_toward(s5_oncoming_car.position.x, track_x, 5.5 * dt), 0.0, s5_oncoming_car.position.z + rush * dt)
		var hit := s5_oncoming_car.move_and_collide(next_pos - s5_oncoming_car.position)
		if hit and hit.get_collider() == driver:
			finish_crash(s5_oncoming_car, -hit.get_normal())
			return true
		if s5_oncoming_car.position.z > driver.position.z + 8.0:
			s5_oncoming_car.hide()
			s5_oncoming_car.collision_layer = 0
			s5_oncoming_triggered = false
	if s5_tail_car:
		var sep := s5_tail_car.position.z - driver.position.z
		var bumper_gap := sep - (Driver.HALF_LENGTH + Traffic.CAR_LENGTH * 0.5)
		var tail_hit: KinematicCollision3D = null
		if s5_tail_attacking and not s5_lead_active:
			var chase := maxf(20.5, driver.speed + 13.5)
			s5_tail_car.cruise = chase
			s5_tail_car.speed = move_toward(s5_tail_car.speed, chase, 30.0 * dt)
			s5_tail_car.set_braking(false)
			tail_hit = s5_tail_car.move_and_collide(Vector3.FORWARD * s5_tail_car.speed * dt)
		elif s5_lead_active:
			# Once the lead cyclist pack appears, the trailing car stays courteous so anticipatory slowdowns are never punished.
			var stop_margin := maxf(0.0, bumper_gap - 4.8)
			var target_speed := minf(driver.speed + (sep - 19.0) * 0.7, sqrt(2.0 * 9.5 * stop_margin))
			target_speed = clampf(target_speed, 0.0, S5_TRAFFIC_SPEED)
			var rate := 13.5 if target_speed < s5_tail_car.speed else 4.8
			s5_tail_car.speed = move_toward(s5_tail_car.speed, target_speed, rate * dt)
			var step := minf(s5_tail_car.speed * dt, stop_margin)
			s5_tail_car.set_braking(target_speed < s5_tail_car.speed - 0.35 or s5_tail_car.speed < 0.25)
			if step > 0.0001:
				tail_hit = s5_tail_car.move_and_collide(Vector3.FORWARD * step)
		else:
			var desired_tail := clampf(driver.speed + (sep - 18.5) * 0.85, 0.0, S5_TRAFFIC_SPEED + 1.5)
			var rate := 6.2 if desired_tail > s5_tail_car.speed else 10.5
			s5_tail_car.speed = move_toward(s5_tail_car.speed, desired_tail, rate * dt)
			var step := minf(s5_tail_car.speed * dt, maxf(0.0, bumper_gap - 5.2))
			s5_tail_car.set_braking(desired_tail < s5_tail_car.speed - 0.5 or s5_tail_car.speed < 0.2)
			if step > 0.0001:
				tail_hit = s5_tail_car.move_and_collide(Vector3.FORWARD * step)
		if tail_hit and tail_hit.get_collider() == driver:
			finish_crash(s5_tail_car, -tail_hit.get_normal())
			return true
	if s5_lead_active:
		var all_cleared := true
		for entry in s5_lead_pack:
			if entry["done"]:
				continue
			animate_s5_cyclist(entry, s5_lead_speed, dt)
			var body: CharacterBody3D = entry["body"]
			if absf(driver.position.z - body.position.z) < Driver.HALF_LENGTH + 0.28 and absf(driver.position.x - body.position.x) < Driver.HALF_WIDTH + 0.62:
				var rig: Node3D = entry["rig"]
				rig.rotation.z = -0.35
				finish_crash(body, Vector3.RIGHT)
				return true
			if body.position.x > S5_STRAGGLER_CLEAR_X:
				all_cleared = false
			if body.position.x <= S5_STRAGGLER_STOP_X:
				entry["done"] = true
				body.collision_layer = 0
				body.hide()
		if all_cleared:
			s5_lead_cleared = true
	if s5_straggler_active and not s5_straggler_done:
		animate_s5_cyclist(s5_straggler_data, s5_straggler_speed, dt)
		if absf(driver.position.z - s5_straggler.position.z) < Driver.HALF_LENGTH + 0.28 and absf(driver.position.x - s5_straggler.position.x) < Driver.HALF_WIDTH + 0.64:
			var rig: Node3D = s5_straggler_data["rig"]
			rig.rotation.z = -0.35
			finish_crash(s5_straggler, Vector3.RIGHT)
			return true
		if not s5_straggler_cleared and s5_straggler.position.x <= S5_STRAGGLER_CLEAR_X:
			s5_straggler_cleared = true
		if s5_straggler.position.x <= S5_STRAGGLER_STOP_X:
			s5_straggler_done = true
			s5_straggler.collision_layer = 0
			s5_straggler.hide()
	return false

func finish_s5_no_yield() -> void:
	state = State.CRASHED
	s5_no_yield_fail = true
	driver.show_crash_view(s5_straggler)
	end_route("양보 미이행", "후발주자 자전거가 횡단보도를 벗어나기 전에 지나쳤어요.\n중앙선 너머로 완전히 건널 때까지 양보한 뒤 출발하세요.")

func prepare_oncoming_car() -> void:
	oncoming_car = add_car(Vector3(92, 0, street.cross_z - 2.55), Vector3.LEFT, ONCOMING_SPEED, 4, &"oncoming")
	oncoming_car.hide()
	oncoming_car.collision_layer = 0
	oncoming_triggered = false

func make_s3_left_curve() -> Curve2D:
	var c := Curve2D.new()
	c.bake_interval = 0.5
	c.add_point(Vector2(Street.S3_LEFT_LANE_X, -56.0))
	c.add_point(Vector2(Street.S3_LEFT_LANE_X, -17.5), Vector2.ZERO, Vector2(0.0, 6.4))
	c.add_point(Vector2(8.5, Street.S3_LANE_Z), Vector2(-6.8, 0.0), Vector2.ZERO)
	c.add_point(Vector2(92.0, Street.S3_LANE_Z))
	return c

func setup_stage3() -> void:
	s3_left_curve = make_s3_left_curve()
	s3_left_len = s3_left_curve.get_baked_length()
	var left_starts := [36.2, 16.0, -4.5]
	var left_colors := [0, 3, 2]
	for i in range(left_starts.size()):
		var car := add_car(Vector3(Street.S3_LEFT_LANE_X, 0.0, -50.0), Vector3.BACK, 10.5, left_colors[i], &"s3_left")
		var blink_pair: Array[MeshInstance3D] = []
		for bz: float in [-1.96, 1.98]:
			blink_pair.append(Street.Art.box(car, Vector3(-0.77, 0.754, signf(bz)*2.082), Vector3(0.11, 0.052, 0.026), Color("#7a5c24")))
		s3_left_cars.append(car)
		s3_left_dists.append(left_starts[i])
		s3_left_blinkers.append(blink_pair)
		place_s3_left_car(car, left_starts[i])
	var through_starts := [-10.2, -32.0, -54.0]
	var through_colors := [1, 5, 0]
	for i in range(through_starts.size()):
		var car := add_car(Vector3(through_starts[i], 0.0, Street.S3_LANE_Z), Vector3.RIGHT, 0.0, through_colors[i], &"s3_through")
		car.cruise = 15.5
		s3_through_cars.append(car)
	var south_starts := [-20.8, -44.0]
	var south_colors := [2, 3]
	for i in range(south_starts.size()):
		var car := add_car(Vector3(Street.S3_SOUTH_LANE_X, 0.0, south_starts[i]), Vector3.BACK, 0.0, south_colors[i], &"s3_south")
		car.cruise = 14.0
		s3_south_cars.append(car)
	s3_ambush_car = add_car(Vector3(-90.0, 0.0, Street.S3_LANE_Z), Vector3.RIGHT, 22.0, 0, &"s3_ambush")
	s3_ambush_car.hide()
	s3_ambush_car.collision_layer = 0
	var coat_colors := [Color("#e86f51"), Color("#f2d06b")]
	var wx_list := [Street.S3_CROSSWALK_X - 0.65, Street.S3_CROSSWALK_X + 0.65]
	for i in range(2):
		var walker := Node3D.new()
		walker.position = Vector3(wx_list[i], 0.0, street.cross_z + (5.0 if i == 0 else -5.0))
		street.add_child(walker)
		Street.Art.oval(walker, Vector3(0.0, 1.62, 0.0), Vector3(0.255, 0.317, 0.274), Color("#f1d4b8"))
		Street.Art.oval(walker,Vector3(0,1.71,.016),Vector3(.29,.196,.283),Color("#302d2b"))
		for side: float in [-1.0,1.0]:
			Street.Art.oval(walker,Vector3(side*.248,1.154,0),Vector3(.128,.545,.126),coat_colors[i])
		Street.Art.oval(walker, Vector3(0.0, 1.12, 0.0), Vector3(0.49, 0.76, 0.35), coat_colors[i])
		var leg_l := Street.Art.oval(walker, Vector3(-0.11, 0.42, 0.0), Vector3(0.16, 0.78, 0.18), Color("#2d3f47"))
		var leg_r := Street.Art.oval(walker, Vector3(0.11, 0.42, 0.0), Vector3(0.16, 0.78, 0.18), Color("#2d3f47"))
		s3_walkers.append(walker)
		s3_walker_legs.append([leg_l, leg_r])
	update_s3_signal_visuals()

func s3_phase() -> StringName:
	if s3_cycle_time < S3_LEFT_DUR:
		return &"left"
	if s3_cycle_time < S3_LEFT_DUR + S3_THROUGH_DUR:
		return &"through"
	return &"ped_green"

func s3_phase_elapsed() -> float:
	if s3_cycle_time < S3_LEFT_DUR:
		return s3_cycle_time
	if s3_cycle_time < S3_LEFT_DUR + S3_THROUGH_DUR:
		return s3_cycle_time - S3_LEFT_DUR
	return s3_cycle_time - S3_LEFT_DUR - S3_THROUGH_DUR

func s3_phase_remaining() -> float:
	if s3_cycle_time < S3_LEFT_DUR:
		return S3_LEFT_DUR - s3_cycle_time
	if s3_cycle_time < S3_LEFT_DUR + S3_THROUGH_DUR:
		return S3_LEFT_DUR + S3_THROUGH_DUR - s3_cycle_time
	return S3_CYCLE_DUR - s3_cycle_time

func update_s3_signal_visuals() -> void:
	var phase := s3_phase()
	var rem := s3_phase_remaining()
	var blink_off := phase == &"ped_green" and rem <= S3_BLINK_TAIL and int(rem / 0.26) % 2 == 0
	var ns_yellow := phase == &"ped_green" and rem <= S3_YELLOW_TAIL
	street.set_s3_signals(phase, blink_off, ns_yellow)

func place_s3_left_car(car: Traffic, dist: float) -> void:
	var clamped := clampf(dist, 0.0, s3_left_len - 0.1)
	var p := s3_left_curve.sample_baked(clamped)
	var p_next := s3_left_curve.sample_baked(minf(s3_left_len, clamped + 0.6))
	var d2 := (p_next - p).normalized()
	car.position = Vector3(p.x, 0.0, p.y)
	car.direction = Vector3(d2.x, 0.0, d2.y)
	car.rotation.y = atan2(-d2.x, -d2.y)

func s3_has_clearing_car(player_x: float) -> bool:
	for car in s3_left_cars:
		if car != s3_hazard_car and car.position.x >= 5.0 and car.position.x <= player_x + 2.5 and absf(car.position.z - Street.S3_LANE_Z) < 2.2:
			return true
	for car in s3_through_cars:
		if car != s3_hazard_car and car.position.x >= 5.0 and car.position.x <= player_x + 2.5:
			return true
	return false

func s3_nearest_upstream_east(ref_x: float, exclude: Traffic) -> float:
	var gap := 1000.0
	for other in s3_left_cars:
		if other == exclude or other.position.x <= ref_x or absf(other.position.z - Street.S3_LANE_Z) > 2.2:
			continue
		gap = minf(gap, other.position.x - ref_x - Traffic.CAR_LENGTH - 2.6)
	for other in s3_through_cars:
		if other == exclude or other.position.x <= ref_x:
			continue
		gap = minf(gap, other.position.x - ref_x - Traffic.CAR_LENGTH - 2.6)
	return gap

func s3_trigger_hazard(pos: Vector3, reason: StringName) -> void:
	s3_hazard_triggered = true
	s3_hazard_reason = reason
	var best: Traffic = null
	var best_dx := 999.0
	var candidates: Array[Traffic] = s3_through_cars if reason == &"through" else s3_left_cars
	for car in candidates:
		var dx := pos.x - car.position.x
		if dx >= 4.2 and dx <= 16.5 and absf(car.position.z - Street.S3_LANE_Z) < 2.4 and dx < best_dx:
			best = car
			best_dx = dx
	if best:
		s3_hazard_car = best
		s3_hazard_car.direction = Vector3.RIGHT
		s3_hazard_car.rotation.y = -PI * 0.5
		return
	var spawn_dist := clampf(11.0 + maxf(0.0, driver.velocity.x) * 0.34, 11.0, 15.5)
	var spawn_x := clampf(pos.x - spawn_dist, 4.8, 15.0)
	s3_ambush_car.position = Vector3(spawn_x, 0.0, Street.S3_LANE_Z)
	s3_ambush_car.direction = Vector3.RIGHT
	s3_ambush_car.rotation.y = -PI * 0.5
	s3_ambush_car.speed = maxf(21.0, maxf(0.0, driver.velocity.x) + 17.5)
	s3_ambush_car.cruise = s3_ambush_car.speed
	s3_ambush_car.collision_layer = 2
	s3_ambush_car.show()
	s3_hazard_car = s3_ambush_car

func update_stage3_encounter() -> void:
	var pos := driver.position
	if not s3_entered_ramp and pos.z <= 26.0:
		s3_entered_ramp = true
	if pos.x >= 9.2 and pos.z >= -8.0 and pos.z <= 22.0:
		used_right_lane = true
	var phase := s3_phase()
	var rem := s3_phase_remaining()
	if s3_safe_committed and pos.x < 22.0 and phase != &"ped_green" and absf(driver.speed) < 0.7:
		s3_safe_committed = false
	var merging := used_right_lane and pos.x >= 13.8 and pos.x <= 28.5 and (pos.z <= -3.2 or (pos.x >= 15.2 and pos.z <= -1.4))
	if merging and not s3_hazard_triggered and not s3_safe_committed:
		if phase == &"ped_green" and rem >= S3_SAFE_TAIL_MARGIN:
			if not s3_has_clearing_car(pos.x):
				s3_safe_committed = true
		else:
			var reason := phase if phase != &"ped_green" else &"late_blink"
			s3_trigger_hazard(pos, reason)

func advance_stage3_world(dt: float, check_driver: bool) -> bool:
	if check_driver and not s3_entered_ramp:
		s3_cycle_time = fmod(s3_cycle_time + dt, 2.4)
	else:
		s3_cycle_time = fposmod(s3_cycle_time + dt, S3_CYCLE_DUR)
	update_s3_signal_visuals()
	var phase := s3_phase()
	var blink_lit := int(elapsed / 0.34) % 2 == 0
	var blinker_mat := Street.Art.emissive(Color("#ffb833"), 1.5) if blink_lit else Street.Art.material(Color("#7a5c24"))
	var player_merged := check_driver and s3_safe_committed and driver.position.x >= 18.0 and absf(driver.position.z - Street.S3_LANE_Z) < 2.2
	# Active hazard rush when entering on an unsafe signal phase or right as blink expires
	if check_driver and s3_hazard_triggered and s3_hazard_car:
		var pos := driver.position
		if s3_hazard_car.position.x > pos.x + 7.5:
			if s3_hazard_car == s3_ambush_car:
				s3_ambush_car.hide()
				s3_ambush_car.collision_layer = 0
			else:
				var idx := s3_left_cars.find(s3_hazard_car)
				if idx >= 0:
					s3_left_dists[idx] = s3_left_curve.get_closest_offset(Vector2(s3_hazard_car.position.x, s3_hazard_car.position.z))
			s3_hazard_car = null
			s3_hazard_triggered = false
		else:
			var rush := maxf(21.0, maxf(0.0, driver.velocity.x) + 17.5)
			var track_z := clampf(pos.z + clampf(driver.velocity.z, -2.5, 0.5) * 0.14, Street.S3_LANE_Z - 1.0, street.cross_z + 4.45)
			var target_pos := Vector3(s3_hazard_car.position.x + rush * dt, 0.0, move_toward(s3_hazard_car.position.z, track_z, 5.8 * dt))
			var move_vec := target_pos - s3_hazard_car.position
			s3_hazard_car.speed = rush
			s3_hazard_car.direction = move_vec.normalized()
			s3_hazard_car.rotation.y = atan2(-s3_hazard_car.direction.x, -s3_hazard_car.direction.z)
			s3_hazard_car.set_braking(false)
			var h_hit := s3_hazard_car.move_and_collide(move_vec)
			if h_hit and h_hit.get_collider() == driver:
				finish_crash(s3_hazard_car, -h_hit.get_normal())
				return true
	# North-to-east curved left-turn flow
	for i in range(s3_left_cars.size()):
		var car := s3_left_cars[i]
		if car == s3_hazard_car:
			continue
		var d := s3_left_dists[i]
		var in_turn := d < 56.0
		var pair: Array = s3_left_blinkers[i]
		for lamp: MeshInstance3D in pair:
			lamp.material_override = blinker_mat if in_turn else Street.Art.material(Color("#7a5c24"))
		var gap := 1000.0
		for j in range(s3_left_cars.size()):
			if i == j or s3_left_cars[j] == s3_hazard_car:
				continue
			var sep := s3_left_dists[j] - d
			if sep > 0.0:
				gap = minf(gap, sep - Traffic.CAR_LENGTH - 4.0)
		if d > 40.0:
			gap = minf(gap, s3_nearest_upstream_east(car.position.x, car))
		if phase != &"left" and d <= S3_LEFT_STOP_DIST:
			gap = minf(gap, S3_LEFT_STOP_DIST - d)
		if player_merged and car.position.x > 6.0 and driver.position.x > car.position.x:
			gap = minf(gap, driver.position.x - car.position.x - Traffic.CAR_LENGTH - 3.0)
		var desired := 10.4 if d >= 34.0 and d <= 54.0 else 13.8
		var target := minf(desired, sqrt(2.0 * 4.8 * maxf(0.0, gap)))
		var old_v := car.speed
		car.speed = move_toward(car.speed, target, (Traffic.BRAKE_RATE if target < car.speed else 3.8) * dt)
		var step := minf(car.speed * dt, maxf(gap, 0.0))
		car.set_braking(car.speed < old_v - 0.001 or car.speed < 0.15)
		d += step
		if d >= s3_left_len - 2.0:
			var back_d := 0.0
			for j in range(s3_left_dists.size()):
				if i != j and s3_left_cars[j] != s3_hazard_car:
					back_d = minf(back_d, s3_left_dists[j] - 20.5)
			d = clampf(back_d, 0.0, 12.0)
			s3_left_dists[i] = d
			place_s3_left_car(car, d)
			continue
		s3_left_dists[i] = d
		var p := s3_left_curve.sample_baked(d)
		var p_next := s3_left_curve.sample_baked(minf(s3_left_len, d + 0.6))
		var d2 := (p_next - p).normalized()
		car.direction = Vector3(d2.x, 0.0, d2.y)
		car.rotation.y = atan2(-d2.x, -d2.y)
		var delta := Vector3(p.x, 0.0, p.y) - car.position
		if delta.length_squared() > 0.000001:
			var hit := car.move_and_collide(delta)
			if hit and check_driver and hit.get_collider() == driver:
				s3_hazard_reason = &"left" if phase == &"left" else (&"late_blink" if phase == &"ped_green" else &"left")
				finish_crash(car, -hit.get_normal())
				return true
	# West-to-east through flow (active right after left-turn, while crosswalk is still red)
	for car in s3_through_cars:
		if car == s3_hazard_car:
			continue
		var gap := s3_nearest_upstream_east(car.position.x, car)
		if phase != &"through" and car.position.x <= S3_THROUGH_STOP_X:
			gap = minf(gap, S3_THROUGH_STOP_X - car.position.x)
		if player_merged and driver.position.x > car.position.x:
			gap = minf(gap, driver.position.x - car.position.x - Traffic.CAR_LENGTH - 3.0)
		var hit := car.advance(dt, gap, false)
		if hit and check_driver and hit.get_collider() == driver:
			s3_hazard_reason = &"through"
			finish_crash(car, -hit.get_normal())
			return true
		if car.position.x > 90.0:
			var min_x := -32.0
			for other in s3_through_cars:
				if other != car and other != s3_hazard_car:
					min_x = minf(min_x, other.position.x - 24.0)
			car.position.x = min_x
	# North-to-south perpendicular crossing traffic moving during PED_GREEN
	var south_go := phase == &"ped_green" and s3_phase_remaining() > S3_YELLOW_TAIL
	for car in s3_south_cars:
		var gap := 1000.0
		for other in s3_south_cars:
			if other != car and other.position.z > car.position.z:
				gap = minf(gap, other.position.z - car.position.z - Traffic.CAR_LENGTH - 3.5)
		if not south_go and car.position.z <= S3_SOUTH_STOP_Z:
			gap = minf(gap, S3_SOUTH_STOP_Z - car.position.z)
		car.advance(dt, gap, false)
		car.position.y = street.height_at(car.position)
		car.rotation.x = street.slope_pitch_at(car.position, car.rotation.y)
		if car.position.z > 54.0:
			var min_z := -34.0
			for other in s3_south_cars:
				if other != car:
					min_z = minf(min_z, other.position.z - 25.0)
			car.position.z = min_z
			car.position.y = street.height_at(car.position)
			car.rotation.x = 0.0
	# Pedestrian silhouettes crossing the main-road east crosswalk during PED_GREEN
	var walk_t := clampf(s3_phase_elapsed() / (S3_GREEN_DUR - 0.5), 0.0, 1.0) if phase == &"ped_green" else 0.0
	var walking := phase == &"ped_green" and walk_t > 0.01 and walk_t < 0.99
	for i in range(s3_walkers.size()):
		var walker := s3_walkers[i]
		var z_from := street.cross_z + (5.0 if i == 0 else -5.0)
		var z_to := street.cross_z + (-5.0 if i == 0 else 5.0)
		walker.position.z = lerpf(z_from, z_to, walk_t)
		var swing := sin(elapsed * 9.5 + i * PI) * 0.45 if walking else 0.0
		var legs: Array = s3_walker_legs[i]
		legs[0].rotation.x = swing
		legs[1].rotation.x = -swing
	return false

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
	# External views keep their own camera. Use the driver's glance for the encounter.
	var looking_west := driver.camera.global_basis.z.x if driver.active_view == 0 else sin(driver.rotation.y + driver.look_yaw)
	var checking_left := driver.look_yaw >= deg_to_rad(15.0) and looking_west >= 0.25
	update_through_car(dt, nose_z, checking_left)
	if not bay_released and turn_started_at < 0 and pos.z <= CHECK_ZONE_Z and pos.x < Street.ALLEY_HALF:
		if checking_left and (driver.active_view != 0 or bay_car.out_of_view(driver.camera)):
			bay_released = true
	if not entered_road:
		if nose_z <= STOP_LINE_Z or (pos.x > Street.ALLEY_HALF and pos.z < 11):
			entered_road = true
	if entered_road and turn_started_at < 0:
		if pos.x >= 0.5 and -driver.basis.z.x > 0.20 and crossing_car.position.x >= ALLEY_CLEAR_X:
			turn_started_at = elapsed

func simulate(dt: float, gas: bool, service_brake: bool, brake: bool, turn: float, glance: float) -> void:
	if state!=State.DRIVING: return
	elapsed += dt
	if (stage == 1 or crossing) and (gas or service_brake or brake):
		manual_pedal = true
	var hold_speed := not manual_pedal and ((stage == 1 and elapsed <= S2_AUTO_CRUISE_TIME) or (crossing and elapsed <= Crossing.COAST_AFTER))
	var previous_speed := driver.speed
	for vehicle in traffic:
		if vehicle.visible:
			vehicle.odometer+=vehicle.speed*dt
			if vehicle.position.distance_squared_to(driver.position)<1024: Street.Art.animate_wheels(vehicle,vehicle.odometer)
	var old_position:=driver.position
	var hit := driver.drive(dt, gas, service_brake, brake, turn, hold_speed)
	if course:
		var s:=course.route.curve.get_closest_offset(driver.position)
		driver.apply_ground(course.route.at(s).y,asin(course.route.forward(s).y))
	elif stage == 2:
		driver.apply_ground(street.height_at(driver.position), street.slope_pitch_at(driver.position, driver.rotation.y))
	driver.update_camera(dt, glance)
	recorder.measure(self,dt)
	sound.update(driver,traffic,dt)
	if hit:
		finish_crash(hit.get_collider(), hit.get_normal())
		return
	if course:
		course.tick(self,dt,old_position)
		return
	if short_rules.evaluate(self,old_position,dt): return
	var north_z := driver.position.z - absf(driver.basis.z.z)*Driver.HALF_LENGTH - absf(driver.basis.x.z)*Driver.HALF_WIDTH
	if stage == 0:
		approach_accel = lerpf(approach_accel, (driver.speed - previous_speed)/dt, 1.0-exp(-8.0*dt))
		update_alley_encounter(dt, north_z)
	elif stage == 1:
		update_stage2_encounter(dt)
		if state != State.DRIVING:
			return
	elif stage == 2:
		update_stage3_encounter()
	elif stage == 3:
		update_stage4_encounter()
		if state != State.DRIVING:
			return
	elif stage == 4:
		update_stage5_encounter()
		if state != State.DRIVING:
			return
	elif crossing:
		crossing.tick(self, north_z)
		if state != State.DRIVING:
			return
	if stage in [0,1,2]:
		update_oncoming_car(dt, north_z)
	if not crossing and advance_traffic(dt, true):
		return
	var pos := driver.position
	if stage == 1 and pos.x > 2.6 and pos.x < 5.8 and pos.z > street.cross_z+4.9 and pos.z < street.start.z:
		used_right_lane = true
	if stage == 3:
		turned = s4_granny_cleared and pos.z < street.goal.z + 18.0
	elif stage == 4:
		turned = s5_straggler_cleared and pos.z < street.goal.z + 18.0
	else:
		var merge_done_x := 22.0 if stage == 2 else 7.5
		turned = used_right_lane and pos.x > merge_done_x and absf(pos.z-street.goal.z) < 2.6
	update_hud()
	recorder.capture(self)
	if inside_goal() and used_right_lane and (stage != 0 or entered_road) and (stage != 3 or (s4_yielded and s4_granny_cleared)) and (stage != 4 or s5_straggler_cleared):
		state = State.CLEAR
		var next_text := "다음 구간   →" if stage != Shorts.IDS.back() else "처음으로   →"
		var points := recorder.grade(stage)
		profile.complete(stage,points)
		record_result("목적지 도착", "주행 완료", next_text,true)
		display_result()
	elif inside_goal() and not used_right_lane:
		hud.objective_label.text = "오르막 합류로 경유" if stage == 2 else "우회전 전 3차로 경유"
		hud.hint_label.text = "우측 분기 차로를 거친 뒤 진입하세요" if stage == 2 else "오른쪽 끝 차로를 거친 뒤 진입하세요"

func finish_missed_merge() -> void:
	state = State.CRASHED
	driver.show_crash_view(s2_lead_car)
	end_route("우회전 타이밍 놓침", "실선 구간을 지나 이미 우회전하기 늦었어요.\n주행 중 점선 구간에서 E로 오른쪽 거울을 미리 확인하세요.")

func finish_crash(collider: Object, normal: Vector3) -> void:
	state = State.CRASHED
	var relative_velocity := driver.velocity
	if collider is Traffic:
		var traffic_velocity: Vector3 = -collider.basis.z * collider.speed
		relative_velocity -= traffic_velocity
	if crossing and collider==crossing.walker: crossing.show_contact(driver)
	else: driver.show_crash_view(collider)
	var impact := driver.play_impact(normal, -relative_velocity.dot(normal))
	pending=impact
	sound.cue("impact",clampf(relative_velocity.length()*.08,.22,.96))
	var title := "접촉 사고"
	var detail := "주변 차량이나 도로 시설물에 닿았습니다.\n같은 구간에서 다시 출발할 수 있어요."
	if crossing and collider == crossing.walker:
		title = "횡단보도 보행자 충돌"
		detail = "왼쪽 차들에 가려진 보행자가 이미 건너고 있었어요. 옆 차로가 멈춰 있으면 미리 감속하고 정지선 앞에서 멈추세요."
	elif crossing and collider is Traffic:
		detail = "신호 대기 중인 차량과 부딪혔어요. 오른쪽 차로를 따라 정지선 앞에 멈추세요."
	elif collider == oncoming_car:
		detail = "우회전 중 중앙선을 넘어 반대 차로를 침범했어요.\n진행 차로 안쪽으로 좁게 돌아 진입하세요."
	elif collider == bay_car:
		detail = "왼쪽을 보는 사이 오른쪽 차가 합류했어요.\n가속하기 전에 우회전 공간을 다시 보세요."
	elif collider == s2_right_car:
		detail = "오른쪽 거울을 확인하지 않고 3차로로 바꿨어요.\nE로 오른쪽 거울을 보고 파란 차가 지난 뒤 이동하세요."
	elif collider == s2_tail_car:
		if s2_lead_braked and s2_gap_at_brake < S2_SAFE_LEAD_GAP:
			detail = "안전거리 없이 바짝 따라가다 급제동해 뒤차와 추돌했어요.\n뒤차가 박지 않는 속도로 앞차와 거리를 띄운 뒤 E를 확인하세요."
		else:
			detail = "주행 흐름보다 너무 느리거나 앞차와 멀어져 뒤차와 추돌했어요.\n적정 속도(40~50 km/h)를 유지하며 안전거리를 잡으세요."
	elif collider == s2_lead_car and s2_lead_braked:
		if s2_gap_at_brake < S2_SAFE_LEAD_GAP:
			detail = "앞차와 거리가 너무 가까운 상태에서 급정거를 맞았어요.\n살짝 거리를 벌린 뒤 오른쪽 차를 보내고 3차로로 피하세요."
		else:
			detail = "오른쪽 거울을 보는 사이 앞차가 급정거했어요.\n파란 차가 지나가자마자 오른쪽 3차로로 빠르게 피하세요."
	elif collider == crossing_car and (not saw_crossing_car or crossing_car.position.x < BayCar.JOIN.x):
		detail = "왼쪽 본선에서 직진하던 차량과 부딪혔어요.\n차가 지나간 뒤 우회전할 공간을 확인하세요."
	elif stage == 2 and collider is Traffic and (collider == s3_hazard_car or collider == s3_ambush_car or collider in s3_left_cars or collider in s3_through_cars):
		if s3_hazard_reason == &"through":
			detail = "좌회전이 끝난 뒤 본선에서 직진하던 차량과 부딪혔어요.\n합류 직전 왼쪽 본선 횡단보도가 초록불일 때 진입하면 안전합니다."
		elif s3_hazard_reason == &"late_blink":
			detail = "보행자 신호가 끝나가는 타이밍에 무리하게 합류했어요.\n왼쪽 본선 횡단보도 초록불이 여유 있게 켜졌을 때 막차를 보내고 들어가세요."
		else:
			detail = "오르막 사각에서 좌회전해 들어온 차량과 부딪혔어요.\n합류 직전 왼쪽 본선 횡단보도가 초록불일 때는 좌회전·직진차가 모두 멈춥니다."
	elif stage == 3 and collider == s4_tail_car:
		title = "후방 추돌 사고"
		if s4_stale_hazard_fail:
			detail = "출발부터 켜 둔 비상등은 뒤차가 급제동 신호로 구분하지 못했어요.\n평소엔 끄고 주행하다 급제동할 때 F로 비상등을 켜 뒤차에 알리세요."
		else:
			detail = "급제동 시 비상등(F)을 켜지 않아 뒤차가 늦게 인지해 추돌했어요.\n급정거할 때는 Space와 함께 F로 비상등을 켜 뒤차에 즉시 알리세요."
	elif stage == 3 and collider == s4_granny:
		if s4_granny_rig:
			s4_granny_rig.rotation.z = -0.26
		title = "무단횡단 보행자 충돌"
		detail = "야간 불법주차 차량 뒤에서 어두운 옷차림의 할머니가 무단횡단했어요.\n시야가 가린 밤길에서는 속도를 줄이거나 전조등 끝을 보고 즉시 급제동(Space)하세요."
	elif stage == 4 and collider == s5_straggler:
		title = "자전거 후발주자 충돌"
		detail = "선발대가 지나간 같은 횡단보도에서 우측 회색 SUV 뒤 후발주자가 뒤따라 나왔어요.\n무리가 건넌 뒤에도 바로 밟지 말고 20 km/h 이하로 천천히 확인하며 지나가세요."
	elif stage == 4 and collider == s5_tail_car:
		title = "후방 추돌 사고"
		detail = "전방이 트인 초반 구간에서 너무 느리게 주행해 뒤차와 추돌했어요.\n초반엔 25 km/h 안팎으로 출발해 흐름을 맞춘 뒤 위험 구간에서 감속하세요."
	elif stage == 4 and collider == s5_oncoming_car:
		detail = "중앙선을 넘어 반대 차로를 침범했어요.\n진행 차로를 지키며 속도를 미리 줄여 대비하세요."
	elif stage == 4 and collider is CharacterBody3D:
		title = "횡단 자전거 충돌"
		detail = "앞쪽 노란 횡단보도를 건너던 자전거 무리와 부딪혔어요.\n무리와 뒤따를 수 있는 후발주자까지 염두에 두고 속도를 줄이세요."
	record_result(title,detail,"다시 주행",false)
	impact.tween_callback(display_result)

func inside_goal() -> bool:
	var delta := driver.position - street.goal
	var along_x := absf(driver.basis.z.x)*Driver.HALF_LENGTH + absf(driver.basis.x.x)*Driver.HALF_WIDTH
	var along_z := absf(driver.basis.z.z)*Driver.HALF_LENGTH + absf(driver.basis.x.z)*Driver.HALF_WIDTH
	if stage == 3 or stage == 4:
		return absf(delta.x)+along_x <= 2.05 and absf(delta.z)+along_z <= 5.0
	return absf(delta.x)+along_x <= 5.0 and absf(delta.z)+along_z <= 2.0

func right_turn_hint() -> String:
	if short_rules.turn_side==1: return "전방과 오른쪽을 살피며 차로 유지"
	return short_rules.right_turn_hint(driver)

func short_remaining(after_turn: bool) -> float:
	if inside_goal(): return 0
	var goal:=street.goal
	var pos:=driver.position
	if street.merge_path:
		return street.merge_path.get_baked_length()-street.merge_path.get_closest_offset(Vector2(pos.x,pos.z))
	if stage in [3,4]: return maxf(0,pos.z-goal.z)
	if after_turn: return pos.distance_to(goal)
	return maxf(0,pos.z-goal.z)+maxf(0,goal.x-pos.x)

func update_hud() -> void:
	if course:
		hud.update_course(driver,course.route,course.distance,course.off_route>0,Driver.CAMERA_NAMES[driver.active_view],course.rules if course.practice_enabled else null)
		return
	var goal_pos := street.goal
	var pos := driver.position
	var remaining := short_remaining(turned)
	driver.panel.set_glance_prompt(stage==1 and not s2_saw_right and not used_right_lane,pos.z-S2_CHECK_ZONE_MAX_Z)
	var objective: String = Hud.OBJECTIVES[stage]
	var hint: String = Hud.HINTS[stage]
	if turned:
		objective = "도착 구역 안으로 진입"
		hint = "중앙선을 넘지 않고 끝까지 직진" if stage == 2 else "차체 전체가 들어가면 완료"
	elif stage == 3:
		if s4_granny_active and s4_granny.position.x <= 3.25 and not s4_granny_cleared:
			objective = "전방 보행자 · 정지!"
			hint = "비상등(F) 켜짐 · 뒤차 정지 확인" if s4_hazard_warned else "할머니가 건널 때까지 완전히 멈추세요"
		elif s4_granny_cleared:
			objective = "통과 완료 · 도착 구역으로"
			hint = "비상등(F) 끄고 민트색 구역으로 직진" if driver.hazards_on else "그대로 직진해 민트색 구역에 진입"
		elif elapsed > 2.0 and driver.hazards_on and driver.speed >= 8.0:
			hint = "정상 주행 중엔 비상등(F) 끄기"
	elif stage == 4:
		if s5_straggler_active and s5_straggler.position.x <= 3.70 and not s5_straggler_cleared:
			objective = "후발 자전거 · 정지!"
			hint = "자전거가 완전히 건넌 뒤 출발하세요"
		elif s5_straggler_cleared:
			objective = "통과 완료 · 도착 구역으로"
			hint = "그대로 직진해 민트색 구역에 진입"
		elif s5_lead_active and not s5_lead_cleared:
			objective = "전방 자전거 무리 횡단 중"
			hint = "충분히 감속하며 전방을 살피세요"
		elif s5_lead_cleared:
			hint = "주차 차량 사이 사각지대 주의"
		elif elapsed > 1.6 and driver.speed < S5_MIN_EARLY_SPEED:
			hint = "초반 주행 흐름 유지 · 25 km/h 안팎"
	elif street.merge_path:
		if s3_entered_ramp:
			objective = "양보선 앞에서 합류 시점 판단"
			hint = "본선 차량과 주변 신호를 살피세요"
	elif stage == 0:
		if crossing_car.position.x >= ALLEY_CLEAR_X:
			objective = "좌우 확인 후 우회전"
			hint = right_turn_hint()
	elif crossing:
		if crossing.stopped and not crossing.cleared:
			objective = "정지선 앞 대기"
			hint = "Space 정차 유지 · 횡단보도 확인"
		elif crossing.stopped:
			hint = right_turn_hint()
		elif is_zero_approx(driver.speed) and pos.z<26:
			hint = "정지선 가까이에서 다시 멈추세요"
	elif used_right_lane:
		objective = "3차로 따라 우회전"
		hint = right_turn_hint() if pos.z<11 or short_rules.turn_side else "3차로 유지 · 교차로 접근 시 좌우 재확인"
	elif s2_right_passed:
		objective = "지금 오른쪽 3차로로 회피 →"
		hint = "앞차와 오른쪽 차를 살피며 3차로 진입" if driver.turn_signal==1 else "X 우측 깜빡이 · 3차로 진입"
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
			hint = "실선 %d m 앞 · 40~50 km/h로 살짝 띄우기" % maxi(0, roundi(pos.z - Street.S2_MERGE_DEADLINE_Z))
		else:
			hint = "40~50 km/h 유지 · 너무 느리면 뒤차 추돌"
	elif pos.z <= S2_CHECK_ZONE_MAX_Z:
		objective = "안전거리 확보 · 지금 E 확인"
		hint = "실선 %d m 앞 · 파란 차 보내고 회피" % maxi(0, roundi(pos.z - Street.S2_MERGE_DEADLINE_Z))
	else:
		objective = "안전거리 유지 · 곧 E 확인"
		hint = "뒤차 주의 · 전방 구간에서 오른쪽 거울"
	if stage==3 and s4_granny_active and not s4_granny_cleared:
		hint="Space 급제동  ·  F 비상등"
	hud.update_drive(driver.speed, Driver.CAMERA_NAMES[driver.active_view], objective, hint, remaining, driver.hazards_on, driver.hazard_lit)
	hud.update_minimap(pos, -driver.basis.z, -driver.camera.global_basis.z, street.cross_z, goal_pos, street.signal_red, used_right_lane, elapsed)
	hud.update_glances(short_rules,driver)
	hud.instruments(driver,stage,remaining,turned,used_right_lane,street)

func advance_traffic(dt: float, check_driver: bool) -> bool:
	if stage == 2 and advance_stage3_world(dt, check_driver):
		return true
	if stage == 3 and advance_stage4_world(dt, check_driver):
		return true
	if stage == 4 and advance_stage5_world(dt, check_driver):
		return true
	if stage == 0 and saw_crossing_car and not street.signal_red and turn_started_at < 0 and crossing_car.position.x > 20.7:
		var clearing_light := traffic.any(func(car: Traffic) -> bool: return car.lane == &"passing" and car.position.x < 23.0)
		if not clearing_light:
			street.set_signal(true)
	if stage == 0 and street.signal_red and turn_started_at >= 0 and elapsed-turn_started_at >= RED_AFTER_TURN:
		street.set_signal(false)
	for car in traffic:
		if not car.visible:
			continue
		if car.lane in [&"s3_left", &"s3_through", &"s3_south", &"s3_ambush", &"s4_opp", &"s4_tail", &"s5_tail", &"s5_opp"]:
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
	# Retain a departed vehicle only while it can still occur in the history.
	car.hide()
	car.collision_layer=0
	var retire:=car.create_tween()
	retire.tween_interval(Recorder.SECONDS+.15)
	retire.tween_callback(car.queue_free)

func end_route(title: String,detail: String,allow_auto_replay:=true) -> void:
	state=State.CRASHED
	record_result(title,detail,"다시 주행",false)
	display_result(allow_auto_replay)

func record_result(title: String,detail: String,action: String,success: bool) -> void:
	mouse_drag=false
	mouse_yaw=0
	sound.activate(false)
	recorder.capture(self,true)
	recorder.can_resume=course!=null and not success and recorder.span>1.0
	report={"title":title,"detail":detail,"action":action,"success":success,
		"time":elapsed,"speed":driver.velocity.length()*3.6,"points":recorder.grade(stage),"stage":stage}
	if course:
		driver.clear_course_shake()
		report.journey=course.route.start_label+" → "+course.route.end_label
		report.practice=course.practice_enabled
		if course.practice_enabled:
			report.impact_kmh=course.rules.impact_kmh
			report.hazards=course.rules.hazard_count
			report.responses=course.rules.responses
			report.reaction=course.rules.reaction_total/maxi(1,report.responses)
		report.distance=course.distance
		report.violations=course.violations
		report.points=maxi(0,report.points-8*course.violations)
		if success and course.violations>0:
			report.detail="코스를 완주했습니다. 적색 신호에 정지선을 %d회 통과했습니다."%course.violations
		return
	if street.merge_path: report.safe_merge=turned and s3_safe_committed and not s3_hazard_triggered
	if not short_rules.move_failure.is_empty(): report.move_failure=short_rules.move_failure
	if crossing:
		report.brake_distance=crossing.brake_distance
		report.stop_margin=crossing.stop_margin
	if success:
		var tips: Array[String]=[]
		if stage==1:
			if not s2_saw_right: tips.append("오른쪽 거울에서 접근하는 차를 먼저 확인하세요.")
			elif recorder.front_return<0: tips.append("거울을 본 직후 전방의 제동등을 확인하세요.")
			elif not recorder.pass_checked: tips.append("전방을 살핀 뒤 차로를 옮기기 전 오른쪽을 한 번 더 확인하세요.")
		if stage==0 and not recorder.checked_left: tips.append("합류 전 왼쪽 확인을 연습해 보세요.")
		if stage==4 and recorder.max_speed*3.6>30.5: tips.append("스쿨존에서 최고 속도를 낮춰 보세요.")
		if recorder.close_time>.1: tips.append("앞차와 간격을 더 확보하세요.")
		if recorder.discomfort>.1: tips.append("감속을 조금 더 일찍 시작해 보세요.")
		if crossing:
			report.detail="정지선에 멈추고 보행자가 다 건넌 뒤 우회전했습니다."
			if not tips.is_empty(): report.detail+=" "+tips[0]
		else:
			report.detail="모든 평가 항목을 충족했습니다." if tips.is_empty() else " ".join(tips.slice(0,2))

func display_result(allow_auto_replay:=true) -> void:
	if report.is_empty() or recorder.active: return
	if allow_auto_replay and profile.values.auto_replay and not report.success and recorder.span>.5:
		start_replay()
	else: hud.report_card(report,recorder)

func start_replay() -> void:
	if report.is_empty() or recorder.span<.1 or recorder.active: return
	cancel_restart()
	if pending and pending.is_valid(): pending.kill()
	driver.stop_impact_rumble()
	recorder.start()
	replay_view=2 if crossing and crossing.contact_view else 1
	driver.set_view(replay_view)
	hud.show_replay(recorder)
	step_replay(0.0)

func step_replay(dt: float) -> void:
	var t:=recorder.cursor+(dt*recorder.rate if recorder.going else 0.0)
	recorder.apply(self,t)
	if t>=recorder.span: recorder.going=false
	var yaw:=driver.look_yaw if replay_view==0 else 0.0
	driver.look_yaw=yaw
	driver.update_camera(maxf(.016,dt),-yaw/Driver.GLANCE_ANGLE,true)
	if crossing and replay_view==2 and crossing.contact_view: crossing.frame_replay(driver)
	if replay_view==0:
		var frame:=recorder.frames[recorder.index]
		var cluster:=driver.panel
		if course:
			cluster.progress=course.display_distance
			var instruction:=course.route.instruction(cluster.progress)
			cluster.read(driver,stage,maxf(0,instruction[3]-cluster.progress),false,true)
		else:
			cluster.set_glance_prompt(stage==1 and not frame.glanced and not frame.merged,driver.position.z-S2_CHECK_ZONE_MAX_Z)
			cluster.read(driver,stage,short_remaining(frame.turned),frame.turned,frame.merged,street)
	hud.update_replay(recorder,replay_view,driver)

func seek_replay(fraction: float) -> void:
	if not recorder.active: return
	recorder.going=false
	recorder.cursor=recorder.span*clampf(fraction,0.0,1.0)
	step_replay(0.0)

func replay_command(cmd: String) -> void:
	if not recorder.active: return
	cancel_restart()
	match cmd:
		"pause":
			if recorder.cursor>=recorder.span:
				recorder.cursor=0
				recorder.going=true
			else: recorder.going=not recorder.going
		"back","ahead":
			recorder.going=false
			recorder.cursor=clampf(recorder.cursor+(-.5 if cmd=="back" else .5),0,recorder.span)
		"view":
			replay_view=(replay_view+1)%3
			driver.set_view(replay_view)
		"rate": recorder.rate=.25 if recorder.rate>=1.0 else (1.0 if recorder.rate>.3 else .65)
		"close": stop_replay()

func stop_replay() -> void:
	if not recorder.active: return
	cancel_restart()
	recorder.apply(self,recorder.span)
	recorder.active=false
	driver.set_view(1)
	if crossing and crossing.contact_view: crossing.show_contact(driver)
	hud.report_card(report,recorder)

func rewind() -> void:
	if not recorder.can_resume or report.is_empty(): return
	if pending and pending.is_valid(): pending.kill()
	driver.stop_impact_rumble()
	var t := recorder.cursor if recorder.active else maxf(0.0,recorder.span-4.5)
	recorder.apply(self,minf(t,recorder.span-.45),true)
	report.clear()
	state=State.DRIVING
	driver.set_view(preferred_view)
	hud.show_drive(stage,driver.panel,street,false)
	sound.activate(true)
	update_hud()
