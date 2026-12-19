extends RefCounted

const Route = preload("res://scripts/drive_route.gd")
const Art = preload("res://scripts/art.gd")
const INK := Color("#25343e")
const LINE := Color("#f6f2dc")
const YELLOW := Color("#ffba42")
const BLUE := Color("#27618d")
const BRICK := Color("#ae5049")
const MINT := Color("#74f2c4")
const STEEL := Color("#788083")
const GLASS := Color("#395a68")
const City = preload("res://scripts/dongtan_route.gd")
var city: City
var boom: Node3D
var speed_display: Label3D
var walkers: Array=[]
var route: Route
var world: Node3D
var groups := {}
var leaves := SphereMesh.new()
var windows := {}
var random := RandomNumberGenerator.new()
var surfaces := {}
var mount := Transform3D.IDENTITY

func build(node: Node3D, path: Route) -> void:
	world=node
	route=path
	city=path
	random.seed=2418
	leaves.radius=.5
	leaves.height=1
	leaves.radial_segments=8
	leaves.rings=4
	# Leave the depressed through road below the surface lane visible.
	for rect in [Rect2(-660,-1620,2070,2400),Rect2(1820,-1620,1620,2400),
			Rect2(1410,-1620,410,648),Rect2(1410,-797,410,1577),Rect2(1410,-972,410,175)]:
		var center: Vector2=rect.get_center()
		var y: float=-6.2 if rect.size.y==175 else -.38
		Art.box(world,Vector3(center.x,y,center.y),Vector3(rect.size.x,.4,rect.size.y),Color("#756f5d"))
	road()
	road_details()
	crossings()
	neighbourhood()
	exit_lane()
	entrance()
	station()
	markings()
	district()
	streetscape()
	pedestrians()
	flush()
	groups.clear()
	surfaces.clear()
	var overhead:=Node3D.new()
	world.add_child(overhead)
	world=overhead
	bridges()
	flush()
	for part in overhead.get_children():
		if part is VisualInstance3D: part.layers=4
	groups.clear()

# Build the fixtures directly into spatially local instance batches. A street
# several kilometres long should only render a few blocks from any one camera.
func block(p: Vector3, size: Vector3, color: Color, yaw:=0.0, round_shape:=false) -> void:
	var tr:=mount*Transform3D(Basis(Vector3.UP,yaw).scaled_local(size),p)
	var cell:=Vector3i(floori(tr.origin.x/84),int(round_shape),floori(tr.origin.z/84))
	if not groups.has(cell): groups[cell]=[]
	groups[cell].append([tr,color])

func flush() -> void:
	var material:=StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.vertex_color_is_srgb=true
	material.roughness=.86
	var roadside:=ShaderMaterial.new()
	roadside.shader=preload("res://shaders/roadside.gdshader")
	for key in groups:
		var batch:=MultiMeshInstance3D.new()
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=leaves if key.y else Art.box_mesh
		var data: Array=groups[key]
		mm.instance_count=data.size()
		for i in data.size():
			mm.set_instance_transform(i,data[i][0])
			mm.set_instance_color(i,data[i][1])
		batch.multimesh=mm
		batch.material_override=roadside if city else material
		batch.visibility_range_end=290
		world.add_child(batch)

func text(words: String, pos: Vector3, size: float, tint:=LINE, yaw:=0.0) -> void:
	var label:=Art.sign_text(world,words,mount*pos,size,tint)
	label.basis=mount.basis*Basis(Vector3.UP,yaw)
	label.visibility_range_end=115

func paint(s: float, x: float, w: float, d: float, color: Color, height:=.025) -> void:
	mount=route.frame(s)
	block(Vector3(x,height,0),Vector3(w,.012,d),color)

func strip(s: float, e: float, x1: float, x2: float, y: float, tint: Color) -> void:
	var cell:=Vector2i(int(s/155),int(y>=.14))
	if not surfaces.has(cell):
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		surfaces[cell]=st
	var surface: SurfaceTool=surfaces[cell]
	quad(surface,s,e,x1,x2,x1,x2,y,tint)

func quad(surface: SurfaceTool,s: float,e: float,x1: float,x2: float,x3: float,x4: float,y: float,tint: Color) -> void:
	var a:=route.spot(s,x1,y)
	var b:=route.spot(s,x2,y)
	var c:=route.spot(e,x4,y)
	var d:=route.spot(e,x3,y)
	surface.set_normal(Vector3.UP)
	surface.set_color(tint)
	for pair in [[a,Vector2(x1,s)],[d,Vector2(x3,e)],[c,Vector2(x4,e)],[a,Vector2(x1,s)],[c,Vector2(x4,e)],[b,Vector2(x2,s)]]:
		surface.set_uv(pair[1])
		surface.add_vertex(pair[0])

