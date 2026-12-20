extends RefCounted
# Fixed pieces share one batched mesh. Profiles below are measured in mm
# in the driver's local frame. The screens and rotating column are separate.
const Instruments=preload("res://scripts/instruments.gd")
const Wheel=preload("res://scripts/sedan_wheel.gd")
const FINISH=preload("res://shaders/cabin.gdshader")
const DARK:=Color("#0b0c10")
const BLACK:=Color("#15161a")
const HIDE:=Color("#282a30")
const LIP:=Color("#464a50")
const SATIN:=Color("#bfc1c5")
const SHADOW:=Color("#08090c")
const LED:=Color("#46baff")
enum { BASE, LEATHER, CHROME, WOOD, LIGHT, HAZARD }
static var trim: ArrayMesh
var surface:=SurfaceTool.new()
const COLUMN_HEIGHT:=1.087
var frame:=Transform3D.IDENTITY
var offset:=0
# A slight wrap towards the driver puts the map in the same sightline as the cluster.
const GAUGES:=Vector3(-360,1058,-879)
const NAV:=Vector3(50,1078,-853)
const TILT:=-.155
const WRAP:=-.145
const GAUGE_SIZE:=Vector2(380,142)
const MAP_SIZE:=Vector2(302,136)

func build(car) -> ShaderMaterial:
	if not trim:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		dashboard()
		for side in [-1,1]:
			door(side)
			pillar(side)
			var mount:=car.cockpit.get_node("LeftMirror" if side<0 else "RightMirror") as Node3D
			mirror_case(mount,false)
			var x: int=side*862
			var end_x: int=side*1117
			strip(Vector3(x,1030,-857),Vector3(x,1053,-745),Vector3(end_x,1074,-804),Vector3(end_x,1082,-849),HIDE,LEATHER,LIP)
			strip(Vector3(x,1053,-745),Vector3(x,988,-745),Vector3(end_x,1045,-771),Vector3(end_x,1074,-804),BLACK,LEATHER,DARK)
		mirror_case(car.cockpit.get_node("RearMirror"),true)
		instrument_housing()
		console()
		trim=surface.commit()
	var fascia:=MeshInstance3D.new()
	fascia.name="Fascia"
	fascia.mesh=trim
	var mat:=ShaderMaterial.new()
	mat.shader=FINISH
	fascia.material_override=mat
	car.cockpit.add_child(fascia)
	var texture: Texture2D=car.panel.mount(car)
	glass(car.cockpit,texture,false)
	glass(car.cockpit,texture,true)
	var column: Node3D=car.column
	column.name="Column"
	car.cockpit.add_child(column)
	column.position=Vector3(-.36,COLUMN_HEIGHT,-.576)
	column.rotation.x=-.21
	column.add_child(car.steering_wheel)
	Wheel.build(car.steering_wheel)
	return mat

func glass(parent: Node3D,texture: Texture2D,nav: bool) -> void:
	var panel:=MeshInstance3D.new()
	panel.name="Navigation" if nav else "HybridCluster"
	var face:=QuadMesh.new()
	face.size=(MAP_SIZE if nav else GAUGE_SIZE)*.001
	panel.mesh=face
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture=texture
	var split:=float(Instruments.CLUSTER_WIDTH)/Instruments.PANEL.x
	mat.uv1_scale.x=1.0-split if nav else split
	mat.uv1_offset.x=split if nav else 0.0
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	panel.material_override=mat
	parent.add_child(panel)
	panel.transform=panel_frame(nav)
	panel.position*=.001

func panel_frame(nav: bool) -> Transform3D:
	var basis:=Basis(Vector3.UP,WRAP if nav else 0.)*Basis(Vector3.RIGHT,TILT)
	return Transform3D(basis,NAV if nav else GAUGES)

# Build ribbons between section lines, with baked highlights at the folded edges.
func strip(a: Vector3,b: Vector3,c: Vector3,d: Vector3,col: Color,finish:=BASE,end:=Color.TRANSPARENT) -> void:
	surface.set_uv(Vector2(finish,0))
	surface.set_color(col)
	surface.add_vertex(frame*a*.001)
	surface.add_vertex(frame*b*.001)
	if end.a>0: surface.set_color(end)
	surface.add_vertex(frame*c*.001)
	surface.add_vertex(frame*d*.001)
	for i in [0,1,2,0,2,3]: surface.add_index(offset+i)
	offset+=4

