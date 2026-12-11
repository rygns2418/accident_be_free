extends CanvasLayer

signal stage_chosen(index: int)
signal primary_pressed
signal menu_pressed
signal pause_pressed
signal camera_pressed
signal hazard_pressed

const Street = preload("res://scripts/street.gd")
const INK := Color("#182d30")
const PANEL := Color("#142a2df5")
const WHITE := Color("#f6f1df")
const MUTED := Color("#b9cac3")
const ACCENT := Color("#ffaf70")
const MINT := Color("#8cd5b1")
const TITLES := ["골목 끝 우회전", "세 번째 차로", "오르막 합류로", "야간 직선도로", "스쿨존 횡단보도"]
const BRIEFS := [
	"골목 끝에서 왼쪽 본선 차량을 살피고,\n우회전해 민트색 도착 구역에 진입하세요.",
	"주행 흐름을 유지하며 오른쪽 거울(E)을 확인하고,\n3차로로 옮겨 우회전해 도착 구역에 진입하세요.",
	"오르막 전용 우회전차로는 좌회전 시야가 가려집니다.\n주변 신호를 읽어 바로 합류한 뒤 직진하세요.",
	"어두운 왕복 4차로, 끝 차선에 불법주차가 이어집니다.\n전방을 주시하며 끝까지 직진해 도착 구역에 진입하세요.",
	"양쪽 갓길에 주차된 차량이 많은 낮 시간 생활도로입니다.\n전방 흐름을 살피며 직진해 도착 구역에 진입하세요.",
]
const OBJECTIVES := ["우회전해 도착 구역으로", "앞차 안전거리 확보", "전용 우회전차로로 진입", "직진해 도착 구역으로", "직진해 도착 구역으로"]
const HINTS := [
	"정지선 앞에서 Q 왼쪽 확인 · 양보",
	"25~33 km/h 유지 · 너무 느리면 뒤차 추돌",
	"우측 분기 차로로 올라가 주변 신호 확인",
	"야간 시야 주의 · Space 급제동",
	"초반 흐름 유지 · 주변 시야 주의",
]
const START_BANNERS := [
	"미션  ·  우회전해 민트색 도착 구역에 들어가세요",
	"미션  ·  3차로로 옮겨 우회전 후 도착 구역에 들어가세요",
	"미션  ·  전용 우회전차로로 합류해 도착 구역에 들어가세요",
	"미션  ·  직진해 민트색 도착 구역에 들어가세요",
	"미션  ·  직진해 민트색 도착 구역에 들어가세요",
]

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
		else:
			center = Vector2(0.0, clampf(player_pos.z - 22.0, 2.0, 82.0))
		return size * 0.5 + (world - center) * map_scale()

	func map_scale() -> float:
		var span := Vector2(69.0, 47.0) if stage == 0 else (Vector2(67.0, 71.0) if stage == 1 else (Vector2(92.0, 72.0) if stage == 2 else (Vector2(36.0, 62.0) if stage == 3 else Vector2(34.0, 58.0))))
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
		var lane_x := 0.0 if stage == 0 else 4.28
		var radius := 7.1
		if stage == 0:
			pts.append(to_map(Vector2(0.0, 32.0)))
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

	func _draw() -> void:
		var s := map_scale()
		draw_rect(Rect2(Vector2.ZERO, size), Color("#193034"))
		var road_tint := Color("#4f6168")
		var main_top := to_map(Vector2(0.0, cross_z - 5.2)).y
		var main_bottom := to_map(Vector2(0.0, cross_z + 5.2)).y
		if stage != 3 and stage != 4:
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

func _ready() -> void:
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE

func clear() -> void:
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
	var tint := ACCENT if primary else (Color("#42615b") if selected else Color("#2f4648"))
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

