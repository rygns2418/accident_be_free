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
const ForkSignal = preload("res://scripts/fork_signal.gd")
var city: City
var boom: Node3D
var fork_lamps: Array[MeshInstance3D]=[]
var speed_displays: Dictionary={}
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

func strip(s: float, e: float, x1: float, x2: float, y: float, tint: Color, end_left:=INF, end_right:=INF) -> void:
	var cell:=Vector2i(int(s/155),int(y>=.14))
	if not surfaces.has(cell):
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		surfaces[cell]=st
	var surface: SurfaceTool=surfaces[cell]
	quad(surface,s,e,x1,x2,x1 if end_left==INF else end_left,x2 if end_right==INF else end_right,y,tint)

func quad(surface: SurfaceTool,s: float,e: float,x1: float,x2: float,x3: float,x4: float,y: float,tint: Color) -> void:
	graded_quad(surface,s,e,x1,x2,x3,x4,y,y,tint)

func graded_quad(surface: SurfaceTool,s: float,e: float,x1: float,x2: float,x3: float,x4: float,y: float,end_y: float,tint: Color) -> void:
	var a:=route.spot(s,x1,y)
	var b:=route.spot(s,x2,y)
	var c:=route.spot(e,x4,end_y)
	var d:=route.spot(e,x3,end_y)
	surface.set_normal(Vector3.UP)
	surface.set_color(tint)
	for pair in [[a,Vector2(x1,s)],[d,Vector2(x3,e)],[c,Vector2(x4,e)],[a,Vector2(x1,s)],[c,Vector2(x4,e)],[b,Vector2(x2,s)]]:
		surface.set_uv(pair[1])
		surface.add_vertex(pair[0])

func return_street(surface: SurfaceTool,s: float,e: float) -> void:
	var a:=city.return_edge(s)
	var b:=city.return_edge(e)
	var outside:=a-7.36-city.return_bay(s)
	var far:=b-7.36-city.return_bay(e)
	quad(surface,s,e,outside,a+.15,far,b+.15,-.009,Color("#535254"))
	# Close the ground over the tunnel beyond its portal and form the
	# narrow centre strip at the signal. No pavement over the open cutting.
	if s>=2829:
		quad(surface,s,e,a,route.median(s),b,route.median(e),-.015,Color("#666462"))
	var mid:=(s+e)*.5
	if not city.rail_clear(mid,.5*(e-s)): return
	if int(mid/4)%2==0:
		quad(surface,s,e,a-3.67,a-3.53,b-3.67,b-3.53,.013,LINE)
	quad(surface,s,e,a-.24,a-.12,b-.24,b-.12,.012,YELLOW)
	quad(surface,s,e,outside+.09,outside+.21,far+.09,far+.21,.012,LINE)
	if city.return_bay(mid)>.65:
		quad(surface,s,e,a-7.28,a-7.15,b-7.28,b-7.15,.012,LINE)

func parallel_decks(surface: SurfaceTool,s: float,e: float) -> void:
	var left:=city.main_edge(s)
	var right:=city.main_edge(e)
	var h:=city.main_height(s)
	var h2:=city.main_height(e)
	if s<city.flyover_signal:
		return_street(surface,s,e)
	if s>=2829 and s<city.flyover_signal: return
	graded_quad(surface,s,e,left-17.0,left-.5,right-17.0,right-.5,h-.018,h2-.018,Color("#505254"))
	if int(s/4)%2==0:
		for x in [-3.6,-12.6]:
			graded_quad(surface,s,e,left+x-.067,left+x+.067,right+x-.067,right+x+.067,h+.004,h2+.004,LINE)
	if e<=route.marks[5]+City.RAMP_START or s>=3496: return
	var k:=(s+e)*.5-route.marks[5]
	var u:=city.ramp_divider(s)
	var v:=city.ramp_divider(e)
	if k>=0:
		# Lower apron and returning lanes stay at grade as the deck rises.
		quad(surface,s,e,minf(left,u-3.75),-1.8,minf(right,v-3.75),-1.8,-.014,Color("#545456"))
		if k>City.POST_END:
			quad(surface,s,e,-1.6,-1.49,-1.6,-1.49,.017,Color("#e8ac42"))
		if k>City.POST_END and city.opposing_width(s)>5.2 and int(s/4)%2==0:
			quad(surface,s,e,-5.47,-5.33,-5.47,-5.33,.004,LINE)
		if k<City.POST_END:
			var a:=island_border(s)
			var b:=island_border(e)
			var ochre:=Color("#dfac57")
			quad(surface,s,e,a,-1.78,b,-1.78,.008,Color("#827565"))
			quad(surface,s,e,a-.065,a+.065,b-.065,b+.065,.017,ochre)
			quad(surface,s,e,-1.83,-1.71,-1.83,-1.71,.017,ochre)
		var h1:=city.ramp_height(s)
		var end_h:=city.ramp_height(e)
		graded_quad(surface,s,e,u-3.72,u+3.72,v-3.72,v+3.72,h1-.006,end_h-.006,Color("#595758"))
		if k<15 or k>City.FORK_GUARD_END: return
		for offset in [-3.54,0,3.54]:
			if offset==0 and int(k/4)%2==1: continue
			graded_quad(surface,s,e,u+offset-.066,u+offset+.066,v+offset-.066,v+offset+.066,h1+.012,end_h+.012,LINE)
	elif k<City.RAMP_BAR:
		quad(surface,s,e,u-.067,u+.067,v-.067,v+.067,.015,LINE)

# The painted refuge closes back to a narrow crash cushion before
# the first two cars waiting opposite the station-bound lane.
func island_border(s: float) -> float:
	var k:=maxf(s-route.marks[5],0)
	return -2.0-minf(.14*k,2.1)*(1.0-smoothstep(14,24,k))

# Green goes to the two climbing lanes. Blue stays beside the wall.
# The ribbon and chevrons share the breaks for road lettering and arrows.
func guide_visible(s: float,line: int) -> bool:
	if s>city.bridge+1 and s<city.bridge+21: return false
	var k:=s-route.marks[5]
	if line<2: return s>=city.bridge-11 and k<=-12
	return s>=city.bridge-14 and (k<=3 or k>=17 and k<=32)

func guide_offset(s: float,line: int) -> float:
	var k:=s-route.marks[5]
	if line==0: return city.ramp_lane(s,0)
	if line==1: return city.ramp_lane(s,1)-.72*(1.0-smoothstep(City.RAMP_START,-13,k))
	return .73*(1.0-smoothstep(-30,-4,k))

func bridge_ribbons(lane: SurfaceTool,s: float,e: float) -> void:
	var mid:=(s+e)*.5
	if mid<city.bridge-14 or mid>route.marks[5]+32: return
	for line in 3:
		if not guide_visible(mid,line): continue
		var x1:=guide_offset(s,line)
		var x2:=guide_offset(e,line)
		var tint:=Color("#3898be") if line==2 else Color("#81b69e")
		quad(lane,s,e,x1-.23,x1+.23,x2-.23,x2+.23,.021,tint)

func guide_arrows() -> void:
	for k in range(-12,79,5):
		var s:=city.bridge+k
		if not city.paint_clear(s,.8): continue
		for line in 3:
			if not guide_visible(s-.3,line) or not guide_visible(s+.3,line): continue
			var a:=route.spot(s,guide_offset(s,line),.034)
			var b:=route.spot(s+1,guide_offset(s+1,line),.034)
			mount=Transform3D(Basis.looking_at(a.direction_to(b)),a)
			for side in [-1,1]:
				span(Vector3(0,0,-.09),Vector3(side*.204,0,.066),.094,.013,LINE)