func road() -> void:
	var s:=-26.0
	while s<route.length+12:
		var junction:=absf(route.signed_distance(s))
		var e:=s+(1.0 if junction<21 else 2.0)
		var mid:=(s+e)*.5
		var l:=route.inner(mid)
		var r:=route.outer(mid)
		var center:=route.median(mid)
		var near:=mid-route.signed_distance(mid)
		var open:=junction<13.5 and not city.crossing_only(near)
		var split:=city.split_at(mid)
		var school: bool=(mid>714 and mid<755) or (mid>822 and mid<946) or (mid>1158 and mid<1402) or (mid>city.school-53 and mid<city.school+89)
		var pavement:=Color("#884d46") if school else Color("#575657")
		strip(s,e,l-.2,r+.2,0.0,pavement)
		var lane: SurfaceTool=surfaces[Vector2i(int(s/155),0)]
		if mid<city.school and mid>city.school-32:
			strip(s,e,center-7.22,center,-.027,Color("#555459"))
		if mid>26 and mid<59: strip(s,e,l,center,.005,Color("#944c40"))
		if split>0:
			var x1:=city.exit_offset(s,split)
			var x2:=city.exit_offset(e,split)
			quad(lane,s,e,1.8,x1+2.1,1.8,x2+2.1,-.012,pavement)
			quad(lane,s,e,x1+1.8,x1+1.95,x2+1.8,x2+1.95,.025,LINE)
			if x1>3.64:
				quad(lane,s,e,x1-1.82,x1-1.65,x2-1.82,x2-1.65,.024,LINE)
				strip(s,e,1.77,1.93,.024,LINE)
		if mid>city.bridge-31 and mid<route.marks[5]+65:
			strip(s,e,-.27,.27,.023,Color("#399dcc"))
		if mid>1021 and mid<1137:
			var offset: float=center+3.6*smoothstep(1050,1120,mid)
			strip(s,e,offset-.075,offset+.075,.021,Color("#399dcc"))
		if mid>1010 and mid<1393 or mid>3510 and mid<city.school-43:
			if int(mid)%18<4: strip(s,e,center+.28,r-.27,.004,Color("#874a42"))
		if (not open or city.has_wall(mid)) and mid<route.marks[6]:
			for side in [-1,1]:
				var edge:=r if side>0 else l
				if side<0 and city.service_road(mid): continue
				if side>0 and (split>0 or mid>4180 and mid<4211): continue
				var a:=route.spot(s,(route.outer(s) if side>0 else route.inner(s)),.078)
				var b:=route.spot(e,(route.outer(e) if side>0 else route.inner(e)),.078)
				strip(s,e,minf(edge,edge+side*4.5),maxf(edge,edge+side*4.5),.15,Color("#b5ada2"))
				mount=Transform3D(Basis.looking_at(a.direction_to(b)),(a+b)*.5)
				block(Vector3.ZERO,Vector3(.21,.18,a.distance_to(b)+.04),Color("#d4d0c8"))
				block(Vector3(-side*.33,-.061,0),Vector3(.144,.012,a.distance_to(b)+.02),YELLOW if mid<117 or mid>2850 else LINE)
				if s>144 and s<city.school and absf(route.signed_distance(s))>25 and not (s>2550 and s<2650 and side<0):
					block(Vector3(side*13,-2,0),Vector3(18,4,2.45),Color("#827763"))
			if not city.service_road(mid):
				for off in [-.12,.12]:
					strip(s,e,center+off-.058,center+off+.058,.015,YELLOW)
			if city.bus_lane(mid):
				strip(s,e,center-3.54,center+3.54,.006,Color("#944740"))
				for off in [-3.6,3.6]:
					strip(s,e,center+off-.09,center+off+.09,.018,Color("#4b99d8"))

		s=e
	finish_surface()
	for d in range(8,int(route.length),8):
		if absf(route.signed_distance(d))<17 or city.split_at(d)>0 and d>city.bridge-85: continue
		for j in range(-4,1):
			var x:=1.8+3.6*j
			if x>route.median(d)+(.45+3.6*int(city.bus_lane(d))) and x<route.outer(d)-.8:
				paint(d,x,.135,3.75,LINE)
		if not city.service_road(d):
			for j in range(1,route.lanes(d)):
				paint(d,route.median(d)-j*Route.LANE,.126,3.75,LINE)
	for d in range(0,int(route.length),3):
		if absf(route.signed_distance(d))<20 and absf(d-city.bridge)>50 and not city.has_wall(d): continue
		mount=route.frame(d)
		if d<route.marks[1] and d>route.marks[0]:
			bollard(-1.8)
			for edge in [route.inner(d)-.31,route.outer(d)+.31]: fence(edge,YELLOW,true)
		if city.bus_lane(d):
			for edge in [route.median(d)-3.6,route.median(d)+3.6]:
				if d>260 and d<569 or d>1088 and d<1405: bollard(edge)
				else: fence(edge,INK,false)
		if (d>145 and d<city.school) or d>route.length-108:
			if d<route.length-39 and city.split_at(d)<0 and not city.has_wall(d):
				fence(route.outer(d)+.38,YELLOW if d>712 and d<1000 else INK,false)
		if d>city.school and d<city.school+95: fence(route.outer(d)+.38,YELLOW,true)
		if city.center_rail(d) and absf(route.signed_distance(d))>14:
			if (d>city.school+173 and d<route.length-344) or (d>city.bridge+21 and d<city.school-48): bollard(route.median(d))
			else: fence(route.median(d),INK,false)
		if city.has_wall(d):
			block(Vector3(2.6,2.45,0),Vector3(.86,4.9,3.07),Color("#998f81"))
			for k in 6: block(Vector3(2.16,k*.8+.1,0),Vector3(.1,.06,3.06),Color("#696764"))
			for k in 6:
				block(Vector3(2.15,k*.8+.48,k%2*.84),Vector3(.09,.76,.051),Color("#726e68"))
			block(Vector3(2.65,4.94,0),Vector3(1.1,.18,3.08),Color("#b5b4a7"))

func bollard(x: float) -> void:
	block(Vector3(x,.38,0),Vector3(.11,.76,.12),Color("#eb662e"))
	for h in [.48,.65]: block(Vector3(x,h,0),Vector3(.125,.074,.135),LINE)

func fence(x: float,tint: Color,school: bool) -> void:
	for h in [.49,1.05]: block(Vector3(x,h,0),Vector3(.089,.068,3.06),tint)
	block(Vector3(x,.55,1.5),Vector3(.106,1.11,.106),tint)
	if school:
		for i in 6: block(Vector3(x,.59,i*.5-1.5),Vector3(.056,.93,.052),tint)
	else: block(Vector3(x,.85,1.5),Vector3(.117,.112,.117),LINE)

func surface_text(s: float,x: float,words: String,size:=.76) -> void:
	var mark:=Art.sign_text(world,words,route.spot(s,x,.055),size,LINE)
	mark.basis=route.frame(s).basis*Basis(Vector3.RIGHT,-PI/2).scaled_local(Vector3(1,2.68,1))
	mark.visibility_range_end=65
	mark.double_sided=false

func arrow(s: float,x: float,turn:=0) -> void:
	paint(s,x,.215,3.42,LINE,.037)
	if turn==0:
		for side in [-1,1]: block(Vector3(x+side*.31,.041,-1.43),Vector3(.215,.01,1.58),LINE,side*.52)
	else:
		block(Vector3(x+turn*.62,.042,-1.62),Vector3(1.45,.01,.23),LINE)
		for side in [-1,1]: block(Vector3(x+turn*1.02,.043,-1.62+side*.28),Vector3(1,.01,.19),LINE,turn*side*.54)

func speed_board(s: float,value: int) -> void:
	mount=route.frame(s)
	var x:=route.outer(s)+.61
	block(Vector3(x,2,0),Vector3(.12,4,.12),STEEL)
	block(Vector3(x,3.52,0),Vector3(1.44,1.87,.15),YELLOW)
	block(Vector3(x,3.76,.104),Vector3(1.18,1.18,.12),BRICK,0,true)
	block(Vector3(x,3.76,.163),Vector3(.99,.99,.12),LINE,0,true)
	text(str(value),Vector3(x,3.76,.24),.56,INK)
	text("속도 주의",Vector3(x,2.91,.111),.255,INK)

func markings() -> void:
	for s in [48,866,1200,1327,3668,3710]:
		surface_text(s,0,"30",1.35)
		surface_text(s+6,0,"보호구역",.68)
		surface_text(s+9,0,"어린이",.73)
		speed_board(s+16,30)
	for s in [210,594,1633,1740,2037,2221,2485]:
		var value:=60 if s<600 else 50
		for x in [0,-3.6]: surface_text(s,x,str(value),1.22)
		if s in [210,594,1740,2221]: speed_board(s+11,value)
	for s in [95,694,747,918,954]: arrow(s,0,1)
	for s in [288,564,1094,1240,1346,1504,1707,2016,2135,2392,2532,2573,2700,2894,3120,3442,3601,3697,3910,4037]:
		arrow(s,0)
		if route.median(s)<-4.9: arrow(s,-3.6)
		if route.outer(s)>4.7: arrow(s,3.6,1 if s==3601 else 0)
	for s in [2550,2570]:
		surface_text(s,-3.6,"지하차도",.65)
		surface_text(s,0,"병점고",.75)
	for s in [3343,3560,3583]: surface_text(s,0,"병점역",.72)
	for s in [78,1080,1256,1577,3100,3210,3781,3988]:
		mount=route.frame(s)
		for i in range(-4,5):
			block(Vector3(i*.351,.042,0),Vector3(.351,.018,2.06),LINE if i%2 else YELLOW,.25)
	for s in City.WORK:
		for k in 4:
			mount=route.frame(s-3.5-k*1.82)
			var x:=2.47+.34*k
			block(Vector3(x,.3,0),Vector3(.28,.61,.27),Color("#fa6119"))
			block(Vector3(x,.45,0),Vector3(.31,.14,.29),LINE)
			block(Vector3(x,.062,0),Vector3(.47,.1,.44),INK)


