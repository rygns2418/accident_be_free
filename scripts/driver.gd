extends CharacterBody3D

const Art = preload("res://scripts/art.gd")
const Traffic = preload("res://scripts/traffic.gd")
const PAINT := Color("#2b5365")
const CAMERA_NAMES := ["운전석", "후방 추적", "탑뷰"]
const HALF_LENGTH := 2.06
const HALF_WIDTH := 0.94
const BRAKE_DECELERATION := 10.5
const FULL_IMPACT_SPEED := 14.0
const DRIVER_EYE := Vector3(-0.36, 1.38, 0.02)
const COCKPIT_FOV := 72.0
# Keep a perpendicular street in reach even at the narrowest 64° cockpit FOV.
const GLANCE_ANGLE := deg_to_rad(58.0)

var speed := 0.0
var accel_rate := 3.7
var steering := 0.0
var look_yaw := 0.0
var slope_pitch := 0.0
var view := 0
var active_view := -1
var long_approach := false
const WHEELBASE := 2.51
var short_drive := false
var throttle := 0.0
var brake_pressure := 0.0
# Only a continuous press through a forward stop needs a short neutral interval.
const REVERSE_DELAY := 0.5
var reverse_wait := 0.0
var reversing: bool:
	get: return speed < 0.0
var hard_braking := false
var gear := 1
var rpm := 820.0
# Normalised steering travel, after sensitivity and return smoothing.
const SIGNAL_ARM_TRAVEL := .52
const SIGNAL_ARM_HOLD := .14
const SIGNAL_NEUTRAL_TRAVEL := .08
const SIGNAL_NEUTRAL_HOLD := .20
const SIGNAL_COUNTER_TRAVEL := .22
var turn_signal := 0
var signal_armed := false
var signal_turn_time := 0.0
var signal_center_time := 0.0
var auto_cancelled_side := 0
var sensitivity := 1.0
var comfort := 0.68
var eye_offset := 0.0
var field_of_view := COCKPIT_FOV
var head_pitch := 0.0
var head_roll := 0.0
var free_pitch := 0.0
var distance := 0.0
var wheel_angle := 0.0
var rear_mirror: SubViewport
var low_quality := false
var mirror_frame := 0
var analog_gas := 1.0
var analog_brake := 1.0
var drive_load := 0.0
var exterior := Node3D.new()
var cockpit := Node3D.new()
var camera := Camera3D.new()
var lamps: Array[MeshInstance3D]
var reverse_lamps: Array[MeshInstance3D]
var hazard_lamps: Array[MeshInstance3D] = []
var dash_hazard_lamps: Array[MeshInstance3D] = []
var hazard_switch_mesh: MeshInstance3D
var hazards_on := false
var hazard_timer := 0.0
var hazard_lit := false
var headlights: Array[SpotLight3D] = []
var headlight_glows: Array[MeshInstance3D] = []
var steering_wheel := Node3D.new()
var braking := false
var mirrors: Array[SubViewport] = []
var rotation_contact := KinematicCollision3D.new()
var impact_pad := -1
const COURSE_SHAKE_TIME := .26
var contact_hold := 0.0
var contact_vehicle: Node3D
var contact_speed:=0.0
var shake_left := 0.0
var shake_kick := Vector2.ZERO

