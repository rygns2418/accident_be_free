extends SceneTree

const Game = preload("res://scripts/game.gd")
var game: Game
var failures := 0
var last_follow_min_speed := INF
const DT := 1.0/60.0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if ok:
		print("PASS ", message)
	else:
		push_error(message)
		failures += 1

# Signal and check both directions. Where the test times the first sighting
# of cross traffic, the left check follows the right one in the driving loop.
func prepare_right_under_brake(left_look := -1.0) -> void:
	if game.driver.turn_signal != 1:
		game.driver.signal_turn(1)
	if left_look != 0.0 and not game.short_rules.side_checked(-1):
		for i in 27:
			game.simulate(DT, false, false, true, 0, left_look)
			await physics_frame
	for i in 24:
		game.simulate(DT, false, false, true, 0, 1)
		await physics_frame
	for i in 16:
		game.simulate(DT, false, false, true, 0, 0)
		await physics_frame

# Both inputs are fresh, but the player checks left too far up the alley
# to see through traffic. This must still test the physical conflict.
func alley_glance() -> float:
	var z := game.driver.position.z
	if z <= 20.0 and z > 16.0: return -1.0
	if z <= 16.0 and z >= 11.5: return 1.0
	return 0.0

func mirror_in_frame(side: String) -> bool:
	var glass: MeshInstance3D = game.driver.cockpit.get_node(side+"Mirror/Glass")
	var half_size: Vector2 = glass.mesh.size/2
	var camera := game.driver.camera
	var frame := camera.get_viewport().get_visible_rect().grow(-8)
	for x in [-half_size.x, half_size.x]:
		for y in [-half_size.y, half_size.y]:
			var corner := glass.to_global(Vector3(x, y, 0))
			if camera.is_position_behind(corner) or not frame.has_point(camera.unproject_position(corner)):
				return false
	return true

func run() -> void:
	game = load("res://main.tscn").instantiate()
	game.profile.persist = false
	root.add_child(game)
	game.set_physics_process(false)
	check(game.state == Game.State.MENU and game.hud.minimap == null, "stage selection on boot")
	game.primary()
	await physics_frame
	var start_dist := int(game.hud.distance_label.text)
	var map_rect := Rect2(Vector2.ZERO, game.hud.minimap.size)
	var p_map := game.hud.minimap.to_map(Vector2(game.driver.position.x, game.driver.position.z))
	var g_map := game.hud.minimap.to_map(Vector2(game.street.goal.x, game.street.goal.z))
	check(game.hud.minimap != null and game.hud.start_banner != null and map_rect.has_point(p_map) and map_rect.has_point(g_map), "driving HUD shows mission minimap framing player and goal with intro banner")
	for i in range(50):
		game.simulate(DT, true, false, false, 0, 0)
		await physics_frame
	check(int(game.hud.distance_label.text) < start_dist, "minimap remaining distance counts down while driving")
	var at := game.driver.position
	var speed := game.driver.speed
	for view in [1, 2, 0]:
		game.change_view(view)
		check(game.driver.view == view and game.driver.position == at and game.driver.speed == speed, "camera %d preserves moving car" % view)
	check(not mirror_in_frame("Left") and not mirror_in_frame("Right"), "the forward cockpit frames the road ahead of the driver")
	game.driver.update_camera(1.0, -1.0)
	check(mirror_in_frame("Left"), "the left mirror fits in a left glance")
	game.driver.update_camera(1.0, 1.0)
	check(mirror_in_frame("Right"), "the right mirror stays in frame at full right glance")
	game.simulate(DT, false, false, false, 0, 1)
	check(game.driver.look_yaw < 0 and is_zero_approx(game.driver.rotation.y), "glancing does not steer")
	for i in range(40):
		game.simulate(DT, false, false, true, 0, 0)
		await physics_frame
	check(is_zero_approx(game.driver.speed), "brake to a stop")
	game.toggle_pause()
	var paused_time := game.elapsed
	game._physics_process(DT)
	check(game.state == Game.State.PAUSED and game.elapsed == paused_time, "pause freezes scenario time")
	game.primary()
	check(game.state == Game.State.DRIVING and game.hud.minimap != null and game.hud.start_banner == null, "resume restores minimap without replaying intro banner")

	for index in [0, 1]:
		game.begin(index)
		await physics_frame
		if index == 0:
			check_inside_curb()
			for i in range(36*60):
				game.simulate(DT, false, false, true, 0, 0)
				await physics_frame
			check(not game.crossing_started, "late departure preserves the left-hand pass")
			check(game.bay_car.position.is_equal_approx(game.BayCar.START) and (-game.bay_car.basis.z).is_equal_approx(Vector3.RIGHT), "parked car faces along the main road at the corner bay")
			await yield_at_alley(10.0)
			check(game.bay_released and game.bay_car.distance > 0 and game.turn_started_at < 0, "the right-hand car has already moved during the left glance")
			var probe := KinematicCollision3D.new()
			check(not game.driver.test_move(game.driver.transform, Vector3.FORWARD*(game.driver.position.z+1), probe), "passing car leaves the near lane clear of the alley mouth")
			await reveal_bay_car(1.0)
		else:
			check(is_equal_approx(game.driver.speed, Game.S2_CRUISE_SPEED), "stage 2 starts rolling with arterial traffic")
			for i in range(45):
				game.simulate(DT, false, false, false, 0, 1.0)
				await physics_frame
			check(not game.s2_right_started and not game.s2_saw_right and not game.s2_lead_braked and game.driver.speed >= Game.S2_CRUISE_SPEED - 0.1, "auto-cruise grace holds speed and an early right glance does not spend the blue car")
			while game.state == Game.State.DRIVING and (game.driver.position.z > 78.0 or game.driver.position.z - game.s2_lead_car.position.z < 21.0) and game.elapsed < 12.0:
				var pace_gas := game.driver.speed < 11.8
				var pace_trim := game.driver.speed > 12.2
				game.simulate(DT, pace_gas, pace_trim, false, 0, 0)
				await physics_frame
			var min_swoop_speed := game.driver.speed
			while game.state == Game.State.DRIVING and not game.s2_right_passed and game.elapsed < 20.0:
				game.simulate(DT, false, false, false, 0, 1.0)
				min_swoop_speed = minf(min_swoop_speed, game.driver.speed)
				await physics_frame
			check(game.s2_saw_right and game.s2_right_passed and game.s2_lead_braked and game.state == Game.State.DRIVING and min_swoop_speed > 3.5, "building a safe gap lets the blue car pass while still rolling (min %.1f m/s)" % min_swoop_speed)
		await follow_route(index)
		check(game.short_rules.turn_side == 1, "stage %d validated the right turn on the driven route" % [index+1])
		check(game.state == Game.State.CLEAR, "stage %d reaches goal by driving, endpoint %s" % [index+1, game.driver.position])
		if index == 0:
			check(game.turn_started_at >= 0 and not game.street.signal_red and game.bay_car.lane == &"queue", "braking during the merge leaves a playable exit")
		game.primary()
		check((game.state == Game.State.DRIVING and game.stage == index + 1) if index + 1 < Game.Shorts.IDS.size() else game.state == Game.State.MENU, "stage result advances")
	for camera_index in [0, 1, 2]:
		game.begin(0)
		game.change_view(camera_index)
		await physics_frame
		for i in range(18*60 if camera_index != 0 else 1):
			game.simulate(DT, false, false, true, 0, 0)
			await physics_frame
		check(not game.crossing_started, "waiting at spawn preserves the main-road pass")
		await yield_at_alley(10.0)
		await follow_route(0)
		check(game.state == Game.State.CLEAR and game.saw_crossing_car and game.driver.active_view == camera_index, "checking left and yielding clears stage 1 in view %d" % camera_index)
		await check_blind_creep(camera_index)
	var early_hit := await turn_into_traffic(13.0, 0.0, 10.1)
	check(early_hit.x < -0.7, "accelerating early into a blind turn still hits the yellow car on the left side")
	var looked_hit := await turn_into_traffic(32.0, -1.0)
	check(game.saw_crossing_car and looked_hit.x < -0.7, "seeing the through car and accelerating across it still causes a real collision")
	var later_hit := await turn_into_traffic(0.0, 0.0)
	check(later_hit.x < -0.7 and later_hit.z < -0.5, "holding approach speed places the front half of the car in the same crossing traffic")
	await check_departure_from_line(false)
	await check_departure_from_line(true)
	await check_departure_from_line(true, true)
	await turn_into_traffic(9.0, 0.0)
	await check_blind_escape_attempts()
	game.begin(0)
	await physics_frame
	await yield_at_alley(10.0)
	await reveal_bay_car(1.0)
	await follow_route(0, true)
	var tail_contact := KinematicCollision3D.new()
	var to_tail := game.driver.position.direction_to(game.bay_car.position)
	var hit_tail := game.driver.test_move(game.driver.global_transform, to_tail*0.22, tail_contact, 0.035, true) and tail_contact.get_collider() == game.bay_car
	check(game.state == Game.State.CRASHED and hit_tail and game.turn_started_at >= 0 and game.elapsed-game.turn_started_at < 1.8, "continued acceleration makes contact during the turn (%.2f s after turn-in)" % (game.elapsed-game.turn_started_at))
	game.begin(0)
	game.driver.position.x = -1.2
	await physics_frame
	await yield_at_alley(10.0)
	await reveal_bay_car(1.0)
	await follow_route(0, true)
	to_tail = game.driver.position.direction_to(game.bay_car.position)
	hit_tail = game.driver.test_move(game.driver.global_transform, to_tail*0.22, tail_contact, 0.035, true) and tail_contact.get_collider() == game.bay_car
	check(game.state == Game.State.CRASHED and hit_tail, "even a wider right turn without braking runs into the blocking bay car")
	game.begin(0)
	game.driver.position.x = 0.75
	await physics_frame
	await yield_at_alley(10.0)
	await prepare_right_under_brake()
	var reveal_gap := INF
	for i in range(200):
		if game.state != Game.State.DRIVING:
			break
		var looking_back := -game.driver.rotation.y >= deg_to_rad(45)
		game.simulate(DT, true, false, false, 1, 1 if looking_back else -1)
		if looking_back and is_inf(reveal_gap) and not game.bay_car.out_of_view(game.driver.camera):
			var bumper := game.driver.to_global(Vector3(game.Driver.HALF_WIDTH, 0, -game.Driver.HALF_LENGTH))
			var local := game.bay_car.to_local(bumper)
			reveal_gap = Vector2(maxf(absf(local.x)-game.Driver.HALF_WIDTH, 0), maxf(absf(local.z)-game.Traffic.CAR_LENGTH/2, 0)).length()
		await physics_frame
	check(reveal_gap > 0 and reveal_gap < 1.2, "looking back mid-turn reveals the merging car right ahead of the front bumper (%.2f m)" % reveal_gap)
	to_tail = game.driver.position.direction_to(game.bay_car.position)
	hit_tail = game.driver.test_move(game.driver.global_transform, to_tail*0.22, tail_contact, 0.035, true) and tail_contact.get_collider() == game.bay_car
	check(game.state == Game.State.CRASHED and hit_tail, "holding W+D from the inside approach meets the merging car")
	# Normal stop-line right turn immediately behind the passing yellow car hits the bay car
	game.begin(0)
	await physics_frame
	while game.state == Game.State.DRIVING and game.driver.position.z > 8.4 and game.elapsed < 12:
		game.simulate(DT, game.driver.speed < 4.5, false, false, 0, 0)
		await physics_frame
	await prepare_right_under_brake(0.0)
	while game.state == Game.State.DRIVING and game.elapsed < 20 and (not game.saw_crossing_car or game.crossing_car.position.x < 1.0):
		game.simulate(DT, false, false, true, 0, -1)
		await physics_frame
	for i in range(240):
		if game.state != Game.State.DRIVING:
			break
		var steer := 1.0 if game.driver.rotation.y > -1.52 else 0.0
		game.simulate(DT, true, false, false, steer, 0.0)
		await physics_frame
	to_tail = game.driver.position.direction_to(game.bay_car.position)
	hit_tail = game.driver.test_move(game.driver.global_transform, to_tail*0.25, tail_contact, 0.035, true) and tail_contact.get_collider() == game.bay_car
	check(game.state == Game.State.CRASHED and hit_tail, "turning right from the stop line immediately behind the yellow car without braking hits the bay car")
	# Yielding to the bay car keeps it stopped across the corner for TURN_HOLD before moving on
	game.begin(0)
	await physics_frame
	await yield_at_alley(10.0)
	await prepare_right_under_brake()
	while game.state == Game.State.DRIVING and game.turn_started_at < 0.0 and game.elapsed < 20.0:
		game.simulate(DT, game.driver.speed < 4.5, false, false, 1.0, 0.0)
		await physics_frame
	var held_at_35 := false
	while game.state == Game.State.DRIVING and game.elapsed - game.turn_started_at < 3.6:
		game.simulate(DT, false, false, true, 0.0, 0.0)
		await physics_frame
	held_at_35 = game.bay_car.lane == &"bay" and absf(game.bay_car.distance - game.BayCar.ACROSS_TURN) < 0.02 and is_zero_approx(game.bay_car.speed)
	check(held_at_35, "the bay car remains stopped across the turn for over 3.5 s before pulling away")
	game.begin(0)
	await physics_frame
	for camera_index in [0, 1, 2]:
		await check_stationary_glance(camera_index)
		if camera_index == 1:
			for i in range(25):
				game.simulate(DT, false, false, true, 0, -1)
				await physics_frame
			await yield_at_alley(10.0)
			await follow_route(0)
			check(game.state == Game.State.CLEAR, "a fresh glance after a long stop allows a full clear")
	await yield_at_alley(10.0, false)
	check(game.saw_crossing_car and not game.short_rules.side_checked(-1), "the car already passed, but the left check expires during a long wait")
	await follow_route(0, false, false)
	check(game.state == Game.State.CLEAR, "checking both sides again after a long wait allows a safe turn")
	game.begin(0)
	await physics_frame
	game.driver.position.x = 0.70
	while game.driver.position.z > 12.5 and game.elapsed < 12:
		game.simulate(DT, game.driver.speed < 3.0, false, false, 0, 0)
		await physics_frame
	for i in range(45):
		game.simulate(DT, false, false, true, 0, -1)
		await physics_frame
	check(not game.crossing_started and not game.saw_crossing_car and not game.bay_released, "looking left far up the alley at z=12.5 does not spawn or spend the yellow car")
	while game.driver.position.z > 10.2 and game.elapsed < 18:
		game.simulate(DT, game.driver.speed < 3.0, false, false, 0, 0)
		await physics_frame
	for i in range(25):
		game.simulate(DT, game.driver.speed < 3.0, false, false, 0, -1)
		await physics_frame
		if game.bay_released:
			break
	await reveal_bay_car(1.0)
	check(game.driver.speed > 1.5, "the same main-road car is visible while approaching from the right side of the alley")
	await check_stage2_hazards()
	game.begin(1)
	await physics_frame
	for i in range(60):
		game.simulate(DT, true, false, false, 0, 0)
		await physics_frame
	check(game.state == Game.State.DRIVING and game.driver.speed > Game.S2_CRUISE_SPEED and game.hud.dash.speed > 60 and not game.s2_lead_braked, "stage 2 accelerates immediately above 60 km/h (%.1f km/h)" % (game.driver.speed*3.6))
	for i in range(600):
		if game.state != Game.State.DRIVING:
			break
		game.simulate(DT, true, false, false, 0, 0)
		await physics_frame
	check(game.state == Game.State.CRASHED, "driving full throttle into the lead car reports impact")
	game.primary()
	check(game.state == Game.State.DRIVING and is_zero_approx(game.elapsed) and is_equal_approx(game.driver.speed, Game.S2_CRUISE_SPEED) and not game.used_right_lane and not game.s2_right_started and not game.s2_saw_right and game.s2_saw_right_at < 0.0 and not game.s2_lead_braked and not game.s2_tail_attacking, "retry resets stage 2 rolling state, traffic, and checkpoints")
	await prepare_right_under_brake()
	game.driver.position = game.street.goal
	game.driver.rotation.y = -PI/2
	game.simulate(DT, false, false, true, 0, 0)
	check(game.state == Game.State.DRIVING, "stage 2 requires right-lane approach")
	var light_bump := await check_curb_shake(0, 2.0)
	var hard_bump := await check_curb_shake(0, 12.0)
	check(hard_bump > light_bump*2, "a faster curb impact produces a stronger cockpit jolt")
	for view in [1, 2]:
		await check_curb_shake(view, 10.0)
	await check_side_impact_retry()
	await check_centerline_oncoming_crash()
	await check_stage3()
	await check_stage4()
	await check_stage5()
	game.free()
	quit(0 if failures == 0 else 1)

