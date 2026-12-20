extends Node3D

const Art = preload("res://scripts/art.gd")
const ASPHALT := Color("#47494a")
const PAINT := Color("#f0edd8")
const AMBER := Color("#f3ba59")
const WALK := Color("#aaa69c")
const GOAL := Color("#62dbad")
const ALLEY_HALF := 2.60
const ALLEY_CHECK_Z := 10.6
const CROSS_ROAD_HALF := 5.2
const S2_DIVIDER_X := 2.13
const BAY_DEPTH := 2.25
const BAY_END_X := 16.0
const S2_START_Z := 112.0
const S2_ROAD_END := 172.0
const S2_MERGE_DEADLINE_Z := 22.0
const S3_CROSS_Z := -12.0
const S3_LANE_Z := -9.45
const S3_START_Z := 44.0
const S3_ROAD_END := 58.0
const S3_SLIP_START_Z := 29.5
const S3_RAMP_BOTTOM_Z := 27.0
const S3_RAMP_TOP_Z := -6.2
const S3_DROP := 2.65
const S3_SLIP_HALF := 2.65
const S3_YIELD_MARK := Vector2(13.3, 0.6)
const S3_YIELD_YAW := deg_to_rad(-23.0)
const S3_YIELD_OFFSET := 2.0
const S3_CROSSWALK_X := 9.0
const S3_PED_POST_X := 11.2
const S3_LEFT_LANE_X := -1.2
const S3_SOUTH_LANE_X := -4.2
const S3_APPROACH_X := 2.55
const S3_WALL_TOP_Y := 0.62
const S4_ROAD_HALF := 7.15
const S4_DIVIDER_X := 3.65
const S4_LANE_X := 1.95
const S4_PARK_X := 5.32
const S4_START_Z := 132.0
const S4_GOAL_Z := -46.0
const S4_SIGNAL_Z := -35.0
const S4_GAPS: Array[float] = [56.0, 38.0, 20.0, 2.0, -16.0]
const S5_ROAD_HALF := 5.95
const S5_LANE_X := 1.92
const S5_PARK_X := 4.65
const S5_SUV_X := 4.42
const S5_SUV_Z := 37.55
const S5_START_Z := 104.0
const S5_GOAL_Z := -10.0
const S5_BUS_Z := 62.0
const S5_DECOR_CW_Z := 90.0
const S5_CROSS_Z := 34.0
const SHOP_NAMES := ["서림 서점", "필름상회", "미소 세탁", "모퉁이 커피", "한빛 전파사", "소담 식료품"]
const FACADES := ["#e3c7a4", "#c98c74", "#a9b9b4", "#e2d9bd", "#a4b3c1", "#e2b9a4"]
const AWNINGS := ["#376166", "#ad5d40", "#4f7475", "#546886", "#b37545", "#50796d"]

# A divider or a junction approach is oriented in the direction of
# travel. Curbs, edge stripes and yield lines do not separate two lanes.
class RoadSpan:
	var start: Vector3
	var forward: Vector3
	var right: Vector3
	var length: float

	func _init(a: Vector2,b: Vector2) -> void:
		start=Vector3(a.x,0,a.y)
		var end:=Vector3(b.x,0,b.y)
		forward=start.direction_to(end)
		right=forward.cross(Vector3.UP)
		length=start.distance_to(end)

	func contains(p: Vector3) -> bool:
		var along:=(p-start).dot(forward)
		return along>=0 and along<=length

	func crossing_side(previous: Vector3,p: Vector3) -> int:
		var before:=(previous-start).dot(right)
		var after:=(p-start).dot(right)
		if before==0 or before*after>0: return 0
		var hit:=previous.lerp(p,before/(before-after))
		if not contains(hit): return 0
		return 1 if after>before else -1

var turn_entry: RoadSpan
var lane_dividers: Array[RoadSpan]=[]
var merge_path: Curve2D
var yield_distance: float

var goal: Vector3
var start: Vector3
var signals: Array[MeshInstance3D] = []
var signal_red := true
var cross_z := 0.0
var stage_index := 0
var s3_ped_red: Array[MeshInstance3D] = []
var s3_ped_green: Array[MeshInstance3D] = []
var s3_ns_lamps: Array[MeshInstance3D] = []
var s3_ew_lamps: Array[MeshInstance3D] = []
var s3_ped_label: Label3D
var s3_ped_wait_icons: Array[MeshInstance3D] = []
var s3_ped_walk_icons: Array[MeshInstance3D] = []
var s3_ped_state := ""
var s4_hazards: Array[MeshInstance3D] = []
var s4_hazard_on := false
var s5_bus_hazards: Array[MeshInstance3D] = []
var s5_hazard_on := false

func build(stage: int) -> void:
	stage_index = stage
	if stage == 2:
		build_stage3()
		return
	if stage == 3:
		build_stage4()
		return
	if stage == 4:
		build_stage5()
		return
	cross_z = 0.0 if stage == 0 else -18.0
	start = Vector3(0, 0, 32 if stage == 0 else S2_START_Z)
	goal = Vector3(47, 0, cross_z + 2.55)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#5388bc")
	sky_mat.sky_horizon_color = Color("#d9e4ea")
	sky_mat.ground_horizon_color = Color("#eed8bc")
	sky_mat.ground_bottom_color = Color("#9aaba7")
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#e6edf5")
	env.ambient_light_energy = 0.48
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_exposure = 0.85
	var environment := WorldEnvironment.new()
	environment.environment = env
	add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -34, 0)
	sun.light_color = Color("#ffe4ba")
	sun.light_energy = 0.36
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 105 if stage == 0 else 170
	add_child(sun)
	Art.box(self, Vector3(0, -0.41, 0 if stage == 0 else 50), Vector3(310, 0.64, 230 if stage == 0 else 380), Color("#a6aa91"))
	var half := ALLEY_HALF if stage == 0 else 6.65
	road(Vector3(0, -0.051, cross_z), Vector3(184, 0.10, CROSS_ROAD_HALF*2))
	if stage == 0:
		turn_entry=RoadSpan.new(Vector2(0,ALLEY_CHECK_Z),Vector2(0,cross_z-CROSS_ROAD_HALF))
		road(Vector3(0, -0.055, (5.2 + 62) / 2), Vector3(half * 2, 0.10, 56.8))
		for side: float in [-1.0, 1.0]:
			stripe(Vector3(side*(ALLEY_HALF-0.25), 0, 33.7), Vector3(0.10, 0.025, 55.7), AMBER)
			for z in [10, 24, 38, 52]:
				drain(Vector3(side*(ALLEY_HALF-0.45), 0, z))
		stripe(Vector3(0, 0, 6.2), Vector3(ALLEY_HALF*2.0-0.9, 0.025, 0.32), PAINT)
		stripe(Vector3(0, 0, 9.0), Vector3(1.94, 0.025, 0.13), PAINT)
		for side: float in [-1.0, 1.0]:
			var edge := stripe(Vector3(side*0.46, 0, 10.15), Vector3(0.13, 0.025, 2.52), PAINT)
			edge.rotation.y = -side*atan2(0.92, 2.3)
		var plaza_right := -(ALLEY_HALF + 2.5)
		var plaza_left := -21.35
		sidewalk(Vector3((plaza_left + plaza_right) * 0.5, 0, 10.3), Vector3(plaza_right - plaza_left, 0.24, 4.8))
		sidewalk(Vector3(0, 0, cross_z-6.65), Vector3(184, 0.24, 2.9))
		sidewalk(Vector3(0, 0, 63), Vector3(half * 2, 0.24, 2))
	else:
		road(Vector3(0, -0.055, 50), Vector3(half * 2, 0.10, 246))
		turn_entry=RoadSpan.new(Vector2(0,cross_z+12),Vector2(0,cross_z-12))
		var solid_end := cross_z + 6.8
		for x: float in [-S2_DIVIDER_X,S2_DIVIDER_X]:
			lane_dividers.append(RoadSpan.new(Vector2(x,S2_ROAD_END),Vector2(x,solid_end)))
			lane_dividers.append(RoadSpan.new(Vector2(x,cross_z-6.8),Vector2(x,-74)))
			for z in range(-69, 171, 7):
				if abs(z-cross_z) > 7 and not (x > 0.0 and z >= cross_z + 7 and z <= S2_MERGE_DEADLINE_Z):
					stripe(Vector3(x, 0, z), Vector3(0.13, 0.025, 3.4), PAINT)
		stripe(Vector3(S2_DIVIDER_X, 0, (S2_MERGE_DEADLINE_Z + solid_end) * 0.5), Vector3(0.22, 0.026, S2_MERGE_DEADLINE_Z - solid_end), PAINT)
		for x: float in [-1.0, 1.0]:
			sidewalk(Vector3(x * (half+1.25), 0, -48.1), Vector3(2.5, 0.24, 49.8))
			sidewalk(Vector3(x * (half + (92-half)/2), 0, cross_z-6.55), Vector3(92-half, 0.24, 2.7))
		sidewalk(Vector3(0, 0, S2_ROAD_END + 2.0), Vector3(half*2, 0.24, 2))
		sidewalk(Vector3(0, 0, -74), Vector3(half*2, 0.24, 2))
	var road_end := 62.0 if stage == 0 else S2_ROAD_END
	var street_length := road_end-cross_z-5.2
	for side: float in [-1.0, 1.0]:
		var cut := 2.5 if side > 0 else 0.0
		var bay := stage == 0 and side > 0
		var side_start := cut + (BAY_DEPTH if bay else 0.0)
		sidewalk(Vector3(side*(half+1.25), 0, cross_z+5.2+(street_length+side_start)/2), Vector3(2.5, 0.24, street_length-side_start))
		var front_start := BAY_END_X if bay else half+cut
		sidewalk(Vector3(side*(92+front_start)/2, 0, cross_z+6.55), Vector3(92-front_start, 0.24, 2.7))
		sidewalk(Vector3(side*93, 0, cross_z), Vector3(2, 0.24, 10.4))
	corner_curb(Vector3(half, 0, cross_z+5.2+(BAY_DEPTH if stage == 0 else 0.0)))
	if stage == 0:
		road(Vector3((half+BAY_END_X)/2, -0.051, 5.2+BAY_DEPTH/2), Vector3(BAY_END_X-half, 0.1, BAY_DEPTH))
		var back_start := half+2.5
		sidewalk(Vector3((back_start+BAY_END_X)/2, 0, 5.2+BAY_DEPTH+0.23), Vector3(BAY_END_X-back_start, 0.24, 0.46))
		for x in [4.4, 7.0, 9.6, 12.2, 14.8]:
			stripe(Vector3(x, 0, 5.14), Vector3(1.4, 0.025, 0.09), PAINT)
	for x in range(-90, 91, 8):
		if stage == 1 and abs(x) < 8:
			continue
		stripe(Vector3(x, 0, cross_z), Vector3(4.7, 0.025, 0.13), AMBER)
	for i in range(11):
		var x := -77.0 + i * 15.4
		if stage == 0 or abs(x) > 13:
			shop(Vector3(x, 0, cross_z-14.4), 0, i, 12.6, 7.0+i%3*1.6)
		if abs(x) > 13:
			var setback := 4.0 if stage == 0 and i == 4 else 0.0
			shop(Vector3(x, 0, cross_z+14.2+setback), PI, i+4, 12.4, 6.5+i%3)
		if i % 2 == 0 and abs(x) > 10:
			tree(Vector3(x+3, 0, cross_z-6.6))
			lamp_post(Vector3(x+2, 0, cross_z+6.6))
	var shop_rows := 4 if stage == 0 else 12
	for i in range(shop_rows):
		var z := cross_z + 14.0 + i * 14
		for side: float in [-1.0, 1.0]:
			# One set-back storefront borders the small plaza on the approach's left.
			if stage == 0 and i == 0 and side < 0:
				continue
			shop(Vector3(side*(half+8.15), 0, z), -side*PI/2, i+(2 if side>0 else 0), 12.4, 6.6+i%3*1.4)
			if i % 2 == 1:
				tree(Vector3(side*(half+1.1), 0, z+5))
	for i in range(13):
		var x := -110.0+i*18.0
		var h := 14.0+((i*7)%15)
		apartment(Vector3(x, h/2, cross_z-46-(i%3)*5), Vector3(11+i%4, h, 13), Color(["#a3b6b8","#c0b9ac","#adbbbd"][i%3]))
	draw_goal()
	if stage == 0:
		draw_signal()
	else:
		for az in [20, 68]:
			for x in [-4.28, 0.0, 4.28]:
				arrow(Vector3(x, 0, az), 0 if x < 4 else -0.36)
		road_sign(Vector3(half+0.85, 0, 82.0), "시청 방면  ↗")
		road_sign(Vector3(half+0.85, 0, S2_MERGE_DEADLINE_Z), "우회전 전용  →")
		roadworks(Vector3(0, 0, -5.3))
	road_sign(Vector3(half+0.85, 0, cross_z+10.0), "우회전   →")

