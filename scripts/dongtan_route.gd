extends "res://scripts/drive_route.gd"

const INDEX := 5
const NAME := "시범한빛금호어울림 정문"
# Smoothed road axis in local metres. The first two bends precede GPS lock.
# These are control vertices with fillet lengths, not raw vehicle positions.
const POINTS := [
	Vector3(0,19,0), Vector3(0,0,9), Vector3(-104,0,12),
	Vector3(-112,-168,60), Vector3(-141,-328,60), Vector3(-174,-452,56),
	Vector3(-227,-572,36), Vector3(-264,-644,15), Vector3(-76,-739,15),
	Vector3(-17,-649,28), Vector3(29,-611,28), Vector3(91,-591,29),
	Vector3(319,-595,48), Vector3(418,-605,44), Vector3(826,-770,37),
	Vector3(902,-778,37), Vector3(1174,-752,37), Vector3(1251,-760,35),
	Vector3(1321,-783,35), Vector3(1460,-856,42), Vector3(1543,-887,38),
	Vector3(1684,-911,49), Vector3(1840,-929,57), Vector3(1956,-905,46),
	Vector3(2059,-902,40), Vector3(2140,-885,21), Vector3(2184,-879,14),
	# The slip bends around the retaining wall, then back past the bus.
	Vector3(2207,-862.5,13), Vector3(2234,-854,13), Vector3(2417,-771,58), Vector3(2538,-712,39),
	Vector3(2602,-663,35), Vector3(2689,-538,35), Vector3(2736,-481,34),
	Vector3(2816,-414,23), Vector3(2851,-308,32), Vector3(2908,-216,11),
	Vector3(2929,-227,0)
]
const DIRECTIONS := ["좌회전","우회전","우회전","우회전","우측 차로","직진","좌회전","도착"]
const PLACES := ["어울림 정문","동탄중앙로","금곡초교사거리","휴먼시아사거리","병점고 방면","병점역 방면","역 주차장","병점역"]
const ROADS := ["단지 출구","정문 앞 생활도로","동탄중앙로","서동탄역 방면","10용사로","10용사로","떡전골로","병점역 앞"]
const TURNS := [1,2,7,8,19,26,36,37]
const WORK := [323,518]
# The crossing on the far side of the coach row is 124 m before the
# single crossing between the two bus platforms.
const COACH_JUNCTION:=1620.0
const SURFACE:=2581.0
# Distances relative to the painted nose at the station fork.
const RAMP_START:=-34.0
const RAMP_BAR:=-.75
const POST_END:=26.0
const FORK_GUARD_END:=94.0
const WAITING_BUS:=3420.0
# The school crossing to the speed table measures about 54–57 m in
# the two directions. The white crossing is 51 m beyond the table.
const SCHOOL_TABLE:=3794.0
const GARAGE_SIGNAL:=SCHOOL_TABLE+41.0
const GARAGE_WALK:=GARAGE_SIGNAL+10.0
const GARAGE_ENTRY:=GARAGE_WALK+74.0
const PLATFORM_RADIUS:=.89
const WALKWAY := 640.0
# Side is relative to our direction of travel: -1 beyond the oncoming
# bus lane, 0 down the centre line, +1 on the edge of our bus lane.
enum BusEdge {NONE, POST, RAIL, GUARD, KERB, LOW_RAIL, PLATFORM, DRUM, STATION_RAIL}
# [shelter centre, side, start of flare, full width from/to, end of flare]
const BUS_BAYS := [
	[138, 1, 117,130,145,168], [205,-1,158,189,229,265],
	[520, 1, 445,489,532,565], [591,-1,540,574,615,650],
	[1187,1,1117,1167,1194,1223], [1248,-1,1200,1232,1266,1300],
	[1736,1,1675,1708,1754,1776], [1806,-1,1756,1792,1822,1856],
	[2161,1,2111,2140,2170,2198], [2223,-1,2174,2207,2240,2268]
]
# Each painted island opens into two rows of flexible posts, a single
# crash cushion, then the passenger railing. No mirrored row in traffic.
const BUS_ISLANDS := [[450,491],[1125,1170],[1680,1710],[2116,2142]]
# The short white fans on the exit side are paint only.
const BUS_TAILS := [[154,170],[539,548],[1234,1247],[1795,1811]]
const BUS_LINE_HALF_WIDTH := .092
const FIRST_BUS_END := 675.0
const SECOND_BUS_RUN := Vector2(1010,2250)
const JUNCTION_HALF_LENGTH := 13.5
const BUS_DRUM := 2168.8
# Independent runs visible on the centre line. No stop by the coaches.
const BUS_MEDIAN := [
	[154,278,BusEdge.POST], [278,347,BusEdge.LOW_RAIL],
	[382,531,BusEdge.LOW_RAIL], [539,677,BusEdge.LOW_RAIL],
	[803,875,BusEdge.POST], [1010,1194,BusEdge.POST], [1229,1339,BusEdge.POST],
	[1339,1379,BusEdge.KERB], [1414,1553,BusEdge.POST],
	[1553,1599,BusEdge.LOW_RAIL], [1638,1755,BusEdge.POST],
	[1790,1874,BusEdge.POST], [1909,2051,BusEdge.POST],
	[2070,2167,BusEdge.POST], [2205,2256,BusEdge.POST],
	[2256,2499,BusEdge.LOW_RAIL], [2534,2573,BusEdge.POST]
]
class BusFixture:
	var kind: int
	var side: int
	var axis: Transform3D
	var size: Vector3