func check_curb_shake(view: int, speed: float) -> float:
	game.begin(0)
	await physics_frame
	game.driver.position = Vector3(0.0, 0, 32)
	game.driver.rotation.y = -PI/2
	game.driver.speed = speed
	game.change_view(view)
	await physics_frame
	for i in range(60):
		game.simulate(DT, false, false, false, 0, 0)
		if game.state == Game.State.CRASHED:
			break
		await physics_frame
	var kick := game.driver.camera.global_transform
	var body_at_contact := game.driver.transform
	check(game.state == Game.State.CRASHED and game.hud.speed_label != null, "curb contact starts feedback before the report in view %d" % view)
	check(game.driver.active_view == 1 and game.driver.view == view and game.driver.exterior.visible and not game.driver.cockpit.visible and game.driver.camera.projection == Camera3D.PROJECTION_PERSPECTIVE, "curb contact switches view %d to third-person while preserving preference" % view)
	for i in range(32):
		await process_frame
	var settled := game.driver.camera.global_transform
	check(not kick.is_equal_approx(settled) and game.driver.transform == body_at_contact and game.hud.speed_label == null, "view %d settles on the crash report without moving the car" % view)
	return kick.origin.distance_to(settled.origin)

func check_side_impact_retry() -> void:
	game.begin(0)
	await physics_frame
	game.driver.position = Vector3(0, 0, 2.55)
	game.change_view(0)
	game.crossing_car.position.x = -4.8
	game.crossing_car.show()
	game.crossing_car.collision_layer = 2
	game.crossing_started = true
	game.crossing_car.cruise = Game.THROUGH_SPEED
	game.crossing_car.speed = Game.THROUGH_SPEED
	await physics_frame
	for i in range(30):
		game.simulate(DT, false, false, true, 0, 0)
		if game.state == Game.State.CRASHED:
			break
		await physics_frame
	var kick_x := game.driver.camera.global_position.x
	var frames_both := game.driver.camera.is_position_in_frustum(game.driver.global_position + Vector3.UP * 0.7) and game.driver.camera.is_position_in_frustum(game.crossing_car.global_position + Vector3.UP * 0.7)
	check(game.state == Game.State.CRASHED and game.driver.speed == 0 and game.driver.active_view == 1 and frames_both, "a side impact from cockpit switches to third-person framing both cars")
	game.primary()
	var new_camera := game.driver.camera.global_transform
	for i in range(32):
		await process_frame
	check(game.state == Game.State.DRIVING and game.driver.active_view == 0 and game.hud.speed_label != null and game.driver.camera.global_transform == new_camera, "retry during the jolt cancels the old shake, restores cockpit view, and drops the pending report")
	game.begin(0)
	await physics_frame
	game.driver.position = Vector3(0, 0, 2.55)
	game.change_view(0)
	game.crossing_car.position.x = -4.8
	game.crossing_car.show()
	game.crossing_car.collision_layer = 2
	game.crossing_started = true
	game.crossing_car.cruise = Game.THROUGH_SPEED
	game.crossing_car.speed = Game.THROUGH_SPEED
	await physics_frame
	for i in range(30):
		game.simulate(DT, false, false, true, 0, 0)
		if game.state == Game.State.CRASHED:
			break
		await physics_frame
	kick_x = game.driver.camera.global_position.x
	for i in range(32):
		await process_frame
	check(kick_x > game.driver.camera.global_position.x + 0.05, "a moving car striking from the left jolts the third-person crash camera to the right")

