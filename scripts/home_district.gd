extends "res://scripts/course_scenery.gd"

const Inbound = preload("res://scripts/home_route.gd")

# The return drive leaves 10용사로 at the tyre shops. The school, park
# bridge, retail streets and final right turn are on a different road.
const HD_BASALT := Color("#484946")
const HD_SAND := Color("#c4b8a4")
const HD_BRASS := Color("#cc9a37")
const HD_PINE := Color("#334c40")
const HD_SMOKE := Color("#30404a")
const HD_MARINE := Color("#2f6667")

func home_district() -> void:
	hd_boulevard()
	hd_high_school()
	hd_retail()
	hd_park()
	hd_gate()
	hd_bridge()

func hd_side(s: float,side: int,setback: float) -> Transform3D:
	var edge:=route.outer(s) if side>0 else route.inner(s)
	return route.frame(s).translated_local(Vector3(edge+side*setback,0,0))

# Leave the origin at the shop entrance for individual awnings and signs.
# The side facing approaching traffic has windows and signs of its own.
func hd_store(s: float,side: int,width: float,levels: int,name_str: String,brand: Color,upper:="",setback:=6.6) -> void:
	mount=hd_side(s,side,setback).rotated_local(Vector3.UP,-side*PI*.5)
	# Keep masonry vertical on the slope. A plinth closes the gap down
	# to the terrain at the back of the shop.
	mount.basis=Basis.looking_at(mount.basis.z*Vector3(-1,0,-1))
	var front:=mount
	var height:=levels*3.34+1.04
	var tint: Color=[HD_SAND,Color("#9f9289"),Color("#a88775"),Color("#bcbfc1"),Color("#ddd8cc")][int(s)%5]
	var base:=maxf(.6,mount.origin.y+.5)
	block(Vector3(0,-base*.5,-6.56),Vector3(width,base+.14,16.87),HD_BASALT)
	block(Vector3(0,height*.5-.1,-7.5),Vector3(width,height+.2,15),tint)
	block(Vector3(0,height,-7.5),Vector3(width+.47,.35,15.55),tint.darkened(.26))
	block(Vector3(-width*.21,height+.94,-8),Vector3(width*.31,2,5.2),STEEL)
	for side_wall in [false,true]:
		var w:=width
		if side_wall:
			w=15
			mount=front.translated_local(Vector3(side*width*.5,0,-7.5)).rotated_local(Vector3.UP,side*PI*.5)
		var cols:=ceili(w/1.9)
		for k in levels:
			var y:=1.88+k*3.34
			var glass:=HD_SMOKE if k==0 else GLASS.lightened(.07*((int(s)+k)%3))
			block(Vector3(0,y,.053),Vector3(w-.44,2.67,.124),glass)
			block(Vector3(0,y+.64,.14),Vector3(w-.4,.056,.09),STEEL)
			block(Vector3(0,y-1.3,.13),Vector3(w-.36,.12,.34),tint.darkened(.2))
			for col in range(1,cols):
				var x:=w*(float(col)/cols-.5)
				block(Vector3(x,y,.142),Vector3(.079,2.66,.08),tint)
				if (col+3*k+int(s))%7==0:
					block(Vector3(x+.41,y+.021,.13),Vector3(.68,1.1,.025),Color("#819191"))
		for direction in [-1,1]:
			block(Vector3(direction*(w*.5-.19),height*.5,.096),Vector3(.39,height,.27),tint)
		var sign_width:=w-.22
		block(Vector3(0,3.5,.283),Vector3(sign_width,1.09,.43),brand)
		text(name_str,Vector3(0,3.5,.53),minf(.81,(sign_width-.5)/maxi(name_str.length(),1)))
		if not upper.is_empty() and levels>1:
			var upper_tint:=HD_SMOKE if int(s)%2 else Color("#416257")
			block(Vector3(0,6.86,.286),Vector3(sign_width*.92,1.07,.41),upper_tint)
			text(upper,Vector3(0,6.86,.528),minf(.72,(sign_width*.87)/upper.length()),Color("#f1dfb5"))
	mount=front
	for x in [-.94,.94]:
		block(Vector3(x,1.6,.22),Vector3(.076,2.72,.09),STEEL)
		block(Vector3(x*.19,1.36,.278),Vector3(.043,.57,.079),LINE)
	block(Vector3(0,.135,.59),Vector3(3.42,.28,1.47),HD_BASALT)
	block(Vector3(0,2.92,.57),Vector3(width-.16,.105,1.32),tint.darkened(.14))
	var blade:=Vector3(side*(width*.5-.68),5.57,1.02)
	block(blade,Vector3(.39,3.13,1.54),LINE)
	block(blade,Vector3(.425,3,1.42),brand)
	var blade_name: String={"GS25":"GS25","A TWOSOME PLACE":"카페","GOLFZON":"골프","LOTTE":"롯데",
		"MEGA   COFFEE":"커피","LIVING":"가구","OOZY COFFEE":"커피","WE    사무":"사무실"}.get(name_str,name_str.replace(" ","").left(3))
	text("\n".join(blade_name.split("")),blade+Vector3(side*.24,0,0),.56,LINE,side*PI*.5)

func hd_flat(s: float,side: int,h: float,setback:=27.0,width:=26.0) -> void:
	mount=hd_side(s,side,setback).rotated_local(Vector3.UP,-side*.38)
	mount.basis=Basis.looking_at(mount.basis.z*Vector3(-1,0,-1))
	var cream: Color=[Color("#dbd8ca"),Color("#b8b3a7"),Color("#d6c9ba"),Color("#c8c6be")][int(s)%4]
	tower(Vector3(0,-.28,0),width,16,h,cream)
	var stone:=cream.darkened(.28)
	for x in [-width*.38,width*.38]:
		block(Vector3(x,h*.5,8.09),Vector3(.66,h,.31),stone)
		block(Vector3(x,h-.9,8.26),Vector3(4.47,2.22,.4),cream)
	block(Vector3(-side*(width*.5+.25),h*.49,3.55),Vector3(.84,h*.98,2.94),stone)
	var depth:=7.43 if setback>45 else .47
	block(Vector3(0,(6.83-depth-mount.origin.y)*.5,0),Vector3(width+.48,6.83+depth+mount.origin.y,16.3),stone)
	block(Vector3(0,h-1.26,0),Vector3(width+.55,.57,16.95),stone)

