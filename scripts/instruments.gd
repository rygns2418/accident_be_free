extends Control
# Two areas of one live texture drive the glass panels in the cabin.
const F = preload("res://fonts/Pretendard-Regular.woff2")
const B = preload("res://fonts/Pretendard-Bold.woff2")
const Shorts = preload("res://scripts/short_stages.gd")
const Street = preload("res://scripts/street.gd")
const Crossing = preload("res://scripts/crossing_street.gd")
const City = preload("res://scripts/dongtan_route.gd")
const PANEL := Vector2i(704,144)
const CLUSTER_WIDTH := 384
const ICE := Color("#eef8ff")
const MUTED := Color("#a3b5c9")
const WATER := Color("#63ddff")
const GREEN := Color("#52f6a5")
const MINT := Color("#55e2bf")
const NAV_BOUNDS := Rect2(390,5,163,134)
const ORIGIN := Vector2(474,105)
var route: City
var progress := 0.0
var car_pos := Vector3.ZERO
var facing := Vector3.FORWARD
var speed := 0
var km := 0
var stage := 0
var gear := "D"
var braking := false
var ev := true
var power := 0.0
var soc := .6
var hazards := false
var lit := false
var blink_side := 0
var is_turn := false
var merge_path: Curve2D
var approaching_merge := false
var nav_hint := ""
var prev := []
var display := SubViewport.new()
var blind_view: Texture2D
var waiting_for_glance:=false
var check_in:=0
var lane_change:=false

func mount(car: Node3D) -> Texture2D:
	display.name="InstrumentPanel"
	display.size=PANEL*2
	display.disable_3d=true
	display.gui_disable_input=true
	display.render_target_update_mode=SubViewport.UPDATE_DISABLED
	car.add_child(display)
	size=PANEL
	scale=Vector2(2,2)
	display.add_child(self)
	return display.get_texture()

func set_glance_prompt(pending: bool,distance_to_zone: float) -> void:
	waiting_for_glance=pending
	check_in=ceili(maxf(0,distance_to_zone)) if pending else 0

func read(car,section: int,remaining: float,turned: bool,right_lane: bool,street: Street=null) -> void:
	stage=section
	car_pos=car.position
	facing=-car.basis.z
	lane_change=stage==1 and not right_lane
	is_turn=street!=null and street.turn_entry!=null and not turned
	merge_path=street.merge_path if street else null
	approaching_merge=merge_path!=null and not turned
	nav_hint="목적지까지"
	var meters:=remaining
	if approaching_merge:
		nav_hint="양보선까지"
		meters=maxf(0,street.yield_distance-merge_path.get_closest_offset(Vector2(car_pos.x,car_pos.z))-car.HALF_LENGTH)
		if roundi(meters)<=3: nav_hint="본선 차량 주의"
	elif is_turn:
		nav_hint="교차로까지"
		meters=maxf(0.0,car.position.z-street.cross_z-4.9)
		if stage==0:
			nav_hint="정지선까지"
			meters=maxf(0.0,car.position.z-8.26)
		elif stage==1 and not right_lane:
			nav_hint="3차로 진입"
			meters=maxf(0.0,car.position.z-22)
		elif stage==Shorts.CROSSING:
			meters=maxf(0.0,car.position.z-Crossing.SOUTH-car.HALF_LENGTH)
		if meters<=.2: nav_hint="주변 확인"
	km=roundi(meters)
	speed=roundi(absf(car.speed)*3.6)
	gear="R" if car.reversing else "D"+str(car.gear)
	ev=car.ev
	power=snappedf(car.hybrid_power,.01)
	soc=snappedf(car.soc,.01)
	braking=car.braking
	hazards=car.hazards_on
	lit=car.hazard_lit
	blink_side=car.turn_signal
	visible=car.active_view==0
	if not visible:
		prev.clear()
		return
	# Quantize sub-pixel map changes. Static dials cost nothing when stopped.
	var current:=[stage,is_turn,nav_hint,km,speed,gear,ev,power,soc,braking,hazards,lit,blink_side]
	if route or merge_path:
		current.append(car_pos.snapped(Vector3(.14,.14,.14)))
		current.append(snappedf(car.rotation.y,.003))
		current.append(snappedf(progress,.15))
	# The passing car in lesson 2 is staged on the first right glance. Never
	# show the empty, pre-encounter feed as evidence that the lane is clear.
	current.append(waiting_for_glance)
	current.append(check_in)
	current.append(lane_change)
	if blink_side and not (blink_side==1 and waiting_for_glance):
		blind_view=car.mirrors[0 if blink_side<0 else 1].get_texture()
	else:
		blind_view=null
	if current!=prev or (blink_side and car.mirror_frame%3==0):
		prev=current
		modulate=Color(.77,.83,.91) if stage==3 else Color.WHITE
		queue_redraw()
		display.render_target_update_mode=SubViewport.UPDATE_ONCE