func check_stage2_hazards() -> void:
	# 1. Right mirror frames the blue car inside the check zone across all views via cockpit glance
	for view in [0, 1, 2]:
		game.begin(1)
		game.change_view(view)
		await physics_frame
		while game.driver.position.z > 74.0 and game.elapsed < 10.0:
			game.simulate(DT, game.driver.speed < Game.S2_CRUISE_SPEED, false, false, 0, 0)
			await physics_frame
		var mirror_saw := false
		var checked_first_sight := false
		var braked_immediately := false
		for i in range(40):
			game.simulate(DT, false, false, true, 0, 1.0)
			await physics_frame
			if game.s2_saw_right and not checked_first_sight:
				checked_first_sight = true
				braked_immediately = game.s2_lead_braked
			var rear_right := game.driver.mirrors[1].get_camera_3d()
			if game.s2_right_car.visible and rear_right.is_position_in_frustum(game.s2_right_car.global_position + Vector3.UP * 0.7):
				mirror_saw = true
		check(mirror_saw and game.s2_saw_right and not braked_immediately and game.s2_lead_braked, "right mirror camera reveals the approaching blue car without instant lead braking in stage 2 view %d" % view)
	# 2. Slowing down too much before the emergency brake gets rear-ended by the tail car
	game.begin(1)
	game.change_view(0)
	await physics_frame
	while game.state == Game.State.DRIVING and game.elapsed < 12.0:
		var brake_early := game.driver.speed > 3.5
		game.simulate(DT, false, brake_early, false, 0.0, 0.0)
		await physics_frame
	check(game.state == Game.State.CRASHED and game.s2_tail_attacking and game.driver.active_view == 1 and game.driver.position.distance_to(game.s2_tail_car.position) < 4.9, "slowing far below traffic flow triggers a rear-end crash in third-person")
	# 2b. Dropping too far behind the lead car while still above minimum speed also triggers a rear-end crash
	game.begin(1)
	game.change_view(0)
	await physics_frame
	while game.state == Game.State.DRIVING and game.elapsed < 12.0:
		var hold_lag := game.driver.speed < Game.S2_MIN_PACE + 0.35
		var trim := game.driver.speed > Game.S2_MIN_PACE + 0.55
		game.simulate(DT, hold_lag, trim, false, 0.0, 0.0)
		await physics_frame
	check(game.state == Game.State.CRASHED and game.s2_tail_attacking and game.driver.position.distance_to(game.s2_tail_car.position) < 4.9, "letting the gap to the lead car grow too wide triggers a rear-end crash")
	# 3. Blind lane change into lane 3 unconditionally hits the blue right-lane car
	game.begin(1)
	game.change_view(0)
	await physics_frame
	game.driver.signal_turn(1)
	while game.state == Game.State.DRIVING and game.elapsed < 10.0:
		var steer := 0.55 if game.driver.position.z < 92.0 and game.driver.position.x < 4.0 else 0.0
		game.simulate(DT, game.driver.speed < Game.S2_CRUISE_SPEED, false, false, steer, 0.0)
		await physics_frame
	check(game.state == Game.State.CRASHED and not game.s2_saw_right and game.driver.active_view == 1 and game.driver.position.distance_to(game.s2_right_car.position) < 5.2, "changing into lane 3 without checking right hits the blue car in third-person")
	# 4. Safe gap (~22 m) + rolling E glance: fail to steer hits lead car; swooping right immediately clears without stopping
	for swoop_right: bool in [false, true]:
		game.begin(1)
		game.change_view(0)
		await physics_frame
		while game.state == Game.State.DRIVING and (game.driver.position.z > 78.0 or game.driver.position.z - game.s2_lead_car.position.z < 22.0) and game.elapsed < 12.0:
			var pace_gas := game.driver.speed < 11.8
			var pace_trim := game.driver.speed > 12.2
			game.simulate(DT, pace_gas, pace_trim, false, 0.0, 0.0)
			await physics_frame
		while game.state == Game.State.DRIVING and not game.s2_right_passed and game.elapsed < 18.0:
			game.simulate(DT, false, false, false, 0.0, 1.0)
			await physics_frame
		var gap_when_clear := (game.driver.position.z - game.s2_lead_car.position.z) - Game.Traffic.CAR_LENGTH
		var lead_stopped_when_clear := game.s2_lead_braked and is_zero_approx(game.s2_lead_car.speed)
		if swoop_right:
			await follow_route(1, false)
			check(lead_stopped_when_clear and game.state == Game.State.CLEAR and game.used_right_lane and last_follow_min_speed > 3.5, "with safe distance, swooping right immediately after the blue car clears dodges the stopped lead car and clears stage 2 without stopping (gap %.2f m, min %.1f m/s)" % [gap_when_clear, last_follow_min_speed])
		else:
			while game.state == Game.State.DRIVING and game.elapsed < 18.0:
				game.simulate(DT, game.driver.speed < 8.0, false, false, 0.0, 0.0)
				await physics_frame
			check(game.state == Game.State.CRASHED and game.s2_lead_braked and game.driver.position.distance_to(game.s2_lead_car.position) < 4.8, "with safe distance, failing to steer right after the blue car passes still rear-ends the stopped lead car (gap %.2f m)" % gap_when_clear)
	# 5. Tailgating without safe distance (~14.5 m) fails whether holding pace (hits lead), panicking on brake (rear-ended), or swerving early (hits blue)
	for mode: String in ["hold", "panic_brake", "swerve_early"]:
		game.begin(1)
		game.change_view(0)
		if mode == "swerve_early": game.driver.signal_turn(1)
		await physics_frame
		while game.driver.position.z > 74.0 and game.elapsed < 10.0:
			game.simulate(DT, game.driver.speed < Game.S2_CRUISE_SPEED, false, false, 0.0, 0.0)
			await physics_frame
		while game.state == Game.State.DRIVING and game.elapsed < 14.0:
			var brake := mode == "panic_brake" and game.s2_lead_braked
			var gas := mode != "panic_brake" and game.driver.speed < Game.S2_CRUISE_SPEED
			var steer := 0.85 if mode == "swerve_early" and game.s2_saw_right and game.driver.position.x < 4.0 else 0.0
			game.simulate(DT, gas, false, brake, steer, 1.0)
			await physics_frame
		check(game.state == Game.State.CRASHED and game.s2_gap_at_brake < Game.S2_SAFE_LEAD_GAP, "tailgating without safe distance crashes on '%s'" % mode)
	# 6. Skipping E past z=42 prevents late mirror cheese and staying in lane 2 past the solid line fails
	game.begin(1)
	game.change_view(0)
	await physics_frame
	while game.state == Game.State.DRIVING and game.elapsed < 16.0:
		var late_peek := 1.0 if game.driver.position.z <= 37.0 else 0.0
		var keep_pace := game.driver.speed < Game.S2_CRUISE_SPEED
		game.simulate(DT, keep_pace, false, false, 0.0, late_peek)
		await physics_frame
	check(game.state == Game.State.CRASHED and not game.s2_saw_right and game.driver.active_view == 1 and game.hud.speed_label == null, "cruising past the dashed merge zone without checking E fails as a missed right turn even with a late glance")
	# 7. Even after checking E validly and passing the blue car, staying in lane 2 across the solid line fails
	game.begin(1)
	game.change_view(0)
	await physics_frame
	game.s2_saw_right = true
	game.s2_right_passed = true
	game.s2_lead_braked = true
	game.s2_lead_car.position.z = 7.0
	game.s2_lead_car.speed = 0.0
	game.driver.position = Vector3(0.0, 0.0, game.Street.S2_MERGE_DEADLINE_Z + 1.5)
	game.driver.speed = 6.0
	await physics_frame
	for i in range(60):
		if game.state != Game.State.DRIVING:
			break
		game.simulate(DT, true, false, false, 0.0, 0.0)
		await physics_frame
	check(game.state == Game.State.CRASHED and game.hud.speed_label == null and game.driver.active_view == 1, "crossing the solid merge deadline line still inside lane 2 fails immediately")

func check_centerline_oncoming_crash() -> void:
	# Stage 1: swinging wide across the yellow centerline after yielding to the yellow car hits an oncoming straight car
	game.begin(0)
	game.change_view(0)
	await physics_frame
	await yield_at_alley(10.0)
	await prepare_right_under_brake()
	for i in range(260):
		if game.state != Game.State.DRIVING:
			break
		var steer := 1.0 if game.driver.position.z <= 3.0 and game.driver.rotation.y > -1.52 else 0.0
		game.simulate(DT, game.driver.speed < 6.5, false, false, steer, 0.0)
		await physics_frame
	check(game.state == Game.State.CRASHED and game.oncoming_triggered and game.driver.active_view == 1 and game.driver.position.distance_to(game.oncoming_car.position) < 5.0, "stage 1 wide right turn across the yellow centerline triggers an unavoidable oncoming crash in third-person")
	# Stage 1: crossing slightly over the centerline then immediately swerving hard right still hits the oncoming car
	game.begin(0)
	game.change_view(0)
	await physics_frame
	await prepare_right_under_brake()
	game.saw_crossing_car = true
	game.crossing_car.position.x = 40.0
	game.driver.position = Vector3(14.0, 0.0, 0.65)
	game.driver.rotation.y = -PI / 2.0 + deg_to_rad(8.0)
	game.driver.speed = 6.0
	await physics_frame
	for i in range(120):
		if game.state != Game.State.DRIVING:
			break
		var steer := 1.0 if game.oncoming_triggered else -0.4
		game.simulate(DT, true, false, false, steer, 0.0)
		await physics_frame
	check(game.state == Game.State.CRASHED and game.oncoming_triggered and game.driver.position.distance_to(game.oncoming_car.position) < 5.0, "swerving back right after crossing the centerline still collides with the oncoming car")
	# Stage 2: drifting across the yellow centerline during the right turn also triggers the oncoming crash
	game.begin(1)
	game.change_view(0)
	await physics_frame
	await prepare_right_under_brake()
	game.used_right_lane = true
	game.driver.position = Vector3(8.5, 0.0, game.street.cross_z + 1.2)
	game.driver.rotation.y = -PI / 2.0 + deg_to_rad(25.0)
	game.driver.speed = 7.0
	await physics_frame
	for i in range(120):
		if game.state != Game.State.DRIVING:
			break
		var steer := 1.0 if game.driver.rotation.y > -1.52 else 0.0
		game.simulate(DT, true, false, false, steer, 0.0)
		await physics_frame
	check(game.state == Game.State.CRASHED and game.oncoming_triggered and game.driver.active_view == 1 and game.driver.position.distance_to(game.oncoming_car.position) < 5.0, "stage 2 wide right turn across the yellow centerline triggers an oncoming crash")

