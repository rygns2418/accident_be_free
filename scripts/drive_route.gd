extends RefCounted

# Distances use metres along the carriageway. Route data also feeds both maps.
var directions: Array
var symbols: Array
var places: Array
var roads: Array
var start_label: String
var end_label: String
const LANE := 3.6
var curve := Curve3D.new()
var marks: Array[float] = []
var length := 0.0
var junctions: Array[float] = []
var lights: Array[float] = []
var practice_points: Array = []
var overview := PackedVector2Array()


func bake(points: Array) -> void:
	curve.bake_interval=2.0
	var nodes:=PackedVector3Array()
	for p in points: nodes.append(Vector3(p.x,0,p.y))
	for i in nodes.size():
		var p:=nodes[i]
		var trim: float=points[i].z
		if trim==0:
			curve.add_point(p)
			continue
		var a:=p+p.direction_to(nodes[i-1])*trim
		var b:=p+p.direction_to(nodes[i+1])*trim
		# A quadratic fillet represented as two cubic control handles.
		curve.add_point(a,Vector3.ZERO,(p-a)*2.0/3.0)
		curve.add_point(b,(p-b)*2.0/3.0,Vector3.ZERO)
	length=curve.get_baked_length()

func overview_points() -> void:
	for s in range(0,int(length),12): overview.append(map_point(at(s)))
	overview.append(map_point(at(length)))

func at(s: float) -> Vector3:
	if s<0: return curve.sample_baked(0)+Vector3.FORWARD*s
	if s>length: return curve.sample_baked(length)+curve.sample_baked(length-1).direction_to(curve.sample_baked(length))*(s-length)
	return curve.sample_baked(s)

func forward(s: float) -> Vector3:
	return at(s-1.0).direction_to(at(s+1.0))

func right(s: float) -> Vector3:
	return forward(s).cross(Vector3.UP).normalized()

func spot(s: float, offset: float, height:=0.0) -> Vector3:
	return at(s)+right(s)*offset+Vector3.UP*height

func frame(s: float) -> Transform3D:
	return Transform3D(Basis.looking_at(forward(s)),at(s))

func map_point(_p: Vector3) -> Vector2:
	return Vector2.ZERO

func next(s: float) -> int:
	for i in marks.size()-1:
		if s<marks[i]+4: return i
	return marks.size()-1

func signed_distance(s: float) -> float:
	var dist:=INF
	for j in junctions:
		if absf(s-j)<absf(dist): dist=s-j
	return dist

func lanes(_s: float) -> int:
	return 2

func median(s: float) -> float:
	return LANE*(.5-lanes(s))

func outer(_s: float) -> float:
	return 2.15

func driving_edge(s: float) -> float:
	return outer(s)

func ramp_departure(_s: float,_x: float) -> bool:
	return false

func invades_bus_lane(_s: float,_side: float,_pose: Transform3D,_half: Vector2) -> bool:
	return false

func inner(s: float) -> float:
	return 2.0*median(s)-outer(s)

func cycle(_i: int,t: float) -> float:
	return t

func phase(_i: int,_t: float) -> int:
	return 0

func guidance(s: float) -> Vector3:
	return at(s)

func stop_line(j: float) -> float:
	return j-19.0

func instruction(s: float) -> Array:
	var i:=next(s)
	return [places[i],directions[i],symbols[i],marks[i]]
