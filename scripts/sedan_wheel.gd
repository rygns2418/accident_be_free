extends RefCounted

# Local dimensions are in millimetres. Keep the whole assembly, including
# switches and their legends, in a single draw call shared between stages.
static var _model: ArrayMesh
var _surface := SurfaceTool.new()
var _count := 0

const BLACK := Color("#101317")
const PLASTIC := Color("#25292e")
const LEATHER := Color("#292c30")
const SILVER := Color("#bec6cc")
const WHITE := Color("#ecf4f6")
enum { BASE, HIDE, METAL, BACKLIT, RIM }

static func build(parent: Node3D) -> void:
	if not _model:
		_model = new()._create()
	var wheel := MeshInstance3D.new()
	wheel.name = "LeatherWheel"
	wheel.mesh = _model
	wheel.layers = 2
	wheel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(wheel)

func _create() -> ArrayMesh:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_grip()
	_spokes()
	_center()
	_surface.generate_normals()
	var finish := ShaderMaterial.new()
	finish.shader = Shader.new()
	finish.shader.code = FINISH
	_surface.set_material(finish)
	return _surface.commit()

# Clockwise contour when viewed from the driver. Connect successive sections
# with indexed quads so a rolled edge has continuous normals.
func _connect(previous: int, first: int, size: int) -> void:
	for i in size:
		var j := (i+1) % size
		_surface.add_index(previous+i)
		_surface.add_index(previous+j)
		_surface.add_index(first+j)
		_surface.add_index(previous+i)
		_surface.add_index(first+j)
		_surface.add_index(first+i)

func _loop(path: PackedVector2Array, depth: float, tint: Color, finish: int, previous := -1) -> int:
	var first := _count
	_surface.set_color(tint)
	_surface.set_uv(Vector2(finish, 0))
	for p in path:
		_surface.add_vertex(Vector3(p.x,p.y,depth)*.001)
	_count += path.size()
	if previous >= 0:
		_connect(previous, first, path.size())
	return first

func _lid(first: int, n: int) -> void:
	for i in range(1,n-1):
		_surface.add_index(first)
		_surface.add_index(first+i)
		_surface.add_index(first+i+1)

func _round_box(x: float, y: float, w: float, h: float, r: float) -> PackedVector2Array:
	var path := PackedVector2Array()
	var corner := Vector2(w*.5-r,h*.5-r)
	for side in 4:
		var axis := Vector2(1 if side < 2 else -1,1 if side in [0,3] else -1)
		for j in 5:
			var a := (side+j*.25)*PI*.5
			path.append(Vector2(x,y)+corner*axis+Vector2(sin(a),cos(a))*r)
	return path

func _outline(coords: Array, side := 1) -> PackedVector2Array:
	var path := PackedVector2Array()
	for n in range(0,coords.size(),2):
		path.append(Vector2(coords[n]*side,coords[n+1]))
	if side < 0: path.reverse()
	return path

# A soft shoulder around the horn pad, switch surrounds and key caps.
func _panel(path: PackedVector2Array, back: float, front: float, bevel: float, color: Color, finish := BASE) -> void:
	var inset := PackedVector2Array()
	var outer := PackedVector2Array()
	for i in path.size():
		var a := (path[i]-path[i-1]).normalized()
		var b := (path[(i+1)%path.size()]-path[i]).normalized()
		var step := Vector2(a.y+b.y,-a.x-b.x)*bevel/maxf(.5,1+a.dot(b))
		inset.append(path[i]+step)
		outer.append(path[i]+step*.28)
	var edge := _loop(path,back,color.darkened(.5),finish)
	edge = _loop(path,front-bevel,color.darkened(.3),finish,edge)
	edge = _loop(outer,front-bevel*.28,color,finish,edge)
	edge = _loop(inset,front,color,finish,edge)
	_lid(edge,path.size())