var bus_fixtures: Array[BusFixture]=[]
var bus_line_ends: Array[Vector3]=[]

var bridge: float
var flyover_signal: float
var school: float
var fork: float
var prompts: Array=[]
# Game speeds in km/h. The school gateway, 50 markings and flyover board
# define the changes. Keep the station approach at its local-street pace.
var speed_zones: Array[Vector2]=[]

# Signed lead in metres before each required turn. Negative means left.
var signal_turns: Dictionary={0:-6.0,1:8.0,2:11.0,3:11.0,6:-8.0}
var caution_points: Array[Vector2]=[Vector2(SCHOOL_TABLE,18),Vector2(GARAGE_ENTRY,12)]
var homebound:=false

func _init(outbound:=true) -> void:
	if not outbound: return
	directions=DIRECTIONS
	places=PLACES
	roads=ROADS
	symbols=["←","→","→","→","↗","↑","←","P"]
	start_label="금호어울림"
	end_label="병점역"
	bake(POINTS)
	for index in TURNS:
		var node: Vector3=POINTS[index]
		marks.append(curve.get_closest_offset(Vector3(node.x,0,node.y)))
	marks[-1]=length
	bridge=marks[5]-46
	# The crossing is 52 m before the span, 7 m before the slip
	# lane begins. Its stop line and lamp use the common signal datum.
	flyover_signal=bridge-36
	speed_zones=[Vector2(0,30),Vector2(marks[1]+13,60),Vector2(710,30),
		Vector2(1414,50),Vector2(flyover_signal-25,30)]
	school=marks[5]+264
	fork=marks[4]+302
	# The surface decision point is the nose of the divider before the bend.
	marks[4]=SURFACE
	lights=[166.0,368.0,552.0,marks[2],marks[3],1215.0,1400.0,COACH_JUNCTION,1776.0,1895.0,
		2191.0,2520.0,GARAGE_SIGNAL,fork,flyover_signal,3160.0,school,school+91,
		length-343,2076.0,marks[0]]
	junctions=lights.duplicate()
	junctions.append_array([marks[1],marks[6]])
	junctions.sort()
	plan_markings()
	plan_bus_edges()
	overview_points()
	practice_points=[[153.0,"동탄중앙로"],[456.0,"연속 우회전"],[2380.0,"지상 차로"],
		[bridge-155,"고가 아래"],[length-360,"역 주차장"]]
	# Only route decisions are spoken. The chime and the two 300 m
	# announcements have fixed triggers. Other turns allow for approach speed.
	prompts=[
		[0.0,"chime"],[1.0,"left"],[marks[1]-43,"central"],
		[marks[2]-300,"right300"],[marks[2]-62,"right"],[marks[3]-70,"humansia"],
		[marks[4]-182,"surface"],[bridge-132,"bridge"],
		[marks[6]-300,"left300"],[marks[6]-49,"near"]
	]

func speed_limit(s: float) -> int:
	var limit:=30
	for zone in speed_zones:
		if s<zone.x: break
		limit=int(zone.y)
	return limit