# The narrow towers visible beyond both the tyre shops and Central Park
# have a raised lantern with four pale ribs instead of a flat roof.
func hd_crown(s: float,side: int,h: float,setback: float) -> void:
	hd_flat(s,side,h,setback,17.7)
	var ledge:=Color("#cec9bd")
	for x in [-8.37,8.37,-3.37,3.37]:
		block(Vector3(x,h*.5,8.65),Vector3(1.02,h+1,.94),ledge)
	for k in 5:
		block(Vector3(0,h-1.8-k*2.3,0),Vector3(18.71,.69,17.91),ledge)
	block(Vector3(0,h+3.9,0),Vector3(9.6,8.6,9.6),HD_BASALT)
	for x in [-5,5]:
		for z in [-5,5]:
			block(Vector3(x,h+4,z),Vector3(1.9,8.4,1.9),ledge)
	for z in [-4.87,4.87]:
		block(Vector3(0,h+3.8,z),Vector3(1.74,8.33,.41),ledge)
	block(Vector3(0,h+8.37,0),Vector3(14.38,1.08,14.38),ledge)
	block(Vector3(0,h+9,0),Vector3(12.94,.36,12.94),HD_BASALT)

func hd_pine(at: Vector3,h: float) -> void:
	var trunk:=Color("#624f3d")
	block(at+Vector3.UP*h*.4,Vector3(.31,h*.82,.31),trunk)
	for k in 4:
		var a:=k*2.4+h
		var p:=at+Vector3(cos(a)*1.34,h*(.65+.085*k),sin(a)*1.4)
		span(at+Vector3.UP*h*.54,p,.15,.16,trunk)
		block(p,Vector3(4.47,2.3,3.59),HD_PINE.lightened(k*.027),a,true)

func hd_wood(a: int,b: int,side: int,margin:=8.1) -> void:
	for s in range(a,b,5):
		mount=hd_side(s,side,margin)
		var lift:=.28+.81*sin(s*.048)*sin(s*.048)
		block(Vector3(side*4.68,lift*.5-.11,0),Vector3(10,lift+.16,5.38),Color("#786449"))
		block(Vector3(side*.18,lift*.43,0),Vector3(1.91,lift+.7,6.74),Color("#756342"),0,true)
		hd_pine(Vector3(side*(1.38+s%6),lift*.77,0),7.53+s%7)

# Two sheltered stops on each carriageway. Trace the blue-line taper
# at both ends so the boarding edge never projects into the through lane.
func hd_stop(a: int,b: int,at: float,side: int,arches: int) -> void:
	var curb:=Color("#aaa59b")
	for d in range(a,b,2):
		var s:=d+1.0
		var x:=city.bus_edge_x(s,side)
		var width:=city.bus_widen(s,side)
		if width<.48: continue
		mount=route.frame(s).translated_local(Vector3(x+side*width*.5,0,0))
		block(Vector3(0,.143,0),Vector3(width-.18,.26,2.04),curb)
		block(Vector3(-side*(width*.5-.28),.279,0),Vector3(.21,.022,2.04),HD_BRASS)
		var z:=side*(width*.5-.18)
		block(Vector3(z,.77,-.96),Vector3(.106,1.11,.102),STEEL)
		for y in [.55,1.27]:
			block(Vector3(z,y,0),Vector3(.084,.081,2.04),STEEL)
		if width>1.86 and absf(s-at)<10:
			block(Vector3(z,.87,0),Vector3(.079,.54,1.94),HD_MARINE)
	var edge:=city.bus_edge_x(at,side)
	var center:=(edge-1.8)*.5 if side>0 else edge-1.1
	mount=route.frame(at).translated_local(Vector3(center,0,0))
	canopy(Vector3(0,1.95,0),.86,17.4 if arches==2 else 12.6,Color("#27575a"),arches)
	for sign_z in [-5.1,5.1] if arches==2 else [0.0]:
		var seat:=Vector3(-side*.24,.73,sign_z)
		block(seat,Vector3(.42,.084,2.61),HD_SAND)
		for off in [-.81,.81]:
			block(seat+Vector3(0,-.21,off),Vector3(.096,.48,.1),STEEL)
	var sign_pos:=Vector3(side*.56,0,side*10.4)
	block(sign_pos+Vector3.UP*1.87,Vector3(.104,3.45,.11),STEEL)
	block(sign_pos+Vector3.UP*2.97,Vector3(.62,1.35,.12),HD_MARINE)
	text("BUS",sign_pos+Vector3(0,3.22,.082),.25)
	block(sign_pos+Vector3(0,2.8,.08),Vector3(.53,.36,.055),LINE)

func hd_crane() -> void:
	for s in range(1912,2025,5):
		mount=hd_side(s,-1,5.6)
		block(Vector3(0,1.39,0),Vector3(.24,2.83,5.12),Color("#ced1cb"))
		block(Vector3(.14,.47,0),Vector3(.075,.21,5.12),HD_MARINE)
		block(Vector3(.12,1.42,2.43),Vector3(.14,2.90,.093),STEEL)
	mount=hd_side(1968,-1,32).rotated_local(Vector3.UP,.51)
	for z in [-.73,.73]:
		for x in [-.73,.73]:
			block(Vector3(x,21,z),Vector3(.19,42,.19),HD_BRASS)
		for k in 16:
			var y:=2.6*k
			var x:=.73 if k%2 else -.73
			span(Vector3(x,y,z),Vector3(-x,y+2.6,z),.14,.14,HD_BRASS)
		for y in [35,36.4]:
			block(Vector3(7.5,y,z),Vector3(46,.24,.22),HD_BRASS)
		for k in 23:
			var y:=35.0 if k%2 else 36.4
			span(Vector3(k*2-15.5,y,z),Vector3(k*2-13.5,71.4-y,z),.11,.12,HD_BRASS)
	for x in [-14,28]:
		span(Vector3(0,41.8,0),Vector3(x,36.47,0),.078,.084,HD_BASALT)
	block(Vector3(-13,34.57,0),Vector3(4,2.2,2.1),STEEL)
	block(Vector3(1.61,34.27,0),Vector3(1.7,1.89,2.21),GLASS)
	block(Vector3(22,27,0),Vector3(.046,16,.043),INK)
	block(Vector3(22,18.97,0),Vector3(.52,.77,.55),HD_BRASS)