func _ready() -> void:
	collision_layer = 4
	collision_mask = 3
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(HALF_WIDTH*2, 1.21, HALF_LENGTH*2)
	hit.shape = shape
	hit.position.y = 0.72
	add_child(hit)
	add_child(exterior)
	lamps = Art.car(exterior, PAINT)
	for side: float in [-1.0, 1.0]:
		var white := Art.box(exterior, Vector3(side*.68,.48,2.063),Vector3(.19,.048,.025),Color("#b5bdc1"))
		reverse_lamps.append(white)
		var beam := SpotLight3D.new()
		beam.position = Vector3(side * 0.62, 0.80, -2.06)
		beam.rotation_degrees = Vector3(-4.0, -side * 2.2, 0.0)
		beam.light_color = Color("#fff2d6")
		beam.light_energy = 8.4
		beam.spot_range = 44.0
		beam.spot_angle = 33.0
		beam.spot_attenuation = 1.05
		beam.spot_angle_attenuation = 1.08
		beam.shadow_enabled = false
		beam.visible = false
		add_child(beam)
		headlights.append(beam)
		var glow := Art.box(exterior, Vector3(side * 0.60, 0.77, -2.05), Vector3(0.45, 0.15, 0.05), Color("#fff4d4"))
		glow.material_override = Art.emissive(Color("#fff2cc"), 2.2)
		glow.visible = false
		headlight_glows.append(glow)
		hazard_lamps.append(Art.box(exterior, Vector3(side * 0.771, 0.736, -2.075), Vector3(0.106, 0.043, 0.021), Color("#822126")))
		hazard_lamps.append(Art.box(exterior, Vector3(side * 0.778, 0.749, 2.082), Vector3(0.108, 0.057, 0.02), Color("#822126")))
	add_child(cockpit)
	make_cockpit()
	# The mirror cameras render the street layer, excluding their own fittings.
	for part: MeshInstance3D in cockpit.find_children("*", "MeshInstance3D", true, false):
		part.layers = 2
	add_child(camera)
	camera.top_level = true
	camera.near = 0.045
	camera.far = 240

func make_cockpit() -> void:
	var trim := Color("#1c242b")
	var hood := Art.shell(cockpit, [
		Vector4(.88,.80,.535,-1.54),Vector4(.854,.892,.534,-1.54),
		Vector4(.718,.933,.498,-1.53),Vector4(.565,.954,.441,-1.515),
		Vector4(.51,.959,.383,-1.495)],PAINT)
	hood.material_override=Art.finish(PAINT,.34,.36)
	for side: float in [-1.0,1.0]:
		var crease := Art.box(cockpit,Vector3(side*.638,.946,-1.49),Vector3(.009,.005,.82),PAINT.darkened(.38))
		crease.rotation.y=-side*.075
		var wiper := Art.box(cockpit,Vector3(side*.395,1.033,-1.11),Vector3(.704,.014,.032),trim)
		wiper.rotation.y=side*.091
		var arm := Art.box(cockpit,Vector3(side*.39,1.022,-1.053),Vector3(.46,.013,.015),trim)
		arm.rotation.y=side*.22
	Art.box(cockpit, Vector3(0, 0.92, -0.80), Vector3(1.77, 0.26, 0.60), trim)
	Art.box(cockpit, Vector3(0, 1.052, -0.78), Vector3(1.64, 0.018, 0.43), Color("#293137"))
	for side: float in [-1.0, 1.0]:
		var pillar := Art.box(cockpit, Vector3(side*0.854, 1.34, -0.92), Vector3(0.074, 0.84, 0.10), trim)
		pillar.rotation.x = 0.37
		Art.box(cockpit, Vector3(side*0.91, 0.79, -0.04), Vector3(0.13, 0.35, 1.3), trim)
		make_mirror(side, trim)
	make_rear_view(trim)
	make_trim(trim)
	cockpit.add_child(steering_wheel)
	steering_wheel.position = Vector3(-0.36, 1.01, -0.56)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.17
	torus.outer_radius = 0.212
	torus.rings = 64
	torus.ring_segments = 14
	var rim := MeshInstance3D.new()
	rim.mesh = torus
	rim.rotation.x = 1.19
	rim.material_override = Art.material(Color("#273338"))
	steering_wheel.add_child(rim)
	Art.box(steering_wheel, Vector3.ZERO, Vector3(0.34, 0.066, 0.05), trim)
	Art.box(steering_wheel, Vector3(0, -0.065, 0), Vector3(0.05, 0.14, 0.045), trim)
	for side: float in [-1.0, 1.0]:
		dash_hazard_lamps.append(Art.box(cockpit, Vector3(-0.36 + side * 0.19, 1.072, -0.78), Vector3(0.068, 0.022, 0.026), Color("#2f3c38")))
	hazard_switch_mesh = Art.box(cockpit, Vector3(0.14, 1.072, -0.78), Vector3(0.078, 0.026, 0.026), Color("#6e2424"))

