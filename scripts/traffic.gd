extends CharacterBody3D

const Art = preload("res://scripts/art.gd")
const CAR_LENGTH := 4.14
const BRAKE_RATE := 6.5

var direction: Vector3
var cruise: float
var speed: float
var lane: StringName
var lamps: Array[MeshInstance3D]
var braking := false
var odometer := 0.0
var brake_rate := BRAKE_RATE
var accel_rate := 2.4

func setup(at: Vector3, heading: Vector3, pace: float, paint: Color, lane_id: StringName) -> void:
	position = at
	direction = heading
	rotation.y = atan2(-heading.x, -heading.z)
	cruise = pace
	speed = pace
	lane = lane_id
	collision_layer = 2
	collision_mask = 4
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.88, 1.21, CAR_LENGTH)
	hit.shape = shape
	hit.position.y = 0.72
	add_child(hit)
	build_body(paint)

func build_body(paint: Color) -> void:
	lamps = Art.car(self, paint)

# clearance is the free distance to a stop point or the preceding vehicle's buffer.
func advance(dt: float, clearance: float, emergency_brake := false) -> KinematicCollision3D:
	var target := minf(cruise, sqrt(2 * 4.8 * maxf(0.0, clearance)))
	if emergency_brake:
		target = 0
	var old := speed
	var acceleration := 5.5 if lane == &"inbound" else accel_rate
	speed = move_toward(speed, target, (brake_rate if target < speed else acceleration) * dt)
	var step := minf(speed*dt, maxf(clearance, 0.0))
	if step < speed*dt:
		speed = step / dt
	set_braking(speed < old-0.001 or speed < 0.15)
	if step > 0.0001:
		return move_and_collide(direction * step)
	return null

func set_braking(on: bool) -> void:
	if braking == on:
		return
	braking = on
	for lamp in lamps:
		lamp.material_override = Art.emissive(Color("#ff2414"),2.0) if braking else Art.material(Color("#921d26"))