func check_inside_curb() -> void:
	var space := game.street.get_world_3d().direct_space_state
	var half := game.Street.ALLEY_HALF
	for expected: Vector3 in [Vector3(half, 0.15, 14.0), Vector3(half + 0.80, 0.15, 9.15)]:
		var ray := PhysicsRayQueryParameters3D.create(Vector3(0, expected.y, expected.z), expected+Vector3.RIGHT*3, 1)
		var hit := space.intersect_ray(ray)
		check(not hit.is_empty() and expected.distance_to(hit.position) < 0.06, "narrow alley sidewalk edge blocks the inside line at z %.2f" % expected.z)

func check_blind_escape_attempts() -> void:
	# 1. Full-throttle early blind right turn clearing the parked corner car
	game.begin(0)
	game.driver.signal_turn(1)
	game.driver.position.x = 0.2
	await physics_frame
	while game.state == Game.State.DRIVING and game.elapsed < 10.0:
		var steer := 1.0 if game.driver.position.z <= 11.2 and game.driver.rotation.y > -1.52 else 0.0
		game.simulate(DT, true, false, false, steer, alley_glance())
		await physics_frame
	check(game.state == Game.State.CRASHED and not game.saw_crossing_car and game.crossing_car.visible and game.driver.position.distance_to(game.crossing_car.position) < 5.0, "full-throttle early blind right turn still collides with the yellow car")
	# 2. Coasting and feathering brake across the stop line after looking left early
	game.begin(0)
	game.driver.signal_turn(1)
	await physics_frame
	while game.state == Game.State.DRIVING and game.elapsed < 16.0:
		var near_mouth := game.driver.position.z <= 9.0 and game.driver.position.z >= 3.5
		var feather_brake := near_mouth and int(game.elapsed * 20.0) % 2 == 0 and game.driver.speed > 1.8
		var gas := not feather_brake and game.driver.speed < 4.5
		var steer := 1.0 if game.driver.position.z <= 9.5 and game.driver.rotation.y > -1.52 else 0.0
		game.simulate(DT, gas, feather_brake, false, steer, alley_glance())
		await physics_frame
	check(game.state == Game.State.CRASHED and not game.saw_crossing_car and game.crossing_car.visible and game.driver.position.distance_to(game.crossing_car.position) < 5.0, "feathering brake into a blind turn still collides with the yellow car")
	# 3. Very slow blind creep across the through lane
	game.begin(0)
	game.driver.signal_turn(1)
	await physics_frame
	while game.state == Game.State.DRIVING and game.elapsed < 28.0:
		var gas := game.driver.speed < (1.2 if game.driver.position.z <= 10.0 else 6.0)
		var steer := 1.0 if game.driver.position.z <= 8.5 and game.driver.rotation.y > -1.52 else 0.0
		game.simulate(DT, gas, false, false, steer, alley_glance())
		await physics_frame
	check(game.state == Game.State.CRASHED and not game.saw_crossing_car and game.crossing_car.visible and game.driver.position.distance_to(game.crossing_car.position) < 5.0, "slow blind creep across the lane still collides with the yellow car")
	# 4. Realistic human cornering with an early left check: lift off gas or brake from 6 m/s down to 1.8 m/s before turning
	for view in [0, 1]:
		for coast_from: float in [16.0, 13.0, 10.5, 8.5]:
			game.begin(0)
			game.driver.signal_turn(1)
			game.change_view(view)
			await physics_frame
			var cleared_early := false
			while game.state == Game.State.DRIVING and game.elapsed < 22.0:
				var gas := game.driver.speed < 6.0 if game.driver.position.z > coast_from else game.driver.speed < 2.2
				var steer := 1.0 if game.driver.position.z <= 9.2 and game.driver.rotation.y > -1.52 else 0.0
				game.simulate(DT, gas, false, false, steer, alley_glance())
				if game.crossing_car.visible and game.crossing_car.position.x > 0.0 and game.driver.position.z - game.Driver.HALF_LENGTH > Game.THROUGH_LANE_Z + game.Driver.HALF_WIDTH:
					cleared_early = true
				await physics_frame
			check(not cleared_early and game.state == Game.State.CRASHED and not game.saw_crossing_car and game.crossing_car.visible and game.driver.position.distance_to(game.crossing_car.position) < 5.0, "coasting from z=%.1f with an early left check in view %d collides instead of letting yellow pass early" % [coast_from, view])
	# 5. Smooth braking from 6.5 m/s down to 1.5 m/s into a blind right turn (both cockpit and rear view)
	for view in [0, 1]:
		game.begin(0)
		game.driver.signal_turn(1)
		game.change_view(view)
		await physics_frame
		var cleared_early := false
		while game.state == Game.State.DRIVING and game.elapsed < 24.0:
			var slowing := game.driver.position.z <= 14.0 and game.driver.position.z > 6.8 and game.driver.speed > 1.5
			var gas := not slowing and (game.driver.speed < 6.5 if game.driver.position.z > 14.0 else game.driver.speed < 3.6)
			var steer := 1.0 if game.driver.position.z <= 8.8 and game.driver.rotation.y > -1.52 else 0.0
			game.simulate(DT, gas, slowing, false, steer, alley_glance())
			if game.crossing_car.visible and game.crossing_car.position.x > 0.0 and game.driver.position.z - game.Driver.HALF_LENGTH > Game.THROUGH_LANE_Z + game.Driver.HALF_WIDTH:
				cleared_early = true
			await physics_frame
		check(not cleared_early and game.state == Game.State.CRASHED and not game.saw_crossing_car and game.crossing_car.visible and game.driver.position.distance_to(game.crossing_car.position) < 5.0, "braking smoothly into a blind turn in view %d still hits the yellow car" % view)
	# 6. Rolling pause with an early left check (0.8s stop right before entering), then accelerating right
	for pause_sec: float in [0.5, 1.2, 2.5]:
		game.begin(0)
		game.driver.signal_turn(1)
		game.change_view(0)
		await physics_frame
		var stopped_at := -1.0
		var cleared_early := false
		while game.state == Game.State.DRIVING and game.elapsed < 22.0:
			if stopped_at < 0.0 and game.driver.position.z <= 7.8:
				stopped_at = game.elapsed
			var pausing := stopped_at >= 0.0 and game.elapsed - stopped_at < pause_sec
			var gas := not pausing and (game.driver.speed < 5.2 if stopped_at < 0.0 else true)
			var steer := 1.0 if not pausing and game.driver.position.z <= 8.5 and game.driver.rotation.y > -1.52 else 0.0
			game.simulate(DT, gas, false, pausing, steer, alley_glance())
			if game.crossing_car.visible and game.crossing_car.position.x > 0.0 and game.driver.position.z - game.Driver.HALF_LENGTH > Game.THROUGH_LANE_Z + game.Driver.HALF_WIDTH:
				cleared_early = true
			await physics_frame
		check(not cleared_early and game.state == Game.State.CRASHED and not game.saw_crossing_car and game.crossing_car.visible and game.driver.position.distance_to(game.crossing_car.position) < 5.0, "pausing %.1fs with an early left check then turning still hits the yellow car without early pass" % pause_sec)
	# 7. Tap-and-stop blind creeping with an early left check
	game.begin(0)
	game.driver.signal_turn(1)
	game.change_view(0)
	await physics_frame
	var tap_cleared_early := false
	while game.state == Game.State.DRIVING and game.elapsed < 30.0:
		var near := game.driver.position.z <= 12.0
		var cycle := fmod(game.elapsed, 1.1)
		var gas := (not near and game.driver.speed < 6.0) or (near and cycle < 0.38)
		var brake := near and cycle >= 0.55 and cycle < 0.9
		var steer := 1.0 if game.driver.position.z <= 8.5 and game.driver.rotation.y > -1.52 else 0.0
		game.simulate(DT, gas, false, brake, steer, alley_glance())
		if game.crossing_car.visible and game.crossing_car.position.x > 0.0 and game.driver.position.z - game.Driver.HALF_LENGTH > Game.THROUGH_LANE_Z + game.Driver.HALF_WIDTH:
			tap_cleared_early = true
		await physics_frame
	check(not tap_cleared_early and game.state == Game.State.CRASHED and not game.saw_crossing_car and game.crossing_car.visible and game.driver.position.distance_to(game.crossing_car.position) < 5.0, "tap-and-stop blind creeping with an early left check never lets the yellow car pass early and still hits")

func turn_into_traffic(accelerate_at_z: float, glance: float, steer_at_z := 9.5) -> Vector3:
	game.begin(0)
	game.driver.signal_turn(1)
	await physics_frame
	while game.state == Game.State.DRIVING and game.elapsed < 10:
		var gas := game.driver.speed < 4.5 or game.driver.position.z < accelerate_at_z
		var steer := 1.0 if game.driver.position.z <= steer_at_z and game.driver.rotation.y > -1.52 else 0.0
		var check_right := game.driver.position.z < 24 and game.driver.position.z > 16
		var look := alley_glance() if glance == 0.0 else (1.0 if check_right else glance)
		game.simulate(DT, gas, false, false, steer, look)
		await physics_frame
	var contact := KinematicCollision3D.new()
	var to_car := game.driver.position.direction_to(game.crossing_car.position)
	var touching := game.driver.test_move(game.driver.global_transform, to_car*0.25, contact, 0.035, true)
	var hit := game.state == Game.State.CRASHED and touching and contact.get_collider() == game.crossing_car
	check(hit, "entering into the path of the left-hand car makes physical contact")
	return game.driver.to_local(contact.get_position()) if hit else Vector3.ZERO

func reveal_bay_car(glance: float) -> void:
	var returned_at := game.elapsed
	for i in range(45):
		game.simulate(DT, false, false, true, 0, glance)
		await physics_frame
		if not game.bay_car.out_of_view(game.driver.camera):
			break
	check(game.state == Game.State.DRIVING and not game.bay_car.out_of_view(game.driver.camera) and game.elapsed-returned_at < 0.3 and game.bay_car.position.x >= game.BayCar.START.x and game.bay_car.distance > 0, "the original curbside car is already pulling out when the driver looks back")

