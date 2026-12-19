extends SceneTree

const City = preload("res://scripts/dongtan_route.gd")
const Lanes = preload("res://scripts/practice_lanes.gd")
const Scenery = preload("res://scripts/course_scenery.gd")
const TURNS := [-2, 2, 2, 2, -2]
var route := City.new()
var failures := 0

# Read the real dashed white markings without creating graphics or a window.
class Paint extends Scenery:
	var dividers: Array[Vector2] = []

	func paint(s: float, x: float, w: float, d: float, _color: Color, _height := .025) -> void:
		if is_equal_approx(w, .135) and is_equal_approx(d, 3.75):
			dividers.append(Vector2(s, x))

	func finish_surface() -> void:
		surfaces.clear()

func check(ok: bool, label: String) -> void:
	if ok:
		print("PASS ", label)
	else:
		failures += 1
		push_error(label)

func crossing(s: float, x: float, direction: int) -> int:
	return Lanes.event(route, s - .1, x - direction * .05, s + .1, x + direction * .05)

func check_paint() -> void:
	var scene := Paint.new()
	scene.route = route
	scene.city = route
	scene.road()
	var missed: Array[Vector2] = []
	for p in scene.dividers:
		if crossing(p.x, p.y, -1) != -1 or crossing(p.x, p.y, 1) != 1:
			missed.append(p)
	check(scene.dividers.size() > 300 and missed.is_empty(),
		"both directions across %d rendered white dashes, misses %s" % [scene.dividers.size(), missed.slice(0, 5)])

func check_boundaries() -> void:
	var missed: Array = []
	for p in [[136,-5.4], [218,-1.8], [710,-9.0], [1048,1.8], [1325,-1.8],
			[1510,-1.8], [1800,-1.8], [2480,-9.0], [route.fork-34,1.8],
			[3200,-1.8], [route.school-26,1.8], [route.school+23,1.8],
			[route.school+74,1.8], [3881,-1.8], [4130,1.8]]:
		if crossing(p[0],p[1],1) != 1 or crossing(p[0],p[1],-1) != -1: missed.append(p)
	check(missed.is_empty(), "pockets, early fork, zigzags and closing lane %s" % [missed])
	var phantom: Array = []
	for p in [[52,-1.8], [192,-9.0], [194,1.8], [368,-1.8], [1060,-1.8],
			[1149,-1.8], [1450,-1.8], [1680,-1.8], [1750,-1.8], [1870,1.8],
			[2300,-9.0], [2602,1.8], [route.fork-34,5.4], [route.bridge-30,1.8], [3376,-1.8],
			[3450,-1.8], [route.school,-1.8], [4100,-1.8], [4210,1.8], [4324,-1.8]]:
		if crossing(p[0],p[1],1) != 0 or crossing(p[0],p[1],-1) != 0: phantom.append(p)
	check(phantom.is_empty(), "no false lane changes at centre lines, bus lanes, ramp and access gaps %s" % [phantom])
	check(Lanes.event(route, 319, -1.79, 319.2, -1.8) == -1
		and Lanes.event(route, 319.2, -1.8, 319.4, -1.81) == 0
		and Lanes.event(route, 319.4, -1.81, 319, -1.79) == 0,
		"one event when landing exactly on a divider, none in reverse")
	# Same start/end distances as the first left pocket opens. Only the
	# later crossing meets the newly exposed white divider.
	check(Lanes.event(route,1304.4,-1.79,1305.1,-1.86) == 0
		and Lanes.event(route,1304.4,-1.74,1305.1,-1.81) == -1,
		"interpolate lane width at the crossing, not at the end of the frame")

func check_turns() -> void:
	for index in [0,1,2,3,6]:
		var s := Lanes.turn_at(route, index)
		var expected := -2 if index in [0,6] else 2
		check(s > route.stop_line(route.marks[index]) and s < route.marks[index]
			and Lanes.event(route,s-.5,0,s,0) == expected
			and Lanes.event(route,s,0,s+.1,0) == 0
			and Lanes.event(route,s+.1,0,s-.1,0) == 0,
			"single turn after the approach line at %.1f m" % s)
	var events: Array[int] = []
	var prev_x := 0.0
	for i in range(1, int(route.length*2)):
		var s := i*.5
		var x := .42*sin(s*.08)
		var code := Lanes.event(route, s-.5, prev_x, s, x)
		if code: events.append(code)
		prev_x = x
	check(events == TURNS, "steering corrections, width changes and through forks %s" % [events])

# Optionally pass one or more normal-drive telemetry.csv files after --.
func check_drive(path: String) -> void:
	var csv := FileAccess.open(path, FileAccess.READ)
	if not csv:
		check(false, "cannot open " + path)
		return
	var columns := csv.get_csv_line()
	var distance := columns.find("s")
	var lateral := columns.find("lateral_m")
	if distance < 0 or lateral < 0:
		check(false, "missing s or lateral_m in " + path)
		return
	var prev_s := 0.0
	var prev_x := 0.0
	var events: Array[int] = []
	while not csv.eof_reached():
		var row := csv.get_csv_line()
		if row.size() <= maxi(distance, lateral): continue
		var s := row[distance].to_float()
		var x := row[lateral].to_float()
		var code := Lanes.event(route, prev_s, prev_x, s, x)
		if code: events.append(code)
		prev_s = s
		prev_x = x
	check(prev_s > route.length-5 and events == TURNS, "%s %.1f m %s" % [path, prev_s, events])

func _initialize() -> void:
	check_paint()
	check_boundaries()
	check_turns()
	for path in OS.get_cmdline_user_args(): check_drive(path)
	quit(1 if failures else 0)