func span(x0: float,x1: float,sections: Array,finish:=BASE) -> void:
	for i in range(1,sections.size()):
		var a: Array=sections[i-1]
		var b: Array=sections[i]
		strip(Vector3(x0,a[0],a[1]),Vector3(x1,a[0],a[1]),Vector3(x1,b[0],b[1]),Vector3(x0,b[0],b[1]),a[2],finish,b[2])

func rectangle(x: float,y: float,z: float,w: float,h: float,col: Color,finish:=BASE,end:=Color.TRANSPARENT) -> void:
	strip(Vector3(x-w*.5,y+h*.5,z),Vector3(x+w*.5,y+h*.5,z),Vector3(x+w*.5,y-h*.5,z),Vector3(x-w*.5,y-h*.5,z),col,finish,end)

func outline(p: Vector3,w: float,h: float,r: float) -> PackedVector3Array:
	var path:=PackedVector3Array()
	for i in 4:
		var q:=Vector2.from_angle((i+.5)*PI*.5).sign()*Vector2(w*.5-r,h*.5-r)
		for j in 9:
			var v:=q+Vector2.from_angle((i+j/8.)*PI*.5)*r
			path.append(p+Vector3(v.x,v.y,0))
	path.append(path[0])
	return path

func rounded(p: Vector3,w: float,h: float,r: float,col: Color,finish:=BASE,depth:=0.) -> void:
	var front:=outline(p,w,h,r)
	for i in range(1,front.size()):
		var a:=front[i-1]
		var b:=front[i]
		strip(a,b,p,p,col,finish)
		if depth>0:
			strip(a,b,b-Vector3.BACK*depth,a-Vector3.BACK*depth,col.darkened(.2),finish,BLACK)

func bezel(p: Vector3,w: float,h: float,r: float,edge: float,col: Color) -> void:
	var inner:=outline(p,w,h,r)
	var outer:=outline(p-Vector3.BACK*edge*.65,w+edge*2,h+edge*2,r+edge)
	for i in range(1,inner.size()):
		var strength:=clampf(.62+(inner[i].y-p.y)/h,.28,1.)
		strip(inner[i-1],inner[i],outer[i],outer[i-1],col*strength,CHROME,col)

