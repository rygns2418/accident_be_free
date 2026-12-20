extends RefCounted

const City = preload("res://scripts/dongtan_route.gd")

const STATION_LINES := [-9.0, -5.4, -1.8, 1.8]
const HOME_LINES := [-1.8, 1.8, 5.4]

# Each drive has five actual turns. Through forks do not require a signal.
static func turn_at(route: City, index: int) -> float:
	if not route.signal_turns.has(index): return INF
	return route.marks[index] - absf(route.signal_turns[index])

# Follow the white dividers in CourseScenery.road(). Their centres stay
# fixed relative to the through lane as the kerb and bus platform move.
# Continue across gaps in dashed paint and pedestrian crossings, but stop
# at a cross street where turning paths cross the lane grid.
static func _divider(route: City, s: float, line: float) -> bool:
	if route.homebound: return route.home_divider(s,line)
	if s < route.marks[1] or s >= route.marks[6] or not route.clear_of_junction(s, 0):
		return false
	if line > 0:
		# Short dashed divider entering the slip at the first fork. The
		# later slip branches from a shared straight/right lane.
		var split := route.split_at(s)
		if split > 0: return s > split - 40 and s < split - 28
		if s >= 2576 and s <= 2637: return false # separated bus stop
		if s >= route.stop_line(route.school) and s < route.school: return false
	elif line < -5.4 and s > 2568:
		return false # separate underpass
	elif line < 0 and route.ramp_approach(s):
		return false # the two through lanes have their own curved divider
	var bus := route.bus_lane(s)
	var left := route.bus_edge_x(s, 1) if bus else route.median(s)
	return route.outer(s) - line > .88 and line - left >= (1.18 if bus else .88)

# Signed events per forward step. Left is negative, right positive.
# Magnitude 1 means a lane change and 2 means a required turn.
static func event(route: City, prev_s: float, prev_x: float, s: float, x: float) -> int:
	if s < prev_s: return 0
	for index in route.signal_turns:
		var trigger := turn_at(route, index)
		if prev_s < trigger and s >= trigger:
			return -2 if route.signal_turns[index]<0 else 2
	if route.ramp_approach(s) or route.ramp_approach(prev_s):
		# Follow the same divider as the paint. It bends with both through
		# lanes while the shared right lane opens into the station road.
		var before := prev_x - route.ramp_divider(prev_s)
		var after := x - route.ramp_divider(s)
		if before < 0 and after >= 0: return 1
		if before > 0 and after <= 0: return -1
	if x == prev_x: return 0
	# Test at the crossing itself. Neither a new pocket opening beside a
	# car nor a change in heading on a bend is a lateral crossing.
	for line: float in (HOME_LINES if route.homebound else STATION_LINES):
		if (prev_x < line and line <= x) or (prev_x > line and line >= x):
			var crossing := lerpf(prev_s, s, (line - prev_x) / (x - prev_x))
			if _divider(route, crossing, line): return 1 if x > prev_x else -1
	return 0
