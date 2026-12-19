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
	lights=[368.0,marks[2],marks[3],1148.0,1390.0,1564.0,1766.0,1895.0,
		2191.0,2470.0,marks[4]-41,fork,bridge-27,marks[5]+36,school,school+91,
		length-343,marks[0]]
	junctions=lights.duplicate()
	junctions.append_array([marks[1],marks[6]])
	junctions.sort()
	overview_points()
	practice_points=[[153.0,"동탄중앙로"],[456.0,"연속 우회전"],[2380.0,"지상 차로"],
		[bridge-155,"고가 아래"],[length-360,"역 주차장"]]
	prompts=[
		[0.0,"chime"],[1.0,"left"],[31.0,"school"],[marks[1]-43,"central"],[202.0,"work"],
		[marks[2]-300,"right300"],[marks[2]-62,"right"],[marks[3]-85,"humansia"],
		[1176.0,"school"],[1466.0,"camera50"],[1610.0,"middle"],
		[marks[4]-204,"surface"],[fork-119,"stay"],[bridge-99,"bridge"],[marks[5]+38,"leftlane"],
		[school-107,"camera30"],[school+116,"merging"],[marks[6]-300,"left300"],
		[marks[6]-116,"near"],[marks[6]-46,"station"],[marks[6]+1,"parking"]
	]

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
	if s<school: return -5.4+LANE*smoothstep(fork+55,fork+128,s)
	return -1.8

func lanes(s: float) -> int:
	return maxi(1,roundi((outer(s)-median(s)-.34)/LANE))

func inner(s: float) -> float:
	if service_road(s): return median(s)-.65
	return super.inner(s)

func instruction(s: float) -> Array:
	var step:=next(s)
	if step==4 and s<marks[4]-350: return ["10용사로","직진","↑",marks[4]]
	if step==5 and s<fork+6: return ["병점중앙로","직진","↑",fork]
	if step==6 and s<school+8: return ["병점역 방면","직진","↑",school]
	return super.instruction(s)

func lane_hint(s: float,side: float) -> String:
	if s<marks[0]+4: return "좌회전 신호와 횡단보도 확인"
	if s<marks[1]+4: return "어린이보호구역  ·  30"
	if s<560: return "오른쪽 작업차 주의" if side>1.6 or s>202 else "중앙 버스차로 주의"
	if s<marks[3]+5: return "우측 차로  ·  횡단보도 확인"
	if s<1360: return "일반 승용차로  ·  30"
	if s<2130: return "가운데 차로 이용"
	if s<marks[4]+5: return "지하차도 옆 지상 차로"
	if s<fork+25: return "병점중앙로에서 직진"
	if s<bridge+12: return "고가 아래 통과"
	if s<marks[5]+87: return "파란 유도선  ·  좌측 합류 주의"
	if s<school+140: return "병점역 방면  ·  좌측 차로"
	if s<length-245: return "오른쪽 합류 차량 주의"
	if s<marks[6]+2: return "역 앞 횡단보도 확인"
	return "차단기 통과 후 정차"

func cycle(i: int,t: float) -> float:
	# The footage only contains parts of each signal cycle.
	return fposmod(t+(0.0 if lights[i]==marks[0] else float(i*11)),34.0)

func phase(i: int,t: float) -> int:
	var seconds:=cycle(i,t)
	return 0 if seconds<20 else (1 if seconds<23 else 2)