func road(at: Vector3, size: Vector3) -> void:
	pave(Art.box(self, at, size, ASPHALT),ASPHALT,0)

func stripe(at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	at.y = 0.015
	return Art.box(self, at, size, tint)

func sidewalk(at: Vector3, size: Vector3) -> void:
	at.y += 0.08
	pave(Art.box(self, at, size, WALK),WALK,1)
	Art.solid(self, at, size)

func corner_curb(at: Vector3) -> void:
	road(at+Vector3(1.25, -0.051, 1.25), Vector3(2.5, 0.10, 2.5))
	var curb := CSGPolygon3D.new()
	curb.polygon = PackedVector2Array([Vector2(0, 2.5), Vector2(2.5, 0), Vector2(2.5, 2.5)])
	curb.position = at-Vector3.UP*0.04
	curb.rotation.x = PI/2
	curb.depth = 0.24
	curb.material = Art.material(WALK)
	curb.use_collision = true
	add_child(curb)

func roadworks(at: Vector3) -> void:
	for side: float in [-1.0, 1.0]:
		Art.box(self, at+Vector3(side*0.8, 0.42, 0), Vector3(0.15, 0.84, 0.26), Color("#374d50"))
	Art.box(self, at+Vector3.UP*0.8, Vector3(2.45, 0.52, 0.18), AMBER)
	Art.sign_text(self, "차로 보수 중", at+Vector3(0, 0.82, 0.10), 0.23, Color("#293d40"))
	Art.solid(self, at+Vector3.UP*0.48, Vector3(2.45, 0.96, 0.26))

func shop(at: Vector3, yaw: float, index: int, width: float, height: float) -> void:
	var facade := Node3D.new()
	add_child(facade)
	facade.position = at
	facade.rotation.y = yaw
	var n := index % SHOP_NAMES.size()
	if DisplayServer.get_name() != "headless":
		streetscape(facade,width,height,index)
	var color := Color(FACADES[n])
	var accent := Color(AWNINGS[n])
	Art.box(facade, Vector3(0, height/2, 0), Vector3(width, height, 11.0), color)
	Art.solid(facade, Vector3(0, height/2, 0), Vector3(width, height, 11.0))
	Art.box(facade, Vector3(0, height+0.08, 0), Vector3(width+0.3, 0.20, 11.28), color.darkened(0.18))
	Art.box(facade, Vector3(0, 2.99, 5.54), Vector3(width-0.45, 0.97, 0.22), accent)
	Art.sign_text(facade, SHOP_NAMES[n], Vector3(0, 3.03, 5.67), 0.57, Color("#f8f2dd"))
	Art.box(facade, Vector3(0, 2.39, 5.86), Vector3(width-0.30, 0.15, 1), accent.lightened(0.15))
	for i in range(4):
		var x := (i-1.5)*width/4.3
		Art.box(facade, Vector3(x, 1.22, 5.51), Vector3(width/4.9, 2.15, 0.09), Color("#40595e")).material_override=Art.finish(Color("#34454b"),.19,.37)
		Art.box(facade, Vector3(x, 1.65, 5.567), Vector3(width/4.9, 0.49, 0.028), Color("#53686b"))
		Art.box(facade, Vector3(x, 0.60, 5.57), Vector3(width/4.9, 0.10, 0.04), accent)
		Art.box(facade, Vector3(x, height-1.65, 5.52), Vector3(width/6.4, 1.4, 0.11), Color("#67818a")).material_override=Art.finish(Color("#536676"),.23,.32)
		Art.box(facade, Vector3(x, height-1.65, 5.60), Vector3(0.07, 1.4, 0.035), color)
		Art.box(facade, Vector3(x, height-2.39, 5.60), Vector3(width/6.1, 0.12, 0.32), color.lightened(0.16))
	Art.box(facade, Vector3(width*0.25, height+0.43, -1), Vector3(2.3, 0.7, 1.7), Color("#9fa49e"))
	if index % 2 == 0:
		Art.box(facade, Vector3(-width*0.38, 3.46, 6.06), Vector3(0.15, 1.28, 1.02), accent)
		var word: String = ["책", "찻집", "상회"][index%3]
		Art.sign_text(facade, word, Vector3(-width*0.38+0.085, 3.46, 6.06), 0.32, PAINT, PI/2)
		Art.sign_text(facade, word, Vector3(-width*0.38-0.085, 3.46, 6.06), 0.32, PAINT, -PI/2)

func drain(at: Vector3) -> void:
	stripe(at, Vector3(0.34, 0.028, 0.71), Color("#37484b"))
	for i in range(4):
		Art.box(self, at+Vector3(0, 0.036, -0.22+i*0.14), Vector3(0.29, 0.012, 0.035), Color("#85918e"))

func tree(at: Vector3) -> void:
	Art.box(self, at+Vector3.UP*1.3, Vector3(0.27, 2.6, 0.27), Color("#7f6953"))
	var crown := SphereMesh.new()
	crown.radial_segments = 7
	crown.rings = 3
	var mesh := MeshInstance3D.new()
	mesh.mesh = crown
	mesh.position = at+Vector3.UP*3.25
	mesh.scale = Vector3(2.9, 3.5, 2.7)
	mesh.material_override = Art.material(Color("#758e72"))
	add_child(mesh)
	leaf_clusters(mesh)

func lamp_post(at: Vector3) -> void:
	Art.box(self, at+Vector3.UP*2.75, Vector3(0.13, 5.5, 0.13), Color("#53666a"))
	Art.box(self, at+Vector3(0, 5.48, -0.61), Vector3(0.18, 0.15, 1.3), Color("#53666a"))
	Art.box(self, at+Vector3(0, 5.43, -1.2), Vector3(0.36, 0.13, 0.72), Color("#eee6c9"))

func road_sign(at: Vector3, wording: String) -> void:
	Art.box(self, at+Vector3.UP*1.88, Vector3(0.11, 3.76, 0.11), Color("#627b78"))
	Art.box(self, at+Vector3.UP*3.35, Vector3(2.42, 0.78, 0.12), Color("#226154"))
	Art.sign_text(self, wording, at+Vector3(0, 3.36, 0.071), 0.34, PAINT)

func arrow(at: Vector3, yaw: float) -> void:
	var mark := Node3D.new()
	mark.position = at+Vector3.UP*0.032
	mark.rotation.y = yaw
	add_child(mark)
	Art.box(mark, Vector3.ZERO, Vector3(0.16, 0.015, 2.6), PAINT)
	for side: float in [-1.0, 1.0]:
		var wing := Art.box(mark, Vector3(side*0.25, 0.003, -0.95), Vector3(0.14, 0.015, 0.83), PAINT)
		wing.rotation.y = side*0.63

func draw_goal() -> void:
	for side: float in [-1.0, 1.0]:
		stripe(goal+Vector3(0, 0, side*1.98), Vector3(10, 0.028, 0.18), GOAL)
		stripe(goal+Vector3(side*4.94, 0, 0), Vector3(0.16, 0.028, 4.0), GOAL)
	road_sign(goal+Vector3(0, 0, 3.65), "도착 구역")
	for x in [-2, 0, 2]:
		for side: float in [-1.0, 1.0]:
			var chevron := stripe(goal+Vector3(x, 0, side*0.40), Vector3(0.16, 0.026, 1.1), GOAL)
			chevron.rotation.y = -side*0.70

func draw_signal() -> void:
	stripe(Vector3(20.7, 0, 2.6), Vector3(0.33, 0.025, 4.8), PAINT)
	Art.box(self, Vector3(23.0, 2.6, 5.95), Vector3(0.16, 5.2, 0.16), Color("#58666a"))
	Art.box(self, Vector3(23.0, 5.13, 3.88), Vector3(0.17, 0.16, 4.3), Color("#58666a"))
	Art.box(self, Vector3(23.0, 4.84, 2.1), Vector3(0.31, 0.70, 1.4), Color("#253d40"))
	for i in range(2):
		signals.append(Art.box(self, Vector3(22.825, 4.86, 1.77+i*0.65), Vector3(0.08, 0.39, 0.40), Color.WHITE))
	set_signal(true)

func set_signal(red: bool) -> void:
	signal_red = red
	if signals.size() == 2:
		signals[0].material_override = Art.material(Color("#ff5134") if red else Color("#593533"))
		signals[1].material_override = Art.material(Color("#30534a") if red else Color("#66eca0"))

static func s3_slip_curve() -> Curve2D:
	var c := Curve2D.new()
	c.bake_interval = 0.5
	c.add_point(Vector2(S3_APPROACH_X, S3_SLIP_START_Z), Vector2.ZERO, Vector2(0.0, -5.5))
	c.add_point(Vector2(9.4, 14.5), Vector2(-3.2, 6.2), Vector2(2.8, -5.5))
	c.add_point(Vector2(13.2, 2.0), Vector2(-1.8, 4.6), Vector2(2.0, -4.5))
	c.add_point(Vector2(17.2, -6.2), Vector2(-2.6, 3.0), Vector2(2.4, -2.5))
	c.add_point(Vector2(24.2, S3_LANE_Z), Vector2(-4.2, 0.0), Vector2.ZERO)
	return c

static func s3_ramp_ease(t: float) -> float:
	var u := clampf(t, 0.0, 1.0)
	var b := 0.12
	var m := 1.0 / (1.0 - b)
	if u < b:
		return 0.5 * m * u * u / b
	if u > 1.0 - b:
		var r := 1.0 - u
		return 1.0 - 0.5 * m * r * r / b
	return 0.5 * m * b + m * (u - b)

static func s3_height_at(z: float) -> float:
	if z <= S3_RAMP_TOP_Z:
		return 0.0
	if z >= S3_RAMP_BOTTOM_Z:
		return -S3_DROP
	var t := (S3_RAMP_BOTTOM_Z - z) / (S3_RAMP_BOTTOM_Z - S3_RAMP_TOP_Z)
	return -S3_DROP * (1.0 - s3_ramp_ease(t))

static func s3_island_top(z: float) -> float:
	var base_y := s3_height_at(z)
	var crest_blend := clampf((15.0 - z) / 17.0, 0.0, 1.0)
	return lerpf(base_y + 0.42, S3_WALL_TOP_Y, crest_blend)

func height_at(pos: Vector3) -> float:
	return s3_height_at(pos.z) if stage_index == 2 else 0.0

func slope_pitch_at(pos: Vector3, heading_yaw: float) -> float:
	if stage_index != 2:
		return 0.0
	var fz := -cos(heading_yaw)
	var h_ahead := s3_height_at(pos.z + fz * 0.5)
	var h_behind := s3_height_at(pos.z - fz * 0.5)
	return atan2(h_ahead - h_behind, 1.0)

func build_sky(shadow_dist: float,custom: Material=null) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#6599ac")
	sky_mat.sky_horizon_color = Color("#f3dbc0")
	sky_mat.ground_horizon_color = Color("#eed8bc")
	sky_mat.ground_bottom_color = Color("#9aaba7")
	sky.sky_material = custom if custom else sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#e6edf5")
	env.ambient_light_energy = 0.48
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_exposure = 0.85
	var environment := WorldEnvironment.new()
	environment.environment = env
	add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -34, 0)
	sun.light_color = Color("#ffe4ba")
	sun.light_energy = 0.36
	sun.shadow_enabled = true
	sun.shadow_bias = 0.08
	sun.directional_shadow_max_distance = shadow_dist
	add_child(sun)

func sloped_strip(p0: Vector3, p1: Vector3, width: float, thickness: float, tint: Color, with_solid := false) -> MeshInstance3D:
	var mid := (p0 + p1) * 0.5
	var delta := p1 - p0
	var length := delta.length()
	var mesh := Art.box(self, mid, Vector3(width, thickness, length), tint)
	mesh.look_at_from_position(mid, p1, Vector3.UP)
	if tint == ASPHALT or tint == WALK: pave(mesh,tint,0 if tint == ASPHALT else 1)
	if with_solid:
		var body := Art.solid(self, mid, Vector3(width, thickness, length))
		body.look_at_from_position(mid, p1, Vector3.UP)
	return mesh

