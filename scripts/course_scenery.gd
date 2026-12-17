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
	random.seed=2418
	leaves.radius=.5
	leaves.height=1
	leaves.radial_segments=8
	leaves.rings=4
	Art.box(world,Vector3(1390,-.38,-420),Vector3(4100,.4,2400),Color("#83926a"))
	road()
	crossings()
	neighbourhood()
	exit_lane()
	entrance()
	station()
	flush()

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
		batch.material_override=material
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
	var cell:=Vector2i(int(s/155),int(y>0))
	if not surfaces.has(cell):
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		surfaces[cell]=st
	var surface: SurfaceTool=surfaces[cell]
	var a:=route.spot(s,x1,y)
	var b:=route.spot(s,x2,y)
	var c:=route.spot(e,x2,y)
	var d:=route.spot(e,x1,y)
	surface.set_normal(Vector3.UP)
	surface.set_color(tint)
	for v in [a,d,c,a,c,b]: surface.add_vertex(v)

func road() -> void:
	var s:=-25.0
	while s<route.length+10:
		var junction:=absf(route.signed_distance(s))
		var e:=s+(1.0 if junction<20 else 4.0)
		var mid:=(s+e)*.5
		var l:=route.inner(mid)
		var r:=route.outer(mid)
		var center:=route.median(mid)
		var open:=junction<13.5
		var school:=mid>route.marks[0]+10 and mid<route.marks[1]-10
		strip(s,e,l,r,0.0,Color("#9d4942") if school else Color("#484b4f"))
		if open and (absf(mid-route.marks[2])<15 or absf(mid-route.marks[3])<15):
			strip(s,e,r,r+3.6,.15,Color("#ada89c"))
			mount=route.frame(mid)
			block(Vector3(r,.08,0),Vector3(.23,.18,1.04),Color("#c9c6b6"))
		if not open:
			for side in [-1,1]:
				var edge:=r if side>0 else l
				strip(s,e,minf(edge,edge+side*4),maxf(edge,edge+side*4),.15,Color("#ada89c"))
				var a:=route.spot(s,edge,.078)
				var b:=route.spot(e,edge,.078)
				mount=Transform3D(Basis.looking_at(a.direction_to(b)),(a+b)*.5)
				block(Vector3.ZERO,Vector3(.2,.18,a.distance_to(b)+.04),Color("#c9c6b6"))
				var line: float=edge-side*.32
				strip(s,e,line-.067,line+.067,.014,LINE)
			for off in [-.12,.12]:
				strip(s,e,center+off-.058,center+off+.058,.015,YELLOW)
			if mid>route.marks[1] and mid<route.marks[2]:
				strip(s,e,center-3.54,center+3.54,.006,Color("#8d4844"))
				for off in [-3.6,3.6]:
					strip(s,e,center+off-.09,center+off+.09,.018,Color("#4b99d8"))
			if mid>route.marks[5] and mid<route.marks[6]:
				mount=route.frame(mid)
				block(Vector3(center,.46,0),Vector3(.096,.10,e-s+.06),STEEL)
				block(Vector3(center,.43,0),Vector3(.14,.86,.14),INK)
		s=e
	finish_surface()
	for d in range(8,int(route.length),8):
		if absf(route.signed_distance(d))<17: continue
		for j in range(1,route.lanes(d)):
			paint(d,1.8-j*Route.LANE,.126,3.75,LINE)
			paint(d,route.inner(d)+.35+j*Route.LANE,.126,3.75,LINE)
	for d in range(0,int(route.length),3):
		if absf(route.signed_distance(d))<21: continue
		mount=route.frame(d)
		if d<route.marks[1] and d>route.marks[0]:
			block(Vector3(-1.8,.36,0),Vector3(.1,.72,.1),Color("#e96a39"))
			for edge in [route.inner(d)-.31,route.outer(d)+.31]:
				for h in [.46,1.1]: block(Vector3(edge,h,0),Vector3(.09,.085,3.04),YELLOW)
				for post in 5: block(Vector3(edge,.65,post*.6-1.5),Vector3(.065,1,.07),YELLOW)
		if d>route.marks[1] and d<route.marks[2]:
			for edge in [-12.65,-5.35]:
				block(Vector3(edge,.67,0),Vector3(.09,.12,3.05),INK)
				block(Vector3(edge,.36,0),Vector3(.09,.82,.11),INK)
		if d>route.marks[5]-55 and d<route.marks[5]+130:
			block(Vector3(2.55,2.0,0),Vector3(.8,4,3.04),Color("#89867f"))
			for k in 5: block(Vector3(2.10,k*.8+.1,0),Vector3(.1,.06,3.06),Color("#676866"))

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
		mesh.material_override=mat
		world.add_child(mesh)

