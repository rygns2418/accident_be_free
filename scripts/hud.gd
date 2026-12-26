extends CanvasLayer

signal stage_chosen(index: int)
signal primary_pressed
signal menu_pressed
signal pause_pressed
signal camera_pressed
signal hazard_pressed
signal short_requested
signal options_closed
signal replay_requested
signal replay_action(cmd: String)
signal replay_seek(fraction: float)
var pause_layer: ColorRect
signal rewind_requested
signal retry_pressed
signal practice_requested(section: String)
signal mode_requested(practice: bool)
signal menu_switch_requested
const Catalog = preload("res://scripts/course_catalog.gd")
const Shorts = preload("res://scripts/short_stages.gd")
const Crossing = preload("res://scripts/crossing_street.gd")
var menu_tabs: Array[Button]=[]
var direction_buttons: Array[Button]=[]
var course_title: Label
var course_index: int
var mode_buttons: Array[Button]=[]
var mode_brief: Label
var mode_score: Label
var practice_panel: ColorRect
var limit_label: Label
var limit_hint: Label
var limit_bar: ColorRect
var glance_labels: Array[Label]=[]
var glance_bars: Array[ColorRect]=[]
const Route = preload("res://scripts/dongtan_route.gd")
const PracticeRules=preload("res://scripts/practice_rules.gd")
const Instruments=preload("res://scripts/instruments.gd")
var profile
var settings_open := false
var modal: Control
var dash: Instruments
var cue: Control
var map_panel: Control
var meter: Control
var help_panel: Control
var playback_text: Label
var playback_bar: ColorRect
var playback_toggle: Button
var playback_rate: Button
var show_map := false


const Street = preload("res://scripts/street.gd")
const INK := Color("#0b151e")
const PANEL := Color("#101e29f7")
const WHITE := Color("#f3f6f5")
const MUTED := Color("#adbdc9")
const ACCENT := Color("#ffb45c")
const MINT := Color("#87e3cb")
# Display numbers follow Shorts.IDS. Saved IDs also include the full courses.
const TITLES := {
	0:"골목 끝 우회전", 1:"세 번째 차로", 2:"오르막 합류로", 3:"야간 직선도로",
	4:"스쿨존 횡단보도", Shorts.CROSSING:"비어 있는 우회전 차로",
}
const BRIEFS := {
	0:"골목 끝에서 왼쪽 본선 차량을 살피고,\n우회전해 민트색 도착 구역에 진입하세요.",
	1:"60 km/h로 출발합니다. 앞차와 거리를 벌리세요.\n우측(E)과 전방을 번갈아 보며 3차로로 옮기세요.",
	2:"오르막에서는 본선 차량이 가려집니다.\n주변 신호를 살피고 본선에 합류해 직진하세요.",
	3:"야간에는 주차된 차 사이를 살피세요.\n급제동할 때는 F로 비상등을 켜 뒤차에 알리세요.",
	4:"양쪽 갓길에 주차된 차가 많은 스쿨존입니다.\n앞을 살피며 민트색 도착 구역까지 직진하세요.",
	Shorts.CROSSING:"오른쪽 끝 차로에서 40 km/h로 출발합니다.\n우회전한 뒤 민트색 도착 구역까지 주행하세요.",
}
const OBJECTIVES := {
	0:"우회전해 도착 구역으로", 1:"앞차 안전거리 확보", 2:"오르막 차로 따라가기",
	3:"직진해 도착 구역으로", 4:"직진해 도착 구역으로", Shorts.CROSSING:"교차로에서 우회전",
}
const HINTS := {
	0:"X 우측 깜빡이 · 정지선 앞 Q 왼쪽 확인",
	1:"40~50 km/h 유지 · 너무 느리면 뒤차 추돌",
	2:"굽은 차로를 따라 양보선까지 접근하세요",
	3:"야간 시야 주의 · Space 급제동",
	4:"초반 흐름 유지 · 주변 시야 주의",
	Shorts.CROSSING:"오른쪽 끝 차로 유지 · X 우측 깜빡이",
}
const AREA := {
	0:"주간     /     이면도로", 1:"주간     /     도심 간선도로", 2:"주간     /     경사 교차로",
	3:"야간     /     왕복 4차로", 4:"주간     /     어린이 보호구역", Shorts.CROSSING:"주간     /     도심 교차로",
}

