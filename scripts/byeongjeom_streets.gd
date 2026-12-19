extends "res://scripts/course_scenery.gd"

# Landmarks in the order the driver sees them. All dimensions are in metres
# in the local road frame. Ordinary detail goes into the same spatial batches.
const TAUPE:=Color("#a79c87")
const CONCRETE:=Color("#9b9991")
const CHARCOAL:=Color("#3b4143")
const RAIL:=Color("#d7b35b")

func tree_detail(x: float,h: float) -> void:
	var trunk:=Color("#59483d")
	var top:=Vector3(x+.16,h*.67,0)
	span(Vector3(x,0,0),top,.24,.235,trunk)
	var winter:=random.randf()>.26
	var phase:=random.randf_range(0,TAU)
	for i in 5:
		var angle:=phase+i*2.4
		var v:=Vector3(cos(angle),0,sin(angle))
		var a:=top-Vector3.UP*h*(i%3)*.083
		var b:=a+(v*.21+Vector3.UP*.28)*h
		var c:=b+(v*.084+Vector3.UP*(.11+i*.024))*h
		span(a,b,.12,.117,trunk)
		span(b,c,.067,.058,trunk)
		if winter:
			for side in [-1,1]:
				var twig:=v.rotated(Vector3.UP,side*1.3)
				span(b, b+(twig*.18+Vector3.UP*.172)*h,.051,.041,trunk)
				span(c,c+(twig*.13+Vector3.UP*.15)*h,.032,.031,trunk)
			if i%2: block(b,Vector3(1.7,.74,1.33),Color("#776343"),angle,true)
		else:
			var leaf:=Color("#40513f").lightened(random.randf_range(.01,.085))
			block(b,Vector3(.43,.27,.34)*h,leaf,angle,true)
			block(c,Vector3(.33,.23,.39)*h,leaf.darkened(.12),angle,true)

