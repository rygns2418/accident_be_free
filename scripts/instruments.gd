extends Control
const F = preload("res://fonts/Pretendard-Regular.woff2")
const B = preload("res://fonts/Pretendard-Bold.woff2")
const Shorts = preload("res://scripts/short_stages.gd")
const Crossing = preload("res://scripts/crossing_street.gd")
var speed := 0
var km := 76
var stage := 0
var night := false
var gear := "D"
var rpm := 0
var braking := false
var brake_on := false
var lit := false
var blink_side := 0
var wheel := 0.0
const City=preload("res://scripts/dongtan_route.gd")
var route: City
var progress:=0.0
var car_pos:=Vector3.ZERO
var facing:=Vector3.FORWARD
var is_turn := false
var nav_hint := ""
var gas := 0.0
var prev := []
func read(car, section: int, remaining: float, turned: bool, right_lane: bool, cross_z: float) -> void:
	stage=section
	if route:
		car_pos=car.position
		facing=-car.basis.z
		queue_redraw()
	is_turn=stage in [0,1,2,Shorts.CROSSING] and not turned
	nav_hint="목적지까지"
	var meters:=remaining
	if is_turn:
		nav_hint="교차로까지"
		meters=maxf(0.0,car.position.z-cross_z-4.9)
		if stage==0:
			nav_hint="정지선까지"
			meters=maxf(0.0,car.position.z-8.26)
		elif stage==1 and not right_lane:
			nav_hint="3차로 진입"
			meters=maxf(0.0,car.position.z-22)
		elif stage==2: nav_hint="우측 분기"
		elif stage==Shorts.CROSSING:
			meters=maxf(0.0,car.position.z-Crossing.SOUTH-car.HALF_LENGTH)
		if meters<=.2: nav_hint="주변 확인"
	km=roundi(meters)
	speed=roundi(absf(car.speed)*3.6)
	gear="R" if car.reversing else "D"+str(car.gear)
	rpm=roundi(car.rpm/100.0)
	gas=snappedf(car.throttle,.1)
	braking=car.braking
	brake_on=car.hazards_on
	lit=car.hazard_lit
	blink_side=car.turn_signal
	wheel=snappedf(-rad_to_deg(car.steering_wheel.rotation.z),1.5)
	var current:=[stage,is_turn,nav_hint,km,speed,gear,rpm,gas,braking,brake_on,lit,blink_side,wheel]
	if current!=prev:
		prev=current
		queue_redraw()
	# Slide with the head during glances, leaving the mirrors unobstructed.
	visible=car.active_view==0 and absf(car.look_yaw)<.64
	if visible:
		pivot_offset=Vector2(640,635)
		position=Vector2(tan(car.look_yaw)*840,clampf((car.head_pitch+car.free_pitch)*740+car.eye_offset*530,-100,24))
		rotation=car.head_roll
		modulate.a=1.0-smoothstep(.12,.54,absf(car.look_yaw))

func shade(hex: String) -> Color:
	return Color(hex).darkened(0.58 if night else 0.0)
func box(x: float,y: float,w: float,h: float,r: int,col: Color,border:=Color.TRANSPARENT,width:=0) -> void:
	var sb=StyleBoxFlat.new()
	sb.bg_color=col
	sb.border_color=border
	sb.set_corner_radius_all(r)
	sb.set_border_width_all(width)
	draw_style_box(sb,Rect2(x,y,w,h))
func txt(t: String,x: float,y: float,sz: int,col: Color,bold:=false,center:=false) -> void:
	var font=B if bold else F
	var dx=font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x*0.5 if center else 0.0
	draw_string(font,Vector2(x-dx,y),t,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,col)
func arc(c: Vector2,r: float,a: float,b: float,cl: Color,w: float) -> void:
	draw_arc(c,r,deg_to_rad(a),deg_to_rad(b),clampi(ceili(absf(b-a)*.83),3,160),cl,w,true)
func stroke(pts: Array,cl: Color,w: float) -> void:
	draw_polyline(PackedVector2Array(pts),cl,w,true)