class NavMap extends Control:
	var stage := 0
	var cross_z := 0.0
	var player_pos := Vector3.ZERO
	var player_forward := Vector3.FORWARD
	var look_forward := Vector3.FORWARD
	var goal_pos := Vector3.ZERO
	var signal_red := false
	var used_right_lane := true
	var clock := 0.0
	var label_font: Font
	var route: Route
	var overview_only:=false

	func to_map(world: Vector2) -> Vector2:
		var center: Vector2
		if stage == 0:
			center = Vector2(20.5, 14.5)
		elif stage == 1:
			center = Vector2(21.5, clampf(player_pos.z - 22.0, 10.5, 86.0))
		elif stage == 2:
			center = Vector2(28.5, 12.5)
		elif stage == 3:
			center = Vector2(0.0, clampf(player_pos.z - 26.0, -24.0, 102.0))
		elif stage == Shorts.CROSSING:
			center = Vector2(10.0, (Crossing.START_Z + Crossing.NORTH) * .5)
		else:
			center = Vector2(0.0, clampf(player_pos.z - 22.0, 2.0, 82.0))
		return size * 0.5 + (world - center) * map_scale()

	func map_scale() -> float:
		var span: Vector2
		match stage:
			0: span = Vector2(69.0, 47.0)
			1: span = Vector2(67.0, 71.0)
			2: span = Vector2(92.0, 72.0)
			3: span = Vector2(36.0, 62.0)
			Shorts.CROSSING: span = Vector2(90.0, Crossing.START_Z - Crossing.NORTH + 3.0)
			_: span = Vector2(34.0, 58.0)
		return minf((size.x - 16.0) / span.x, (size.y - 14.0) / span.y)

	func route_points() -> PackedVector2Array:
		var pts := PackedVector2Array()
		if stage == 3 or stage == 4:
			var lx := Street.S4_LANE_X if stage == 3 else Street.S5_LANE_X
			var sz := Street.S4_START_Z if stage == 3 else Street.S5_START_Z
			pts.append(to_map(Vector2(lx, sz)))
			pts.append(to_map(Vector2(lx, goal_pos.z + 5.2)))
			return pts
		if stage == 2:
			pts.append(to_map(Vector2(Street.S3_APPROACH_X, Street.S3_START_Z)))
			var curve := Street.s3_slip_curve()
			var clen := curve.get_baked_length()
			for i in range(19):
				pts.append(to_map(curve.sample_baked(clen * float(i) / 18.0)))
			pts.append(to_map(Vector2(goal_pos.x - 5.2, goal_pos.z)))
			return pts
		var lane_x := 4.28 if stage == 1 else 0.0
		var radius := 7.1
		if stage == 0:
			pts.append(to_map(Vector2(0.0, 32.0)))
		elif stage == Shorts.CROSSING:
			pts.append(to_map(Vector2(0.0, Crossing.START_Z)))
		else:
			pts.append(to_map(Vector2(0.0, 112.0)))
			pts.append(to_map(Vector2(0.0, 68.0)))
			pts.append(to_map(Vector2(lane_x, 54.0)))
		pts.append(to_map(Vector2(lane_x, goal_pos.z + radius)))
		for i in range(1, 9):
			var angle := PI * i / 16.0
			pts.append(to_map(Vector2(lane_x + radius * (1.0 - cos(angle)), goal_pos.z + radius * (1.0 - sin(angle)))))
		pts.append(to_map(Vector2(goal_pos.x - 5.2, goal_pos.z)))
		return pts

	# Fit the trace uniformly between the endpoint captions. The in-drive
	# map retains its own projection so the live vehicle stays on the line.
	func preview_points() -> PackedVector2Array:
		var bounds:=Rect2(route.overview[0],Vector2.ZERO)
		for p in route.overview: bounds=bounds.expand(p)
		var room:=size-Vector2(184,32)
		var factor:=minf(room.x/maxf(bounds.size.x,1),room.y/maxf(bounds.size.y,1))
		var trace:=PackedVector2Array()
		for p in route.overview:
			trace.append((p-bounds.get_center())*factor+size*.5)
		return trace

	func draw_endpoint(pin: Vector2,start: bool) -> void:
		var tint:=MINT if start else ACCENT
		var left:=pin.x<size.x*.5
		var x:=pin.x-90 if left else pin.x+12
		var y:=clampf(pin.y,30,size.y-27)
		var align:=HORIZONTAL_ALIGNMENT_RIGHT if left else HORIZONTAL_ALIGNMENT_LEFT
		draw_string(label_font,Vector2(x,y-3),"출발" if start else "도착",align,78,13,tint)
		draw_string(label_font,Vector2(x,y+17),route.start_label if start else route.end_label,align,78,15,WHITE)

	# Show fixed road markings only. Approaching traffic and pedestrians are
	# deliberately absent from the navigation display.
	func draw_crossing(road_tint: Color) -> void:
		var nw:=to_map(Vector2(Crossing.WEST,Crossing.NORTH))
		var se:=to_map(Vector2(Crossing.CURB_X,Crossing.SOUTH))
		var median:=to_map(Vector2(Crossing.MEDIAN_X,Crossing.MEDIAN_Z))
		var yellow:=Color("#f3ba59bb")
		var white:=Color("#f0edd899")
		draw_rect(Rect2(nw.x,0,se.x-nw.x,size.y),road_tint)
		draw_rect(Rect2(0,nw.y,size.x,se.y-nw.y),road_tint)
		draw_line(Vector2(0,median.y),Vector2(nw.x,median.y),yellow)
		draw_line(Vector2(se.x,median.y),Vector2(size.x,median.y),yellow)
		draw_line(Vector2(median.x,0),Vector2(median.x,nw.y),yellow)
		draw_line(Vector2(median.x,se.y),Vector2(median.x,size.y),yellow)
		var stop:=to_map(Vector2(Crossing.CURB_X,Crossing.STOP_Z))
		draw_line(Vector2(median.x,stop.y),stop,white,1.3)
		for i in [1,2]:
			var p:=to_map(Vector2(Crossing.CURB_X-i*Crossing.LANE,Crossing.STOP_Z))
			draw_dashed_line(p,Vector2(p.x,size.y),white,1.0,4)
		var walk:=to_map(Vector2(Crossing.CROSS_X,Crossing.WALK_Z))
		draw_dashed_line(Vector2(nw.x,walk.y),Vector2(se.x,walk.y),white,3,1.5)
		draw_dashed_line(Vector2(walk.x,nw.y),Vector2(walk.x,se.y),white,3,1.5)

	func _draw() -> void:
		if route:
			draw_rect(Rect2(Vector2.ZERO,size),Color("#172c35"))
			for x in range(10,int(size.x),20): draw_line(Vector2(x,0),Vector2(x,size.y),Color("#203944"),.6)
			for y in range(10,int(size.y),20): draw_line(Vector2(0,y),Vector2(size.x,y),Color("#203944"),.6)
			var path:=preview_points() if overview_only else route.overview
			draw_polyline(path,Color("#344f59"),8,true)
			draw_polyline(path,MINT,2.5,true)
			for i in [0,-1]:
				draw_circle(path[i],5,INK,true,-1,true)
				draw_circle(path[i],3.6,ACCENT if i==-1 else MINT,true,-1,true)
				if overview_only: draw_endpoint(path[i],i==0)
			if overview_only: return
			draw_string(label_font,Vector2(10,16) if route.homebound else Vector2(14,98),route.start_label if route.homebound else route.end_label,HORIZONTAL_ALIGNMENT_LEFT,-1,12,WHITE)
			draw_string(label_font,Vector2(132,39) if route.homebound else Vector2(168,18),route.end_label if route.homebound else route.start_label,HORIZONTAL_ALIGNMENT_LEFT,-1,12,WHITE)
			var p:=route.map_point(player_pos)
			var v:=(route.map_point(player_pos+player_forward)-p).normalized()
			draw_circle(p,7.5,INK)
			draw_colored_polygon(PackedVector2Array([p+v*7,p+v.rotated(2.35)*7,p+v.rotated(-2.35)*7]),WHITE)
			return
		var s := map_scale()
		draw_rect(Rect2(Vector2.ZERO, size), Color("#193034"))
		var road_tint := Color("#4f6168")
		var main_top := to_map(Vector2(0.0, cross_z - 5.2)).y
		var main_bottom := to_map(Vector2(0.0, cross_z + 5.2)).y
		if stage in [0,1,2]:
			draw_rect(Rect2(0.0, main_top, size.x, main_bottom - main_top), road_tint)
		var half := 2.60 if stage == 0 else 6.65
		var v_left := to_map(Vector2(-half, 0.0)).x
		var v_right := to_map(Vector2(half, 0.0)).x
		if stage == 0:
			draw_rect(Rect2(v_left, main_bottom, v_right - v_left, size.y - main_bottom), road_tint)
			var bay_tl := to_map(Vector2(half, 5.2))
			var bay_br := to_map(Vector2(16.0, 7.45))
			draw_rect(Rect2(bay_tl, bay_br - bay_tl), road_tint)
			draw_colored_polygon(PackedVector2Array([
				to_map(Vector2(half, 7.45)),
				to_map(Vector2(half + 2.5, 7.45)),
				to_map(Vector2(half, 9.95)),
			]), road_tint)
			var cy := to_map(Vector2(0.0, cross_z)).y
			draw_dashed_line(Vector2(0.0, cy), Vector2(size.x, cy), Color("#f3ba5988"), 1.2, 5.0)
			draw_line(to_map(Vector2(-half + 0.45, 6.2)), to_map(Vector2(half - 0.45, 6.2)), Color("#f0edd8cc"), 1.8)
		elif stage == 1:
			draw_rect(Rect2(v_left, 0.0, v_right - v_left, size.y), road_tint)
			for lx: float in [-2.13, 2.13]:
				var px := to_map(Vector2(lx, 0.0)).x
				draw_dashed_line(Vector2(px, 0.0), Vector2(px, to_map(Vector2(lx, cross_z - 6.8)).y), Color("#f0edd855"), 1.0, 4.0)
				if lx > 0.0:
					var solid_top := to_map(Vector2(lx, cross_z + 6.8)).y
					var solid_bot := to_map(Vector2(lx, 22.0)).y
					draw_line(Vector2(px, solid_top), Vector2(px, solid_bot), Color("#f6f1dfee"), 2.0)
					draw_dashed_line(Vector2(px, solid_bot), Vector2(px, size.y), Color("#f0edd855"), 1.0, 4.0)
				else:
					draw_dashed_line(Vector2(px, to_map(Vector2(lx, cross_z + 6.8)).y), Vector2(px, size.y), Color("#f0edd855"), 1.0, 4.0)
			var cy := to_map(Vector2(0.0, cross_z)).y
			draw_dashed_line(Vector2(0.0, cy), Vector2(v_left - 2.0, cy), Color("#f3ba5988"), 1.2, 5.0)
			draw_dashed_line(Vector2(v_right + 2.0, cy), Vector2(size.x, cy), Color("#f3ba5988"), 1.2, 5.0)
			var work := to_map(Vector2(0.0, -5.3))
			draw_rect(Rect2(work - Vector2(3.5, 1.8), Vector2(7.0, 3.6)), Color("#f3ba59"))
		elif stage == 2:
			var ns_left := to_map(Vector2(-6.2, 0.0)).x
			var ns_right := to_map(Vector2(5.2, 0.0)).x
			draw_rect(Rect2(ns_left, 0.0, ns_right - ns_left, size.y), road_tint)
			var slip := Street.s3_slip_curve()
			var slen := slip.get_baked_length()
			var slip_pts := PackedVector2Array()
			for i in range(19):
				slip_pts.append(to_map(slip.sample_baked(slen * float(i) / 18.0)))
			draw_polyline(slip_pts, road_tint, maxf(5.0, Street.S3_SLIP_HALF * 2.0 * s), true)
			var cy := to_map(Vector2(0.0, cross_z)).y
			draw_dashed_line(Vector2(0.0, cy), Vector2(ns_left - 2.0, cy), Color("#f3ba5988"), 1.2, 5.0)
			draw_dashed_line(Vector2(to_map(Vector2(11.5, 0.0)).x, cy), Vector2(size.x, cy), Color("#f3ba5988"), 1.2, 5.0)
			# Crosswalk bars only (omit live signal color and traffic dots to preserve observation gameplay)
			var cwx := to_map(Vector2(Street.S3_CROSSWALK_X, 0.0)).x
			for i in range(5):
				var wy := to_map(Vector2(0.0, cross_z - 3.8 + i * 1.9)).y
				draw_line(Vector2(cwx - 2.2, wy), Vector2(cwx + 2.2, wy), Color("#f0edd8aa"), 1.1)
			var bar := to_map(Vector2(2.6, 13.8))
			draw_rect(Rect2(bar - Vector2(3.2, 1.4), Vector2(6.4, 2.8)), Color("#f3ba59"))
		elif stage == 3:
			var r_left := to_map(Vector2(-Street.S4_ROAD_HALF, 0.0)).x
			var r_right := to_map(Vector2(Street.S4_ROAD_HALF, 0.0)).x
			draw_rect(Rect2(r_left, 0.0, r_right - r_left, size.y), road_tint)
			var cx := to_map(Vector2(0.0, 0.0)).x
			draw_line(Vector2(cx - 1.0, 0.0), Vector2(cx - 1.0, size.y), Color("#f3ba59aa"), 1.2)
			draw_line(Vector2(cx + 1.0, 0.0), Vector2(cx + 1.0, size.y), Color("#f3ba59aa"), 1.2)
			for lx: float in [-3.65, 3.65]:
				var px := to_map(Vector2(lx, 0.0)).x
				draw_dashed_line(Vector2(px, 0.0), Vector2(px, size.y), Color("#f0edd855"), 1.0, 4.0)
			# Static hatched strip indicating the illegally parked curb lane (no live traffic or pedestrian dots)
			var p_left := to_map(Vector2(4.3, 0.0)).x
			var p_w := maxf(2.5, 2.0 * s)
			var p_top := to_map(Vector2(0.0, -28.0)).y
			var p_bot := to_map(Vector2(0.0, 128.0)).y
			draw_rect(Rect2(p_left, p_top, p_w, p_bot - p_top), Color("#26353a99"))
		elif stage == Shorts.CROSSING:
			draw_crossing(road_tint)
		else:
			var r_left := to_map(Vector2(-Street.S5_ROAD_HALF, 0.0)).x
			var r_right := to_map(Vector2(Street.S5_ROAD_HALF, 0.0)).x
			draw_rect(Rect2(r_left, 0.0, r_right - r_left, size.y), road_tint)
			var z_top := to_map(Vector2(0.0, Street.S5_CROSS_Z - 8.0)).y
			var z_bot := to_map(Vector2(0.0, Street.S5_CROSS_Z + 16.0)).y
			draw_rect(Rect2(r_left, z_top, r_right - r_left, z_bot - z_top), Color("#8a544e66"))
			var cx := to_map(Vector2(0.0, 0.0)).x
			draw_dashed_line(Vector2(cx, 0.0), Vector2(cx, size.y), Color("#f3ba59aa"), 1.2, 4.5)
			# Static shoulder parking strips and crosswalk bands (no dynamic cyclist or vehicle dots)
			var p_w := maxf(2.2, 1.8 * s)
			for side_x: float in [-5.55, 3.75]:
				var px := to_map(Vector2(side_x, 0.0)).x
				draw_rect(Rect2(px, to_map(Vector2(0.0, -10.0)).y, p_w, to_map(Vector2(0.0, 112.0)).y - to_map(Vector2(0.0, -10.0)).y), Color("#26353a88"))
			for cw: Array in [[Street.S5_DECOR_CW_Z, Color("#f2c23899")], [Street.S5_CROSS_Z, Color("#f2c238dd")]]:
				var wy := to_map(Vector2(0.0, cw[0])).y
				draw_line(Vector2(r_left + 1.5, wy), Vector2(r_right - 1.5, wy), cw[1], 2.4)
		var pts := route_points()
		draw_polyline(pts, Color("#62dbad33"), 6.5, true)
		draw_polyline(pts, Color("#62dbad"), 2.4, true)
		var tip := pts[pts.size() - 1]
		if stage == 3 or stage == 4:
			draw_colored_polygon(PackedVector2Array([tip + Vector2(0.0, -2.5), tip + Vector2(-3.5, 4.0), tip + Vector2(3.5, 4.0)]), Color("#62dbad"))
		else:
			draw_colored_polygon(PackedVector2Array([tip + Vector2(2.5, 0.0), tip + Vector2(-4.0, -3.5), tip + Vector2(-4.0, 3.5)]), Color("#62dbad"))
		if stage == 0:
			var sig := to_map(Vector2(20.7, 2.55))
			draw_circle(sig, 3.6, Color("#142a2d"))
			draw_circle(sig, 2.5, Color("#ff5134") if signal_red else Color("#66eca0"))
		var g_half := Vector2(1.85, 5.0) if (stage == 3 or stage == 4) else Vector2(5.0, 2.0)
		var g_tl := to_map(Vector2(goal_pos.x - g_half.x, goal_pos.z - g_half.y))
		var g_size := g_half * 2.0 * s
		var g_rect := Rect2(g_tl, g_size)
		var pulse := fmod(clock * 0.9, 1.0)
		var pad := pulse * 7.0
		var ring_color := Color(0.384, 0.859, 0.678, (1.0 - pulse) * 0.8)
		draw_rect(g_rect.grow(pad), ring_color, false, 1.6)
		draw_rect(g_rect, Color("#62dbad66"))
		draw_rect(g_rect, Color("#62dbad"), false, 1.8)
		if label_font:
			var g_center := g_rect.get_center()
			if g_rect.end.y < 2.0:
				var ahead_text := "도착 전방 ↑" if (stage == 3 or stage == 4) else "도착 전방 →"
				draw_string(label_font, Vector2(size.x * 0.5 - 38.0, 13.0), ahead_text, HORIZONTAL_ALIGNMENT_CENTER, 76.0, 11, Color("#8cd5b1"))
			else:
				draw_string(label_font, Vector2(g_center.x - 14.0, g_rect.end.y + 13.0), "도착", HORIZONTAL_ALIGNMENT_CENTER, 28.0, 11, Color("#8cd5b1"))
			if stage == 1 and not used_right_lane:
				var lane_tag := to_map(Vector2(4.28, clampf(player_pos.z - 18.0, 13.0, 62.0)))
				draw_string(label_font, Vector2(lane_tag.x + 6.0, lane_tag.y + 4.0), "3차로", HORIZONTAL_ALIGNMENT_LEFT, 36.0, 10, Color("#f6f1dfcc"))
		var p := to_map(Vector2(player_pos.x, player_pos.z))
		var look := Vector2(look_forward.x, look_forward.z)
		if look.length_squared() > 0.01:
			var look_dir := look.normalized()
			var cone := PackedVector2Array([p])
			var spread := deg_to_rad(28.0)
			for i in range(7):
				var a := lerpf(-spread, spread, float(i) / 6.0)
				cone.append(p + look_dir.rotated(a) * 18.0)
			draw_colored_polygon(cone, Color("#f6f1df28"))
		var fwd := Vector2(player_forward.x, player_forward.z)
		fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector2.UP
		var side := Vector2(-fwd.y, fwd.x)
		var arrow := PackedVector2Array([
			p + fwd * 7.2,
			p - fwd * 5.0 + side * 4.8,
			p - fwd * 5.0 - side * 4.8,
		])
		draw_colored_polygon(arrow, Color("#df7956"))
		var outline := PackedVector2Array([arrow[0], arrow[1], arrow[2], arrow[0]])
		draw_polyline(outline, Color("#f6f1df"), 1.3, true)
		draw_rect(Rect2(Vector2.ZERO, size), Color("#466668"), false, 1.0)

