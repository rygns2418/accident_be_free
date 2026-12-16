extends RefCounted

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
const LANE := 3.6
var curve := Curve3D.new()
var marks: Array[float] = []
var length := 0.0
var junctions: Array[float] = []
var lights: Array[float] = []
var overview := PackedVector2Array()

func _init() -> void:
	curve.bake_interval=2.0
	var nodes:=PackedVector3Array()
	for p in POINTS: nodes.append(Vector3(p.x,0,p.y))
	for i in nodes.size():
		var p:=nodes[i]
		var trim: float=POINTS[i].z
		if trim==0:
			curve.add_point(p)
			continue
		var a:=p+p.direction_to(nodes[i-1])*trim
		var b:=p+p.direction_to(nodes[i+1])*trim
		# A quadratic fillet represented as two cubic control handles.
		curve.add_point(a,Vector3.ZERO,(p-a)*2.0/3.0)
		curve.add_point(b,(p-b)*2.0/3.0,Vector3.ZERO)
	length=curve.get_baked_length()
	for index in TURNS: marks.append(curve.get_closest_offset(nodes[index]))
	marks[-1]=length
	lights=[marks[1]+285,marks[1]+485,marks[2],marks[3],marks[3]+650,
		marks[3]+975,marks[4],marks[4]+385,marks[5]+430,marks[5]+675]
	junctions=lights.duplicate()
	junctions.append_array([marks[0],marks[1],marks[6]])
	junctions.sort()
	for s in range(0,int(length),12): overview.append(map_point(at(s)))
	overview.append(map_point(at(length)))

func at(s: float) -> Vector3:
	if s<0: return Vector3(0,0,19-s)
	if s>length: return curve.sample_baked(length)+Vector3(38,0,-13).normalized()*(s-length)
	return curve.sample_baked(s)

func forward(s: float) -> Vector3:
	return at(s-1.0).direction_to(at(s+1.0))

func right(s: float) -> Vector3:
	return forward(s).cross(Vector3.UP)

func spot(s: float, offset: float, height:=0.0) -> Vector3:
	return at(s)+right(s)*offset+Vector3.UP*height

func frame(s: float) -> Transform3D:
	return Transform3D(Basis.looking_at(forward(s)),at(s))

func map_point(p: Vector3) -> Vector2:
	# North up, in the same 264 by 109 rectangle used by the short drives.
	return Vector2(230,23)-Vector2(p.x,p.z).rotated(.18)*.068

func next(s: float) -> int:
	for i in marks.size()-1:
		if s<marks[i]+4: return i
	return marks.size()-1

func signed_distance(s: float) -> float:
	var dist:=INF
	for j in junctions:
		if absf(s-j)<absf(dist): dist=s-j
	return dist

func lanes(s: float) -> int:
	if s<marks[1] or s>=marks[6]: return 1
	if s>=marks[5] or (s>=marks[2] and s<marks[3]): return 2
	return 3

func median(s: float) -> float:
	return LANE*(.5-lanes(s))

func outer(s: float) -> float:
	return 2.55 if s<marks[1] or s>marks[6] else 2.15

func inner(s: float) -> float:
	return 2.0*median(s)-outer(s)

func cycle(i: int,t: float) -> float:
	return fposmod(t+float(i*11),34)

func phase(i: int, t: float) -> int:
	# Offset cycles prevent a single stop from synchronising every junction.
	var seconds:=cycle(i,t)
	return 0 if seconds<20 else (1 if seconds<23 else 2)