func _grip() -> void:
	const SLICES := 144
	const STEPS := 24
	var start := _count
	_surface.set_uv(Vector2(RIM,0))
	for j in STEPS:
		var cross_angle := j*TAU/STEPS
		var first := _count
		for i in SLICES:
			var angle := i*TAU/SLICES
			# Thumb rests flare into the inner edge just above the switches.
			var rest := smoothstep(.27,.48,cos(angle))*(1-smoothstep(.48,.66,cos(angle)))
			var radius := 162-5*rest+(18+5*rest)*cos(cross_angle)
			var z := (19+3*rest)*sin(cross_angle)
			_surface.set_color(LEATHER.darkened(.26*maxf(0,-cos(cross_angle))))
			_surface.add_vertex(Vector3(radius*sin(angle),radius*cos(angle),z)*.001)
		_count += SLICES
		if j > 0: _connect(first-SLICES,first,SLICES)
	_connect(_count-SLICES,start,SLICES)

func _spokes() -> void:
	# Separate tapered blades leave the bottom of the leather rim continuous.
	for side in [-1,1]:
		var blade:=_outline([15,-73,64,-36,56,-83,38,-148,29,-157,14,-150,9,-113],side)
		_panel(blade,-24,3,5,PLASTIC)
		var accent:=_outline([26,-81,57,-58,47,-93,35,-139,29,-144,24,-139,22,-117],side)
		_panel(accent,1,8,3,SILVER,METAL)
		var arm := _outline([
			159,-5,149,-47,135,-37,120,-33,58,-35,54,32,
			111,30,125,31,134,35,141,44,150,64,158,19
		],side)
		_panel(arm,-31,9,7,LEATHER,HIDE)
		_panel(_round_box(side*107,-2,94,52,14),7,16,5,SILVER,METAL)
		_panel(_round_box(side*101,-2,81,46,10),14,17,1.5,BLACK)
		_controls(side)

func _controls(side: int) -> void:
	for col in [91,123]:
		var x: int = side*col
		for y in [14,-17]:
			_panel(_round_box(x,y,31,11.5,3),16,18.5,1.3,PLASTIC)
		_panel(_round_box(x,-1,30,17,3),16,18,1.5,BLACK)
		_panel(_round_box(x,-1,17,7,2),17,22,1.5,SILVER,METAL)
		for y in [-6,4]:
			_mark([x-3,y,x+3,y])
		_mark([x,3,x,6])
	# Key pictograms. Separate the two switch banks into phone/audio and cruise.
	if side < 0:
		_mark([-126,15,-126,13,-123,11,-120,13,-120,15])
		_mark([-123,17,-123,13])
		_mark([-98,12,-98,16,-96,14,-94,16,-94,12])
		_mark([-92,12,-92,16,-89,16,-89,12,-92,12])
		_mark([-87,12,-87,16,-84,15,-84,13,-87,12])
		_mark([-79,16,-82,16,-82,12,-79,12])
		_mark([-82,14,-80,14])
		_mark([-126,-19,-127,-18,-125,-15,-120,-14,-120,-16])
		_mark([-95,-18,-95,-16,-93,-15,-89,-15,-87,-16,-87,-18])
	else:
		_mark([88,12,88,17,93,17,93,12,88,12])
		_mark([90,10,95,10,95,15])
		_mark([119,11,119,13,120,16,126,16,127,13,127,11])
		_mark([119,13,127,13])
		_mark([87,-18,87,-16,89,-14,93,-14,95,-16,95,-18,93,-20,89,-20,87,-18])
		_mark([87,-17,95,-17])
		_mark([91,-17,91,-20])
		_mark([118,-20,120,-14])
		_mark([128,-20,126,-14])
		_mark([120,-17,126,-17])

func _mark(points: Array, z := 18.8, width := .8, ink := WHITE, finish := BACKLIT) -> void:
	var path := _outline(points)
	for i in range(1,path.size()):
		var d := (path[i]-path[i-1]).normalized()*width*.5
		var v := d.orthogonal()
		var stripe := PackedVector2Array([path[i-1]-v-d,path[i]-v+d,path[i]+v+d,path[i-1]+v-d])
		_lid(_loop(stripe,z,ink,finish),4)