func check_stationary_glance(camera_index: int) -> void:
	game.begin(0)
	game.change_view(camera_index)
	await physics_frame
	while game.driver.position.z > 9.8:
		game.simulate(DT, game.driver.speed < 4.2, false, false, 0, 0)
		await physics_frame
	for i in range(24*60):
		game.simulate(DT, false, false, true, 0, 0)
		await physics_frame
	check(not game.entered_road and not game.bay_released and game.bay_car.distance == 0, "waiting at the mouth leaves the bay car in place")
	game.simulate(DT, false, false, true, 0, -1)
	check(not game.bay_released, "a single input tick before the camera turns does not count")
	for i in range(25):
		if game.bay_released:
			break
		game.simulate(DT, false, false, true, 0, -1)
		await physics_frame
	var hidden := game.bay_car.out_of_view(game.driver.camera)
	check(game.bay_released and game.bay_car.distance > 0 and hidden and game.driver.active_view == 0 and game.driver.speed == 0, "bay car moves on the first blind-spot frame, even at rest")
	if camera_index == 2:
		for i in range(8*60):
			game.simulate(DT, false, false, true, 0, -1)
			await physics_frame
		check(game.bay_car.lane == &"bay" and absf(game.bay_car.distance-game.BayCar.ACROSS_TURN) < 0.001, "a long left glance leaves the blue car angled into the receiving lane before turn-in")
	await reveal_bay_car(1.0)
	for i in range(24*60):
		game.simulate(DT, false, false, true, 0, 0)
		await physics_frame
	var hold := game.BayCar.ACROSS_TURN if game.saw_crossing_car else game.BayCar.NOSE_OUT
	check(game.driver.active_view == camera_index and absf(game.bay_car.distance-hold) < 0.001 and game.turn_started_at < 0, "the bay car holds its staged position until the driver turns even after a long stop")

func crossing_visible_to_left() -> bool:
	var camera := game.driver.camera
	var target := game.crossing_car.position+Vector3.UP
	var offset := game.driver.to_local(target)-game.Driver.DRIVER_EYE
	if atan2(-offset.x, -offset.z) <= deg_to_rad(camera.fov/2) or not camera.is_position_in_frustum(target):
		return false
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position, target, 1)
	return game.driver.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func yield_at_alley(brake_at: float, look_left := true) -> void:
	var glance := -1.0 if look_left else 0.0
	var saw_approach := false
	var approach_deadline := game.elapsed+12.0
	while (game.driver.position.z > brake_at or (not look_left and not game.crossing_started)) and game.elapsed < approach_deadline and game.state == Game.State.DRIVING:
		game.simulate(DT, game.driver.speed < 4.8, false, false, 0, glance)
		await physics_frame
		saw_approach = saw_approach or (game.crossing_car.speed > 0 and crossing_visible_to_left())
	var at_brake := game.elapsed
	while (game.driver.speed > 0 or game.crossing_car.position.x < Game.ALLEY_CLEAR_X) and game.elapsed-at_brake < 4.0:
		game.simulate(DT, false, false, true, 0, glance)
		await physics_frame
		saw_approach = saw_approach or (game.crossing_started and crossing_visible_to_left())
	if look_left:
		check(saw_approach, "looking left reveals the moving car beyond the forward view and clear of corner buildings")
	check(game.state == Game.State.DRIVING and is_zero_approx(game.driver.speed) and game.crossing_car.position.x >= Game.ALLEY_CLEAR_X and game.elapsed-at_brake < 3.0, "brief yield lets the left-hand car pass")

func check_blind_creep(view: int) -> void:
	game.begin(0)
	game.change_view(view)
	await physics_frame
	for i in range(20):
		game.simulate(DT, false, false, true, 0, -1)
		await physics_frame
	check(not game.saw_crossing_car, "a glance at spawn does not count as seeing the approach")
	while game.driver.position.z > 7.0 and game.elapsed < 20:
		game.simulate(DT, game.driver.speed < 2.8, false, false, 0, 0)
		await physics_frame
	for i in range(10*60):
		game.simulate(DT, false, false, true, 0, -1 if i == 15 else 0)
		await physics_frame
	check(game.entered_road and not game.saw_crossing_car and game.state == Game.State.DRIVING and game.crossing_car.position.x < 0, "a blind stop past the line leaves the through car on the left in view %d" % view)
	# A partial stick deflection registers the check but leaves the distant
	# through car outside the field of view. It may still hit the player.
	await prepare_right_under_brake(-0.6)
	check(game.short_rules.side_checked(-1) and not game.saw_crossing_car, "a shallow left check misses the through car in view %d" % view)
	for i in range(180):
		game.simulate(DT, true, false, false, 1, 0)
		await physics_frame
		if game.state != Game.State.DRIVING:
			break
	var contact := KinematicCollision3D.new()
	var to_car := game.driver.position.direction_to(game.crossing_car.position)
	var touching := game.driver.test_move(game.driver.global_transform, to_car*0.25, contact, 0.035, true)
	check(game.state == Game.State.CRASHED and touching and contact.get_collider() == game.crossing_car, "pulling out after creeping and waiting blind hits left-hand traffic in view %d" % view)

func check_departure_from_line(yield_to_car: bool, stay_at_line := false) -> void:
	game.begin(0)
	game.change_view(0)
	await physics_frame
	while game.driver.position.z > 8.8 and game.elapsed < 16:
		game.simulate(DT, game.driver.speed < 2.8, false, false, 0, 0)
		await physics_frame
	for i in range(18*60):
		game.simulate(DT, false, false, true, 0, 0)
		await physics_frame
	var nose_z := game.driver.position.z - game.Driver.HALF_LENGTH
	check(nose_z >= Game.STOP_LINE_Z and nose_z < Game.STOP_LINE_Z+0.25 and not game.crossing_started and game.crossing_car.position.x < -game.Traffic.CAR_LENGTH, "waiting just behind the painted line does not spend the pass")
	await prepare_right_under_brake(0.0 if yield_to_car else -0.6)
	check(not game.driver.camera.is_position_in_frustum(game.crossing_car.position + Vector3.UP) and not game.driver.camera.is_position_in_frustum(game.bay_car.position + Vector3.UP), "neither side car is centered within the forward field of view at the line")
	var launch := -1.0
	var first_seen := -1.0
	var first_seen_distance := 0.0
	var kept_rolling := true
	var blue_angle := 0.0
	var stopped_at := game.driver.position
	while game.state == Game.State.DRIVING and game.crossing_car.position.x < Game.ALLEY_CLEAR_X and game.elapsed < 40:
		var braking := yield_to_car and first_seen >= 0 and game.elapsed-first_seen >= 0.25
		var previous_x := game.crossing_car.position.x
		game.simulate(DT, not braking and not stay_at_line, false, braking, 1, -1 if yield_to_car else 0)
		if game.crossing_car.visible:
			var overlap_probe := KinematicCollision3D.new()
			var clipped := game.bay_car.test_move(game.bay_car.global_transform, Vector3.ZERO, overlap_probe, 0.0, true) and overlap_probe.get_collider() == game.crossing_car
			if clipped:
				check(false, "bay car stays clear of the passing yellow car")
		if launch >= 0 and previous_x < 0:
			kept_rolling = kept_rolling and game.crossing_car.position.x - previous_x >= 10.0*DT
		if launch < 0 and game.crossing_started:
			launch = game.elapsed
		if launch >= 0 and game.elapsed-launch <= 0.3:
			blue_angle = maxf(blue_angle, (-game.bay_car.basis.z).angle_to(Vector3.RIGHT))
		if yield_to_car and game.crossing_started and first_seen < 0 and crossing_visible_to_left():
			first_seen = game.elapsed
			first_seen_distance = game.driver.position.x - game.crossing_car.position.x
		await physics_frame
	if stay_at_line:
		check(launch >= 0 and first_seen >= launch and game.driver.position == stopped_at and game.crossing_car.position.x >= Game.ALLEY_CLEAR_X, "turning to watch from a standstill at the line lets the through car pass before any throttle")
		check(first_seen_distance > 38.0 and kept_rolling and not game.crossing_car.braking, "the yellow car first appears %.1f m upstream and clears the alley without braking" % first_seen_distance)
		check(blue_angle >= deg_to_rad(25), "the bay car has steered %.1f degrees into its merge within the first 0.3 s of the glance" % rad_to_deg(blue_angle))
		var cleared_at := game.elapsed
		while game.elapsed - cleared_at < 0.85:
			game.simulate(DT, false, false, true, 0, -1)
			await physics_frame
		check(game.bay_car.distance >= game.BayCar.ACROSS_TURN - 0.05, "the bay car snaps into ACROSS_TURN quickly after the yellow car clears (%.2f m)" % game.bay_car.distance)
		for i in range(60):
			game.simulate(DT, false, false, true, 0, 1)
			await physics_frame
		check(game.crossing_car.position.x > 25.0, "the yellow car keeps travelling past the intersection instead of stopping at the mouth")
		return
	check(launch >= 0, "pulling out after waiting brings the through car from the left")
	if yield_to_car:
		check(first_seen >= launch and game.state == Game.State.DRIVING and is_zero_approx(game.driver.speed) and game.crossing_car.position.x >= Game.ALLEY_CLEAR_X and game.bay_released, "braking a quarter second after seeing the car to the left lets it cross the nose")
		await follow_route(0)
		check(game.state == Game.State.CLEAR, "after the late yield the driver can avoid the right-hand merge and reach the goal (%s)" % game.report.get("title",""))
	else:
		var contact := KinematicCollision3D.new()
		var to_car := game.driver.position.direction_to(game.crossing_car.position)
		var touching := game.driver.test_move(game.driver.global_transform, to_car*0.25, contact, 0.035, true)
		check(game.state == Game.State.CRASHED and touching and contact.get_collider() == game.crossing_car and game.elapsed-launch < 1.5, "holding W+D after the long stop hits the through car during the merge")

# Drive stage 3 along the shared slip-lane curve up to a target curve fraction or straight through to the goal.
func make_s3_path() -> Curve3D:
	var path := Curve3D.new()
	path.bake_interval = 0.5
	path.add_point(Vector3(game.Street.S3_APPROACH_X, 0.0, game.Street.S3_START_Z))
	var slip := game.Street.s3_slip_curve()
	var slen := slip.get_baked_length()
	for i in range(25):
		var pt := slip.sample_baked(slen * float(i) / 24.0)
		path.add_point(Vector3(pt.x, 0.0, pt.y))
	path.add_point(Vector3(game.street.goal.x + 2.0, 0.0, game.street.goal.z))
	return path