func build_stage3() -> void:
	cross_z = S3_CROSS_Z
	start = Vector3(S3_APPROACH_X, s3_height_at(S3_START_Z), S3_START_Z)
	goal = Vector3(64.0, 0.0, S3_LANE_Z)
	build_sky(165.0)
	# Upper flat ground north of the intersection and along the east-west arterial
	Art.box(self, Vector3(10.0, -0.42, -52.0), Vector3(320.0, 0.64, 91.6), Color("#a6aa91"))
	# Lower flat ground south of the ramp foot
	Art.box(self, Vector3(10.0, -S3_DROP - 0.42, 56.0), Vector3(320.0, 0.64, 58.0), Color("#a6aa91"))
	# Sloped ground spanning the hill from z = 27.0 up to z = -6.2
	var ground_steps := 18
	for i in range(ground_steps):
		var z0 := lerpf(S3_RAMP_BOTTOM_Z, S3_RAMP_TOP_Z, float(i) / ground_steps)
		var z1 := lerpf(S3_RAMP_BOTTOM_Z, S3_RAMP_TOP_Z, float(i + 1) / ground_steps)
		sloped_strip(Vector3(10.0, s3_height_at(z0) - 0.43, z0), Vector3(10.0, s3_height_at(z1) - 0.43, z1), 320.0, 0.64, Color("#9ea48b"))
	# East-west arterial (single lane each direction; no acceleration/buffer lane past x = 24.2)
	road(Vector3(0.0, -0.051, cross_z), Vector3(186.0, 0.10, 10.4))
	# North-south main road: x in [-6.2, 5.2], center -0.5, width 11.4
	var ns_cx := -0.5
	var ns_w := 11.4
	road(Vector3(ns_cx, -0.055, -42.1), Vector3(ns_w, 0.10, 71.8))
	road(Vector3(ns_cx, -S3_DROP - 0.055, 42.5), Vector3(ns_w, 0.10, 31.2))
	for i in range(ground_steps):
		var z0 := lerpf(S3_RAMP_BOTTOM_Z, S3_RAMP_TOP_Z, float(i) / ground_steps)
		var z1 := lerpf(S3_RAMP_BOTTOM_Z, S3_RAMP_TOP_Z, float(i + 1) / ground_steps)
		sloped_strip(Vector3(ns_cx, s3_height_at(z0) - 0.058, z0), Vector3(ns_cx, s3_height_at(z1) - 0.058, z1), ns_w, 0.11, ASPHALT)
		sloped_strip(Vector3(0.05, s3_height_at(z0) + 0.015, z0), Vector3(0.05, s3_height_at(z1) + 0.015, z1), 0.15, 0.025, AMBER)
		if i % 2 == 0:
			sloped_strip(Vector3(-2.7, s3_height_at(z0) + 0.015, z0), Vector3(-2.7, s3_height_at(z1) + 0.015, z1), 0.12, 0.025, PAINT)
		# West sidewalk climbing the hill
		sloped_strip(Vector3(-7.45, s3_height_at(z0) + 0.08, z0), Vector3(-7.45, s3_height_at(z1) + 0.08, z1), 2.5, 0.30, WALK, true)
	# Extra approach lane stripes south of the ramp foot
	Art.box(self, Vector3(0.05, -S3_DROP + 0.015, 42.5), Vector3(0.15, 0.025, 31.0), AMBER)
	for z in range(29, 55, 7):
		Art.box(self, Vector3(-2.7, -S3_DROP + 0.015, float(z)), Vector3(0.12, 0.025, 3.2), PAINT)
	# North leg stripes (southbound through lane x=-4.2, southbound->east left-turn lane x=-1.2)
	for z in range(-72, -19, 7):
		stripe(Vector3(0.05, 0.0, float(z)), Vector3(0.15, 0.025, 4.4), AMBER)
		stripe(Vector3(-2.7, 0.0, float(z)), Vector3(0.12, 0.025, 3.2), PAINT)
	stripe(Vector3(-2.95, 0.0, -18.4), Vector3(5.6, 0.026, 0.34), PAINT)
	# North leg stop-line arrows
	arrow(Vector3(S3_SOUTH_LANE_X, 0.0, -23.0), PI)
	arrow(Vector3(S3_LEFT_LANE_X, 0.0, -23.0), PI + 0.45)
	# East-west stop line & yellow centerline
	stripe(Vector3(-7.8, 0.0, S3_LANE_Z), Vector3(0.34, 0.026, 4.8), PAINT)
	for x in range(-90, 91, 8):
		if x >= -8 and x <= 11:
			continue
		stripe(Vector3(float(x), 0.0, cross_z), Vector3(4.7, 0.025, 0.14), AMBER)
	# Curved uphill right-turn slip lane built directly from the shared curve
	var curve := s3_slip_curve()
	# Keep the painted curve unchanged. Navigation also needs the straight
	# approach and the shared lane after the merge.
	merge_path=curve.duplicate()
	merge_path.add_point(Vector2(start.x,start.z),Vector2.ZERO,Vector2.ZERO,0)
	merge_path.add_point(Vector2(goal.x,goal.z))
	var yield_line:=S3_YIELD_MARK+Vector2.UP.rotated(-S3_YIELD_YAW)*S3_YIELD_OFFSET
	yield_distance=merge_path.get_closest_offset(yield_line)
	var total_len := curve.get_baked_length()
	var segs := 32
	for i in range(segs):
		var d0 := total_len * float(i) / segs
		var d1 := total_len * float(i + 1) / segs
		var a2 := curve.sample_baked(d0)
		var b2 := curve.sample_baked(d1)
		var dir2 := (b2 - a2).normalized()
		var right2 := Vector2(-dir2.y, dir2.x)
		var ha := s3_height_at(a2.y)
		var hb := s3_height_at(b2.y)
		# Slight over-extension closes curved seams while keeping overlap tight
		var p0 := Vector3(a2.x - dir2.x * 0.05, ha - 0.044 - (i % 2) * 0.002, a2.y - dir2.y * 0.05)
		var p1 := Vector3(b2.x + dir2.x * 0.05, hb - 0.044 - (i % 2) * 0.002, b2.y + dir2.y * 0.05)
		sloped_strip(p0, p1, S3_SLIP_HALF * 2.0 + 0.35, 0.11, ASPHALT)
		# Edge stripes on the slip lane
		for side: float in [-1.0, 1.0]:
			var off := right2 * (side * (S3_SLIP_HALF - 0.16))
			var ea := a2 + off
			var eb := b2 + off
			if ea.y >= cross_z + 5.1 and eb.y >= cross_z + 5.1 and not (side < 0.0 and ea.x < 5.15 and ea.y > 18.2):
				var tint := AMBER if side > 0.0 else PAINT
				sloped_strip(Vector3(ea.x, s3_height_at(ea.y) + 0.022, ea.y), Vector3(eb.x, s3_height_at(eb.y) + 0.022, eb.y), 0.13, 0.025, tint)
		# Taper apron connecting the approach lane cleanly into the branch
		if a2.y > 17.5 and a2.y < 30.0:
			var left_x := 2.55
			var right_edge := b2 + right2 * S3_SLIP_HALF
			var fill_w := maxf(1.0, right_edge.x - left_x + 0.6)
			var fill_x := (left_x + right_edge.x) * 0.5
			sloped_strip(Vector3(fill_x, ha - 0.052, a2.y + 0.2), Vector3(fill_x, hb - 0.052, b2.y - 0.2), fill_w, 0.11, ASPHALT)
		# Merge apron flaring the right side cleanly into the main south edge (no buffer lane beyond x = 24.4)
		if a2.y <= -4.5 and a2.x < 25.0:
			var m_right := a2 + right2 * S3_SLIP_HALF
			if m_right.y < cross_z + 5.2:
				sloped_strip(Vector3(a2.x, -0.052, (a2.y + cross_z + 5.2) * 0.5), Vector3(b2.x, -0.052, (b2.y + cross_z + 5.2) * 0.5), 2.8, 0.10, ASPHALT)
		# Right outer curb & guardrail tracking the hill
		var ra := a2 + right2 * (S3_SLIP_HALF + 0.55)
		var rb := b2 + right2 * (S3_SLIP_HALF + 0.55)
		if (ra.y + rb.y) * 0.5 >= cross_z + 5.45:
			sloped_strip(Vector3(ra.x - dir2.x * 0.18, ha + 0.12, ra.y - dir2.y * 0.18), Vector3(rb.x + dir2.x * 0.18, hb + 0.12, rb.y + dir2.y * 0.18), 1.10, 0.42, WALK, true)
			sloped_strip(Vector3(ra.x + right2.x * 0.34, ha + 0.66, ra.y + right2.y * 0.34), Vector3(rb.x + right2.x * 0.34, hb + 0.66, rb.y + right2.y * 0.34), 0.12, 0.16, Color("#d4d8d2"))
		# Left channelizing island low sloped planter wall (follows the hill so it feels natural, not a sheer cliff)
		var la := a2 - right2 * (S3_SLIP_HALF + 0.45)
		var lb := b2 - right2 * (S3_SLIP_HALF + 0.45)
		var lmid := (la + lb) * 0.5
		if lmid.x >= 5.35 and lmid.y >= cross_z + 5.65 and lmid.y <= 15.8:
			var base_a := s3_height_at(la.y)
			var base_b := s3_height_at(lb.y)
			var top_a := s3_island_top(la.y)
			var top_b := s3_island_top(lb.y)
			var wall_h := maxf(0.46, ((top_a - base_a) + (top_b - base_b)) * 0.5 + 0.26)
			var wa := Vector3(la.x - dir2.x * 0.10, top_a - wall_h * 0.5, la.y - dir2.y * 0.10)
			var wb := Vector3(lb.x + dir2.x * 0.10, top_b - wall_h * 0.5, lb.y + dir2.y * 0.10)
			sloped_strip(wa, wb, 0.78, wall_h, Color("#b9b4a6"), true)
			sloped_strip(Vector3(la.x, top_a + 0.035, la.y), Vector3(lb.x, top_b + 0.035, lb.y), 0.86, 0.075, Color("#889681"))
	# Channelizing island interior planter fill fitted strictly inside the sloped curb edges
	var island_rows := [
		Vector3(6.25, 12.2, 1.15),
		Vector3(6.80, 9.4, 2.25),
		Vector3(7.35, 6.4, 3.35),
		Vector3(7.80, 3.2, 4.15),
		Vector3(8.25, 0.0, 4.65),
		Vector3(8.75, -3.0, 5.40),
		Vector3(9.10, -4.9, 5.40),
	]
	for i in range(island_rows.size()):
		var row: Vector3 = island_rows[i]
		var z0 := row.y + 1.65
		var z1 := row.y - 1.65
		var by := s3_height_at(row.y)
		var top0 := s3_island_top(z0) - 0.08
		var top1 := s3_island_top(z1) - 0.08
		var h := maxf(0.45, ((top0 + top1) * 0.5) - by + 0.35)
		sloped_strip(Vector3(row.x, top0 - h * 0.5, z0), Vector3(row.x, top1 - h * 0.5, z1), row.z, h, Color("#7d9477"))
	# Low concrete curb along the north & west faces of the traffic island
	Art.box(self, Vector3(9.4, S3_WALL_TOP_Y * 0.5 - 0.04, -6.45), Vector3(7.6, S3_WALL_TOP_Y + 0.08, 0.62), Color("#b9b4a6"))
	Art.solid(self, Vector3(9.4, S3_WALL_TOP_Y * 0.5 - 0.04, -6.45), Vector3(7.6, S3_WALL_TOP_Y + 0.08, 0.62))
	for i in range(8):
		var z0 := lerpf(13.8, -6.2, float(i) / 8.0)
		var z1 := lerpf(13.8, -6.2, float(i + 1) / 8.0)
		var top0 := s3_island_top(z0)
		var top1 := s3_island_top(z1)
		var mh := maxf(0.46, ((top0 + top1) * 0.5) - s3_height_at((z0 + z1) * 0.5) + 0.26)
		sloped_strip(Vector3(5.48, top0 - mh * 0.5, z0), Vector3(5.48, top1 - mh * 0.5, z1), 0.56, mh, Color("#b9b4a6"), true)
	for shrub: Vector2 in [Vector2(6.9, -3.5), Vector2(8.7, -0.8), Vector2(7.7, 2.8), Vector2(8.6, 6.2)]:
		Art.box(self, Vector3(shrub.x, s3_island_top(shrub.y) + 0.03, shrub.y), Vector3(1.45, 0.22, 1.35), Color("#678264"))
	# Subtle chevron markings guiding into the slip lane and yield triangle before the merge
	draw_s3_yield_mark(S3_YIELD_MARK, S3_YIELD_YAW)
	arrow(Vector3(S3_APPROACH_X, -S3_DROP, 37.5), -0.34)
	arrow(Vector3(S3_APPROACH_X, -S3_DROP, 31.0), -0.52)
	# Straight lane closure beyond the branch so players enter the dedicated right-turn slip lane
	var block_z := 13.8
	var block_y := s3_height_at(block_z)
	s3_barricade(Vector3(2.6, block_y, block_z), 4.7, "직진 통제  ·  우측 →")
	# Sidewalks along flat legs & lower south approach
	sidewalk(Vector3(-7.45, -S3_DROP, 42.5), Vector3(2.5, 0.24, 31.5))
	sidewalk(Vector3(6.45, -S3_DROP, 44.2), Vector3(2.5, 0.24, 29.0))
	sidewalk(Vector3(-7.45, 0.0, -47.0), Vector3(2.5, 0.24, 59.6))
	sidewalk(Vector3(6.45, 0.0, -47.0), Vector3(2.5, 0.24, 59.6))
	sidewalk(Vector3(-49.7, 0.0, cross_z - 6.55), Vector3(87.0, 0.24, 2.7))
	sidewalk(Vector3(49.7, 0.0, cross_z - 6.55), Vector3(87.0, 0.24, 2.7))
	sidewalk(Vector3(-49.7, 0.0, cross_z + 6.55), Vector3(87.0, 0.24, 2.7))
	# East exit south sidewalk starts immediately after x = 24.4 (no buffer/acceleration lane)
	var east_south_start := 24.4
	sidewalk(Vector3((east_south_start + 93.0) * 0.5, 0.0, cross_z + 6.55), Vector3(93.0 - east_south_start, 0.24, 2.7))
	# End caps closing off the world boundaries
	sidewalk(Vector3(ns_cx, -S3_DROP, S3_ROAD_END + 1.2), Vector3(ns_w + 4.0, 0.30, 2.0))
	sidewalk(Vector3(ns_cx, 0.0, -76.0), Vector3(ns_w + 4.0, 0.30, 2.0))
	sidewalk(Vector3(-93.0, 0.0, cross_z), Vector3(2.0, 0.30, 10.4))
	sidewalk(Vector3(93.0, 0.0, cross_z), Vector3(2.0, 0.30, 10.4))
	# Main-road east crosswalk positioned INSIDE the channelizing island (just left of the merge)
	for i in range(7):
		var cz := (cross_z - 4.35) + i * 1.45
		stripe(Vector3(S3_CROSSWALK_X, 0.0, cz), Vector3(3.1, 0.026, 0.72), PAINT)
	draw_s3_signals()
	# Road signs (indirect cues only - do not spoil the crosswalk signal rule)
	s3_sign(Vector3(6.2, -S3_DROP, 32.5), "전용 우회전   →", 0.0)
	s3_sign(Vector3(14.5, s3_height_at(12.0), 12.0), "오르막 · 합류 주의", deg_to_rad(-22.0))
	s3_sign(Vector3(17.1, s3_height_at(1.2), 1.2), "가속차로 없음", deg_to_rad(-24.0))
	# Buildings, trees, lamps, skyline (kept well clear of sightlines to the crosswalk & traffic signals)
	for i in range(11):
		var x := -77.0 + i * 15.4
		if x < -14.0 or x > 18.0:
			shop(Vector3(x, 0.0, cross_z - 15.0), 0.0, i, 12.6, 7.2 + (i % 3) * 1.6)
		if x < -14.0 or x > 31.0:
			shop(Vector3(x, 0.0, cross_z + 14.5), PI, i + 3, 12.4, 6.8 + (i % 3) * 1.2)
		if i % 2 == 0 and (x < -14.0 or x > 26.0):
			tree(Vector3(x + 2.5, 0.0, cross_z - 6.7))
			lamp_post(Vector3(x + 2.0, 0.0, cross_z + 6.6))
	for i in range(4):
		var z := 2.0 + i * 14.5
		var sy := s3_height_at(z)
		shop(Vector3(-15.0, sy, z), PI * 0.5, i + 1, 12.4, 6.8 + (i % 3) * 1.3)
		if z >= 18.0:
			shop(Vector3(23.5, sy, z), -PI * 0.5, i + 4, 12.4, 6.6 + (i % 2) * 1.5)
	for i in range(13):
		var x := -110.0 + i * 18.0
		var h := 14.0 + ((i * 7) % 15)
		apartment(Vector3(x, h * 0.5, cross_z - 54.0 - (i % 3) * 5.0), Vector3(11.0 + i % 4, h, 13.0), Color(["#a3b6b8", "#c0b9ac", "#adbbbd"][i % 3]))
	draw_goal()
	set_s3_signals(&"left", false, false)