func make_mirror(side: float, trim: Color) -> void:
	var mount := Node3D.new()
	mount.name = "LeftMirror" if side < 0 else "RightMirror"
	cockpit.add_child(mount)
	mount.position = Vector3(side*1.16, 1.18, -0.80)
	mount.rotation.y = atan2(DRIVER_EYE.x-mount.position.x, DRIVER_EYE.z-mount.position.z)
	Art.box(cockpit, Vector3(side*1.02, 1.05, -0.85), Vector3(0.32, 0.07, 0.10), trim)
	Art.box(mount, Vector3.ZERO, Vector3(0.43, 0.25, 0.10), trim)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(320, 180)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	mirrors.append(viewport)
	var rear := Camera3D.new()
	viewport.add_child(rear)
	rear.fov = 48
	rear.far = 95
	rear.cull_mask = 1 | 4
	rear.current = true
	# A remote transform keeps each mirror camera on the moving car across viewports.
	var anchor := RemoteTransform3D.new()
	cockpit.add_child(anchor)
	anchor.position = mount.position + Vector3(0, 0, 0.12)
	anchor.rotation = Vector3(-0.065, PI+side*0.35, 0)
	anchor.remote_path = anchor.get_path_to(rear)
	var glass := MeshInstance3D.new()
	glass.name = "Glass"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.39, 0.21)
	glass.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = viewport.get_texture()
	mat.uv1_scale.x = -1.0
	mat.uv1_offset.x = 1.0
	glass.material_override = mat
	mount.add_child(glass)
	glass.position.z = 0.055

func set_headlights(enabled: bool) -> void:
	for beam in headlights:
		beam.visible = enabled
	for glow in headlight_glows:
		glow.visible = enabled

func reset_signal_cancel() -> void:
	signal_armed = false
	signal_turn_time = 0.0
	signal_center_time = 0.0
	auto_cancelled_side = 0

func set_hazards(enabled: bool) -> void:
	reset_signal_cancel()
	hazards_on = enabled
	turn_signal = 0
	hazard_timer = 0.0
	apply_hazard_visuals(enabled)

func signal_turn(side: int) -> void:
	reset_signal_cancel()
	hazards_on = false
	turn_signal = 0 if side == turn_signal else side
	hazard_timer = 0
	apply_hazard_visuals(turn_signal != 0)

func update_signal_cancel(dt: float, target: float) -> void:
	if turn_signal == 0: return
	var travel := steering * turn_signal
	if not signal_armed:
		# A short key tap can wind the wheel well past the threshold at
		# high sensitivity. Never finish arming while the wheel unwinds.
		if travel >= SIGNAL_ARM_TRAVEL and target * turn_signal >= SIGNAL_ARM_TRAVEL:
			signal_turn_time += dt
			signal_armed = signal_turn_time >= SIGNAL_ARM_HOLD
		else:
			signal_turn_time = 0.0
		return
	# Wait out short pauses between taps. Decisive countersteering has
	# already crossed neutral, even when a long frame skipped the centre.
	if travel > SIGNAL_NEUTRAL_TRAVEL or target * turn_signal > SIGNAL_NEUTRAL_TRAVEL:
		signal_center_time = 0.0
		return
	signal_center_time += dt
	if signal_center_time >= SIGNAL_NEUTRAL_HOLD or travel <= -SIGNAL_COUNTER_TRAVEL:
		var side := turn_signal
		signal_turn(0)
		auto_cancelled_side = side

func toggle_hazards() -> void:
	set_hazards(not hazards_on)

func update_hazards(dt: float) -> void:
	if not hazards_on and turn_signal == 0:
		return
	hazard_timer += dt
	var lit := fmod(hazard_timer, 0.76) < 0.38
	if lit != hazard_lit:
		apply_hazard_visuals(lit)

func apply_hazard_visuals(lit: bool) -> void:
	hazard_lit = lit
	var ext_mat := Art.emissive(Color("#ffab1f"), 2.3) if lit else Art.material(Color("#822126"))
	for i in hazard_lamps.size():
		var active := hazards_on or turn_signal == (-1 if i < 2 else 1)
		hazard_lamps[i].material_override = ext_mat if active else Art.material(Color("#832026"))
	var dash_mat := Art.emissive(Color("#ffb020"), 2.4) if lit else Art.material(Color("#2f3c38"))
	for i in dash_hazard_lamps.size():
		dash_hazard_lamps[i].material_override = dash_mat if hazards_on or turn_signal == (2*i-1) else Art.material(Color("#263435"))
	if hazard_switch_mesh:
		hazard_switch_mesh.material_override = Art.emissive(Color("#ff3c30"), 2.1) if lit and hazards_on else (Art.material(Color("#a8322a")) if hazards_on else Art.material(Color("#6e2424")))