func step_s3_along(path: Curve3D, max_speed: float, brake := false) -> void:
	var flat_pos := Vector3(game.driver.position.x, 0.0, game.driver.position.z)
	var progress := path.get_closest_offset(flat_pos)
	var target := path.sample_baked(minf(progress + 3.8, path.get_baked_length()))
	var flat_dir := Vector3(-sin(game.driver.rotation.y), 0.0, -cos(game.driver.rotation.y))
	var flat_right := Vector3(cos(game.driver.rotation.y), 0.0, -sin(game.driver.rotation.y))
	var delta := target - flat_pos
	var lx := delta.dot(flat_right)
	var lz := delta.dot(flat_dir)
	var curvature := 2.0 * lx / maxf(lx * lx + lz * lz, 0.01)
	var turn := clampf(curvature * (1.0 + game.driver.speed * 0.037) / 0.204, -1.0, 1.0)
	var gas := not brake and game.driver.speed < max_speed
	game.simulate(DT, gas, false, brake, turn, 0.0)

func drive_s3_to_yield(path: Curve3D) -> float:
	var peak_pitch := 0.0
	while game.state == Game.State.DRIVING and game.driver.position.z > 3.1 and game.elapsed < 22.0:
		var spd := 4.4 if game.driver.position.z < 9.5 else 6.8
		step_s3_along(path, spd)
		peak_pitch = maxf(peak_pitch, game.driver.slope_pitch)
		await physics_frame
	for i in range(45):
		if game.state != Game.State.DRIVING:
			break
		step_s3_along(path, 0.0, true)
		await physics_frame
	return peak_pitch

# Check what can be seen while stopped at the yield line, separately from
# the safe run that uses steering and pedals throughout.
func check_s3_left_view() -> void:
	for i in range(45):
		game.simulate(DT, false, false, true, 0.0, -1.0)
		await physics_frame
	var space := game.street.get_world_3d().direct_space_state
	var eye := game.driver.camera.global_position
	var low_left_car := Vector3(1.5, 0.45, game.street.cross_z + 1.0)
	var low_ray := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, low_left_car, 1))
	check(not low_ray.is_empty(), "uphill angle and low island planter obscure the lower body of turning traffic")
	var ns_sig := Vector3(-0.3, 4.18, game.street.cross_z - 5.7)
	var ns_ray := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, ns_sig, 1))
	check(game.driver.camera.is_position_in_frustum(ns_sig) and ns_ray.is_empty(), "far-side north-south overhead signal remains clearly unobstructed")

func check_stage3() -> void:
	# 1. Start elevation, ramp sync hold, indirect hint, uphill pitch and pedestrian signal
	game.begin(2)
	game.change_view(0)
	await physics_frame
	var path := make_s3_path()
	var s3_map_rect := Rect2(Vector2.ZERO, game.hud.minimap.size)
	var s3_p := game.hud.minimap.to_map(Vector2(game.driver.position.x, game.driver.position.z))
	var s3_g := game.hud.minimap.to_map(Vector2(game.street.goal.x, game.street.goal.z))
	check(game.driver.position.y < -2.5 and s3_map_rect.has_point(s3_p) and s3_map_rect.has_point(s3_g), "stage 3 starts at lower elevation with minimap framing player and goal")
	for i in range(180):
		game.simulate(DT, false, false, true, 0.0, 0.0)
		await physics_frame
	check(not game.s3_entered_ramp and game.s3_phase() == &"left", "waiting before the uphill slip lane holds the initial left-turn phase")
	var peak_pitch := await drive_s3_to_yield(path)
	check(game.short_rules.turn_side == 0 and game.short_rules.move_failure.is_empty(), "the approach follows the uphill lane without a separate turn")
	check(game.state == Game.State.DRIVING and game.s3_entered_ramp and game.used_right_lane and peak_pitch > deg_to_rad(3.5), "climbing the dedicated slip lane tilts the car uphill (peak %.1f deg)" % rad_to_deg(peak_pitch))
	if game.state != Game.State.DRIVING: return
	check(not game.hud.hint_label.text.contains("초록") and not game.hud.objective_label.text.contains("초록"), "stage 3 HUD keeps the indirect signal hint without spoiling the answer")
	var space := game.street.get_world_3d().direct_space_state
	for i in range(45):
		game.simulate(DT, false, false, true, 0.0, 0.0)
		await physics_frame
	var fwd_eye := game.driver.camera.global_position
	var ped_sig := Vector3(game.Street.S3_PED_POST_X, 2.86, game.street.cross_z - 5.64)
	var ped_ray := space.intersect_ray(PhysicsRayQueryParameters3D.create(fwd_eye, ped_sig, 1))
	check(game.driver.camera.is_position_in_frustum(ped_sig) and ped_ray.is_empty(), "forward cockpit view at the uphill yield line frames the main-road pedestrian signal clearly")
	# 2. Signal cycle order: left -> through -> ped_green (pedestrians cross)
	var seen_through := false
	var seen_green := false
	var walker_crossed := false
	var wait_start := game.elapsed
	while game.state == Game.State.DRIVING and game.elapsed - wait_start < 22.0 and not (seen_through and seen_green and walker_crossed):
		game.simulate(DT, false, false, true, 0.0, 0.0)
		if game.s3_phase() == &"through":
			seen_through = true
		elif game.s3_phase() == &"ped_green" and seen_through:
			seen_green = true
			if absf(game.s3_walkers[0].position.z - game.street.cross_z) < 1.2:
				walker_crossed = true
		await physics_frame
	check(seen_through and seen_green and walker_crossed, "stage 3 advances cleanly left -> through -> ped_green with pedestrians crossing")
	# 3. Wait for a fresh ped_green with no clearing vehicle, merge smoothly, and drive straight to goal
	while game.state == Game.State.DRIVING and game.elapsed < 60 and (game.s3_phase() != &"ped_green" or game.s3_phase_remaining() < 3.5 or game.s3_has_clearing_car(game.driver.position.x)):
		game.simulate(DT, false, false, true, 0.0, 0.0)
		await physics_frame
	while game.state == Game.State.DRIVING and game.elapsed < 60.0:
		var spd := 5.8 if game.driver.position.x < 24.0 else 9.5
		step_s3_along(path, spd)
		await physics_frame
	check(game.state == Game.State.CLEAR and game.s3_safe_committed and game.driver.position.x > 58.0, "merging on main-road crosswalk green and driving straight clears stage 3")
	check(not game.recorder.used_signal and not game.recorder.checked_left and not game.recorder.checked_right
		and game.report.get("safe_merge", false) and not game.report.has("move_failure"), "safe ramp run needs no blinker or forced side inputs")
	game.primary()
	check(game.state == Game.State.DRIVING and game.stage == 3, "clearing stage 3 advances to stage 4 via primary action")
	# 4. Unsafe merges during left-turn, west-east through, and late blink all trigger third-person crashes with matching reasons
	for target_phase: StringName in [&"left", &"through", &"late_blink"]:
		game.begin(2)
		game.change_view(0)
		await physics_frame
		if target_phase == &"through": game.driver.signal_turn(1)
		await drive_s3_to_yield(path)
		# Wait at the line so the signal and traffic advance together.
		var release_at := 2.5
		if target_phase == &"through":
			await check_s3_left_view()
			release_at = Game.S3_LEFT_DUR + 1.8
		elif target_phase == &"late_blink":
			release_at = Game.S3_CYCLE_DUR - 2.3
		var deadline := game.elapsed + Game.S3_CYCLE_DUR + DT
		while game.state == Game.State.DRIVING and game.elapsed < deadline and absf(game.s3_cycle_time - release_at) > DT:
			game.simulate(DT, false, false, true, 0.0, 0.0)
			await physics_frame
		while game.state == Game.State.DRIVING and game.elapsed < deadline + 10.0:
			step_s3_along(path, 6.2)
			await physics_frame
		check(game.state == Game.State.CRASHED and game.s3_hazard_reason == target_phase and game.driver.active_view == 1
			and not game.report.get("safe_merge", true) and not game.report.has("move_failure"),
			"stage 3 entering on '%s' crashes in third-person (got '%s')" % [target_phase, game.s3_hazard_reason])
	# 5. Retry resets stage 3 state cleanly
	game.primary()
	check(game.state == Game.State.DRIVING and is_zero_approx(game.elapsed) and not game.s3_entered_ramp and not game.s3_safe_committed and not game.s3_hazard_triggered and not game.used_right_lane and game.driver.position.y < -2.5, "retry resets stage 3 signals, hazards, elevation, and checkpoint")
	# 6. Straight main lane beyond branch is barricaded off
	while game.state == Game.State.DRIVING and game.elapsed < 12.0:
		game.simulate(DT, game.driver.speed < 7.0, false, false, 0.0, 0.0)
		await physics_frame
	check(game.state == Game.State.CRASHED and not game.used_right_lane, "straight-lane barricade blocks bypassing the dedicated right-turn slip lane")
	# 7. Skipping the slip lane does not allow clearing at goal
	game.begin(2)
	await physics_frame
	game.driver.position = game.street.goal
	game.driver.rotation.y = -PI * 0.5
	game.simulate(DT, false, false, true, 0.0, 0.0)
	check(game.state == Game.State.DRIVING, "stage 3 requires passing through the dedicated right-turn slip lane")
	# 8. Swinging across the yellow centerline past the merge still collides with an oncoming car
	game.begin(2)
	await physics_frame
	game.used_right_lane = true
	game.s3_safe_committed = true
	game.driver.position = Vector3(30.0, 0.0, game.street.cross_z + 0.65)
	game.driver.rotation.y = -PI * 0.5 + deg_to_rad(10.0)
	game.driver.speed = 6.5
	await physics_frame
	for i in range(120):
		if game.state != Game.State.DRIVING:
			break
		game.simulate(DT, true, false, false, -0.35 if not game.oncoming_triggered else 0.8, 0.0)
		await physics_frame
	check(game.state == Game.State.CRASHED and game.oncoming_triggered and game.driver.active_view == 1, "stage 3 crossing the yellow centerline triggers an oncoming collision")