func next_speed_drop(s: float) -> Vector2:
	var limit:=speed_limit(s)
	for zone in speed_zones:
		if zone.x>s and zone.y<limit: return Vector2(zone.x-s,zone.y)
	return Vector2(INF,0)

func cue_distance(index: int,speed: float) -> float:
	var cue: Array=prompts[index]
	if cue[1] in ["central","right","humansia","near"]:
		return cue[0]-clampf(speed*5.0-44.0,0,52)
	return cue[0]

func crossing_only(j: float) -> bool:
	return j in [166.0,552.0,1776.0,2076.0,3160.0,flyover_signal,school+91]

func split_at(s: float) -> float:
	for j in [fork,bridge-20]:
		if s>split_start(j) and s<j+12: return j
	return -1.0

func split_start(j: float) -> float:
	return j-(63.0 if j==fork else 25.0)

func island_width(j: float) -> float:
	return 3.28 if j==fork else 1.4

func island(j: float) -> float:
	return j-(12.0 if j==fork else 2.0)

# The early right turn is a distinct slip lane. At the flyover two
# lanes reach a crossing first. Only then does the right lane fork.
func exit_offset(s: float,j: float) -> float:
	if j!=fork:
		var t:=maxf(0,s-split_start(j))
		return .011*t*t
	var d:=maxf(0,s-j+26)
	return LANE*smoothstep(j-63,j-27,s)+d*(.36+.008*d)

# Road deck next to the local road. The wall and moving traffic use
# this same profile. The opposing pocket is only visible at the ramp.
func opposing_width(s: float) -> float:
	return 2*LANE*(smoothstep(marks[5]+5,marks[5]+25,s)-smoothstep(3445,3493,s))

# Both through lanes fan left together. Under the bridge the right
# lane is shared with the blue path, which stays on the route axis.
func ramp_offset(s: float) -> float:
	var k:=s-marks[5]
	return -LANE-(LANE+.45)*smoothstep(RAMP_START,4,k)-13.2*smoothstep(-4,50,k)

func ramp_lane(s: float,lane: int) -> float:
	return ramp_offset(s)+lane*LANE

func ramp_height(s: float) -> float:
	var rise:=3.35*smoothstep(marks[5]+15,marks[5]+78,s)
	return lerpf(rise,main_height(s),smoothstep(3456,3496,s))

# The signal controls the two straight lanes, separate from the
# station bypass. Do not put its bar in the station stop list.
func ramp_phase(t: float) -> int:
	var cycle_time:=fposmod(t,34.0)
	return 0 if cycle_time<20 else (1 if cycle_time<23 else 2)

func ramp_approach(s: float) -> bool:
	return not homebound and s>=marks[5]+RAMP_START and s<marks[5]

func ramp_departure(s: float,x: float) -> bool:
	return not homebound and s>=marks[5] and s<marks[5]+60 and absf(x-ramp_offset(s)-LANE*.5)<LANE

func ramp_divider(s: float) -> float:
	return ramp_offset(s)+LANE*.5

func main_edge(s: float) -> float:
	var edge:=-5.4 if s<SURFACE else median(s)-opposing_width(s)-7.2*smoothstep(3546,3610,s)
	# Leave space between the ramp and the return lanes at its mouth.
	if s>marks[5]+RAMP_START and s<marks[5]+119:
		edge=minf(edge,ramp_offset(s)-LANE*.5)
		edge=lerpf(edge,median(s)-opposing_width(s),smoothstep(marks[5]+79,marks[5]+119,s))
	return edge

# The return drive stays at street level beyond the far parapet. The two
# middle carriageways drop between the two surface streets. The approach
# outside the visible parapets is interpolated between the camera landmarks.
func return_edge(s: float) -> float:
	var tunnel:=smoothstep(2828,2922,s)
	var bridge_approach:=smoothstep(3172,flyover_signal-16,s)
	return lerpf(-22.85,-6.04,tunnel)-8.36*bridge_approach

func return_bay(s: float) -> float:
	return LANE*(smoothstep(2643,2660,s)-smoothstep(2732,2764,s))

func return_lane(s: float) -> float:
	return return_edge(s)-1.8