func s3_barricade(at: Vector3, width: float, wording: String) -> void:
	for side: float in [-1.0, 1.0]:
		Art.box(self, at + Vector3(side * (width * 0.42), 0.44, 0.0), Vector3(0.16, 0.88, 0.28), Color("#374d50"))
	Art.box(self, at + Vector3(0.0, 0.82, 0.0), Vector3(width, 0.54, 0.20), AMBER)
	Art.sign_text(self, wording, at + Vector3(0.0, 0.84, 0.115), 0.27, Color("#223437"))
	Art.solid(self, at + Vector3(0.0, 0.60, 0.0), Vector3(width, 1.25, 0.42))

func s3_sign(at: Vector3, wording: String, yaw: float) -> void:
	var holder := Node3D.new()
	holder.position = at
	holder.rotation.y = yaw
	add_child(holder)
	Art.box(holder, Vector3(0.0, 1.88, 0.0), Vector3(0.11, 3.76, 0.11), Color("#627b78"))
	Art.box(holder, Vector3(0.0, 3.35, 0.0), Vector3(2.85, 0.78, 0.12), Color("#226154"))
	Art.sign_text(holder, wording, Vector3(0.0, 3.36, 0.072), 0.30, PAINT)

func draw_s3_yield_mark(center: Vector2, yaw: float) -> void:
	var mark := Node3D.new()
	mark.position = Vector3(center.x, s3_height_at(center.y) + 0.028, center.y)
	mark.rotation.y = yaw
	mark.rotation.x = slope_pitch_at(mark.position, yaw)
	add_child(mark)
	# Dashed yield line right across the upper lip of the slip lane
	for ox: float in [-1.7, -0.85, 0.0, 0.85, 1.7]:
		Art.box(mark, Vector3(ox, 0.0, -S3_YIELD_OFFSET), Vector3(0.55, 0.022, 0.32), PAINT)
	# Inverted yield triangle
	Art.box(mark, Vector3(0.0, 0.0, 0.0), Vector3(1.9, 0.022, 0.14), PAINT)
	for side: float in [-1.0, 1.0]:
		var edge := Art.box(mark, Vector3(side * 0.46, 0.0, 1.15), Vector3(0.14, 0.022, 2.5), PAINT)
		edge.rotation.y = -side * atan2(0.92, 2.3)

func draw_s3_signals() -> void:
	s3_ped_red.clear()
	s3_ped_green.clear()
	s3_ns_lamps.clear()
	s3_ew_lamps.clear()
	s3_ped_wait_icons.clear()
	s3_ped_walk_icons.clear()
	# Primary visible indirect cue: tall pedestrian signal on the north-east edge of the main-road east crosswalk
	var ped_north := Node3D.new()
	ped_north.position = Vector3(S3_PED_POST_X, 0.0, cross_z - 5.95)
	ped_north.rotation.y = deg_to_rad(10.0)
	add_child(ped_north)
	Art.box(ped_north, Vector3(0.0, 1.7, 0.0), Vector3(0.18, 3.4, 0.18), Color("#425458"))
	Art.box(ped_north, Vector3(0.0, 2.86, 0.12), Vector3(1.32, 2.22, 0.36), Color("#1d2f33"))
	Art.box(ped_north, Vector3(0.0, 4.18, 0.12), Vector3(1.68, 0.40, 0.12), Color("#223a3f"))
	s3_ped_label = Art.sign_text(ped_north, "보행 신호", Vector3(0.0, 4.18, 0.19), 0.24, PAINT)
	# Upper red pedestrian lens + standing silhouette
	var red_box := Art.box(ped_north, Vector3(0.0, 3.35, 0.305), Vector3(0.95, 0.84, 0.06), Color("#4a2624"))
	s3_ped_red.append(red_box)
	for part: Array in [[Vector3(0.0, 3.58, 0.35), Vector3(0.18, 0.18, 0.02)], [Vector3(0.0, 3.33, 0.35), Vector3(0.25, 0.28, 0.02)], [Vector3(-0.08, 3.08, 0.35), Vector3(0.09, 0.23, 0.02)], [Vector3(0.08, 3.08, 0.35), Vector3(0.09, 0.23, 0.02)]]:
		s3_ped_wait_icons.append(Art.box(ped_north, part[0], part[1], Color("#2a1615")))
	# Lower green pedestrian lens + walking silhouette
	var green_box := Art.box(ped_north, Vector3(0.0, 2.37, 0.305), Vector3(0.95, 0.84, 0.06), Color("#1e3d35"))
	s3_ped_green.append(green_box)
	var walk_head := Art.box(ped_north, Vector3(0.02, 2.61, 0.35), Vector3(0.18, 0.18, 0.02), Color("#102620"))
	var walk_body := Art.box(ped_north, Vector3(0.0, 2.37, 0.35), Vector3(0.23, 0.27, 0.02), Color("#102620"))
	walk_body.rotation.z = -0.18
	var walk_l := Art.box(ped_north, Vector3(-0.11, 2.13, 0.35), Vector3(0.09, 0.26, 0.02), Color("#102620"))
	walk_l.rotation.z = -0.45
	var walk_r := Art.box(ped_north, Vector3(0.12, 2.13, 0.35), Vector3(0.09, 0.26, 0.02), Color("#102620"))
	walk_r.rotation.z = 0.45
	for icon: MeshInstance3D in [walk_head, walk_body, walk_l, walk_r]:
		s3_ped_walk_icons.append(icon)
	# North-south overhead traffic signal positioned in the clear left-glance sky (avoiding the top-right buttons)
	Art.box(self, Vector3(5.85, 2.35, cross_z - 5.95), Vector3(0.19, 4.7, 0.19), Color("#4c5d61"))
	Art.box(self, Vector3(1.9, 4.58, cross_z - 5.95), Vector3(8.1, 0.17, 0.17), Color("#4c5d61"))
	var ns_head := Node3D.new()
	ns_head.position = Vector3(-0.3, 4.18, cross_z - 5.88)
	ns_head.rotation.y = deg_to_rad(18.0)
	add_child(ns_head)
	Art.box(ns_head, Vector3.ZERO, Vector3(2.45, 0.80, 0.32), Color("#1f3337"))
	for i in range(3):
		s3_ns_lamps.append(Art.box(ns_head, Vector3(-0.74 + i * 0.74, 0.0, 0.175), Vector3(0.48, 0.48, 0.07), Color("#383838")))
	# East-west traffic signal on the north-east cantilever angled toward the west approach
	var ew_head := Node3D.new()
	ew_head.position = Vector3(5.6, 4.18, cross_z - 2.6)
	ew_head.rotation.y = deg_to_rad(-65.0)
	add_child(ew_head)
	Art.box(self, Vector3(5.85, 4.55, cross_z - 4.1), Vector3(0.15, 0.15, 3.8), Color("#4c5d61"))
	Art.box(ew_head, Vector3.ZERO, Vector3(1.80, 0.66, 0.28), Color("#1f3337"))
	for i in range(3):
		s3_ew_lamps.append(Art.box(ew_head, Vector3(-0.56 + i * 0.56, 0.0, 0.155), Vector3(0.36, 0.36, 0.06), Color("#383838")))

func set_s3_signals(phase: StringName, ped_blink_off: bool, ns_yellow: bool) -> void:
	var key := "%s:%s:%s" % [phase, ped_blink_off, ns_yellow]
	if key == s3_ped_state:
		return
	s3_ped_state = key
	var ped_green := phase == &"ped_green"
	signal_red = not ped_green
	var red_on := not ped_green
	var green_on := ped_green and not ped_blink_off
	for lamp in s3_ped_red:
		lamp.material_override = Art.emissive(Color("#ff4630"), 1.65) if red_on else Art.material(Color("#472624"))
	for icon in s3_ped_wait_icons:
		icon.material_override = Art.material(Color("#fff2e8")) if red_on else Art.material(Color("#2a1615"))
	for lamp in s3_ped_green:
		lamp.material_override = Art.emissive(Color("#2ef09c"), 1.75) if green_on else Art.material(Color("#1d3a33"))
	for icon in s3_ped_walk_icons:
		icon.material_override = Art.material(Color("#f2fff9")) if green_on else Art.material(Color("#102620"))
	if s3_ns_lamps.size() == 3:
		s3_ns_lamps[0].material_override = Art.emissive(Color("#ff4b33"), 1.4) if not ped_green else Art.material(Color("#4a2927"))
		s3_ns_lamps[1].material_override = Art.emissive(Color("#ffc845"), 1.4) if (ped_green and ns_yellow) else Art.material(Color("#4b3f23"))
		s3_ns_lamps[2].material_override = Art.emissive(Color("#38ed9c"), 1.4) if (ped_green and not ns_yellow) else Art.material(Color("#213d34"))
	if s3_ew_lamps.size() == 3:
		var ew_green := phase == &"through"
		s3_ew_lamps[0].material_override = Art.emissive(Color("#ff4b33"), 1.3) if not ew_green else Art.material(Color("#4a2927"))
		s3_ew_lamps[1].material_override = Art.material(Color("#4b3f23"))
		s3_ew_lamps[2].material_override = Art.emissive(Color("#38ed9c"), 1.3) if ew_green else Art.material(Color("#213d34"))