func finish_surface() -> void:
	for cell in surfaces:
		var mesh:=MeshInstance3D.new()
		mesh.mesh=surfaces[cell].commit()
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://shaders/pavement.gdshader")
		mat.set_shader_parameter("tint",Color.WHITE)
		mat.set_shader_parameter("vertex_tint",true)
		mat.set_shader_parameter("pavers",cell.y==1)
		mat.set_shader_parameter("road_coordinates",city!=null)
		mesh.material_override=mat
		world.add_child(mesh)

func zebra(s: float) -> void:
	var l:=route.inner(s)+.42
	while l<route.outer(s)-.28:
		var school:=s<25 or (s>750 and s<1010) or absf(s-city.school)<112
		paint(s,l,.48,3.6,Color("#ffce53") if school else LINE,.033)
		l+=.96

func crossings() -> void:
	for j in route.junctions:
		var turn:=route.marks.find(j)
		if city.crossing_only(j):
			zebra(j-16)
			var right:=route.outer(j-19)-.24
			paint(j-19,(right+route.median(j-19))*.5,right-route.median(j-19),.41,LINE,.038)
			continue
		var prior:=j-16
		var after:=j+16
		var axis:=route.frame(prior)
		axis.origin+=route.forward(prior)*17
		if turn<0: axis=route.frame(j)
		mount=axis
		# Extend the view down side roads at each decision point.
		var w:=7.6 if turn in [0,6] else 16.0
		if turn in [2,3]:
			block(Vector3(-4,-.068,-39),Vector3(20,.1,84),Color("#494c4e"))
			for n in 16: block(Vector3(-4,.009,-29-n*6),Vector3(.13,.01,3.4),LINE)
		if turn<=0 and absf(j-city.bridge)>60:
			block(Vector3(-7,-.072,0),Vector3(136,.1,w),Color("#494c4e"))
			for side in [-1,1]:
				if turn==0 and side<0: continue
				for n in 7: block(Vector3(side*(25+n*6),.008,0),Vector3(3.2,.01,.13),LINE)
		if turn in [1,2,3,6]:
			mount=route.frame(after)
			block(Vector3(route.median(after),-.065,27),Vector3(route.outer(after)-route.inner(after),.1,59),Color("#494c4e"))
		if turn!=4: junction_blocks(axis,turn)
		if turn==0:
			zebra(j-4.3)
			paint(route.stop_line(j),0,3.7,.37,LINE,.038)
		elif turn==6:
			zebra(j-10.8)
		else:
			zebra(j-10 if turn==1 else prior)
			var edge:=route.outer(prior)-.26
			var from:=route.median(prior)
			paint(j-13 if turn==1 else route.stop_line(j),(edge+from)*.5,edge-from,.39,LINE,.036)
			if turn in [2,3]: zebra(after)
	for j in [3892,4131,4254,4324,4358]: zebra(j)
	for j in [route.marks[0],route.marks[1],route.marks[2],route.marks[3],route.marks[6]]:
		for n in range(-10,11,3): paint(j+n,0,.14,1.34,LINE,.043)
	signboard(81,"동탄중앙로   →","Dongtanjungang-ro")
	signboard(275,"←   동탄문화센터","Dongtan Culture Center")
	signboard(703,"금곡초교사거리   →","서동탄역 방면")
	signboard(936,"←   10용사로   →","10yongsa-ro")
	signboard(1175,"일반승용차로   ↑","중앙 버스전용차로",4.9)
	signboard(2460,"↑ 수원 · 오산     ↑ 병점고등학교","지하차도                    구봉초등학교  ·  우측차로",9.3)
	signboard(2878,"↑ 병점역     병점중앙로 →","Byeongjeomjungang-ro",8.5)
	signboard(city.bridge-123,"↖ 병점역    고가 아래","Byeongjeom Station",6.5)
	signboard(city.school-74,"↑ 병점역       수원 →","Byeongjeom Station         Suwon",7.8)
	signboard(route.length-69,"← 병점역 주차장","P    Byeongjeom Station",5.8)

func signboard(s: float,title: String,sub: String,width:=7.4) -> void:
	mount=route.frame(s)
	var x:=route.outer(s)+.97
	var cx:=x-1.2-width*.5
	block(Vector3(x,3.54,0),Vector3(.17,7.08,.17),STEEL)
	block(Vector3(cx+.58,6.92,0),Vector3(width+1.51,.15,.18),STEEL)
	block(Vector3(cx,6.03,.06),Vector3(width,1.66,.17),LINE)
	block(Vector3(cx,6.03,.16),Vector3(width-.095,1.56,.085),Color("#174375"))
	text(title,Vector3(cx,6.24,.22),minf(.59,(width-.57)/title.length()))
	text(sub,Vector3(cx,5.62,.22),.295)

func tower(at: Vector3, width: float, depth: float, h: float, tint: Color) -> void:
	var size:=Vector3(width,h,depth)
	var body:=Art.box(world,mount*(at+Vector3.UP*h*.5),size,tint)
	body.basis=mount.basis.scaled_local(size)
	if not windows.has(tint):
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://shaders/apartments.gdshader")
		mat.set_shader_parameter("tint",tint)
		windows[tint]=mat
	body.material_override=windows[tint]
	block(at+Vector3.UP*h,Vector3(width+.4,.6,depth+.4),tint.darkened(.18))
	block(at+Vector3.UP*(h+1),Vector3(width*.47,2.8,depth*.55),tint)
	if h>22:
		for side in [-1,1]:
			block(at+Vector3(side*width*.49,h*.5,0),Vector3(1.5,h+1,depth*.2),tint.darkened(.28))
			block(at+Vector3(0,h*.5,side*depth*.49),Vector3(width*.32,h+.4,1.6),GLASS)

func shopfront(side: int, index: int) -> void:
	var tint: Color=[Color("#e2d1ba"),Color("#bbbfc0"),Color("#87817c"),Color("#bda590")][index%4]
	var color: Color=[BLUE,Color("#874639"),INK,Color("#347469"),Color("#ba7047")][index%5]
	var title: String=["한빛약국","김밥과 국수","동탄 커피","우리마트","정다운 치과","중앙 공인중개사","분식당","한길 안경","우리 세탁","새봄의원","동네서점"][index%11]
	mount=mount.translated_local(Vector3(side*12.5,0,0))
	mount.basis=mount.basis*Basis(Vector3.UP,-side*PI/2)
	tower(Vector3.ZERO,18,14,random.randf_range(9,18),tint)
	block(Vector3(0,2,7.08),Vector3(17.8,4,.22),GLASS)
	for col in range(-8,9,2): block(Vector3(col,2,7.25),Vector3(.14,4,.15),STEEL)
	block(Vector3(0,4.1,7.34),Vector3(18,1.5,.6),color)
	block(Vector3(0,3.36,7.72),Vector3(18,.14,1.3),LINE)
	text(title,Vector3(0,4.1,7.67),.84)