func check_stage4() -> void:
	# 1. Start state: headlights enabled, non-spoiling HUD, minimap frames player
	game.show_menu(3)
	await physics_frame
	check(game.state == Game.State.MENU and game.stage == 3 and game.hud.TITLES.size() == 6, "menu previews stage 4 with six selectable stages")
	game.primary()
	game.change_view(0)
	await physics_frame
	var intro_text: String = "%s %s %s" % [game.hud.BRIEFS[3], game.hud.objective_label.text, game.hud.hint_label.text]
	var no_spoiler := intro_text.find("할머니") == -1 and intro_text.find("무단횡단") == -1 and intro_text.find("보행자") == -1
	var p_map := game.hud.minimap.to_map(Vector2(game.driver.position.x, game.driver.position.z))
	var map_rect := Rect2(Vector2.ZERO, game.hud.minimap.size)
	check(game.driver.headlights.size() == 2 and game.driver.headlights[0].visible and no_spoiler and map_rect.has_point(p_map), "stage 4 starts at night with headlights on, non-spoiling HUD, and valid minimap")
	# 2. Full-throttle cruise triggers granny at high speed hidden behind bus 306 bumper, and not braking collides in 3rd-person
	var occluded_at_spawn := false
	while game.state == Game.State.DRIVING and game.elapsed < 16.0:
		var was_active: bool = game.s4_granny_active
		game.simulate(DT, true, false, false, 0.0, 0.0)
		if not was_active and game.s4_granny_active:
			var eye := game.driver.camera.global_position
			var target := game.s4_granny.position + Vector3(0.0, 0.9, 0.0)
			var ray := PhysicsRayQueryParameters3D.create(eye, target, 1)
			occluded_at_spawn = not game.street.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
		await physics_frame
	check(game.state == Game.State.CRASHED and game.s4_granny_mode == &"speed" and game.s4_granny_trigger_speed >= Game.S4_TRIGGER_SPEED and occluded_at_spawn and game.driver.active_view == 1 and not game.s4_no_yield_fail, "full throttle triggers stealth granny concealed behind parked vehicle (%.1f m/s) and hits her in 3rd-person without braking" % game.s4_granny_trigger_speed)
	# 3. Late reaction (0.90 s after trigger at full speed) still collides
	game.primary()
	game.change_view(0)
	await physics_frame
	check(game.state == Game.State.DRIVING and is_zero_approx(game.elapsed) and not game.s4_granny_active and not game.s4_yielded and not game.s4_granny_cleared and is_zero_approx(game.driver.speed), "retry resets stage 4 granny, yield flag, and speed cleanly")
	var trigger_at := -1.0
	while game.state == Game.State.DRIVING and game.elapsed < 16.0:
		if trigger_at < 0.0 and game.s4_granny_active:
			trigger_at = game.elapsed
		var late_brake := trigger_at >= 0.0 and game.elapsed - trigger_at >= 0.90
		game.simulate(DT, not late_brake, false, late_brake, 0.0, 0.0)
		await physics_frame
	check(game.state == Game.State.CRASHED and game.s4_granny_active and not game.s4_no_yield_fail and game.driver.active_view == 1, "braking too late (0.90 s delay) at full speed still hits the jaywalking granny")
	# 3b. Global hazard toggle blinks lamps, resets cleanly, and bundled font covers indicator glyphs
	game.begin(3)
	await physics_frame
	game.toggle_hazards()
	var hazard_on_lit: bool = game.driver.hazards_on and game.driver.hazard_lit and game.hud.hazard_ui_state == 2
	var glyphs_ok: bool = game.hud.bold.has_char(0x25B2) and game.hud.bold.has_char(0x25B3) and game.hud.bold.has_char(0x25C0) and game.hud.bold.has_char(0x25B6)
	game.driver.update_hazards(0.42)
	var hazard_off_beat: bool = game.driver.hazards_on and not game.driver.hazard_lit
	game.toggle_hazards()
	check(hazard_on_lit and hazard_off_beat and not game.driver.hazards_on and glyphs_ok, "hazard lights toggle on/off with blinking cycle and supported HUD glyphs")
	# 4a. Prompt emergency braking (0.50 s delay) WITHOUT hazard lights causes a trailing rear-end crash
	game.begin(3)
	game.change_view(0)
	await physics_frame
	trigger_at = -1.0
	while game.state == Game.State.DRIVING and game.elapsed < 20.0:
		if trigger_at < 0.0 and game.s4_granny_active:
			trigger_at = game.elapsed
		var should_brake := trigger_at >= 0.0 and game.elapsed - trigger_at >= 0.50 and not game.s4_granny_cleared
		game.simulate(DT, not should_brake, false, should_brake, 0.0, 0.0)
		await physics_frame
	check(game.state == Game.State.CRASHED and game.s4_tail_attacking and not game.s4_stale_hazard_fail and game.driver.active_view == 1, "emergency braking on stage 4 without turning on hazard lights (F) gets rear-ended in 3rd-person")
	# 4b. Leaving hazard lights on since spawn does NOT bypass the emergency-brake warning
	game.begin(3)
	await physics_frame
	game.toggle_hazards()
	trigger_at = -1.0
	while game.state == Game.State.DRIVING and game.elapsed < 20.0:
		if trigger_at < 0.0 and game.s4_granny_active:
			trigger_at = game.elapsed
		var should_brake := trigger_at >= 0.0 and game.elapsed - trigger_at >= 0.50 and not game.s4_granny_cleared
		game.simulate(DT, not should_brake, false, should_brake, 0.0, 0.0)
		await physics_frame
	check(game.state == Game.State.CRASHED and game.s4_tail_attacking and game.s4_stale_hazard_fail, "leaving hazard lights permanently on from spawn still triggers a rear-end crash on emergency brake")
	# 4c. Prompt emergency braking (0.50 s delay) WITH hazard lights (0.35 s into braking) halts tail car safely and clears to menu
	game.begin(3)
	game.change_view(0)
	await physics_frame
	trigger_at = -1.0
	var pressed_hazard := false
	var min_bumper_gap := INF
	var limb_swung := false
	while game.state == Game.State.DRIVING and game.elapsed < 30.0:
		if trigger_at < 0.0 and game.s4_granny_active:
			trigger_at = game.elapsed
		var should_brake := trigger_at >= 0.0 and game.elapsed - trigger_at >= 0.50 and not game.s4_granny_cleared
		if should_brake and not pressed_hazard and game.elapsed - trigger_at >= 0.85:
			game.toggle_hazards()
			pressed_hazard = true
		game.simulate(DT, not should_brake, false, should_brake, 0.0, 0.0)
		if game.s4_granny_active and not game.s4_granny_cleared:
			min_bumper_gap = minf(min_bumper_gap, (game.driver.position.z - game.Driver.HALF_LENGTH) - game.s4_granny_z)
			if absf(game.s4_granny_limbs[2].rotation.x) > 0.70:
				limb_swung = true
		await physics_frame
	check(game.state == Game.State.CLEAR and game.s4_granny_mode == &"speed" and game.s4_hazard_warned and game.s4_yielded and game.s4_granny_cleared and limb_swung and min_bumper_gap > 0.5, "prompt Space braking with hazard lights (F) yields cleanly to granny (min gap %.2f m) and halts tail car to clear stage 4" % min_bumper_gap)
	game.primary()
	check(game.state == Game.State.DRIVING and game.stage == 4, "clearing stage 4 advances to stage 5 via primary action")
	# 5a. Slow defensive cruise (< trigger speed) triggers fallback granny and gets rear-ended without hazard lights
	game.begin(3)
	await physics_frame
	trigger_at = -1.0
	while game.state == Game.State.DRIVING and game.elapsed < 40.0:
		if trigger_at < 0.0 and game.s4_granny_active:
			trigger_at = game.elapsed
		var wait_granny := trigger_at >= 0.0 and game.elapsed - trigger_at >= 0.65 and not game.s4_granny_cleared
		var gas := not wait_granny and game.driver.speed < 9.0
		game.simulate(DT, gas, false, wait_granny, 0.0, 0.0)
		await physics_frame
	check(game.state == Game.State.CRASHED and game.s4_granny_mode == &"fallback" and game.s4_tail_attacking, "slow defensive stop for the fallback granny without hazard lights still causes a rear-end collision")
	# 5b. Slow defensive cruise (< trigger speed) triggers fallback granny, flashes hazards (F), and clears comfortably
	game.begin(3)
	await physics_frame
	trigger_at = -1.0
	pressed_hazard = false
	while game.state == Game.State.DRIVING and game.elapsed < 45.0:
		if trigger_at < 0.0 and game.s4_granny_active:
			trigger_at = game.elapsed
		var wait_granny := trigger_at >= 0.0 and game.elapsed - trigger_at >= 0.65 and not game.s4_granny_cleared
		if wait_granny and not pressed_hazard:
			game.toggle_hazards()
			pressed_hazard = true
		var gas := not wait_granny and game.driver.speed < 9.0
		game.simulate(DT, gas, false, wait_granny, 0.0, 0.0)
		await physics_frame
	check(game.state == Game.State.CLEAR and game.s4_granny_mode == &"fallback" and game.s4_hazard_warned and game.s4_yielded, "slow defensive driving with hazard lights (F) clears the final-gap fallback granny safely")
	# 6. Rolling past the crossing line without coming to a yield stop fails cleanly
	game.begin(3)
	await physics_frame
	game.s4_launch_granny(56.0, 14.0, 12.0, &"speed")
	game.s4_granny.position.x = -0.05
	game.driver.position = Vector3(game.Street.S4_LANE_X, 0.0, 59.0)
	game.driver.speed = 6.0
	game.driver.velocity = Vector3.FORWARD * 6.0
	await physics_frame
	for i in range(60):
		if game.state != Game.State.DRIVING:
			break
		game.simulate(DT, true, false, false, 0.0, 0.0)
		await physics_frame
	check(game.state == Game.State.CRASHED and game.s4_no_yield_fail and game.driver.active_view == 1, "passing the granny without stopping to yield triggers a non-yield failure in 3rd-person")
	# 7. Center guard fence blocks left swerve and parked lane blocks right swerve
	game.begin(3)
	game.driver.signal_turn(-1)
	await physics_frame
	while game.state == Game.State.DRIVING and game.elapsed < 8.0:
		game.simulate(DT, true, false, false, -0.85, 0.0)
		await physics_frame
	check(game.state == Game.State.CRASHED and game.driver.position.x > 0.4, "center pedestrian guard fence blocks swerving into opposing lanes")
	game.begin(3)
	game.driver.signal_turn(1)
	await physics_frame
	while game.state == Game.State.DRIVING and game.elapsed < 8.0:
		game.simulate(DT, true, false, false, 0.85, 0.0)
		await physics_frame
	check(game.state == Game.State.CRASHED and game.driver.position.x < 4.2, "illegally parked cars block swerving onto the right shoulder")
	# 8. Skipping straight back to stage 1 disables headlights and starts at rest
	game.begin(0)
	await physics_frame
	check(not game.driver.headlights[0].visible and is_zero_approx(game.driver.speed), "returning to stage 1 disables headlights and starts at rest")