func entrance() -> void:
	super.entrance()
	mount=route.frame(10)
	for side in [-1,1]:
		var x: float=-1.3+side*4.4
		block(Vector3(x,4.42,0),Vector3(1.55,.29,1.79),Color("#755549"))
		block(Vector3(x,.91,0),Vector3(1.33,.11,1.64),TAUPE)
		block(Vector3(x+side*1.91,1.84,0),Vector3(2.73,3.66,1.19),Color("#a1836e"))
		var vase:=Vector3(x+side*1.19,0,1.34)
		block(vase+Vector3.UP*.43,Vector3(.66,.81,.66),Color("#805339"),0,true)
		block(vase+Vector3.UP*1.3,Vector3(.94,1.36,.94),Color("#586144"),0,true)
	for k in range(-9,10):
		block(Vector3(-1.3+k*.55,5.41-.005*k*k,.87),Vector3(.037,.47,.04),Color("#876753"))
	# Recessed entrance to the opposite parking area, retaining wall and cabin.
	mount=route.frame(1.3).translated_local(Vector3(0,0,-18))
	block(Vector3(5,-.073,-19),Vector3(13,.142,36),Color("#64615b"))
	mount=mount.translated_local(Vector3(0,0,-18))
	for k in range(-5,6):
		if k<0 or k>2: tree_detail(k*5,random.randf_range(7,10))
		roadside_vehicle(Vector3(-3,.02,7-4.7*(k+5)),PI*.41,[INK,STEEL,LINE][(k+6)%3])
	mount=mount.translated_local(Vector3(10,0,10.9))
	block(Vector3(0,1.36,0),Vector3(1.95,2.72,2.36),Color("#836b4e"))
	block(Vector3(0,1.93,0),Vector3(1.99,1.24,2.4),GLASS)
	block(Vector3(0,2.78,0),Vector3(2.53,.23,2.84),RAIL)
	for x in [-.97,.97]: block(Vector3(x,1.99,1.2),Vector3(.12,1.31,.12),YELLOW)
	for d in range(21,113,3):
		mount=route.frame(d)
		block(Vector3(6.9,1.34,0),Vector3(.46,2.66,3.14),Color("#877d6e"))
		block(Vector3(6.9,2.76,0),Vector3(.64,.17,3.11),TAUPE)
		block(Vector3(6.9,3.52,1.42),Vector3(.096,1.56,.096),INK)
		for y in [3,4.14]: block(Vector3(6.9,y,0),Vector3(.08,.083,3.15),INK)
	for d in [48,76,101]:
		mount=route.frame(d)
		block(Vector3(2.9,.71,0),Vector3(.11,.64,3.8),Color("#d7a327"))
		text("어린이 보호구역",Vector3(2.82,.72,0),.38,INK,-PI/2)
	for d in [134,164,205,591,1513]:
		mount=route.frame(d)
		var x:=route.median(d)
		if d<170 or d==1513:
			block(Vector3(x,.15,0),Vector3(2.03,.30,15.1),CONCRETE)
			canopy(Vector3(x,1.74,0),1.26,14.38,Color("#226e72"))
		for i in [-6,-3,0,3,6]:
			block(Vector3(x,1.64,i),Vector3(.11,2.94,.13),STEEL)
			block(Vector3(x,1.65,i),Vector3(.31,.22,.17),YELLOW)
		block(Vector3(x,1.58,0),Vector3(.07,2.29,12.22),GLASS)
		block(Vector3(x+.33,.78,0),Vector3(.43,.127,7.3),TAUPE)
		block(Vector3(x,2.29,6.88),Vector3(1.68,.51,.09),Color("#266667"))
		text("버스 승강장",Vector3(x,2.29,6.95),.228)
	for s in [251,289,447,535,689,727,1050,1264,1390,1531,1772]:
		mount=route.frame(s).translated_local(Vector3(route.outer(s)+.82,0,0))
		block(Vector3(0,2.15,0),Vector3(.12,4.3,.11),STEEL)
		block(Vector3(.49,3.44,0),Vector3(.88,1.85,.09),Color("#783f3b") if s%2 else BLUE)
		text("안전\n운전",Vector3(.49,3.45,.062),.313)
		block(Vector3(.49,2.79,.064),Vector3(.87,.23,.056),RAIL)
	for d in [320,515]:
		mount=route.frame(d)
		for side in [-1,1]:
			span(Vector3(3.6,.99,1.01),Vector3(3.6+side*.59,.054,1.01),.083,.1,Color("#f46724"))
		block(Vector3(3.6,.085,1.01),Vector3(1.24,.13,.12),Color("#f46724"))
	mount=route.frame(517)
	var person:=Vector3(2.42,0,0)
	for side in [-1,1]:
		block(person+Vector3(.125*side,.43,0),Vector3(.161,.86,.182),INK)
	block(person+Vector3.UP*1.09,Vector3(.68,.78,.47),Color("#a83428"),0,true)
	block(person+Vector3.UP*1.61,Vector3(.34,.39,.34),INK,0,true)
	block(person+Vector3.UP*1.77,Vector3(.4,.19,.4),YELLOW,0,true)
	block(person+Vector3.UP*1.21,Vector3(.66,.095,.46),YELLOW)
	span(person+Vector3(-.22,1.16,.14),person+Vector3(-.7,1.43,.22),.055,.055,Color("#ff5529"))