func main_height(s: float) -> float:
	var fall:=5.0*(smoothstep(2648,2780,s)-smoothstep(2800,2925,s))
	return -fall+3.35*smoothstep(3385,3468,s)+2.45*smoothstep(3468,3600,s)

func curb_open(s: float) -> bool:
	return ((s>=60 and s<=72) or (s>=537 and s<=552) or (s>=596 and s<=618)
		or (s>=879 and s<=893) or (s>=2401 and s<=2414) or (s>=3413 and s<=3420)
		or absf(s-GARAGE_ENTRY)<=6 or absf(s-4125)<4 or absf(s-4195)<7.5 or absf(s-4315)<5.5)

func has_wall(s: float) -> bool:
	return s>bridge-116 and s<marks[5]+6.4 and split_at(s)<0

# One outbound lane continues alongside two return lanes. Near the
# interchange, the outside return lane is a separate boarding pocket.
func station_taper(s: float) -> float:
	return 1.16*(smoothstep(4291,4301,s)-smoothstep(4344,4355,s))

func station_access(s: float) -> bool:
	return s>=4257 and s<4270

func center_rail(s: float) -> bool:
	if s>marks[5]+RAMP_START and s<marks[5]+POST_END: return false
	# Station railings have measured gaps of their own in plan_bus_edges.
	return (service_road(s) and s>2640 and s<stop_line(school)) or (s>school and s<length-345)

func center_posts(s: float) -> bool:
	return ((s>GARAGE_SIGNAL and s<length-344) or (s>fork-90 and s<fork-18) or (s>=3109 and s<3166))

func map_point(p: Vector3) -> Vector2:
	return Vector2(230,23)-Vector2(p.x,p.z).rotated(.18)*.068

func at(s: float) -> Vector3:
	var p:=super.at(s)
	# Approximate grades. Keep the bridge abutments and junctions level.
	p.y=1.8*smoothstep(155,343,s)-1.8*smoothstep(412,696,s)
	p.y+=4.5*smoothstep(1002,1325,s)-4.5*smoothstep(1409,1780,s)
	p.y+=3.8*smoothstep(2212,2438,s)-3.8*smoothstep(2488,2620,s)
	p.y+=4.7*smoothstep(fork+27,bridge-170,s)-4.7*smoothstep(bridge-166,bridge-54,s)
	return p

# The curve follows a car. A crosswalk belongs to the straight road that
# the car approaches or leaves, even if the steering curve starts earlier.
class Walk:
	var center: float
	var depth: float
	var left: float
	var right: float
	var axis: Transform3D
	var yellow: bool
	var stop: float

var walks: Array[Walk]=[]
var school_branch: Transform3D
var side_walks: Array[Walk]=[]
var square_walk: Walk
var carpark_walk: Walk
var clear_zones: Array[Vector2]=[]
var cut_points: Array[float]=[]
const STATION_WALKS:=[4254.0,4324.0,4358.0]


func stop_line(j: float) -> float:
	if j==marks[0]: return j-7.9
	if j==school+91: return j-9.0
	if j==GARAGE_SIGNAL: return j-10.0
	# 3.6 m stripes, a clear interval, then the 42 cm bar.
	return j-(14.2 if j==marks[1] else 20.2)

func approach(j: float) -> Transform3D:
	return frame(j-18).translated_local(Vector3(0,0,-18))

func add_walk(s: float,axis: Transform3D,yellow: bool,stop:=-1.0,depth:=3.6) -> void:
	var w:=Walk.new()
	w.center=s
	w.depth=depth
	w.left=inner(s)+.17
	if s>fork-21 and s<flyover_signal: w.left=return_edge(s)-7.17
	w.right=outer(s)-.17
	w.axis=axis
	w.yellow=yellow
	w.stop=stop
	walks.append(w)
	var begin:=s-depth*.5
	if stop>=0: begin=minf(begin,stop-.24)
	clear_zones.append(Vector2(begin-.29,s+depth*.5+.29))