func road() -> void:
	var cuts:=city.cut_points.duplicate()
	for k in [154,675,710,765,1010,2250,2829,city.flyover_signal]: cuts.append(float(k))
	for k in range(1638,1681,3): cuts.append(float(k))
	for nose in City.BUS_ISLANDS+City.BUS_TAILS:
		cuts.append(float(nose[0]))
		cuts.append(float(nose[1]))
	for k in [-38,-26,-20.2,-8,8,14.2,20,84,101]: cuts.append(city.school+k)
	for k in [-37,-19]: cuts.append(city.flyover_signal+k)
	for k in [-14,-11,1,21]: cuts.append(city.bridge+k)
	for k in [City.RAMP_START,-12,City.RAMP_BAR,0,3,14,15,17,24,City.POST_END,32,City.FORK_GUARD_END]:
		cuts.append(route.marks[5]+k)
	for k in [3413,3420,3496]: cuts.append(float(k))
	for j in [city.fork,city.bridge-20]:
		cuts.append(city.split_start(j))
		cuts.append(city.island(j))
		cuts.append(j+12)
	for k in [60,72,293,352,879,893,2401,2414,4309.5,4320.5,537,552,596,618,812,965,1167,1192,1312,1382,City.SURFACE,3742,City.SCHOOL_TABLE,City.GARAGE_ENTRY-6,City.GARAGE_ENTRY+6,4121,4129,4147,4180,4257,4270,4291,4301,4344,4355,4360,4372]:
		cuts.append(float(k))
	for k in range(81,289):
		var band:=k*13.5
		if city.rumble_strip(band+1.3):
			cuts.append(band)
			cuts.append(band+2.6)
	cuts.sort()
	var cut:=0
	var s:=-26.0
	while s<route.length+12:
		var junction:=absf(route.signed_distance(s))
		var e:=s+(1.0 if junction<21 else 2.0)
		while cut<cuts.size() and cuts[cut]<=s+.0001: cut+=1
		if cut<cuts.size(): e=minf(e,cuts[cut])
		var mid:=(s+e)*.5
		var clear:=city.paint_clear(mid)
		var l:=route.inner(mid)
		var r:=route.outer(mid)
		var center:=route.median(mid)
		var near:=mid-route.signed_distance(mid)
		var corner:=route.marks.find(near) in [1,2,3]
		var open:=(absf(near-mid)<13.5 and not city.crossing_only(near)) or absf(mid-City.GARAGE_ENTRY)<=6
		if city.school_street(mid): open=false
		var split:=city.split_at(mid)
		var pavement:=Color("#555456")
		# Tapers connect the actual kerb coordinates at both ends of a tile.
		# Use separate approach and exit widths at right-angle corners.
		var a_left:=route.inner(s)
		var a_right:=route.outer(s)
		var b_left:=route.inner(e)
		var b_right:=route.outer(e)
		if absf(a_left-b_left)>1.0:
			a_left=l
			b_left=l
		strip(s,e,a_left-.2,a_right+.2,0.0,pavement,b_left-.2,b_right+.2)
		var lane: SurfaceTool=surfaces[Vector2i(int(s/155),0)]
		if mid>=City.SURFACE and mid<city.school-26: parallel_decks(lane,s,e)
		if mid>city.school-26 and mid<city.school-8:
			# Paved refuge between the through lanes and the separate exit.
			var x1:=6.01+(s-city.school+26)*tan(.49)
			var x2:=6.01+(e-city.school+26)*tan(.49)
			quad(lane,s,e,5.84,x1,5.84,x2,.132,Color("#b7a895"))
		if mid<city.school and mid>city.school-32:
			strip(s,e,center-7.22,center,-.027,Color("#555459"))
		if mid>26 and mid<59: strip(s,e,l,center,.005,Color("#944c40"))
		if split>0:
			var x1:=city.exit_offset(s,split)
			var x2:=city.exit_offset(e,split)
			quad(lane,s,e,1.8,x1+2.1,1.8,x2+2.1,-.012,pavement)
			# The main crossing ends before the island. Continue only
			# the borders that run entirely outside its footprint.
			var border:=YELLOW if split==city.fork else LINE
			if clear or minf(x1,x2)+1.8>=r:
				quad(lane,s,e,x1+1.8,x1+1.95,x2+1.8,x2+1.95,.025,YELLOW)
			if mid>split-26 and maxf(x1,x2)>3.9:
				var a:=maxf(2.0,x1-1.82)
				var b:=maxf(2.0,x2-1.82)
				quad(lane,s,e,a,a+.15,b,b+.15,.024,border)
				strip(s,e,2.0,2.14,.024,border)
		if clear:
			bridge_ribbons(lane,s,e)
			if mid>=4291 and mid<4355:
				var edge:=route.median(mid)-Route.LANE
				for side in [0,1]:
					var x1: float=edge-side*city.station_taper(s)
					var x2: float=edge-side*city.station_taper(e)
					quad(lane,s,e,x1-.067,x1+.067,x2-.067,x2+.067,.024,LINE)
			# Worn paired mint ribbons lead towards the station. The
			# separate pink ribbon stays under the inner through lane.
			if mid>2296 and mid<2499:
				for x in [-7.2,-3.6,0]:
					if x<route.median(mid)+1.52: continue
					var tint:=Color("#8e636a") if x==-7.2 else Color("#688e83")
					quad(lane,s,e,x-.24,x+.24,x-.24,x+.24,.014,tint)
		if city.return_red_surface(mid):
			quad(lane,s,e,a_left+.14,route.median(s)-.16,b_left+.14,route.median(e)-.16,.005,Color("#834d46"))
		if city.red_surface(mid) or city.rumble_strip(mid):
			var edge:=1 if city.bus_lane(mid) else 0
			var left:=city.bus_edge_x(s,edge)+.16
			var end:=city.bus_edge_x(e,edge)+.16
			# The short patch at the footbridge only marks the curb lane.
			if mid>=city.flyover_signal-37 and mid<city.flyover_signal-19:
				left=-1.8
				end=-1.8
			var curb:=minf(1.8,a_right-.14) if mid<355 else a_right-.14
			var far:=minf(1.8,b_right-.14) if mid<355 else b_right-.14
			quad(lane,s,e,left,curb,end,far,.005,Color("#834d46"))
		if (not open or city.has_wall(mid) or corner) and mid<route.marks[6]:
			for side in [-1,1]:
				if side<0 and (city.service_road(mid) or open or city.station_access(mid)): continue
				if side>0 and (split>0 or city.school_exit(mid) or city.curb_open(mid)): continue
				var a:=route.spot(s,a_right if side>0 else a_left,.078)
				var b:=route.spot(e,b_right if side>0 else b_left,.078)
				var near_edge:=a_right if side>0 else a_left
				var far_edge:=b_right if side>0 else b_left
				var x1:=near_edge if side==1 else near_edge-4.5
				var x2:=far_edge if side==1 else far_edge-4.5
				strip(s,e,x1,x1+4.5,.15,Color("#b5ada2"),x2,x2+4.5)
				mount=Transform3D(Basis.looking_at(a.direction_to(b)),(a+b)*.5)
				block(Vector3.ZERO,Vector3(.21,.18,a.distance_to(b)+.04),Color("#d4d0c8"))
				# A curved outside edge can reach a stop sooner than the
				# reference lane. Include the full edge segment in its gap.
				if city.paint_clear(mid,(e-s)*.5+.84) and (not open or corner):
					block(Vector3(-side*.33,-.061,0),Vector3(.144,.012,a.distance_to(b)+.02),YELLOW if mid<117 or mid>=146 else LINE)
				if s>144 and s<city.school and absf(route.signed_distance(s))>25 and not (s>2550 and s<2650 and side<0):
					block(Vector3(side*13,-2,0),Vector3(18,4,2.45),Color("#827763"))
			var start:=route.median(s)
			var end:=route.median(e)
			if absf(end-start)>1: end=start
			if clear and not open and mid>route.marks[0] and not city.service_road(mid) and not (city.station_access(mid) or absf(mid-4315)<5.5):
				for off in [-.12,.12]:
					quad(lane,s,e,start+off-.058,start+off+.058,end+off-.058,end+off+.058,.015,YELLOW)
			if clear and not open and city.bus_lane(mid):
				bus_paint(lane,s,e)
		s=e
	finish_surface()
	for d in range(8,int(route.length),8):
		if not city.rail_clear(d,1.9) or d<route.marks[0] or d>route.marks[6]: continue
		var split:=city.split_at(d)
		if split>0 and d>split-40 and d<split-28:
			paint(d,1.8,.135,3.75,LINE)
		for j in range(-4,1):
			var x:=1.8+3.6*j
			if city.zigzag(d,x,1.9): continue
			if d>2568 and x< -5.4: continue
			if d>city.school-33 and d<city.school and j==0: continue
			var boundary:=city.bus_edge_x(d,1) if city.bus_lane(d) else route.median(d)
			if (d>=2576 and d<=2637 and j==0) or (city.ramp_approach(d) and x<0): continue
			var gap:=minf(x-boundary,route.outer(d)-x)
			# A wider bus bay moves its island left. The original divider
			# stays suppressed all the way along the platform and the gore.
			if city.bus_lane(d) and x-boundary<1.18: continue
			if gap>.88: paint(d,x,.135,3.75,LINE)
		if not city.service_road(d):
			var returning:=route.lanes(d)
			if d>=4147 and d<4291:
				if city.station_access(d): continue
				returning=2
			for j in range(1,returning):
				if j==1 and (city.bus_lane(d) or (d>3748 and d<3776)): continue
				paint(d,route.median(d)-j*Route.LANE-2*city.bus_widen(d,-1),.126,3.75,LINE)
	for d in range(0,int(route.length),3):
		var rails:=city.rail_clear(d,1.56)
		if not rails and not city.has_wall(d): continue
		mount=route.frame(d)
		if city.school_street(d):
			bollard(-1.8)
			fence(route.inner(d)-.31,YELLOW,true)
			if not city.curb_open(d): fence(route.outer(d)+.31,YELLOW,true)
		if d>129 and d<city.school:
			if d<route.length-39 and city.split_at(d)<0 and not city.curb_open(d) and not city.has_wall(d) and not city.school_exit(d):
				if d<765: boulevard_rail(d)
				elif d>=3200 and d<=city.bridge-116: flyover_rail(d)
				elif d>=1090 and d<1390:
					fence(route.outer(d)+.38,Color("#685548"),true)
				else: fence(route.outer(d)+.38,INK,d<1000)
		if d>city.school and d<city.school+95: fence(route.outer(d)+.38,YELLOW,true)
		if city.center_rail(d) and rails:
			if d>route.marks[5]+City.POST_END and d<city.school-14:
				steel_guard(route.median(d),d>City.WAITING_BUS+3)
			elif (d>3030 and d<3109) or (d>3166 and d<city.flyover_signal-21):
				steel_guard(route.median(d),false)
			elif city.center_posts(d):
				bollard(route.median(d))
			else:
				fence(route.median(d),INK,false)
				if d>city.school and d<City.GARAGE_SIGNAL:
					for h in [.48,1.02]: block(Vector3(route.median(d),h,1.5),Vector3(.127,.126,.129),YELLOW)
		if city.has_wall(d) and d<city.bridge-20:
			# The hard edge is at x=2.21. A narrow sidewalk separates its
			# pedestrian rail from the recessed retaining wall behind it.
			flyover_rail(d)
			mount=mount.translated_local(Vector3(2.55,0,0))
		if city.has_wall(d): retaining_wall(d)

func retaining_wall(_d: float) -> void:
	block(Vector3(2.6,2.45,0),Vector3(.86,4.9,3.07),Color("#998f81"))
	for k in 6: block(Vector3(2.16,k*.8+.1,0),Vector3(.1,.06,3.06),Color("#696764"))
	for k in 6:
		block(Vector3(2.15,k*.8+.48,k%2*.84),Vector3(.09,.76,.051),Color("#726e68"))
	block(Vector3(2.65,4.94,0),Vector3(1.1,.18,3.08),Color("#b5b4a7"))

func flyover_rail(d: float) -> void:
	var x:=route.outer(d)+.07
	var dark:=Color("#2a2e30")
	if not city.rail_clear(d,1.56):
		# Reflective bollards leave a break in the railing at the crossing.
		for z in [-.75,.75]:
			block(Vector3(x,.59,z),Vector3(.105,.93,.105),dark)
			block(Vector3(x,.92,z),Vector3(.116,.112,.116),YELLOW)
		return
	for y in [.38,1.35]: block(Vector3(x,y,0),Vector3(.072,.065,3.035),dark)
	for i in 10: block(Vector3(x,.86,1.5-.3*i),Vector3(.043,1,.045),dark)
	block(Vector3(x,.76,1.5),Vector3(.079,1.21,.079),dark)

func boulevard_rail(s: float) -> void:
	# Use both kerb samples so adjoining panels follow a widening lay-by.
	if (s>300 and s<317) or (s>443 and s<467): return
	var a:=route.spot(s-1.5,route.outer(s-1.5)+.39)
	var b:=route.spot(s+1.5,route.outer(s+1.5)+.39)
	var length:=a.distance_to(b)
	var previous:=mount
	mount=Transform3D(Basis.looking_at(a.direction_to(b)),(a+b)*.5)
	if s<170:
		var white:=Color("#dce1df")
		block(Vector3(0,.56,length*.5),Vector3(.16,.96,.16),white)
		for y in [.4,.88]:
			block(Vector3(-.08,y,0),Vector3(.15,.19,length+.02),white)
			block(Vector3(-.16,y,0),Vector3(.026,.032,length+.02),Color("#a5b4bc"))
		# A short transparent wind screen sits behind the lower steel rail.
		for y in [.35,1.58]: block(Vector3(.66,y,0),Vector3(.065,.078,length+.02),white)
		for z in [0,length*.5]: block(Vector3(.66,.98,z),Vector3(.09,1.28,.077),white)
	else:
		var metal:=Color("#292f31")
		block(Vector3(0,.77,length*.5),Vector3(.093,1.26,.096),metal)
		for y in [.41,1.34]: block(Vector3(0,y,0),Vector3(.063,.069,length+.02),metal)
		if s<350:
			for k in 12:
				block(Vector3(0,.88,length*(k/12.0-.5)),Vector3(.048,.9,.046),metal)
			block(Vector3(-.02,1.19,0),Vector3(.067,.05,length+.02),metal)
		else:
			block(Vector3(0,.89,0),Vector3(.076,.167,length+.02),metal)
			block(Vector3(0,.89,0),Vector3(.084,.108,1.23),Color("#717b7b"))
			block(Vector3(0,.86,0),Vector3(.065,.9,.057),metal)
			block(Vector3(-.056,.89,length*.5),Vector3(.023,.68,.036),Color("#d47542"))
	mount=previous