func hd_tyres() -> void:
	hd_store(2739,1,26,2,"타이어프로",BRICK,"동탄신도시점",8.8)
	var front:=mount
	mount=front.translated_local(Vector3(13.37,0,-7.54)).rotated_local(Vector3.UP,PI*.5)
	block(Vector3(0,4.28,.09),Vector3(15.39,8.54,.48),LINE)
	block(Vector3(0,8.65,.15),Vector3(15.39,4.07,.59),BRICK)
	text("TIRE PRO",Vector3(0,8.67,.5),2.23)
	text("타이어프로",Vector3(0,5.17,.39),1.72,INK)
	text("동탄신도시점",Vector3(0,3.03,.39),1.53,BRICK)
	mount=front
	for x in [-7,0,7]:
		block(Vector3(x,1.79,.51),Vector3(6.44,3.07,.59),Color("#272724"))
		block(Vector3(x,3.07,.87),Vector3(6.33,.23,.33),HD_BRASS)
		for k in 4:
			block(Vector3(x-2,.42+.33*k,1.38),Vector3(1.07,.36,1.07),Color("#282728"),0,true)
	# Across the junction the orange tyre centre faces the approach.
	mount=route.frame(2750).translated_local(Vector3(23.6,0,-61))
	block(Vector3(0,4,-8),Vector3(25,8,16),HD_BASALT)
	block(Vector3(0,7.1,.13),Vector3(25.4,2.68,.37),Color("#cb6327"))
	text("타 이 어 마 트",Vector3(0,7.14,.34),1.75)
	block(Vector3(0,4.63,.17),Vector3(24.7,1.8,.32),BLUE)
	text("MICHELIN",Vector3(0,4.68,.37),1.09)
	for x in [-8,0,8]:
		block(Vector3(x,1.79,.18),Vector3(7.37,3.51,.43),INK)
		block(Vector3(x,3.57,.51),Vector3(7.9,.18,1.34),HD_BRASS)

# 24 +42 to +58. Gabled corner, building site and red-brick church.
func hd_corner() -> void:
	hd_store(1928,1,22,3,"GS25",Color("#227377"),"공인중개사")
	var front:=mount
	mount=front.translated_local(Vector3(11,0,-7.5)).rotated_local(Vector3.UP,PI*.5)
	var ochre:=Color("#b4875e")
	for k in 8:
		block(Vector3(0,11+k*.381,-7.49),Vector3(15-k*1.87,.4,15.1),ochre)
	for side in [-1,1]:
		span(Vector3(0,14.23,-7.49),Vector3(side*8.16,10.96,-7.49),15.89,.38,HD_BASALT)
	block(Vector3(0,2.41,.62),Vector3(14.76,3.24,.21),BLUE)
	text("부동산  공인중개사",Vector3(0,2.93,.77),1.04,Color("#e4d376"))
	for i in 5:
		for j in 2:
			block(Vector3(i*2.82-5.67,1.36+j*.46,.738),Vector3(2.36,.22,.045),HD_SAND)
	mount=front
	block(Vector3(-6.64,2.87,.99),Vector3(8.45,.27,1.76),Color("#dc762a"))
	# The off-white block opposite has a nearly blind end wall.
	mount=hd_side(1933,-1,11).rotated_local(Vector3.UP,PI*.5)
	block(Vector3(0,8,-9),Vector3(25,17,18),Color("#cfcbbf"))
	block(Vector3(8.4,8.22,.17),Vector3(4.68,17.28,1.21),Color("#716c61"))
	for k in 4:
		var y:=k*3.79+2.63
		block(Vector3(-2.8,y,.117),Vector3(15.64,2.63,.26),GLASS)
		for col in range(-10,6,2):
			block(Vector3(col,y,.27),Vector3(.12,2.66,.138),STEEL)
		block(Vector3(-2.8,y+.4,.27),Vector3(15.65,.076,.081),STEEL)
	mount=hd_side(2012,1,18.3).rotated_local(Vector3.UP,-PI*.5)
	var brick:=Color("#9a543d")
	var trim:=Color("#6e4233")
	block(Vector3(0,9.7,-9),Vector3(35,20.4,18),brick)
	block(Vector3(0,19.95,-9),Vector3(35.27,.41,18.46),trim)
	block(Vector3(0,9.17,.2),Vector3(6.12,18.62,.79),GLASS)
	for y in range(3,19,2): block(Vector3(0,y,.64),Vector3(6.31,.098,.1),HD_SMOKE)
	block(Vector3(0,3.74,1.97),Vector3(8.01,.43,4.48),HD_SAND)
	for x in [-11,-8,-5,5,8]:
		block(Vector3(x,9.71,.27),Vector3(.48,19.9,.77),trim)
		block(Vector3(x-1.46,10.46,.056),Vector3(1.13,14.45,.23),HD_SMOKE)
		for k in 5: block(Vector3(x-1.46,4.23+k*2.95,.17),Vector3(1.13,.16,.11),trim)
	var spire:=mount.translated_local(Vector3(14.08,0,-1.9))
	mount=spire
	block(Vector3(0,13,0),Vector3(7.51,27,7.51),brick)
	for i in 4:
		mount=spire.rotated_local(Vector3.UP,i*PI*.5)
		for k in 6:
			var y:=4.3+k*3.77
			for x in [-1.78,1.78]:
				block(Vector3(x,y,3.79),Vector3(.89,1.66,.16),HD_SMOKE)
				block(Vector3(x,y+.83,3.79),Vector3(.89,.84,.17),HD_SMOKE,0,true)
				block(Vector3(x,y-.66,3.88),Vector3(.91,.085,.07),STEEL)
		block(Vector3(0,26.44,3.81),Vector3(7.8,.33,.42),trim)
		block(Vector3(0,28.16,1.49),Vector3(3.14,3.47,.37),brick)
		block(Vector3(0,28.17,1.72),Vector3(.71,1.65,.13),HD_SMOKE)
	mount=spire
	for k in 10:
		var w:=3.6-.35*k
		block(Vector3(0,30+k*.69,0),Vector3(w,.78,w),HD_BRASS)
	block(Vector3(0,37.41,0),Vector3(.12,2.56,.12),HD_BRASS)
	block(Vector3(0,37.83,0),Vector3(1.36,.14,.13),HD_BRASS)