func tree_detail(x: float, h: float) -> void:
	block(Vector3(x,h*.45,0),Vector3(.29,h*.9,.26),Color("#665248"))
	for j in 6:
		var a:=j*2.4
		var pos:=Vector3(x+cos(a)*1.2,h+sin(j*3.6)*1.1,sin(a)*1.4)
		var tint:=Color("#577243").lightened(random.randf_range(0,.14)) if j%2 else Color("#3f653e")
		block(pos,Vector3(3.1,3.3,3.1),tint,a,true)

func junction_blocks(axis: Transform3D, turn: int) -> void:
	# Side streets have their own frontage, pavements and distant skyline.
	mount=axis
	if turn==0:
		block(Vector3(0,.06,-8.5),Vector3(117,.18,6.5),Color("#b4afa3"))
		for i in range(-7,9):
			mount=axis.translated_local(Vector3(i*7,0,-8))
			if i in [0,1]: continue
			tree_detail(0,random.randf_range(4.8,7.4))
			block(Vector3(0,.66,-1),Vector3(7.1,1.35,1.45),Color("#486138"))
			block(Vector3(0,.64,2.4),Vector3(.1,1.28,.1),YELLOW)
			for y in [.5,1.18]:
				block(Vector3(0,y,2.4),Vector3(7.02,.07,.08),YELLOW)
		mount=axis
		for i in [-1,0,1]:
			if i!=0: tower(Vector3(i*39-11,0,-84),29,19,62+i*9,Color("#cbcdcb"))
		return
	if turn==1:
		for k in [-1,0,1,2]:
			mount=axis.translated_local(Vector3(k*39-24,0,-52))
			tower(Vector3.ZERO,31,26,116-15*k,Color("#b6c1c8"))
			tower(Vector3(0,0,18),37,15,11,Color("#9a9c95"))
			for f in range(-16,19,7):
				block(Vector3(f,2,25.8),Vector3(6.6,4,.15),GLASS)
				tree_detail(f,5)
		mount=axis
		block(Vector3(0,.09,-26),Vector3(164,.19,6),Color("#bdb4a3"))
		for x in range(-49,80,9):
			mount=axis.translated_local(Vector3(x,0,-25))
			tree_detail(0,6.6)
		mount=axis.translated_local(Vector3(4,0,-12))
		block(Vector3(0,.21,0),Vector3(27,.33,2.3),Color("#b5b1ab"))
		block(Vector3(0,1.4,-.6),Vector3(10,2.5,.21),GLASS)
		block(Vector3(0,2.82,0),Vector3(10,.3,2.64),Color("#3d7375"))
		for x in [-4,0,4]: block(Vector3(x,1.42,0),Vector3(.15,2.84,.14),STEEL)
		return
	if turn<0 or turn==6: return
	for sign_x in [-1,1]:
		var edge: float=sign_x*11.0-4
		mount=axis
		block(Vector3(edge,.07,-74),Vector3(5,.16,85),Color("#acaba2"))
		for n in range(4,13):
			mount=axis.translated_local(Vector3(edge,0,-10*n))
			tree_detail(0,random.randf_range(4.7,7))
		for n in 3:
			mount=axis.translated_local(Vector3(edge,0,-46-24*n))
			if turn==3:
				shopfront(sign_x,3+n+turn)
			else:
				tower(Vector3(sign_x*27,0,0),22,21,53+n*8,Color("#d6d5ce"))
	mount=axis
	block(Vector3(-4,-.083,-93),Vector3(19,.1,74),Color("#4a4c4e"))
	for n in range(-2,3):
		tower(Vector3(34*n,0,-148-random.randf_range(0,22)),28,26,random.randf_range(27,75),Color("#bbc3c1"))
	if turn in [2,3]:
		for n in range(-3,4):
			mount=axis.translated_local(Vector3(n*9,0,-29))
			if abs(n)>=2: tree_detail(0,6.4)
func exit_lane() -> void:
	# Depressed main carriageway to the left of the surface lanes. The player
	# continues straight at the separate right slip road on Byeongjeomjungang-ro.
	for s in range(int(route.marks[4])-4,int(city.school)-26,4):
		mount=route.frame(s)
		var edge:=route.median(s)
		var oncoming:=7.2*smoothstep(city.bridge+29,city.bridge+62,s)
		if oncoming>0:
			block(Vector3(edge-oncoming*.5,-.066,0),Vector3(oncoming,.12,4.5),Color("#555459"))
			if oncoming>5: block(Vector3(edge-3.6,.018,0),Vector3(.14,.018,2.1),LINE)
		edge-=oncoming
		var fall: float=5.0*smoothstep(2648,2780,s)-5.0*smoothstep(2800,2925,s)
		var rise: float=4.9*smoothstep(3034,3200,s)-4.9*smoothstep(3200,3300,s)+5.8*smoothstep(3450,3600,s)
		var h:=rise-fall
		block(Vector3(edge-9,h-.22,0),Vector3(16,.34,4.64),Color("#4d5256"))
		for x in [-5,-12]: block(Vector3(edge+x,h-.03,0),Vector3(.14,.02,2.2),LINE)
		block(Vector3(edge-.58,h*.5,0),Vector3(.91,absf(h)+.72,4.27),Color("#96958e"))
		if fall>0.0:
			block(Vector3(edge+8,-.32,0),Vector3(16.4,.3,4.3),Color("#686e4b"))
			block(Vector3(edge-20,-.32,0),Vector3(6.5,.3,4.3),Color("#686e4b"))
			block(Vector3(edge-16.86,h*.5,0),Vector3(.92,absf(h)+.64,4.27),Color("#a09f95"))
		block(Vector3(edge-16.7,h+.37,0),Vector3(.28,1.0,4.14),STEEL)
		if rise>.8:
			block(Vector3(edge-1.08,rise+.73,0),Vector3(.16,1.4,4.14),Color("#718d7d"))
			block(Vector3(edge-1.01,rise+1.46,0),Vector3(.18,.12,4.14),LINE)
	for s in range(2640,2740,3):
		mount=route.frame(s)
		bollard(-5.28)
	for s in range(2536,2600,6):
		mount=route.frame(s)
		block(Vector3(5.6,1.53,0),Vector3(.22,3.06,6.1),Color("#375477"))
		for k in 5: block(Vector3(5.41,1.54,1.2*k-3),Vector3(.06,3.08,.075),STEEL)
	for s in [2460,2511]:
		mount=route.frame(s)
		block(Vector3(30,20,0),Vector3(1.45,40,1.35),Color("#a64f3b"))
		block(Vector3(21,39,0),Vector3(55,1.66,1.2),YELLOW)
		block(Vector3(12,32,0),Vector3(.1,14,.11),INK)
	for d in [280,2602,3157,3980]:
		mount=route.frame(d).translated_local(Vector3(route.outer(d)+2.4,0,0))
		for z in [-3,0,3]: block(Vector3(.95,1.44,z),Vector3(.14,2.88,.15),INK)
		block(Vector3(.95,1.72,0),Vector3(.09,1.8,5.91),GLASS)
		block(Vector3(0,2.92,0),Vector3(2.4,.22,6.5),INK)
		block(Vector3(.47,.57,0),Vector3(.64,.14,3.9),STEEL)
		block(Vector3(-1,1.72,3),Vector3(.38,3.44,.5),BLUE)
		text("BUS",Vector3(-1,3.11,3.26),.17)