func arcade(s: float,side: int,width: float,shop: String,brand: Color,upper: String,levels: int,setback:=6.4) -> void:
	var edge:=route.outer(s) if side>0 else route.inner(s)
	mount=route.frame(s).translated_local(Vector3(edge+side*setback,0,0)).rotated_local(Vector3.UP,-side*PI/2)
	var h:=levels*3.27+1.36
	var stone: Color=[Color("#beb2a0"),Color("#8d8881"),Color("#b59b83"),Color("#aaa8a4")][int(s)%4]
	block(Vector3(0,h*.5,-7),Vector3(width,h,14),stone)
	block(Vector3(0,h+.11,-7),Vector3(width+.4,.27,14.4),CHARCOAL)
	block(Vector3(0,h+.94,-5.5),Vector3(3.71,1.88,4),CONCRETE)
	for floor_no in levels:
		var y:=floor_no*3.27+1.91
		var tone:=GLASS if floor_no else Color("#27343a")
		block(Vector3(0,y,.07),Vector3(width-.54,2.49,.133),tone)
		block(Vector3(0,y-1.14,.36),Vector3(width,.16,.77),stone.darkened(.28))
		block(Vector3(0,y+.76,.18),Vector3(width,.071,.09),STEEL)
		var count:=ceili(width/1.66)
		for k in range(1,count):
			var x:=width*(float(k)/count-.5)
			block(Vector3(x,y,.164),Vector3(.085,2.47,.079),stone)
			if (k+floor_no*3)%5==0:
				block(Vector3(x+.51,y+.36,.144),Vector3(.94,.61,.032),Color("#879494"))
	for k in [-1,1]:
		block(Vector3(k*(width*.5-.2),h*.5,.17),Vector3(.42,h,.48),stone)
		block(Vector3(k*.87,1.55,.26),Vector3(.09,2.8,.12),STEEL)
		block(Vector3(k*.15,1.29,.28),Vector3(.039,.62,.06),LINE)
	block(Vector3(0,3.5,.4),Vector3(width-.18,1.15,.51),brand)
	block(Vector3(0,2.92,.68),Vector3(width,.093,1.34),stone)
	text(shop,Vector3(0,3.52,.68),minf(.72,(width-1.0)/shop.length()))
	if not upper.is_empty():
		block(Vector3(0,7,.28),Vector3(width*.86,1.1,.43),Color("#394750"))
		text(upper,Vector3(0,7.02,.52),.64,Color("#f5e8c9"))
	var x:=side*(width*.5-.65)
	block(Vector3(x,4.68,1.04),Vector3(.45,2.97,1.69),brand)
	text(shop.left(3),Vector3(x+side*.24,4.8,1.04),.41,LINE,PI*.5*side)
	for j in 2:
		block(Vector3(x*.69,.63+j*1.04,.65),Vector3(1.38,.96,.67),Color("#d0cec2"))
		block(Vector3(x*.69,.64+j*1.04,1),Vector3(.74,.74,.04),STEEL,0,true)
	block(Vector3(-x*.78,.75,.57),Vector3(.84,1.48,.17),brand)
	for i in 4: block(Vector3(-x*.78,.39+i*.245,.67),Vector3(.61,.102,.06),LINE)

func district() -> void:
	super.district()
	for d in range(749,1000,12):
		if absf(route.signed_distance(d))<25: continue
		mount=route.frame(d)
		block(Vector3(3.2,.7,0),Vector3(.15,.55,6.1),YELLOW)
		text("어린이 보호구역    천천히",Vector3(3.1,.7,0),.4,INK,-PI/2)
	for d in range(1098,1780,8):
		if absf(route.signed_distance(d))<24: continue
		mount=route.frame(d)
		var x:=route.outer(d)
		block(Vector3(x+11,.6,0),Vector3(11,3.12,8.44),Color("#77634c"))
		tree_detail(x+9,random.randf_range(7,10))
		for h in [.63,1.25]: block(Vector3(x+4.53,h,0),Vector3(.11,.11,8.24),Color("#854c32"))
		for i in 4:
			block(Vector3(x+4.53,.76,i*2-4),Vector3(.13,1.52,.13),TAUPE)
	for d in range(1825,1994,2):
		if absf(d-1895)<19: continue
		mount=route.frame(d)
		bollard(route.outer(d)-.11)
	arcade(1870,1,17,"PARIS BAGUETTE",Color("#23446a"),"베이커리  ·  카페",5,5.7)
	arcade(1918,1,16,"NH   농협",Color("#137450"),"내과  ·  건강검진",4)
	arcade(1934,1,15,"동탄 부동산",Color("#98482f"),"학원",5)
	for d in [190,438,655,884,1234,1611,1998,2275,2778,3034]:
		mount=route.frame(d)
		var x:=route.inner(d)-36
		for k in 3:
			var h: float=60.0+((d+17*k)%34)
			tower(Vector3(x-10*k,-3,-34*k),18.1,26,h,Color("#c9c4b7"))
			block(Vector3(x-10*k+9.08,h*.4,-34*k+6.8),Vector3(.41,h*.91,2.7),Color("#887a68"))
			text(str(101+(d+k)%27),Vector3(x-10*k+9.23,h*.68,-34*k),2.57,INK,PI*.5)
	frontage_road()
	station_street()