func boulevard_stops() -> void:
	# The outbound footage shows a bus shelter by the first works truck,
	# then three individually boxed taxi stands before the next works crew.
	for s in [301,315]:
		paint(s,3.71,3.05,.135,LINE)
	for z in [302,306,310]:
		paint(z+1,2.2,.137,2.25,LINE)
	surface_text(307,3.69,"버스",.85)
	for i in 3:
		var s:=446.0+i*6.3
		var e:=s+6.3
		var a:=route.outer(s)-.2
		var b:=route.outer(e)-.2
		mount=Transform3D.IDENTITY
		span(route.spot(s,a-2.51,.031),route.spot(e,b-2.51,.031),.134,.012,LINE)
		span(route.spot(s,a-2.51,.031),route.spot(s,a,.031),.134,.012,LINE)
		if i==2: span(route.spot(e,b-2.51,.031),route.spot(e,b,.031),.134,.012,LINE)
		surface_text(s+4.45,route.outer(s+4.45)-1.46,"택",.98)
		surface_text(s+1.81,route.outer(s+1.81)-1.46,"시",.98)
	mount=route.frame(465).translated_local(Vector3(route.outer(465)+.47,0,0))
	block(Vector3(0,1.74,0),Vector3(.082,3.46,.082),STEEL)
	block(Vector3(0,3.02,0),Vector3(.92,1.14,.11),LINE)
	block(Vector3(0,3.29,.06),Vector3(.87,.45,.05),Color("#317360"))
	text("TAXI",Vector3(0,3.29,.09),.213)
	text("택시",Vector3(0,2.79,.07),.281,INK)

func steel_guard(x: float,screen: bool) -> void:
	block(Vector3(x,.44,1.49),Vector3(.13,.88,.14),INK)
	block(Vector3(x,.64,0),Vector3(.154,.33,3.05),STEEL)
	for y in [.51,.76]: block(Vector3(x+.078,y,0),Vector3(.113,.073,3.05),Color("#b2b7b9"))
	if screen:
		for y in [.85,1.81]: block(Vector3(x,y,0),Vector3(.083,.077,3.03),STEEL)
		for i in 15:
			block(Vector3(x,1.33,i*.2-1.5),Vector3(.043,.94,.033),STEEL)

func bus_paint(lane: SurfaceTool,s: float,e: float) -> void:
	var mid:=(s+e)*.5
	for side in [-1,1]:
		var a:=city.bus_edge_x(s,side)
		var b:=city.bus_edge_x(e,side)
		if city.bus_red(mid,side):
			var c: float=route.median(s)+side*.15
			var d: float=route.median(e)+side*.15
			quad(lane,s,e,minf(a,c),maxf(a,c),minf(b,d),maxf(b,d),.006,Color("#944740"))
		if city.bus_blue(mid,side):
			var w:=City.BUS_LINE_HALF_WIDTH
			quad(lane,s,e,a-w,a+w,b-w,b+w,.018,Color("#399ed5"))
	# White taper outlines belong to the island, not the full bus lane.
	for nose in City.BUS_ISLANDS:
		if mid<nose[0] or mid>=nose[1]: continue
		for side in [-1,1]:
			var a: float=city.bus_edge_x(s,1)+side*city.bus_taper(s,nose[0],nose[1])
			var b: float=city.bus_edge_x(e,1)+side*city.bus_taper(e,nose[0],nose[1])
			quad(lane,s,e,a-.077,a+.077,b-.077,b+.077,.028,LINE)

func bus_details() -> void:
	boulevard_stops()
	for fixture in city.bus_fixtures:
		mount=fixture.axis
		var size:=fixture.size
		match fixture.kind:
			City.BusEdge.KERB:
				block(Vector3(0,size.y*.5,0),size,Color("#d59b36"))
				for z in [-1,1]:
					block(Vector3(0,.087,(size.z*.5-.12)*z),Vector3(.28,.014,.096),LINE)
			City.BusEdge.POST:
				# Flexible delineators on the median and the two lips of the gore.
				block(Vector3(0,.052,0),Vector3(.18,.104,.18),Color("#b44d28"))
				block(Vector3(0,.411,0),size,Color("#f66b27"))
				for y in [.51,.63,.735]:
					block(Vector3(0,y,0),Vector3(.085,.052,.085),LINE)
			City.BusEdge.STATION_RAIL:
				for y in [.23,.57,.93]:
					block(Vector3(0,y,0),Vector3(.078,.076,size.z+.013),INK)
					block(Vector3(.002,y+.014,0),Vector3(.083,.026,size.z+.015),Color("#c9a551"))
				for end in [-1,1]:
					var z: float=end*size.z*.5
					block(Vector3(0,.53,z),Vector3(.137,1.06,.115),INK)
					for y in [.32,.64,.99]: block(Vector3(0,y,z),Vector3(.146,.078,.122),YELLOW)
			City.BusEdge.DRUM:
				for i in 4:
					block(Vector3(0,.46,0),Vector3(.78,.89,.32),Color("#f76920"),i*PI/4)
					for y in [.69,.89]:
						block(Vector3(0,y,0),Vector3(.81,.055,.33),LINE if y<.8 else INK,i*PI/4)
			City.BusEdge.GUARD:
				bus_cushion(size)
			City.BusEdge.LOW_RAIL,City.BusEdge.RAIL:
				var low:=fixture.kind==City.BusEdge.LOW_RAIL
				var h:=size.y
				var metal:=Color("#243033")
				block(Vector3(0,h*.5,size.z*.5),Vector3(.11,h,.11),metal)
				block(Vector3(0,h-.14,size.z*.5),Vector3(.116,.082,.116),LINE)
				for y in [.44,.93]:
					block(Vector3(0,y*h,0),Vector3(.065,.066,size.z+.02),metal)
				if low:
					block(Vector3(0,.052,0),Vector3(.28,.104,size.z),Color("#d8a343"))
				else:
					block(Vector3(0,.82,0),Vector3(.068,.11,.64),Color("#b9bdb9"))
					for z in [-1,1]:
						block(Vector3(0,.82,z*size.z*.31),Vector3(.055,.62,.061),metal)
			City.BusEdge.PLATFORM:
				block(Vector3(0,.155,0),size,Color("#aea99e"))
				block(Vector3(-fixture.side*.66,.322,0),Vector3(.215,.022,size.z-.08),YELLOW)
				# The two opposing Dongtan stops have a flat roof. Only the
				# outbound stops by the works and at 2161 m have paired arches.
				var d:=route.curve.get_closest_offset(mount.origin)
				var arches:=1
				if fixture.side<0 and d<675: arches=0
				elif fixture.side>0 and (absf(d-520)<5 or absf(d-2161)<5): arches=2
				canopy(Vector3(0,1.74,0),City.PLATFORM_RADIUS,size.z,Color("#265d61"),arches)
				var seat_x: float=-fixture.side*.32
				block(Vector3(seat_x,.78,0),Vector3(.43,.135,8.9),Color("#806e56"))
				for z in [-4,0,4]: block(Vector3(seat_x,.54,z),Vector3(.32,.48,.12),STEEL)
				block(Vector3(0,1.24,6.51),Vector3(.09,2.3,.09),INK)
				block(Vector3(0,2.2,6.51),Vector3(1.68,.51,.09),Color("#266667"))
				text("버스 승강장",Vector3(0,2.2,6.57),.226)
	mount=Transform3D.IDENTITY
	for tail in City.BUS_TAILS:
		var start:=float(tail[0])
		var end:=float(tail[1])
		for d in range(tail[0],tail[1]):
			var w:=.48*inverse_lerp(end,start,d)
			var v:=.48*inverse_lerp(end,start,d+1)
			for side in [-1,1]:
				var a:=route.spot(d,city.bus_edge_x(d,1)+side*w,.032)
				var b:=route.spot(d+1,city.bus_edge_x(d+1,1)+side*v,.032)
				span(a,b,.125,.011,LINE)
			if (d-tail[0])%2==0:
				span(route.spot(d,city.bus_edge_x(d,1)-w,.033),route.spot(d+1,city.bus_edge_x(d+1,1)+v,.033),.118,.01,LINE)
	for nose in City.BUS_ISLANDS:
		for d in range(nose[0]+3,nose[1]-1,2):
			var a:=city.bus_edge_x(d,1)-city.bus_taper(d,nose[0],nose[1])
			var b:=city.bus_edge_x(d+1,1)+city.bus_taper(d+1,nose[0],nose[1])
			span(route.spot(d,a,.03),route.spot(d+1,b,.03),.15,.011,LINE)
	for d in range(4294,4353,2):
		if not city.paint_clear(d,.94): continue
		var edge:=route.median(d)-Route.LANE
		span(route.spot(d,edge,.031),route.spot(d+.87,edge-city.station_taper(d+.87),.031),.122,.011,LINE)
	for d in [259,417,627,1021,1076,1260,1444,1576,1930,2026]:
		var x:=route.median(d)+1.8
		surface_text(d,x,"전용",.86)
		surface_text(d+3,x,"버스",.86)

func bus_cushion(size: Vector3) -> void:
	# Ribbed steel crash cushion, chevron face and split sign on the same island.
	var face:=size.z*.5
	block(Vector3(0,.41,0),size,Color("#6b6d6a"))
	for side in [-1,1]:
		for y in [.29,.51,.73]:
			block(Vector3(side*.49,y,0),Vector3(.077,.096,size.z),Color("#b0b2aa"))
		for z in [-1.6,-.54,.54,1.6]:
			block(Vector3(side*.53,.456,z),Vector3(.054,.7,.076),STEEL)
	block(Vector3(0,.425,face),Vector3(.99,.83,.07),YELLOW)
	for side in [-1,1]:
		for h in [.4,.735]:
			span(Vector3(0,h,face+.049),Vector3(side*.46,h-.32,face+.049),.018,.16,INK)
	block(Vector3(0,2.85,-1.48),Vector3(.16,5.7,.16),STEEL)
	block(Vector3(0,5.62,-1.48),Vector3(7.39,.15,.14),STEEL)
	block(Vector3(-2.0,5.01,-1.36),Vector3(3.4,1.54,.16),LINE)
	block(Vector3(-2.89,5.01,-1.24),Vector3(1.59,1.44,.103),BLUE)
	text("버스\n전용",Vector3(-2.89,5.01,-1.18),.381)
	text("24시간\n전일제",Vector3(-1.21,5.0,-1.26),.36,INK)
	block(Vector3(2.0,5.01,-1.36),Vector3(3.49,1.54,.16),BLUE)
	text("일반승용차로",Vector3(2,4.69,-1.26),.415)
	block(Vector3(2,5.18,-1.25),Vector3(1.71,.246,.035),LINE)
	block(Vector3(2,5.37,-1.25),Vector3(1.01,.225,.035),LINE)
	for x in [1.42,2.58]:
		block(Vector3(x,5.07,-1.22),Vector3(.226,.226,.065),INK,0,true)
	block(Vector3(0,2.48,-1.36),Vector3(.77,.77,.11),BLUE,0,true)
	text("↙↘",Vector3(0,2.48,-1.28),.311)

func bollard(x: float) -> void:
	block(Vector3(x,.38,0),Vector3(.11,.76,.12),Color("#eb662e"))
	for h in [.48,.65]: block(Vector3(x,h,0),Vector3(.125,.074,.135),LINE)

func fence(x: float,tint: Color,school: bool) -> void:
	for h in [.49,1.05]: block(Vector3(x,h,0),Vector3(.089,.068,3.06),tint)
	block(Vector3(x,.55,1.5),Vector3(.106,1.11,.106),tint)
	if school:
		for i in 6: block(Vector3(x,.59,i*.5-1.5),Vector3(.056,.93,.052),tint)
	else: block(Vector3(x,.85,1.5),Vector3(.117,.112,.117),LINE)