func neighbourhood() -> void:
	var palette: Array[Color]=[Color("#d7d4ca"),Color("#ddd0b9"),Color("#bdc4ca"),Color("#c3bbb1"),Color("#e9e5d9")]
	for s in range(21,int(route.length)-44,12):
		if absf(route.signed_distance(s))<22: continue
		for side in [-1,1]:
			if side>0 and (city.split_at(s)>0 or city.has_wall(s) or absf(s-4193)<22): continue
			var edge:=route.outer(s) if side>0 else route.inner(s)
			mount=route.frame(s).translated_local(Vector3(edge,0,0))
			if s%36==9 and not (city.service_road(s) and side<0):
				block(Vector3(side*1.0,4.4,0),Vector3(.14,8.8,.15),STEEL)
				block(Vector3(-side*.37,8.66,0),Vector3(2.97,.11,.17),STEEL)
				block(Vector3(-side*1.7,8.57,0),Vector3(1.17,.19,.43),INK)
				block(Vector3(-side*1.7,8.46,0),Vector3(1.02,.05,.4),LINE)
			if s>3650 or side>0 and (absf(s-1895)<86 or s>2960 and s<3170): continue
			if (s%24==21 or s<920) and not (city.service_road(s) and side<0) and s<route.length-133:
				tree_detail(side*2.6,random.randf_range(4.5,6.5))
				block(Vector3(side*3.8,.51,0),Vector3(1,.88,8.6),Color("#496432"))
			if s<110 or s>route.length-138 or (s>city.bridge-134 and s<route.marks[5]+180 and side>0): continue
			if side<0 and city.service_road(s): continue
			if side>0 and absf(s-city.school-62)<64: continue
			if s%48==9 and absf(route.signed_distance(s))>44:
				var tall: bool=s<470 and side<0
				var h:=random.randf_range(82,135) if tall else random.randf_range(34,69)
				var urban:=s>route.marks[5]+180
				if urban and side<0: continue
				var setback:=random.randf_range(39,65) if urban else random.randf_range(30,56)
				tower(Vector3(side*setback,0,0),17,31,h,palette[random.randi()%5])
			if s%24==9 and absf(route.signed_distance(s))>32:
				if (s>880 and s<1280) or (s>1950 and s<2700 and side<0) or (s>3956 and side>0) or (s>400 and s<720 and side<0):
					shopfront(side,random.randi()%101)

	for s in [205,591]:
		mount=route.frame(s)
		var center:=route.median(s)
		block(Vector3(center,.16,0),Vector3(2.05,.32,17),Color("#b2ad9e"))
		canopy(Vector3(center,1.82,0),1.31,14.6,Color("#278288"))

func entrance() -> void:
	mount=route.frame(10)
	var stone:=Color("#957264")
	for x in [-5.7,3.1]:
		block(Vector3(x,2.36,0),Vector3(1.2,4.72,1.56),stone)
		block(Vector3(x,.39,0),Vector3(1.36,.78,1.72),INK)
		for k in 4: block(Vector3(x,1.14+k*.88,0),Vector3(1.22,.038,1.58),Color("#836c5e"))
	for k in range(-5,6):
		var y:=5.82-.017*k*k
		block(Vector3(k-1.3,y,0),Vector3(1.05,.28,1.92),Color("#53473f"))
		block(Vector3(k-1.3,4.64,0),Vector3(.054,1.6,1.78),Color("#996f5a"))
	block(Vector3(-1.3,5.05,0),Vector3(10.5,1.26,1.7),stone)

	for side in [-1,1]:
		block(Vector3(-1.3,5.1,.87*side),Vector3(5.45,.88,.12),INK)
		text("어울림",Vector3(-1.3,5.1,.94*side),.62,LINE,PI if side<0 else 0.0)
	for i in range(-1,3):
		mount=route.frame(10)
		tower(Vector3(23+i*31,0,28+abs(i)*12),21,25,62+i*8,Color("#d7d3c6"))
	mount=route.frame(9).translated_local(Vector3(-3.45,0,6))
	shopfront(-1,3)
	mount=route.frame(9)
	for j in 7:
		mount=route.frame(9).translated_local(Vector3(0,0,j*5))
		tree_detail(5.8,5.6)
	for s in [58,92]:
		mount=route.frame(s)
		block(Vector3(3.21,2.82,0),Vector3(.144,5.64,.154),YELLOW)
		block(Vector3(-1.67,5.53,0),Vector3(9.7,.14,.14),YELLOW)
		block(Vector3(-1.67,4.89,0),Vector3(1.26,1.26,.16),BRICK,0,true)
		block(Vector3(-1.67,4.89,.1),Vector3(1.09,1.09,.14),LINE,0,true)
		text("30",Vector3(-1.67,4.89,.19),.65,INK)
	mount=route.frame(46).translated_local(Vector3(-4,0,0))
	shopfront(-1,2)
	mount=route.frame(80)
	tower(Vector3(-24,0,0),24,27,69,Color("#deded8"))
	for s in [37,54,72]:
		mount=route.frame(s)
		tree_detail(10,5.3)
		tree_detail(15,6.7)

func span(a: Vector3,b: Vector3,w: float,h: float,tint: Color) -> void:
	var parent:=mount
	mount=parent*Transform3D(Basis.looking_at(a.direction_to(b)),(a+b)*.5)
	block(Vector3.ZERO,Vector3(w,h,a.distance_to(b)+.015),tint)
	mount=parent

func canopy(center: Vector3,radius: float,length: float,paint_color: Color) -> void:
	for k in 12:
		var a:=PI*k/12.0
		var b:=PI*(k+1)/12.0
		var p:=center+Vector3(cos(a),sin(a),0)*radius
		var q:=center+Vector3(cos(b),sin(b),0)*radius
		span(p,q,length,.09,paint_color)
		for z in [-length*.5,0,length*.5]:
			span(p+Vector3(0,0,z),q+Vector3(0,0,z),.115,.15,STEEL)
	for x in [-radius,radius]:
		for z in [-length*.5,0,length*.5]:
			block(Vector3(center.x+x,center.y*.5,center.z+z),Vector3(.17,center.y,.17),STEEL)