func plan_markings() -> void:
	for j in junctions:
		var turn:=marks.find(j)
		match turn:
			0:
				# Paver threshold, then yellow stripes between the gate posts.
				var s:=j-4.15
				add_walk(s,approach(j).translated_local(Vector3(0,0,j-s)),true,-1,2.65)
				walks[-1].left=-5.0
				walks[-1].right=2.41
			6:
				# The black sedan crosses the far side of the square. The
				# driver's left turn reaches a different, worn zebra at the gate.
				var far:=frame(j-15).translated_local(Vector3(-1.8,0,-25.5))
				add_side_walk(far,7.68,3.4,false,false)
				square_walk=side_walks[-1]
				add_walk(length-16.9,frame(length).translated_local(Vector3(0,0,16.9)),false,-1,3.0)
				carpark_walk=walks[-1]
				carpark_walk.left=-5.49
				carpark_walk.right=2.34
			1,2,3:
				var before:=10.0 if turn==1 else 16.0
				var school_turn:=turn==2 or turn==3
				add_walk(j-before,approach(j).translated_local(Vector3(0,0,before)),school_turn,stop_line(j))
				if school_turn:
					add_walk(j+16,frame(j+18).translated_local(Vector3(0,0,2)),true)
			_:
				if j==GARAGE_SIGNAL:
					# In both directions the zebra borders the garage side
					# of the junction, across the side street from our stop.
					add_walk(GARAGE_WALK,frame(GARAGE_WALK),false,stop_line(j))
				elif j==school or j==school+91:
					# At the school the crossing is on the far side. Only
					# the stop bar precedes the turn lanes in the recording.
					clear_zones.append(Vector2(stop_line(j)-.5,stop_line(j)+.5))
					var s: float=j+(16.0 if j==school else 7.0)
					add_walk(s,frame(s),true)
				else:
					add_walk(j-16,frame(j-16),false,stop_line(j))
					# A second zebra on the far side has no second stop line.
					if j in [368.0,1215.0,COACH_JUNCTION,2191.0,fork,length-343]:
						add_walk(j+16,frame(j+16),false)
	# The small right exit has its own distance axis. Its crossing and
	# stop line must not cut a gap in the through lanes.
	school_branch=frame(school).translated_local(Vector3(3.6,0,36)).rotated_local(Vector3.UP,-.49)
	add_side_walk(school_branch.translated_local(Vector3(0,0,-20.9)),4.76,3.4,true)
	add_side_walk(exit_axis(fork-10.7,fork),2.76,3.1,false)
	for s in STATION_WALKS: add_walk(s,frame(s),false)
	clear_zones.append(Vector2(GARAGE_ENTRY-7.35,GARAGE_ENTRY+6))
	for bounds in clear_zones:
		cut_points.append(bounds.x)
		cut_points.append(bounds.y)
	cut_points.sort()

func exit_axis(s: float,j: float) -> Transform3D:
	var a:=spot(s-.5,exit_offset(s-.5,j))
	var b:=spot(s+.5,exit_offset(s+.5,j))
	return Transform3D(Basis.looking_at(a.direction_to(b)),spot(s,exit_offset(s,j)))

func add_side_walk(axis: Transform3D,width: float,depth: float,yellow: bool,has_stop:=true) -> void:
	var walk:=Walk.new()
	# Local measure from the branch stop bar to its own crossing.
	walk.stop=0.0 if has_stop else -1.0
	walk.center=depth*.5+2.4 if has_stop else 0.0
	walk.depth=depth
	walk.left=-width*.5
	walk.right=width*.5
	walk.axis=axis
	walk.yellow=yellow
	side_walks.append(walk)

# Reserve the entire footprint, including the ends of a dash or a rail.
func paint_clear(s: float,half_length:=0.0) -> bool:
	for zone in clear_zones:
		if s+half_length>zone.x and s-half_length<zone.y: return false
	return true

func rail_clear(s: float,half_length: float) -> bool:
	return paint_clear(s,half_length) and clear_of_junction(s,half_length)

func clear_of_junction(s: float,half_length: float) -> bool:
	var offset:=signed_distance(s)
	return absf(offset)>JUNCTION_HALF_LENGTH+half_length or crossing_only(s-offset)

func school_exit(s: float) -> bool:
	return s>school-38 and s<school+8

func school_street(s: float) -> bool:
	return s>marks[0]+6.1 and s<marks[1]-7.8

# Where the footage shows the two inner lanes of Dongtanjungang-ro
# zigzagging, their usual dashed paint stops for the entire pattern.
func zigzag(s: float,x: float,margin:=0.0) -> bool:
	if s>=128-margin and s<=145+margin: return absf(x+1.8)<.1 or absf(x+5.4)<.1
	return absf(x-1.8)<.1 and ((s>school+20-margin and s<school+43+margin) or (s>school+67-margin and s<school+82+margin))