# Utility lines are suspended along the commercial side of the boulevard.
func hd_cables(a: int,b: int) -> void:
	var last:=Vector3.ZERO
	for d in range(a,b,29):
		mount=hd_side(d,1,4.05)
		block(Vector3(0,5.56,0),Vector3(.27,11.36,.27),Color("#8b8378"))
		for y in [8.41,10.52]:
			block(Vector3(0,y,0),Vector3(2.38,.13,.13),HD_BASALT)
			for x in [-.92,.92]:
				block(Vector3(x,y+.19,0),Vector3(.1,.34,.1),HD_BASALT)
		if d%3==0:
			block(Vector3(.38,7.18,0),Vector3(.65,1.58,.77),STEEL)
			for k in 4:
				block(Vector3(.38,6.63+k*.31,0),Vector3(.71,.06,.83),HD_SMOKE)
		var p:=mount.origin
		mount=Transform3D.IDENTITY
		if d>a:
			for run in [Vector3(.79,10.8,0),Vector3(-.79,10.8,0),Vector3(.6,8.66,0)]:
				var offset: Vector3=route.right(d)*run.x+Vector3.UP*run.y
				var first:=last+offset
				var half:=(last+p)*.5+offset-Vector3.UP*.43
				span(first,half,.033,.032,HD_SMOKE)
				span(half,p+offset,.033,.032,HD_SMOKE)
		last=p

func hd_boulevard() -> void:
	hd_corner()
	hd_crane()
	hd_cables(1926,2115)
	hd_cables(2358,2753)
	for d in [1946,1987,2080,2122,2213,2264,2307,2366,2428,2498,2575,2620,2677,2725]:
		hd_flat(d,1,34+d%33,39+d%10,24+d%8)
	for d in [2054,2111,2219,2273,2311,2366,2414,2456,2503,2574,2637,2688]:
		hd_flat(d,-1,43+d%34,81+d%16,31+d%10)
	for s in range(2224,2743,9):
		if absf(route.signed_distance(s))<16 and not city.crossing_only(s-route.signed_distance(s)): continue
		mount=hd_side(s,1,28)
		block(Vector3(0,.33,0),Vector3(8.17,1.74,12.47),Color("#7b644d"),0,true)
		hd_pine(Vector3(0,.32,0),8.4+s%8)
	for d in [1929,1972,2011,2050,2099,2144,2209,2252,2300,2422,2464,2502,2561,2616,2662]:
		hd_flat(d,-1,57+d%22,35.0+d%17,24+d%9)
	hd_wood(1948,1995,1)
	hd_wood(2037,2075,1)
	hd_wood(2028,2136,-1)
	hd_wood(2209,2309,-1)
	hd_wood(2420,2501,-1)
	hd_wood(2540,2621,-1)
	hd_wood(2658,2745,-1)
	hd_store(2101,1,22,4,"헤어 살롱",Color("#765248"),"공인중개사")
	hd_store(2128,1,23,4,"LOTTE",BRICK,"수학 교실")
	hd_store(2219,1,20,5,"T   WORLD",HD_SMOKE,"안경")
	hd_marquee("GOLFZON",3,0,19,Color("#50733d"))
	mount=mount.translated_local(Vector3(10,0,-7.5)).rotated_local(Vector3.UP,PI*.5)
	hd_marquee("GOLFZON",3,0,14,Color("#50733d"))
	hd_store(2241,1,21,4,"A TWOSOME PLACE",Color("#403433"))
	hd_wood(2257,2315,1)
	hd_store(2360,1,18,2,"부동산",BRICK)
	hd_store(2384,1,18,2,"가구 전시장",HD_BASALT,"인테리어",8.4)
	hd_store(2365,-1,29,7,"약국",HD_MARINE,"가정의학과")
	hd_store(2397,-1,26,5,"카페",HD_SMOKE)
	hd_store(2432,1,18,2,"음식점",Color("#ac6e47"))
	hd_store(2473,1,25,2,"자동차 정비",Color("#b68342"))
	hd_store(2548,1,21,3,"인테리어",HD_MARINE,"가구",8.1)
	hd_wood(2572,2622,1)
	hd_store(2676,1,22,2,"LIVING",HD_BASALT,"전시장",9.4)
	hd_store(2702,1,21,3,"가구",Color("#79534a"))
	hd_tyres()
	for bay in Inbound.BAYS:
		hd_stop(bay.taper.x,bay.taper.w,bay.stop,bay.side,bay.arches)
	for d in [2838,2896,2951]:
		hd_crown(d,1,84+d%28,127+d%19)
	hd_crown(2815,1,118,191)
	hd_flat(2850,1,53,79,29)
	hd_flat(2890,1,64,76,32)

# Fence posts follow the kerb. School panels have a yellow cap and pickets.
func hd_rail(a: int,b: int,gold: bool) -> void:
	var color:=HD_BRASS if gold else Color("#343836")
	for s in range(a,b,3):
		var d:=minf(3,b-s)
		var start:=route.spot(s,route.outer(s)+.49)
		var end:=route.spot(s+d,route.outer(s+d)+.49)
		var span_len:=start.distance_to(end)
		mount=Transform3D(Basis.looking_at(start.direction_to(end)),(start+end)*.5)
		block(Vector3(0,.8,span_len*.5),Vector3(.12,1.38,.12),color)
		block(Vector3(0,1.48,span_len*.5),Vector3(.16,.11,.16),color)
		if gold:
			for y in [.52,.94,1.3]:
				for side in [-1,1]:
					span(Vector3(0,y+.09,0),Vector3(0,y,side*span_len*.5),.078,.076,color)
			block(Vector3(0,1.11,0),Vector3(.08,.29,.39),HD_BRASS,0,true)
		else:
			for y in [.29,1.4]:
				block(Vector3(0,y,0),Vector3(.072,.09,span_len),color)
			for k in 10:
				block(Vector3(0,.84,span_len*(k*.1-.48)),Vector3(.041,1.04,.036),color)
			if s%4==0:
				block(Vector3(0,1.25,0),Vector3(.096,.3,span_len*.76),HD_BRASS)
				text("어린이 보호구역",Vector3(-.065,1.25,0),.183,HD_BASALT,-PI*.5)

