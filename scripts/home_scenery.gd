extends "res://scripts/home_station.gd"

const Inbound = preload("res://scripts/home_route.gd")
const TAR := Color("#525152")
const KERB := Color("#b9b4ab")
const SOIL := Color("#766e5a")
const BUS_PAINT := Color("#398ab0")
var home: Inbound
var exit_arm: Node3D

func build(node: Node3D,path: Route) -> void:
	world=node
	route=path
	city=path
	home=path
	random.seed=30041
	leaves.radius=.5
	leaves.height=1
	leaves.radial_segments=8
	leaves.rings=4
	Art.box(world,Vector3(850,-7.35,-1240),Vector3(3400,.4,4100),SOIL)
	road()
	crossings()
	markings()
	furnish()
	home_station()
	home_district()
	gates()
	add_walkers([49,72,101,168,393,493,710,1122,1850,2038,2225,2708,3015,3121,3591,3796,3872,3965,4125,4360])
	flush()
	groups.clear()

# Keep line ends, the curb and the island edge in the same cross section.
# Cut the longitudinal paint at every zebra and stop bar, including the
# approach to the station where the streets are close together.
func road() -> void:
	var cuts:=home.cut_points.duplicate()
	for j in home.junctions:
		cuts.append(j-13.5)
		cuts.append(j+13.5)
	for start in [2030.0,2748.0]: cuts.append(start)
	cuts.sort()
	var cut:=0
	var s:=-28.0
	while s<home.length+7:
		var e:=s+(1.0 if absf(home.signed_distance(s))<27 else 2.0)
		while cut<cuts.size() and cuts[cut]<=s+.0001: cut+=1
		if cut<cuts.size(): e=minf(e,cuts[cut])
		var mid:=(s+e)*.5
		var open:=not home.clear_of_junction(mid,0)
		var a:=home.inner(s)
		var b:=home.inner(e)
		var c:=home.outer(s)
		var d:=home.outer(e)
		var m:=home.median(s)
		var n:=home.median(e)
		strip(s,e,a-.15,c+.15,0,TAR,b-.15,d+.15)
		if home.red_surface(mid) and not open:
			strip(s,e,m+.12,c-.09,.006,Color("#854941"),n+.12,d-.09)
		if not open:
			sidewalk(s,e,c,d,1)
			if not home.service_road(mid): sidewalk(s,e,a,b,-1)
		if not open and home.paint_clear(mid):
			strip(s,e,m-.082,m+.082,.022,YELLOW,n-.082,n+.082)
			strip(s,e,c-.27,c-.13,.022,YELLOW,d-.27,d-.13)
			if not home.service_road(mid): strip(s,e,a+.11,a+.26,.022,YELLOW,b+.11,b+.26)
			if home.bus_lane(mid):
				for side in [-1,1]:
					if not home.bus_blue(mid,side): continue
					var x:=home.bus_edge_x(s,side)
					var y:=home.bus_edge_x(e,side)
					var half:=Inbound.BUS_LINE_HALF_WIDTH
					strip(s,e,x-half,x+half,.023,BUS_PAINT,y-half,y+half)
			if (mid>=870 and mid<1062) or (mid>=2095 and mid<2158):
				strip(s,e,-.22,.22,.014,Color("#bc7d86"))
			if mid>=41 and mid<82:
				strip(s,e,1.62,1.76,.022,LINE)
				strip(s,e,1.94,2.08,.022,LINE)
		s=e
	finish_surface()
	for i in range(42,82,3):
		if not home.paint_clear(i,.75): continue
		mount=home.frame(i)
		block(Vector3(1.85,.38,0),Vector3(.084,.76,.09),Color("#d76221"))
		for y in [.48,.66]: block(Vector3(1.85,y,0),Vector3(.092,.066,.096),LINE)
	for i in range(88,4314,8):
		for line: float in [-1.8,1.8,5.4]:
			if home.home_divider(i,line) and home.paint_clear(i,2) and home.clear_of_junction(i,2):
				paint(i,line,.135,3.75,LINE)
		if home.service_road(i) or not home.rail_clear(i,2): continue
		var x:=home.median(i)-Route.LANE*(2.0 if home.bus_lane(i) else 1.0)-home.bus_widen(i,-1)
		while x>home.inner(i)+1.6:
			paint(i,x,.135,3.75,LINE)
			x-=Route.LANE

