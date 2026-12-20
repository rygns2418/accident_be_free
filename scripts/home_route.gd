extends "res://scripts/dongtan_route.gd"

# Station exit to the inside of the apartment gate. Chainage is measured
# on the inbound drive. The middle roads are offset from the outbound
# carriageway and the last 1.67 km follow an entirely different street.
const HOME_INDEX := 6
const AXIS := [
	Vector3(0,0,0), Vector3(0,-22.1,11), Vector3(82.1,-22.1,31),
	Vector3(201.3,-7.4,32), Vector3(274,9.4,34), Vector3(336.8,-6.3,24),
	Vector3(553,-25.2,70), Vector3(668.2,-35.3,42), Vector3(885.3,-160.6,16),
	Vector3(911,-180,14), Vector3(942.4,-187.8,15), Vector3(974.8,-208.1,18),
	Vector3(1096.3,-338.4,55), Vector3(1168.6,-434.3,42), Vector3(1235.5,-503.6,48),
	Vector3(1341.8,-695.4,70), Vector3(1404.7,-808.8,55), Vector3(1426.9,-1020.4,38),
	Vector3(1435.8,-1104.4,39), Vector3(1574.5,-1365.4,39), Vector3(1627.5,-1433.2,42),
	Vector3(1677.9,-1751.6,24), Vector3(1122,-1965,30), Vector3(1057.2,-1989.8,34),
	Vector3(760.4,-2266.6,13), Vector3(831.5,-2348.3,28), Vector3(873.7,-2396.9,32),
	Vector3(1066.6,-2495.2,15), Vector3(1095.2,-2509.8,15), Vector3(1139.7,-2554.3,11),
	Vector3(1222.5,-2487.2,9), Vector3(1239.9,-2508.8,0)
]
# Taper start, full platform, end of platform and taper end. Allow the
# bus and opposing traffic to move out and back without a sharp swerve.
const BAYS := [
	{side=1,stop=2124,arches=1,taper=Vector4i(2072,2106,2134,2158)},
	{side=-1,stop=2228,arches=2,taper=Vector4i(2198,2218,2242,2276)},
	{side=1,stop=2596,arches=1,taper=Vector4i(2548,2582,2608,2636)},
	{side=-1,stop=2680,arches=1,taper=Vector4i(2644,2670,2696,2730)}
]
const BUS_START := 2030.0
const BUS_FINISH := 2748.0
const CROSSINGS := [562.0,672.0,958.0,1245.0,2344.0,2653.0,3919.0,4203.0]
const STOPS := {1476:1446,2778:2748,3919:3910,4424:4412,753:736,1080:1059}
const JUNCTION_NAMES := {1476:"병점중앙로",2778:"마당뫼사거리",3183:"동탄고삼거리",
	3530:"숲속초교사거리",3842:"은행사거리",4026:"센트럴파크사거리",4321:"학동초사거리"}

func _init() -> void:
	super(false)
	homebound=true
	start_label="병점역"
	end_label="금호어울림"
	directions=["우회전","고가 아래","직진","좌회전","우회전","우회전","좌회전","도착"]
	symbols=["→","↑","↑","←","→","→","←","P"]
	places=["역 주차장 출구","10용사로 방면","병점중앙로","마당뫼사거리","은행사거리","학동초사거리","어울림 정문","금호어울림"]
	roads=["주차장 출구","떡전골로","지상 차로","10용사로","동탄공원로","동탄지성로","동탄시범한빛길","단지 입구"]
	bake(AXIS)
	marks=[20.0,1019.0,1476.0,2778.0,3842.0,4321.0,4424.0,length]
	signal_turns={0:8.0,3:-19.0,4:11.0,5:9.0,6:-7.0}
	caution_points=[Vector2(603,18),Vector2(1037,22),Vector2(3183,22),Vector2(3556,18)]
	bridge=1037
	school=753
	fork=1476
	flyover_signal=1080
	lights=[304.0,450.0,562.0,672.0,753.0,958.0,1080.0,1245.0,1476.0,
		1901.0,2178.0,2344.0,2530.0,2653.0,2778.0,2966.0,3183.0,
		3530.0,3842.0,3919.0,4026.0,4203.0,4321.0,4424.0]
	junctions=lights.duplicate()
	junctions.push_front(marks[0])
	speed_zones=[Vector2(0,30),Vector2(420,50),Vector2(570,30),Vector2(835,50),
		Vector2(3350,30),Vector2(3625,50),Vector2(4321,30)]
	practice_points=[[505.0,"학교 앞"],[1215.0,"지상 차로"],[2470.0,"마당뫼"],[3600.0,"은행사거리"],[4115.0,"단지 진입"]]
	prompts=[[0.0,"chime"],[1.0,"right"],[867.0,"under"],[1304.0,"surface"],
		[2478.0,"park300"],[2700.0,"parkroad"],[3542.0,"bank300"],[3776.0,"bank"],
		[4021.0,"hak300"],[4262.0,"hak"],[4368.0,"homegate"]]
	plan_markings()
	plan_bus_edges()
	overview_points()