func surface_text(s: float,x: float,words: String,size:=.76,tint:=LINE) -> void:
	if not city.paint_clear(s,size*1.55): return
	var mark:=Art.sign_text(world,words,route.spot(s,x,.055),size,tint)
	mark.basis=route.frame(s).basis*Basis(Vector3.RIGHT,-PI/2).scaled_local(Vector3(1,2.68,1))
	mark.visibility_range_end=65
	mark.double_sided=false

func arrow(s: float,x: float,turn:=0) -> void:
	if not city.paint_clear(s,2.27): return
	mount=route.frame(s)
	lane_arrow(x,turn)

func lane_arrow(x: float,turn: int) -> void:
	block(Vector3(x,.037,0),Vector3(.215,.012,3.42),LINE)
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

func fork_arrow(s: float,x: float,turn: int) -> void:
	if not city.paint_clear(s,2.27): return
	arrow(s,x)
	# The secondary branch joins the stem below the forward arrowhead.
	block(Vector3(x+turn*.59,.042,.55),Vector3(1.23,.01,.205),LINE)
	for side in [-1,1]:
		block(Vector3(x+turn*.95,.043,.55+side*.226),Vector3(.89,.01,.18),LINE,turn*side*.54)

func diamond(s: float,x: float) -> void:
	if not city.paint_clear(s,1.9): return
	mount=route.frame(s)
	for side in [-1,1]:
		for heading in [-1,1]:
			span(Vector3(x,.045,1.72*heading),Vector3(x+.78*side,.045,0),.14,.014,LINE)

func zigzag(s: float,x: float,teeth: int) -> void:
	# Alternate on the divider itself, following the same local road grade.
	mount=Transform3D.IDENTITY
	for i in teeth:
		var y:=s+i*2
		var tip:=route.spot(y+1,x-.30,.031)
		span(route.spot(y,x+.09,.031),tip,.135,.012,LINE)
		span(tip,route.spot(y+2,x+.09,.031),.135,.012,LINE)

func zone_plate(s: float,x: float,words: String,reverse:=false) -> void:
	mount=route.frame(s).translated_local(Vector3(x,0,0))
	if reverse: mount=mount.rotated_local(Vector3.UP,PI)
	block(Vector3(0,.029,0),Vector3(2.63,.012,3.56),YELLOW)
	block(Vector3(0,.041,0),Vector3(2.34,.009,3.27),Color("#363638"))
	var mark:=Art.sign_text(world,words,mount*Vector3(0,.059,0),.91,LINE)
	mark.basis=mount.basis*Basis(Vector3.RIGHT,-PI/2).scaled_local(Vector3(1,2.44,1))
	mark.visibility_range_end=55

func approach_signs() -> void:
	# The approach to Byeongjeomjungang-ro has a yield sign, followed
	# by the warning for the raised crossing on the branch.
	for s in [city.fork-76,city.fork-52]:
		mount=route.frame(s).translated_local(Vector3(route.driving_edge(s)+.9,3.16,0))
		block(Vector3(0,-1.52,0),Vector3(.118,3.07,.11),STEEL)
		var inverted: bool=s<city.fork-60
		var y: float=-1 if inverted else 1
		for i in 12:
			var width: float=1.16-i*.094
			block(Vector3(0,(i*.085-.47)*y,.049),Vector3(width,.087,.052),LINE if inverted else YELLOW)
		for x in [-1,1]:
			span(Vector3(x*.609,-.5*y,.079),Vector3(0,.551*y,.079),.072,.092,BRICK)
		block(Vector3(0,-.5*y,.079),Vector3(1.25,.101,.061),BRICK)
		if inverted: text("양보",Vector3(0,.188,.123),.24,INK)
		else:
			block(Vector3(0,-.227,.109),Vector3(.61,.22,.041),INK,0,true)
			block(Vector3(0,-.321,.144),Vector3(.77,.071,.028),INK)
	mount=route.frame(city.fork-78).translated_local(Vector3(route.median(city.fork-78),0,0))
	block(Vector3(0,1.72,0),Vector3(.098,3.44,.122),STEEL)
	block(Vector3(0,3.2,0),Vector3(1.14,1.14,.095),BLUE,0,true)
	text("↶",Vector3(0,3.2,.077),.88,LINE)

func district_markings() -> void:
	approach_signs()
	zone_plate(90,0,"종점")
	zone_plate(90,-3.6,"시점",true)
	zone_plate(3506,0,"기점")
	zone_plate(3506,3.6,"기점")
	for x in [0,3.6]: zone_plate(City.SCHOOL_TABLE+5,x,"종점")
	arrow(682,-10.8)
	arrow(747,-10.8)
	for x in [-10.8,-7.2,-3.6,0]:
		diamond(710,x)
	for x in [-7.2,-3.6,0]:
		diamond(878,x)
		diamond(925,x)
	for s in [2410,2481]:
		for x in [-3.6,0]:
			surface_text(s,x,"병점역",.89)
			arrow(s+5,x)
		arrow(s+5,3.6,1)
	for x in [-7.2,-3.6,0,3.6]:
		diamond(2420,x)
		diamond(2460,x)
		arrow(2454,x,1 if x==3.6 else 0)
	for d in [3189,3210,3980]:
		for x in [0,3.6] if d==3980 else [-3.6,0]:
			diamond(d,x)
	# On the flyover approach the right lane is shared with the slip.
	fork_arrow(3230,0,1)
	arrow(3230,-3.6)
	speed_board(city.flyover_signal-25,30)
	mount=route.frame(city.flyover_signal-22.8)
	var drum_x:=route.median(city.flyover_signal-22.8)
	block(Vector3(drum_x,.48,0),Vector3(.74,.96,.75),Color("#de7027"))
	for y in [.24,.65]: block(Vector3(drum_x,y,0),Vector3(.77,.082,.78),YELLOW)
	for at in [Vector2(city.school+67,0),Vector2(city.school+67,3.6),Vector2(4126,3.6)]:
		var x: float=at.y
		mount=route.frame(at.x)
		for side in [-1,1]: span(Vector3(x,.039,1.5),Vector3(x+side*.79,.039,-1.25),.132,.012,LINE)
		block(Vector3(x,.039,-1.25),Vector3(1.66,.012,.136),LINE)
	for x in [-3.6,-.76]:
		for k in 4: surface_text(city.bridge+12-k*2.8,x,"서부우회"[k],.82)

func markings() -> void:
	district_markings()
	for s in [37,822,895,940,1050,1166,1327,3668,3764]:
		for x in [-7.2,-3.6,0,3.6]:
			var divider:=city.bus_edge_x(s,1) if city.bus_lane(s) else route.median(s)
			if x-1.32<divider or x+1.32>route.outer(s): continue
			mount=route.frame(s)
			if s==37:
				block(Vector3(x,.023,0),Vector3(2.42,.024,4.29),LINE,0,true)
			surface_text(s,x,"30",1.08,INK if s==37 else LINE)
			for k in 32:
				var a:=TAU*k/32
				var b:=TAU*(k+1)/32
				span(Vector3(x+cos(a)*1.22,.037,sin(a)*2.16),Vector3(x+cos(b)*1.22,.037,sin(b)*2.16),.13,.012,BRICK if s==37 else LINE)
			surface_text(s+6,x,"보호구역",.68)
			surface_text(s+9,x,"어린이",.73)
		if s in [822,1050,1327,3668,3764]: speed_board(s+16,30)
	for s in [210,395,577,1740,2037,2221]:
		var value:=60 if s<600 else 50
		for x in [-7.2,-3.6,0,3.6]:
			var divider:=city.bus_edge_x(s,1) if city.bus_lane(s) else route.median(s)
			if x<divider+1.56 or x>route.outer(s)-1.56 or (s<675 and x>0): continue
			surface_text(s,x,str(value),1.22)
		if s in [210,577,1740,2221]: speed_board(s+11,value)
	arrow(97,0,1)
	for s in [312,340,682,747,857,917,962]:
		for x in [-7.2,-3.6,0]:
			if x==0:
				if s<350: fork_arrow(s,x,1)
				else: arrow(s,x,1)
			elif x==-3.6 and s>350:
				arrow(s,x,1)
			else: arrow(s,x)
	for s in [805,1029]:
		arrow(s,-3.6,1 if s==805 else 0)
		if s==805: arrow(s,-7.2)
		arrow(s,0,1 if s==805 else 0)
	for s in [239,288,452,564,1094,1240,1290,1369,1544,1580,1707,1840,1868,2016,2135,2392,2532,2573,2700,2870,3120,3698,3817,3881,3903,4037]:
		if s==1868: fork_arrow(s,0,1)
		else: arrow(s,0)
		var boundary:=city.bus_edge_x(s,1) if city.bus_lane(s) else route.median(s)
		if s<675: arrow(s,-7.2)
		if boundary<=-5.25:
			if s in [1369,1544,1580,3881,3903]: arrow(s,-3.6,-1)
			else: arrow(s,-3.6)
		if route.outer(s)>5.2 and s>675 and s not in [1544,1580,2573]:
			if s in [1290,1369,2135]: fork_arrow(s,3.6,1)
			else: arrow(s,3.6,1 if s in [2392,3881,3903] else 0)
	# Three lanes including the bus lane carry the same bare speed numeral.
	# A fourth diamond appears only once the next left pocket has opened.
	arrow(1290,-3.6)
	arrow(1464,-3.6)
	arrow(1464,0)
	fork_arrow(1464,3.6,1)
	for x in [-3.6,0,3.6]:
		surface_text(1472,x,"50",1.22)
		surface_text(1674,x,"50",1.22)
		diamond(1683,x)
		diamond(1298,x)
	for x in [-7.2,-3.6,0,3.6]:
		diamond(1360,x)
		diamond(1518,x)
	# The painted arrow before the open van guides the kerb lane left.
	mount=route.frame(4120).translated_local(Vector3(3.6,0,0)).rotated_local(Vector3.UP,.34)
	lane_arrow(0,0)
	for s in [954,3113,3197,3543,City.SCHOOL_TABLE,3956,3988]:
		if not city.paint_clear(s,1.65): continue
		mount=route.frame(s)
		var lanes: Array=[-3.6,0] if s in [3113,3197] else [0,3.6]
		if s==954: lanes=[-7.2,-3.6,0]
		# Beyond the garage, the return bus crosses its own table
		# before the outbound driver reaches the acoustic fence's end.
		if s==3956: lanes.clear()
		if s in [City.SCHOOL_TABLE,3956]:
			var center:=route.median(s)
			lanes.append_array([center-1.8,center-5.4])
		for x in lanes:
			for i in range(-4,5):
				block(Vector3(x+i*.377,.042,0),Vector3(.377,.018,2.06),LINE if i%2 else YELLOW,.25)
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

func zebra(w: City.Walk) -> void:
	# Centre equal stripes across the carriageway. Never fan them out around
	# the turning path or add a partial stripe on the pavement.
	mount=w.axis
	var count:=maxi(1,roundi((w.right-w.left)/.96))
	var pitch:=(w.right-w.left)/count
	for k in count:
		var x:=w.left+(k+.5)*pitch
		var tint:=Color("#f6be4d") if w.yellow else LINE
		var depth:=w.depth
		if w==city.carpark_walk:
			tint=Color("#aca797").lightened(.06*(k%3))
			depth-=.097*((k*3)%5)
		block(Vector3(x,.033,0),Vector3(minf(.49,pitch*.5),.012,depth),tint)
	if w.stop>=0 and w in city.side_walks:
		block(Vector3(0,.036,w.center-w.stop),Vector3(w.right-w.left,.012,.42),LINE)
	elif w.stop>=0:
		stop_bar(w.stop,route.frame(w.stop))