func sidewalk(s: float,e: float,a: float,b: float,sign_x: int) -> void:
	var left:=minf(0,sign_x*4.4)
	var right:=maxf(0,sign_x*4.4)
	strip(s,e,a+left,a+right,.155,Color("#a1978a"),b+left,b+right)
	strip(s,e,a+left*13,a+right*13,-.17,SOIL,b+left*13,b+right*13)
	var p:=home.spot(s,a+sign_x*.06,.081)
	var q:=home.spot(e,b+sign_x*.06,.081)
	mount=Transform3D.IDENTITY
	span(p,q,.21,.162,KERB)

func crossings() -> void:
	for w in home.walks: zebra(w)
	for j in home.junctions:
		if home.crossing_only(j): continue
		var index:=home.marks.find(j)
		var bend:=home.signal_turns.has(index)
		var major:=index==3
		var reach:=26.0 if major else 15.0
		if bend:
			# Continue both straight arms of the turn, on their own axes.
			var approach:=home.frame(j-reach).translated_local(Vector3(0,0,-reach))
			var exit:=home.frame(j+reach).translated_local(Vector3(0,0,reach))
			if index!=0: branch(approach,home.inner(j-reach),home.outer(j-reach),1)
			if index!=6: branch(exit,home.inner(j+reach),home.outer(j+reach),-1)
			if index==0:
				mount=home.frame(0)
				for x in 12:
					block(Vector3(x-5.5,.012,-31.5),Vector3(.5,.021,3.35),LINE)
			else: continuation(approach,j)
			if major:
				# Turning across a central busway. Extend only the broken
				# outer boundary, from after the near crossing to before the far one.
				mount=Transform3D.IDENTITY
				var pts:=PackedVector3Array()
				for k in 95: pts.append(home.spot(j-23.5+k*.5,1.8,.03))
				dash_path(pts,3.4,1.6)
		else:
			mount=home.frame(j)
			var width:=19.6 if j in [1476.0,2178.0,3530.0,4026.0] else 12.5
			block(Vector3(0,-.112,0),Vector3(136,.194,width),TAR)
			for side in [-1,1]:
				var edge:=home.outer(j) if side>0 else home.inner(j)
				var x: float=edge+side*27
				for q in [-1,1]:
					block(Vector3(x,.028,q*(width*.5+1.37)),Vector3(50,.22,2.6),KERB)
				block(Vector3(x,.001,0),Vector3(49,.018,.15),YELLOW)
				for k in int(width):
					block(Vector3(edge+side*3,.012,k-width*.5+.6),Vector3(3.1,.015,.45),LINE)
				if not home.service_road(j):
					tower(Vector3(side*87,-1,0),28,22,random.randf_range(19,51),Color("#b8b2a6"))

func branch(axis: Transform3D,left: float,right: float,side: int) -> void:
	mount=axis
	block(Vector3((left+right)*.5,-.128,-29*side),Vector3(right-left,.21,89),TAR)
	for x in [left,right]:
		block(Vector3(x,.004,-42*side),Vector3(.15,.018,52),YELLOW)
		block(Vector3(x+signf(x)*1.62,.051,-42*side),Vector3(3.08,.19,52),KERB)
	for i in range(18,67,8):
		var x:=1.8
		while x<right-1.2:
			block(Vector3(x,.004,-i*side),Vector3(.13,.018,3.6),LINE)
			x+=3.6