func show_menu(stage: int) -> void:
	clear()
	var panel := plate(root, Vector2.ZERO, Vector2(436, 656), PANEL)
	pin(panel, Vector2(0, 0.5), Vector2(40, -328))
	plate(panel, Vector2.ZERO, Vector2(436, 5), ACCENT)
	label(panel, "ACCIDENT  /  BEFREE", Vector2(30, 18), Vector2(360, 24), 16, ACCENT, true)
	label(panel, "사각지대", Vector2(26, 42), Vector2(380, 82), 56, WHITE, true)
	plate(panel, Vector2(30, 132), Vector2(376, 1), Color("#50615e"))
	label(panel, "주행 구간 선택", Vector2(30, 144), Vector2(360, 26), 18, MUTED, true)
	for i in range(TITLES.size()):
		var mark := "   ●" if i == stage else ""
		var btn := button(panel, "%02d    %s%s" % [i+1, TITLES[i], mark], Vector2(30, 178+i*44), Vector2(376, 37), stage_chosen.emit.bind(i), false, i == stage)
		btn.add_theme_font_size_override("font_size", 16)
	label(panel, BRIEFS[stage], Vector2(32, 408), Vector2(372, 84), 16)
	button(panel, "주행 시작     →", Vector2(30, 514), Vector2(376, 54), primary_pressed.emit, true)
	label(panel, "1 · 2 · 3 · 4 · 5   구간 선택      Enter   시작", Vector2(32, 594), Vector2(376, 30), 14, MUTED)

func show_drive(stage: int, show_intro := true) -> void:
	clear()
	var route := plate(root, Vector2(24, 20), Vector2(328, 88), PANEL)
	plate(route, Vector2.ZERO, Vector2(4, 88), ACCENT)
	label(route, "미션  %02d   ·   %s" % [stage+1, TITLES[stage]], Vector2(16, 7), Vector2(298, 22), 14, ACCENT, true)
	objective_label = label(route, OBJECTIVES[stage], Vector2(16, 29), Vector2(300, 32), 21, WHITE, true)
	hint_label = label(route, HINTS[stage], Vector2(16, 60), Vector2(300, 21), 13, MUTED)
	var nav_card := plate(root, Vector2.ZERO, Vector2(280, 138), PANEL)
	pin(nav_card, Vector2(0.5, 0), Vector2(-140, 18))
	plate(nav_card, Vector2.ZERO, Vector2(280, 3), MINT)
	var nav_heading := "미션 지도  ·  여기로 이동 ↑" if (stage == 3 or stage == 4) else "미션 지도  ·  여기로 이동 →"
	label(nav_card, nav_heading, Vector2(12, 6), Vector2(204, 22), 13, MINT, true)
	distance_label = label(nav_card, "", Vector2(208, 6), Vector2(60, 22), 14, WHITE, true)
	distance_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	minimap = NavMap.new()
	minimap.stage = stage
	minimap.label_font = bold
	minimap.clip_contents = true
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nav_card.add_child(minimap)
	minimap.position = Vector2(8, 32)
	minimap.size = Vector2(264, 98)
	if show_intro:
		start_banner = plate(root, Vector2.ZERO, Vector2(460, 58), PANEL)
		pin(start_banner, Vector2(0.5, 0), Vector2(-230, 166))
		plate(start_banner, Vector2.ZERO, Vector2(4, 58), MINT)
		var main_msg := label(start_banner, START_BANNERS[stage], Vector2(18, 6), Vector2(428, 26), 16, WHITE, true)
		main_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var sub_msg := label(start_banner, HINTS[stage], Vector2(18, 31), Vector2(428, 20), 13, MINT)
		sub_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var tween := start_banner.create_tween()
		tween.tween_interval(2.8)
		tween.tween_property(start_banner, "modulate:a", 0.0, 0.8)
		tween.tween_callback(start_banner.hide)
	camera_button = button(root, "", Vector2.ZERO, Vector2(164, 42), camera_pressed.emit)
	pin(camera_button, Vector2(1, 0), Vector2(-255, 23))
	var pause := button(root, "Ⅱ", Vector2.ZERO, Vector2(57, 42), pause_pressed.emit)
	pin(pause, Vector2(1, 0), Vector2(-80, 23))
	var hazard_card := plate(root, Vector2.ZERO, Vector2(106, 71), PANEL)
	pin(hazard_card, Vector2.ONE, Vector2(-287, -94))
	hazard_bar = plate(hazard_card, Vector2.ZERO, Vector2(106, 4), Color("#46595b"))
	hazard_button = button(hazard_card, "F  △\n비상등", Vector2(6, 10), Vector2(94, 55), hazard_pressed.emit)
	hazard_button.add_theme_font_size_override("font_size", 15)
	var meter := plate(root, Vector2.ZERO, Vector2(147, 71), PANEL)
	pin(meter, Vector2.ONE, Vector2(-171, -94))
	speed_label = label(meter, "0", Vector2(10, 4), Vector2(72, 60), 39, WHITE, true)
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label(meter, "km/h", Vector2(88, 28), Vector2(52, 28), 16, MINT, true)
	var keys := plate(root, Vector2.ZERO, Vector2(736, 43), PANEL)
	pin(keys, Vector2(0, 1), Vector2(24, -66))
	label(keys, "WASD / 방향키  운전    Space  제동    F  비상등    Q·E  좌우 보기    C  시점    R  재시작", Vector2(14, 3), Vector2(710, 36), 15, WHITE, true)

