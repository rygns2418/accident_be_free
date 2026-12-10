extends Node3D

const Art = preload("res://scripts/art.gd")
const ASPHALT := Color("#56636a")
const PAINT := Color("#f0edd8")
const AMBER := Color("#f3ba59")
const WALK := Color("#c4beb0")
const GOAL := Color("#62dbad")
const ALLEY_HALF := 2.60
const BAY_DEPTH := 2.25
const BAY_END_X := 16.0
const S2_START_Z := 112.0
const S2_ROAD_END := 172.0
const S2_MERGE_DEADLINE_Z := 22.0
const SHOP_NAMES := ["서림 서점", "필름상회", "미소 세탁", "모퉁이 커피", "한빛 전파사", "소담 식료품"]
const FACADES := ["#e3c7a4", "#c98c74", "#a9b9b4", "#e2d9bd", "#a4b3c1", "#e2b9a4"]
const AWNINGS := ["#376166", "#ad5d40", "#4f7475", "#546886", "#b37545", "#50796d"]

var goal: Vector3
var start: Vector3
var signals: Array[MeshInstance3D] = []
var signal_red := true
var cross_z := 0.0

func build(stage: int) -> void:
	cross_z = 0.0 if stage == 0 else -18.0
	start = Vector3(0, 0, 32 if stage == 0 else S2_START_Z)
	goal = Vector3(47, 0, cross_z + 2.55)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#6599ac")
	sky_mat.sky_horizon_color = Color("#f3dbc0")
	sky_mat.ground_horizon_color = Color("#eed8bc")
	sky_mat.ground_bottom_color = Color("#9aaba7")
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#e6edf5")
	env.ambient_light_energy = 0.68
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_exposure = 0.85
	var environment := WorldEnvironment.new()
	environment.environment = env
	add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -34, 0)
	sun.light_color = Color("#ffe4ba")
	sun.light_energy = 0.24
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 105 if stage == 0 else 170
	add_child(sun)
	Art.box(self, Vector3(0, -0.41, 0 if stage == 0 else 50), Vector3(310, 0.64, 230 if stage == 0 else 380), Color("#a6aa91"))
	var half := ALLEY_HALF if stage == 0 else 6.65
	road(Vector3(0, -0.051, cross_z), Vector3(184, 0.10, 10.4))
	if stage == 0:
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
		for x: float in [-2.13, 2.13]:
			for z in range(-69, 171, 7):
				if abs(z-cross_z) > 7 and not (x > 0.0 and z >= cross_z + 7 and z <= S2_MERGE_DEADLINE_Z):
					stripe(Vector3(x, 0, z), Vector3(0.13, 0.025, 3.4), PAINT)
		var solid_end := cross_z + 6.8
		stripe(Vector3(2.13, 0, (S2_MERGE_DEADLINE_Z + solid_end) * 0.5), Vector3(0.22, 0.026, S2_MERGE_DEADLINE_Z - solid_end), PAINT)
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
		Art.box(self, Vector3(x, h/2, cross_z-46-(i%3)*5), Vector3(11+i%4, h, 13), Color(["#a3b6b8","#c0b9ac","#adbbbd"][i%3]))
	draw_goal()
	if stage == 0:
		draw_signal()
	else:
		for az in [20, 68]:
			for x in [-4.28, 0.0, 4.28]:
				arrow(Vector3(x, 0, az), 0 if x < 4 else -0.36)
		road_sign(Vector3(half+0.85, 0, 82.0), "E 거울 · 3차로 →")
		road_sign(Vector3(half+0.85, 0, S2_MERGE_DEADLINE_Z), "실선 · 변경 불가")
		roadworks(Vector3(0, 0, -5.3))
	road_sign(Vector3(half+0.85, 0, cross_z+10.0), "우회전   →")

func road(at: Vector3, size: Vector3) -> void:
	Art.box(self, at, size, ASPHALT)

func stripe(at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	at.y = 0.015
	return Art.box(self, at, size, tint)

func sidewalk(at: Vector3, size: Vector3) -> void:
	at.y = 0.08
	Art.box(self, at, size, WALK)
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
		Art.box(facade, Vector3(x, 1.22, 5.51), Vector3(width/4.9, 2.15, 0.09), Color("#40595e"))
		Art.box(facade, Vector3(x, 1.65, 5.567), Vector3(width/4.9, 0.49, 0.028), Color("#698281"))
		Art.box(facade, Vector3(x, 0.60, 5.57), Vector3(width/4.9, 0.10, 0.04), accent)
		Art.box(facade, Vector3(x, height-1.65, 5.52), Vector3(width/6.4, 1.4, 0.11), Color("#67818a"))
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