func zebra(s: float) -> void:
	var l:=route.inner(s)+.42
	while l<route.outer(s)-.28:
		paint(s,l,.48,3.6,LINE,.033)
		l+=.96

func crossings() -> void:
	for j in route.junctions:
		var turn:=route.marks.find(j)
		var prior:=j-16
		var after:=j+16
		var axis:=route.frame(prior)
		axis.origin+=route.forward(prior)*17
		mount=axis
		# Extend the view down side roads at each decision point.
		var w:=7.6 if turn in [0,6] else 16.0
		if turn in [2,3,6]:
			block(Vector3(-4,-.068,-39),Vector3(20,.1,84),Color("#494c4e"))
			for n in 16: block(Vector3(-4,.009,-29-n*6),Vector3(.13,.01,3.4),LINE)
		if turn<=0:
			block(Vector3(-7,-.072,0),Vector3(136,.1,w),Color("#494c4e"))
			for side in [-1,1]:
				if turn==0 and side<0: continue
				for n in 7: block(Vector3(side*(25+n*6),.008,0),Vector3(3.2,.01,.13),LINE)
		if turn in [1,2,3,6]:
			mount=route.frame(after)
			block(Vector3(route.median(after),-.065,27),Vector3(route.outer(after)-route.inner(after),.1,59),Color("#494c4e"))
		junction_blocks(axis,turn)
		if turn==0:
			zebra(j-6)
		elif turn==6:
			zebra(j+13)
		else:
			zebra(j-10 if turn==1 else prior)
			paint(j-(13 if turn==1 else 19),route.median(prior)*.5+1.0,2.0-route.median(prior),.33,LINE)
			if turn in [2,3]: zebra(after)
	for i in route.marks.size()-1:
		var dist:=route.marks[i]
		var side: int=-1 if i in [0,6] else 1
		var t:=route.frame(dist-(8 if i==0 else 38))
		mount=t
		var x:=route.outer(dist-38)+.85
		if i!=0:
			block(Vector3(x,3.45,0),Vector3(.17,6.9,.17),STEEL)
			block(Vector3(x-3.65,6.74,0),Vector3(7.4,.13,.18),STEEL)
			block(Vector3(x-4.3,6.04,0),Vector3(7.55,1.66,.15),LINE)
			block(Vector3(x-4.3,6.04,.09),Vector3(7.43,1.54,.09),Color("#176254"))
			var target: String=["","동탄중앙로","서동탄역","10용사로","병점고등학교","병점역","병점역"][i]
			text(("←   " if side<0 else "")+target+("   ↗" if i in [4,5] else ("   →" if side>0 else "")),Vector3(x-4.3,6.14,.15),.57)
			text(["","Dongtanjungang-ro","Seodongtan Stn","10yongsa-ro","Byeongjeom High School","Byeongjeom Stn","Byeongjeom Stn"][i],Vector3(x-4.3,5.65,.15),.25)
		for n in range(-12,14,3):
			paint(dist+n,0,.14,1.38,MINT,.047)
			if n%6==0:
				for sign_x in [-1,1]:
					block(Vector3(.25*sign_x,.05,0),Vector3(.12,.012,.88),MINT,sign_x*.63)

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
	mount=mount.translated_local(Vector3(side*15.5,0,0))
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
			tree_detail(0,random.randf_range(4.8,7.4))
			block(Vector3(0,.66,-1),Vector3(7.1,1.35,1.45),Color("#486138"))
			block(Vector3(0,.64,2.4),Vector3(.1,1.28,.1),YELLOW)
			for y in [.5,1.18]:
				block(Vector3(0,y,2.4),Vector3(7.02,.07,.08),YELLOW)
		mount=axis
		for i in [-1,0,1]:
			tower(Vector3(i*39-11,0,-84),29,19,62+i*9,Color("#cbcdcb"))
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
	if turn<0: return
	for sign_x in [-1,1]:
		var edge: float=sign_x*11.0-4
		mount=axis
		block(Vector3(edge,.07,-74),Vector3(5,.16,85),Color("#acaba2"))
		for n in range(4,13):
			mount=axis.translated_local(Vector3(edge,0,-10*n))
			tree_detail(0,random.randf_range(4.7,7))
		for n in 3:
			mount=axis.translated_local(Vector3(edge,0,-46-24*n))
			if turn in [3,6]:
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
	if turn==6:
		for n in range(-1,3):
			mount=axis.translated_local(Vector3(1,0,n*21))
			shopfront(1,6+n)
		mount=axis
		block(Vector3(5,.1,15),Vector3(4.1,.19,90),Color("#b2afa3"))
		for x in [-6,0,6]: block(Vector3(x,1,-16),Vector3(.2,2,.2),STEEL)