func check_stage5() -> void:
	# 1. Menu preview & daytime start state (no headlights, non-spoiling HUD, valid minimap)
	game.show_menu(4)
	await physics_frame
	check(game.state == Game.State.MENU and game.stage == 4 and game.hud.TITLES.size() == 6, "menu previews stage 5 with six selectable stages")
	game.primary()
	game.change_view(0)
	await physics_frame
	var intro_text: String = "%s %s %s" % [game.hud.BRIEFS[4], game.hud.objective_label.text, game.hud.hint_label.text]
	var no_spoiler := intro_text.find("자전거") == -1 and intro_text.find("후발주자") == -1 and intro_text.find("SUV") == -1
	var p_map := game.hud.minimap.to_map(Vector2(game.driver.position.x, game.driver.position.z))
	var map_rect := Rect2(Vector2.ZERO, game.hud.minimap.size)
	check(not game.driver.headlights[0].visible and is_zero_approx(game.driver.speed) and no_spoiler and map_rect.has_point(p_map), "stage 5 starts in daylight without headlights, at rest, non-spoiling HUD, and valid minimap")
	# 2. Dawdling before the lead cyclist pack triggers an early rear-end crash from the trailing car
	while game.state == Game.State.DRIVING and game.elapsed < 10.0:
		var crawl := game.driver.speed < 3.2
		game.simulate(DT, crawl, false, false, 0.0, 0.0)
		await physics_frame
	check(game.state == Game.State.CRASHED and game.s5_tail_attacking and not game.s5_lead_active and game.driver.active_view == 1, "crawling too slowly before the lead cyclist pack gets rear-ended in 3rd-person")
	# 3. Retry cleanly resets all stage 5 encounter state
	game.primary()
	game.change_view(0)
	await physics_frame
	check(game.state == Game.State.DRIVING and is_zero_approx(game.elapsed) and not game.s5_lead_active and not game.s5_straggler_active and not game.s5_tail_attacking and is_zero_approx(game.driver.speed), "retry resets stage 5 lead pack, straggler, tail car, and speed cleanly")
	# 4. Full-throttle cruise clears the lead pack naturally, spawns the straggler occluded behind the grey SUV, and hits the straggler in 3rd-person
	var reached_third := false
	var occluded_at_spawn := false
	while game.state == Game.State.DRIVING and game.elapsed < 18.0:
		var was_active: bool = game.s5_straggler_active
		game.simulate(DT, true, false, false, 0.0, 0.0)
		reached_third = reached_third or (game.driver.gear == 3 and game.driver.speed > 12.6 and game.hud.dash.gear == "D3")
		if not was_active and game.s5_straggler_active:
			var eye := game.driver.camera.global_position
			var target := game.s5_straggler.position + Vector3(0.0, 0.9, 0.0)
			var ray := PhysicsRayQueryParameters3D.create(eye, target, 1)
			occluded_at_spawn = not game.street.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
		await physics_frame
	check(reached_third, "school zone reaches and displays D3 under full throttle")
	check(game.state == Game.State.CRASHED and game.s5_lead_cleared and game.s5_straggler_active and is_equal_approx(game.s5_straggler.position.z, game.Street.S5_CROSS_Z) and occluded_at_spawn and not game.s5_no_yield_fail and game.driver.active_view == 1, "full throttle clears lead pack, spawns straggler at same crosswalk behind grey SUV (%.1f m/s), and collides in 3rd-person" % game.s5_straggler_trigger_speed)
	# 5. Last-second Space slam (0.25 s reaction) without pre-slowing still hits the straggler
	game.begin(4)
	game.change_view(0)
	await physics_frame
	var trig_at := -1.0
	while game.state == Game.State.DRIVING and game.elapsed < 18.0:
		if trig_at < 0.0 and game.s5_straggler_active:
			trig_at = game.elapsed
		var panic := trig_at >= 0.0 and game.elapsed - trig_at >= 0.25
		game.simulate(DT, not panic, false, panic, 0.0, 0.0)
		await physics_frame
	check(game.state == Game.State.CRASHED and game.s5_straggler_active and not game.s5_no_yield_fail and game.driver.active_view == 1, "slamming Space after sighting the straggler without pre-slowing still results in collision")
	# 6. Early cruise past pace check, then anticipatory slowdown (~18 km/h) after spotting lead pack stops gently with S (NO hazard lights required) and clears to menu
	game.begin(4)
	game.change_view(0)
	await physics_frame
	trig_at = -1.0
	var min_bumper_gap := INF
	var min_tail_gap := INF
	var leg_swung := false
	while game.state == Game.State.DRIVING and game.elapsed < 38.0:
		if trig_at < 0.0 and game.s5_straggler_active:
			trig_at = game.elapsed
		var soft_stop := trig_at >= 0.0 and game.elapsed - trig_at >= 0.50 and not game.s5_straggler_cleared
		var target_v := 8.8 if not game.s5_lead_active else (5.0 if not game.s5_straggler_cleared else 10.0)
		var gas := not soft_stop and game.driver.speed < target_v
		var slow := not soft_stop and game.s5_lead_active and not game.s5_straggler_cleared and game.driver.speed > target_v + 0.4
		game.simulate(DT, gas, (soft_stop or slow) and game.driver.speed>0, false, 0.0, 0.0)
		if game.s5_straggler_active and not game.s5_straggler_cleared:
			min_bumper_gap = minf(min_bumper_gap, (game.driver.position.z - game.Driver.HALF_LENGTH) - game.Street.S5_CROSS_Z)
			var legs: Array = game.s5_straggler_data["legs"]
			if absf(legs[0].rotation.x - 0.28) > 0.28:
				leg_swung = true
		var tail_gap: float = game.s5_tail_car.position.z - game.driver.position.z - (game.Driver.HALF_LENGTH + game.Traffic.CAR_LENGTH * 0.5)
		min_tail_gap = minf(min_tail_gap, tail_gap)
		await physics_frame
	check(game.state == Game.State.CLEAR and not game.driver.hazards_on and game.s5_lead_cleared and game.s5_straggler_cleared and game.s5_yielded and leg_swung and min_bumper_gap > 1.5 and min_tail_gap > 3.0, "anticipatory slowdown yields cleanly without hazard lights (front gap %.2f m, tail gap %.2f m) and clears stage 5" % [min_bumper_gap, min_tail_gap])
	game.primary()
	check(game.state == Game.State.DRIVING and game.stage == Game.Shorts.CROSSING and not game.course, "clearing stage 5 starts the sixth short drive")
	# 7. Crossing the yellow centerline triggers an oncoming collision in 3rd-person
	game.begin(4)
	game.driver.signal_turn(-1)
	await physics_frame
	while game.state == Game.State.DRIVING and game.elapsed < 8.0:
		game.simulate(DT, true, false, false, -0.55 if game.driver.position.x > -1.7 else 0.0, 0.0)
		await physics_frame
	check(game.state == Game.State.CRASHED and game.s5_oncoming_triggered and game.driver.active_view == 1, "stage 5 crossing the yellow centerline triggers an oncoming collision")
	# 8. Right-shoulder parked vehicles block swerving right
	game.begin(4)
	game.driver.signal_turn(1)
	await physics_frame
	while game.state == Game.State.DRIVING and game.elapsed < 8.0:
		game.simulate(DT, true, false, false, 0.75, 0.0)
		await physics_frame
	check(game.state == Game.State.CRASHED and game.driver.position.x < 3.6, "stage 5 right-shoulder parked cars block swerving right")
	# 9. Returning to stage 1 resets vehicle speed
	game.begin(0)
	await physics_frame
	check(not game.driver.headlights[0].visible and is_zero_approx(game.driver.speed), "returning from stage 5 to stage 1 starts at rest")

# Follow the route through normal controls, including the turning radius and swept collision.
func follow_route(index: int, press_on := false, look_left := true) -> void:
	if index == 0:
		await prepare_right_under_brake()
	else:
		game.driver.signal_turn(1)
	var path := Curve3D.new()
	path.add_point(game.street.start)
	var lane_x := 0.0 if index == 0 else 4.28
	var goal_z := game.street.goal.z
	var radius := 7.1
	if index == 1:
		var start_z := game.driver.position.z
		path.add_point(Vector3(game.driver.position.x, 0, start_z))
		path.add_point(Vector3(lane_x, 0, start_z - 11.5))
		path.add_point(Vector3(lane_x, 0, minf(start_z - 20.0, 12.0)))
	path.add_point(Vector3(lane_x, 0, goal_z+radius))
	for i in range(1, 13):
		var angle := PI*i/24.0
		path.add_point(Vector3(lane_x+radius*(1.0-cos(angle)), 0, goal_z+radius*(1.0-sin(angle))))
	path.add_point(game.street.goal + Vector3.RIGHT*2.0)
	last_follow_min_speed = game.driver.speed
	var checked_corner := false
	for i in range(3200):
		if game.state != Game.State.DRIVING:
			break
		last_follow_min_speed = minf(last_follow_min_speed, game.driver.speed)
		var progress := path.get_closest_offset(game.driver.position)
		var target := path.sample_baked(minf(progress+3.8, path.get_baked_length()))
		var local := game.driver.to_local(target)
		var curvature := 2.0 * local.x/maxf(local.length_squared(), 0.01)
		var turn := clampf(curvature*(1.0+game.driver.speed*0.037)/0.204, -1.0, 1.0)
		var gas := game.driver.speed < (7.5 if index == 1 and game.driver.position.z > 0.0 else 4.8)
		var brake := false
		if index == 0:
			if press_on and game.driver.position.z < 11.5:
				gas = true
			elif not press_on and game.turn_started_at >= 0 and (game.street.signal_red or (game.bay_released and game.bay_car.position.x < game.BayCar.JOIN.x+2.0)):
				brake = game.elapsed-game.turn_started_at >= 0.28
				gas = not brake
		var glance := -1.0 if index == 0 and look_left and not press_on and not game.entered_road else 0.0
		if index == 1 and game.driver.position.z < 7.0:
			# The lane change and the corner are separate manoeuvres.
			if not checked_corner:
				checked_corner = true
				if game.driver.turn_signal != 1: game.driver.signal_turn(1)
			if game.driver.position.z > 3.0: glance = -1.0
			elif game.driver.position.z > -1.0: glance = 1.0
		game.simulate(DT, gas, false, brake, turn, glance)
		await physics_frame