func dashboard() -> void:
	var top:=[ [950,-1162,BLACK],[1038,-1073,HIDE],[1057,-997,Color("#373a40")] ]
	var shoulder:=[ [1054,-922,Color("#393b40")],[1047,-861,LIP],[1042,-829,HIDE],[1035,-818,HIDE],[1026,-815,BLACK],[1002,-825,SHADOW],[982,-798,BLACK] ]
	span(-870,-560,top+shoulder,LEATHER)
	span(229,870,top+shoulder,LEATHER)
	span(-570,244,top+[[946,-967,BLACK],[943,-765,BLACK],[925,-758,BLACK]],LEATHER)
	for x in [-560,231]:
		strip(Vector3(x,1048,-946),Vector3(x,1048,-807),Vector3(x,943,-769),Vector3(x,940,-966),BLACK)
	span(-870,870,[[954,-798,HIDE],[935,-789,HIDE],[920,-766,HIDE],[909,-765,BLACK],[849,-793,DARK],[560,-927,SHADOW],[30,-938,SHADOW],[30,1050,BLACK],[440,1050,BLACK]],LEATHER)
	# Walnut shelf returns into the door tops. Thin brushed strip below.
	for bounds in [Vector2(-850,-557),Vector2(222,850)]:
		span(bounds.x,bounds.y,[[1009,-823,Color("#271f1e")],[1003,-794,Color("#60544b")],[995,-766,Color("#726359")],[982,-755,Color("#594c43")],[958,-754,Color("#362d2b")]],WOOD)
	span(-562,239,[[970,-875,Color("#392f29")],[976,-801,Color("#685a50")],[968,-756,Color("#594c43")],[958,-754,Color("#362d2b")]],WOOD)
	# Taper back into the higher wood shelf beside the map.
	strip(Vector3(187,976,-802),Vector3(223,1004,-796),Vector3(223,995,-765),Vector3(187,968,-755),Color("#63544b"),WOOD)
	strip(Vector3(187,968,-755),Vector3(223,995,-765),Vector3(223,958,-753),Vector3(187,958,-753),Color("#5c4b42"),WOOD,Color("#3c312b"))
	strip(Vector3(187,976,-801),Vector3(223,1004,-796),Vector3(223,1012,-844),Vector3(187,986,-862),Color("#483a34"),WOOD)
	span(-850,850,[[962,-755,LIP],[960,-752,SATIN],[956,-753,Color("#828389")],[955,-755,HIDE]],CHROME)
	span(-830,830,[[956,-752,BLACK],[949,-753,LIP],[912,-759,HIDE],[906,-761,BLACK]],LEATHER)
	# Recessed blue, individually finned ambient lighting in front of the passenger.
	span(235,829,[[1033,-813,SHADOW],[1013,-812,Color("#17395a")],[1007,-812,LED]],LIGHT)
	for i in 81:
		rectangle(239+i*7,1019,-810,3,23,BLACK,BASE,Color("#214563"))
	for i in 94:
		var x:=216+i*6
		rectangle(x,1035,-816,3.9,.8,Color("#818087"))
	for side in [-1,1]:
		# Demister grille under the windshield.
		for i in 7:
			var x: int=side*704
			var z:=-980+i*10
			var y:=1058-i*.43
			strip(Vector3(x-65,y,z),Vector3(x+65,y,z),Vector3(x+65,y,z+5),Vector3(x-65,y,z+5),DARK)
		vent(side*708,1029,-768,147,50)
	# Central vents under the map and the physical red hazard switch.
	vent(29,917,-734,350,58)
	var key:=Vector3(29,917,-718)
	rounded(key,42,54,5,BLACK,BASE,17)
	bezel(key,41,53,4,1.7,LIP)
	var v:=key+Vector3(0,0,1)
	for i in 3:
		var a:=Vector2.from_angle(PI*.5+i*TAU/3)
		var b:=Vector2.from_angle(PI*.5+(i+1)*TAU/3)
		strip(v+Vector3(a.x,a.y,0)*12,v+Vector3(b.x,b.y,0)*12,v+Vector3(b.x,b.y,0)*7,v+Vector3(a.x,a.y,0)*7,Color("#ff5650"),HAZARD)

func vent(x: float,y: float,z: float,w: float,h: float) -> void:
	var center:=Vector3(x,y,z)
	rounded(center,w,h,7,SHADOW,BASE,53)
	bezel(center+Vector3.BACK*6,w-3,h-3,6,5,SATIN)
	for i in [-1,0,1]:
		var cy: float=y+i*h*.235
		span(x-w*.48,x+w*.48,[[cy+3,z+.6,BLACK],[cy+2,z+5,LIP],[cy,z+5,HIDE],[cy-3,z+1,BLACK]])
	for sign_x in ([-1,1] if w>200 else [0]):
		var p:=center+Vector3(sign_x*w*.265,0,8)
		rounded(p,45,9,2,BLACK,BASE,4)
		rounded(p+Vector3.BACK,42,4,1,SATIN,CHROME)