func frontage_road() -> void:
	# Green panels and expansion posts on the depressed carriageway.
	for d in range(2651,2906,3):
		mount=route.frame(d)
		block(Vector3(-6.22,.99,0),Vector3(.15,1.63,3.09),Color("#688c83"))
		block(Vector3(-6.06,.97,1.49),Vector3(.14,1.95,.13),CONCRETE)
		for h in [.6,1.77]: block(Vector3(-6.07,h,0),Vector3(.11,.11,3.1),STEEL)
	mount=route.frame(2602)
	roadside_vehicle(Vector3(3.83,0,0),0,Color("#25718c"),true)
	block(Vector3(3.83,.57,0),Vector3(2.45,.38,10.17),YELLOW)
	for s in [2971,2998,3024]:
		mount=route.frame(s)
		block(Vector3(19,3.03,0),Vector3(12,6.06,24),Color("#989389"))
		block(Vector3(18.81,6.22,0),Vector3(13.58,.44,24.62),Color("#526d7a"))
		for i in range(-9,11,5):
			block(Vector3(12.96,2.39,i),Vector3(.19,4.57,4.3),CHARCOAL)
			roadside_vehicle(Vector3(9,.05,i),1.39,[STEEL,LINE,INK][i%3])
		block(Vector3(12.74,5.46,0),Vector3(.27,1.52,22),BLUE)
		text("자동차 정비   ·   타이어",Vector3(12.58,5.48,0),.94,LINE,-PI*.5)
	# A second retaining wall follows the outside of each departing road.
	for j in [city.fork,city.bridge-20]:
		for d in range(-62,14,2):
			mount=route.frame(j+d)
			var x:=city.exit_offset(j+d,j)+2.54
			var yaw:=-atan((city.exit_offset(j+d+1,j)-city.exit_offset(j+d-1,j))*.5)
			mount=mount.translated_local(Vector3(x,0,0)).rotated_local(Vector3.UP,yaw)
			block(Vector3(0,.55,0),Vector3(.12,1.1,.12),INK)
			for h in [.49,1.04]: block(Vector3(0,h,0),Vector3(.09,.09,2.91),INK)
			if j==city.fork:
				if d%10==0: tree_detail(4.05,6.1)
				continue
			block(Vector3(2.3,1.72,0),Vector3(1.22,3.45,3.24),TAUPE)
			for h in [1.16,2.32,3.45]: block(Vector3(1.66,h,0),Vector3(.1,.058,3.29),Color("#766c5e"))
			if d%6==0: tree_detail(3.44,9.45)
	for d in range(3041,3240,4):
		mount=route.frame(d)
		block(Vector3(7.34,2.4,0),Vector3(.17,4.8,4.15),Color("#83887f"))
		for h in [1.2,2.4,3.6,4.8]:
			block(Vector3(7.21,h,0),Vector3(.135,.12,4.18),STEEL)
		block(Vector3(7.16,2.45,2),Vector3(.18,4.9,.17),CHARCOAL)
		if d%8==1: tree_detail(9.61,8.5)
	for d in range(2650,3221,33):
		if city.split_at(d)>0 or absf(route.signed_distance(d))<15: continue
		mount=route.frame(d)
		var x:=route.outer(d)+1.18
		block(Vector3(x,4.86,0),Vector3(.26,9.72,.29),CONCRETE)
		for h in [7.9,9.2]:
			block(Vector3(x,h,0),Vector3(2.51,.17,.18),CHARCOAL)
			for i in [-1,1]:
				block(Vector3(x+i,h+.18,0),Vector3(.16,.36,.17),TAUPE)
				if city.split_at(d+33)>0: continue
				var a:=Vector3(x+i,h+.36,0)
				var b:=mount.affine_inverse()*route.spot(d+33,route.outer(d+33)+1.18+i,h+.36)
				var m:=(a+b)*.5-Vector3.UP*.65
				span(a,m,.033,.033,INK)
				span(m,b,.033,.033,INK)
	# Lattice support and the flyover on the far side of the school signal.
	mount=route.frame(3615).translated_local(Vector3(-31,0,0))
	for k in 8:
		var r:=3.4-.31*k
		for side in [-1,1]:
			for z in [-1,1]:
				var a:=Vector3(side*r,k*4,z*r)
				span(a,Vector3(side*(r-.31),k*4+4,z*(r-.31)),.21,.21,STEEL)
				span(a,Vector3(-side*(r-.31),k*4+4,z*(r-.31)),.11,.11,STEEL)
				span(a,Vector3(side*(r-.31),k*4+4,-z*(r-.31)),.11,.11,STEEL)
	for y in [21,26,31]:
		block(Vector3(0,y,0),Vector3(.37,.4,14.23),STEEL)
		for z in [-7,7]:
			span(Vector3(0,y,z),Vector3(0,y+2.5,0),.13,.13,STEEL)
			span(Vector3(0,y,z),Vector3(91,y-3,z-18),.061,.061,CHARCOAL)