func exit_lane() -> void:
	var s:=route.marks[5]
	mount=route.frame(s-16)
	var base:=mount
	# At the right-hand exit a second carriageway continues straight ahead.
	block(Vector3(-10,-.07,-98),Vector3(17,.1,204),Color("#484b4f"))
	for n in range(3,24):
		for x in [-12.6,-9.0,-5.4]:
			block(Vector3(x,.02,-n*8),Vector3(.125,.012,3.9),LINE)
	for n in range(6,42):
		var z: float=-3.2*n
		block(Vector3(-1.8,.02,z),Vector3(.14,.012,3.25),LINE)
		block(Vector3(-1.43,.45,z),Vector3(.16,.90,.17),Color("#ed6f39"))
		block(Vector3(-1.43,.7,z),Vector3(.17,.16,.18),LINE)
		if n>10:
			block(Vector3(-1.05,.61,z),Vector3(.18,.38,3.25),STEEL)
	for j in 5:
		mount=base.translated_local(Vector3(-25,0,-42-21*j))
		tree_detail(0,6.5)
		tower(Vector3(-25,0,0),18,20,28+6*j,Color("#c7c3b9"))
	mount=base
	block(Vector3(-9,5,-43),Vector3(8,1.5,.3),Color("#286249"))
	text("↑    직진",Vector3(-9,5,-42.82),.67)
	block(Vector3(-9,5.85,-43),Vector3(18,.19,.2),STEEL)
	for x in [-18.0,-.1]: block(Vector3(x,2.88,-43),Vector3(.16,5.76,.16),STEEL)
	for j in 5:
		mount=base.translated_local(Vector3(0,0,-93-15*j))
		tree_detail(0,7.1)

func neighbourhood() -> void:
	var palette: Array[Color]=[Color("#d7d4ca"),Color("#ddd0b9"),Color("#bdc4ca"),Color("#c3bbb1"),Color("#e9e5d9")]
	for s in range(21,int(route.length)-44,12):
		if absf(route.signed_distance(s))<22: continue
		for side in [-1,1]:
			var edge:=route.outer(s) if side>0 else route.inner(s)
			mount=route.frame(s).translated_local(Vector3(edge,0,0))
			if s%36==9:
				block(Vector3(side*1.0,4.4,0),Vector3(.14,8.8,.15),STEEL)
				block(Vector3(-side*.37,8.66,0),Vector3(2.97,.11,.17),STEEL)
				block(Vector3(-side*1.7,8.57,0),Vector3(1.17,.19,.43),INK)
				block(Vector3(-side*1.7,8.46,0),Vector3(1.02,.05,.4),LINE)
			if s%24==21 or s<920:
				tree_detail(side*2.6,random.randf_range(4.5,6.5))
				block(Vector3(side*3.8,.51,0),Vector3(1,.88,8.6),Color("#496432"))
			if s<110 or (s>route.marks[5]-40 and s<route.marks[5]+180 and side>0): continue
			if s%48==9 and absf(route.signed_distance(s))>44:
				var tall: bool=s<470 and side<0
				var h:=random.randf_range(82,135) if tall else random.randf_range(34,69)
				var urban:=s>route.marks[5]+180
				if urban and side<0: continue
				var setback:=random.randf_range(39,65) if urban else random.randf_range(30,56)
				tower(Vector3(side*setback,0,0),17,31,h,palette[random.randi()%5])
			if s%24==9 and absf(route.signed_distance(s))>32:
				if (s>880 and s<1280) or (s>1950 and s<2700 and side<0) or (s>3640 and side>0) or (s>400 and s<720 and side<0):
					shopfront(side,random.randi()%101)
			if s>route.marks[5] and side<0:
				for x in [6.0,7.45,11.0,12.45]: block(Vector3(-x,.14,0),Vector3(.13,.19,12.1),STEEL)
				for i in 8: block(Vector3(-9,.017,1.5*i-5.2),Vector3(9,.12,.32),Color("#796b58"))
				if s%36==9:
					block(Vector3(-4,3.8,0),Vector3(.2,7.6,.2),STEEL)
					block(Vector3(-8,7.38,0),Vector3(8,.16,.16),INK)
	for s in [180,490]:
		mount=route.frame(s)
		block(Vector3(-8.77,.14,0),Vector3(2.1,.3,19),Color("#a9aaa2"))
		for i in [-5,0,5]:
			block(Vector3(-9,1.48,i),Vector3(.16,2.96,.17),INK)
			block(Vector3(-9,1.55,i),Vector3(.14,1.92,4.8),GLASS)
		block(Vector3(-8.68,3,0),Vector3(2.5,.28,14),Color("#427977"))
		block(Vector3(-8.7,2.83,7),Vector3(2.3,.55,.13),BLUE)
		text("메타폴리스" if s==180 else "다은마을",Vector3(-8.7,2.83,7.08),.28)