func instrument_housing() -> void:
	frame=panel_frame(false)
	rounded(Vector3(0,0,-4),418,166,25,SHADOW,BASE,105)
	bezel(Vector3(0,0,1),387,144,25,5,LIP)
	bezel(Vector3(0,0,2),397,154,30,9,HIDE)
	# Roll the hood over the display and tuck its ends down beside the two dials.
	for i in 64:
		var a:=i*PI/64
		var b:=(i+1)*PI/64
		var l:=Vector3(cos(a)*209,sin(a)*39+55,16)
		var r:=Vector3(cos(b)*209,sin(b)*39+55,16)
		strip(l,r,r+Vector3(0,5,-7),l+Vector3(0,5,-7),BLACK,LEATHER,LIP)
		strip(l+Vector3(0,5,-7),r+Vector3(0,5,-7),r+Vector3(0,-21,-94),l+Vector3(0,-21,-94),LIP,LEATHER,HIDE)
	# Column shroud, signal and wiper stalks.
	rounded(Vector3(0,-131,153),148,102,35,BLACK,BASE,160)
	for s in [-1,1]:
		rounded(Vector3(s*137,-96,116),164,18,8,BLACK,BASE,18)
		rounded(Vector3(s*191,-93,126),68,30,12,HIDE,BASE,22)
		for i in [0,1,2]: rectangle(s*(166+i*18),-93,127,2,27,BLACK)
		rectangle(s*179,-89,128,5,2,SATIN)
	frame=panel_frame(true)
	rounded(Vector3(0,0,-5),387,161,15,Color("#08090e"),BASE,122)
	bezel(Vector3(0,0,-3),383,158,14,2,LIP)
	bezel(Vector3(0,0,-1),303,137,2,1,HIDE)
	# Volume dial and touch keys flank the black glass.
	var knob:=Vector3(-171,42,11)
	rounded(knob,30,30,15,LIP,CHROME,17)
	bezel(knob,26,26,13,2,SATIN)
	rounded(knob+Vector3.BACK,25,25,12.5,BLACK)
	rectangle(-171,50,13,1.5,4,Color.WHITE,LIGHT)
	for side in [-1,1]:
		for i in range(2 if side<0 else 0,6):
			var v:=Vector3(side*172,53-21*i,-2)
			rectangle(v.x,v.y-9,v.z,20,.5,LIP)
			rectangle(v.x,v.y,v.z,11,1.4,SATIN,LIGHT)
			rectangle(v.x,v.y+3,v.z,5,1,SATIN,LIGHT)
	frame=Transform3D.IDENTITY

func door(side: int) -> void:
	frame=Transform3D(Basis(Vector3.UP,-side*PI*.5),Vector3(866*side,0,0))
	span(-850,850,[[1045,-31,HIDE],[1054,18,LIP],[1050,54,HIDE],[1043,61,BLACK],[970,55,DARK],[923,64,BLACK],[856,71,HIDE],[650,53,BLACK],[40,51,DARK]],LEATHER)
	span(-825,825,[[958,54,Color("#352b29")],[950,67,Color("#65574c")],[920,78,Color("#584940")],[913,77,Color("#322621")]],WOOD)
	span(-820,820,[[915,78,HIDE],[913,79,SATIN],[909,79,LIP],[908,77,DARK]],CHROME)
	span(-730,730,[[767,61,BLACK],[740,117,HIDE],[724,140,HIDE],[709,145,LIP],[670,142,BLACK],[660,133,DARK]],LEATHER)
	span(-684,701,[[668,142,Color("#3689c0")],[665,140,LED]],LIGHT)
	var x:=-side*483.
	rounded(Vector3(x,991,64),207,69,15,SHADOW,BASE,15)
	bezel(Vector3(x,991,65),200,62,12,2,LIP)
	span(x-77,x+77,[[997,66,HIDE],[994,82,Color.WHITE],[991,89,SATIN],[977,89,Color("#777d86")],[973,73,HIDE]],CHROME)
	rounded(Vector3(x+side*77,1001,88),27,52,6,SATIN,CHROME,23)
	for i in range(-5,6):
		var p:=Vector3(i*119,895,73)
		var q:=p+Vector3(side*88,-139,1)
		strip(p,p+Vector3.RIGHT*2,q+Vector3.RIGHT*2,q,Color("#635b58"))
	frame=Transform3D.IDENTITY

func pillar(side: int) -> void:
	frame=Transform3D(Basis(Vector3.RIGHT,.37),Vector3(side*854,1340,-920))
	frame=frame*Transform3D(Basis(Vector3.UP,-side*.32),Vector3.ZERO)
	span(-40,40,[[660,-36,HIDE],[660,54,HIDE],[-467,54,BLACK],[-467,-36,BLACK]],LEATHER)
	for i in [-1,1]:
		strip(Vector3(i*40,660,54),Vector3(i*40,-467,54),Vector3(i*47,-467,42),Vector3(i*47,660,42),HIDE,LEATHER,LIP)
		strip(Vector3(i*47,660,42),Vector3(i*47,-467,42),Vector3(i*47,-467,-39),Vector3(i*47,660,-39),BLACK)
		rectangle(i*38,60,55,2,1000,DARK)
	frame=Transform3D.IDENTITY