func hd_bus_hut(s: float) -> void:
	mount=hd_side(s,1,1.64)
	block(Vector3(0,2.94,0),Vector3(2.32,.16,6.2),HD_SMOKE)
	block(Vector3(0,3.05,0),Vector3(2.1,.08,6.07),HD_MARINE)
	for z in [-2.78,0,2.78]:
		block(Vector3(.96,1.53,z),Vector3(.112,2.75,.12),STEEL)
	for z in [-2.78,2.78]:
		block(Vector3(-.8,1.53,z),Vector3(.104,2.75,.11),STEEL)
	block(Vector3(.9,1.72,0),Vector3(.096,1.89,5.43),Color("#668282"))
	block(Vector3(.84,1.7,1.79),Vector3(.086,1.36,1.36),LINE)
	for k in 6: block(Vector3(.79,2.16-k*.18,1.8),Vector3(.02,.05,1.1),BLUE if k%2 else STEEL)
	block(Vector3(.44,.68,0),Vector3(.53,.16,3.25),HD_SAND)
	for z in [-1.32,1.32]:
		block(Vector3(.44,.4,z),Vector3(.11,.55,.11),INK)
	block(Vector3(0,2.79,3),Vector3(2.1,.41,.19),HD_MARINE)
	text("BUS",Vector3(0,2.79,3.11),.28)

func hd_high_school() -> void:
	for d in [2821,2859,2896,2931,3021,3067,3110,3152,3216,3251,3356,3403,3452,3485]:
		hd_flat(d,-1,59+d%24,31+d%16,23+d%10)
	hd_wood(2811,2950,1)
	hd_wood(2811,2950,-1)
	hd_bus_hut(2873)
	hd_store(3001,1,19,6,"MEGA   COFFEE",Color("#ad7a22"),"영어 학원")
	hd_store(3022,1,19,5,"셀프 빨래방",HD_MARINE,"24   OPEN")
	hd_store(3047,1,24,4,"편의점",Color("#26674a"),"수학 교실")
	hd_store(3084,1,29,5,"독서실",HD_SMOKE)
	hd_store(3111,1,20,4,"카페",Color("#775749"))
	hd_store(3133,1,20,5,"스포츠",BLUE,"체육관")
	hd_store(3153,1,17,4,"정육점",BRICK,"음식점")
	hd_wood(3001,3159,-1)
	hd_wood(3205,3267,1)
	hd_wood(3202,3264,-1)
	mount=hd_side(3234,1,37).rotated_local(Vector3.UP,-PI*.5)
	tower(Vector3.ZERO,63,18,17,Color("#ad7254"))
	block(Vector3(0,14,9.3),Vector3(17,2.05,.35),HD_SAND)
	text("동 탄 고 등 학 교",Vector3(0,14,9.51),1.11,INK)
	hd_rail(3271,3495,true)
	hd_wood(3336,3489,1,10.4)
	hd_wood(3333,3489,-1)
	mount=hd_side(3427,1,24)
	block(Vector3(0,2,0),Vector3(.22,4,74),Color("#49795a"))
	for z in range(-34,36,5): block(Vector3(-.15,2,z),Vector3(.17,4.1,.15),STEEL)

func hd_marquee(words: String,floor_no: int,offset: float,w: float,color: Color) -> void:
	var p:=Vector3(offset,3.5+floor_no*3.34,.34)
	block(p,Vector3(w,1.34,.45),color)
	text(words,p+Vector3(0,0,.254),minf(.93,(w-.42)/words.length()))

# Curved glazing joins the two shop faces at Central Park intersection.
func hd_round_corner() -> void:
	hd_store(4066,-1,27,7,"카페",HD_BASALT,"안경")
	hd_marquee("내과",2,-6.8,12.9,BLUE)
	hd_marquee("피아노",2,6.8,12.9,BRICK)
	hd_marquee("치과",3,3.8,15.4,HD_MARINE)
	var center:=mount.translated_local(Vector3(-13.5,0,-7.48))
	for i in 12:
		var yaw:=-PI*(i+.5)/12.0
		mount=center.rotated_local(Vector3.UP,yaw).translated_local(Vector3(0,0,7.43))
		var tone:=Color("#5a807b").lightened(.023*(i%4))
		block(Vector3(0,11.84,-.28),Vector3(2.06,24,.61),tone)
		# Carry the window bars and horizontal mullions around the radius.
		block(Vector3(.98,11.78,.08),Vector3(.083,23.78,.10),HD_SMOKE)
		for k in 7:
			var y:=3.52+k*3.34
			block(Vector3(0,y,.069),Vector3(2.03,.58,.13),HD_SAND)
			block(Vector3(0,y-1.74,.08),Vector3(2,.081,.1),HD_SMOKE)
		block(Vector3(0,24.66,.02),Vector3(2.12,.36,.89),HD_BASALT)
		block(Vector3(0,23.58,-.23),Vector3(.1,2.04,.12),STEEL)
		if i%2==1 and i<10:
			for k in [2,4,6]:
				var color: Color=[HD_MARINE,BLUE,BRICK][k/2-1]
				block(Vector3(-.36,2.97+k*3.34,.21),Vector3(2.84,1.39,.24),color)
	mount=center.rotated_local(Vector3.UP,-PI*.25).translated_local(Vector3(0,0,7.99))
	block(Vector3(0,21.66,.12),Vector3(7.2,2.28,.26),Color("#712f2e"))
	text("PC",Vector3(0,21.66,.29),1.95,Color("#ffc653"))