var root := Control.new()
var bold: Font = preload("res://fonts/Pretendard-Bold.woff2")
var normal: Font = preload("res://fonts/Pretendard-Regular.woff2")
var speed_label: Label
var camera_button: Button
var hazard_button: Button
var hazard_bar: ColorRect
var hazard_ui_state := -1
var objective_label: Label
var hint_label: Label
var distance_label: Label
var minimap: NavMap
var start_banner: ColorRect

# This strip is a sibling of the road HUD, so it stays visible through camera
# changes, pauses and restarts, independently of the optional driving hints.
const GUIDE_COLUMNS := [
	[151, ["↑","가속"], ["↓","제동·후진"]],
	[276, ["← →","좌우 조향"], ["Z X","방향지시등"]],
	[440, ["Space","급제동"], ["F","비상등"]],
	[604, ["Q E","좌우 확인"], ["우클릭","드래그로 보기"]],
	[790, ["C","시점 전환"], ["1 2 3","시점 선택"]],
	[962, ["M","경로 지도"], ["H","경적"]],
	[1086, ["Esc","일시정지"], ["Backspace","1초 재시작"]],
]
const KEYCAP_NAMES := {
	KEY_UP:"↑", KEY_DOWN:"↓", KEY_LEFT:"←", KEY_RIGHT:"→",
	KEY_W:"↑", KEY_S:"↓", KEY_A:"←", KEY_D:"→",
	KEY_ESCAPE:"Esc", KEY_P:"Esc", KEY_BACKSPACE:"Backspace",
}
var guide: ColorRect
var guide_hint: Label
var restart_notice: ColorRect
var restart_bar: ColorRect
var keycaps := {}
var held_keys := {}
var key_idle := style(Color("#243947"))
var key_active := style(MINT)