func set_view(index: int) -> void:
	view = posmod(index, CAMERA_NAMES.size())
	look_yaw = 0.0
	camera.make_current()
	update_camera(1.0, 0.0, true)

func configure_camera(index: int) -> void:
	active_view = index
	camera.set_cull_mask_value(3,index != 2) # Overpass decks
	exterior.visible = index != 0
	cockpit.visible = index == 0
	for mirror in mirrors:
		mirror.render_target_update_mode = SubViewport.UPDATE_ONCE if index == 0 else SubViewport.UPDATE_DISABLED
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL if index == 2 else Camera3D.PROJECTION_PERSPECTIVE
	camera.keep_aspect = Camera3D.KEEP_WIDTH if index == 0 else Camera3D.KEEP_HEIGHT
	camera.fov = field_of_view if index == 0 else 59
	rear_mirror.render_target_update_mode = SubViewport.UPDATE_ONCE if index == 0 else SubViewport.UPDATE_DISABLED
	camera.size = 39 if long_approach else 31

# Sweep against the actual scene for both translation and a proposed steering angle.
func drive(dt: float, gas: bool, service_brake: bool, brake: bool, turn: float, hold_speed := false) -> KinematicCollision3D:
	update_hazards(dt)
	var v := speed
	hard_braking = brake
	if not service_brake:
		reverse_wait = 0.0
	elif v > 0.0 or gas or brake:
		reverse_wait = REVERSE_DELAY
	else:
		reverse_wait = maxf(0.0,reverse_wait-dt)
	var back := service_brake and not gas and not brake and v <= 0.0 and reverse_wait <= 0.0
	var pedal := gas and not service_brake and not brake and v >= 0.0
	var was_braking := braking
	braking = brake or (service_brake and not back) or (gas and v < 0.0)
	var power := analog_brake if back else (analog_gas if pedal else 0.0)
	throttle = move_toward(throttle,power,dt*(3.8 if pedal or back else 7.0))
	var pressure := analog_brake if service_brake else analog_gas
	brake_pressure = move_toward(brake_pressure,pressure if braking and not brake else 0.0,dt*4.2)
	if brake:
		speed = move_toward(speed,0,BRAKE_DECELERATION*dt)
	elif braking:
		var strength := 8.5 if short_drive else lerpf(1.2,6.8,brake_pressure)
		speed = move_toward(speed,0,strength*dt)
	elif back:
		# Low gearing for positioning. Steering and wheel travel use signed speed.
		var pull := 2.6*throttle + sin(slope_pitch)*5.0
		speed = minf(0.0,v-(pull-.085*v*v)*dt)
	elif v < 0.0:
		speed = move_toward(v,0,dt*(3.3+.085*v*v))
	elif pedal:
		# Keep low-speed maneuvers linear and ease in drag around the first upshift.
		var resistance := smoothstep(5.0,8.0,v) if short_drive else 1.0
		var rate := accel_rate / (1.0 + resistance*.0025*v*v)
		if not short_drive:
			rate = rate*throttle - sin(slope_pitch)*5.0
		speed += maxf(0.0,rate)*dt
	elif not hold_speed:
		if short_drive:
			speed = move_toward(speed,0,1.35*dt)
		else:
			# Creep only after pulling away, so a parked car will not launch on its own.
			var creep := 1.05 if v > .04 else 0.0
			speed = move_toward(speed,creep,maxf(.12,.72+v*v*.002+sin(slope_pitch)*5)*dt)
	if was_braking != braking or (v < 0.0) != reversing:
		apply_brake_lamps()
	if reversing: gear = 1
	elif gear < 3 and v > 5.7*gear+1.2: gear += 1
	elif gear > 1 and v < 5.7*(gear-1)-.65: gear -= 1
	rpm = lerpf(rpm,clampf(790+absf(v)*[373.0,224.0,161.0][gear-1]+throttle*420,790,4800),1.0-exp(-dt*9.5))
	var target := clampf(turn,-1,1)
	var old_yaw := rotation.y
	if short_drive:
		# Soften taps at speed while keeping full lock and a quick return to centre.
		var gain := lerpf(2.75,2.15,smoothstep(3.0,60.0/3.6,absf(v))) * sensitivity
		if is_zero_approx(target) or target * steering < 0: gain = 3.6
		steering = move_toward(steering,target,gain*dt)
		var travel := lerpf(steering,steering*absf(steering),.15)
		wheel_angle = atan(WHEELBASE*travel*.204/(1+absf(v)*.037))
	else:
		var unwind := is_zero_approx(target) or signf(target) != signf(steering)
		var gain := 4.7 if unwind else lerpf(2.95,1.65,smoothstep(3.0,15.0,absf(v))) * sensitivity
		steering = move_toward(steering,target,gain*dt)
		var lock := deg_to_rad(32.0)/(1.0+0.013*v*v)
		wheel_angle = lock * lerpf(steering,steering*absf(steering),.38)
	var yaw_rate := speed*tan(wheel_angle)/WHEELBASE
	rotation.y -= yaw_rate*dt
	steering_wheel.rotation.z = -wheel_angle*6.8
	update_signal_cancel(dt, target)
	var acceleration := (speed-v)/maxf(dt,.0001)
	drive_load = lerpf(drive_load,clampf(acceleration,-10.5,5.0),1.0-exp(-dt*6.8))
	distance += speed*dt
	head_pitch = drive_load*.0036*comfort
	head_roll = lerpf(head_roll,clampf(-yaw_rate*speed*.003,-.035,.035)*comfort,1.0-exp(-dt*6.2))
	exterior.rotation.x = head_pitch*.65
	exterior.rotation.z = -head_roll*.8
	Art.animate_wheels(exterior,distance,wheel_angle)
	var flat_forward := Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))
	velocity = flat_forward * speed
	var margin := .003 if short_drive else .0001
	if not is_equal_approx(old_yaw, rotation.y) and test_move(global_transform, Vector3.ZERO, rotation_contact, margin, true):
		rotation.y = old_yaw
		if short_drive:
			speed = 0
			return rotation_contact
		course_contact(rotation_contact.get_normal(), rotation_contact.get_collider())
		velocity = Vector3.FORWARD.rotated(Vector3.UP,old_yaw) * speed
	var hit := move_and_collide(velocity * dt)
	if not hit: return null
	if short_drive:
		speed = 0
		return hit
	var normal := hit.get_normal()
	var other := hit.get_collider()
	course_contact(normal,other)
	# Keep motion along a rail. Only a path blocked head-on requires stopping
	# or matching the speed of the vehicle pulling away in front.
	var direction := velocity.normalized()
	if direction.dot(normal) < -.8:
		var pace: float = other.direction.dot(direction) * other.speed if other is Traffic else 0.0
		var backing := reversing
		speed = signf(speed)*clampf(pace,0.0,absf(speed))
		velocity = direction * absf(speed)
		if backing and not reversing: apply_brake_lamps()
	else:
		move_and_collide(hit.get_remainder().slide(normal))
		velocity = velocity.slide(normal)
	return null