func _draw() -> void:
	night=stage==3
	var ice=Color("#eaefed") if not night else Color("#c4d6dc")
	var accent=Color("#8dddc6") if not night else Color("#6bbba9")
	var mid=Color("#9daeb1") if not night else Color("#708388")
	var line=Color("#34454a") if not night else Color("#253137")
	# Dashboard top and continuous trim
	draw_colored_polygon(PackedVector2Array([Vector2(-170,701),Vector2(206,529),Vector2(295,497),Vector2(1210,497),Vector2(1450,515),Vector2(1450,855),Vector2(-170,855)]),shade("#2b343a"))
	stroke([Vector2(-5,630),Vector2(206,529),Vector2(295,497),Vector2(1210,497),Vector2(1286,503)],shade("#414e55"),3)
	draw_colored_polygon(PackedVector2Array([Vector2(-170,696),Vector2(292,565),Vector2(1450,564),Vector2(1450,855),Vector2(-170,855)]),shade("#1c2328"))
	stroke([Vector2(-1,650),Vector2(292,564),Vector2(1280,564)],shade("#677177"),3)
	stroke([Vector2(-1,655),Vector2(292,569),Vector2(1280,569)],shade("#10161b"),5)
	for i in range(25):
		var pt=Vector2(17+i*12,665-i*3.38)
		draw_line(pt,pt+Vector2(6,-1.7),shade("#545b61"),1.4,true)
	box(115,631,224,77,17,shade("#10181b"),shade("#687378"),3)
	for i in 5:
		box(125,641+i*13,203,5,2,shade("#333c41"))
		draw_line(Vector2(126,641+i*13),Vector2(327,641+i*13),shade("#4c575a"),1.4,true)
	box(196,655,56,15,4,shade("#232b30"),shade("#717c7d"),1)
	# Instrument binnacle
	box(343,491,592,322,82,shade("#272f35"),shade("#465157"),3)
	box(355,503,570,315,76,shade("#12191e"),shade("#111a20"),3)
	box(372,520,536,310,60,Color("#0d161b") if not night else Color("#080f13"),shade("#343f45"),3)
	var dial=Vector2(636,705)
	arc(dial,145,200,340,line,5)
	arc(dial,145,200,200+140*float(speed)/120.0,accent,5)
	for i in range(25):
		var dir=Vector2.RIGHT.rotated(deg_to_rad(200+i*140.0/24))
		var major=i%4==0
		draw_line(dial+dir*138,dial+dir*(129 if major else 134),mid if major else line,2.0 if major else 1.5,true)
		if major:
			var p=dial+dir*112
			txt(str(i*5),p.x,p.y+5,13,mid,false,true)
	txt(str(speed),636,673,69,ice,true,true)
	txt("km/h",636,695,15,mid,false,true)
	txt(gear,482,672,23,accent,true,true)
	txt("BRAKE" if braking else "RPM",792,671,14,Color("#ff8567") if braking else accent,true,true)
	for i in 8:
		box(767+i*7,685,4,7,1,accent if i<rpm/5 else line)
	for i in 6:
		box(459+i*8,686,5,5,1,accent if i<roundi(gas*6) else line)
	# Central wheel rim
	var hub=Vector2(637,801)
	arc(hub,298,184,356,shade("#0a1014"),58)
	arc(hub,300,184,356,shade("#181f24"),51)
	arc(hub,308,185,355,shade("#222a30"),29)
	arc(hub,317,185,355,shade("#30393f"),8)
	arc(hub,323,185,355,shade("#424c51"),2)
	arc(hub,277,185,355,shade("#414b4d"),2)
	for i in range(84):
		arc(hub,280,188+i*1.96,189+i*1.96,shade("#586368"),1.3)
	arc(hub,300,268.6+wheel,271.4+wheel,shade("#b3bebe"),50)
	for side in [-1,1]:
		if lit and (brake_on or blink_side==side):
			txt("◀" if side<0 else "▶",636+side*105,595,23,Color("#59fba6"),true,true)
	if brake_on: txt("△",636,548,22,Color("#ff805d"),true,true)
	# Compact in-dash route display
	box(957,508,352,216,24,shade("#11191e"),shade("#596468"),2)
	box(970,520,323,190,14,Color("#112027") if not night else Color("#0d191e"))
	if route:
		course_screen(ice,accent,mid)
		return
	var x=1065
	for i in [0,1,2]:
		draw_line(Vector2(979,548+i*55),Vector2(1131,548+i*55),Color("#283940"),5,true)
	for i in [0,1,2]:
		draw_line(Vector2(1008+i*57,525),Vector2(1008+i*57,700),Color("#293941"),5,true)

	var line_points=[Vector2(x,700),Vector2(x,617),Vector2(x,592),Vector2(x+5,584),Vector2(x+12,580),Vector2(1133,580)] if is_turn else [Vector2(x,700),Vector2(x,523)]
	stroke(line_points,Color("#33474d"),16)
	stroke(line_points,accent,5)
	draw_circle(Vector2(x,647),17,Color("#14252b"),true,-1,true)
	draw_circle(Vector2(x,647),15,Color("#365a61"),true,-1,true)
	draw_colored_polygon(PackedVector2Array([Vector2(x,636),Vector2(x+9,656),Vector2(x,652),Vector2(x-9,656)]),ice)
	draw_line(Vector2(1133,531),Vector2(1133,696),line,1.6)
	if is_turn:
		stroke([Vector2(1161,582),Vector2(1161,562),Vector2(1164,556),Vector2(1171,552),Vector2(1194,552)],accent,4)
		stroke([Vector2(1183,541),Vector2(1195,552),Vector2(1183,563)],accent,4)
	else:
		stroke([Vector2(1173,585),Vector2(1173,542)],accent,4)
		stroke([Vector2(1159,556),Vector2(1173,542),Vector2(1187,556)],accent,4)
	txt("우회전" if is_turn else "직진",1153,617,24,ice,true)
	txt(nav_hint,1153,641,15,mid)
	txt("지금" if is_turn and km==0 else str(km)+" m",1153,680,22,accent,true)