func red_surface(s: float) -> bool:
	return ((s>=293 and s<352) or (s>=710 and s<765) or (s>=812 and s<=965) or (s>=1167 and s<1192)
		or (s>=1312 and s<1382) or (s>=flyover_signal-37 and s<flyover_signal-19)
		or (s>=school-53 and s<stop_line(school))
		or (s>school+14.2 and s<stop_line(school+91))
		or (s>=3742 and s<SCHOOL_TABLE))

# On the return approach the red pavement reaches the speed table.
# The junction and both zebra crossings retain their own asphalt.
func return_red_surface(s: float) -> bool:
	return (s>=school+20 and s<school+84) or (s>=school+101 and s<SCHOOL_TABLE)

func rumble_strip(s: float) -> bool:
	return ((s>=1090 and s<1167) or (s>=1260 and s<1312) or (s>=3504 and s<school-53)
		or (s>=SCHOOL_TABLE+7 and s<GARAGE_SIGNAL-13)) and fposmod(s,13.5)<2.6

func bus_lane(s: float) -> bool:
	return (s>marks[1] and s<FIRST_BUS_END) or (s>=SECOND_BUS_RUN.x and s<SECOND_BUS_RUN.y)

func bus_widen(s: float,side: int) -> float:
	if s<117 or s>2268: return 0.0
	for bay in BUS_BAYS:
		if s<bay[2]: break
		if side==bay[1] and s<bay[5]:
			return smoothstep(bay[2],bay[3],s)-smoothstep(bay[4],bay[5],s)
	return 0.0

func bus_edge_x(s: float,side: int) -> float:
	if side==0: return median(s)
	return median(s)+side*(LANE+bus_widen(s,side))

func bus_edge(s: float,side: int) -> int:
	if not rail_clear(s,0): return BusEdge.NONE
	if side==0:
		if absf(s-BUS_DRUM)<.4: return BusEdge.DRUM
		for run in BUS_MEDIAN:
			if s>=run[0] and s<run[1]: return run[2]
		return BusEdge.NONE
	if side>0:
		for nose in BUS_ISLANDS:
			if s>=nose[0] and s<nose[1]: return BusEdge.POST
			if s>=nose[1] and s<nose[1]+4: return BusEdge.GUARD
	for bay in BUS_BAYS:
		if side==bay[1] and s>=bay[3] and s<bay[4]: return BusEdge.RAIL
	return BusEdge.NONE

func bus_blue(s: float,side: int) -> bool:
	if side==0 or not bus_lane(s) or not rail_clear(s,0): return false
	if bus_edge(s,side)!=BusEdge.NONE: return false
	if side==1:
		for tail in BUS_TAILS:
			if s>=tail[0] and s<tail[1]: return false
		if s>=1638 and s<1680: return fposmod(s,6.0)<3
	return true

func invades_bus_lane(s: float,side: float,pose: Transform3D,half: Vector2) -> bool:
	# The closest possible blue line borders the reference through lane.
	# Skip curve projections when even the leftmost corner is well clear.
	if not (bus_lane(s) or bus_lane(s-LANE) or bus_lane(s+LANE)): return false
	var axis:=right(s)
	var span:=absf(axis.dot(pose.basis.x))*half.x+absf(axis.dot(pose.basis.z))*half.y
	if side-span>=-LANE*.5+BUS_LINE_HALF_WIDTH: return false
	# A nearly sideways car can straddle both edges of the entire lane.
	if bus_lane(s) and clear_of_junction(s,0) and side>median(s) and side<bus_edge_x(s,1)-BUS_LINE_HALF_WIDTH:
		return true
	# Project each corner separately. A turning pocket can open or close
	# by several tenths of a metre between the front and rear bumpers.
	for x in [-half.x,half.x]:
		for z in [-half.y,half.y]:
			var corner:=pose*Vector3(x,0,z)
			var d:=curve.get_closest_offset(corner)
			# The lane continues through dashes, exit fans and pedestrian
			# crossings. Only an actual cross street interrupts it.
			if not bus_lane(d) or not clear_of_junction(d,0): continue
			var lateral:=(corner-at(d)).dot(right(d))
			if lateral>median(d) and lateral<bus_edge_x(d,1)-BUS_LINE_HALF_WIDTH:
				return true
	# At the mouth of a junction, the line can end under a door while
	# the leading bumper is already inside the junction and the rear is clear.
	for tip in bus_line_ends:
		var local:=tip*pose
		if absf(local.x)<half.x and absf(local.z)<half.y: return true
	return false