func bridges() -> void:
	super.bridges()
	for d in range(3610,3752,4):
		mount=route.frame(d)
		var x:=-18.0-23*smoothstep(3610,3752,d)
		var h:=5.8+1.52*smoothstep(3610,3688,d)
		block(Vector3(x,h-.59,0),Vector3(15.7,1.22,5.3),CONCRETE)
		for side in [-1,1]:
			block(Vector3(x+side*7.66,h+.62,0),Vector3(.27,1.25,5.17),TAUPE)
			for y in [1.36,2.09]:
				block(Vector3(x+side*7.66,h+y,0),Vector3(.112,.114,5.19),STEEL)
			block(Vector3(x+side*7.66,h+1.69,0),Vector3(.11,.86,.12),STEEL)
		if d%24==10 and absf(d-city.school)>13:
			block(Vector3(x,h*.43,0),Vector3(2.31,h*.88,2.14),CONCRETE)
			block(Vector3(x,h-1.64,0),Vector3(12.41,1.45,2.66),CONCRETE)
	mount=route.frame(city.bridge).rotated_local(Vector3.UP,-.34)
	for k in range(-26,29,4):
		block(Vector3(k,7.96,13.4),Vector3(4.03,1.67,.12),Color("#716959"))
		block(Vector3(k+2,8.06,13.51),Vector3(.09,2.12,.12),INK)
	for z in [-6,8]:
		for x in range(-25,22,5):
			block(Vector3(x,6.07,z),Vector3(.19,1.28,9.92),Color("#586b3b"))
			block(Vector3(x,5.22,z),Vector3(.32,.12,10.24),Color("#485632"))