func stop_bar(s: float,axis: Transform3D) -> void:
	var left:=route.median(s)+.15
	var right:=route.outer(s)-.23
	mount=axis
	block(Vector3((left+right)*.5,.036,0),Vector3(right-left,.012,.42),LINE)

# Measure the pattern along the actual painted edge, including the
# different arc lengths of the outer and inner boundaries.
func dash_path(points: PackedVector3Array,pitch: float,dash: float) -> void:
	var length_total:=0.0
	for i in range(1,points.size()): length_total+=points[i-1].distance_to(points[i])
	# Fit full strokes at both ends instead of leaving a speck at the kerb.
	pitch=(length_total-dash)/maxi(1,roundi((length_total-dash)/pitch))
	var along:=0.0
	for i in range(1,points.size()):
		var a:=points[i-1]
		var b:=points[i]
		var length:=a.distance_to(b)
		var cursor:=0.0
		while cursor<length-.00001:
			var phase:=fposmod(along+cursor,pitch)
			var end:=minf(length,cursor+maxf(.0001,(dash if phase<dash else pitch)-phase))
			if phase<dash and end-cursor>.001:
				span(a.lerp(b,cursor/length),a.lerp(b,end/length),.144,.012,LINE)
			cursor=end
		along+=length

func turn_boundary(j: float) -> void:
	mount=Transform3D.IDENTITY
	var points:=PackedVector3Array()
	for k in 69: points.append(route.spot(j-13.6+k*.4,-1.8,.029))
	dash_path(points,2.5,1.12)

func boulevard_through(j: float) -> void:
	# The first right is a T. Lane dividers on Dongtanjungang-ro run
	# across the field of view. The apartment street has no turning guide.
	mount=route.frame(j+18)
	for x in [-1.8,-5.4]:
		for z in range(8,55,8):
			block(Vector3(x,.028,z),Vector3(.135,.013,3.75),LINE)
	for z in range(8,52,3):
		block(Vector3(-9.04,.043,z),Vector3(.16,.013,2.9),Color("#5994b5"))
		block(Vector3(-9.3,.53,z),Vector3(.097,1.06,.10),INK)
		for y in [.44,.94]: block(Vector3(-9.3,y,z),Vector3(.088,.075,3.08),INK)
	for x in [-6.58,2.98]:
		mount=city.approach(j)
		block(Vector3(x,.4,9.11),Vector3(.157,.8,.15),INK)
		block(Vector3(x,.65,9.11),Vector3(.164,.11,.16),LINE)

func school_crossing() -> void:
	# Two lanes stop alongside a separate slip lane. Left/through at
	# the median, straight on its right and a right arrow beyond the island.
	var j:=city.school
	mount=route.frame(j-25.6)
	for x in [0,3.6]: lane_arrow(x,0)
	block(Vector3(-.59,.04,.38),Vector3(1.23,.01,.196),LINE)
	for side in [-1,1]:
		block(Vector3(-.99,.04,.38+side*.24),Vector3(.94,.01,.19),LINE,-side*.54)
	block(Vector3(1.8,.026,.12),Vector3(.143,.012,9.86),LINE)
	mount=city.school_branch
	block(Vector3(0,-.071,-16.5),Vector3(5.2,.131,38),Color("#555459"))
	block(Vector3(0,-.061,-7.2),Vector3(5.2,.116,19.2),Color("#884d46"))
	block(Vector3(4.24,.03,-15),Vector3(3.31,.22,30),Color("#b5ada2"))
	block(Vector3(2.54,.083,-15),Vector3(.22,.17,30),Color("#bbbab1"))
	block(Vector3(2.23,.019,-8.01),Vector3(.13,.012,15.62),YELLOW)
	block(Vector3(-2.25,.019,-13.84),Vector3(.13,.012,4.52),YELLOW)
	mount=city.school_branch.translated_local(Vector3(0,0,-11.8))
	lane_arrow(0,1)
	mount=route.frame(j)
	for edge in [[5.83,26,5.83,8],[5.83,8,15.6,8],[15.6,8,5.89,26]]:
		span(Vector3(edge[0],.075,edge[1]),Vector3(edge[2],.075,edge[3]),.19,.16,Color("#c5b9a4"))
	block(Vector3(5.58,.025,17.17),Vector3(.13,.012,5.04),YELLOW)
	block(Vector3(6.63,1.56,20.95),Vector3(.118,3.12,.118),STEEL)
	block(Vector3(6.63,2.87,20.95),Vector3(1.03,1.03,.18),BLUE,0,true)
	text("↑↗",Vector3(6.63,2.87,21.06),.42)
	for k in 3:
		block(Vector3(7.4+k*1.1,.47,19-k*2),Vector3(.11,.94,.12),INK)
		block(Vector3(7.4+k*1.1,.75,19-k*2),Vector3(.13,.21,.14),YELLOW)
	# The two curves connect the side road to the median ends.
	# No longitudinal divider cuts across the middle of the intersection.
	for curve in [[Vector2(-1.8,19.4),Vector2(-1.8,6),Vector2(-8,3),Vector2(-24,3)],
			[Vector2(22,3),Vector2(6,3),Vector2(-1.8,2),Vector2(-1.8,-13.34)]]:
		var points:=PackedVector3Array()
		for k in 65:
			var p: Vector2=curve[0].bezier_interpolate(curve[1],curve[2],curve[3],k/64.0)
			points.append(Vector3(p.x,.034,p.y))
		dash_path(points,2.3,1.02)

func gate_apron() -> void:
	mount=route.frame(0)
	block(Vector3(-1.3,-.052,-11.5),Vector3(7.98,.1,8.8),Color("#555557"))
	# The recording shows a block-paved threshold, with no white stop bar
	# over it. The smooth band at the threshold marks the signal check.
	var threshold:=route.stop_line(route.marks[0])
	for row in 44:
		var z:=-11.61+row*.31
		for col in 15:
			var x:=-5.08+col*.52+.26*(row%2)
			var value:=.53+.017*((col*13+row*7)%6)
			block(Vector3(x,.009,z),Vector3(.506,.017,.295),Color(value,value,value*.98))
	block(Vector3(-1.3,.022,-threshold),Vector3(7.78,.012,.45),Color("#777876"))

func crossings() -> void:
	for j in route.junctions:
		var turn:=route.marks.find(j)
		if city.crossing_only(j): continue
		var after:=j+16
		var axis:=city.approach(j) if turn>=0 else route.frame(j)
		mount=axis
		if turn in [2,3]:
			block(Vector3(-4,-.068,-39),Vector3(20,.1,84),Color("#494c4e"))
			for n in 16: block(Vector3(-4,.009,-29-n*6),Vector3(.13,.01,3.4),LINE)
		if turn<=0 and absf(j-city.bridge)>60:
			var w:=8.7 if turn==0 else 16.0
			block(Vector3(-7,-.072,0),Vector3(136,.1,w),Color("#494c4e"))
			if turn!=0:
				for side in [-1,1]:
					for n in 7: block(Vector3(side*(25+n*6),.008,0),Vector3(3.2,.01,.13),LINE)
		if turn in [1,2,3,6]:
			# A straight apron underneath the crosswalk covers the full width
			# before the inside curb bends. The exit has its own road axis.
			var from:=route.median(j-18)
			block(Vector3(from,-.061,10),Vector3(route.outer(j-18)-route.inner(j-18)+.16,.1,19),Color("#565656"))
			mount=route.frame(after)
			block(Vector3(route.median(after),-.065,27),Vector3(route.outer(after)-route.inner(after),.1,59),Color("#535455"))
		if turn==1: boulevard_through(j)
		if turn!=4: junction_blocks(axis,turn)
		if turn in [2,3]: turn_boundary(j)
	mount=route.frame(City.GARAGE_ENTRY)
	block(Vector3(-17,-.07,0),Vector3(37,.12,12),Color("#555456"))
	stop_bar(City.GARAGE_ENTRY-7,route.frame(City.GARAGE_ENTRY-7))
	gate_apron()
	for w in city.walks+city.side_walks: zebra(w)
	for j in [city.school,city.school+91]:
		var line:=route.stop_line(j)
		stop_bar(line,route.frame(line))
	school_crossing()

	signboard(275,"←   동탄문화센터","Dongtan Culture Center")
	signboard(703,"금곡초교사거리   →","서동탄역 방면")
	signboard(936,"←   10용사로   →","10yongsa-ro")

	signboard(2460,"↑ 수원 · 오산     ↑ 병점고등학교","지하차도                    구봉초등학교  ·  우측차로",9.3)
	signboard(2878,"↑ 병점역     병점중앙로 →","Byeongjeomjungang-ro",8.5)
	signboard(city.bridge-123,"↑ 병점역    고가 아래","Byeongjeom Station",6.5)
	signboard(city.school-74,"↑ 병점역       수원 →","Byeongjeom Station         Suwon",7.8)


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
	body.visibility_range_end=310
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
		# The school street builds its own pavement beyond the left turn.
		# Stop this apron at the corner so the 66 m drive stays open.
		block(Vector3(24,.06,-8.5),Vector3(69,.18,6.5),Color("#b4afa3"))
		for i in range(-7,9):
			if i in [0,1]: continue
			if i< -1:
				# Keep the planting behind the wall, clear of the driveway.
				mount=axis.translated_local(Vector3(i*5,0,-19))
				tree_detail(0,random.randf_range(4.8,7.4))
				continue
			mount=axis.translated_local(Vector3(i*7,0,-8))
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
		# Both shelters sit on the same island beside the bus lane.
		mount=route.frame(route.marks[1]+18).translated_local(Vector3(city.bus_edge_x(138,1),0,18))
		block(Vector3(0,.14,2),Vector3(1.8,.28,15.3),Color("#b5b1ab"))
		canopy(Vector3(0,1.78,2),City.PLATFORM_RADIUS,12,Color("#265d61"),1)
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
func surface_entry() -> void:
	# A separate traffic-control gantry above the depressed through road.
	# Neither these arrows nor the bus stop govern the surface lane.
	mount=route.frame(2611)
	for x in [-19.7,-5.65]:
		block(Vector3(x,3.52,0),Vector3(.32,7.04,.34),STEEL)
		block(Vector3(x,.42,0),Vector3(.82,.84,.81),Color("#a8a59b"))
	block(Vector3(-12.68,6.84,0),Vector3(14.15,.38,.35),STEEL)
	block(Vector3(-12.58,6.53,.14),Vector3(13.48,1.93,.31),Color("#1c292d"))
	for x in [-10.8,-7.2]:
		text("↓",Vector3(x,6.58,.34),1.59,Color("#55f397"))
	text("지하차도",Vector3(-16.08,6.59,.34),.58)
	for s in range(2581,2641,3):
		mount=route.frame(s)
		block(Vector3(-5.46,.31,0),Vector3(.62,.62,3.04),Color("#aaa8a2"))
		block(Vector3(-5.46,.76,0),Vector3(.11,.36,.14),STEEL)
		block(Vector3(-5.46,.9,0),Vector3(.14,.14,3.04),LINE)
		if s==2581:
			for k in 4:
				span(Vector3(-5.74+k*.15,.05,1.54),Vector3(-5.6+k*.15,.64,1.54),.11,.08,INK)
	for s in [2578,2590]: surface_text(s,3.6,"버스",.85)
	for x in [2.0,5.32]: paint(2597,x,.15,35,LINE)
	for s in range(2615,2634,3):
		var x:=route.outer(s)-.24
		mount=route.frame(s)
		if x>2.34: span(Vector3(1.88,.031,0),Vector3(x,.031,1),.14,.012,LINE)
	# Separate the bay from the second through lane with an early merge cue.
	for s in [2565,2573]:
		mount=route.frame(s).translated_local(Vector3(3.51,0,0)).rotated_local(Vector3.UP,.34)
		lane_arrow(0,0)