func update_drive(speed: float, view_name: String, objective: String, hint: String, remaining_meters: float, hazards_on := false, hazard_lit := false) -> void:
	if speed_label:
		speed_label.text = str(roundi(absf(speed)*3.6))
		camera_button.text = "C    " + view_name
		objective_label.text = objective
		hint_label.text = hint
		distance_label.text = "%d m" % roundi(maxf(0.0, remaining_meters))
		if hazard_button:
			var next_state := (2 if hazard_lit else 1) if hazards_on else 0
			if next_state != hazard_ui_state:
				hazard_ui_state = next_state
				hazard_button.text = ("◀ ▲ ▶\n비상등 ON" if hazard_lit else "△\n비상등 ON") if hazards_on else "F  △\n비상등"
				var btn_tint := Color("#d96b1f") if hazard_lit else (Color("#5a371a") if hazards_on else Color("#24393b"))
				hazard_button.add_theme_stylebox_override("normal", style(btn_tint))
				hazard_button.add_theme_stylebox_override("hover", style(btn_tint.lightened(0.11)))
				hazard_button.add_theme_stylebox_override("pressed", style(btn_tint.darkened(0.08)))
				hazard_bar.color = Color("#ffbd3d") if hazard_lit else (Color("#8f5522") if hazards_on else Color("#46595b"))

func update_minimap(player_pos: Vector3, player_forward: Vector3, look_forward: Vector3, cross_z: float, goal_pos: Vector3, signal_red: bool, used_right_lane: bool, clock: float) -> void:
	if minimap:
		minimap.player_pos = player_pos
		minimap.player_forward = player_forward
		minimap.look_forward = look_forward
		minimap.cross_z = cross_z
		minimap.goal_pos = goal_pos
		minimap.signal_red = signal_red
		minimap.used_right_lane = used_right_lane
		minimap.clock = clock
		minimap.queue_redraw()

func show_result(heading: String, message: String, action: String, success: bool, paused: bool) -> void:
	clear()
	plate(root, Vector2.ZERO, root.size, Color("#12272d66"))
	var card := plate(root, Vector2.ZERO, Vector2(510, 304), PANEL)
	pin(card, Vector2(0.5, 0.5), Vector2(-255, -152))
	var tint := MINT if success else ACCENT
	plate(card, Vector2.ZERO, Vector2(510, 5), tint)
	var kicker := "PAUSED" if paused else ("ROUTE COMPLETE" if success else "DRIVE REPORT")
	label(card, kicker, Vector2(28, 22), Vector2(450, 28), 16, tint, true)
	label(card, heading, Vector2(25, 56), Vector2(459, 68), 44, WHITE, true)
	label(card, message, Vector2(29, 134), Vector2(446, 64), 19, MUTED)
	button(card, action, Vector2(28, 226), Vector2(246, 52), primary_pressed.emit, true)
	button(card, "구간 선택", Vector2(288, 226), Vector2(194, 52), menu_pressed.emit)