# The player can look past the turn in both mirrors. Extend the far arm
# with its own lane paint, pavement, tree line and distant facades.
func continuation(axis: Transform3D,j: float) -> void:
	var school:=j==4424
	var left:=home.inner(j-30)
	var right:=home.outer(j-30)
	var center:=home.median(j-30)
	mount=axis
	block(Vector3(0,-.48,-43),Vector3(189,.67,123),SOIL)
	block(Vector3((left+right)*.5,-.146,-96),Vector3(right-left,.23,49),TAR)
	block(Vector3(center,.009,-65),Vector3(.17,.02,96),YELLOW)
	for edge: float in [left,right]:
		var direction:=signf(edge)
		var x:=edge+direction*1.4
		block(Vector3(x,.023,-92),Vector3(3.18,.22,54),KERB)
		for k in range(22,119,8):
			mount=axis.translated_local(Vector3(x,0,-k))
			if k>46 or (school and direction>0):
				hd_pine(Vector3(direction*.51,.1,0),6.24+sin(k)*1.27)
			if k%24==6:
				block(Vector3(0,4.11,0),Vector3(.135,8.22,.135),STEEL)
				block(Vector3(-direction*.82,8.25,0),Vector3(1.73,.14,.27),STEEL)
		mount=axis
		if j==3842:
			hd_shop_row(axis,x,direction)
		else:
			for k in range(2):
				var pos:=Vector3(x+direction*(17+k*7),-.21,-71-k*33)
				tower(pos,22,19,49+k*13,Color("#c3bdb0"))
				hd_pine(pos+Vector3(-direction*12,0,10),8)
		mount=axis
	if j==4424:
		block(Vector3(4,.04,-7),Vector3(3.75,.18,24),KERB)
		for i in range(0,24,3):
			block(Vector3(3,.683,-i),Vector3(.105,1.38,.105),YELLOW)
			for y in [.58,1.34]: block(Vector3(3,y,-i),Vector3(.082,.095,3.1),YELLOW)
			hd_pine(Vector3(6.9,.1,-i-3),7.3+i%3)
	elif j==3842 or j==4321:
		for i in range(-5,6):
			block(Vector3(i+.16,.017,-19),Vector3(.48,.02,3.45),LINE)
	for i in range(-1,2):
		tower(Vector3(i*31,-.32,-146-abs(i)*11),24,18,38+13*i,Color("#b6bec0"))

func hd_shop_row(axis: Transform3D,x: float,direction: float) -> void:
	for k in 3:
		mount=axis.translated_local(Vector3(x+direction*13,0,-37-k*20))
		tower(Vector3.ZERO,15,19.5,13.6+k*3.7,Color("#bbad9e"))
		block(Vector3(0,3.47,9.83),Vector3(14.72,6.92,.24),GLASS)
		for f in range(-7,8,2): block(Vector3(f,3.51,9.99),Vector3(.14,7,.18),KERB)
		block(Vector3(0,4,10.1),Vector3(14.9,1.47,.33),[BLUE,BRICK,INK][k])
		text(["부동산","약국","안경"][k],Vector3(0,4,10.31),.92)
	mount=axis

func markings() -> void:
	for j in home.lights:
		var s:=home.stop_line(j)-10
		var index:=home.marks.find(j)
		var turn:=signi(home.signal_turns.get(index,0))
		if turn and index==6: fork_arrow(s,0,turn)
		elif turn: arrow(s,0,turn)
		else: arrow(s,0)
		if home.outer(s)>5: arrow(s,3.6)
		if home.outer(s)>8: fork_arrow(s,7.2,1)
		if home.home_divider(s,-1.8): arrow(s,-3.6)
		if s>70 and j!=4424 and home.clear_of_junction(s-19,2): diamond(s-19,0)
	for zone in home.speed_zones:
		var s:=maxf(105,zone.x)
		if not home.clear_of_junction(s,1): s+=23
		speed_board(s,int(zone.y))
		surface_text(s+7,0,str(int(zone.y)),1.04)
	for s in [630,793,3382,3468,4370]:
		surface_text(s,0,"어린이",.63)
		surface_text(s+4,0,"보호구역",.61)
	mount=home.mast_axis(4424)
	block(Vector3(-2.34,5.5,.09),Vector3(.94,.94,.175),BRICK,0,true)
	block(Vector3(-2.34,5.5,.181),Vector3(.78,.78,.154),LINE,0,true)
	text("30",Vector3(-2.34,5.5,.286),.395,INK)
	for s in [603,1037,3556,4351]:
		mount=home.frame(s)
		var w:=home.outer(s)-home.median(s)
		for k in int(w/.65):
			block(Vector3(home.median(s)+.63+k*.65,.024,0),Vector3(.65,.02,2.32),LINE if k%2 else YELLOW,.26)
	for s in [2057,2261,2421,2684]:
		surface_text(s,home.median(s)+1.8,"버스",.72)
		surface_text(s+4,home.median(s)+1.8,"전용",.72)
	signboard(697,"↑   동탄      10용사로","병점중앙로   |   Dongtan")
	signboard(1370,"↑  10용사로    병점중앙로  →","지상 차로   |   Surface road")
	signboard(2663,"←  동탄공원로    동탄역  ↑","마당뫼사거리   |   10용사로")
	signboard(2932,"↑  동탄고등학교   센트럴파크  →","동탄공원로   |   Dongtangongwon-ro",8.65)
	signboard(3474,"← 한마음초교  ↑ 수원   센트럴파크 →","숲속초교사거리   |   숲속초등학교",9.48)
	signboard(3799,"↑  수원 · 용인   오산 · 기흥동탄IC →","은행사거리   |   동탄지성로",9.42)