# The bridge median has its own nose and keep-right disc. The two
# stationary rows to its right face the player from the lower road.
func ramp_furniture(turn: float) -> void:
	var start:=turn+10.0
	mount=route.frame(start).translated_local(Vector3(city.ramp_divider(start)-4.06,0,0))
	block(Vector3(0,1.26,0),Vector3(.099,2.52,.099),STEEL)
	block(Vector3(0,2.27,.07),Vector3(.93,.93,.084),LINE,0,true)
	block(Vector3(0,2.27,.108),Vector3(.88,.88,.072),BLUE,0,true)
	text("↘",Vector3(0,2.28,.154),.57)
	for d in range(10,15):
		mount=Transform3D.IDENTITY
		var a:=route.spot(turn+d,city.ramp_divider(turn+d)-4.06,.35)
		var b:=route.spot(turn+d+1,city.ramp_divider(turn+d+1)-4.06,.35)
		span(a,b,.58,.7,Color("#8f8984"))
		span(a+Vector3.UP*.42,b+Vector3.UP*.42,.21,.17,STEEL)
	# Paired luminaires follow the high road beyond the blue sign.
	for d in range(20,95,25):
		var s:=turn+d
		mount=route.frame(s).translated_local(Vector3(city.ramp_divider(s)-4.06,city.ramp_height(s),0))
		block(Vector3(0,4.15,0),Vector3(.14,8.3,.14),STEEL)
		for side in [-1,1]:
			span(Vector3(0,7.71,0),Vector3(side*2.78,8.19,0),.094,.095,STEEL)
			block(Vector3(side*2.78,8.17,0),Vector3(1.14,.14,.32),INK)
			block(Vector3(side*2.78,8.09,0),Vector3(1.04,.046,.27),LINE)
	# The opposite stop bar lies behind the end of the painted wedge.
	var wait:=turn+24.3
	mount=route.frame(wait)
	block(Vector3(-5.6,.021,0),Vector3(6.84,.018,.35),LINE)
	for x in [-3.6,-7.2]:
		mount=route.frame(wait+4).rotated_local(Vector3.UP,PI)
		lane_arrow(-x,0)

func ramp() -> void:
	var turn:=route.marks[5]
	var bar:=turn+City.RAMP_BAR
	mount=route.frame(bar)
	block(Vector3(city.ramp_divider(bar),.025,0),Vector3(7.18,.02,.4),LINE)
	for lane in 2:
		var s:=turn-4.5
		var a:=route.spot(s,city.ramp_lane(s,lane))
		var b:=route.spot(s+1,city.ramp_lane(s+1,lane))
		mount=Transform3D(Basis.looking_at(a.direction_to(b)).scaled_local(Vector3(.8,1,.88)),a)
		lane_arrow(0,0)
	for k in range(-26,0):
		var s:=turn+k
		mount=route.frame(s)
		bollard(city.ramp_divider(s)-3.6)
	for k in range(0,int(City.POST_END),2):
		var s:=turn+k+.72
		mount=route.frame(s)
		bollard(-1.86)
		if k>0 and k<22: bollard(island_border(s)+.09)
	mount=route.frame(turn+City.POST_END)
	block(Vector3(-1.89,.42,0),Vector3(.67,.84,1.14),YELLOW,0,true)
	for y in [.23,.57]:
		block(Vector3(-1.89,y,.574),Vector3(.6,.115,.04),INK)
	mount=Transform3D.IDENTITY
	for k in range(15,int(City.FORK_GUARD_END)):
		var s:=turn+k
		var h:=city.ramp_height(s)
		var h2:=city.ramp_height(s+1)
		for side in [-1,1]:
			var a:=route.spot(s,city.ramp_divider(s)+side*3.77,h)
			var b:=route.spot(s+1,city.ramp_divider(s+1)+side*3.77,h2)
			if side>0:
				span(a-Vector3.UP*(h*.5+.06),b-Vector3.UP*(h2*.5+.06),.37,(h+h2)*.5+.22,Color("#958e82"))
			span(a+Vector3.UP*.28,b+Vector3.UP*.28,.39,.55,Color("#908e88"))
			span(a+Vector3.UP*.8,b+Vector3.UP*.8,.17,.17,STEEL)
			if k%3==0: block(a+Vector3.UP*.64,Vector3(.15,.4,.16),STEEL)
	ramp_furniture(turn)
	ForkSignal.build(self,turn+12)

func exit_lane() -> void:
	surface_entry()
	ramp()
	# Depressed main carriageway to the left of the surface lanes. The player
	# continues straight at the separate right slip road on Byeongjeomjungang-ro.
	for s in range(int(City.SURFACE)+2,int(city.school)-26,4):
		mount=route.frame(s)
		if s>=2829 and s<city.flyover_signal: continue
		if s>route.marks[5]-26 and s<route.marks[5]+15: continue
		var edge:=city.main_edge(s)
		var h:=city.main_height(s)
		var start_edge:=city.main_edge(s-2)
		var end_edge:=city.main_edge(s+2)
		var start_h:=city.main_height(s-2)
		var end_h:=city.main_height(s+2)
		var inv:=mount.affine_inverse()
		var a:=inv*route.spot(s-2,start_edge-.58,start_h*.5)
		var b:=inv*route.spot(s+2,end_edge-.58,end_h*.5)
		span(a,b,.91,maxf(absf(start_h),absf(end_h))+.72,Color("#96958e"))
		# Each rail follows the two ends of the deck, even along the
		# diagonal approach where two successive centres are metres apart.
		for profile in [[-7.2,.28,.42,.66],[-16.7,.37,.28,1.0],[-1.08,.73,.16,1.4],[-1.01,1.46,.18,.12]]:
			if profile[1]>.5 and h<.8: continue
			var p:=inv*route.spot(s-2,start_edge+profile[0],start_h+profile[1])
			var q:=inv*route.spot(s+2,end_edge+profile[0],end_h+profile[1])
			var tint: Color=Color("#888885") if profile[0]==-7.2 else STEEL
			if profile[1]>.5: tint=LINE if profile[1]>1 else Color("#718d7d")
			span(p,q,profile[2],profile[3],tint)
		if h<0.0:
			block(Vector3(edge+8,-.32,0),Vector3(16.4,.3,4.3),Color("#686e4b"))
			block(Vector3(edge-20,-.32,0),Vector3(6.5,.3,4.3),Color("#686e4b"))
			block(Vector3(edge-16.86,h*.5,0),Vector3(.92,absf(h)+.64,4.27),Color("#a09f95"))
	# The painted mouth closes off along the back of the site entrance.
	for d in range(2533,2551,2):
		mount=route.frame(d)
		bollard(1.89+.06*(d-2533))
	for s in range(2536,2576,6):
		mount=route.frame(s)
		var x:=route.outer(s)+1.38
		block(Vector3(x,1.53,0),Vector3(.22,3.06,6.1),Color("#375477"))
		for k in 5: block(Vector3(x-.19,1.54,1.2*k-3),Vector3(.06,3.08,.075),STEEL)
	for s in [2460,2511]:
		mount=route.frame(s)
		block(Vector3(30,20,0),Vector3(1.45,40,1.35),Color("#a64f3b"))
		block(Vector3(21,39,0),Vector3(55,1.66,1.2),YELLOW)
		block(Vector3(12,32,0),Vector3(.1,14,.11),INK)
	for d in [309,2596,3157,4025]:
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
			if side>0 and (city.split_at(s)>0 or city.has_wall(s) or city.school_exit(s) or city.curb_open(s) or absf(s-4193)<22 or absf(s-4315)<12 or absf(s-886)<18): continue
			if side<0 and s>=4257: continue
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
				if (s>880 and s<1280 and (side<0 or s<1070)) or (s>1950 and s<2700 and side<0) or (s>3956 and side>0) or (s>400 and s<720 and side<0):
					shopfront(side,random.randi()%101)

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
		if s==92:
			span(Vector3(-2.09,4.46,.207),Vector3(-1.25,5.32,.207),.068,.08,INK)
			block(Vector3(.29,4.89,0),Vector3(1.2,1.2,.13),BLUE)
			text("횡단보도",Vector3(.29,4.68,.09),.238)
			for k in 4: block(Vector3(.02+k*.18,4.99,.077),Vector3(.1,.29,.018),LINE)
	mount=route.frame(46).translated_local(Vector3(-4,0,0))
	shopfront(-1,2)
	mount=route.frame(80)
	tower(Vector3(-24,0,0),24,27,69,Color("#deded8"))
	for s in [37,54,76]:
		mount=route.frame(s)
		tree_detail(10,5.3)
		tree_detail(15,6.7)

func span(a: Vector3,b: Vector3,w: float,h: float,tint: Color) -> void:
	var parent:=mount
	mount=parent*Transform3D(Basis.looking_at(a.direction_to(b)),(a+b)*.5)
	block(Vector3.ZERO,Vector3(w,h,a.distance_to(b)+.015),tint)
	mount=parent

func canopy(center: Vector3,radius: float,length: float,paint_color: Color,arches:=2) -> void:
	if arches==0:
		var dark:=Color("#273135")
		block(center+Vector3(0,1.48,0),Vector3(radius*2,.19,length-.16),dark)
		block(center+Vector3(0,1.59,0),Vector3(radius*1.89,.054,length-.28),Color("#696767"))
		for j in range(-3,4):
			var z:=j*length*.155
			block(center+Vector3(-.66,-.04,z),Vector3(.084,2.84,.093),dark)
			if j%2==0: block(center+Vector3(.69,-.04,z),Vector3(.089,2.84,.091),dark)
			if abs(j)==2:
				block(center+Vector3(-.66,.06,z),Vector3(.082,1.79,1.84),GLASS)
				block(center+Vector3(-.6,.15,z),Vector3(.037,1.31,.92),LINE)
				for k in 6: block(center+Vector3(-.57,.55-k*.16,z),Vector3(.02,.036,.78),STEEL)
		for y in [.14,.97]:
			block(center+Vector3(-.66,y,0),Vector3(.077,.061,length*.93),dark)
		return
	# Standalone arches have a wider span. At paired stops the roofs are
	# separated by an open section of platform, as on the station approach.
	if center.y<2.0:
		var parent:=mount
		for side in [0] if arches==1 else [-1,1]:
			mount=parent.translated_local(center+Vector3(0,-.29,side*length*.295)).rotated_local(Vector3.UP,PI*.5)
			var r:=length*(.312 if arches==1 else .19)
			for i in 18:
				var a:=PI*i/18.0
				var b:=PI*(i+1)/18.0
				var p:=Vector3(cos(a)*r,sin(a)*2.25,0)
				var q:=Vector3(cos(b)*r,sin(b)*2.25,0)
				span(p,q,radius*2,.08,paint_color)
				for z in [-radius,radius]:
					var shift:=Vector3(0,0,z)
					span(p+shift,q+shift,.13,.14,INK)
			for x in [-r,r]:
				for z in [-radius,radius]: block(Vector3(x,-.71,z),Vector3(.14,1.48,.14),STEEL)
			for x in [-1,0,1]:
				block(Vector3(x*r*.55,.53,0),Vector3(.12,2.84,.11),INK)
			block(Vector3(0,.23,0),Vector3(r*1.08,2.21,.08),Color("#255e61"))
		mount=parent
		return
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
	mount.basis=mount.basis*Basis(Vector3.UP,-.34)
	for z in [-6,8]:
		block(Vector3(-6,6.79,z),Vector3(75,.59,11),Color("#aeaca2"))
		for k in range(-4,5,2):
			block(Vector3(-6,5.88,z+k),Vector3(75,1.47,.54),Color("#617a3d"))
			block(Vector3(-6,5.18,z+k),Vector3(75,.18,1.07),Color("#495839"))
		for x in [-26,-12,9,27]:
			block(Vector3(x,2.65,z),Vector3(1.59,5.3,8),Color("#8a8b84"))
		for side in [-1,1]:
			for x in range(-40,31,3):
				block(Vector3(x,7.86,z+side*5.26),Vector3(.09,1.55,.11),INK)
			for y in [7.46,8.55]: block(Vector3(-6,y,z+side*5.26),Vector3(75,.1,.15),STEEL)
	underpass_signs()
	covered_footbridge()