func bus_red(s: float,side: int) -> bool:
	return side!=0 and s>=154 and s<675 and rail_clear(s,0)

func bus_taper(s: float,start: float,tip: float) -> float:
	return .08+.74*smoothstep(start,tip,s)

func bus_piece(kind: int,side: int,s: float,e: float,width: float,height: float,offset:=0.0) -> void:
	var a:=spot(s,bus_edge_x(s,side)+offset)
	var b:=spot(e,bus_edge_x(e,side)+offset)
	var piece:=BusFixture.new()
	piece.kind=kind
	piece.side=side
	piece.axis=Transform3D(Basis.looking_at(a.direction_to(b)),(a+b)*.5)
	piece.size=Vector3(width,height,a.distance_to(b))
	bus_fixtures.append(piece)

func plan_bus_edges() -> void:
	var ends: Array[float]=[FIRST_BUS_END,SECOND_BUS_RUN.x,SECOND_BUS_RUN.y]
	for j in junctions:
		if crossing_only(j): continue
		for d: float in [j-JUNCTION_HALF_LENGTH,j+JUNCTION_HALF_LENGTH]:
			if bus_lane(d): ends.append(d)
	for d in ends:
		bus_line_ends.append(spot(d,bus_edge_x(d,1)-BUS_LINE_HALF_WIDTH))

	# Generate each physical footprint once. Both the scenery and the static
	# bodies use this exact transform, including the flare and road gradient.
	for run in BUS_MEDIAN:
		var d:=float(run[0])
		while d<run[1]:
			var e:=minf(d+3,run[1])
			var s:=(d+e)*.5
			if rail_clear(s,(e-d)*.5) and e-d>.45:
				match bus_edge(s,0):
					BusEdge.POST,BusEdge.KERB:
						bus_piece(BusEdge.KERB,0,d+.08,e-.08,.35,.086)
						if run[2]==BusEdge.POST: bus_piece(BusEdge.POST,0,s-.04,s+.04,.08,.79)
					BusEdge.LOW_RAIL:
						bus_piece(BusEdge.LOW_RAIL,0,d,e,.18,.78)
			d=e
	bus_piece(BusEdge.DRUM,0,BUS_DRUM-.4,BUS_DRUM+.4,.8,.91)
	for nose in BUS_ISLANDS:
		var d:=float(nose[0])+1.45
		while d<nose[1]-.2:
			for side in [-1,1]:
				bus_piece(BusEdge.POST,1,d-.04,d+.04,.08,.79,side*bus_taper(d,nose[0],nose[1]))
			d+=2.44
		bus_piece(BusEdge.GUARD,1,nose[1],nose[1]+4,.98,.81)
	for bay in BUS_BAYS:
		var side:=int(bay[1])
		var center:=float(bay[0])
		bus_piece(BusEdge.PLATFORM,side,center-7.35,center+7.35,1.8,.31)
		var d:=float(bay[3])
		if side>0:
			for nose in BUS_ISLANDS:
				if nose[1]>=d and nose[1]<center: d=nose[1]+4.0
		while d<bay[4]:
			var e:=minf(d+2.52,bay[4])
			if bus_edge((d+e)*.5,side)==BusEdge.RAIL and rail_clear((d+e)*.5,(e-d)*.5):
				bus_piece(BusEdge.RAIL,side,d,e,.14,1.21,side*.85)
			d=e

	# From the station, a row of flexible posts becomes steel only after
	# the crossing. Keep the loading lane distinct from the centre line.
	for run in [[4270,4309,0],[4320,4321.6,0],[4326.4,4355.6,0],[4300,4321.6,-1]]:
		var start:=float(run[0])
		var count:=ceili((run[1]-start)/2.7)
		var pitch: float=(run[1]-start)/count
		for k in count:
			bus_piece(BusEdge.STATION_RAIL,run[2],start+k*pitch,start+(k+1)*pitch,.14,1.06,run[2]*.58)
	for k in range(4327,4355,2):
		bus_piece(BusEdge.POST,-1,k-.04,k+.04,.08,.79,-station_taper(k)*.5)