func bridges() -> void:
	mount=route.frame(City.WALKWAY)
	block(Vector3(-10,6.26,0),Vector3(45,1,4.3),Color("#afa798"))
	for side in [-1,1]:
		for x in range(-32,13,2):
			block(Vector3(x,7.76,2.08*side),Vector3(.115,2.4,.14),STEEL)
			block(Vector3(x+1,7.43,2*side),Vector3(1.93,1.27,.072),Color("#849ba7"))
		for y in [7.1,8.21,9.0]: block(Vector3(-10,y,side*2.11),Vector3(45,.12,.15),LINE)
	block(Vector3(-10,9.01,0),Vector3(45,.26,4.67),Color("#277ba4"))
	for x in [-28,7]:
		block(Vector3(x,3.01,0),Vector3(1.46,6,2.48),STEEL)
		span(Vector3(x,6.36,1),Vector3(x,.31,18),2.65,.57,Color("#a2a6a6"))
	mount=route.frame(city.bridge)
	var origin:=mount
	mount.basis=mount.basis*Basis(Vector3.UP,-.34)
	for z in [-6,8]:
		block(Vector3(-6,6.79,z),Vector3(75,.59,11),Color("#aeaca2"))
		for k in range(-4,5,2):
			block(Vector3(-6,5.88,z+k),Vector3(75,1.47,.54),Color("#617a3d"))
			block(Vector3(-6,5.18,z+k),Vector3(75,.18,1.07),Color("#495839"))
		for x in [-26,-9,9,23]:
			block(Vector3(x,2.65,z),Vector3(1.59,5.3,8),Color("#8a8b84"))
		for side in [-1,1]:
			for x in range(-40,31,3):
				block(Vector3(x,7.86,z+side*5.26),Vector3(.09,1.55,.11),INK)
			for y in [7.46,8.55]: block(Vector3(-6,y,z+side*5.26),Vector3(75,.1,.15),STEEL)
	block(Vector3(-1,5.93,12.36),Vector3(6.4,1.14,.089),BLUE)
	text("←   병점역 방면   ↗",Vector3(-1,5.96,12.42),.53)
	mount=origin.translated_local(Vector3(0,0,20))
	block(Vector3(-6,7.52,0),Vector3(48,.63,3.21),STEEL)
	for x in [-14,6]: block(Vector3(x,3.62,0),Vector3(.82,7.24,1.52),STEEL)
	for k in range(-27,19,2):
		block(Vector3(k,8.95,1.5),Vector3(.11,2.52,.13),INK)
		block(Vector3(k+1,8.56,1.48),Vector3(1.98,1.37,.1),Color("#9a8774"))
	block(Vector3(-6,10.19,0),Vector3(48,.16,3.55),Color("#6f8585"))

func roadside_vehicle(pos: Vector3,yaw: float,tint: Color,bus:=false) -> void:
	var parent:=mount
	mount=mount*Transform3D(Basis(Vector3.UP,yaw),pos)
	var width:=2.43 if bus else 1.8
	var length:=10.1 if bus else 4.18
	var height:=1.64 if bus else .69
	block(Vector3(0,.029,0),Vector3(width+.17,.033,length+.07),Color("#303435"))
	block(Vector3(0,.27+height*.5,0),Vector3(width,height,length),tint)
	var glass_h:=1.05 if bus else .58
	var roof:=.26+height+glass_h
	var cabin:=length-.21 if bus else 2.36
	block(Vector3(0,roof-glass_h*.5,0),Vector3(width-.16,glass_h,cabin),INK)
	block(Vector3(0,roof,0),Vector3(width-.15,.12,cabin-.14),tint)
	for side in [-1,1]:
		for z in [-length*.32,length*.32]:
			block(Vector3((width-.14)*side*.5,.37,z),Vector3(.26,.67,.71),INK,0,true)
			block(Vector3((width+.044)*side*.5,.37,z),Vector3(.16,.38,.38),STEEL,0,true)
		for z in range(-4,5,2) if bus else [-1,1]:
			block(Vector3((width-.14)*side*.5,roof-glass_h*.5,z),Vector3(.072,glass_h,.105),tint)
		for z in [-1,1]: block(Vector3(side*width*.34,.74,z*length*.5),Vector3(.39,.18,.074),BRICK if z>0 else LINE)
	if bus:
		block(Vector3(0,1.37,0),Vector3(width+.031,.41,length+.035),LINE)
		block(Vector3(0,2.67,length*.5),Vector3(1.54,.47,.15),INK)
		text("동탄",Vector3(0,2.67,length*.5+.09),.29,YELLOW)
	mount=parent

func district() -> void:
	for s in [195,592,1513]:
		mount=route.frame(s)
		roadside_vehicle(Vector3(route.median(s)+2.36,0,0),0,Color("#208f91"),true)
	for s in [1572,1585,2324]:
		mount=route.frame(s)
		roadside_vehicle(Vector3(route.outer(s)+5.9,0,0),0,Color("#e2af39"),true)
	# Carry the overhead wires across the side street, with poles on the kerb.
	var poles:=range(3668,4350,31)
	poles[poles.find(4195)]=4210
	for i in poles.size()-1:
		var s: int=poles[i]
		var next: int=poles[i+1]
		mount=route.frame(s)
		var pole:=Vector3(route.outer(s)+1.2,8.28,0)
		block(Vector3(pole.x,4.14,0),Vector3(.26,8.28,.26),Color("#887f70"))
		block(pole,Vector3(2.2,.12,.17),STEEL)
		var other:=mount.affine_inverse()*route.spot(next,route.outer(next)+1.2,8.28)
		for offset in [-.9,.0,.9]:
			var a:=pole+Vector3(offset,0,0)
			var b:=other+Vector3(offset,0,0)
			var c:=(a+b)*.5-Vector3.UP*.48
			span(a,c,.032,.032,INK)
			span(c,b,.032,.032,INK)
	mount=route.frame(city.school+62)
	block(Vector3(29,8,0),Vector3(27,16,83),Color("#a87047"))
	for level in 4:
		for i in range(-38,39,4):
			block(Vector3(15.44,2.6+level*3.65,i),Vector3(.12,2.2,3.04),GLASS)
	for k in range(-10,11):
		block(Vector3(10,1.35,k*4),Vector3(.17,2.7,4.01),Color("#83c4d4") if k%2 else Color("#67aebf"))
	mount=route.frame(3917)
	block(Vector3(23,6,0),Vector3(21,12,48),Color("#dad5cc"))
	for h in [3,6.6,10.2]:
		block(Vector3(12.43,h,0),Vector3(.18,1.65,45),INK)
	block(Vector3(12,7,21),Vector3(1,8,6),BLUE)
	text("P",Vector3(12,7,24.1),3.36,LINE)
	for k in 6:
		roadside_vehicle(Vector3(9,.05,15-k*4),1.29,[LINE,STEEL,INK][k%3])