func txt(t: String,x: float,y: float,sz: int,col: Color,bold:=false) -> void:
	var font=B if bold else F
	var dx=font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x*.5
	draw_string(font,Vector2(x-dx,y),t,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,col)

func arc(c: Vector2,r: float,a: float,b: float,cl: Color,w: float) -> void:
	draw_arc(c,r,deg_to_rad(a),deg_to_rad(b),clampi(ceili(absf(b-a)*.45),3,160),cl,w,true)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,PANEL),Color("#03060b"))
	for side in [-1,1]:
		var center:=Vector2(192+side*101,76)
		draw_set_transform(center,0,Vector2(.91,.91))
		draw_dial(center,side)
	draw_set_transform(Vector2.ZERO)
	draw_center()
	draw_navigation()

func draw_dial(center: Vector2,side: int) -> void:
	var c:=Vector2.ZERO
	if side==1 and blink_side==1 and waiting_for_glance:
		arc(c,57,0,360,Color("#2e5463"),1.5)
		if check_in>0:
			txt("%d m 후"%check_in,0,-2,18,ICE,true)
			txt("우측 확인",0,20,15,MINT,true)
		else:
			txt("E",0,-2,27,MINT,true)
			txt("우측 확인",0,20,15,ICE,true)
		return
	if side==blink_side and blind_view:
		# Use the indicated live mirror, cropped and mirrored exactly as on the door.
		var points:=PackedVector2Array()
		var uv:=PackedVector2Array()
		for i in 80:
			var dir:=Vector2.from_angle(i*TAU/80)
			points.append(c+dir*57)
			uv.append(Vector2(.5,.5)+dir*Vector2(-.28125,.5))
		draw_polygon(points,PackedColorArray([Color.WHITE]),uv,blind_view)
		arc(c,58,0,360,WATER,1.8)
		arc(c,60,0,360,Color("#26435a"),1)
		return
	draw_circle(c,61,Color("#0a1625"),true,-1,true)
	draw_circle(c,55,Color("#04070e"),true,-1,true)
	arc(c,61,139,401,Color("#8192a9"),1.15)
	arc(c,58,139,401,Color("#263544"),1)
	arc(c,28,8,172,Color("#435462"),.8)
	var a: float
	if side<0:
		for i in 53:
			var dir:=Vector2.from_angle(deg_to_rad(140+i*5))
			var major:=i%4==0
			draw_line(c+dir*59,c+dir*(53 if major else 56),ICE if major else MUTED,1.2 if major else .65,true)
			if major:
				var p:=c+dir*44
				txt(str(i*5),p.x,p.y+3,9,ICE)
		txt("km/h",c.x,c.y+19,9,MUTED)
		a=140+minf(speed,260)
		arc(c,51,140,a,Color("#12729d"),1.6)
		for i in 3:
			draw_rect(Rect2(c.x-15+i*11,c.y+34,8,2.6),MINT if ev else WATER)
		txt("HEV",c.x,c.y+49,11,MUTED,true)
	else:
		arc(c,53,140,210,Color("#385dc1"),4)
		arc(c,53,211,331,Color("#0b999e"),4)
		arc(c,53,332,400,Color("#727a91"),4)
		for i in 14:
			var dir:=Vector2.from_angle(deg_to_rad(140+i*20))
			draw_line(c+dir*60,c+dir*56,ICE,1.15,true)
		for item in [["CHARGE",174,Color("#80a7ff")],["ECO",270,MINT],["POWER",365,ICE]]:
			var theta:=deg_to_rad(item[1])
			draw_set_transform(center+Vector2.from_angle(theta)*43*.91,theta+PI/2,Vector2(.91,.91))
			txt(item[0],0,3,9,item[2],true)
		draw_set_transform(center,0,Vector2(.91,.91))
		a=210+power*70 if power<0 else (210+power/.65*121 if power<=.65 else 331+(power-.65)/.35*69)
		arc(c,56,53,127,Color("#415162"),2.6)
		arc(c,56,127-soc*74,127,MINT,2.6)
		draw_rect(Rect2(c.x-6,c.y+36,12,7),MUTED,false,1)
		draw_rect(Rect2(c.x+6,c.y+38,2,3),MUTED)
		draw_rect(Rect2(c.x-5,c.y+37,10*soc,5),MINT)
		txt("L",c.x-26,c.y+41,9,MUTED)
		txt("H",c.x+26,c.y+41,9,MUTED)
	var dir:=Vector2.from_angle(deg_to_rad(a))
	var n:=dir.orthogonal()
	for i in range(5,0,-1):
		draw_colored_polygon(PackedVector2Array([c-dir*5,c+dir*55+n*i*1.8,c+dir*55-n*i*1.8]),Color(.12,.59,1,.09))
	draw_circle(c,7,Color("#102333"))
	arc(c,7,0,360,Color("#3989ae"),1.1)
	draw_line(c-dir*10,c+dir*59,WATER,2.5,true)
	draw_line(c-dir*9,c+dir*58,ICE,1,true)