func entrance() -> void:
	mount=route.frame(10)
	var stone:=Color("#bd9680")
	for x in [-5.7,3.1]:
		block(Vector3(x,2.36,0),Vector3(1.2,4.72,1.56),stone)
		block(Vector3(x,.39,0),Vector3(1.36,.78,1.72),INK)
		for k in 4: block(Vector3(x,1.14+k*.88,0),Vector3(1.22,.038,1.58),Color("#836c5e"))
	block(Vector3(-1.3,5.05,0),Vector3(10.5,1.26,1.7),stone)
	block(Vector3(-1.3,5.78,0),Vector3(10.9,.18,1.92),INK)
	for side in [-1,1]:
		block(Vector3(-1.3,5.1,.87*side),Vector3(5.45,.88,.12),INK)
		text("금호어울림",Vector3(-1.3,5.1,.94*side),.62,LINE,PI if side<0 else 0.0)
	for i in range(-1,3):
		mount=route.frame(10)
		tower(Vector3(23+i*31,0,28+abs(i)*12),21,25,62+i*8,Color("#d7d3c6"))
	mount=route.frame(9)
	shopfront(-1,3)
	mount=route.frame(9)
	for j in 7:
		mount=route.frame(9).translated_local(Vector3(0,0,j*5))
		tree_detail(5.8,5.6)
	for s in [42,88]:
		mount=route.frame(s)
		block(Vector3(2.95,2.54,0),Vector3(.12,5.1,.13),YELLOW)
		block(Vector3(-1.7,5.04,0),Vector3(9.4,.14,.14),YELLOW)
		block(Vector3(-1.7,4.93,0),Vector3(1.38,1.38,.16),BRICK)
		block(Vector3(-1.7,4.93,.1),Vector3(1.23,1.23,.13),LINE)
		text("30",Vector3(-1.7,4.93,.176),.8,INK)
		for x in [-4.4,.73]:
			block(Vector3(x,4.78,0),Vector3(2.1,.67,.34),INK)
			for j in [-1,0,1]:
				block(Vector3(x+j*.64,4.78,.21),Vector3(.44,.44,.18),YELLOW,0,true)
	mount=route.frame(46)
	shopfront(-1,2)
	mount=route.frame(80)
	tower(Vector3(-24,0,0),24,27,69,Color("#deded8"))
	for s in [37,54,72]:
		mount=route.frame(s)
		tree_detail(10,5.3)
		tree_detail(15,6.7)

func station() -> void:
	mount=route.frame(route.length)
	var stone:=Color("#b59882")
	block(Vector3(0,.034,-7.8),Vector3(68,.064,4.8),Color("#999b9a"))
	for x in [-1,1]:
		block(Vector3(12*x,.032,1),Vector3(16,.072,27),Color("#a4a39b"))
		for k in 4:
			block(Vector3(x*(9+4*k),.093,10),Vector3(.122,.022,6),LINE)
	for side in [-1,1]:
		block(Vector3(15*side,6,-19),Vector3(23,12,16),stone)
		block(Vector3(15*side,9,-10.88),Vector3(23,5,.3),Color("#dddfdd"))
		for floor_index in 3:
			for j in 7:
				block(Vector3((6+j*3)*side,2+floor_index*3.75,-10.6),Vector3(2,1.62,.19),GLASS)
		block(Vector3(15*side,12,-19),Vector3(24,.48,17),INK)
	block(Vector3(0,6.25,-16),Vector3(8,12.5,12),GLASS)
	for j in range(-4,5): block(Vector3(j,6,-9.9),Vector3(.12,12,.14),STEEL)
	block(Vector3(0,5.74,-9),Vector3(13,.58,5),BLUE)
	block(Vector3(0,10.4,-9.78),Vector3(11,2.68,.25),LINE)
	text("병점역",Vector3(0,10.8,-9.6),1.36,BLUE)
	text("Byeongjeom Station",Vector3(0,9.78,-9.6),.58,INK)
	for side in [-1,1]:
		tree_detail(side*9,4.77)
		block(Vector3(side*8,.54,0),Vector3(3,1.08,11),Color("#557341"))
	for x in [-2.34,2.34]: block(Vector3(x,.029,1),Vector3(.16,.035,11.8),MINT)
	for z in [-4.9,6.9]: block(Vector3(0,.029,z),Vector3(4.8,.035,.18),MINT)
	block(Vector3(0,.013,1),Vector3(4.58,.016,11.6),Color("#38796d"))
	text("정차",Vector3(0,1.25,-5.3),.54,MINT)