func station() -> void:
	var turn:=route.marks[6]
	# Station forecourt on the left, shop frontage to the right. Keep the
	# opposing lane and the opening between the pedestrian rails unobstructed.
	mount=route.frame(turn-1)
	block(Vector3(0,-.045,-35),Vector3(10,.073,75),Color("#515456"))
	mount=route.frame(route.length)
	block(Vector3(0,-.049,-4),Vector3(79,.093,31),Color("#636566"))
	for side in [-1,1]:
		for k in 7:
			var x: float=side*(5.2+k*2.92)
			roadside_vehicle(Vector3(x,0,-1.62),PI if k%2 else 0,[LINE,STEEL,INK,LINE,GLASS][k%5])
			block(Vector3(x-1.42,.036,-1.62),Vector3(.1,.02,6.21),LINE)
		for x in [1.94,2.67]:
			block(Vector3(x*side,.39,10.5),Vector3(.12,.83,.12),Color("#f45a34"))
			block(Vector3(x*side,.68,10.5),Vector3(.135,.1,.135),LINE)
	for k in 10:
		roadside_vehicle(Vector3(k*3.04-14,0,-11.6),PI,[STEEL,LINE,INK][k%3])
	for z in [-23,-27]:
		for x in range(-48,50,12):
			block(Vector3(x,4,z),Vector3(.18,8,.17),INK)
			block(Vector3(x,7.92,z),Vector3(12.1,.1,.1),STEEL)
		for dx in [-.8,.8]: block(Vector3(0,.12,z+dx),Vector3(103,.2,.16),STEEL)
	block(Vector3(0,3.78,-21),Vector3(96,.54,4.3),Color("#427785"))
	var stone:=Color("#c3b8a0")
	block(Vector3(-19,6,-15),Vector3(22,12,14),stone)
	block(Vector3(-19,6,-7.8),Vector3(21,8,.3),GLASS)
	for x in range(-29,-8,2): block(Vector3(x,6,-7.52),Vector3(.18,8,.22),LINE)
	block(Vector3(-19,5,-6),Vector3(23,.42,4.4),BLUE)
	block(Vector3(-19,10,-7.45),Vector3(12,2.8,.29),LINE)
	text("병점역",Vector3(-19,10.4,-7.26),1.32,BLUE)
	text("Byeongjeom Station",Vector3(-19,9.34,-7.26),.55,BLUE)
	canopy(Vector3(-5.3,3.2,10.5),2.9,9.0,Color("#267893"))
	for x in [-2.48,2.48]:
		block(Vector3(x,.85,10.65),Vector3(.54,1.7,.72),LINE)
		block(Vector3(x,.95,11.03),Vector3(.44,1.1,.08),INK)
		block(Vector3(x,1.09,11.09),Vector3(.32,.084,.04),MINT)
	block(Vector3(2.66,1.96,10.25),Vector3(.122,3.94,.16),INK)
	block(Vector3(2.66,3.35,10.25),Vector3(2.15,1.28,.17),BLUE)
	text("병점역\n주차장",Vector3(2.66,3.36,10.35),.42)
	boom=Node3D.new()
	world.add_child(boom)
	boom.transform=mount.translated_local(Vector3(2.2,1.14,10.31))
	var hinge:=Node3D.new()
	boom.add_child(hinge)
	boom=hinge
	Art.box(boom,Vector3(-2.19,0,0),Vector3(4.4,.15,.14),LINE)
	for i in 5: Art.box(boom,Vector3(-.43-i*.9,0,0),Vector3(.4,.16,.155),BRICK)
	for x in [-2.34,2.34]: block(Vector3(x,.029,1),Vector3(.16,.035,11.8),MINT)
	for z in [-4.9,6.9]: block(Vector3(0,.029,z),Vector3(4.8,.035,.18),MINT)
	block(Vector3(0,.013,1),Vector3(4.58,.016,11.6),Color("#38796d"))
	block(Vector3(0,1.25,-5.4),Vector3(2.56,.95,.14),INK)
	for x in [-.89,.89]: block(Vector3(x,.55,-5.4),Vector3(.082,1.1,.1),STEEL)
	text("정차",Vector3(0,1.25,-5.3),.54,MINT)

func pedestrians() -> void:
	for s in [15,38,252,543,1191,1538,2884,3716,3982,4190,4246,4278,4304,4312,4335,4353,4366,4375]:
		for i in 2:
			var person:=Node3D.new()
			world.add_child(person)
			var height:=random.randf_range(.87,1.06)
			var coat: Color=[INK,Color("#a74c44"),Color("#4c5553"),Color("#968673"),Color("#3d525e")][random.randi()%5]
			var skin:=Color("#c19370")
			Art.oval(person,Vector3(0,1.56,0),Vector3(.255,.33,.28),skin)
			Art.oval(person,Vector3(0,1.666,.014),Vector3(.27,.19,.29),INK)
			Art.oval(person,Vector3(0,1.116,0),Vector3(.45,.76,.32),coat)
			var limbs: Array[Node3D]=[]
			for x in [-1,1]:
				var leg:=Node3D.new()
				person.add_child(leg)
				leg.position=Vector3(.109*x,.84,0)
				Art.box(leg,Vector3(0,-.398,0),Vector3(.145,.766,.163),INK)
				Art.box(leg,Vector3(0,-.78,-.044),Vector3(.148,.107,.25),Color("#47454a"))
				limbs.append(leg)
				Art.oval(person,Vector3(x*.23,1.066,0),Vector3(.118,.56,.138),coat)
			for part in person.get_children():
				if part is VisualInstance3D: part.visibility_range_end=70
			walkers.append([person,limbs,s,i,height])

func animate(t: float,s: float) -> void:
	for info in walkers:
		var p: Node3D=info[0]
		var d: float=info[2]
		p.visible=absf(d-s)<80
		if not p.visible: continue
		var i: int=info[3]
		var time:=t+i*.87+d*.31
		var along:=d+sin(time*.21)*5.1
		var x:=route.outer(along)+1.42+i*.68
		var height:=.16
		var yaw:=0.0 if cos(time*.21)>0 else PI
		if d==15:
			along=11.2
			x=.5+t*1.33+i*.65
			height=.05
			yaw=-PI*.5
			p.visible=t<3.7
		elif d==4375:
			along=route.marks[6]-10.8
			x=-6+12*clampf((fposmod(t,25)-i*.9)/9,0,1)
			height=.02
			yaw=-PI*.5
		p.transform=route.frame(along).translated_local(Vector3(x,height,0)).rotated_local(Vector3.UP,yaw).scaled_local(Vector3.ONE*info[4])
		var stride:=sin(time*5.7)*.39 if d!=4375 or x<6 and x> -6 else 0.0
		info[1][0].rotation.x=stride
		info[1][1].rotation.x=-stride