func draw_center() -> void:
	for side in [-1,1]:
		if lit and (hazards or blink_side==side):
			var c:=Vector2(192+side*52,24)
			var arrow:=PackedVector2Array()
			for p in [Vector2(10,0),Vector2(1,-8),Vector2(1,-4),Vector2(-8,-4),Vector2(-8,4),Vector2(1,4),Vector2(1,8)]:
				arrow.append(c+p*Vector2(side,1))
			draw_colored_polygon(arrow,GREEN)
	txt(gear,169,30,19,Color("#ffb47a") if gear=="R" else ICE,true)
	if braking: txt("BRAKE",206,29,12,Color("#ff8c76"),true)
	elif power<-.02: txt("CHG",206,29,14,WATER,true)
	elif ev: txt("EV",206,29,15,GREEN,true)
	elif power>.65: txt("PWR",206,29,13,ICE,true)
	else: txt("ECO",206,29,13,MINT,true)
	draw_line(Vector2(155,35),Vector2(229,35),Color("#314053"))
	txt(str(speed),192,72,41 if speed<100 else 37,ICE,true)
	txt("km/h",192,87,12,MUTED)

func map_point(point: Vector3,axis: Vector3) -> Vector2:
	var delta:=point-car_pos
	return ORIGIN+Vector2(axis.dot(delta),-facing.dot(delta))*1.66

func side_road(path: PackedVector3Array,axis: Vector3,width: float) -> void:
	var line:=PackedVector2Array()
	for point in path:
		var p:=map_point(point,axis)
		if NAV_BOUNDS.has_point(p): line.append(p)
	if line.size()>1: draw_polyline(line,Color("#38455b"),width,true)

func road_map(city: City,axis: Vector3) -> void:
	for j in route.junctions:
		if j<progress-32 or j>progress+87 or city.crossing_only(j): continue
		if not city.homebound and j==city.fork: continue
		var path:=PackedVector3Array()
		var at:=city.frame(j-16).translated_local(Vector3(0,0,-17))
		for x in range(-53,54,2):
			path.append(at*Vector3(x,0,0))
		side_road(path,axis,8)
		var index:=city.marks.find(j)
		if city.signal_turns.has(index) and index>0:
			path.clear()
			for z in range(0,55,2): path.append(at*Vector3(0,0,-z))
			side_road(path,axis,11)
	if city.homebound: return
	for j in [city.fork,city.bridge-20]:
		if j<progress-47 or j>progress+128: continue
		var branch:=PackedVector3Array()
		for k in range(int(city.split_start(j)-j),18,2):
			branch.append(city.spot(j+k,city.exit_offset(j+k,j)))
		side_road(branch,axis,9)
	if progress>city.marks[4]-108 and progress<city.school:
		var through:=PackedVector3Array()
		for k in range(-24,78,2):
			var s:=progress+k
			through.append(city.spot(s,city.main_edge(s)-3.6))
		side_road(through,axis,10)
	if absf(progress-city.marks[5])<96:
		var ramp:=PackedVector3Array()
		for k in range(-22,86,2):
			var s:=city.marks[5]+k
			ramp.append(city.spot(s,city.ramp_offset(s)))
		side_road(ramp,axis,8)