func station_street() -> void:
	# Warehouses opposite the parking garage and acoustic panels on the right.
	for d in range(3760,3990,23):
		if absf(d-3892)<13: continue
		mount=route.frame(d)
		var x:=route.inner(d)-12.72
		block(Vector3(x,3.96,0),Vector3(14.45,7.92,22.86),Color("#c4beb3"))
		block(Vector3(x,8.08,0),Vector3(15.2,.33,23.02),Color("#81766a"))
		for k in [-7,0,7]:
			block(Vector3(x+7.27,5.44,k),Vector3(.17,1.73,4.7),GLASS)
			block(Vector3(x+7.42,5.44,k),Vector3(.14,1.73,.11),STEEL)
		block(Vector3(x+7.24,2.01,0),Vector3(.14,4,6.05),CHARCOAL)
		roadside_vehicle(Vector3(x+10.2,.18,-6),PI,LINE)
	for d in range(3945,4047,3):
		mount=route.frame(d)
		block(Vector3(route.outer(d)+3.82,2.79,0),Vector3(.15,5.59,3.11),Color("#798282"))
		block(Vector3(route.outer(d)+3.67,2.84,1.49),Vector3(.2,5.68,.15),CHARCOAL)
		for h in [1.6,3.7,5.53]:
			block(Vector3(route.outer(d)+3.66,h,0),Vector3(.14,.14,3.08),CHARCOAL)
	for s in [3784,3819,3851,3883]:
		mount=route.frame(s)
		var x:=route.outer(s)+4.9
		block(Vector3(x,4.14,0),Vector3(.46,8.3,31.97),Color("#d6d1bd"))
		for h in [1.74,2.76,6.54]:
			block(Vector3(x-.27,h,0),Vector3(.12,.15,32),Color("#968b7a"))
		for k in range(-14,15,4):
			block(Vector3(x-.32,4.22,k),Vector3(.28,8.53,.27),TAUPE)
	# The glass-fronted corner is visible before the lane narrows.
	arcade(4097,1,18,"CU     편의점",Color("#61437e"),"휘트니스   ·   헬스",6,5.45)
	var corner:=mount.translated_local(Vector3(9.8,0,-6.7))
	for i in 7:
		mount=corner.rotated_local(Vector3.UP,i*PI/12)
		block(Vector3(0,9.84,6.13),Vector3(1.86,19.7,.59),GLASS)
		for k in 6:
			block(Vector3(0,k*3.26+.66,6.47),Vector3(1.83,.71,.17),CONCRETE)
			block(Vector3(.85,k*3.26+1.9,6.48),Vector3(.083,3.25,.103),STEEL)
		block(Vector3(0,3.51,6.55),Vector3(1.85,.97,.19),Color("#61437e"))
		block(Vector3(0,3.25,6.67),Vector3(1.86,.17,.14),Color("#9bc747"))
	mount=route.frame(4195)
	block(Vector3(19,-.063,0),Vector3(36,.11,15),Color("#535252"))
	for k in 8:
		block(Vector3(4,.026,k*1.06-3.7),Vector3(2.71,.027,.48),LINE)
	for i in 4:
		roadside_vehicle(Vector3(21+5*i,0,-5),PI*.5,STEEL if i%2 else INK)
	for s in [3996,4030,4058]:
		arcade(s,-1,25,"공인중개사" if s==4058 else "창고",CHARCOAL,"",3,7.1)
	for d in range(4120,4362,24):
		mount=route.frame(d)
		tower(Vector3(-36,0,0),17,22,random.randf_range(8,19),Color("#b4ada5"))
		tree_detail(-10,random.randf_range(5,9))
	for k in 4:
		arcade(4121+k*16,1,15.8,["한식","안경","휴대폰","부동산"][k],[BRICK,BLUE,INK,Color("#ae6e36")][k],"치과" if k%2 else "학원",4+k%3)
	for k in 10:
		var s:=4220+k*15
		arcade(s,1,14.7,["마트","분식","미용실","안경","약국","제과점","치킨","커피","국수","병점역 상가"][k],
			[Color("#357448"),BRICK,Color("#834650"),BLUE,Color("#b72724"),Color("#193e64"),Color("#9a5226"),CHARCOAL,Color("#403d2f"),INK][k],
			["PC","당구장","노래연습장","치과","내과"][k%5],3+k%4,5.14)
		if k==4:
			block(Vector3(5,5,1.07),Vector3(1.5,2,.26),LINE)
			text("약",Vector3(5,5,1.24),1.36,BRICK)
		if k%2==0:
			block(Vector3(-4,1.13,2.63),Vector3(1.35,1.96,.16),BRICK,-.25)
			text("영업중",Vector3(-4,1.24,2.75),.37,LINE,-.25)
	# Bus exchange, railing reflectors, the teal covered walk and the stairs
	# across the last zebra are the last four driver-visible landmarks.
	for s in range(4277,4357,3):
		if not city.paint_clear(s,.25): continue
		mount=route.frame(s)
		block(Vector3(-1.8,.71,0),Vector3(.14,1.42,.14),INK)
		for y in [.73,1.25]: block(Vector3(-1.8,y,0),Vector3(.16,.165,.17),YELLOW)
	for s in [4291,4310,4329]:
		mount=route.frame(s)
		block(Vector3(-8.21,3.26,0),Vector3(3.84,.32,18.91),Color("#5d352f"))
		block(Vector3(-9.79,1.82,0),Vector3(.137,2.51,18.63),GLASS)
		for i in [-8,-4,0,4,8]:
			block(Vector3(-9.64,1.57,i),Vector3(.19,3.13,.2),CHARCOAL)
			block(Vector3(-9.48,1.57,i),Vector3(.17,1.77,1.27),LINE)
			block(Vector3(-8.86,.59,i),Vector3(.76,.17,2.73),TAUPE)
		block(Vector3(-7.12,2.52,8.09),Vector3(1.19,.74,.15),BLUE)
		text("버스",Vector3(-7.12,2.52,8.19),.36)
	for s in [4351,4365]:
		mount=route.frame(s)
		canopy(Vector3(-8,2.1,0),2.22,13.96,Color("#32807a"))
		block(Vector3(-9.8,1.35,0),Vector3(.17,2.7,13.98),GLASS)
	mount=route.frame(4374)
	for i in 5:
		roadside_vehicle(Vector3(-17,.02,-4.44+i*4.8),-.7,[LINE,STEEL,INK][i%3])
	for k in 4:
		var x: float=-6.3-k*.79
		for z in [-6.5,-7.74]: block(Vector3(x,.37,z),Vector3(.105,.67,.68),INK,0,true)
		span(Vector3(x,.43,-6.5),Vector3(x,.89,-7.65),.091,.094,STEEL)
		block(Vector3(x,.94,-7),Vector3(.31,.14,.43),INK)
	mount=route.frame(route.marks[6]-15)
	var square:=mount
	block(Vector3(9,-.086,-42),Vector3(58,.15,29),Color("#9f9487"))
	for k in range(-2,3):
		mount=square.translated_local(Vector3(k*18-1,0,-54))
		tower(Vector3.ZERO,17.9,17,18+(k%3)*3,Color("#bcb29f"))
		for f in 3:
			block(Vector3(0,2.29+3.56*f,8.6),Vector3(17.35,2.33,.24),GLASS)
			for col in 7: block(Vector3(col*2.3-7,2.25+3.56*f,8.79),Vector3(.12,2.32,.12),STEEL)
			var hue: Color=[BLUE,BRICK,Color("#335745")][(k+f+3)%3]
			block(Vector3(0,3.87+3.56*f,8.93),Vector3(17.57,1.11,.43),hue)
			text(["병점역 상가","노래연습장","식당"][(k+f+3)%3],Vector3(0,3.89+3.56*f,9.19),.76)
	mount=route.frame(route.marks[6]+16)
	for k in 9:
		block(Vector3(-5.49+k*.911,.033,22.68),Vector3(.46,.019,3.32),LINE)
	mount=square
	for x in [-6,13]:
		block(Vector3(x,5.3,-30),Vector3(.32,10.6,.34),CONCRETE)
		block(Vector3(x,9.41,-30),Vector3(.22,.16,3.33),INK)
		for z in [-1,0,1]:
			span(Vector3(x,9.66,-30+z),Vector3(x+9.5,9.09,-30+z),.038,.038,INK)
			span(Vector3(x+9.5,9.09,-30+z),Vector3(x+19,9.66,-30+z),.038,.038,INK)
	for i in 24:
		block(Vector3(6.32,.09+i*.171,-29-i*.32),Vector3(3.18,.183,.36),Color("#d2c9ad"))
	for x in [4.71,7.93]:
		span(Vector3(x,.08,-29),Vector3(x,4.15,-36.65),.22,.33,LINE)
		span(Vector3(x,1.09,-29),Vector3(x,5.16,-36.65),.11,.14,LINE)
		for k in 9: block(Vector3(x,.59+k*.51,-29-k*.96),Vector3(.09,1.08,.11),LINE)
		block(Vector3(x,2.59,-39),Vector3(.31,5.18,.33),STEEL)
	block(Vector3(6.32,4.08,-39),Vector3(3.6,.32,5.5),LINE)
	block(Vector3(6.32,5.91,-40),Vector3(3.5,3.5,3.7),GLASS)
	block(Vector3(6.32,7.77,-40),Vector3(4.07,.24,4.34),LINE)

func station() -> void:
	super.station()
	mount=route.frame(route.length)
	for x in [-2.23,2.23]:
		for z in [6,7.5,9.0]:
			block(Vector3(x,.47,z),Vector3(.148,.93,.15),Color("#d85629"))
			block(Vector3(x,.76,z),Vector3(.16,.17,.16),LINE)
	block(Vector3(3.89,1.62,10.64),Vector3(.139,3.24,.139),STEEL)
	block(Vector3(3.89,2.98,10.64),Vector3(1.02,1.02,.14),BRICK,0,true)
	block(Vector3(3.89,2.98,10.73),Vector3(.797,.19,.046),LINE)
	block(Vector3(3.89,2.12,10.64),Vector3(1.27,.49,.13),LINE)
	text("출구 전용",Vector3(3.89,2.12,10.72),.253,INK)
	for k in range(-3,4):
		block(Vector3(k*3.08,-.005,-11.61),Vector3(.085,.04,6.64),LINE)
		block(Vector3(k*3.08+.94,.096,-13.18),Vector3(1.62,.193,.25),YELLOW)