func course_contact(normal: Vector3, other: Object) -> void:
	if other is Traffic or (other is StaticBody3D and other.is_in_group(&"parked_coach")):
		contact_vehicle = other
		contact_speed = speed
	# Re-arm only after losing contact, including between adjacent rail pieces.
	var fresh := contact_hold <= 0
	contact_hold = COURSE_SHAKE_TIME
	if not fresh: return
	var relative := velocity
	if other is Traffic: relative -= other.direction * other.speed
	var strength := lerpf(.24,1.0,clampf(-relative.dot(normal)/FULL_IMPACT_SPEED,0,1))
	var local := camera.global_basis.inverse()*normal
	shake_kick = Vector2(local.x,local.y+.75*local.z).limit_length()*strength
	shake_left = COURSE_SHAKE_TIME

func update_course_shake(dt: float) -> void:
	contact_hold = maxf(0,contact_hold-dt)
	if shake_left <= 0: return
	shake_left = maxf(0,shake_left-dt)
	var t := 1.0-shake_left/COURSE_SHAKE_TIME
	var travel: float = [.13,.36,.62][active_view]*comfort
	var offset := shake_kick*travel*(1.0-t)*(1.0-t)*cos(TAU*2.25*t)
	# Lens offsets leave the live tracking camera and mouse look in control.
	camera.h_offset = offset.x
	camera.v_offset = offset.y