func map_point(p: Vector3) -> Vector2:
	return Vector2(20,29)+Vector2(p.x,p.z).rotated(1.13)*.076

func at(s: float) -> Vector3:
	var p:=curve.sample_baked(clampf(s,0,length))
	if s<0: p+=Vector3.FORWARD*s
	if s>length: p+=curve.sample_baked(length-1).direction_to(p)*(s-length)
	p.y=2.6*(smoothstep(342,533,s)-smoothstep(783,926,s))
	p.y+=4.25*(smoothstep(1127,1352,s)-smoothstep(1514,1755,s))
	p.y+=3.4*(smoothstep(1933,2160,s)-smoothstep(2280,2464,s))
	p.y+=2.8*(smoothstep(2834,3110,s)-smoothstep(3195,3304,s))
	return p

func instruction(s: float) -> Array:
	var step:=next(s)
	if step==1 and s<school+4: return ["병점고 방면","직진","↑",school]
	if step==4 and s<3534: return ["숲속초교사거리","직진","↑",3530.0]
	if step==5 and s<4030: return ["센트럴파크","직진","↑",4026.0]
	return [places[step],directions[step],symbols[step],marks[step]]

func lane_hint(s: float) -> String:
	if s>=850 and s<1054: return "분홍색 유도선"
	if s>=1300 and s<1476: return "지상 차로에서 직진"
	if s>=2460 and s<2778: return "동탄공원로 방면  ·  좌측 차로"
	if (s>=3590 and s<3842) or (s>=4100 and s<4321): return roads[next(s)]+"  ·  우측 차로"
	return roads[next(s)]

func cue_distance(index: int,speed: float) -> float:
	var cue: Array=prompts[index]
	if cue[1] in ["parkroad","bank","hak"]: return cue[0]-clampf(speed*5.0-44,0,46)
	return cue[0]

func stop_line(j: float) -> float:
	return STOPS.get(int(j),j-18.2)

func mast_axis(j: float) -> Transform3D:
	var stop:=stop_line(j)
	var side:=outer(stop)-2.18
	if signal_turns.has(marks.find(j)):
		# The right-hand kerb curves away under the turning car. Mount the
		# pole on the far corner, in the frame of the straight continuation.
		var beyond:=14.0 if j!=4424 else 6.0
		return frame(stop).translated_local(Vector3(side,0,stop-j-beyond))
	var d:=stop+10 if crossing_only(j) else j+11.6
	var base:=frame(d).translated_local(Vector3(outer(d)-2.18,0,0))
	return base

func crossing_only(j: float) -> bool:
	return j in CROSSINGS

func service_road(s: float) -> bool:
	return s>850 and s<1850

func split_at(_s: float) -> float:
	return -1.0

