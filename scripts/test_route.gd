extends "res://scripts/drive_route.gd"

const INDEX := 6
# Smoothed local offsets only. The two ends of the recording gap meet at
# (-556, -1922). No extra section or absolute GPS coordinates are stored.
const PATH := [
	Vector3(0,0,0),Vector3(0,-94,28),Vector3(5,-166,34),
	Vector3(1,-276,47),Vector3(-42,-1039,42),Vector3(-49,-1125,41),
	Vector3(-64,-1212,41),Vector3(-86,-1297,41),Vector3(-115,-1380,41),
	Vector3(-154,-1462,43),Vector3(-201,-1543,43),Vector3(-250,-1615,42),
	Vector3(-307,-1682,42),Vector3(-366,-1743,40),Vector3(-556,-1922,42),
	Vector3(-628,-1980,43),Vector3(-705,-2032,43),Vector3(-799,-2082,43),
	Vector3(-878,-2113,36),Vector3(-963,-2139,38),Vector3(-1054,-2162,38),
	Vector3(-1129,-2179,35),Vector3(-1279,-2224,64),Vector3(-1788,-2381,67),
	Vector3(-1906,-2422,52),Vector3(-2680,-2657,96),Vector3(-2841,-2706,52),
	Vector3(-2950,-2737,36),Vector3(-3015,-2757,30),Vector3(-3109,-2783,0)
]
const SPLIT := 2760.0
const OVERPASSES := [790,1510,2980,3560,4532]
const MERGE := 4710.0

func _init() -> void:
	bake(PATH)
	start_label="공사 구간"
	end_label="구간 끝"
	marks=[23.0,790.0,1510.0,2097.0,SPLIT,2980.0,3560.0,4370.0,4532.0,MERGE,length]
	directions=["직진","직진","좌커브","직진","직진","직진","직진","감속","직진","합류 주의","통과"]
	symbols=["↑","↑","↖","↑","↑","↑","↑","↓","↑","↙","↑"]
	places=["출발 신호","보행 육교","붉은 노면","방음벽","분홍색 분기","주안산단고가교","방축고가교","정체 구간","가좌IC고가교","우측 차로","녹화 끝"]
	roads=["공사 구간","방음벽 직선","방음벽 곡선","옹벽 구간","본선 유지","공사 가림막","공장 지대","확장 구간","서행 구간","고가교 너머","합류 구간"]
	lights=[marks[0]+19]
	overview_points()

func map_point(p: Vector3) -> Vector2:
	return Vector2(243,79)+Vector2(p.x,p.z).rotated(-.72)*.053

func phase(_i: int,t: float) -> int:
	# Only the first change is visible. There is no further recorded light.
	return 2 if t<10.5 else 0

func at(s: float) -> Vector3:
	var p:=super.at(s)
	# A gentle crest by the sound wall and the cutting under the footbridge.
	p.y=4.6*smoothstep(80,405,s)-7.0*smoothstep(650,1420,s)+2.4*smoothstep(1510,1910,s)
	return p

func guidance(s: float) -> Vector3:
	# The camera car follows the new right lane behind the canvas truck.
	return spot(s,LANE*smoothstep(4538,4564,s))

func lanes(s: float) -> int:
	if s<4120: return 2
	return 3 if s<4516 else 4

func median(s: float) -> float:
	return -5.82-LANE*smoothstep(4130,4300,s)

func outer(s: float) -> float:
	return 2.17+LANE*smoothstep(4506,4536,s)