func furnish() -> void:
	for s in range(42,4410,3):
		if not home.rail_clear(s,1.57): continue
		mount=home.frame(s)
		var x:=home.median(s)
		if home.center_posts(s):
			block(Vector3(x,.39,0),Vector3(.08,.78,.085),Color("#de6a26"))
			for y in [.52,.68]: block(Vector3(x,y,0),Vector3(.093,.074,.095),LINE)
		elif home.center_rail(s) or (home.service_road(s) and (s<1548 or s>=1816)):
			block(Vector3(x,.44,0),Vector3(.099,.88,.097),STEEL)
			mount=Transform3D.IDENTITY
			for y in [.41,.82]:
				span(home.spot(s-1.5,home.median(s-1.5),y),home.spot(s+1.5,home.median(s+1.5),y),.104,.092,STEEL if y<.8 else KERB)
	for s in range(104,4408,27):
		if not home.clear_of_junction(s,6) or (s>=3281 and s<=3319) or (s>981 and s<1064): continue
		mount=home.frame(s)
		var edge:=home.outer(s)+.86
		block(Vector3(edge,4.34,0),Vector3(.125,8.68,.125),STEEL)
		span(Vector3(edge,8.56,0),Vector3(edge-1.74,9.19,0),.096,.095,STEEL)
		block(Vector3(edge-2.09,9.2,0),Vector3(.98,.115,.38),INK)
		block(Vector3(edge-2.12,9.12,0),Vector3(.76,.064,.33),LINE)
		if s>250 and s<4280 and not (s>3800 and s<4030) and not (s>=840 and s<975):
			tree_detail(edge+2.41,5.7+sin(s))
		if s>420 and not home.service_road(s): tree_detail(home.inner(s)-2.74,6.15)
	for j in Inbound.JUNCTION_NAMES:
		mount=home.mast_axis(j).translated_local(Vector3(1.36,6.48,0))
		block(Vector3.ZERO,Vector3(3.38,.74,.14),LINE)
		block(Vector3(0,0,.04),Vector3(3.31,.68,.13),Color("#194e75"))
		text(Inbound.JUNCTION_NAMES[j],Vector3(0,0,.13),.39)

func arm(s: float,side: int) -> Node3D:
	mount=home.frame(s)
	var x:=2.28 if side>0 else -1.92
	block(Vector3(x,.58,0),Vector3(.45,1.16,.47),STEEL)
	block(Vector3(x,1.04,.26),Vector3(.29,.096,.078),MINT)
	var post:=Node3D.new()
	world.add_child(post)
	post.transform=mount.translated_local(Vector3(x,1.14,0))
	var hinge:=Node3D.new()
	post.add_child(hinge)
	Art.box(hinge,Vector3(-side*2,0,0),Vector3(4,.15,.14),LINE)
	for i in 5: Art.box(hinge,Vector3(-side*(.4+i*.8),0,0),Vector3(.36,.16,.155),BRICK)
	return hinge

func gates() -> void:
	exit_arm=arm(5,1)
	boom=arm(4439,-1)
	mount=home.frame(home.length)
	block(Vector3(0,.014,1),Vector3(3.45,.018,10),Color("#337c70"))
	for x in [-1.78,1.78]: block(Vector3(x,.028,1),Vector3(.14,.024,10.16),MINT)
	for z in [-4,6]: block(Vector3(0,.028,z),Vector3(3.66,.024,.16),MINT)
	block(Vector3(0,1.23,-4.55),Vector3(2.68,.85,.127),INK)
	for x in [-1,1]: block(Vector3(x,.61,-4.55),Vector3(.086,1.19,.11),STEEL)
	text("정차",Vector3(0,1.23,-4.464),.5,MINT)
