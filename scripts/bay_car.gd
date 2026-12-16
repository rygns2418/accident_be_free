extends "res://scripts/traffic.gd"

const Driver = preload("res://scripts/driver.gd")
const START := Vector3(5.25, 0, 5.75)
const JOIN := Vector3(9.05, 0, 2.55)
const NOSE_OUT := 0.42
const ACROSS_TURN := 3.55
const TURN_HOLD := 4.5

var path := Curve3D.new()
var distance := 0.0
var indicator := Node3D.new()

func prepare(paint: Color) -> void:
	setup(START, Vector3.RIGHT, 5.0, paint, &"bay")
	collision_mask = 1|2|4
	speed = 0
	set_braking(true)
	path.bake_interval = 0.06
	path.add_point(START, Vector3.ZERO, Vector3.RIGHT*0.70)
	path.add_point(JOIN, Vector3.LEFT*1.80)
	add_child(indicator)
	for z in [-2.04, 2.04]:
		Art.box(indicator, Vector3(-0.77, 0.752, signf(z)*2.082), Vector3(0.11, 0.052, 0.026), Color("#ffc343"))

func out_of_view(camera: Camera3D) -> bool:
	for x: float in [-Driver.HALF_WIDTH, Driver.HALF_WIDTH]:
		for z: float in [-CAR_LENGTH*0.5, CAR_LENGTH*0.5]:
			if camera.is_position_in_frustum(to_global(Vector3(x, 1.0, z))):
				return false
	return true

func pull_out(dt: float, active: bool, clock: float, lead_clear: bool, turn_started_at: float) -> void:
	indicator.visible = fmod(clock, 0.76) < 0.4
	if not active:
		return
	# Show the nose at the curb during the glance. Cross into the lane as the
	# player turns in behind the passing car, even after a long wait at the line.
	var limit := NOSE_OUT
	if lead_clear:
		limit = ACROSS_TURN
		if turn_started_at >= 0 and clock-turn_started_at >= TURN_HOLD:
			limit = path.get_baked_length()
	var remaining := limit-distance
	if remaining < 0.001:
		speed = 0
		set_braking(true)
		return
	var old_speed := speed
	var target := minf(11.5, sqrt(2.0*32.0*remaining))
	speed = move_toward(speed, target, 36.0*dt)
	var offset := minf(distance+speed*dt, limit)
	var point := path.sample_baked(offset)
	var tangent := point-path.sample_baked(maxf(0, offset-0.4))
	var heading := Basis(Vector3.UP, atan2(-tangent.x, -tangent.z))
	var motion := point-position
	if test_move(Transform3D(heading, position), motion, null, 0.025, true):
		speed = 0
		set_braking(true)
		return
	basis = heading
	if move_and_collide(motion):
		speed = 0
		set_braking(true)
		return
	distance = offset
	set_braking(speed < old_speed or limit-distance < 0.03)
	if distance >= path.get_baked_length()-0.001:
		rotation.y = -PI/2
		lane = &"queue"
		collision_mask = 4
		indicator.hide()