func streetscape() -> void:
	# Outer rows close the sight lines between buildings at junctions.
	# Keep their footprint beyond the elevated road and side streets.
	for s in range(175,4380,66):
		for side in [-1,1]:
			mount=route.frame(s)
			var rail: bool=s>4040 and side<0
			if rail: continue
			var surface: bool=s>2510 and s<3860
			if surface or absf(route.signed_distance(s))<53 or s>4050:
				var x: float=side*(76+random.randi_range(0,21))
				var h:=random.randf_range(35,64) if s<3500 else random.randf_range(11,30)
				tower(Vector3(x,-3,0),24,27,h,Color("#b8bec1") if s%4==1 else Color("#d5d1c7"))
	for s in range(2558,3620,12):
		mount=route.frame(s)
		var x:=-29.0 if s<3000 else -25.0
		tree_detail(x,random.randf_range(5,10))
		block(Vector3(x,-.36,0),Vector3(6,3.6,12.25),Color("#687052"))
		if s%24==14:
			block(Vector3(x+3,4.55,0),Vector3(.16,9.1,.17),STEEL)
			block(Vector3(x+4.37,9,0),Vector3(2.9,.14,.18),STEEL)
			block(Vector3(x+5.8,8.92,0),Vector3(.96,.21,.48),INK)
		if (s<2875 or s>city.bridge+105) and absf(s-city.school)>22:
			tree_detail(11,random.randf_range(4,7))
			block(Vector3(15,.08,0),Vector3(7,2.58,12.2),Color("#736a4e"))
	for s in range(164,734,12):
		if absf(route.signed_distance(s))<26: continue
		mount=route.frame(s)
		var edge:=route.outer(s)
		block(Vector3(edge+10,.5,0),Vector3(8,3.8,13),Color("#625a46"))
		block(Vector3(edge+6.07,.62,0),Vector3(.22,1.87,12.56),Color("#867f73"))
		for k in 2: tree_detail(edge+6.5+k*4,random.randf_range(6.3,10.1))
	# Shopfronts at the exit and a fenced railway yard along the station.
	for s in range(4115,4320,6):
		mount=route.frame(s)
		block(Vector3(-8.15,1.1,0),Vector3(.15,2.2,.15),Color("#606e67"))
		for y in [.29,.71,1.13,1.55,2.02]: block(Vector3(-8.15,y,0),Vector3(.05,.057,6.11),STEEL)
		for x in [-15,-16.44,-21,-22.44]:
			block(Vector3(x,.18,0),Vector3(.122,.17,6.25),STEEL)
		for i in 5: block(Vector3(-18.6,.055,i*1.2-2.4),Vector3(9.5,.125,.25),Color("#715946"))
		if s%30==5:
			block(Vector3(-10.5,4.38,0),Vector3(.24,8.76,.24),INK)
			block(Vector3(-18.8,8.63,0),Vector3(16.7,.17,.17),INK)
		for x in [-15.7,-21.7]:
			block(Vector3(x,7.75,0),Vector3(.046,.054,6.23),INK)
	for s in [762,964,1141,1369,1748,2450,3622,3712]:
		mount=route.frame(s)
		var x:=route.outer(s)+.97
		block(Vector3(x,3.21,0),Vector3(.18,6.42,.18),YELLOW)
		block(Vector3(x-2,6.32,0),Vector3(4.1,.16,.16),YELLOW)
		block(Vector3(x-3.76,6.02,0),Vector3(.61,.47,.82),Color("#d7c591"))
		block(Vector3(x-3.76,6.02,.44),Vector3(.32,.29,.094),INK)
	for s in [748,875,1210,1370,3678]:
		mount=route.frame(s)
		var x:=route.outer(s)+.44
		block(Vector3(x,1.92,0),Vector3(.128,3.84,.128),STEEL)
		block(Vector3(x,3.25,0),Vector3(2.42,.83,.13),YELLOW)
		text("어린이 보호구역",Vector3(x,3.26,.078),.29,INK)


func show_speed(s: float,v: float) -> void:
	if not speed_display or absf(s-722)>92: return
	var speed:=absi(roundi(v*3.6))
	speed_display.text=str(speed)
	speed_display.modulate=Color("#ff572b") if speed>30 else Color("#fbe833")


func road_details() -> void:
	# The diverging lanes have a painted taper, then a protected nose.
	for j in [city.fork,city.bridge-20]:
		for k in range(-22,-11,2):
			var s: float=j+k
			var w:=city.exit_offset(s,j)-3.7
			mount=route.frame(s)
			span(Vector3(1.87,.05,0),Vector3(1.87+w,.05,-w*.5),.35,.012,LINE)
		mount=route.frame(j-12)
		block(Vector3(3.75,.45,0),Vector3(3.28,.89,2.8),Color("#e9b546"))
		for k in 7:
			var x:=2.33+.46*k
			span(Vector3(x,.08,1.42),Vector3(x+.35,.88,1.42),.19,.045,INK)
		for k in range(0,24,2):
			mount=route.frame(j-12+k)
			block(Vector3(3.3,.18,0),Vector3(2.48,.36,2.08),Color("#b4afa5"))
			block(Vector3(2.18,.63,0),Vector3(.11,1.26,.12),STEEL)
			for h in [.6,1.1]: block(Vector3(2.16,h,0),Vector3(.11,.17,2.07),STEEL)
		mount=route.frame(j-13)
		block(Vector3(3.33,1.47,0),Vector3(.11,2.94,.13),STEEL)
		block(Vector3(3.33,2.52,.08),Vector3(1.08,1.08,.16),BLUE,0,true)
		text("↙",Vector3(3.33,2.52,.185),.79)
		arrow(j-32,0)
		arrow(j-32,3.32,1)
		for k in range(-14,12,2):
			var x:=city.exit_offset(j+k,j)
			mount=route.frame(j+k)
			block(Vector3(x+2.16,.12,0),Vector3(.25,.24,2.8),Color("#c5bbae"),-.69)
	for d in [city.bridge+2,city.bridge+23]:
		arrow(d,-3.6,-1)
		arrow(d,0,1)
	# Lane splits beside the exclusive bus road, chevrons around the first bend.
	for d in [1143,1714]:
		mount=route.frame(d)
		var x:=route.median(d)+3.56
		block(Vector3(x,2.58,0),Vector3(.13,5.16,.13),STEEL)
		block(Vector3(x,5,0),Vector3(7.03,.12,.14),STEEL)
		for k in [-1,1]:
			block(Vector3(x+k*2,4.38,.09),Vector3(3.73,1.34,.17),BLUE)
			text("전용  ↑" if k<0 else "↑  일반승용차로",Vector3(x+k*2,4.39,.19),.414)
		for i in 6:
			mount=route.frame(d-i*1.57)
			bollard(x)
	for d in range(1028,1140,14):
		mount=route.frame(d)
		block(Vector3(2.87,1.47,0),Vector3(.12,2.95,.12),INK)
		block(Vector3(2.87,2.47,0),Vector3(.85,1.24,.13),YELLOW)
		for side in [-1,1]:
			span(Vector3(2.58,2.47,.085),Vector3(3.11,2.47+.5*side,.085),.04,.21,INK)
	for d in [32,85,147,302,504,740,941,1190,1520,1738,1851,2863,3190,3596,3828,4273]:
		mount=route.frame(d)
		for side in [-1,1]:
			for heading in [-1,1]:
				span(Vector3(0,.045,1.72*heading),Vector3(.78*side,.045,0),.17,.014,LINE)
	for d in [151,535,752]:
		for k in 8:
			mount=route.frame(d-k*2)
			span(Vector3(1.43,.04,0),Vector3(1.77,.04,1),.126,.012,LINE)
			span(Vector3(1.77,.04,1),Vector3(1.43,.04,2),.126,.012,LINE)
	for d in range(183,4350,43):
		if absf(route.signed_distance(d))<22 or city.split_at(d)>0: continue
		mount=route.frame(d)
		var x:=route.outer(d)-.67
		block(Vector3(x,.025,0),Vector3(.43,.018,.71),INK)
		for k in 7: block(Vector3(x,.037,.1*k-.3),Vector3(.397,.012,.042),STEEL)
		if d%2:
			for r in [.76,.665,.608]:
				block(Vector3(-1.2,.018+r*-.009,3),Vector3(r,.036,r),STEEL if r==.665 else Color("#343537"),0,true)
	mount=route.frame(722)
	block(Vector3(3.25,2,0),Vector3(.129,4,.14),YELLOW)
	block(Vector3(3.25,3.75,0),Vector3(1.78,2.08,.22),YELLOW)
	block(Vector3(3.25,3.75,.13),Vector3(1.62,1.92,.1),Color("#16191a"))
	text("당신의 속도",Vector3(3.25,4.39,.201),.246,YELLOW)
	text("km/h",Vector3(3.25,3.09,.201),.251,LINE)
	speed_display=Art.sign_text(world,"0",mount*Vector3(3.25,3.75,.204),.84,YELLOW)
	speed_display.basis=mount.basis
	speed_display.visibility_range_end=90