func build_stage4() -> void:
	cross_z = S4_SIGNAL_Z - 3.5
	start = Vector3(S4_LANE_X, 0.0, S4_START_Z)
	goal = Vector3(S4_LANE_X, 0.0, S4_GOAL_Z)
	s4_hazards.clear()
	s4_hazard_on = false
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#060b16")
	sky_mat.sky_horizon_color = Color("#162134")
	sky_mat.ground_horizon_color = Color("#0c111b")
	sky_mat.ground_bottom_color = Color("#06090f")
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#4a5c7a")
	env.ambient_light_energy = 0.25
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_exposure = 0.92
	var environment := WorldEnvironment.new()
	environment.environment = env
	add_child(environment)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-52.0, -28.0, 0.0)
	moon.light_color = Color("#92add6")
	moon.light_energy = 0.18
	moon.shadow_enabled = false
	add_child(moon)
	# Segment the road and walks into 18 m bands so every mesh stays well within
	# the Compatibility renderer's 8-light per-object limit (streetlights + headlights).
	var night_asphalt := Color("#2c343d")
	var night_walk := Color("#393e46")
	var night_ground := Color("#12161e")
	var pole_zs := [155.0, 137.0, 119.0, 101.0, 83.0, 65.0, 47.0, 29.0, 11.0, -7.0, -25.0, -43.0, -61.0]
	for band_z: float in pole_zs:
		Art.box(self, Vector3(0.0, -0.41, band_z), Vector3(130.0, 0.64, 18.08), night_ground)
		pave(Art.box(self, Vector3(0.0, -0.055, band_z), Vector3(S4_ROAD_HALF * 2.0, 0.10, 18.04), night_asphalt),night_asphalt,0)
		for side: float in [-1.0, 1.0]:
			Art.box(self, Vector3(side * (S4_ROAD_HALF + 2.8), 0.08, band_z), Vector3(5.6, 0.24, 18.04), night_walk)
	for side: float in [-1.0, 1.0]:
		Art.solid(self, Vector3(side * (S4_ROAD_HALF + 2.8), 0.08, 48.0), Vector3(5.6, 0.24, 248.0))
		Art.solid(self, Vector3(side * (S4_ROAD_HALF + 6.0), 3.0, 48.0), Vector3(1.2, 6.0, 248.0))
		Art.box(self, Vector3(side * (S4_ROAD_HALF + 16.0), 5.75, 48.0), Vector3(0.6, 11.5, 236.0), Color("#0d131d"))
	Art.solid(self, Vector3(0.0, 1.0, 166.0), Vector3(20.0, 2.0, 2.0))
	Art.solid(self, Vector3(0.0, 1.0, -64.0), Vector3(20.0, 2.0, 2.0))
	# Double yellow center lines, curb lines, and dashed lane dividers
	for cx: float in [-0.17, 0.17]:
		for band_z: float in pole_zs:
			if band_z > -40.0 or band_z < -46.0:
				stripe(Vector3(cx, 0.0, band_z), Vector3(0.11, 0.025, 18.0), Color("#cf9e3d"))
	for side: float in [-1.0, 1.0]:
		for band_z: float in pole_zs:
			stripe(Vector3(side * (S4_ROAD_HALF - 0.22), 0.0, band_z), Vector3(0.11, 0.025, 18.0), Color("#b4b6ad"))
		var dz := -28.0
		var divider_x:=side*S4_DIVIDER_X
		lane_dividers.append(RoadSpan.new(Vector2(divider_x,158),Vector2(divider_x,dz-1.65)))
		while dz <= 158.0:
			stripe(Vector3(divider_x, 0.0, dz), Vector3(0.12, 0.025, 3.3), Color("#b9bbb2"))
			dz += 7.2
	for az: float in [118.0, 84.0, 44.0, 6.0, -24.0]:
		arrow(Vector3(S4_LANE_X, 0.0, az), 0.0)
	# Center black-and-yellow pedestrian guard fence with narrow breaks strictly at S4_GAPS
	var fence_segments := [[160.0, 56.85], [55.15, 38.85], [37.15, 20.85], [19.15, 2.85], [1.15, -15.15], [-16.85, -31.5]]
	for seg: Array in fence_segments:
		s4_center_fence(seg[0], seg[1])
	# Streetlights placed mid-way between crossing gaps so every jaywalk gap sits in a darker dip
	for i in range(pole_zs.size() - 1):
		var pz: float = pole_zs[i]
		s4_street_lamp(pz, i % 2 == 0)
		var light := OmniLight3D.new()
		light.position = Vector3(0.25 if i % 2 == 0 else -0.25, 5.55, pz)
		light.light_color = Color("#ffbd72")
		light.light_energy = 2.95 if pz != 65.0 and pz != 47.0 else 2.15
		light.omni_range = 13.6
		light.omni_attenuation = 1.65
		light.shadow_enabled = false
		add_child(light)
	# Trimmed tall Korean avenue street trees and right-side utility poles
	for side: float in [-1.0, 1.0]:
		var tz := 130.0
		while tz >= -50.0:
			if side > 0.0 or tz < 89.0 or tz > 119.0:
				s4_tree(Vector3(side * (S4_ROAD_HALF + 1.15), 0.16, tz))
			tz -= 15.5
	var uz := 124.0
	while uz >= -20.0:
		Art.box(self, Vector3(S4_ROAD_HALF + 0.72, 4.4, uz), Vector3(0.24, 8.8, 0.24), Color("#30363e"))
		for band_i in range(3):
			Art.box(self, Vector3(S4_ROAD_HALF + 0.72, 1.05 + band_i * 0.34, uz), Vector3(0.27, 0.16, 0.27), Color("#d7aa38") if band_i % 2 == 0 else Color("#181c22"))
		uz -= 34.0
	# Rightmost lane illegal parking wall: blue city bus before first gap, tall SUVs/vans before remaining gaps
	var lead_colors := [Color("#2a323c"), Color("#4b525a"), Color("#1e252e"), Color("#3e3a38"), Color("#2c3c49"), Color("#565b62"), Color("#232931"), Color("#3b444d"), Color("#2d3138")]
	var lead_zs := [124.2, 117.8, 111.4, 105.0, 98.6, 92.2, 85.9, 79.6, 73.2]
	for i in range(lead_zs.size()):
		s4_parked_vehicle(lead_zs[i], lead_colors[i], i % 2 == 1, i == 3 or i == 7)
	s4_parked_bus(62.0)
	var gap_colors := [
		[Color("#1f2731"), Color("#464d56"), Color("#2d3640")],
		[Color("#2c3038"), Color("#243341"), Color("#4e545c")],
		[Color("#20262e"), Color("#3d3a36"), Color("#293744")],
		[Color("#1c232c"), Color("#4a5159"), Color("#2f353d")],
	]
	for gi in range(4):
		var gz: float = S4_GAPS[gi + 1]
		var cols: Array = gap_colors[gi]
		s4_parked_vehicle(gz + 3.55, cols[0], true, gi % 2 == 1)
		s4_parked_vehicle(gz + 9.15, cols[1], gi % 2 == 0, false)
		s4_parked_vehicle(gz + 14.65, cols[2], false, gi == 0)
	s4_parked_vehicle(-19.45, Color("#2b333c"), false, false)
	s4_parked_vehicle(-25.25, Color("#3f464e"), true, true)
	# Distant roadside warning sign, left gas station + glass office landmark, and urban night shops
	s4_gas_station(104.0)
	var left_shops := [
		[129.0, 14.0, 9.2, "자동차 정비", Color("#1e2a3a"), Color("#4a80b8")],
		[84.0, 15.0, 13.8, "대현 타워", Color("#162942"), Color("#3d7fc2")],
		[66.0, 14.5, 8.6, "동네 마트", Color("#282932"), Color("#c96d3a")],
		[48.5, 14.0, 10.4, "한빛 의원", Color("#252d36"), Color("#3e9c8c")],
		[31.0, 14.5, 7.8, "모퉁이 커피", Color("#2b2626"), Color("#c48b4b")],
		[13.5, 14.5, 9.8, "서림 문구", Color("#222a33"), Color("#4d7ca8")],
		[-4.5, 15.0, 11.2, "야간 약국", Color("#232d2d"), Color("#39ad7f")],
		[-23.0, 15.0, 9.0, "필름 사진", Color("#2a2830"), Color("#b86b52")],
	]
	for item: Array in left_shops:
		s4_night_building(Vector3(-(S4_ROAD_HALF + 10.6), 0.0, item[0]), PI * 0.5, item[1], item[2], item[3], item[4], item[5])
	var right_shops := [
		[127.0, 14.5, 8.8, "대현 식당", Color("#3a2422"), Color("#cf7e3b")],
		[109.0, 14.5, 10.8, "24시 편의점", Color("#222b35"), Color("#3aa382")],
		[91.0, 15.0, 9.2, "세탁 명가", Color("#272c34"), Color("#4c82b5")],
		[73.0, 14.5, 8.0, "대박 국밥", Color("#392723"), Color("#d4733f")],
		[55.0, 14.5, 11.5, "다온 치과", Color("#222b36"), Color("#4a8ec2")],
		[37.0, 14.5, 8.4, "야식 분식", Color("#342624"), Color("#cf8a3c")],
		[19.0, 15.0, 10.2, "열린 마트", Color("#232b30"), Color("#42a179")],
		[1.0, 14.5, 9.0, "미소 베이커리", Color("#312926"), Color("#c99453")],
		[-17.0, 15.0, 11.8, "우리 정형", Color("#202a36"), Color("#4d86ba")],
	]
	for item: Array in right_shops:
		s4_night_building(Vector3(S4_ROAD_HALF + 10.6, 0.0, item[0]), -PI * 0.5, item[1], item[2], item[3], item[4], item[5])
	# Far apartment towers closing the northern horizon
	for tower: Array in [[-18.0, 26.0, 11.0], [-5.5, 31.0, 10.5], [7.5, 28.5, 11.0], [20.5, 24.0, 10.0]]:
		var tx: float = tower[0]
		var th: float = tower[1]
		var tw: float = tower[2]
		Art.box(self, Vector3(tx, th * 0.5, -86.0), Vector3(tw, th, 9.0), Color("#111826"))
		for fy in range(4):
			for fx in range(3):
				if (fy + fx + int(absf(tx))) % 2 == 0:
					var lit := Art.box(self, Vector3(tx + (fx - 1) * 2.8, 6.0 + fy * 4.8, -81.4), Vector3(1.15, 0.82, 0.08), Color.WHITE)
					lit.material_override = Art.emissive(Color("#f3cf88"), 0.85)
	s4_draw_signal()
	s4_draw_goal()
	set_s4_hazards(false)

func s4_center_fence(z_start: float, z_end: float) -> void:
	var length := z_start - z_end
	var mid := (z_start + z_end) * 0.5
	Art.solid(self, Vector3(0.0, 0.55, mid), Vector3(0.28, 1.10, length))
	for ry: float in [0.46, 0.88]:
		Art.box(self, Vector3(0.0, ry, mid), Vector3(0.07, 0.065, length), Color("#1b2128"))
	var z := z_start - 0.25
	while z >= z_end + 0.15:
		Art.box(self, Vector3(0.0, 0.50, z), Vector3(0.11, 0.98, 0.11), Color("#181e25"))
		var ref_band := Art.box(self, Vector3(0.0, 0.72, z), Vector3(0.13, 0.18, 0.13), Color.WHITE)
		ref_band.material_override = Art.emissive(Color("#dfb13b"), 0.55)
		z -= 1.85

func s4_street_lamp(z: float, double_arm: bool) -> void:
	for side: float in ([-1.0, 1.0] if double_arm else [1.0]):
		var px := side * (S4_ROAD_HALF + 0.55)
		Art.box(self, Vector3(px, 3.0, z), Vector3(0.14, 6.0, 0.14), Color("#2d3640"))
		Art.box(self, Vector3(px - side * 1.05, 5.92, z), Vector3(2.2, 0.14, 0.14), Color("#2d3640"))
		var head := Art.box(self, Vector3(px - side * 2.0, 5.83, z), Vector3(0.76, 0.12, 0.34), Color.WHITE)
		head.material_override = Art.emissive(Color("#ffd194"), 1.65)

func s4_tree(at: Vector3) -> void:
	Art.box(self, at + Vector3.UP * 1.95, Vector3(0.28, 3.9, 0.28), Color("#2d2620"))
	var crown := SphereMesh.new()
	crown.radial_segments = 7
	crown.rings = 3
	var mesh := MeshInstance3D.new()
	mesh.mesh = crown
	mesh.position = at + Vector3.UP * 4.75
	mesh.scale = Vector3(2.5, 3.6, 2.3)
	mesh.material_override = Art.material(Color("#1a2b20"))
	add_child(mesh)