func clear_course_shake() -> void:
	contact_vehicle = null
	contact_speed = 0.0
	contact_hold = 0
	shake_left = 0
	camera.h_offset = 0
	camera.v_offset = 0

func apply_brake_lamps() -> void:
	for lamp in reverse_lamps:
		lamp.material_override = Art.emissive(Color("#fffef4"),2.0) if reversing else Art.material(Color("#b5bdc1"))
	for lamp in lamps:
		lamp.material_override = Art.emissive(Color("#ff3122"),2.0) if braking else Art.material(Color("#881d20"))

func show_crash_view(collider: Object) -> void:
	configure_camera(1)
	var vehicle_hit := collider is CharacterBody3D
	var focus := global_position - basis.z * 1.2 + Vector3.UP * 1.0
	var offset := Vector3(0.0, 4.8, 8.2)
	if vehicle_hit:
		var other_pos: Vector3 = collider.global_position
		focus = global_position.lerp(other_pos, 0.38) + Vector3.UP * 0.9
		var local_other := to_local(other_pos)
		var side_bias := -clampf(local_other.x, -1.0, 1.0) * 1.8
		if absf(side_bias) < 0.8 and local_other.z > 2.0:
			side_bias = -2.8
		offset = Vector3(side_bias, 5.2, 9.6 if local_other.z > 2.0 else 8.8)
	var dest := global_position + offset.rotated(Vector3.UP, rotation.y)
	var query := PhysicsRayQueryParameters3D.create(focus, dest, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		dest = hit.position + hit.normal * 0.35
	camera.global_position = dest
	camera.look_at(focus)

func play_impact(normal: Vector3, closing_speed: float) -> Tween:
	var severity := clampf(closing_speed / FULL_IMPACT_SPEED, 0, 1)
	var strength := lerpf(0.2, 1.0, severity)
	var duration := lerpf(0.20, 0.36, severity)
	var rest := camera.global_transform
	var local_hit := rest.basis.inverse() * normal
	var kick := Vector2(local_hit.x, local_hit.y + 0.7 * local_hit.z).limit_length()
	# An overhead camera needs more travel for the same visible jolt.
	var travel: float = [0.07, 0.22, 0.48][active_view]*comfort
	var tilt := comfort*deg_to_rad(2.2) if active_view != 2 else 0.0
	var shake := func(t: float) -> void:
		var pulse := strength * (1.0-t) * (1.0-t) * cos(TAU * 2.25 * t)
		var rotation_offset := Basis.from_euler(Vector3(kick.y, 0, -kick.x) * tilt * pulse)
		var translation := Vector3(kick.x, kick.y, 0) * travel * pulse
		camera.global_transform = rest * Transform3D(rotation_offset, translation)
	shake.call(0.0)
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		impact_pad = pads[0]
		Input.start_joy_vibration(impact_pad, 0.55*strength, 0.9*strength, duration)
	var tween := create_tween()
	tween.tween_method(shake, 0.0, 1.0, duration)
	tween.tween_callback(stop_impact_rumble)
	return tween

func stop_impact_rumble() -> void:
	if impact_pad >= 0:
		Input.stop_joy_vibration(impact_pad)
		impact_pad = -1

func _exit_tree() -> void:
	stop_impact_rumble()

func apply_ground(height: float, pitch: float) -> void:
	position.y = height
	slope_pitch = pitch
	rotation.x = pitch

func update_camera(dt: float, glance: float, snap := false) -> void:
	look_yaw = lerp_angle(look_yaw, -glance*GLANCE_ANGLE, 1.0-exp(-dt*11.0))
	var use_driver_eye := short_drive and (glance != 0 or absf(look_yaw) > 0.09)
	var next := 0 if use_driver_eye else view
	if active_view != next:
		configure_camera(next)
		snap = true
	match active_view:
		0:
			refresh_mirrors()
			var bob := sin(distance*2.72)*minf(absf(speed)*.00032,.0035)*comfort
			camera.global_position = to_global(DRIVER_EYE+Vector3(head_roll*.48,eye_offset+bob,head_pitch*.65))
			camera.global_rotation = Vector3(deg_to_rad(-7.0) + slope_pitch * cos(look_yaw) * 0.92, rotation.y + look_yaw, head_roll)
			camera.rotation.x += head_pitch + free_pitch
		1:
			var pivot := global_position + Vector3.UP*1.45
			var offset := Vector3(0, 2.35+absf(speed)*.03, 6.55+absf(speed)*.065).rotated(Vector3.UP, rotation.y + look_yaw)
			var dest := pivot + offset
			var query := PhysicsRayQueryParameters3D.create(pivot, dest, 1)
			var hit := get_world_3d().direct_space_state.intersect_ray(query)
			if not hit.is_empty():
				dest = hit.position + hit.normal*0.22
			camera.global_position = dest if snap else camera.global_position.lerp(dest, 1.0-exp(-dt*13.0))
			camera.look_at(pivot - basis.z*2.6)
		2:
			camera.global_position = global_position + Vector3.UP*36 - basis.z*(9.0 if long_approach else 4.0)
			camera.global_rotation = Vector3(-PI/2, rotation.y + look_yaw*.6, 0)

func refresh_mirrors() -> void:
	mirror_frame += 1
	for i in mirrors.size():
		var side := 1.0 if i == 0 else -1.0
		var focus := look_yaw*side > .15
		var stride := (8 if low_quality else 4) if i==0 else (12 if low_quality else 8)
		if focus or mirror_frame % stride == i:
			mirrors[i].render_target_update_mode = SubViewport.UPDATE_ONCE
	var rear_stride := 5 if low_quality else 3
	if mirror_frame%rear_stride == 0 and absf(look_yaw)<.65:
		rear_mirror.render_target_update_mode = SubViewport.UPDATE_ONCE

func make_rear_view(trim: Color) -> void:
	var mount := Node3D.new()
	cockpit.add_child(mount)
	mount.position = Vector3(.06,1.55,-.85)
	mount.rotation.y = -.26
	Art.box(mount,Vector3(0,.07,0),Vector3(.034,.105,.036),trim)
	Art.box(mount,Vector3.ZERO,Vector3(.252,.081,.027),trim)
	rear_mirror = SubViewport.new()
	rear_mirror.size = Vector2i(320,92)
	rear_mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(rear_mirror)
	var rear := Camera3D.new()
	rear_mirror.add_child(rear)
	rear.fov = 23.0
	rear.far = 74
	rear.cull_mask = 1 | 4
	rear.current = true
	var anchor := RemoteTransform3D.new()
	cockpit.add_child(anchor)
	anchor.position = Vector3(0,1.43,1.6)
	anchor.rotation = Vector3(-.064,PI,0)
	anchor.remote_path = anchor.get_path_to(rear)
	var screen := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(.239,.069)
	screen.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = rear_mirror.get_texture()
	mat.uv1_scale.x = -1.0
	mat.uv1_offset.x = 1.0
	screen.material_override = mat
	mount.add_child(screen)
	screen.position.z = .0145

func make_trim(trim: Color) -> void:
	for side: float in [-1.0,1.0]:
		var trim_x := side*.842
		Art.box(cockpit,Vector3(trim_x,1.015,.08),Vector3(.078,.075,1.98),trim)
		Art.box(cockpit,Vector3(trim_x-side*.042,.992,.08),Vector3(.008,.01,1.98),Color("#85939b"))
		Art.box(cockpit,Vector3(trim_x-side*.022,.944,-.31),Vector3(.082,.036,.24),Color("#121820"))
		Art.box(cockpit,Vector3(trim_x-side*.064,.949,-.31),Vector3(.015,.017,.18),Color("#9aadb0"))
		var seam := Art.box(cockpit,Vector3(trim_x-side*.039,1.34,-.93),Vector3(.011,.83,.085),Color("#394449"))
		seam.rotation.x=.37
	Art.box(cockpit,Vector3(0,.965,-.494),Vector3(1.74,.016,.018),Color("#788689"))
	Art.box(cockpit,Vector3(-.36,1.026,-.725),Vector3(.464,.112,.13),Color("#121b22"))
	Art.box(cockpit,Vector3(.084,1.018,-.694),Vector3(.262,.145,.035),Color("#19242a"))
	Art.box(cockpit,Vector3(.084,1.018,-.672),Vector3(.249,.133,.013),Color("#0d1720"))