# Road-facing event banners, built independently of the traffic poles.
func hd_pennants(a: int,b: int) -> void:
	for s in range(a,b,43):
		if absf(route.signed_distance(s))<21: continue
		mount=hd_side(s,1,2.96)
		block(Vector3(0,2.91,0),Vector3(.078,5.63,.085),HD_BASALT)
		block(Vector3(0,5.41,0),Vector3(1.88,.078,.07),HD_BASALT)
		for side in [-1,1]:
			var x: float=side*.478
			block(Vector3(x,4.27,0),Vector3(.78,2.23,.039),Color("#772f42") if side<0 else INK)
			block(Vector3(x,5.23,.023),Vector3(.77,.11,.02),BRICK if side<0 else HD_MARINE)
			text("SHINE\n2027" if side<0 else "동 탄\n축 제",Vector3(x,4.61,.042),.204,LINE)
			for k in 3:
				block(Vector3(x,3.52+k*.131,.023),Vector3(.53,.036,.018),HD_SAND)

func hd_retail() -> void:
	for s in [3589,3636,3673,3724]:
		hd_flat(s,-1,64+s%17,38+s%8,23+s%12)
	hd_wood(3559,3735,-1)
	hd_rail(3552,3571,true)
	hd_rail(3571,3725,false)
	hd_rail(3733,3814,false)
	hd_store(3566,1,25,4,"오늘 HAIR",HD_BASALT,"공인중개사",8.2)
	hd_wood(3592,3718,1)
	hd_store(3636,1,26,4,"독서실",HD_SMOKE,"학원",17.4)
	hd_store(3681,1,28,4,"수학",HD_MARINE,"영어",16.63)
	hd_store(3711,1,23,5,"태권도",BLUE,"피아노",16.63)
	hd_store(3759,-1,24,6,"학원",BLUE,"치과")
	hd_store(3790,-1,32,5,"약국",HD_MARINE,"정형외과")
	hd_store(3756,1,22,5,"공인중개사",Color("#85573d"),"커피")
	hd_store(3781,1,25,5,"미용실",HD_SMOKE,"영어 학원")
	hd_store(3806,1,21,6,"의원",BLUE,"수학 교실")
	hd_store(3870,-1,21,6,"휴대폰 성지",Color("#ae7c21"),"동물병원")
	hd_marquee("KAIST ANC  수학",2,0,19,Color("#8a4b3a"))
	hd_store(3893,-1,19,6,"T   WORLD",HD_BASALT)
	hd_store(3871,1,21,6,"공차",Color("#893d3f"),"코인 노래방")
	hd_store(3894,1,20,6,"약국",HD_MARINE,"학원")
	hd_store(3946,-1,23,5,"김밥",Color("#974d37"),"분식")
	hd_store(3971,-1,22,6,"카페",HD_BASALT,"음악 학원")
	hd_store(3994,-1,18,6,"동탄 안경",BLUE,"독서실")
	hd_store(3946,1,24,6,"동탄시티병원",Color("#726656"))
	hd_store(3975,1,29,6,"약국",Color("#ab393a"),"내과")
	hd_store(3999,1,15,7,"WE    사무",HD_SMOKE,"공인중개사")
	hd_round_corner()
	hd_pennants(3952,4300)

func hd_hoarding() -> void:
	# Temporary perimeter at the park. A winding green stripe links
	# the little landscape murals and the panels below the crane.
	var wall:=Color("#dbdacf")
	var stripe:=Color("#94af4e")
	for s in range(4048,4122,3):
		mount=hd_side(s,1,5.86)
		block(Vector3(0,2.15,0),Vector3(.19,4.42,3.1),wall)
		block(Vector3(0,.26,0),Vector3(.27,.43,3.16),HD_SAND)
		block(Vector3(0,4.34,0),Vector3(.24,.14,3.16),STEEL)
		block(Vector3(0,4.87,1.5),Vector3(.07,1,.07),HD_BASALT)
		block(Vector3(0,5.38,0),Vector3(.08,.072,3.18),HD_BASALT)
		span(Vector3(-.118,1.7+.43*sin((s-1.5)*.42),1.5),Vector3(-.118,1.7+.43*sin((s+1.5)*.42),-1.5),.039,.131,stripe)
		if s%5: continue
		for k in 4:
			var color: Color=[stripe,Color("#bc7055"),HD_MARINE,HD_BRASS][k]
			var z:=k*.42-.66
			var y:=2.28+.32*cos(k*2.2)
			block(Vector3(-.16,1.72,z),Vector3(.053,1.29,.08),HD_BASALT)
			block(Vector3(-.19,y,z),Vector3(.061,.92,.64),color,0,true)
	hd_bus_hut(4097)
	mount=hd_side(4154,1,7.92)
	for k in 4:
		var z:=k*4.17-6.24
		for side in [-1,1]:
			var arch:=Vector3(0,3.01,z)
			span(arch,arch+Vector3(0,-.6,side*2.04),7.25,.136,Color("#b5baba"))
			block(Vector3(0,1.44,z+side*1.97),Vector3(.16,2.76,.17),STEEL)
	block(Vector3(0,.09,0),Vector3(8.3,.26,18.52),Color("#aaa9a2"))

func hd_park() -> void:
	hd_store(4095,-1,28,7,"카페",HD_SMOKE,"회계 사무소")
	hd_store(4124,-1,24,6,"약국",HD_MARINE,"의원")
	hd_store(4153,-1,29,6,"공인중개사",Color("#735346"),"영어 학원")
	hd_store(4181,-1,23,6,"식당",Color("#9c4f37"))
	hd_store(4231,-1,26,7,"편의점",HD_MARINE,"노래 연습장")
	hd_store(4259,-1,24,6,"분식",BRICK,"미술 학원")
	hd_store(4287,-1,24,7,"학원",BLUE,"제과점")
	hd_hoarding()
	hd_wood(4176,4189,1,5.4)
	hd_wood(4217,4300,1,5.64)
	# The flared crowns are the skyline reference through three signals.
	# Keep the last pair behind the school driveway, clear of the gate.
	for spec: Vector3 in [Vector3(4268,75,117),Vector3(4300,96,105),Vector3(4368,53,106),Vector3(4388,99,131)]:
		hd_crown(spec.x,1,spec.z,spec.y)
	hd_crown(4392,-1,122,164)
	hd_crown(4354,-1,102,151)

