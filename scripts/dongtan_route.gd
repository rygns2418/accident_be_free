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
	Vector3(2059,-902,40), Vector3(2140,-885,21), Vector3(2184,-879,18),
	Vector3(2229,-859,21), Vector3(2417,-771,58), Vector3(2538,-712,39),
	Vector3(2602,-663,35), Vector3(2689,-538,35), Vector3(2736,-481,34),
	Vector3(2816,-414,23), Vector3(2851,-308,32), Vector3(2908,-216,11),
	Vector3(2929,-227,0)
]
const DIRECTIONS := ["좌회전","우회전","우회전","우회전","우측 차로","직진","좌회전","도착"]
const PLACES := ["어울림 정문","동탄중앙로","금곡초교사거리","휴먼시아사거리","병점고 방면","병점역 방면","역 주차장","병점역"]
const ROADS := ["단지 출구","정문 앞 생활도로","동탄중앙로","서동탄역 방면","10용사로","10용사로","떡전골로","병점역 앞"]
const TURNS := [1,2,7,8,19,26,35,36]
const WORK := [323,518]
const WALKWAY := 640.0
var bridge: float
var school: float
var fork: float
var prompts: Array=[]

func _init() -> void:
	stop_required=true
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
	school=marks[5]+264
	fork=marks[4]+302
	lights=[166.0,368.0,552.0,marks[2],marks[3],1215.0,1400.0,1564.0,1776.0,1895.0,
		2191.0,2520.0,marks[4],fork,bridge-62,marks[5]+7,school,school+91,
		length-343,marks[0]]
	junctions=lights.duplicate()
	junctions.append_array([marks[1],marks[6]])
	junctions.sort()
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

func cue_distance(index: int,speed: float) -> float:
	var cue: Array=prompts[index]
	if cue[1] in ["central","right","humansia","near"]:
		return cue[0]-clampf(speed*5.0-44.0,0,52)
	return cue[0]

func crossing_only(j: float) -> bool:
	return j in [166.0,552.0,bridge-62,school+91]

func split_at(s: float) -> float:
	for j in [fork,bridge-20]:
		if s>j-63 and s<j+12: return j
	return -1.0

# Distance from the recommended lane centre to the departing right lane.
# Kept in one place for paint, asphalt, the navigation inset and traffic.
func exit_offset(s: float,j: float) -> float:
	var d:=maxf(0,s-j+26)
	return LANE*smoothstep(j-63,j-27,s)+d*(.36+.008*d)

func has_wall(s: float) -> bool:
	return s>bridge-116 and s<marks[5]+55 and split_at(s)<0

func center_rail(s: float) -> bool:
	return service_road(s) or (s>school and s<length-42 and (s<length-345 or s>length-141))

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

func stop_line(j: float) -> float:
	return j-(7.0 if j==marks[0] else 19.0)

func bus_lane(s: float) -> bool:
	return (s>marks[1] and s<marks[2]) or (s>1136 and s<1800)

func service_road(s: float) -> bool:
	return s>marks[4] and s<school-14

func right_bay(s: float) -> float:
	# The works occupy the kerb lane. Later the bus bay opens on the right.
	return smoothstep(153,201,s)-smoothstep(569,638,s) + smoothstep(1230,1300,s)-smoothstep(2130,2230,s) + smoothstep(marks[4]-110,marks[4]-66,s)-smoothstep(marks[4]+8,marks[4]+63,s) + smoothstep(marks[5]+62,marks[5]+127,s)-smoothstep(length-345,length-251,s)

func driving_edge(s: float) -> float:
	var j:=split_at(s)
	if j>0 and s<j-12: return minf(5.77,outer(s)+exit_offset(s,j))
	return outer(s)

func outer(s: float) -> float:
	if s<marks[1] or s>=marks[6]: return 2.55
	return 2.14+LANE*right_bay(s)

func median(s: float) -> float:
	if s<marks[1] or s>=marks[6]: return -1.8
	if s<marks[2]: return -12.6+LANE*right_bay(s)
	if s<marks[3]: return -9.0
	if s<marks[4]:
		var extra:=smoothstep(1050,1120,s)+smoothstep(1230,1300,s)-smoothstep(1770,1820,s)
		return -5.4-LANE*(extra-right_bay(s))
	if s<school: return -5.4+LANE*(smoothstep(fork+55,fork+128,s)-smoothstep(bridge-66,bridge-18,s)+smoothstep(marks[5]+4,marks[5]+42,s))
	return -1.8

func lanes(s: float) -> int:
	return maxi(1,roundi((outer(s)-median(s)-.34)/LANE))

func inner(s: float) -> float:
	if service_road(s): return median(s)-.65
	return super.inner(s)

func instruction(s: float) -> Array:
	var step:=next(s)
	if step==4 and s<marks[4]-365: return ["10용사로","직진","↑",marks[4]]
	if step==4: return ["병점고 방면","우측 지상 차로","↗",marks[4]]
	if step==5:
		if s<fork+6: return ["병점중앙로","직진","↑",fork]
		if s<bridge-16: return ["병점역 방면","고가 아래","↖",bridge-20]
		return ["병점역 방면","우측 길","↗",marks[5]]
	if step==6 and s<school+5: return ["병점역 방면","직진","↑",school]
	return super.instruction(s)

func lane_hint(s: float) -> String:
	if s>=marks[2]-175 and s<marks[2]: return "동탄중앙로  ·  우측 차로"
	if s>=marks[4]-245 and s<marks[4]: return "10용사로  ·  병점고 방면"
	if s>=bridge-145 and s<bridge-16: return "10용사로  ·  좌측 길"
	if s>=bridge-16 and s<marks[5]: return "파란색 유도선"
	if s>=school-128 and s<school-12: return "병점역 방면  ·  좌측 차로"
	return roads[next(s)]

func cycle(i: int,t: float) -> float:
	# The footage only contains parts of each signal cycle.
	return fposmod(t+(0.0 if lights[i]==marks[0] else float((i-1)*11)),34.0)

func phase(i: int,t: float) -> int:
	var seconds:=cycle(i,t)
	return 0 if seconds<20 else (1 if seconds<23 else 2)