func service_road(s: float) -> bool:
	return s>=SURFACE and s<school-14

func right_bay(s: float) -> float:
	if s<marks[3]:
		return (smoothstep(242,280,s)-smoothstep(351,383,s)
			+smoothstep(418,457,s)-smoothstep(554,595,s))
	if s<2640:
		return (smoothstep(1009,1048,s)-smoothstep(1785,1840,s)
			+smoothstep(2078,2135,s)-smoothstep(2191,2230,s)
			+smoothstep(2250,2294,s)-smoothstep(2506,2534,s)
			+smoothstep(2534,2574,s)-smoothstep(2612,2640,s))
	return smoothstep(3423,3451,s)-smoothstep(4147,4180,s)

func driving_edge(s: float) -> float:
	var j:=split_at(s)
	if j>0 and s<island(j): return outer(s)+exit_offset(s,j)
	return outer(s)

func outer(s: float) -> float:
	if s<marks[1] or s>=marks[6]: return 2.55
	return 2.14+LANE*right_bay(s)

func median(s: float) -> float:
	if s<marks[1] or s>=marks[6]: return -1.8
	if s<marks[2]: return -12.6-2.0*bus_widen(s,1)
	if s<marks[3]: return -9.0
	if s<SURFACE:
		# At each left turn a short pocket opens between the blue line and
		# the through lane. After the crossing the blue line returns to it.
		var pocket:=smoothstep(1294,1322,s)-smoothstep(1386,1414,s)
		pocket+=smoothstep(1484,1510,s)-smoothstep(1638,1672,s)
		return -5.4-2.0*bus_widen(s,1)-LANE*(pocket+smoothstep(1776,1797,s)+smoothstep(2280,2395,s))
	if s<marks[5]: return ramp_offset(s)-LANE*.5
	if s<school: return -LANE*.5
	# The extra left pocket by the public car park ends in a painted taper.
	return -1.8-LANE*(smoothstep(GARAGE_WALK+3,GARAGE_WALK+19,s)-smoothstep(GARAGE_ENTRY-9,GARAGE_ENTRY+37,s))

func lanes(s: float) -> int:
	return maxi(1,roundi((outer(s)-median(s)-2.0*bus_widen(s,1)-.34)/LANE))

func inner(s: float) -> float:
	if service_road(s): return median(s)-.65
	if s>=4147 and s<4372:
		return median(s)-LANE*(2.0-smoothstep(4360,4372,s))-.34-station_taper(s)
	return super.inner(s)+2.0*(bus_widen(s,1)-bus_widen(s,-1))

func instruction(s: float) -> Array:
	var step:=next(s)
	if step==4 and s<marks[4]-365: return ["10용사로","직진","↑",marks[4]]
	if step==4: return ["병점고 방면","우측 지상 차로","↗",marks[4]]
	if step==5:
		if s<fork+6: return ["병점중앙로","직진","↑",fork]
		if s<bridge-16: return ["병점역 방면","고가 아래","↑",bridge-20]
		return ["병점역 방면","우측 길","↗",marks[5]]
	if step==6 and s<school+5: return ["병점역 방면","직진","↑",school]
	return super.instruction(s)

func lane_hint(s: float) -> String:
	if s>=marks[2]-175 and s<marks[2]: return "동탄중앙로  ·  우측 차로"
	if s>=marks[4]-245 and s<marks[4]: return "10용사로  ·  병점고 방면"
	if s>=bridge-145 and s<bridge-16: return "우측 차로에서 직진"
	if s>=bridge-16 and s<marks[5]: return "파란색 유도선"
	if s>=school-128 and s<school-12: return "병점역 방면  ·  좌측 차로"
	return roads[next(s)]

func cycle(i: int,t: float) -> float:
	# The footage only contains parts of each signal cycle.
	return fposmod(t+(0.0 if lights[i]==marks[0] else float((i-1)*11)),34.0)

func phase(i: int,t: float) -> int:
	var seconds:=cycle(i,t)
	return 0 if seconds<20 else (1 if seconds<23 else 2)