func underpass_signs() -> void:
	# The two plates face the approaching lanes on the skewed bridge.
	# The station branches off the through arrow, beyond the immediate exit.
	mount=mount.translated_local(Vector3(4.84,5.8,13.64))
	var navy:=Color("#174766")
	for x in [-1.84,1.84]:
		for dx in [-1.26,1.26]:
			block(Vector3(x+dx,0,-.72),Vector3(.116,.13,1.51),STEEL)
		block(Vector3(x,0,0),Vector3(3.65,1.98,.14),navy)
		block(Vector3(x,0,.088),Vector3(3.56,1.89,.045),LINE)
		block(Vector3(x,0,.129),Vector3(3.49,1.82,.046),navy)
	text("서부우회도로",Vector3(-1.84,.57,.18),.455)
	text("병점역",Vector3(-1.13,-.37,.18),.51)
	block(Vector3(-2.96,-.28,.176),Vector3(.119,1,.024),LINE)
	span(Vector3(-2.96,-.67,.176),Vector3(-2.53,-.37,.176),.024,.115,LINE)
	block(Vector3(-2.32,-.37,.176),Vector3(.45,.114,.024),LINE)
	for side in [-1,1]:
		span(Vector3(-2.96,.25,.176),Vector3(-2.96+side*.19,.016,.176),.024,.111,LINE)
		span(Vector3(-2.03,-.37,.176),Vector3(-2.27,-.37+side*.17,.176),.024,.102,LINE)
	# National Route 1 is the separate right turn towards Suwon.
	block(Vector3(1.84,.55,.176),Vector3(2.62,.56,.03),LINE)
	block(Vector3(1.84,.55,.212),Vector3(2.56,.5,.05),Color("#176849"))
	text("수원",Vector3(1.23,.56,.26),.438)
	text("Suwon",Vector3(2.41,.54,.26),.314)
	text("병점구청",Vector3(1.84,-.029,.182),.51)
	block(Vector3(1.84,-.576,.177),Vector3(2.16,.108,.029),LINE)
	for side in [-1,1]:
		span(Vector3(2.91,-.576,.178),Vector3(2.64,-.576+side*.18,.178),.024,.109,LINE)
	block(Vector3(1.73,-.576,.216),Vector3(.86,.551,.055),LINE,0,true)
	block(Vector3(1.73,-.576,.267),Vector3(.786,.489,.059),Color("#163669"),0,true)
	text("1",Vector3(1.73,-.568,.315),.39)
	# Keep the full clearance value visible past the footbridge pier.
	mount=mount.translated_local(Vector3(1.22,0,0))
	block(Vector3(4.96,.33,-.125),Vector3(.114,1.59,.128),STEEL)
	block(Vector3(4.96,-.15,0),Vector3(1.48,1.48,.194),Color("#ba3432"),0,true)
	block(Vector3(4.96,-.15,.103),Vector3(1.175,1.175,.165),LINE,0,true)
	text("4.5m",Vector3(4.96,-.16,.217),.393,INK)
	for side in [-1,1]:
		span(Vector3(4.96,-.15+side*.27,.212),Vector3(4.86,-.15+side*.48,.212),.025,.071,INK)
		span(Vector3(4.96,-.15+side*.27,.212),Vector3(5.06,-.15+side*.48,.212),.025,.071,INK)

func footbridge_height(x: float) -> float:
	# A shallow crown where the two covered walks meet over the road.
	return 7.98-absf(x+2.0)*.039

func covered_footbridge() -> void:
	mount=route.frame(city.bridge-20)
	var concrete:=Color("#8c8882")
	var bronze:=Color("#75513b")
	var wood:=Color("#a37c59")
	var steel:=Color("#6a6f6e")
	for x in [-24,3.41,16]:
		var h:=footbridge_height(x)
		block(Vector3(x,h*.5,0),Vector3(.84,h,1.54),concrete)
		block(Vector3(x,h-.5,0),Vector3(1.18,.51,2.7),steel)
	for x in range(-30,18,2):
		var a:=Vector3(x,footbridge_height(x),0)
		var b:=Vector3(x+2,footbridge_height(x+2),0)
		span(a,b,3.28,.59,concrete)
		span(a+Vector3.UP*2.68,b+Vector3.UP*2.68,3.57,.16,bronze)
		for side in [-1,1]:
			var dz:=Vector3(0,0,1.56*side)
			block(a+dz+Vector3.UP*1.45,Vector3(.095,2.56,.096),steel)
			for h in [.37,1.21,2.54]:
				var rail: Vector3=dz+Vector3.UP*h
				span(a+rail,b+rail,.092,.097,steel)
			for h in [1.51,1.79,2.07,2.35]:
				var slat: Vector3=dz+Vector3.UP*h
				span(a+slat,b+slat,.089,.18,wood)
			for j in range(1,5):
				block(a.lerp(b,j*.2)+dz+Vector3.UP*.83,Vector3(.046,.85,.052),steel)
	# Elevator and stair landing stand on the refuge between carriageways.
	block(Vector3(-8.95,.097,8.32),Vector3(5.96,.27,20.1),concrete)
	var landing:=footbridge_height(-8.53)
	block(Vector3(-8.53,landing,4.7),Vector3(2.73,.57,6.48),concrete)
	for i in 4:
		for side in [-1,1]:
			block(Vector3(-8.53+side*1.31,landing+.91,1.69+i*1.98),Vector3(.086,1.38,.081),steel)
	for side in [-1,1]:
		for y in [.68,1.12,1.55]:
			block(Vector3(-8.53+side*1.31,landing+y,4.7),Vector3(.073,.074,6.44),steel)
	# Individually stepped treads beside the lift, up to the landing.
	for i in 32:
		var y:=.22+(landing+.05)*i/31
		block(Vector3(-10.96,y,15.55-i*.453),Vector3(1.83,.24,.47),concrete)
		if i%3==0:
			for side in [-1,1]:
				block(Vector3(-10.96+side*.87,y+.59,15.55-i*.453),Vector3(.068,1.21,.07),steel)
	for side in [-1,1]:
		var x: float=-10.96+side*.87
		span(Vector3(x,.07,15.55),Vector3(x,landing+.06,1.48),.21,.47,concrete)
		span(Vector3(x,1.38,15.55),Vector3(x,landing+1.46,1.48),.076,.095,steel)
	mount=mount.translated_local(Vector3(-8.53,0,9.29))
	var frame:=Color("#9ba5a1")
	var glass:=Color("#435c5b")
	block(Vector3(0,5.62,0),Vector3(2.84,11.15,2.94),glass)
	for y in [.39,2.66,4.43,6.2,7.97,9.74,11.19]:
		block(Vector3(0,y,0),Vector3(2.98,.079,3.05),frame)
	for x in [-1.46,0,1.46]:
		block(Vector3(x,5.66,1.51),Vector3(.089,11.11,.097),frame)
		for y in [8.41,8.96,9.51]:
			block(Vector3(x*.48,y,1.478),Vector3(1.29,.31,.045),Color("#9baca5"))
	for side in [-1,1]:
		for z in [-1.49,0,1.49]:
			block(Vector3(side*1.46,5.66,z),Vector3(.093,11.11,.094),frame)
		span(Vector3(0,12.08,0),Vector3(side*1.76,11.25,0),3.46,.145,INK)
		span(Vector3(0,11.74,0),Vector3(side*1.47,11.1,0),2.9,.55,glass)
		block(Vector3(side*.48,1.47,1.57),Vector3(.91,2.42,.094),steel)
		block(Vector3(side*.48,1.76,1.63),Vector3(.76,1.33,.055),Color("#243d40"))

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
	# Carry the overhead wires across the side street, with poles on the kerb.
	var poles:=range(3668,4350,31)
	poles[poles.find(4195)]=4210
	poles[poles.find(3823)]=3819
	poles[poles.find(3916)]=3930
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
	mount=route.frame(City.GARAGE_ENTRY-22)
	block(Vector3(23,6,0),Vector3(21,12,48),Color("#dad5cc"))
	for h in [3,6.6,10.2]:
		block(Vector3(12.43,h,0),Vector3(.18,1.65,45),INK)
	block(Vector3(12,7,21),Vector3(1,8,6),BLUE)
	text("P",Vector3(12,7,24.1),3.36,LINE)
	for k in 6:
		roadside_vehicle(Vector3(9,.05,15-k*3.67),1.29,[LINE,STEEL,INK][k%3])

func station() -> void:
	var turn:=route.marks[6]
	# Station forecourt on the left, shop frontage to the right. Keep the
	# opposing lane and the opening between the pedestrian rails unobstructed.
	mount=route.frame(turn-15)
	block(Vector3(-1.8,-.045,-25.5),Vector3(8.1,.073,41),Color("#515456"))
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
		roadside_vehicle(Vector3(k*3.04-6.08,0,-11.6),PI,[STEEL,LINE,INK][k%3])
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
	add_walkers([15,38,252,544.5,1191,1594,2884,3716,3982,4179,4246,4278,4300,4315,4335,4353,4366,route.marks[6],4305,4332])