func _center() -> void:
	var airbag := _outline([
		-36,52,-19,54,19,54,36,52,49,48,60,41,68,30,74,14,
		78,-4,77,-21,71,-42,60,-60,44,-74,24,-81,0,-84,-24,-81,
		-44,-74,-60,-60,-71,-42,-77,-21,-78,-4,-74,14,-68,30,-60,41,-49,48
	])
	_panel(airbag,-47,23,12,LEATHER,HIDE)
	# A single leather pad with a recessed seam and embossed horn pictogram.
	var inset:=PackedVector2Array()
	var edge:=PackedVector2Array()
	for v in airbag:
		inset.append(v*Vector2(.824,.81)+Vector2(0,-3))
		edge.append(v*Vector2(.852,.84)+Vector2(0,-2.7))
	_panel(edge,21,24,1.4,BLACK)
	_panel(inset,22,30,6,LEATHER,HIDE)
	for i in 2:
		var ink:=Color("#5b5d60") if i==0 else Color("#0e1012")
		var y:=8.5+i*.65
		_mark([-9,y+2,-5,y+2,0,y+5,0,y-5,-5,y-2,-9,y-2,-9,y+2],30.2+i*.1,1.1,ink,BASE)
		_mark([3,y+3,4,y,3,y-3],30.2+i*.1,1.1,ink,BASE)
		_mark([6,y+5,7.5,y,6,y-5],30.2+i*.1,1.1,ink,BASE)

# Material ID in UV.x. Grain and stitched seams stay in wheel space when the
# wheel spins. The thin seam has an antialiased edge at lower web resolutions.
const FINISH := """
shader_type spatial;
varying vec3 mm;
void vertex() {
	mm = VERTEX * 1000.0;
}
float grain(vec3 p) {
	vec3 q = fract(floor(p) * vec3(.1031,.1030,.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z) - .5;
}
void fragment() {
	float kind = UV.x;
	vec3 tint = COLOR.rgb;
	// Soft reflections from the windshield and the darker band of the roof.
	vec3 ray = reflect(-VIEW,NORMAL);
	float glass = smoothstep(.12,.65,ray.y)*(1.-smoothstep(.74,.98,ray.y));
	ROUGHNESS = .65;
	SPECULAR = .18;
	if (abs(kind-1.) < .5 || kind > 3.5) {
		float pores = grain(mm * 1.32);
		float graze = 1.-max(0.,dot(VIEW,NORMAL));
		tint += vec3(.09,.11,.135)*(glass + .88*graze*graze);
		tint *= 1.0 + pores*.20;
		ROUGHNESS = .47 + pores*.08;
		SPECULAR = .24;
		if (kind > 3.5) {
			float angle = atan(abs(mm.x),mm.y);
			float seam = min(abs(angle-.815),abs(angle-2.58))*162.;
			tint *= .33 + .67*smoothstep(.38,1.35,seam);
			tint += vec3(.12)*smoothstep(.4,1.,seam)*(1.-smoothstep(1.,1.65,seam));
			float thread = mm.z - 8.;
			float stitches = abs(fract(angle*31.+thread*.16)-.5);
			float inside = (1.-smoothstep(1.3,2.1,abs(thread)))*(1.-smoothstep(152.,158.,length(mm.xy)));
			tint *= 1.-.45*inside*(1.-smoothstep(.2,.95,abs(thread)));
			tint = mix(tint,vec3(.39,.4,.41),inside*(1.-smoothstep(.05,.2,stitches)));
		}
	} else if (abs(kind-2.) < .5) {
		tint *= .56 + .37*glass + .18*smoothstep(-.16,.16,ray.y);
		ROUGHNESS = .31;
		METALLIC = .42;
		SPECULAR = .4;
	} else if (kind > 2.5) {
		EMISSION = tint * .30;
	}
	ALBEDO = tint;
}
"""