func console() -> void:
	# Piano black climate control panel. Visible when looking down to the right.
	rounded(Vector3(24,801,-730),336,124,16,DARK,BASE,103)
	bezel(Vector3(24,801,-727),332,120,15,4,LIP)
	rounded(Vector3(24,821,-725),287,43,5,BLACK)
	for i in range(-4,5):
		rectangle(24+32*i,783,-727,30,18,HIDE,BASE,BLACK)
		rectangle(24+32*i,784,-726,12,1.5,SATIN,LIGHT)
	for s in [-1,1]:
		var p:=Vector3(24+s*129,821,-719)
		rounded(p,44,44,22,LIP,CHROME,15)
		bezel(p,36,36,18,3,SATIN)
		rounded(p+Vector3.BACK,36,36,18,BLACK)
		rectangle(p.x,833,-717,2,6,LED,LIGHT)
		for i in 7:
			rectangle(24+s*(46+i*8),820,-723,6,5,LED if i<4 else LIP,LIGHT)

	# Footwell liners and the sides of the transmission tunnel close the cabin
	# from high seat positions, including when looking down at a junction.
	for side in [-1,1]:
		strip(Vector3(side*850,40,810),Vector3(side*850,40,-995),Vector3(side*850,900,-995),Vector3(side*850,900,810),DARK)
		strip(Vector3(24+side*161,510,-812),Vector3(24+side*155,474,500),Vector3(24+side*155,15,500),Vector3(24+side*161,15,-812),HIDE,LEATHER,SHADOW)
	span(-137,185,[[761,-755,LIP],[754,-696,BLACK],[560,-697,DARK],[516,-548,BLACK],[474,500,HIDE]])
	for x: int in [-132,180]:
		span(x-5,x+5,[[749,-738,LIP],[753,-688,SATIN],[523,-516,LIP],[475,490,SATIN]],CHROME)
	frame=Transform3D(Basis(Vector3.RIGHT,-1.615),Vector3(-26,511,-366))
	rounded(Vector3.ZERO,154,315,36,DARK,BASE,24)
	bezel(Vector3.ZERO,154,315,36,3,LIP)
	rounded(Vector3(0,0,36),106,106,53,LIP,CHROME,36)
	bezel(Vector3(0,0,36),96,96,48,5,SATIN)
	rounded(Vector3(0,0,37),91,91,45.5,BLACK)
	bezel(Vector3(0,0,38),50,50,25,2,Color("#d43336"))

# Same optics as the live side and rear cameras. The rounded bezel belongs
# to the cabin batch, so the mirror views never include their own hardware.
static func mirror_glass(mount: Node3D,view: SubViewport,rear: bool) -> void:
	var glass:=MeshInstance3D.new()
	glass.name="Glass"
	var quad:=QuadMesh.new()
	quad.size=Vector2(.239,.069) if rear else Vector2(.39,.21)
	glass.mesh=quad
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/mirror.gdshader")
	mat.set_shader_parameter("scene",view.get_texture())
	mat.set_shader_parameter("size_mm",quad.size*1000)
	mat.set_shader_parameter("radius",9. if rear else 49.)
	glass.material_override=mat
	mount.add_child(glass)
	glass.position.z=.0145 if rear else .055

func mirror_case(mount: Node3D,rear: bool) -> void:
	frame=mount.transform
	frame.origin*=1000
	if rear:
		rounded(Vector3(0,0,14),252,82,14,DARK,BASE,28)
		bezel(Vector3(0,0,15),251,81,15,1.5,LIP)
	else:
		rounded(Vector3(0,0,53),418,238,61,BLACK,BASE,60)
		bezel(Vector3(0,0,53),417,237,61,6,LIP)
		rounded(Vector3(0,0,54),401,221,54,SHADOW)
		rounded(Vector3(0,0,-6),410,233,60,HIDE,BASE,61)
	frame=Transform3D.IDENTITY