func plan_markings() -> void:
	for s: float in [10,39,56,128,480,1502,2195,2806,2981,3200,3546,3858,4042,4337,4428]:
		add_walk(s,frame(s),s in [3546.0,4428.0],-1,2.25 if s>4424 else 3.6)
	for j in lights:
		var stop:=stop_line(j)
		var s:=stop+4.2
		add_walk(s,frame(s),j in [672.0,753.0,3530.0,4424.0],stop)
	# These widths belong to the approach carriageway. The parallel
	# tunnel deck and the outbound fork do not cross these zebras.
	for w in walks:
		w.left=inner(w.center)+.2
		w.right=outer(w.center)-.2
		if w.center==4428:
			w.axis=frame(4435).translated_local(Vector3(0,0,7))
			w.left=-5.07
			w.right=2.45
		if w.center==10:
			w.left=-1.67
			w.axis=frame(5).translated_local(Vector3(0,0,-5))
			w.depth=2.5
	for zone in clear_zones:
		cut_points.append(zone.x)
		cut_points.append(zone.y)
	cut_points.sort()

func bus_lane(s: float) -> bool:
	return s>=BUS_START and s<BUS_FINISH

func bus_width(s: float) -> float:
	return LANE*(smoothstep(1970,BUS_START,s)-smoothstep(2750,2798,s))

func bus_widen(s: float,side: int) -> float:
	for bay in BAYS:
		var t: Vector4i=bay.taper
		if side==bay.side and s>t.x and s<t.w:
			return 2.2*(smoothstep(t.x,t.y,s)-smoothstep(t.z,t.w,s))
	return 0.0

func bus_edge_x(s: float,side: int) -> float:
	return median(s)+side*LANE

# Shared by oncoming traffic and its lane divider, including the tapers
# before and after the blue paint and the back edge of each island.
func opposite_lane_edge(s: float) -> float:
	return median(s)-bus_width(s)-bus_widen(s,-1)

func plan_bus_edges() -> void:
	var ends: Array[float]=[BUS_START,BUS_FINISH]
	for j in junctions:
		if bus_lane(j) and not crossing_only(j):
			ends.append_array([j-JUNCTION_HALF_LENGTH,j+JUNCTION_HALF_LENGTH])
	for s in ends: bus_line_ends.append(spot(s,bus_edge_x(s,1)-BUS_LINE_HALF_WIDTH))

func bus_blue(s: float,side: int) -> bool:
	return bus_lane(s) and rail_clear(s,0) and bus_widen(s,side)<.1

func bus_red(_s: float,_side: int) -> bool:
	return false

func red_surface(s: float) -> bool:
	return (s>=605 and s<736) or (s>=745 and s<830) or (s>=3350 and s<3511) or (s>=3550 and s<3625) or (s>=4344 and s<4410)

func median(s: float) -> float:
	var left_lane:=smoothstep(3520,3580,s)-smoothstep(4310,4334,s)
	return -1.8-bus_width(s)-LANE*left_lane-bus_widen(s,1)

func outer(s: float) -> float:
	var first:=smoothstep(21,32,s)-smoothstep(3518,3581,s)
	var extra:=smoothstep(1368,1420,s)-smoothstep(2742,2796,s)
	return 2.17+LANE*(first+extra)

func driving_edge(s: float) -> float:
	return outer(s)

func inner(s: float) -> float:
	var other:=smoothstep(785,850,s)-smoothstep(1850,1900,s)
	var width:=1.0+smoothstep(318,383,s)-smoothstep(4310,4335,s)
	return median(s)-lerpf(LANE*width+.34+2.0*bus_width(s)+bus_widen(s,-1),.38,other)

func lanes(s: float) -> int:
	return maxi(1,roundi((outer(s)-median(s)-bus_widen(s,1)-.37)/LANE))

func home_divider(s: float,line: float) -> bool:
	if not clear_of_junction(s,0) or s<82 and line>0: return false
	var left:=-1.8 if bus_lane(s) or s<2798 else median(s)
	return line-left>1.1 and outer(s)-line>1.24

func center_rail(s: float) -> bool:
	return (s>40 and s<114) or (s>513 and s<805) or (s>1890 and s<2026) or (s>3020 and s<3170)

func center_posts(s: float) -> bool:
	return (s>322 and s<510) or bus_lane(s) or (s>2800 and s<3020) or (s>3855 and s<4300) or (s>4340 and s<4405)