func hd_gate() -> void:
	hd_wood(4343,4402,-1,6.4)
	hd_wood(4343,4413,1,7.1)
	hd_rail(4344,4395,false)
	hd_rail(4395,4415,true)
	for s in range(4345,4410,3):
		mount=hd_side(s,-1,.53)
		block(Vector3(0,.83,1.5),Vector3(.097,1.37,.11),HD_SMOKE)
		for y in [.34,1.44]: block(Vector3(0,y,0),Vector3(.091,.087,3.05),HD_SMOKE)
		for k in 12: block(Vector3(0,.89,1.38-k*.25),Vector3(.036,1.1,.04),HD_SMOKE)
		if s%2: block(Vector3(0,1.29,0),Vector3(.097,.28,1.61),HD_BRASS)
	# The small yellow-roofed sentry box sits opposite the gate.
	mount=hd_side(4401,1,2.75)
	block(Vector3(0,1.39,0),Vector3(1.84,2.76,2.18),Color("#806949"))
	block(Vector3(0,1.85,0),Vector3(1.89,1.24,2.22),GLASS)
	for x in [-.93,.93]:
		for z in [-1.1,1.1]:
			block(Vector3(x,1.85,z),Vector3(.089,1.26,.096),HD_BASALT)
	for side in [-1,1]:
		span(Vector3(0,3.08,0),Vector3(0,2.74,side*1.53),2.52,.18,HD_BRASS)
	block(Vector3(0,2.75,1.42),Vector3(2.45,.34,.16),HD_BRASS)
	text("교통 안전",Vector3(0,2.76,1.54),.238,INK)
	# The school behind the coloured fence is to the right once inside.
	mount=route.frame(4430)
	tower(Vector3(26,0,-34),17,55,16,Color("#b26d52"))
	block(Vector3(17.4,14.91,-34),Vector3(.49,2.41,55.47),Color("#9c5041"))
	for z in range(-44,-4,7):
		hd_pine(Vector3(9.8+z%3,0,z),7.05+abs(z)%5)
	for k in range(14):
		var z:=-1.5-k*3
		var slat: Color=[Color("#32648a"),Color("#c18f36"),Color("#508155"),Color("#995039")][posmod(k,4)]
		block(Vector3(6.93,.85,z),Vector3(.41,1.69,3.02),Color("#8f8b7c"))
		for y in [.43,.86,1.29]:
			block(Vector3(6.72,y,z),Vector3(.026,.024,3.02),Color("#646663"))
		block(Vector3(6.95,2.61,z+1.44),Vector3(.15,2.13,.1),INK)
		for y in [1.81,3.23]: block(Vector3(6.92,y,z),Vector3(.12,.084,3.05),HD_SMOKE)
		for n in 15:
			var high:=1.71+.18*cos(n*TAU/15.0)
			block(Vector3(6.88,1.69+high*.5,z+1.4-n*.2),Vector3(.104,high,.082),slat)
	block(Vector3(6.53,2.04,-18),Vector3(.086,1.26,10.8),Color("#2c455c"))
	text("방문차량  사전예약  필수",Vector3(6.462,2.07,-18),.66,Color("#f0d992"),-PI*.5)
	var stone:=Color("#9f7f70")
	for x in [-8.71,-5.7,3.1,6.12]:
		var main: bool=x==-5.7 or x==3.1
		var w:=1.2 if main else .84
		var h:=4.72 if main else 4.2
		block(Vector3(x,h*.5,0),Vector3(w,h,1.56),stone)
		block(Vector3(x,.42,0),Vector3(w+.22,.83,1.76),HD_SMOKE)
		block(Vector3(x,.88,0),Vector3(w+.3,.16,1.83),HD_BASALT)
		for k in 5:
			block(Vector3(x,1.01+k*.73,0),Vector3(w+.01,.025,1.58),Color("#806256"))
		if main:
			block(Vector3(x,1.41,.82),Vector3(1.01,.38,.063),Color("#d8bb6c"))
			text("입주자 전용",Vector3(x,1.42,.872),.146,INK)
	for x in [-7.21,4.61]:
		block(Vector3(x,4.27,0),Vector3(3.88,.71,1.62),stone)
		block(Vector3(x,4.67,0),Vector3(3.96,.12,1.78),HD_BASALT)
	block(Vector3(-1.3,5.04,0),Vector3(10.31,1.13,1.69),stone)
	for k in range(-9,10):
		var y:=5.8-.005*k*k
		block(Vector3(k*.53-1.3,y,0),Vector3(.54,.27,1.91),Color("#755a4d"))
		block(Vector3(k*.53-1.3,5.36,0),Vector3(.031,.83,1.72),Color("#866550"))
	for side in [-1,1]:
		block(Vector3(-1.3,5.03,.876*side),Vector3(6.75,.8,.1),HD_SMOKE)
		text("시범한빛  금호어울림",Vector3(-1.3,5.05,.95*side),.597,Color("#eedcaa"),PI if side<0 else 0.0)
	for z in [-3.4,-5.9,-8.4]:
		block(Vector3(4.68,.32,z),Vector3(1.13,.64,1.13),Color("#786857"),0,true)
		block(Vector3(4.68,1.12,z),Vector3(.82,1.32,.88),HD_PINE,0,true)
	for k in range(-2,3):
		tower(Vector3(k*33-2,0,-66-abs(k)*7.4),24,15,69+k*6,Color("#dedbd2"))
	block(Vector3(0,-.41,-61),Vector3(155,.46,87),Color("#776957"))
	for k in range(-4,3):
		hd_pine(Vector3(k*6,0,-37-abs(k)*1.8),9.2+k%3)
	# Beyond the arrival box the internal lane joins the courtyard.
	for k in 4:
		roadside_vehicle(Vector3(-7.65-2.5*k,.01,-24.72),-.2,[STEEL,INK,LINE,GLASS][k])
	# White box truck visible past the entry reader.
	mount=mount.translated_local(Vector3(-7.4,0,-30.95)).rotated_local(Vector3.UP,-1.33)
	roadside_vehicle(Vector3.ZERO,0,LINE)
	block(Vector3(0,1.47,.55),Vector3(1.88,2.32,3.07),Color("#e5e5dd"))
	block(Vector3(0,1.51,2.09),Vector3(1.78,2.13,.09),STEEL)
	block(Vector3(0,1.53,2.15),Vector3(1.7,2.01,.06),LINE)
	mount=route.frame(4430)
	block(Vector3(-7,-.07,-28),Vector3(46,.138,12),Color("#62615e"))
	block(Vector3(-6,.09,-34),Vector3(49,.18,.28),HD_SAND)
	for x in range(-13,15,4):
		block(Vector3(x,.016,-29),Vector3(2.14,.011,.094),LINE)
	for x in range(-16,17,2):
		block(Vector3(x,.49,-35.34),Vector3(2.96,1.62,2.13),HD_PINE.lightened(.08*(x%3)),0,true)
	mount=route.frame(4439)
	# Reader and entry column sit behind the existing solid island. The
	# arm and its opening animation come from the route's gate controller.
	block(Vector3(-1.98,.13,0),Vector3(.73,.25,4.44),HD_SAND)
	for k in 8:
		block(Vector3(-1.614,.13,1.94-k*.55),Vector3(.035,.24,.54),YELLOW if k%2 else INK)
	block(Vector3(-1.98,1.31,1.46),Vector3(.4,2.21,.4),HD_SMOKE)
	block(Vector3(-1.98,1.63,1.684),Vector3(.32,1.54,.053),Color("#0d2226"))
	text("입\n주\n민",Vector3(-1.98,1.98,1.721),.191,Color("#59ff99"))
	text("전\n용",Vector3(-1.98,1.26,1.721),.191,Color("#ff4e38"))
	block(Vector3(-2,1.03,.83),Vector3(.48,1.54,.45),LINE)
	block(Vector3(-2,1.51,1.074),Vector3(.34,.31,.042),INK)
	block(Vector3(-2,1.51,1.096),Vector3(.19,.19,.06),GLASS,0,true)