func s4_parked_vehicle(z: float, paint: Color, tall_suv: bool, with_hazard: bool) -> void:
	var holder := Node3D.new()
	holder.position = Vector3(S4_PARK_X, 0.0, z)
	add_child(holder)
	if tall_suv:
		Art.utility_body(holder,paint,4.72)
		for side: float in [-1.0, 1.0]:
			for wz: float in [-1.45, 1.45]:
				Art.wheel(holder, Vector3(side * 0.90, 0.38, wz), 0.38, 0.21, Color("#14191f"))
			var tail := Art.box(holder, Vector3(side * 0.68, 0.86, 2.38), Vector3(0.36, 0.15, 0.06), Color("#5c1e1e"))
			tail.material_override = Art.emissive(Color("#8c2724"), 0.55)
			if with_hazard:
				s4_hazards.append(Art.box(holder, Vector3(side * 0.82, 0.86, 2.39), Vector3(0.16, 0.15, 0.07), Color("#543d14")))
				s4_hazards.append(Art.box(holder, Vector3(side * 0.82, 0.82, -2.38), Vector3(0.16, 0.14, 0.07), Color("#543d14")))
		Art.solid(self, Vector3(S4_PARK_X, 1.0, z), Vector3(1.94, 2.0, 4.74))
	else:
		Art.car(holder, paint)
		if with_hazard:
			for side: float in [-1.0, 1.0]:
				s4_hazards.append(Art.box(holder, Vector3(side * 0.763, 0.75, 2.082), Vector3(0.121, 0.051, 0.028), Color("#543d14")))
				s4_hazards.append(Art.box(holder, Vector3(side * 0.763, 0.75, -2.081), Vector3(0.121, 0.051, 0.028), Color("#543d14")))
		Art.solid(self, Vector3(S4_PARK_X, 0.78, z), Vector3(1.90, 1.56, 4.24))

func s4_parked_bus(z: float) -> void:
	var bx := S4_PARK_X + 0.13
	var bus := Node3D.new()
	bus.position = Vector3(bx, 0.0, z)
	add_child(bus)
	var body_blue := Color("#1f4d8c")
	Art.box(bus, Vector3(0.0, 1.52, 0.0), Vector3(2.24, 2.52, 9.75), body_blue)
	Art.box(bus, Vector3(0.0, 2.84, 0.0), Vector3(2.14, 0.20, 9.35), Color("#5d6c7d"))
	Art.box(bus, Vector3(0.0, 3.04, -0.4), Vector3(1.45, 0.24, 3.4), Color("#4c5866"))
	var glass := Art.box(bus, Vector3(0.0, 1.94, -0.05), Vector3(2.28, 0.92, 8.75), Color.WHITE)
	glass.material_override = Art.emissive(Color("#475c70"), 0.32)
	bus_trim(bus,true)
	var badge := Art.sign_text(bus, "306", Vector3(0.0, 2.18, 4.90), 0.34, Color("#7ef0d6"))
	badge.modulate = Color("#7ef0d6")
	for side: float in [-1.0, 1.0]:
		for wz: float in [-3.1, 2.9]:
			Art.wheel(bus, Vector3(side * 1.04, 0.44, wz), 0.44, 0.25, Color("#13181e"))
		var tail := Art.box(bus, Vector3(side * 0.78, 0.84, 4.90), Vector3(0.42, 0.18, 0.06), Color.WHITE)
		tail.material_override = Art.emissive(Color("#c93028"), 1.05)
		var top_mark := Art.box(bus, Vector3(side * 0.88, 2.66, 4.90), Vector3(0.20, 0.11, 0.06), Color.WHITE)
		top_mark.material_override = Art.emissive(Color("#e33b2e"), 1.1)
		s4_hazards.append(Art.box(bus, Vector3(side * 0.96, 0.84, 4.91), Vector3(0.20, 0.18, 0.07), Color("#543d14")))
		s4_hazards.append(Art.box(bus, Vector3(side * 0.96, 0.84, -4.90), Vector3(0.20, 0.18, 0.07), Color("#543d14")))
	Art.solid(self, Vector3(bx, 1.45, z), Vector3(2.26, 2.90, 9.78))

func s4_gas_station(z: float) -> void:
	var gx := -(S4_ROAD_HALF + 9.2)
	var deck := Art.box(self, Vector3(gx, 0.12, z), Vector3(13.0, 0.22, 24.0), Color("#2b323b"))
	deck.material_override = Art.material(Color("#2b323b"))
	Art.box(self, Vector3(gx, 5.1, z), Vector3(11.4, 0.92, 22.0), Color("#d7d9dc"))
	var band_o := Art.box(self, Vector3(gx + 5.74, 5.28, z), Vector3(0.10, 0.34, 22.05), Color.WHITE)
	band_o.material_override = Art.emissive(Color("#f07829"), 1.55)
	var band_r := Art.box(self, Vector3(gx + 5.74, 4.88, z), Vector3(0.10, 0.30, 22.05), Color.WHITE)
	band_r.material_override = Art.emissive(Color("#d93232"), 1.45)
	var soffit := Art.box(self, Vector3(gx + 0.4, 4.62, z), Vector3(10.2, 0.06, 20.6), Color.WHITE)
	soffit.material_override = Art.emissive(Color("#eef2f8"), 0.92)
	for pz: float in [z - 6.8, z, z + 6.8]:
		Art.box(self, Vector3(gx + 2.8, 2.38, pz), Vector3(0.46, 4.5, 0.46), Color("#cfd4da"))
		Art.box(self, Vector3(gx + 0.6, 1.05, pz), Vector3(0.75, 1.75, 1.05), Color("#c24136"))
	var pylon := Art.box(self, Vector3(-(S4_ROAD_HALF + 2.6), 3.3, z - 10.6), Vector3(1.5, 6.2, 0.42), Color("#262f3b"))
	pylon.material_override = Art.material(Color("#262f3b"))
	var badge := Art.box(self, Vector3(-(S4_ROAD_HALF + 2.6), 4.6, z - 10.37), Vector3(1.32, 1.65, 0.06), Color.WHITE)
	badge.material_override = Art.emissive(Color("#e85a2a"), 1.25)
	Art.sign_text(self, "셀프\n주유소", Vector3(-(S4_ROAD_HALF + 2.6), 4.62, z - 10.30), 0.30, Color("#fff7eb"))

func s4_night_building(at: Vector3, yaw: float, width: float, height: float, shop_title: String, wall_tint: Color, sign_tint: Color) -> void:
	var node := Node3D.new()
	node.position = at
	node.rotation.y = yaw
	add_child(node)
	Art.box(node, Vector3(0.0, height * 0.5, 0.0), Vector3(width, height, 10.2), wall_tint)
	var board := Art.box(node, Vector3(0.0, 3.2, 5.16), Vector3(width - 2.6, 0.92, 0.18), Color.WHITE)
	board.material_override = Art.emissive(sign_tint, 0.68)
	Art.sign_text(node, shop_title, Vector3(0.0, 3.22, 5.29), 0.46, Color("#fff9ee"))
	for i in range(3):
		var wx := (i - 1.0) * (width * 0.27)
		var shop_win := Art.box(node, Vector3(wx, 1.45, 5.14), Vector3(width * 0.20, 1.95, 0.06), Color.WHITE)
		shop_win.material_override = Art.emissive(Color("#d9b982"), 0.34 if i != 1 else 0.52)
		if height >= 9.0:
			var upper := Art.box(node, Vector3(wx, height - 2.5, 5.14), Vector3(width * 0.17, 1.35, 0.06), Color("#182330"))
			if (i + int(absf(at.z))) % 3 == 0:
				upper.material_override = Art.emissive(Color("#c4d6ea"), 0.36)

func s4_draw_signal() -> void:
	var gz := S4_SIGNAL_Z
	Art.box(self, Vector3(S4_ROAD_HALF + 0.45, 2.95, gz), Vector3(0.20, 5.9, 0.20), Color("#2f3942"))
	Art.box(self, Vector3(S4_ROAD_HALF * 0.42, 5.75, gz), Vector3(S4_ROAD_HALF + 1.4, 0.18, 0.18), Color("#2f3942"))
	var head := Art.box(self, Vector3(S4_LANE_X, 5.38, gz + 0.10), Vector3(2.40, 0.72, 0.28), Color("#151c22"))
	head.material_override = Art.material(Color("#151c22"))
	var off_r := Art.box(self, Vector3(S4_LANE_X - 0.72, 5.38, gz + 0.26), Vector3(0.44, 0.44, 0.06), Color("#3d1f1e"))
	off_r.material_override = Art.material(Color("#3d1f1e"))
	var off_y := Art.box(self, Vector3(S4_LANE_X, 5.38, gz + 0.26), Vector3(0.44, 0.44, 0.06), Color("#3f351c"))
	off_y.material_override = Art.material(Color("#3f351c"))
	var on_g := Art.box(self, Vector3(S4_LANE_X + 0.72, 5.38, gz + 0.26), Vector3(0.46, 0.46, 0.06), Color.WHITE)
	on_g.material_override = Art.emissive(Color("#2df09c"), 2.1)
	# Distant formal crosswalk right under the traffic signal (far beyond the jaywalking zone)
	for i in range(6):
		var wx := -5.8 + i * 2.32
		stripe(Vector3(wx, 0.0, gz - 3.2), Vector3(0.95, 0.024, 3.2), Color("#a8aba4"))
	stripe(Vector3(3.6, 0.0, gz - 0.8), Vector3(6.2, 0.025, 0.34), Color("#c2c4bc"))

func s4_draw_goal() -> void:
	var mat := Art.emissive(GOAL, 0.95)
	for side: float in [-1.0, 1.0]:
		stripe(goal + Vector3(side * 1.72, 0.0, 0.0), Vector3(0.18, 0.028, 10.0), GOAL).material_override = mat
		stripe(goal + Vector3(0.0, 0.0, side * 4.94), Vector3(3.6, 0.028, 0.18), GOAL).material_override = mat
	for cz: float in [-2.2, 0.0, 2.2]:
		for side: float in [-1.0, 1.0]:
			var chev := stripe(goal + Vector3(side * 0.38, 0.0, cz), Vector3(0.16, 0.026, 1.05), GOAL)
			chev.rotation.y = side * 0.70
			chev.material_override = mat
	road_sign(goal + Vector3(S4_ROAD_HALF - S4_LANE_X + 0.95, 0.0, 0.0), "도착 구역")

func set_s4_hazards(on: bool) -> void:
	if on == s4_hazard_on and not s4_hazards.is_empty():
		return
	s4_hazard_on = on
	var mat := Art.emissive(Color("#ffab2e"), 1.75) if on else Art.material(Color("#543d14"))
	for lamp in s4_hazards:
		lamp.material_override = mat