func add_walkers(locations: Array) -> void:
	for s in locations:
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
		# Reach both pavements before turning back at each side-street crossing.
		var reach:=9.5 if d==544.5 else (7.5 if d==4315 else 5.1)
		var phase:=time*(1.35/reach if reach>6 else .21)
		var along:=d+sin(phase)*reach
		var x:=route.outer(along)+1.42+i*.68
		var height:=.036 if city.curb_open(along) else .16
		var yaw:=0.0 if cos(phase)>0 else PI
		if d==15:
			along=city.walks[0].center
			x=.5+t*1.33+i*.65
			height=.05
			yaw=-PI*.5
			p.visible=t<3.7
		elif d in [4305,4332]:
			# Waiting passenger near the timetable and another walking
			# along the platform, behind the edge of the bus pocket.
			x=-11.28-i*.74
			height=.16
			if i==0:
				along=d
				yaw=-.88
		elif d==route.marks[6]:
			x=-4.5+9*clampf((fposmod(t,25)-i*.9)/7,0,1)
			height=.038
			yaw=-PI*.5
		var path:=city.walks[0].axis if d==15 else route.frame(along)
		if d==route.marks[6]: path=city.square_walk.axis
		p.transform=path.translated_local(Vector3(x,height,0)).rotated_local(Vector3.UP,yaw).scaled_local(Vector3.ONE*info[4])
		var stride:=sin(time*5.7)*.39
		if (d==route.marks[6] and absf(x)>=4.5) or (d in [4305,4332] and i==0): stride=0
		elif d!=15 and d!=route.marks[6]: stride*=minf(1.0,absf(cos(phase))*1.35)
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
				# Around the right turn this tower faced the 866 m speed display.
				var setback:=10.0 if s==769 and side>0 else 0.0
				if side<0 and s>city.bridge-40 and s<city.school:
					x-=56
					h*=.39
				tower(Vector3(x,-3,setback),24,27,h,Color("#b8bec1") if s%4==1 else Color("#d5d1c7"))
	for s in range(2558,3620,12):
		mount=route.frame(s)
		var x:=-29.0 if s<3000 else -25.0
		if s<city.flyover_signal: x=city.return_edge(s)-14.7-city.return_bay(s)
		elif s>city.bridge: x=city.main_edge(s)-22.0
		tree_detail(x,random.randf_range(5,10))
		block(Vector3(x,-.36,0),Vector3(6,3.6,12.25),Color("#687052"))
		if s%24==14:
			block(Vector3(x+3,4.55,0),Vector3(.16,9.1,.17),STEEL)
			block(Vector3(x+4.37,9,0),Vector3(2.9,.14,.18),STEEL)
			block(Vector3(x+5.8,8.92,0),Vector3(.96,.21,.48),INK)
		if (s<2875 or s>city.bridge+105) and absf(s-city.school)>35:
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
	for s in range(4115,4257,6):
		# Both return lanes are live alongside the railway. Keep the fence
		# on the pavement, clear of the bus and of the station access.
		mount=route.frame(s).translated_local(Vector3(route.inner(s)-2.69,0,0))
		var mesh_green:=Color("#3f7458")
		block(Vector3(0,1.29,0),Vector3(.15,2.58,.15),mesh_green)
		for y in [.29,.71,1.13,1.55,2.02,2.49]: block(Vector3(0,y,0),Vector3(.05,.057,6.12),mesh_green)
		for k in 15:
			block(Vector3(0,1.34,k*.4-3),Vector3(.04,2.35,.042),mesh_green)
		# Silver latticework above the green wire mesh beside the railway.
		if s<4160:
			for y in [2.49,4.75]: block(Vector3(0,y,0),Vector3(.075,.083,6.12),STEEL)
			for k in 4:
				var z: float=k*1.5-3
				for sign_dir in [-1,1]:
					span(Vector3(0,2.47,z+.75-.75*sign_dir),Vector3(0,4.78,z+.75+.75*sign_dir),.096,.11,Color("#bac3c2"))
		for x in [-6.85,-8.29,-12.85,-14.29]:
			block(Vector3(x,.18,0),Vector3(.122,.17,6.25),STEEL)
		for i in 5: block(Vector3(-10.45,.055,i*1.2-2.4),Vector3(9.5,.125,.25),Color("#715946"))
		if s%30==5:
			block(Vector3(-2.35,4.38,0),Vector3(.24,8.76,.24),INK)
			for h in [7.98,8.63]: block(Vector3(-10.65,h,0),Vector3(16.7,.14,.14),INK)
			for k in 16:
				var x: float=-2.35-k*1.04
				var rise: float=.325 if k%2 else -.325
				span(Vector3(x,8.3+rise,0),Vector3(x-1.04,8.3-rise,0),.113,.103,INK)
		for x in [-7.55,-13.55]:
			block(Vector3(x,7.75,0),Vector3(.046,.054,6.23),INK)
	for s in [762,964,1141,1369,1748,2450,3622,3712]:
		mount=route.frame(s)
		var x:=route.outer(s)+.97
		block(Vector3(x,3.21,0),Vector3(.18,6.42,.18),YELLOW)
		block(Vector3(x-2,6.32,0),Vector3(4.1,.16,.16),YELLOW)
		block(Vector3(x-3.76,6.02,0),Vector3(.61,.47,.82),Color("#d7c591"))
		block(Vector3(x-3.76,6.02,.44),Vector3(.32,.29,.094),INK)
	for s in [748,872,1180,1370,3678]:
		mount=route.frame(s)
		var x:=route.outer(s)+.44
		block(Vector3(x,1.92,0),Vector3(.128,3.84,.128),STEEL)
		block(Vector3(x,3.25,0),Vector3(2.42,.83,.13),YELLOW)
		text("어린이 보호구역",Vector3(x,3.26,.078),.29,INK)


func show_speed(s: float,v: float) -> void:
	var speed:=absi(roundi(v*3.6))
	for d in speed_displays:
		if absf(s-d)>92: continue
		var panel: Label3D=speed_displays[d]
		panel.text=str(speed)
		panel.modulate=Color("#ff572b") if speed>30 else Color("#56ff99")


func road_details() -> void:
	# The diverging lanes have a painted taper, then a protected nose.
	for j in [city.fork,city.bridge-20]:
		if j==city.fork:
			for k in range(-22,-15,2):
				var s: float=j+k
				var w:=city.exit_offset(s,j)-4.14
				mount=route.frame(s)
				span(Vector3(2.1,.05,0),Vector3(2.1+w,.05,-w*.32),.165,.012,YELLOW)
		mount=route.frame(city.island(j))
		var width:=city.island_width(j)
		block(Vector3(2.11+width*.5,.45,0),Vector3(width,.89,2.8),Color("#e9b546") if j==city.fork else STEEL)
		for k in (7 if j==city.fork else 3):
			var x:=2.25+.46*k
			span(Vector3(x,.08,1.42),Vector3(x+.24,.88,1.42),.17,.045,INK)
		for k in range(0,24 if j==city.fork else 14,2):
			mount=route.frame(city.island(j)+k)
			var base:=minf(width,2.48)
			block(Vector3(2.06+base*.5,.18,0),Vector3(base,.36,2.08),Color("#b4afa5"))
			block(Vector3(2.18,.63,0),Vector3(.11,1.26,.12),STEEL)
			for h in [.6,1.1]: block(Vector3(2.16,h,0),Vector3(.11,.17,2.07),STEEL)
		mount=route.frame(city.island(j)-1).translated_local(Vector3(-.55 if j!=city.fork else 0.0,0,0))
		block(Vector3(3.33,1.47,0),Vector3(.11,2.94,.13),STEEL)
		block(Vector3(3.33,2.52,.08),Vector3(1.08,1.08,.16),BLUE,0,true)
		text("↙",Vector3(3.33,2.52,.185),.79)
		if j==city.fork:
			arrow(j-32,0)
			arrow(j-32,-3.6)
			mount=city.exit_axis(j-18.6,j)
			lane_arrow(0,1)
			mount=city.exit_axis(j-24.1,j)
			for k in range(-4,5):
				block(Vector3(k*.313,.042,0),Vector3(.31,.014,2.06),YELLOW if k%2 else LINE,.17)
		else:
			arrow(j-32,-3.6)
			fork_arrow(j-32,0,1)
			fork_arrow(j-65,0,1)
		mount=Transform3D.IDENTITY
		var start:=city.split_start(j)
		for i in range(int(j+12-start)):
			var s:=start+i
			var a:=route.spot(s,city.exit_offset(s,j)+2.16,.12)
			var b:=route.spot(s+1,city.exit_offset(s+1,j)+2.16,.12)
			span(a,b,.24,.24,Color("#c5bbae"))
	guide_arrows()
	for x in [-3.6,0.0]: arrow(city.bridge+17,x)
	for k in 3:
		surface_text(city.bridge+11-k*3,.73,"병점역"[k],.94)
		surface_text(route.marks[5]+11-k*3,0,"병점역"[k],.94)
	arrow(route.marks[5]+14.5,0)
	# Lane splits beside the exclusive bus road, chevrons around the first bend.
	bus_details()
	for d in range(1028,1190,14):
		mount=route.frame(d).translated_local(Vector3(route.outer(d)-2.14,0,0))
		block(Vector3(2.87,1.47,0),Vector3(.12,2.95,.12),INK)
		block(Vector3(2.87,2.47,0),Vector3(.85,1.24,.13),YELLOW)
		for side in [-1,1]:
			span(Vector3(2.58,2.47,.085),Vector3(3.11,2.47+.5*side,.085),.04,.21,INK)
	for d in [55,76,504,740,1158,1184,1562,1732,1851,2853,3265,3596,3684,3828,4273]:
		diamond(d,0)
		if d in [504,740,1562,1851,2853,3265]: diamond(d,-3.6)
		if d in [1158,1184,1732,3596,3684,3828]: diamond(d,3.6)
		if d==504: diamond(d,-7.2)
	diamond(4152,-7.2)
	for x in [-7.2,-3.6,0]:
		diamond(133.0,x)
		diamond(302,x)
	for x in [-5.4,-1.8]: zigzag(128.5,x,8)
	zigzag(city.school+21,1.8,10)
	zigzag(city.school+69,1.8,6)
	for d in range(183,4350,43):
		if absf(route.signed_distance(d))<22 or city.split_at(d)>0 or not city.paint_clear(d,3.55): continue
		mount=route.frame(d)
		var x:=route.outer(d)-.67
		block(Vector3(x,.025,0),Vector3(.43,.018,.71),INK)
		for k in 7: block(Vector3(x,.037,.1*k-.3),Vector3(.397,.012,.042),STEEL)
		if d%2:
			for r in [.76,.665,.608]:
				block(Vector3(-1.2,.018+r*-.009,3),Vector3(r,.036,r),STEEL if r==.665 else Color("#343537"),0,true)
	for s in [722,866,3697]:
		mount=route.frame(s).translated_local(Vector3(route.outer(s)+1.1,0,0))
		block(Vector3(0,2,0),Vector3(.129,4,.14),YELLOW)
		block(Vector3(0,3.75,0),Vector3(1.46,2.48,.22),YELLOW)
		block(Vector3(0,3.22,.13),Vector3(1.21,.95,.1),Color("#141b1c"))
		if s==722:
			block(Vector3(0,4.34,.18),Vector3(.94,.99,.077),BLUE)
			text("횡단보도",Vector3(0,4.19,.23),.2)
			for i in 4: block(Vector3(i*.163-.25,4.54,.23),Vector3(.084,.26,.019),LINE)
		else:
			block(Vector3(0,4.33,.155),Vector3(.97,.97,.113),BRICK,0,true)
			block(Vector3(0,4.33,.206),Vector3(.8,.8,.094),LINE,0,true)
			text("30",Vector3(0,4.33,.265),.45,INK)
		block(Vector3(0,5.48,0),Vector3(1.52,.62,.11),Color("#273446"))
		for k in 6: block(Vector3(-.723+k*.29,5.48,.07),Vector3(.027,.62,.022),STEEL)
		var panel:=Art.sign_text(world,"0",mount*Vector3(0,3.22,.204),.74,YELLOW)
		panel.basis=mount.basis
		panel.visibility_range_end=90
		speed_displays[s]=panel