# The broad landscaped crossing before 숲속초 has a stone parapet,
# brown piers, skylights, and bands of timber on the retaining walls.
func hd_bridge() -> void:
	mount=route.frame(3300)
	var concrete:=Color("#928c7f")
	var wood: Array[Color]=[Color("#74503d"),Color("#915f42"),HD_SAND,Color("#694837"),Color("#af8964")]
	for side in [-1,1]:
		var x: float=-1.8+side*10.9
		block(Vector3(x,2.78,0),Vector3(.42,6.6,33.1),concrete)
		block(Vector3(x+side*8,3.19,0),Vector3(15.9,7.63,33.16),Color("#79654d"))
		for j in 23:
			var z:=-16.47+.44*(j%4)
			while z<16.46:
				var length:=minf(1.3+(j*19+int(z*8)+300)%7*.59,16.48-z)
				block(Vector3(x-side*.23,.52+j*.207,z+length*.5),Vector3(.17,.18,length-.016),wood[posmod(j+int(z),5)])
				z+=length+.09
		for i in 6:
			var y:=6.5-1.02*i
			for direction in [-1,1]:
				var p:=Vector3(x+side*6.62,y*.5-.36,direction*(17.6+i*2.69))
				block(p,Vector3(14,y+.9,7.15),Color("#7b674f"),0,true)
		for z in range(-15,17,4):
			hd_pine(Vector3(x+side*(3.3+z%3),6.95,z),6.37+posmod(z,5))
	block(Vector3(-1.8,.17,0),Vector3(1.26,.39,34.9),concrete)
	for k in range(-3,4):
		var z:=k*4.82
		for i in 6:
			block(Vector3(-1.8,2.98,z),Vector3(.87,6.66,.87),wood[3],i*PI/12)
		block(Vector3(-1.8,5.81,z),Vector3(1.34,.61,1.32),wood[0])
	hd_overhead()

# Only the cockpit cameras should see the roof. Otherwise the roof
# hides the vehicle when driving from the top-down practice camera.
func hd_overhead() -> void:
	var roads:=groups
	var ground:=world
	groups={}
	world=Node3D.new()
	ground.add_child(world)
	var soffit:=Color("#8a8277")
	var slab:=Color("#a29a8d")
	for side in [-1,1]:
		var x: float=-1.8+side*5.41
		# Side beams leave actual holes through both halves of the roof.
		for edge in [-1,1]:
			block(Vector3(x+edge*3.64,6.56,0),Vector3(3.73,1.35,33.46),soffit)
		for z in [-13.05,0.0,13.05]:
			block(Vector3(x,6.56,z),Vector3(3.64,1.35,8.1 if z==0 else 7.36),soffit)
		for z in range(-14,16,4):
			for edge in [-1,1]:
				block(Vector3(x+edge*4.21,5.85,z),Vector3(.43,.16,.82),HD_SMOKE)
				block(Vector3(x+edge*4.21,5.74,z),Vector3(.32,.073,.67),Color("#eee5cb"))
		var face_z: float=side*16.78
		block(Vector3(-1.8,6.69,face_z),Vector3(35.65,1.71,.4),Color("#645f55"))
		for i in 5:
			for j in range(-10,11):
				var stone:=slab.darkened(posmod(i*59+j*31,8)*.025)
				block(Vector3(j*1.77-1.8+.47*(i%2),6.04+i*.339,face_z+side*.227),Vector3(1.748,.32,.16),stone)
		block(Vector3(-1.8,6.9,face_z+side*.3),Vector3(24.56,.57,.082),HD_BASALT)
		block(Vector3(-1.8,7.67,face_z),Vector3(37.35,.21,.83),slab)
		for j in range(-8,9):
			block(Vector3(-1.8+j*2.13,8.19,face_z),Vector3(.079,1.07,.087),STEEL)
		for y in [7.91,8.29,8.75]:
			block(Vector3(-1.8,y,face_z),Vector3(34.32,.074,.074),STEEL)
	for k in 3:
		text(["숲","속","교"][k],Vector3(-9.1+k*7.3,6.92,17.16),.745,Color("#edd080"))
	flush()
	for part in world.get_children():
		if part is VisualInstance3D: part.layers=4
	world=ground
	groups=roads
	mount=Transform3D.IDENTITY
