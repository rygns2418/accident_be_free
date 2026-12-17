extends "res://scripts/drive_route.gd"

# Metres along the recommended driving lane. The game starts facing -Z.
# Each control point stores x, z and the distance trimmed for a rounded corner.
const INDEX := 5
const NAME := "시범한빛금호어울림 정문"
const POINTS := [
	Vector3(0,19,0), Vector3(0,0,9), Vector3(-104,0,12),
	Vector3(-112,-168,60), Vector3(-141,-328,60), Vector3(-174,-452,56),
	Vector3(-227,-572,36), Vector3(-264,-644,15), Vector3(-76,-739,15),
	Vector3(-18,-640,38), Vector3(37,-593,32), Vector3(102,-582,29),
	Vector3(313,-587,65), Vector3(419,-600,50), Vector3(770,-758,40),
	Vector3(852,-776,40), Vector3(1136,-758,40), Vector3(1230,-758,42),
	Vector3(1328,-790,44), Vector3(1465,-868,42), Vector3(1541,-893,36),
	Vector3(1837,-925,62), Vector3(1964,-904,59), Vector3(2198,-889,14),
	Vector3(2227,-886,14), Vector3(2289,-833,38), Vector3(2430,-779,67),
	Vector3(2568,-712,61), Vector3(2675,-573,51), Vector3(2739,-488,34),
	Vector3(2793,-439,34), Vector3(2833,-326,12), Vector3(2871,-339,0)
]
const DIRECTIONS := ["좌회전","우회전","우회전","우회전","우측 진행","우측 분기","좌회전","도착"]
const PLACES := ["금호어울림 정문","동탄중앙로","금곡초교사거리","휴먼시아사거리","병점고등학교 방면","떡전골로 · 병점역 방면","병점역 진입로","병점역"]
const ROADS := ["단지 출구","정문 앞 생활도로","동탄중앙로","서동탄역 방면","10용사로","10용사로","떡전골로","병점역 앞"]
const TURNS := [1,2,7,8,18,24,31,32]

func _init() -> void:
	stop_required=true
	directions=DIRECTIONS
	places=PLACES
	roads=ROADS
	symbols=["←","→","→","→","↗","↗","←","P"]
	start_label="금호어울림"
	end_label="병점역"
	bake(POINTS)
	for index in TURNS:
		var node: Vector3=POINTS[index]
		marks.append(curve.get_closest_offset(Vector3(node.x,0,node.y)))
	marks[-1]=length
	lights=[marks[1]+285,marks[1]+485,marks[2],marks[3],marks[3]+650,
		marks[3]+975,marks[4],marks[4]+385,marks[5]+430,marks[5]+675]
	junctions=lights.duplicate()
	junctions.append_array([marks[0],marks[1],marks[6]])
	junctions.sort()
	overview_points()

func map_point(p: Vector3) -> Vector2:
	# North up, in the same 264 by 109 rectangle used by the short drives.
	return Vector2(230,23)-Vector2(p.x,p.z).rotated(.18)*.068

func lanes(s: float) -> int:
	if s<marks[1] or s>=marks[6]: return 1
	if s>=marks[5] or (s>=marks[2] and s<marks[3]): return 2
	return 3

func outer(s: float) -> float:
	return 2.55 if s<marks[1] or s>marks[6] else 2.15

func cycle(i: int,t: float) -> float:
	return fposmod(t+float(i*11),34)

func phase(i: int, t: float) -> int:
	# Offset cycles prevent a single stop from synchronising every junction.
	var seconds:=cycle(i,t)
	return 0 if seconds<20 else (1 if seconds<23 else 2)