const NAV_BOUNDS:=Rect2(982,532,144,165)

func side_road(path: PackedVector3Array,origin: Vector2,axis: Vector3,width: float) -> void:
	var line:=PackedVector2Array()
	for point in path:
		var delta:=point-car_pos
		var p:=origin+Vector2(axis.dot(delta),-facing.dot(delta))*1.88
		if NAV_BOUNDS.has_point(p): line.append(p)
	if line.size()>1: draw_polyline(line,Color("#32464c"),width,true)

func road_map(city: City,origin: Vector2,axis: Vector3) -> void:
	for j in route.junctions:
		if j<progress-32 or j>progress+87 or city.crossing_only(j): continue
		if not city.homebound and j==city.fork: continue
		var path:=PackedVector3Array()
		var at:=city.frame(j-16).translated_local(Vector3(0,0,-17))
		for x in range(-53,54,2):
			path.append(at*Vector3(x,0,0))
		side_road(path,origin,axis,8)
		var index:=city.marks.find(j)
		if city.signal_turns.has(index) and index>0:
			path.clear()
			for z in range(0,55,2): path.append(at*Vector3(0,0,-z))
			side_road(path,origin,axis,11)
	if city.homebound: return
	for j in [city.fork,city.bridge-20]:
		if j<progress-47 or j>progress+128: continue
		var branch:=PackedVector3Array()
		for k in range(int(city.split_start(j)-j),18,2):
			branch.append(city.spot(j+k,city.exit_offset(j+k,j)))
		side_road(branch,origin,axis,9)
	if progress>city.marks[4]-108 and progress<city.school:
		var through:=PackedVector3Array()
		for k in range(-24,78,2):
			var s:=progress+k
			through.append(city.spot(s,city.main_edge(s)-3.6))
		side_road(through,origin,axis,10)
	if absf(progress-city.marks[5])<96:
		var ramp:=PackedVector3Array()
		for k in range(-22,86,2):
			var s:=city.marks[5]+k
			ramp.append(city.spot(s,city.ramp_offset(s)))
		side_road(ramp,origin,axis,8)

func course_screen(ice: Color,accent: Color,mid: Color) -> void:
	var points:=PackedVector2Array()
	var origin:=Vector2(1054,657)
	var axis:=facing.cross(Vector3.UP)
	road_map(route,origin,axis)
	for i in range(-16,70):
		var delta:=route.guidance(progress+i*1.25)-car_pos
		var p:=origin+Vector2(axis.dot(delta),-facing.dot(delta))*1.88
		if i>0 and not NAV_BOUNDS.has_point(p): break
		if NAV_BOUNDS.has_point(p): points.append(p)
	if points.size()>1:
		draw_polyline(points,Color("#33474d"),12,true)
		draw_polyline(points,accent,4,true)
	draw_circle(origin,15,Color("#365a61"),true,-1,true)
	draw_colored_polygon(PackedVector2Array([origin+Vector2(0,-10),origin+Vector2(9,9),origin+Vector2(0,5),origin+Vector2(-9,9)]),ice)
	draw_line(Vector2(1133,531),Vector2(1133,696),Color("#34454a"),1.6)
	var i:=route.next(progress)
	var cue:=route.instruction(progress)
	var symbol: String=cue[2]
	var parking:=i==route.marks.size()-1
	txt(symbol,1194,575,38,accent,true,true)
	txt("정차" if parking else cue[1],1194,615,16 if str(cue[1]).length()>4 else 20,ice,true,true)
	var label: String=cue[0]
	txt(route.end_label if parking else label,1194,641,14 if label.length()>6 else 15,mid,false,true)
	txt("지금" if km<=3 else str(km)+" m",1194,680,21,accent,true,true)