func make_guide() -> void:
	guide = ColorRect.new()
	guide.name = "DrivingControls"
	guide.position = Vector2(0,720)
	guide.size = Vector2(1280,80)
	guide.color = Color("#0b1721")
	guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(guide)
	plate(guide,Vector2.ZERO,Vector2(1280,1),Color("#46616b"))
	plate(guide,Vector2(21,17),Vector2(3,17),MINT)
	label(guide,"주행 조작",Vector2(33,9),Vector2(105,32),18,WHITE,true)
	guide_hint = label(guide,"",Vector2(21,42),Vector2(120,28),14,MINT,true)
	plate(guide,Vector2(137,14),Vector2(1,52),Color("#324753"))
	key_idle.border_color = Color("#425968")
	key_idle.set_border_width_all(1)
	for column in GUIDE_COLUMNS:
		for row in 2:
			var entry: Array = column[row+1]
			var x: float = column[0]
			var y := 11 + 33*row
			for caption in entry[0].split(" "):
				var width := maxf(28,ceilf(bold.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x)+16)
				var cap := label(guide,caption,Vector2(x,y),Vector2(width,26),15,WHITE,true)
				cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				cap.add_theme_stylebox_override("normal",key_idle)
				keycaps[caption] = cap
				x += width+4
			label(guide,entry[1],Vector2(x+4,y),Vector2(0,26),16,Color("#d7e4eb"),true)
	restart_notice = plate(guide,Vector2(1020,-54),Vector2(244,44),Color("#0b1721"))
	label(restart_notice,"재시작 중  ·  놓으면 취소",Vector2(0,0),Vector2(244,40),18,WHITE,true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	restart_bar = plate(restart_notice,Vector2(0,40),Vector2(0,4),MINT)
	restart_notice.hide()

func set_restart_progress(fraction: float) -> void:
	restart_notice.visible = fraction > 0
	restart_bar.size.x = restart_notice.size.x * fraction

func set_keycap(caption: String, pressed: bool) -> void:
	if not keycaps.has(caption): return
	var cap: Label = keycaps[caption]
	cap.add_theme_stylebox_override("normal",key_active if pressed else key_idle)
	cap.add_theme_color_override("font_color",INK if pressed else WHITE)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo:
		var code: Key = event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
		var caption: String = KEYCAP_NAMES.get(code,OS.get_keycode_string(code))
		if not keycaps.has(caption): return
		# Keep the arrow lit until both inputs for that direction are released.
		if event.pressed: held_keys[code] = caption
		else: held_keys.erase(code)
		set_keycap(caption,held_keys.find_key(caption)!=null)
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT:
		set_keycap("우클릭",event.pressed)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		held_keys.clear()
		for caption in keycaps: set_keycap(caption,false)

func _ready() -> void:
	add_child(root)
	root.size = Vector2(1280,720)
	root.clip_contents = true
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	make_guide()

func clear() -> void:
	guide_hint.text = "키보드 · 마우스"
	dash=null
	menu_tabs.clear()
	direction_buttons.clear()
	course_title=null
	mode_buttons.clear()
	mode_brief=null
	mode_score=null
	practice_panel=null
	limit_label=null
	limit_hint=null
	limit_bar=null
	glance_labels.clear()
	glance_bars.clear()
	pause_layer=null
	settings_open=false
	modal=null
	help_panel=null
	map_panel=null
	cue=null
	meter=null
	show_map=false
	speed_label = null
	camera_button = null
	hazard_button = null
	hazard_bar = null
	hazard_ui_state = -1
	objective_label = null
	hint_label = null
	distance_label = null
	minimap = null
	start_banner = null
	for child in root.get_children():
		root.remove_child(child)
		child.queue_free()

func plate(parent: Control, at: Vector2, dims: Vector2, color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	rect.position = at
	rect.size = dims
	return rect

func label(parent: Control, wording: String, at: Vector2, dims: Vector2, font_size: int, tint: Color = WHITE, heavy := false) -> Label:
	var item := Label.new()
	item.text = wording
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.add_theme_font_override("font", bold if heavy else normal)
	item.add_theme_font_size_override("font_size", font_size)
	item.add_theme_color_override("font_color", tint)
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(item)
	item.position = at
	item.size = dims
	return item

func style(tint: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = tint
	box.set_corner_radius_all(4)
	return box

func button(parent: Control, wording: String, at: Vector2, dims: Vector2, callback: Callable, primary := false, selected := false) -> Button:
	var item := Button.new()
	item.text = wording
	item.focus_mode = Control.FOCUS_NONE
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	item.add_theme_font_override("font", bold)
	item.add_theme_font_size_override("font_size", 18)
	var tint := ACCENT if primary else (Color("#276152") if selected else Color("#233542"))
	item.add_theme_stylebox_override("normal", style(tint))
	item.add_theme_stylebox_override("hover", style(tint.lightened(0.11)))
	item.add_theme_stylebox_override("pressed", style(tint.darkened(0.08)))
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		item.add_theme_color_override(state, INK if primary else WHITE)
	parent.add_child(item)
	item.position = at
	item.size = dims
	item.pressed.connect(callback)
	return item

func pin(node: Control, anchor: Vector2, at: Vector2) -> void:
	var dims := node.size
	node.anchor_left = anchor.x
	node.anchor_right = anchor.x
	node.anchor_top = anchor.y
	node.anchor_bottom = anchor.y
	node.offset_left = at.x
	node.offset_top = at.y
	node.offset_right = at.x+dims.x
	node.offset_bottom = at.y+dims.y

const CONTROLS := "↑   가속        ↓   제동 · 정차 후 후진        ← / →   좌우 조향        Space   급제동 · 정차 유지\nQ / E   좌우 확인          마우스 오른쪽 드래그   자유 시점        Z / X   좌우 방향지시등\nF   비상등    H   경적    C / 1~3   시점    M   경로 지도    Backspace 1초   재시작    Esc / P   일시정지"

func wrapped(parent: Control,wording: String,at: Vector2,dims: Vector2,px: int,tint:=MUTED) -> Label:
	var v:=label(parent,"",at,dims,px,tint)
	v.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	v.text=wording
	v.size=dims
	return v

# Both destinations keep their position. The active tab is a status,
# and only the other one carries an action and a shortcut.
func menu_navigation(in_course: bool) -> void:
	var strip:=plate(root,Vector2(754,32),Vector2(364,50),Color("#0c1c28f5"))
	for i in 2:
		var active:=i==int(in_course)
		var title: String=["단편 모드","일반 코스"][i]
		var caption:=title+"    ·    현재" if active else title+"로 이동"
		var tab:=button(strip,caption,Vector2(4+180*i,4),Vector2(176,42),menu_switch_requested.emit)
		tab.add_theme_font_size_override("font_size",17)
		tab.disabled=active
		if active:
			tab.add_theme_stylebox_override("disabled",style(MINT))
			tab.add_theme_color_override("font_disabled_color",INK)
			tab.mouse_filter=Control.MOUSE_FILTER_IGNORE
		else:
			tab.alignment=HORIZONTAL_ALIGNMENT_LEFT
			for state in ["normal","hover","pressed"]:
				var box:=style(Color("#203744") if state=="hover" else Color("#0c1c28"))
				box.content_margin_left=14
				tab.add_theme_stylebox_override(state,box)
			var key:=label(tab,"N",Vector2(135,9),Vector2(27,24),14,WHITE,true)
			key.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			key.add_theme_stylebox_override("normal",key_idle)
		menu_tabs.append(tab)
	var opt:=button(root,"설정    O",Vector2(1130,32),Vector2(104,50),show_settings)
	opt.add_theme_font_size_override("font_size",15)

func show_menu(stage: int, route: Route=null, practice:=false) -> void:
	clear()
	var grad:=Gradient.new()
	grad.offsets=PackedFloat32Array([0.0,.38,.77,1.0])
	grad.colors=PackedColorArray([Color("#08131bf9"),Color("#091721e9"),Color("#0b151e17"),Color("#0a142007")])
	var tex:=GradientTexture2D.new()
	tex.gradient=grad
	tex.width=512
	tex.height=2
	tex.fill_to=Vector2(1,0)
	var wash:=TextureRect.new()
	wash.texture=tex
	root.add_child(wash)
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wash.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for i in 3:
		var mark:=plate(root,Vector2(52+i*9,44),Vector2(5,20),ACCENT if i<2 else MINT)
		mark.rotation=.32
	label(root,"ACCIDENT   /   BEFREE",Vector2(88,37),Vector2(340,32),16,WHITE,true)
	menu_navigation(route!=null)
	if route:
		course_index=stage
		course_menu(route)
		show_course_mode(practice)
		return
	label(root,"사각지대",Vector2(45,67),Vector2(420,84),62,WHITE,true)
	label(root,"차로 변경·교차로 회전 전 깜빡이   /   우회전 전 좌우 확인",Vector2(50,158),Vector2(420,30),16,MINT,true)
	label(root,"구간 선택",Vector2(50,194),Vector2(300,28),15,MUTED,true)
	var count:=Shorts.IDS.size()
	var number:=Shorts.IDS.find(stage)+1
	var n:=0
	var stride:=floorf(282.0/count)
	var height:=stride-5
	for i in count:
		var id: int=Shorts.IDS[i]
		var selected:=stage==id
		var tint:=MINT if selected else MUTED
		var choose:=button(root,"",Vector2(48,228+i*stride),Vector2(414,height),stage_chosen.emit.bind(id),false,selected)
		choose.add_theme_stylebox_override("normal",style(Color("#203d46f6") if selected else Color("#192933d6")))
		if selected: plate(choose,Vector2.ZERO,Vector2(4,height),MINT)
		label(choose,"%02d"%(i+1),Vector2(18,0),Vector2(48,height),16,tint,true)
		label(choose,TITLES[id],Vector2(65,0),Vector2(234,height),19,WHITE,selected)
		var record:int=profile.best(id)
		if record>=0: n+=1
		var score:="최고 %d"%record if record>=0 else ("선택" if selected else "")
		label(choose,score,Vector2(299,0),Vector2(95,height),14,tint,true).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	label(root,"%d / %d  완료"%[n,count],Vector2(365,194),Vector2(95,28),14,MUTED,true).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	wrapped(root,BRIEFS[stage],Vector2(50,511),Vector2(426,62),17,WHITE)
	button(root,"주행 시작                                    Enter   →",Vector2(48,589),Vector2(414,57),primary_pressed.emit,true)
	label(root,"1 – %d    구간 선택           F1    주행 중 조작법"%count,Vector2(50,660),Vector2(436,27),15,MUTED)
	var tag:=plate(root,Vector2(928,626),Vector2(307,54),Color("#0a1722da"))
	plate(tag,Vector2.ZERO,Vector2(3,54),ACCENT)
	label(tag,"%02d     %s"%[number,AREA[stage]],Vector2(19,0),Vector2(280,54),16,WHITE,true)

func course_menu(route: Route) -> void:
	var number:=Catalog.course_for(course_index)
	var entry: Dictionary=Catalog.COURSES[number]
	var direction: Dictionary=Catalog.DIRECTIONS[course_index]
	label(root,"코스 선택",Vector2(46,71),Vector2(282,64),46,WHITE,true)
	label(root,entry.area,Vector2(298,86),Vector2(200,36),17,MUTED,true).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT

	var card:=plate(root,Vector2(48,146),Vector2(452,355),PANEL)
	var heading:=plate(card,Vector2.ZERO,Vector2(452,58),Color("#1b3540"))
	var badge:=label(heading,"%02d"%(number+1),Vector2(16,14),Vector2(38,30),17,INK,true)
	badge.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_stylebox_override("normal",style(MINT))
	course_title=label(heading,entry.title,Vector2(67,0),Vector2(368,58),21,WHITE,true)
	course_title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	# No empty selector or locked routes when only one course is installed.
	if Catalog.COURSES.size()>1:
		course_title.size.x=290
		course_title.add_theme_font_size_override("font_size",19)
		for step in [-1,1]:
			var target:=Catalog.adjacent_stage(course_index,step)
			var arrow:=button(heading,"←" if step<0 else "→",Vector2(387+step*22,9),Vector2(40,40),stage_chosen.emit.bind(target))
			arrow.tooltip_text=Catalog.COURSES[Catalog.course_for(target)].title

	label(card,"주행 방향",Vector2(17,63),Vector2(90,26),14,MUTED,true)
	var choices: Array=entry.stages
	var width:=(418.0-8*(choices.size()-1))/choices.size()
	for i in choices.size():
		var stage: int=choices[i]
		var selected:=stage==course_index
		var caption:="%d    %s"%[i+1,Catalog.DIRECTIONS[stage].label]
		var tab:=button(card,caption,Vector2(17+i*(width+8),93),Vector2(width,41),stage_chosen.emit.bind(stage))
		tab.add_theme_font_size_override("font_size",16)
		tab.disabled=selected
		if selected:
			tab.mouse_filter=Control.MOUSE_FILTER_IGNORE
			tab.add_theme_stylebox_override("disabled",style(Color("#17423f")))
			tab.add_theme_color_override("font_disabled_color",MINT)
			plate(tab,Vector2(1,38),Vector2(width-2,3),MINT)
		direction_buttons.append(tab)

	var preview:=NavMap.new()
	preview.position=Vector2(17,146)
	preview.size=Vector2(418,130)
	preview.mouse_filter=Control.MOUSE_FILTER_IGNORE
	preview.label_font=bold
	preview.overview_only=true
	preview.route=route
	card.add_child(preview)
	label(card,direction.via,Vector2(18,282),Vector2(420,26),15,MUTED)
	label(card,"%.2f km    ·    신호 %d곳"%[route.length*.001,route.lights.size()],Vector2(18,311),Vector2(250,33),18,MINT,true)
	mode_score=label(card,"",Vector2(298,311),Vector2(136,33),16,WHITE,true)
	mode_score.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	mode_brief=wrapped(root,"",Vector2(50,507),Vector2(460,76),16,WHITE)
	for i in 2:
		var item:=button(root,["자유모드","주행연습모드"][i],Vector2(48+116*i,589),Vector2(110+30*i,57),mode_requested.emit.bind(i==1))
		item.add_theme_font_size_override("font_size",16)
		mode_buttons.append(item)
	button(root,"코스 출발   Enter",Vector2(316,589),Vector2(184,57),primary_pressed.emit,true)
	var shortcuts:="1 · 2    주행 방향       " if choices.size()>1 else ""
	shortcuts+="← →    자유 / 연습       "
	shortcuts+="PgUp / PgDn    코스 선택" if Catalog.COURSES.size()>1 else "F1    주행 중 조작법"
	label(root,shortcuts,Vector2(50,660),Vector2(464,27),15,MUTED)

func show_course_mode(practice: bool) -> void:
	var score:int=profile.best(course_index,practice)
	mode_score.text="최고 %d점"%score if score>=0 else "미완주"
	for i in mode_buttons.size():
		var selected:=i==int(practice)
		var item:=mode_buttons[i]
		var tint:=Color("#16423e") if selected else Color("#1a2b37")
		for state in ["normal","hover","pressed"]:
			var box:=style(tint if state=="normal" else tint.lightened(.10))
			box.border_color=MINT if selected else Color("#384e5b")
			box.set_border_width_all(2 if selected else 1)
			item.add_theme_stylebox_override(state,box)
		item.add_theme_color_override("font_color",MINT if selected else MUTED)
	var brief: String=Catalog.DIRECTIONS[course_index].brief
	mode_brief.text=brief+"\n접촉해도 계속 주행합니다. 버스전용차로 침범은 FAIL입니다."
	if practice:
		mode_brief.text="차로 변경 전에는 방향지시등을 켜고 이동할 쪽을 보세요.\n좌회전   Z 깜빡이 · Q 확인      우회전   X 깜빡이 · Q와 E 확인\n신호 위반 · 과속 · 불필요한 저속 · 무리한 진입 · 차량 충돌 시 FAIL"

func show_drive(stage: int,cluster: Instruments,street: Street,show_intro:=true) -> void:
	clear()
	guide_hint.text = "F1   전체 조작법"
	dash=cluster
	var pause_control:=button(root,"Ⅱ",Vector2(23,24),Vector2(42,43),pause_pressed.emit)
	pause_control.tooltip_text="일시정지   Esc / P"
	pause_control.add_theme_stylebox_override("normal",style(Color("#101e2994")))
	pause_control.add_theme_font_size_override("font_size",16)
	cue=plate(root,Vector2(77,24),Vector2(340,68),Color("#0b1823eb"))
	plate(cue,Vector2.ZERO,Vector2(3,68),MINT)
	objective_label=label(cue,"",Vector2(15,5),Vector2(318,29),18,WHITE,true)
	hint_label=label(cue,"",Vector2(15,34),Vector2(315,25),14,MUTED)
	map_panel=plate(root,Vector2(28,528),Vector2(284,160),Color("#0d1a24ef"))
	label(map_panel,"경로",Vector2(13,5),Vector2(174,30),15,MINT,true)
	distance_label=label(map_panel,"",Vector2(183,5),Vector2(88,30),16,WHITE,true)
	distance_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	minimap=NavMap.new()
	minimap.stage=stage
	minimap.label_font=bold
	minimap.clip_contents=true
	minimap.mouse_filter=Control.MOUSE_FILTER_IGNORE
	map_panel.add_child(minimap)
	minimap.position=Vector2(10,40)
	minimap.size=Vector2(264,109)
	map_panel.visible=false
	meter=plate(root,Vector2(1022,608),Vector2(228,82),Color("#0b1823ea"))
	speed_label=label(meter,"0",Vector2(12,0),Vector2(82,82),45,WHITE,true)
	speed_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	label(meter,"km/h",Vector2(100,15),Vector2(55,27),15,MUTED)
	camera_button=button(meter,"시점",Vector2(98,42),Vector2(117,31),camera_pressed.emit)
	camera_button.add_theme_font_size_override("font_size",13)
	hazard_button=button(root,"F  △",Vector2(23,105),Vector2(105,38),hazard_pressed.emit)
	hazard_button.add_theme_font_size_override("font_size",14)
	hazard_bar=plate(hazard_button,Vector2.ZERO,Vector2(3,38),ACCENT)
	if show_intro and stage in Shorts.IDS:
		start_banner=plate(root,Vector2(141,100),Vector2(316,48),Color("#101e29de"))
		plate(start_banner,Vector2.ZERO,Vector2(3,48),ACCENT)
		var intro: String="X  우측 깜빡이    ·    E  우측 거울" if stage==1 else "%02d   %s      ·      F1  조작법"%[Shorts.IDS.find(stage)+1,TITLES[stage]]
		label(start_banner,intro,Vector2(15,0),Vector2(296,48),16,WHITE,true)
		var tw:=start_banner.create_tween()
		tw.tween_interval(2.3)
		tw.tween_property(start_banner,"modulate:a",0.0,.52)
		tw.tween_callback(start_banner.hide)
	help_panel=plate(root,Vector2(210,32),Vector2(860,135),PANEL)
	label(help_panel,CONTROLS,Vector2(24,11),Vector2(808,113),17,WHITE,true)
	if stage in Shorts.IDS:
		help_panel.position=Vector2(428,24)
		help_panel.size=Vector2(828,213)
		plate(help_panel,Vector2(24,137),Vector2(780,1),Color("#304653"))
		var rule:="차로를 바꾸기 전에 Z(왼쪽) 또는 X(오른쪽)로 깜빡이를 켜세요."
		var tip:="같은 차로를 따라갈 때는 조향만으로 회전을 판정하지 않습니다."
		if street.turn_entry:
			rule="차로 변경과 교차로 회전 전에는 Z(왼쪽) 또는 X(오른쪽)로 깜빡이를 켜세요. 비상등은 인정되지 않습니다."
			tip="좌회전은 Q로 왼쪽, 우회전은 Q와 E로 양쪽을 보세요. 확인은 각각 %d초간 유효하며 차로 변경 후 다시 확인하세요."%int(PracticeRules.CHECK_WINDOW)
		elif street.merge_path:
			rule="오르막은 한 차로로 이어집니다. 이 구간에서는 깜빡이와 시선 조작을 채점하지 않습니다."
			tip="양보선 앞에서 본선 차량과 주변 신호를 살피고, 지나가는 차가 있으면 먼저 보내세요."
		label(help_panel,rule,Vector2(24,144),Vector2(780,30),16,MINT,true)
		label(help_panel,tip,Vector2(24,174),Vector2(780,28),16)
		if street.turn_entry or not street.lane_dividers.is_empty():
			make_glance_tags(root,Vector2(141,105),135)
	help_panel.hide()

func update_drive(speed: float,view_name: String,objective: String,hint: String,remaining_meters: float,hazards_on:=false,hazard_lit:=false) -> void:
	if not speed_label: return
	speed_label.text=("R  " if speed<0 else "")+str(roundi(absf(speed)*3.6))
	camera_button.text="C   "+view_name
	objective_label.text=objective
	hint_label.text=hint
	distance_label.text="%d m"%roundi(maxf(0,remaining_meters))
	hazard_button.visible=minimap.stage in Shorts.IDS or hazards_on
	var next_state:=(2 if hazard_lit else 1) if hazards_on else 0
	if next_state!=hazard_ui_state:
		hazard_ui_state=next_state
		hazard_button.text="◀ △ ▶" if hazards_on and hazard_lit else ("△  ON" if hazards_on else "F  비상등")
		hazard_button.add_theme_stylebox_override("normal",style(Color("#bc541e") if hazards_on and hazard_lit else Color("#233542")))
		hazard_bar.color=ACCENT if hazards_on else MUTED

func instruments(car,stage: int,remaining: float,turned: bool,right_lane: bool,street: Street=null) -> void:
	if not dash: return
	dash.read(car,stage,remaining,turned,right_lane,street)
	var glancing: bool=absf(car.look_yaw)>.30
	# Keep speed available when the steering spokes cross the centre display.
	meter.visible=not dash.visible or glancing or car.free_pitch>.045 or absf(car.steering_wheel.rotation.z)>.61
	meter.position.x=28 if dash.visible and not glancing and not show_map else 1022
	map_panel.visible=show_map or car.active_view!=0
	if dash.route: hazard_button.position.y=193 if practice_panel else 161
	if meter.visible and car.turn_signal!=0 and dash.route:
		hazard_button.visible=true
		hazard_ui_state=-1
		hazard_button.text="◀  좌측" if car.turn_signal<0 else "우측  ▶"
		hazard_bar.color=MINT if car.hazard_lit else MUTED
		hazard_button.add_theme_stylebox_override("normal",style(Color("#226555") if car.hazard_lit else Color("#233542")))

func make_glance_tags(parent: Control,at: Vector2,width: float) -> void:
	for i in 2:
		var tag:=label(parent,["좌측 확인","우측 확인"][i],at+Vector2(i*(width+6),0),Vector2(width,34),15,WHITE,true)
		tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		tag.add_theme_stylebox_override("normal",style(Color("#0b1823ef")))
		tag.hide()
		glance_labels.append(tag)
		glance_bars.append(plate(tag,Vector2(0,32),Vector2(width,2),MINT))
		if parent==root: root.move_child(tag,help_panel.get_index())

func update_glances(rules,car=null) -> void:
	for i in glance_labels.size():
		var remaining: float=rules.left_check if i==0 else rules.right_check
		var tag:=glance_labels[i]
		var active: bool=car!=null and car.turn_signal==2*i-1
		tag.visible=remaining>0 or active
		glance_bars[i].size.x=tag.size.x*remaining/PracticeRules.CHECK_WINDOW
		if not tag.visible or not car: continue
		if start_banner: start_banner.hide()
		var caption: String=["좌측","우측"][i]+(" 확인" if remaining>0 else " 깜빡이")
		if active: caption=("◀  "+caption if i==0 else caption+"  ▶")
		tag.text=caption
		var tint:=MINT if active and car.hazard_lit else WHITE
		if tag.get_theme_color("font_color")!=tint: tag.add_theme_color_override("font_color",tint)

func update_practice(car,route: Route,s: float,rules: PracticeRules) -> void:
	if not practice_panel:
		help_panel.position=Vector2(428,24)
		help_panel.size=Vector2(828,249)
		plate(help_panel,Vector2(24,137),Vector2(780,1),Color("#304653"))
		label(help_panel,"깜빡이(Z / X)를 켜고 차로 변경과 좌회전은 이동할 쪽을, 우회전은 양쪽(Q와 E)을 보세요. 확인은 각각 %d초간 유효합니다."%int(PracticeRules.CHECK_WINDOW),Vector2(24,144),Vector2(780,30),16,MINT,true)
		label(help_panel,"과속   제한속도보다 %d km/h 넘게 빠른 상태가 %.1f초 이어지면 실패합니다."%[PracticeRules.OVER_BUFFER,PracticeRules.OVER_SECONDS],Vector2(24,174),Vector2(780,28),16)
		label(help_panel,"저속   앞이 트인 30 · 50 · 60 구간에서 각각 %d · %d · %d km/h 미만으로 %d초 주행하면 실패합니다."%[PracticeRules.flow_speed(30),PracticeRules.flow_speed(50),PracticeRules.flow_speed(60),int(PracticeRules.SLOW_SECONDS)],Vector2(24,203),Vector2(780,28),16)
		practice_panel=plate(root,Vector2(77,99),Vector2(340,47),Color("#0b1823ef"))
		root.move_child(practice_panel,help_panel.get_index())
		limit_bar=plate(practice_panel,Vector2.ZERO,Vector2(3,47),MINT)
		limit_label=label(practice_panel,"",Vector2(14,0),Vector2(85,47),19,WHITE,true)
		limit_hint=label(practice_panel,"",Vector2(103,0),Vector2(232,47),15,MINT,true)
		make_glance_tags(practice_panel,Vector2(0,53),167)
		guide_hint.text="주행연습  ·  F1"
	update_glances(rules)
	var limit:=route.speed_limit(s)
	var speed:=roundi(absf(car.speed)*3.6)
	var drop:=route.next_speed_drop(s)
	var color:=MINT
	var notice:="주행연습모드"
	if rules.over_time>0:
		color=Color("#ff846b")
		notice="과속   ·   감속하세요   %.1f초"%maxf(.1,PracticeRules.OVER_SECONDS-rules.over_time)
	elif rules.slow_time>=3:
		color=ACCENT
		notice="저속  ·  %d km/h 미만  ·  %d초 남음"%[PracticeRules.flow_speed(limit),ceili(PracticeRules.SLOW_SECONDS-rules.slow_time)]
	elif drop.x<=105:
		color=ACCENT
		notice="%d m 앞   ·   %d km/h 구간"%[ceili(drop.x),int(drop.y)]
	elif speed>limit:
		color=ACCENT
		notice="제한속도 초과   +%d km/h"%(speed-limit)
	limit_bar.color=color
	limit_label.text="제한  %d"%limit
	limit_hint.text=notice
	limit_hint.add_theme_color_override("font_color",color)

func update_course(car,route: Route,s: float,off_road: bool,view_name: String,rules: PracticeRules=null) -> void:
	if rules: update_practice(car,route,s,rules)
	var step:=route.next(s)
	var left:=maxf(0,route.length-s)
	var cue_data:=route.instruction(s)
	var dist:=maxf(0,cue_data[3]-s)
	var instruction:="%s   ·   %d m   %s"%[cue_data[0],roundi(dist),cue_data[1]]
	if step==route.marks.size()-1: instruction=route.end_label+"   ·   민트색 구역에 정차"
	if off_road: instruction="경로 이탈 주의   ·   차도로 복귀"
	var hint:="%s   /   %.2f km 남음"%[route.lane_hint(s),left*.001]
	if rules and not off_road and route.signal_turns.get(step,0)>0:
		var approach:=PracticeRules.Lanes.turn_at(route,step)-s
		if approach>0 and approach<=25: hint=rules.right_turn_hint(car)
	update_drive(car.speed,view_name,instruction,hint,left,car.hazards_on,car.hazard_lit)
	minimap.route=route
	dash.route=route
	dash.progress=s
	instruments(car,minimap.stage,dist,false,true)
	update_minimap(car.position,-car.basis.z,-car.camera.global_basis.z,0,route.at(route.length),false,true,0)

func toggle_map() -> void:
	show_map=not show_map

func help_visible() -> void:
	if help_panel: help_panel.visible=not help_panel.visible

func update_minimap(player_pos: Vector3, player_forward: Vector3, look_forward: Vector3, cross_z: float, goal_pos: Vector3, signal_red: bool, used_right_lane: bool, clock: float) -> void:
	if minimap and (map_panel.visible or minimap.stage in Shorts.IDS):
		minimap.player_pos = player_pos
		minimap.player_forward = player_forward
		minimap.look_forward = look_forward
		minimap.cross_z = cross_z
		minimap.goal_pos = goal_pos
		minimap.signal_red = signal_red
		minimap.used_right_lane = used_right_lane
		minimap.clock = clock
		minimap.queue_redraw()

func show_result(heading: String,_message: String,action: String,_success: bool,_paused: bool,sections: Array=[]) -> void:
	if start_banner:
		start_banner.hide()
		start_banner.queue_free()
		start_banner=null
	guide_hint.text = "키보드 · 마우스"
	pause_layer=plate(root,Vector2.ZERO,Vector2(1280,720),Color("#050d17ae"))
	pause_layer.mouse_filter=Control.MOUSE_FILTER_STOP
	var extra:=0 if sections.is_empty() else 56
	var card:=plate(pause_layer,Vector2(220,141-extra*.5),Vector2(840,438+extra),PANEL)
	plate(card,Vector2.ZERO,Vector2(840,4),MINT)
	label(card,"PAUSED     /     주행연습모드" if practice_panel else "PAUSED     /     주행 메뉴",Vector2(36,22),Vector2(680,32),15,MINT,true)
	label(card,heading,Vector2(34,63),Vector2(660,62),40,WHITE,true)
	label(card,CONTROLS,Vector2(37,133),Vector2(775,121),16,WHITE)
	label(card,"패드    RT / LT 전진 · 제동 및 후진      B 급제동      A 비상등      Y 시점      LB / RB 좌우 확인",Vector2(37,259),Vector2(774,38),15,MUTED)
	if not sections.is_empty():
		label(card,"다시 연습",Vector2(36,312),Vector2(103,44),16,MINT,true)
		for i in sections.size():
			var section: String=sections[i]
			var item:=button(card,section,Vector2(138+134*i,312),Vector2(128,44),practice_requested.emit.bind(section))
			item.add_theme_font_size_override("font_size",16)
			item.tooltip_text="해당 구간을 처음 지났을 때의 차량과 신호를 복원합니다."
	button(card,action+"   Esc",Vector2(36,342+extra),Vector2(220,56),primary_pressed.emit,true)
	button(card,"재시작",Vector2(268,342+extra),Vector2(165,56),retry_pressed.emit)
	button(card,"설정",Vector2(445,342+extra),Vector2(155,56),show_settings)
	button(card,"코스 메뉴" if minimap and minimap.route else "구간 선택",Vector2(612,342+extra),Vector2(192,56),menu_pressed.emit)

func resume_drive() -> void:
	guide_hint.text = "주행연습  ·  F1" if practice_panel else "F1   전체 조작법"
	if pause_layer:
		root.remove_child(pause_layer)
		pause_layer.queue_free()
		pause_layer=null

func show_settings() -> void:
	if settings_open: return
	settings_open=true
	modal=plate(root,Vector2.ZERO,Vector2(1280,720),Color("#060e19c2"))
	modal.mouse_filter=Control.MOUSE_FILTER_STOP
	var card:=plate(modal,Vector2(302,80),Vector2(676,560),Color("#111e29"))
	plate(card,Vector2.ZERO,Vector2(676,4),MINT)
	label(card,"주행 설정",Vector2(36,22),Vector2(540,60),36,WHITE,true)
	var specs:=[["volume","전체 음량",0.,1.,.05],["sensitivity","조향 감도",.6,1.5,.05],["fov","운전석 화각",64.,88.,1.],["height","시트 높이",-.075,.075,.005],["motion","카메라 움직임",0.,1.,.05]]
	for i in specs.size():
		var spec: Array=specs[i]
		var y:=97+i*52
		label(card,spec[1],Vector2(38,y),Vector2(200,40),18,WHITE,true)
		var slider:=HSlider.new()
		slider.min_value=spec[2]
		slider.max_value=spec[3]
		slider.step=spec[4]
		slider.value=profile.values[spec[0]]
		slider.position=Vector2(240,y+5)
		slider.size=Vector2(284,30)
		slider.focus_mode=Control.FOCUS_NONE
		card.add_child(slider)
		var value_label:=label(card,"",Vector2(527,y),Vector2(108,40),16,MINT,true)
		value_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		change_value(slider.value,spec[0],value_label)
		slider.value_changed.connect(change_value.bind(spec[0],value_label))
	var flags:=[["economy","경량 그래픽  ·  그림자 거리는 코스 진입 시 적용"],["auto_replay","사고 직후 자동 리플레이"]]
	for i in flags.size():
		var flag: Array=flags[i]
		label(card,flag[1],Vector2(38,360+i*46),Vector2(486,40),17,WHITE)
		var on: bool=profile.values[flag[0]]
		var toggle:=button(card,"켜짐" if on else "꺼짐",Vector2(543,364+i*46),Vector2(92,34),toggle_option.bind(flag[0]))
		toggle.name=flag[0]
		toggle.add_theme_font_size_override("font_size",15)
	button(card,"저장하고 닫기      Esc",Vector2(36,481),Vector2(604,50),close_settings,true)

func change_value(value: float, key: String, target: Label) -> void:
	profile.values[key]=value
	target.text=("%d°"%roundi(value)) if key=="fov" else ("%.1f cm"%(value*100) if key=="height" else "%d%%"%roundi(value*100))

func toggle_option(key: String) -> void:
	profile.values[key]=not profile.values[key]
	var toggle:=modal.find_child(key,true,false) as Button
	toggle.text="켜짐" if profile.values[key] else "꺼짐"

func close_settings() -> void:
	if not settings_open: return
	settings_open=false
	modal.queue_free()
	profile.save()
	options_closed.emit()

func report_card(data: Dictionary,rec) -> void:
	clear()
	var ok: bool=data.success
	var tint:=MINT if ok else ACCENT
	plate(root,Vector2.ZERO,Vector2(1280,720),Color("#08111b54"))
	var card:=plate(root,Vector2(36,58),Vector2(534,604),PANEL)
	plate(card,Vector2.ZERO,Vector2(534,4),tint)
	var section: String=("주행연습모드" if data.get("practice",false) else "자유모드")+"    /    "+str(data.get("journey",""))
	var in_course:=Catalog.DIRECTIONS.has(data.stage)
	if not in_course: section="주행 분석     /     %02d    %s"%[Shorts.IDS.find(data.stage)+1,TITLES[data.stage]]
	label(card,section,Vector2(32,23),Vector2(476,33),16,tint,true)
	label(card,data.title,Vector2(30,63),Vector2(486,61),36,WHITE,true)
	wrapped(card,data.detail.replace("\n"," "),Vector2(32,132),Vector2(468,96),18,WHITE)
	plate(card,Vector2(32,240),Vector2(470,1),Color("#304653"))
	var reaction: String="기록 없음" if rec.brake_at<0 else "%.2f초"%maxf(0,rec.brake_at-rec.danger_at)
	var rows: Array=[["주행 평가" if ok else "종료 시 속도","%d / 100"%data.points if ok else "%.1f km/h"%data.speed],["주행 시간    /    최고 속도","%.1f초    /    %.0f km/h"%[data.time,rec.max_speed*3.6]],["상황 시작 후 첫 제동",reaction],["최소 앞차 간격","%.1f m"%rec.min_gap if rec.min_gap<INF else "해당 없음"],["좌우 확인","%s    /    %s"%["좌측 확인" if rec.checked_left else "좌측 미확인","우측 확인" if rec.checked_right else "우측 미확인"]]]
	if in_course:
		rows[2]=["경로 진행 거리","%.2f km"%(data.distance*.001)]
		rows[4]=["적색 신호 통과","%d회"%data.violations]
		if data.get("practice",false):
			if data.impact_kmh>=0:
				rows[0]=["충돌 직전 속도","%.1f km/h"%data.impact_kmh]
			var response: String="제동 기록 없음" if data.responses==0 else "평균 %.2f초"%data.reaction
			rows[4]=["돌발 상황   /   첫 제동","%d회    /    %s"%[data.hazards,response]]
	elif data.has("safe_merge"):
		rows[4]=["본선 합류","안전하게 합류" if data.safe_merge else "합류 미완료"]
	elif data.stage==Shorts.CROSSING:
		rows[2]=["첫 제동 시 정지선까지 거리","%.1f m"%data.brake_distance if data.brake_distance>=0 else "제동 기록 없음"]
		rows[3]=["정차 시 정지선까지 거리","%.1f m"%data.stop_margin if data.stop_margin>=0 else "정차 기록 없음"]
		rows[4]=["우측 방향지시등","사용" if rec.used_signal else "미사용"]
	elif data.stage==1:
		var front: String="전방 미확인" if rec.front_return<0 else "전방 %.2f초"%maxf(0.0,rec.front_return-rec.danger_at)
		rows[2][0]="앞차 제동 후 첫 제동"
		rows[4]=["앞차 제동 후 시선",front+"   /   "+("우측 재확인" if rec.pass_checked else "우측 미확인")]
	if data.has("move_failure"):
		rows[4]=["진입 시 확인",data.move_failure]
	for i in rows.size():
		label(card,rows[i][0],Vector2(32,254+36*i),Vector2(235,33),16,MUTED)
		label(card,rows[i][1],Vector2(254,254+36*i),Vector2(245,33),17,tint if i==0 else WHITE,true).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	button(card,data.action,Vector2(32,463),Vector2(234,53),primary_pressed.emit,true)
	if in_course and ok:
		button(card,"단편 모드로 이동",Vector2(278,463),Vector2(224,53),short_requested.emit)
	else:
		button(card,"코스 메뉴" if in_course else "구간 선택",Vector2(278,463),Vector2(224,53),menu_pressed.emit)
	if rec.span>.1:
		button(card,"P   리플레이",Vector2(32,530),Vector2(234,46),replay_requested.emit)
	if rec.can_resume:
		button(card,"T   직전부터 운전",Vector2(278,530),Vector2(224,46),rewind_requested.emit)
	elif ok:
		button(card,"다시 주행",Vector2(278,530),Vector2(224,46),retry_pressed.emit)

func show_replay(rec) -> void:
	clear()
	var panel:=plate(root,Vector2(44,556),Vector2(1192,136),PANEL)
	playback_text=label(panel,"",Vector2(24,7),Vector2(1120,36),17,MINT,true)
	var track:=plate(panel,Vector2(24,51),Vector2(1144,5),Color("#384856"))
	playback_bar=plate(track,Vector2.ZERO,Vector2(1,5),MINT)
	for event_time: float in [rec.danger_at,rec.brake_at]:
		var t: float=event_time-rec.frames[0].t
		if t>=0 and t<=rec.span:
			plate(track,Vector2(1144*t/rec.span,-4),Vector2(3,13),ACCENT if event_time==rec.danger_at else WHITE)
	var seek:=plate(panel,Vector2(24,42),Vector2(1144,24),Color.TRANSPARENT)
	seek.mouse_filter=Control.MOUSE_FILTER_STOP
	seek.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	seek.gui_input.connect(scrub_input)
	var actions:=[["back","- 0.5초",115],["pause","일시정지",150],["ahead","+ 0.5초",115],["rate","0.65x",110],["view","C  시점",130],["close","결과 보기",152]]
	var x:=24
	for spec in actions:
		var item:=button(panel,spec[1],Vector2(x,73),Vector2(spec[2],43),replay_action.emit.bind(spec[0]))
		item.add_theme_font_size_override("font_size",16)
		if spec[0]=="pause": playback_toggle=item
		if spec[0]=="rate": playback_rate=item
		x+=spec[2]+10
	if rec.can_resume: button(panel,"T   여기서 운전",Vector2(945,73),Vector2(222,43),rewind_requested.emit,true)

func scrub_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT) or (event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT):
		replay_seek.emit(event.position.x/1144.0)

func update_replay(rec,view: int,car) -> void:
	playback_bar.size.x=1144.0*rec.cursor/maxf(rec.span,.001)
	playback_text.text="REPLAY     /     %s          -%.2f초           %d km/h         %s     %s"%[car.CAMERA_NAMES[view],rec.span-rec.cursor,roundi(absf(car.speed)*3.6),("후진 " if car.reversing else "")+("브레이크" if car.braking else ""),"비상등" if car.hazards_on else ("좌측 지시등" if car.turn_signal<0 else ("우측 지시등" if car.turn_signal>0 else ""))]
	playback_toggle.text="일시정지" if rec.going else ("다시 보기" if rec.cursor>=rec.span else "재생")
	playback_rate.text="%.2fx"%rec.rate