func build_stage5() -> void:
	cross_z = S5_CROSS_Z
	start = Vector3(S5_LANE_X, 0.0, S5_START_Z)
	goal = Vector3(S5_LANE_X, 0.0, S5_GOAL_Z)
	s5_bus_hazards.clear()
	s5_hazard_on = false
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#4d8fd6")
	sky_mat.sky_horizon_color = Color("#dbeaf7")
	sky_mat.ground_horizon_color = Color("#d8e3e8")
	sky_mat.ground_bottom_color = Color("#8f9d95")
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#eef4fb")
	env.ambient_light_energy = 0.52
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_exposure = 0.86
	var environment := WorldEnvironment.new()
	environment.environment = env
	add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38.0, -52.0, 0.0)
	sun.light_color = Color("#fff0cf")
	sun.light_energy = 0.33
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 175.0
	add_child(sun)
	# Crisp daytime ground, 2-lane neighborhood asphalt, and raised sidewalks with flush walkway cutouts at crossings
	Art.box(self, Vector3(0.0, -0.41, 48.0), Vector3(240.0, 0.64, 280.0), Color("#9ea692"))
	road(Vector3(0.0, -0.055, 50.0), Vector3(S5_ROAD_HALF * 2.0, 0.10, 224.0))
	var walk_segments := [[152.0, S5_CROSS_Z + 2.8], [S5_CROSS_Z - 2.8, -42.0]]
	for side: float in [-1.0, 1.0]:
		var wx := side * (S5_ROAD_HALF + 2.4)
		for seg: Array in walk_segments:
			var z0: float = seg[0]
			var z1: float = seg[1]
			sidewalk(Vector3(wx, 0.0, (z0 + z1) * 0.5), Vector3(4.8, 0.24, z0 - z1))
		Art.box(self, Vector3(side * (S5_ROAD_HALF + 4.8), -0.01, S5_CROSS_Z), Vector3(9.6, 0.08, 5.6), Color("#b9b4a6"))
		Art.solid(self, Vector3(side * (S5_ROAD_HALF + 0.55), 0.10, 52.0), Vector3(1.1, 0.28, 204.0))
		Art.solid(self, Vector3(side * (S5_ROAD_HALF + 5.2), 3.0, 52.0), Vector3(1.2, 6.0, 204.0))
	Art.solid(self, Vector3(0.0, 1.0, 152.0), Vector3(18.0, 2.0, 2.0))
	Art.solid(self, Vector3(0.0, 1.0, -42.0), Vector3(18.0, 2.0, 2.0))
	# Reddish school-zone anti-skid paving highlighting the intro strip and the single focal crosswalk
	var zone_red := Color("#9b5850")
	for band: Array in [[S5_DECOR_CW_Z, 9.2], [S5_CROSS_Z + 4.0, 24.0]]:
		var pad := Art.box(self, Vector3(0.0, 0.008, band[0]), Vector3(S5_ROAD_HALF * 2.0 - 0.55, 0.016, band[1]), zone_red)
		pave(pad,zone_red,0)
	# Yellow dashed center line and crisp edge stripes
	var cz := -36.0
	var end_z := 146.0
	lane_dividers.append(RoadSpan.new(Vector2(0,end_z),Vector2(0,cz)))
	while cz <= end_z:
		var in_cw := absf(cz - S5_DECOR_CW_Z) < 2.6 or absf(cz - S5_CROSS_Z) < 2.9 or absf(cz - S5_GOAL_Z) < 5.6
		if not in_cw:
			stripe(Vector3(0.0, 0.0, cz), Vector3(0.14, 0.025, 3.2), Color("#ebb840"))
		cz += 6.2
	for side: float in [-1.0, 1.0]:
		stripe(Vector3(side * (S5_ROAD_HALF - 0.18), 0.0, 52.0), Vector3(0.12, 0.025, 200.0), PAINT)
	# Yellow school-zone crosswalks (intro crossing + single main crossing shared by lead pack and straggler)
	s5_crosswalk(S5_DECOR_CW_Z, Color("#efc03c"), 3.2)
	s5_crosswalk(S5_CROSS_Z, Color("#f2c238"), 3.8)
	# Ground "천천히" school-zone legends matching the neighborhood road
	for sz: float in [96.6, 51.0, 14.5]:
		s5_ground_word(Vector3(S5_LANE_X, 0.026, sz), "천천히")
	s5_zone_sign(Vector3(S5_ROAD_HALF + 0.72, 0.16, 82.5), "어린이\n보호구역")
	s5_zone_sign(Vector3(S5_ROAD_HALF + 0.72, 0.16, 48.0), "30\n천천히")
	# Right-shoulder parked vehicles: intro row, yellow kids' academy bus, blue 1-ton cargo truck,
	# and the tall grey SUV hugging the upstream blind edge of the shared crosswalk
	var right_intro := [
		[118.0, Color("#cfd4d8"), false, 0.0],
		[111.2, Color("#4a5560"), true, 0.0],
		[100.2, Color("#d9d6cc"), false, 0.0],
		[80.8, Color("#c7ccd0"), false, 0.0],
		[73.2, Color("#3e4a54"), true, 0.0],
	]
	for spec: Array in right_intro:
		s5_parked_car(S5_PARK_X, spec[0], spec[1], spec[2], spec[3])
	s5_school_bus(S5_PARK_X - 0.08, S5_BUS_Z)
	s5_parked_car(S5_PARK_X, 51.8, Color("#5d666e"), false, 0.0)
	s5_cargo_truck(S5_PARK_X - 0.04, 44.2)
	s5_parked_car(S5_SUV_X, S5_SUV_Z, Color("#6a737b"), true, 0.0)
	# Beyond the crosswalk on the right curb (keeps the mint goal box completely legible)
	s5_parked_car(S5_PARK_X, 26.8, Color("#c8ced2"), false, 0.0)
	s5_parked_car(S5_PARK_X, 19.6, Color("#4e5964"), false, 0.0)
	s5_parked_car(S5_PARK_X, 11.8, Color("#b6bcc2"), true, 0.0)
	s5_parked_car(S5_PARK_X, 4.2, Color("#3f4852"), false, 0.0)
	s5_parked_car(S5_PARK_X, -21.5, Color("#56606a"), false, 0.0)
	# Left-shoulder continuous neighborhood parking (gap aligned strictly with the shared pedestrian walkway)
	var left_specs := [
		[118.5, Color("#dde0e2"), false],
		[111.6, Color("#48525c"), true],
		[100.8, Color("#c9ced3"), false],
		[82.0, Color("#e0e2e4"), false],
		[75.0, Color("#56606b"), false],
		[67.5, Color("#e6e7e4"), true],
		[60.2, Color("#3e4752"), false],
		[53.0, Color("#ced3d8"), false],
		[45.8, Color("#e2e4e6"), true],
		[38.8, Color("#58616c"), false],
		[27.6, Color("#cfd4d9"), false],
		[20.6, Color("#e4e6e8"), true],
		[13.4, Color("#4c5660"), false],
		[6.0, Color("#e0e3e5"), false],
		[-1.4, Color("#5b6570"), false],
		[-9.5, Color("#e7e8e5"), true],
		[-18.0, Color("#46505b"), false],
	]
	for spec: Array in left_specs:
		s5_parked_car(-S5_PARK_X, spec[0], spec[1], spec[2], PI)
	# Lush sunlit street trees framing both curbs (kept clear of the shared crosswalk walkway)
	for side: float in [-1.0, 1.0]:
		var tx := side * (S5_ROAD_HALF + 1.45)
		var tz := 118.0
		while tz >= -32.0:
			if absf(tz - S5_CROSS_Z) > 4.4:
				s5_tree(Vector3(tx, 0.16, tz), int(absf(tz) + (3.0 if side > 0.0 else 0.0)))
			tz -= 10.2
	# Low apartment complex perimeter walls & bright high-rise apartment slabs flanking the corridor
	for side: float in [-1.0, 1.0]:
		var wall_x := side * (S5_ROAD_HALF + 5.0)
		for seg: Array in [[132.0, S5_CROSS_Z + 3.4], [S5_CROSS_Z - 3.4, -36.0]]:
			var mid: float = (seg[0] + seg[1]) * 0.5
			var seg_len: float = seg[0] - seg[1]
			Art.box(self, Vector3(wall_x, 0.72, mid), Vector3(0.32, 1.18, seg_len), Color("#d4cfc2"))
			Art.box(self, Vector3(wall_x - side * 0.45, 0.56, mid), Vector3(0.65, 0.76, seg_len), Color("#466c3e"))
	for apt: Array in [
		[-(S5_ROAD_HALF + 15.5), 96.0, 14.0, 26.0, Color("#e4e1d8"), Color("#c4a886")],
		[-(S5_ROAD_HALF + 16.5), 62.0, 14.5, 30.0, Color("#dde2e6"), Color("#8ba4b8")],
		[-(S5_ROAD_HALF + 15.5), 27.0, 14.0, 28.0, Color("#e6e2d7"), Color("#bfa382")],
		[-(S5_ROAD_HALF + 16.0), -14.0, 14.5, 29.0, Color("#dfe4e8"), Color("#88a0b4")],
		[(S5_ROAD_HALF + 15.5), 102.0, 14.0, 24.0, Color("#e5dfd2"), Color("#c5a17e")],
		[(S5_ROAD_HALF + 15.5), 66.0, 13.5, 27.0, Color("#dfe4e7"), Color("#8da6b8")],
		[(S5_ROAD_HALF + 15.5), 29.0, 14.0, 25.0, Color("#e7e2d6"), Color("#c29f7c")],
		[(S5_ROAD_HALF + 15.5), -12.0, 14.5, 28.0, Color("#dde2e6"), Color("#879fb2")],
	]:
		s5_apartment(Vector3(apt[0], 0.0, apt[1]), apt[2], apt[3], apt[4], apt[5])
	# Iconic distant white water tower & horizon apartments on the sunny skyline
	var wt := Node3D.new()
	wt.position = Vector3(-9.5, 0.0, -76.0)
	add_child(wt)
	var stem := CylinderMesh.new()
	stem.top_radius = 1.05
	stem.bottom_radius = 1.35
	stem.height = 24.0
	var stem_m := MeshInstance3D.new()
	stem_m.mesh = stem
	stem_m.position.y = 12.0
	stem_m.material_override = Art.material(Color("#e3e9ed"))
	wt.add_child(stem_m)
	var tank := CylinderMesh.new()
	tank.top_radius = 4.6
	tank.bottom_radius = 2.6
	tank.height = 4.2
	var tank_m := MeshInstance3D.new()
	tank_m.mesh = tank
	tank_m.position.y = 25.6
	tank_m.material_override = Art.material(Color("#edf2f5"))
	wt.add_child(tank_m)
	for far_apt: Array in [[9.5, 36.0, 13.0, Color("#e2e7ec")], [24.0, 32.0, 12.5, Color("#e6e3da")], [-25.0, 30.0, 13.0, Color("#dde4ea")]]:
		s5_apartment(Vector3(far_apt[0], 0.0, -90.0), far_apt[2], far_apt[1], far_apt[3], Color("#9ab0c2"))
	s5_draw_goal()
	set_s5_hazards(false)

func s5_crosswalk(z: float, tint: Color, depth: float) -> void:
	for i in range(6):
		var wx := -4.75 + i * 1.90
		var bar := Art.box(self, Vector3(wx, 0.022, z), Vector3(0.88, 0.020, depth), tint)
		bar.material_override = Art.material(tint)

func s5_ground_word(at: Vector3, wording: String) -> void:
	var txt := Label3D.new()
	txt.font = Art.typeface
	txt.text = wording
	txt.font_size = 96
	txt.pixel_size = 0.0115
	txt.outline_size = 0
	txt.modulate = Color("#f4f2e8")
	txt.position = at
	txt.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	add_child(txt)

func s5_zone_sign(at: Vector3, wording: String) -> void:
	Art.box(self, at + Vector3(0.0, 1.72, 0.0), Vector3(0.11, 3.44, 0.11), Color("#627178"))
	Art.box(self, at + Vector3(0.0, 3.05, 0.0), Vector3(1.28, 1.28, 0.10), Color("#f2be35"))
	Art.box(self, at + Vector3(0.0, 3.05, 0.055), Vector3(1.12, 1.12, 0.03), Color("#c93b32"))
	Art.box(self, at + Vector3(0.0, 3.05, 0.075), Vector3(0.96, 0.96, 0.025), Color("#f8f3e2"))
	Art.sign_text(self, wording, at + Vector3(0.0, 3.06, 0.10), 0.25, Color("#202d32"))

func s5_parked_car(x: float, z: float, paint: Color, tall_suv: bool, yaw: float) -> void:
	var holder := Node3D.new()
	holder.position = Vector3(x, 0.0, z)
	holder.rotation.y = yaw
	add_child(holder)
	if tall_suv:
		Art.utility_body(holder,paint,4.56)
		for side: float in [-1.0, 1.0]:
			for wz: float in [-1.38, 1.38]:
				Art.wheel(holder, Vector3(side * 0.90, 0.38, wz), 0.38, 0.21, Color("#20282f"))
			Art.box(holder, Vector3(side * 0.67, 0.86, 2.29), Vector3(0.38, 0.15, 0.05), Color("#9d312d"))
			Art.box(holder, Vector3(side * 0.65, 0.82, -2.29), Vector3(0.38, 0.14, 0.05), Color("#f4eccf"))
		Art.solid(self, Vector3(x, 1.0, z), Vector3(1.94, 2.0, 4.58))
	else:
		Art.car(holder, paint)
		Art.solid(self, Vector3(x, 0.78, z), Vector3(1.90, 1.56, 4.20))

func s5_school_bus(x: float, z: float) -> void:
	var bus := Node3D.new()
	bus.position = Vector3(x, 0.0, z)
	add_child(bus)
	var body_y := Color("#e9b427")
	Art.box(bus, Vector3(0.0, 1.38, 0.0), Vector3(2.14, 2.26, 7.35), body_y)
	Art.box(bus, Vector3(0.0, 2.58, 0.0), Vector3(2.02, 0.18, 6.95), Color("#f2c84b"))
	Art.box(bus, Vector3(0.0, 1.10, 0.0), Vector3(2.18, 0.16, 7.40), Color("#263038"))
	Art.box(bus, Vector3(0.0, 1.78, -0.05), Vector3(2.18, 0.80, 6.45), Color("#2b3e4d"))
	bus_trim(bus,false)
	Art.sign_text(bus, "어린이 보호", Vector3(0.0, 2.34, 3.70), 0.24, Color("#1f2a30"))
	for side: float in [-1.0, 1.0]:
		for wz: float in [-2.25, 2.25]:
			Art.wheel(bus, Vector3(side * 1.00, 0.42, wz), 0.42, 0.23, Color("#1e252c"))
		Art.box(bus, Vector3(side * 0.72, 0.76, 3.69), Vector3(0.38, 0.16, 0.05), Color("#b7342b"))
		s5_bus_hazards.append(Art.box(bus, Vector3(side * 0.86, 2.36, 3.69), Vector3(0.22, 0.14, 0.06), Color("#6e4e16")))
		s5_bus_hazards.append(Art.box(bus, Vector3(side * 0.90, 0.76, 3.70), Vector3(0.18, 0.16, 0.06), Color("#6e4e16")))
	Art.solid(self, Vector3(x, 1.35, z), Vector3(2.16, 2.70, 7.38))