func draw_navigation() -> void:
	draw_rect(Rect2(384,0,320,144),Color("#141a29"))
	draw_rect(Rect2(384,0,174,144),Color("#202c40"))
	var direction: String="우회전" if is_turn else "직진"
	var name_hint:=nav_hint
	var symbol: String="→" if is_turn else "↑"
	var points:=PackedVector2Array()
	if route:
		var axis:=facing.cross(Vector3.UP)
		road_map(route,axis)
		for i in range(-16,70):
			var p:=map_point(route.guidance(progress+i*1.25),axis)
			if i>0 and not NAV_BOUNDS.has_point(p): break
			if NAV_BOUNDS.has_point(p): points.append(p)
		var cue:=route.instruction(progress)
		var parking:=route.next(progress)==route.marks.size()-1
		symbol=cue[2]
		direction="정차" if parking else cue[1]
		name_hint=route.end_label if parking else cue[0]
	elif merge_path:
		var axis:=facing.cross(Vector3.UP)
		var along:=merge_path.get_closest_offset(Vector2(car_pos.x,car_pos.z))
		for i in range(-22,74):
			var sample:=merge_path.sample_baked(clampf(along+i,0,merge_path.get_baked_length()))
			var p:=map_point(Vector3(sample.x,0,sample.y),axis)
			if NAV_BOUNDS.has_point(p) and (points.is_empty() or points[-1]!=p): points.append(p)
		if approaching_merge:
			direction="본선 합류"
			symbol="↗"
	else:
		for x in [415,474,533]:
			draw_line(Vector2(x,0),Vector2(x,144),Color("#324157"),7)
		for y in [16,63,111]:
			draw_line(Vector2(384,y),Vector2(558,y),Color("#324157"),6)
		points=PackedVector2Array([Vector2(474,144),Vector2(474,77),Vector2(476,69),Vector2(483,64),Vector2(492,63),Vector2(554,63)]) if is_turn else PackedVector2Array([Vector2(474,144),Vector2(474,0)])
		if lane_change:
			symbol="↗"
			direction="차로 변경"
			points=PackedVector2Array([Vector2(474,144),Vector2(474,92),Vector2(476,84),Vector2(482,77),Vector2(525,45),Vector2(531,38),Vector2(533,30),Vector2(533,0)])
	if points.size()>1:
		draw_polyline(points,Color("#076e85"),12,true)
		draw_polyline(points,Color("#60ebe0"),5,true)
	draw_circle(ORIGIN,15,Color("#1476a9"),true,-1,true)
	arc(ORIGIN,15,0,360,ICE,1.5)
	draw_colored_polygon(PackedVector2Array([ORIGIN+Vector2(0,-11),ORIGIN+Vector2(9,8),ORIGIN+Vector2(0,4),ORIGIN+Vector2(-9,8)]),ICE)
	draw_line(Vector2(558,0),Vector2(558,144),Color("#485265"),1)
	if symbol in ["←","→"]:
		var sign_x:=1 if symbol=="→" else -1
		draw_set_transform(Vector2(630,22),0,Vector2(sign_x,1))
		draw_polyline(PackedVector2Array([Vector2(-11,16),Vector2(-11,0),Vector2(-9,-4),Vector2(-5,-6),Vector2(14,-6)]),MINT,4,true)
		draw_polyline(PackedVector2Array([Vector2(5,-15),Vector2(14,-6),Vector2(5,3)]),MINT,4,true)
		draw_set_transform(Vector2.ZERO)
	else: txt(symbol,630,37,34,MINT,true)
	txt(direction,630,63,17 if direction.length()>5 else 21,ICE,true)
	txt(name_hint,630,86,14 if name_hint.length()>7 else 16,MUTED)
	var distance_text:=str(km)+" m"
	if approaching_merge and km<=3: distance_text="서행"
	elif km<=3 and (route or is_turn): distance_text="지금"
	txt(distance_text,630,116,23,MINT,true)