func s5_cargo_truck(x: float, z: float) -> void:
	var truck := Node3D.new()
	truck.position = Vector3(x, 0.0, z)
	add_child(truck)
	var cab_blue := Color("#2f6096")
	Art.box(truck, Vector3(0.0, 1.18, -1.55), Vector3(1.88, 1.66, 1.82), cab_blue)
	Art.box(truck, Vector3(0.0, 1.52, -1.85), Vector3(1.90, 0.66, 1.24), Color("#2c4152"))
	Art.box(truck, Vector3(0.0, 0.88, 0.88), Vector3(1.94, 0.78, 3.12), cab_blue.darkened(0.08))
	Art.box(truck, Vector3(0.0, 1.44, 0.88), Vector3(1.80, 0.56, 2.86), Color("#596066"))
	for side: float in [-1.0, 1.0]:
		for i in range(5):
			Art.box(truck,Vector3(side*.981,.935,-.48+i*.686),Vector3(.03,.5,.046),cab_blue.lightened(.16))
		for wz: float in [-1.52, 1.25]:
			Art.wheel(truck, Vector3(side * 0.88, 0.36, wz), 0.36, 0.22, Color("#20272d"))
		Art.box(truck, Vector3(side * 0.66, 0.64, 2.45), Vector3(0.36, 0.13, 0.05), Color("#a8342c"))
	Art.box(truck,Vector3(0,1.245,2.451),Vector3(1.949,.055,.045),Color("#99a4aa"))
	Art.box(truck,Vector3(0,.625,2.46),Vector3(.478,.15,.045),Color("#dfe3e0"))
	Art.sign_text(truck,"88가 5469",Vector3(0,.627,2.491),.08,Color("#20252c"))
	for i in range(-3,4):
		Art.box(truck,Vector3(i*.297,.95,2.454),Vector3(.052,.36,.024),cab_blue)
	Art.solid(self, Vector3(x, 1.0, z - 0.02), Vector3(1.96, 2.0, 4.96))

func s5_tree(at: Vector3, seed_i: int) -> void:
	var h := 3.6 + float(seed_i % 3) * 0.45
	Art.box(self, at + Vector3.UP * (h * 0.5), Vector3(0.28, h, 0.28), Color("#5e4d3b"))
	var crown := SphereMesh.new()
	crown.radial_segments = 8
	crown.rings = 4
	var leaf_palette := [Color("#3f6f36"), Color("#4b7d3e"), Color("#376430")]
	var mesh := MeshInstance3D.new()
	mesh.mesh = crown
	mesh.position = at + Vector3.UP * (h + 1.55)
	mesh.scale = Vector3(2.85, 3.55, 2.75)
	mesh.material_override = Art.material(leaf_palette[seed_i % 3])
	add_child(mesh)
	leaf_clusters(mesh)

func s5_apartment(at: Vector3, width: float, height: float, wall: Color, band: Color) -> void:
	var node := Node3D.new()
	node.position = at
	add_child(node)
	Art.box(node, Vector3(0.0, height * 0.5, 0.0), Vector3(width, height, 11.5), wall)
	Art.box(node, Vector3(0.0, height - 1.4, 0.0), Vector3(width + 0.18, 2.2, 11.68), band)
	Art.box(node, Vector3(0.0, 2.4, 0.0), Vector3(width + 0.14, 1.6, 11.64), band.lightened(0.12))
	var rows := int(height / 4.2) - 1
	for r in range(rows):
		var wy := 5.2 + r * 3.8
		for c in range(3):
			var wx := (c - 1.0) * (width * 0.28)
			Art.box(node, Vector3(wx, wy, 5.78), Vector3(2.1, 1.45, 0.06), Color("#5c7488"))
			Art.box(node, Vector3(width * 0.503, wy, (c - 1.0) * 3.1), Vector3(0.06, 1.45, 2.0), Color("#5c7488"))
			Art.box(node, Vector3(-width * 0.503, wy, (c - 1.0) * 3.1), Vector3(0.06, 1.45, 2.0), Color("#5c7488"))

func s5_draw_goal() -> void:
	for side: float in [-1.0, 1.0]:
		stripe(goal + Vector3(side * 1.68, 0.0, 0.0), Vector3(0.18, 0.028, 10.0), GOAL)
		stripe(goal + Vector3(0.0, 0.0, side * 4.94), Vector3(3.54, 0.028, 0.18), GOAL)
	for cz: float in [-2.2, 0.0, 2.2]:
		for side: float in [-1.0, 1.0]:
			var chev := stripe(goal + Vector3(side * 0.38, 0.0, cz), Vector3(0.16, 0.026, 1.05), GOAL)
			chev.rotation.y = side * 0.70
	road_sign(goal + Vector3(S5_ROAD_HALF - S5_LANE_X + 0.85, 0.0, 0.0), "도착 구역")

func set_s5_hazards(on: bool) -> void:
	if on == s5_hazard_on and not s5_bus_hazards.is_empty():
		return
	s5_hazard_on = on
	var mat := Art.emissive(Color("#ffb72b"), 1.65) if on else Art.material(Color("#6e4e16"))
	for lamp in s5_bus_hazards:
		lamp.material_override = mat

var surfaces := {}
func pave(mesh: MeshInstance3D,tint: Color,kind: int) -> void:
	if not surfaces.has(tint):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/pavement.gdshader")
		mat.set_shader_parameter("tint",tint)
		mat.set_shader_parameter("pavers",kind==1)
		surfaces[tint] = mat
	mesh.material_override = surfaces[tint]

func leaf_clusters(canopy: MeshInstance3D) -> void:
	if DisplayServer.get_name()=="headless": return
	var seed_angle := canopy.position.z*.713+canopy.position.x
	canopy.scale*=.79
	for i in 6:
		var leaves := MeshInstance3D.new()
		leaves.mesh = canopy.mesh
		var a := seed_angle+i*2.4
		leaves.position = canopy.position+Vector3(cos(a)*.87,i*.34-.89,sin(a)*.95)
		leaves.scale = Vector3(1.85,1.9,1.65)*(1.0+.15*cos(a*3.0))
		leaves.rotation.y=a
		leaves.visibility_range_end=65
		leaves.material_override=Art.material(Color(["#516c46","#4a623c","#718449","#526937","#688153","#839658"][i]))
		add_child(leaves)

func streetscape(f: Node3D,w: float,h: float,idx: int) -> void:
	var steel := Color("#414d50")
	var plaster := Color("#cbc9bb")
	var door := (idx%4-1.5)*w/4.3
	for x: float in [-w*.475,w*.475]:
		Art.box(f,Vector3(x,h*.47,5.57),Vector3(.116,h*.94,.145),steel)
		Art.box(f,Vector3(x,.64,5.65),Vector3(.193,1.28,.216),plaster)
	for x: float in [-.65,.0,.65]:
		Art.box(f,Vector3(door+x,1.22,5.606),Vector3(.041,2.1,.063),steel)
		if x==0: Art.box(f,Vector3(door+.099,1.18,5.69),Vector3(.027,.46,.06),plaster)
	Art.box(f,Vector3(door,.208,5.73),Vector3(1.6,.09,.43),Color("#777a76"))
	var ac_x := w*(.32 if idx%2 else -.32)
	Art.box(f,Vector3(ac_x,3.99,5.77),Vector3(1.14,.69,.48),plaster)
	for j in 6:
		Art.box(f,Vector3(ac_x-.11,3.78+j*.08,6.021),Vector3(.74,.038,.023),steel)
	for i in 4:
		var x := (i-1.5)*w/4.3
		Art.box(f,Vector3(x,h-1.69,5.614),Vector3(w/6.4,.048,.04),plaster)
		if i!=idx%4 and (idx+i)%3==0:
			Art.box(f,Vector3(x,1.36,5.607),Vector3(.72,.86,.014),Color(["#d69d57","#e3dfcd","#849d98"][(idx/2+i)%3]))
			for j in 3:
				Art.box(f,Vector3(x,1.53-.122*j,5.618),Vector3(.53-j*.06,.045,.013),steel)
	Art.box(f,Vector3(-w*.426,.46,6.04),Vector3(.62,.51,.57),Color("#7c5841"))
	Art.box(f,Vector3(-w*.426,.86,6.04),Vector3(.71,.48,.65),Color("#495f40"))

func apartment(center: Vector3, dimensions: Vector3, color: Color) -> void:
	var facade := Art.box(self,center,dimensions,color)
	var mat := ShaderMaterial.new()
	mat.shader=preload("res://shaders/apartments.gdshader")
	mat.set_shader_parameter("tint",color)
	facade.material_override=mat
	Art.box(self,center+Vector3.UP*dimensions.y*.5,Vector3(dimensions.x+.32,.38,dimensions.z+.32),color.darkened(.21))
	Art.box(self,center+Vector3(-1.5,dimensions.y*.5+.85,1.7),Vector3(4.3,1.7,4.9),color.darkened(.11))

func bus_trim(bus: Node3D, long_body: bool) -> void:
	var z := 4.875 if long_body else 3.675
	var x := 1.15 if long_body else 1.10
	var y := 1.94 if long_body else 1.78
	var trim := Color("#121e2a")
	Art.box(bus,Vector3(0,y,z+.009),Vector3(1.94,.91 if long_body else .82,.017),trim)
	Art.box(bus,Vector3(0,y-.14,z+.017),Vector3(1.82,.39,.012),Color("#263744"))
	Art.box(bus,Vector3(0,.431,z+.005),Vector3(2.15,.204,.116),trim)
	Art.box(bus,Vector3(0,.779,z+.018),Vector3(.544,.169,.031),Color("#e8b944"))
	Art.sign_text(bus,"70바 3851" if long_body else "78가 4286",Vector3(0,.78,z+.04),.085,trim)
	if long_body:
		for i in 5:
			Art.box(bus,Vector3(0,1.042+.067*i,z+.016),Vector3(1.68,.031,.023),trim)
	for side: float in [-1.0,1.0]:
		for i in range(-3,4):
			Art.box(bus,Vector3(side*x,y, (z-.5)*i/3.0),Vector3(.034,.98 if long_body else .87,.089),trim)
		Art.box(bus,Vector3(side*x,y-.498,0),Vector3(.04,.056,2*z-.7),trim)
		Art.box(bus,Vector3(side*x,.534,0),Vector3(.038,.093,2*z-.1),Color("#8599a6"))
		for wheel_z in [-3.1,2.9] if long_body else [-2.25,2.25]:
			Art.wheel(bus,Vector3(side*(x+.024),.43,wheel_z),.265,.024,Color("#7a868f"))
			Art.wheel(bus,Vector3(side*(x+.044),.43,wheel_z),.136,.025,trim)

func finish_world(economy: bool) -> void:
	if DisplayServer.get_name()=="headless": return
	for child in get_children():
		if child is WorldEnvironment:
			var e: Environment = child.environment
			e.fog_enabled = true
			e.fog_density = .0036 if stage_index==3 else .0028
			e.fog_light_color = Color("#21334f") if stage_index==3 else Color("#bbcdd7")
			e.fog_light_energy = .42 if stage_index==3 else .86
			e.fog_sky_affect = .15
			e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
			e.tonemap_exposure *= .89 if stage_index!=3 else 1.26
		if child is DirectionalLight3D and economy:
			child.directional_shadow_max_distance = 48
			child.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	if stage_index in [0,1]:
		for side: float in [-1.0,1.0]:
			var x := side*(ALLEY_HALF+1.78 if stage_index==0 else 8.26)
			var count := 3 if stage_index==0 else 8
			for i in count:
				var z := 10+i*21.0
				Art.box(self,Vector3(x,3.98,z),Vector3(.155,7.96,.16),Color("#646260"))
				Art.box(self,Vector3(x,7.55,z),Vector3(1.34,.108,.13),Color("#394248"))
				if i>0:
					for j in [-1,1]:
						for k in 4:
							var wire := Art.box(self,Vector3(x+j*.54,7.05+.135*pow(k-1.5,2),z-18.375+k*5.25),Vector3(.022,.022,5.28),Color("#303736"))
							wire.rotation.x=-.051*(k-1.5)
	batch_static()

# Cluster only immutable, opaque scenery. Signals and all moving objects stay separate.
func batch_static() -> void:
	var dynamic := {}
	for arr in [signals,s3_ped_red,s3_ped_green,s3_ns_lamps,s3_ew_lamps,s3_ped_wait_icons,s3_ped_walk_icons,s4_hazards,s5_bus_hazards]:
		for item in arr: dynamic[item]=true
	var batches := {}
	for part: MeshInstance3D in find_children("*","MeshInstance3D",true,false):
		if part.mesh != Art.box_mesh or dynamic.has(part) or not part.visible: continue
		var mat := part.material_override as StandardMaterial3D
		if not mat or mat.emission_enabled or mat.metallic>0 or part.scale.length()>16: continue
		var p := part.global_position
		var cell := Vector2i(floori(p.x/22),floori(p.z/22))
		if not batches.has(cell): batches[cell]=[]
		batches[cell].append(part)
	var painted := StandardMaterial3D.new()
	painted.vertex_color_use_as_albedo=true
	painted.vertex_color_is_srgb=true
	painted.roughness=.82
	for group: Array in batches.values():
		if group.size()<4: continue
		var mm := MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=Art.box_mesh
		mm.instance_count=group.size()
		for i in group.size():
			var part: MeshInstance3D=group[i]
			mm.set_instance_transform(i,part.global_transform)
			mm.set_instance_color(i,part.material_override.albedo_color)
			part.free()
		var batch := MultiMeshInstance3D.new()
		batch.multimesh=mm
		batch.material_override=painted
		add_child(batch)
