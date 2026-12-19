extends "res://scripts/home_district.gd"

# The return trip sees the back of the interchange, then the rail corridor
# on the right. All setbacks are relative to the actual carriageway edges.
const HS_STONE := Color("#b7aa98")
const HS_WALL := Color("#968f80")
const HS_FRAME := Color("#404445")
const HS_CREAM := Color("#e1dec9")
const HS_STATION := Color("#2c7068")
const HS_GRID := Color("#537363")
const HS_GIRDER := Color("#83973d")

func home_station() -> void:
	hs_gate()
	hs_exit_view()
	hs_interchange()
	hs_station_street()
	hs_railway()
	hs_garage()
	hs_school()
	hs_cutting()
	hs_apartments()
	hs_power_lines()
	hs_banks()
	# The roof over the ticket machine and the girders must not obscure
	# the driver in the overhead camera. Batch those pieces separately.
	var roads:=groups
	var ground:=world
	groups={}
	world=Node3D.new()
	ground.add_child(world)
	mount=route.frame(5)
	canopy(Vector3(0,3.39,0),2.61,7.8,Color("#247eaa"))
	for k in range(-3,4):
		var x:=k*.68
		block(Vector3(x,3.41+sqrt(2.61*2.61-x*x),0),Vector3(.058,.067,7.8),HS_FRAME)
	block(Vector3(0,5.9,3.91),Vector3(4.2,.65,.1),HS_CREAM)
	text("KORAIL",Vector3(0,5.91,3.98),.42,BLUE)
	hs_overpass()
	flush()
	for part in world.get_children():
		if part is VisualInstance3D: part.layers=4
	world=ground
	groups=roads
	mount=Transform3D.IDENTITY

# Parking payment island, plate reader, fare board and the green-tinted
# station concourse beside the blue roof. The movable arm belongs to the road.
func hs_gate() -> void:
	mount=route.frame(5)
	block(Vector3(-2.31,.105,.2),Vector3(1.13,.21,6.95),HS_WALL)
	for k in 12:
		block(Vector3(-1.753,.117,3.38-k*.55),Vector3(.053,.19,.53),INK if k%2 else YELLOW)
	var blue:=Color("#214d81")
	for z in [1.51,-.28]:
		block(Vector3(-2.15,1.02,z),Vector3(.66,1.71,.58),blue)
		block(Vector3(-2.15,1.54,z+.29),Vector3(.55,.51,.06),HS_CREAM)
		block(Vector3(-2.15,1.55,z+.331),Vector3(.43,.41,.03),INK)
		block(Vector3(-2.15,1.2,z+.32),Vector3(.45,.13,.042),BRICK)
		block(Vector3(-2.15,1.15,z+.349),Vector3(.24,.042,.02),YELLOW)
		block(Vector3(-2.15,.75,z+.3),Vector3(.59,.25,.032),LINE)
		text("KORAIL",Vector3(-2.15,.76,z+.33),.1,BLUE)
	block(Vector3(-2.33,2.18,1.49),Vector3(1.3,.53,.24),HS_FRAME)
	block(Vector3(-2.33,2.18,1.62),Vector3(1.2,.45,.03),INK)
	text("출구   EXIT",Vector3(-2.33,2.18,1.646),.181,YELLOW)
	for x in [-2.73,2.51]:
		for z in [-3.74,3.72]:
			block(Vector3(x,1.78,z),Vector3(.122,3.56,.122),STEEL)
			for y in [.54,1.53,2.52]: block(Vector3(x,y,z),Vector3(.132,.22,.13),BRICK)
	for z in [-1.09,-2.33,2.74]:
		hs_post(-2.07,z)
	mount=mount.translated_local(Vector3(2.53,0,-3.13)).rotated_local(Vector3.UP,-.86)
	for x in [-.9,.9]: block(Vector3(x,1.38,0),Vector3(.065,2.76,.08),STEEL)
	block(Vector3(0,1.71,0),Vector3(1.81,1.93,.089),Color("#34465a"))
	block(Vector3(0,2.45,.054),Vector3(1.76,.4,.03),BLUE)
	text("공영주차장 이용 안내",Vector3(0,2.45,.081),.143)
	text("주차 요금       무인 정산",Vector3(0,2.03,.063),.113)
	for k in 6:
		block(Vector3(-.07,1.83-.113*k,.054),Vector3(1.48-k%3*.15,.034,.02),HS_CREAM)
	text("병점역",Vector3(.47,.991,.064),.179)
	mount=route.frame(0)
	block(Vector3(13,.02,.67),Vector3(18,.077,18),Color("#656465"))
	for i in 4:
		roadside_vehicle(Vector3(6.61+i*2.63,.06,1.13),PI,[STEEL,LINE,INK,HS_STONE][i])
	for k in 5: hs_post(3.36,k*1.36-3.88)
	var concourse:=mount.translated_local(Vector3(15.3,0,-3.69)).rotated_local(Vector3.UP,-PI*.5)
	mount=concourse
	canopy(Vector3(0,3.03,0),3.24,22,HS_STATION)
	for k in range(-4,5):
		var z:=k*2.58
		for x in [-3.17,3.17]:
			block(Vector3(x,1.65,z),Vector3(.13,3.3,.13),HS_FRAME)
			for y in [1.39,2.93]: block(Vector3(x,y,z),Vector3(.147,.129,2.6),STEEL)
	block(Vector3(0,2.93,-11.67),Vector3(12,5.86,8),HS_CREAM)
	block(Vector3(0,2.11,-7.54),Vector3(8,3.21,.38),GLASS)
	block(Vector3(0,4.06,-7.33),Vector3(8.41,.83,.31),BLUE)
	text("병점역   Byeongjeom",Vector3(0,4.06,-7.11),.521)

# Station access street directly opposite the ticket machine. Its stair,
# low shops, suspended cables and streetlights frame the outbound view.
func hs_exit_view() -> void:
	mount=route.frame(0)
	# Rear-view landmarks are part of the opening sight line.
	block(Vector3(0,-.18,17.2),Vector3(53,.28,39.8),Color("#656568"))
	for i in range(-6,7):
		var x:=i*2.74
		roadside_vehicle(Vector3(x,0,32.4),PI if i%3 else 0,[INK,STEEL,HS_CREAM,LINE][(i+6)%4])
		block(Vector3(x-1.29,-.025,31.9),Vector3(.083,.026,5.72),LINE)
	for i in range(7,28,3):
		roadside_vehicle(Vector3(8.16,0,i),PI*.5,[HS_CREAM,STEEL,HS_FRAME][int(i/3)%3])
	block(Vector3(0,1.2,36),Vector3(41,2.4,.28),HS_GRID)
	block(Vector3(0,4.14,42),Vector3(61,.52,4.48),BLUE)
	for x in range(-20,21,5): block(Vector3(x,2,42),Vector3(.18,4,.18),HS_FRAME)
	for i in range(-2,3): tower(Vector3(i*28,-.3,76+abs(i)*7),19,16,26+i*3,HS_STONE)
	for y in [7.96,8.24,8.37,9.12]:
		var a:=Vector3(-16,y, -10.2)
		var b:=Vector3(24,y+.41,-13.8)
		var low:=(a+b)*.5-Vector3.UP*(.26+fmod(y,.24))
		span(a,low,.04,.04,HS_FRAME)
		span(low,b,.04,.04,HS_FRAME)
	for side in [-1,1]:
		var x: float=side*8.32
		block(Vector3(x,.063,-68),Vector3(4.2,.16,74),HS_STONE)
		for z in [-36,-57,-78,-99]:
			block(Vector3(x,4.86,z),Vector3(.16,9.71,.16),STEEL)
			span(Vector3(x,9.51,z),Vector3(x-side*2.47,9.88,z),.11,.089,STEEL)
			block(Vector3(x-side*2.46,9.91,z),Vector3(.81,.137,.31),INK)
			if z< -57:
				tower(Vector3(x*2.37,-.05,z),17.46,18.73,16.31+side*(z+88)*.63,HS_STONE)
				if side>0: hd_pine(Vector3(x,0,z+5.1),8.14)
				var street:=mount
				mount=mount.translated_local(Vector3(x*1.31,0,z)).rotated_local(Vector3.UP,-side*PI*.5)
				block(Vector3(0,1.69,.13),Vector3(17,3.32,.52),GLASS)
				block(Vector3(0,3.58,.25),Vector3(17.13,.94,.63),HS_GRID if z< -85 else BRICK)
				text("부동산" if z< -85 else "병점역 상가",Vector3(0,3.58,.61),.65)
				mount=street
	block(Vector3(0,-.132,-72),Vector3(12.42,.19,88),Color("#515053"))
	for k in range(40,104,6): block(Vector3(-1.34,-.029,-k),Vector3(.116,.013,3.01),LINE)
	mount=mount.translated_local(Vector3(-19.9,0,-32.6))
	block(Vector3(-5.1,2.53,-9),Vector3(3.8,5.06,15.8),HS_STONE)
	block(Vector3(-5.1,5.09,-8.96),Vector3(4,.29,16.1),HS_CREAM)
	for k in 27:
		var y:=k*.17
		var x:=-k*.34+5.37
		block(Vector3(x,y+.082,0),Vector3(.361,.17,2.41),HS_CREAM)
		if k%3==0:
			for z in [-1.15,1.15]: block(Vector3(x,y+.64,z),Vector3(.072,1.21,.068),STEEL)
	for z in [-1.15,1.15]:
		span(Vector3(5.55,-.14,z),Vector3(-3.79,4.53,z),.16,.29,HS_FRAME)
		span(Vector3(5.55,1.24,z),Vector3(-3.79,5.91,z),.111,.087,STEEL)
	block(Vector3(-4.84,4.78,.03),Vector3(3.57,.31,3.43),HS_STONE)
	block(Vector3(-4.84,7.51,.03),Vector3(4.13,.16,3.66),HS_CREAM)
	for x in [-6.53,-3.15]:
		for z in [-1.38,1.37]: block(Vector3(x,6.1,z),Vector3(.12,2.81,.12),STEEL)
	tower(Vector3(-17,0,-24),18,16,26,HS_STONE)
	tower(Vector3(-1,0,-16),19,11,12.8,HS_CREAM)
	for i in 6:
		var p:=Vector3(-9+i*3.12,2.36,-10.39)
		block(p,Vector3(2.81,3.97,.35),GLASS)
		block(p+Vector3.UP*2.14,Vector3(3.06,.69,.54),BLUE)
	mount=route.frame(0)
	for x in [-27.1,-6.1,15.1]:
		tower(Vector3(x,0,-123+x*.19),19.8,14,17.5-x*.26,Color("#ae927f"))
	for i in 6:
		var x: float=-4.36 if i%2 else 4.55
		roadside_vehicle(Vector3(x,0,-43.2-i*7.51),PI if i%2 else 0,[LINE,INK,STEEL][i%3])
	for x in [9.36,15.28]:
		for i in range(7):
			block(Vector3(x,2.54+i*.93,-31.61),Vector3(.18,.68,.25),HS_FRAME)
	block(Vector3(-7.54,3.39,-47.5),Vector3(.25,6.78,.25),STEEL)
	block(Vector3(-7.54,4.65,-47.29),Vector3(1.43,3.14,.27),BLUE)
	text("병\n점\n역",Vector3(-7.54,4.65,-47.11),.724)
	block(Vector3(-7.54,3.09,-47.28),Vector3(1.46,.35,.31),YELLOW)
	block(Vector3(-6.24,5.5,-32.01),Vector3(3.89,.71,.13),BLUE)
	text("병점로",Vector3(-6.24,5.5,-31.93),.432)
	var kiosk:=hd_side(35,1,3.5)
	mount=kiosk
	block(Vector3(0,1.39,0),Vector3(2.24,2.78,2.07),HS_STONE)
	block(Vector3(0,1.77,0),Vector3(2.35,1.18,2.12),GLASS)
	block(Vector3(0,2.85,0),Vector3(2.75,.18,2.47),HS_FRAME)
	for x in [-1.13,1.13]:
		for z in [-1.04,1.04]: block(Vector3(x,1.48,z),Vector3(.144,2.84,.121),HS_CREAM)

func hs_post(x: float,z: float) -> void:
	block(Vector3(x,.41,z),Vector3(.094,.82,.094),Color("#df611c"))
	for y in [.53,.68]: block(Vector3(x,y,z),Vector3(.105,.067,.105),HS_CREAM)
	block(Vector3(x,.03,z),Vector3(.22,.06,.22),HS_FRAME)

# Keep the angled corner's display windows and fascia legible while
# the driver is still looking straight out of the car park.
func hs_interchange() -> void:
	var green:=Color("#24382f")
	hd_store(34,-1,11.7,4,"OOZY COFFEE",green,"궁서체 헤어",4.14)
	block(Vector3(0,4.58,.37),Vector3(11.44,.91,.41),HS_CREAM)
	text("GUNGSEOCHAE HAIR",Vector3(0,4.58,.611),.521,HS_FRAME)
	hd_store(47.5,-1,14.9,6,"A TWOSOME PLACE",Color("#244558"),"",4.41)
	block(Vector3(0,7.14,.65),Vector3(14.68,13.68,.21),Color("#456979"))
	for i in range(-7,8): block(Vector3(i,7.14,.79),Vector3(.064,13.65,.1),HS_CREAM)
	for i in 5:
		block(Vector3(0,.39+i*3.35,.81),Vector3(14.77,.17,.1),STEEL)
	block(Vector3(-1.2,3.54,.92),Vector3(11.4,1.05,.2),Color("#254857"))
	text("A TWOSOME PLACE",Vector3(-1.2,3.56,1.046),.65)
	block(Vector3(4.86,3.56,1.041),Vector3(.31,.31,.08),BRICK)
	for j in 19:
		block(Vector3(-6.23,4.25+j*.49,.95),Vector3(2.28,.146,.26),HS_STONE)
	var navy:=Color("#313849")
	hd_store(68,-1,15.4,7,"안경",Color("#ba8e37"),"병점경희한의원",4.9)
	# The rounded blue hearing-aid corner wraps into the pharmacy alley.
	var corner:=mount
	for j in 5:
		var a:=-(j+.5)*PI/10
		mount=corner.translated_local(Vector3(-7.72+2.11*sin(a),0,-1.91+2.11*cos(a))).rotated_local(Vector3.UP,a)
		block(Vector3(0,10.08,0),Vector3(.729,20.14,.43),GLASS)
		for k in 6:
			block(Vector3(0,3.53+3.34*k,.235),Vector3(.745,1.08,.15),navy if k!=0 else HS_STONE)
		block(Vector3(.342,10.08,.246),Vector3(.068,20.14,.1),STEEL)
	mount=corner
	for j in 2:
		block(Vector3(-2.16,9.92+j*6.68,.48),Vector3(11.07,2.6,.53),navy)
		text("보 청 기" if not j else "게 임 랜 드",Vector3(-2.16,9.93+j*6.68,.78),1.48)
	# Long red-edged roof covers the outbound transfer stops and benches.
	for i in range(45,98,6):
		var edge:=route.outer(i)
		mount=route.frame(i).translated_local(Vector3(edge+2.85,0,0))
		block(Vector3(0,3.97,0),Vector3(5.08,.29,6.13),HS_FRAME)
		for y in [3.89,4.05]: block(Vector3(-2.56,y,0),Vector3(.078,.079,6.12),BRICK)
		block(Vector3(-1.45,3.79,0),Vector3(.176,.085,4.24),LINE)
		block(Vector3(.92,2,0),Vector3(.36,4,.33),HS_FRAME)
		for x in [-1.82,1.82]:
			span(Vector3(.92,2.59,0),Vector3(x,3.83,0),.161,.205,HS_FRAME)
		if i%4==1:
			block(Vector3(.84,1.59,.23),Vector3(.164,2.53,4.79),GLASS)
			block(Vector3(.44,.61,.23),Vector3(.61,.16,3.5),HS_STONE)
			for z in [-1.22,1.22]: block(Vector3(.44,.34,z),Vector3(.12,.57,.126),STEEL)
		else:
			block(Vector3(-.61,3.24,0),Vector3(2.56,.81,.13),INK)
			text("병점역   환승센터",Vector3(-.61,3.28,.086),.255,YELLOW)
	mount=route.frame(68)
	block(Vector3(route.outer(68)+11.31,4.7,0),Vector3(11.6,9.4,58),Color("#9a9b92"))
	block(Vector3(route.outer(68)+5.41,5.8,0),Vector3(.25,3.68,54),GLASS)

func hs_station_street() -> void:
	# A short gap leads to the arcade. The blocks recede in height at
	# the real-estate corner as the rail fence opens on the right.
	for shop in [
		[81.2,10.8,5,"약천 건강식품",Color("#308491"),"병점치과"],
		[94.7,15.7,5,"PARIS BAGUETTE",Color("#243a52"),"베이커리"],
		[110,13.7,7,"병점 국수",Color("#693934"),"고니디자인"],
		[124,13.4,5,"LUNA PC",INK,"노래연습장"],
		[139,15.7,6,"7-ELEVEN",Color("#207456"),"태권도"],
		[155,15,5,"행복 공인중개사",Color("#157880"),"학원"],
		[179,17,5,"커피",Color("#875449"),"노래방"],
		[196,15.6,4,"부동산",BLUE,""]
	]:
		hd_store(shop[0],-1,shop[1],shop[2],shop[3],shop[4],shop[5],4.65)
		if shop[0]==139:
			for i in 3: block(Vector3(0,2.9+i*.09,.62),Vector3(15.64,.092,.18),[YELLOW,LINE,BRICK][i])
		if shop[0] in [110,139,155]:
			block(Vector3(-4.4,11.96,.53),Vector3(2.18,5.82,.65),HS_CREAM)
			text("부\n동\n산" if shop[0]==155 else "학\n원",Vector3(-4.4,11.96,.88),1.08,BLUE)
	# Low station forecourt and the broad elevated office across the tracks.
	mount=route.frame(132)
	tower(Vector3(route.outer(132)+18,0,0),22,43,14.4,Color("#b3a78f"))
	mount=route.frame(224).translated_local(Vector3(route.outer(224)+33,0,0)).rotated_local(Vector3.UP,-.81)
	block(Vector3(0,21,-8),Vector3(51,42,16),Color("#616d7d"))
	block(Vector3(0,22,.16),Vector3(49,39,.6),Color("#37485a"))
	for i in range(-24,25,2):
		block(Vector3(i,23,.63),Vector3(.71,39,.65),HS_CREAM)
	for i in range(5,42,3):
		block(Vector3(0,i,.44),Vector3(49,.19,.22),STEEL)
	for i in [-15,8]: block(Vector3(i,22,.96),Vector3(3.73,44,.73),HS_FRAME)
	hd_store(251,-1,21,6,"안경",HS_FRAME,"",5.5)
	hd_store(266,1,17,4,"공인중개사",Color("#924132"),"",6.1)
	mount=route.frame(280).translated_local(Vector3(route.inner(280)-9,0,0)).rotated_local(Vector3.UP,PI*.5)
	block(Vector3(0,3.59,-8),Vector3(32,7.18,16),Color("#986f57"))
	for i in range(-12,15,4):
		block(Vector3(i,2.59,.11),Vector3(3.57,4.98,.28),GLASS)
		block(Vector3(i-1.95,3.76,.39),Vector3(.35,7.49,.67),Color("#8c614d"))
	tower(Vector3(0,7.21,-10),30,15,27,Color("#fff0ce"))
	# Return-side pocket stop and the tall public banner frame beside it.
	for s in [334,542]:
		mount=route.frame(s).translated_local(Vector3(route.outer(s)+1.99,0,0))
		canopy(Vector3(0,1.66,0),1.16,6.42,BLUE,0)
		block(Vector3(-.98,1.79,3.68),Vector3(.122,3.58,.122),STEEL)
		block(Vector3(-.98,3.26,3.68),Vector3(1.11,.69,.12),BLUE)
		text("BUS",Vector3(-.98,3.27,3.761),.28)
	for s in [320,1630,1641]:
		hs_banner(s)
	hd_store(426,1,14.91,4,"Moon Pet",HS_FRAME,"",6.32)
	for i in range(357,451,34):
		hd_flat(i,-1,38,24,27)
	for i in range(384,590,23):
		if i in [430,453,545]: continue
		hd_flat(i,1,12.4+2.92*(i%3),16.8,17.7)
		mount=route.frame(i)
		for j in [-5,4]:
			roadside_vehicle(Vector3(route.outer(i)+5.22,.16,j),-PI*.46,[HS_CREAM,INK,STEEL][(i+j)%3])

func hs_banner(s: int) -> void:
	mount=hd_side(s,1,4.32).rotated_local(Vector3.UP,-.97)
	for x in [-3.6,3.6]: block(Vector3(x,2.95,0),Vector3(.127,5.9,.144),HS_FRAME)
	for i in 6:
		block(Vector3(0,.92+i*.83,0),Vector3(7.18,.774,.083),HS_CREAM)
		var c: Color=[INK,BLUE,BRICK,HS_GRID][i%4]
		var words: String=["아파트 입주 안내","미술 · 음악 · 체육","상가 임대","중등 수학  수강생 모집","장수돌침대","현수막 지정 게시대"][(i+s)%6]
		text(words,Vector3(0,.926+i*.83,.058),.447,c)
		for x in [-3.18,3.18]: block(Vector3(x,.926+i*.83,.049),Vector3(.39,.49,.02),c)

# Face the rails with a series of short flat panels to follow each bend.
# Side -1 is the far pavement unless it is a divided road.
func hs_wall(start: float,finish: float,side: int,setback: float,height: float,paint_color: Color,top: Color,cap:=.0) -> void:
	var s:=start
	while s<finish-.001:
		var e:=minf(s+4.4,finish)
		var a:=route.spot(s,(route.outer(s) if side==1 else route.inner(s))+side*setback)
		var b:=route.spot(e,(route.outer(e) if side==1 else route.inner(e))+side*setback)
		var length:=a.distance_to(b)
		mount=Transform3D(Basis.looking_at(a.direction_to(b)),(a+b)*.5)
		block(Vector3(0,height*.5,0),Vector3(.34,height,length+.1),paint_color)
		block(Vector3(0,height,0),Vector3(.43,.151,length+.1),top)
		block(Vector3(0,(height+cap)*.5,length*.5),Vector3(.488,height+cap,.18),top)
		if cap>0:
			block(Vector3(0,height+cap*.5,0),Vector3(.091,cap,length+.05),GLASS)
			for y in [.26,1.0]:
				block(Vector3(0,height+cap*y,0),Vector3(.15,.074,length+.1),top)
		if height>3.2:
			for k in [1,2,3]:
				block(Vector3(-side*.176,height*k*.25,0),Vector3(.03,.038,length),top)
		s=e

func hs_rail(start: int,finish: int,side: int,setback: float,tint: Color,school:=false) -> void:
	for s in range(start,finish,3):
		var x: float=(route.outer(s) if side>0 else route.inner(s))+side*setback
		mount=route.frame(s)
		block(Vector3(x,.642,1.48),Vector3(.105,1.18,.129),tint)
		for y in [.39,1.16]:
			block(Vector3(x,y,0),Vector3(.091,.068,3.23),tint)
		if school:
			block(Vector3(x,.75,0),Vector3(.096,.36,1.9),BLUE)
			if s%9==0: text("어린이 보호구역",Vector3(x-side*.064,.75,0),.195,LINE,-side*PI*.5)
			for z in [-1,.99]: block(Vector3(x,.79,z),Vector3(.065,.74,.07),tint)
		else:
			for k in range(-3,4): block(Vector3(x,.754,k*.389),Vector3(.039,.834,.041),tint)

func hs_railway() -> void:
	hs_rail(111,208,1,.51,STEEL)
	hs_wall(169,256,1,2.82,.71,HS_WALL,HS_GRID,1.76)
	for s in range(156,380,7):
		mount=route.frame(s)
		for x in [18.76,20.14,24.76,26.14]:
			block(Vector3(x,.118,0),Vector3(.094,.22,7.16),HS_FRAME)
		if s%28==16:
			for x in [16.64,28.17]:
				block(Vector3(x,4.3,0),Vector3(.189,8.6,.18),HS_FRAME)
			for y in [7.6,8.52]:
				block(Vector3(22.43,y,0),Vector3(11.81,.114,.134),HS_FRAME)
			for i in 10:
				span(Vector3(16.6+i*1.16,7.6+i%2*.93,0),Vector3(17.76+i*1.16,8.53-i%2*.93,0),.082,.07,HS_FRAME)
			for x in [19.45,25.45]:
				block(Vector3(x,6.83,0),Vector3(.05,.046,28.5),INK)
	hs_wall(339,399,-1,3.32,2.14,HS_WALL,HS_FRAME,3.66)
	hs_wall(412,440,-1,3.32,2.41,HS_WALL,HS_FRAME,3.39)
	hs_wall(460,478,-1,3.32,2.41,HS_WALL,HS_FRAME,3.39)
	hs_rail(337,390,-1,.64,HS_FRAME)
	hs_rail(415,438,-1,.64,HS_FRAME)
	hs_rail(461,473,-1,.64,HS_FRAME)

# Cream parking garage with an exposed, curved spiral at the far corner.
func hs_garage() -> void:
	mount=route.frame(513).translated_local(Vector3(route.inner(513)-16,0,0))
	for k in 5:
		var h:=k*3.12
		block(Vector3(-2,h+.82,0),Vector3(19.4,1.62,31.3),HS_CREAM)
		block(Vector3(-2,h+2.25,0),Vector3(18.97,1.29,30.82),HS_FRAME)
		for i in range(-14,16,5): block(Vector3(7.46,h+1.56,i),Vector3(.46,3.12,.49),HS_STONE)
		for j in 12:
			var a:=j*PI/12
			var b:=a+PI/12
			var p:=Vector3(2.94+cos(a)*5.75,h+.86+j*.126,-15.39-sin(a)*5.75)
			var q:=Vector3(2.94+cos(b)*5.75,p.y+.126,-15.39-sin(b)*5.75)
			span(p,q,.29,1.46,HS_CREAM)
		block(Vector3(2,h+1.9,-16),Vector3(9.09,2.96,7.93),INK)
	block(Vector3(7.91,6,8),Vector3(.33,4.41,4.41),BLUE)
	text("P",Vector3(8.12,6,8),2.82,LINE,PI*.5)
	hs_wall(558,638,-1,4.2,4.42,HS_CREAM,HS_STONE)
	hd_store(582,1,22,4,"공인중개사",Color("#a36832"),"",5.2)
	mount=route.frame(617).translated_local(Vector3(route.outer(617)+9,0,0))
	block(Vector3(0,3.92,0),Vector3(11,7.84,17),Color("#8b5545"))
	for x in [-5.41,-.51]:
		for k in range(-6,8,3):
			block(Vector3(x,4.04,k),Vector3(.44,3.92,1.11),GLASS)
	for i in [-1,1]:
		span(Vector3(0,7.75,i*8.9),Vector3(0,8.71,0),11.6,.315,HS_FRAME)
	block(Vector3(-1.77,9.67,0),Vector3(.201,3.24,.182),HS_FRAME)
	block(Vector3(-1.77,10.75,0),Vector3(.202,.19,2.04),HS_FRAME)

func hs_school() -> void:
	# Parallel aquamarine flyover behind the red brick houses. Once
	# the car crosses the school junction its abutment fills the right.
	var aqua:=Color("#5c8882")
	var trim:=Color("#435055")
	for s in range(637,824,8):
		mount=hd_side(s,1,28.0-12.4*smoothstep(700,834,s))
		block(Vector3(0,9.54,0),Vector3(17,.91,9.22),HS_WALL)
		for x in [-7.7,-3,3,7.7]:
			block(Vector3(x,8.32,0),Vector3(.42,1.82,9.22),aqua)
			block(Vector3(x,7.53,0),Vector3(.88,.19,9.22),aqua.darkened(.15))
		block(Vector3(-8.16,10.43,0),Vector3(.39,.91,9.24),HS_FRAME)
		block(Vector3(-8.17,11.53,0),Vector3(.12,1.39,9.24),Color("#8db3a3"))
		for z in [-3,-1,1,3]: block(Vector3(-8.22,11.11,z),Vector3(.13,2.31,.107),trim)
		if s%24==13:
			block(Vector3(0,6.72,0),Vector3(16.4,1.5,2.35),HS_WALL)
			for x in [-5,5]: block(Vector3(x,3,0),Vector3(1.81,6,1.94),HS_STONE)
	hs_wall(655,730,1,3.2,.44,HS_STONE,HS_GRID,1.98)
	hs_wall(757,795,1,5.2,1.66,HS_WALL,HS_GRID,1.94)
	for s in [681,706,769]:
		mount=hd_side(s,1,8.4)
		block(Vector3(0,3.25,0),Vector3(8.88,6.5,14.2),Color("#a56f55"))
		block(Vector3(0,6.52,0),Vector3(9.47,.341,14.94),Color("#4c756d"))
		for z in [-5,0,5]:
			block(Vector3(-4.47,4.29,z),Vector3(.18,1.92,2.34),GLASS)
	# Raised playground, low illustrated walls and alternating colours
	# behind the pedestrian fence, not a continuous roadside building.
	hs_rail(679,723,1,.52,YELLOW,true)
	hs_rail(753,807,1,.56,YELLOW,true)
	hs_rail(664,727,-1,.52,YELLOW,true)
	hs_rail(755,801,-1,.52,YELLOW,true)
	for s in range(650,824,3):
		if abs(s-753)<12: continue
		mount=hd_side(s,-1,3.63)
		var tint: Color=[Color("#a99d45"),Color("#66816b"),Color("#628899")][int(s/6)%3]
		block(Vector3(0,1.18,0),Vector3(.49,2.36,3.19),HS_STONE)
		block(Vector3(0,2.38,0),Vector3(.52,.14,3.22),HS_FRAME)
		for i in 7:
			var h:=1.48+.35*cos((s+i*.43)*.69)
			block(Vector3(0,2.38+h*.5,i*.43-1.19),Vector3(.116,h,.282),tint)
		if s%9==2: hd_pine(Vector3(-2.69,1.68,0),9.6+s%5)
	for s in [694,767]:
		mount=hd_side(s,-1,35)
		block(Vector3(0,9.15,0),Vector3(18,18.3,59),Color("#b68666"))
		for k in 5:
			block(Vector3(9.08,2.4+3.53*k,0),Vector3(.25,2.06,55),GLASS)
		for i in range(-28,29,3): block(Vector3(9.22,9.12,i),Vector3(.12,18.28,.22),HS_CREAM)
	mount=hd_side(803,-1,3.1)
	block(Vector3(0,1.09,0),Vector3(.49,2.18,8.22),HS_WALL)
	text("병점고등학교",Vector3(.29,1.13,0),.64,HS_CREAM,PI*.5)

func hs_banks() -> void:
	# The shoulders are built into the slope on the divided stretch.
	# Leave the gap for the open cutting instead of paving across it.
	mount=Transform3D.IDENTITY
	for s in range(846,1854,6):
		var inside:=s>=1548 and s<1818
		var offset: float=route.inner(s)-(15.27 if inside else 0)
		var a:=route.spot(s,offset-24,-.33)
		var b:=route.spot(s+6,offset-24,-.33)
		span(a,b,48.4,.26,Color("#827865"))
	for s in range(1491,1546,3):
		mount=hd_side(s,-1,4.63)
		block(Vector3(0,.15,0),Vector3(7.64,.38,3.16),HS_STONE)
		block(Vector3(0,.69,0),Vector3(6.24,1.32,4.67),Color("#566344"),0,true)
		if s%9==0: hd_pine(Vector3(-1.37,0,0),6.2)
	for s in [848,904,969,1035,1113,1208,1348,1415,1553]:
		hd_flat(s,1,34.0+s%24,68.2,24.3)
	for s in [238,281,332,381,554,662,698,773]:
		hd_flat(s,1,22+s%8,67.4,28.7)
	for s in [516,574,621,763]:
		hd_flat(s,-1,19+s%11,47.1,21.41)
	for s in range(751,847,6):
		mount=hd_side(s,1,17.5)
		hd_pine(Vector3(s%5,0,0),6.31+s%4)
	hd_wood(969,991,1,6.12)
	hd_wood(1005,1054,1,15.92)
	for s in range(843,919,7):
		mount=hd_side(s,-1,10.6)
		hd_pine(Vector3(-s%4,0,0),7.11+s%6)
	# The reflective end of the divider is a stronger landmark in the
	# approach than lettering on the deck, especially in the shade.
	mount=hd_side(1018,-1,.59)
	block(Vector3(0,.99,0),Vector3(.134,1.98,.13),STEEL)
	block(Vector3(0,.58,.05),Vector3(.91,.87,.16),HS_FRAME)
	for i in range(-1,2):
		var a:=Vector3(.26*i-.11,.23,.159)
		span(a,a+Vector3(.23,.68,0),.03,.136,LINE)
	block(Vector3(0,1.48,0),Vector3(.57,.57,.082),YELLOW,0,true)
	block(Vector3(0,2.12,0),Vector3(.91,.91,.105),HS_CREAM,0,true)
	block(Vector3(0,2.12,.04),Vector3(.83,.83,.091),BLUE,0,true)
	var p:=Vector3(.184,1.94,.097)
	for target: Vector3 in [Vector3(-.19,2.31,.097),Vector3(-.107,1.94,.097),Vector3(.183,2.24,.101)]:
		span(p,target,.041,.086,LINE)

func hs_cutting() -> void:
	hs_wall(844,925,1,1.54,5.89,Color("#817764"),Color("#665f53"))
	hs_wall(925,965,1,1.54,3.49,HS_WALL,Color("#776859"))
	for s in range(847,956,7):
		mount=hd_side(s,1,3.4)
		var y:=5.79 if s<925 else 3.4
		block(Vector3(5.02,y*.49,0),Vector3(13.46,y,7.77),Color("#88715a"))
		hd_pine(Vector3(1.91,y-.39,0),7.58+s%4)
	# Above the stone embankment the concrete ramps diverge.
	for s in range(842,931,3):
		mount=hd_side(s,-1,.43)
		steel_guard(0,true)
	for s in range(928,1022,5):
		mount=hd_side(s,-1,4.45)
		block(Vector3(-3.4,1.51,0),Vector3(7.41,3.02,5.27),Color("#806b54"))
		hd_pine(Vector3(-1.92,2.72,0),8.62+s%7)
	hs_wall(941,1017,-1,1.68,3.65,HS_WALL,HS_STONE)
	for s in [870,906,948,992]:
		hd_flat(s,-1,52+s%13,40.0,25)
	hd_store(996,1,22,3,"골프",HS_FRAME,"",12.0)
	mount=hd_side(996,1,17)
	block(Vector3(0,12.48,9),Vector3(3.53,6.42,3.86),HS_FRAME)
	block(Vector3(0,15.79,9),Vector3(4.21,.24,4.31),HS_STONE)
	# The glass elevator adjoins the tan enclosed footbridge.
	mount=hd_side(1054,1,4.86)
	block(Vector3(0,5.06,0),Vector3(3.16,10.12,3.46),Color("#587c81"))
	for y in range(1,11,2): block(Vector3(0,y,0),Vector3(3.46,.13,3.66),HS_FRAME)
	for x in [-1.66,0,1.66]:
		for z in [-1.76,1.76]: block(Vector3(x,5.22,z),Vector3(.138,10.44,.119),STEEL)
	for z in [-1.65,0,1.65]:
		block(Vector3(-1.65,5.22,z),Vector3(.157,10.44,.14),STEEL)
	block(Vector3(0,10.52,0),Vector3(3.91,.37,4.22),HS_FRAME)
	block(Vector3(-1.72,1.43,0),Vector3(.16,2.7,1.94),HS_FRAME)
	for z in [-.423,.423]: block(Vector3(-1.815,1.34,z),Vector3(.076,2.42,.8),STEEL)
	hs_rail(995,1058,1,.51,HS_FRAME)
	hs_rail(1024,1058,-1,1.11,HS_FRAME)
	hs_wall(1092,1154,-1,3.32,1.74,HS_WALL,HS_STONE)
	hd_wood(1094,1177,-1,4.71)
	for s in range(1081,1186,26):
		hd_flat(s,1,39,27,21)
	hs_wall(1110,1170,1,3.54,1.03,HS_STONE,HS_GRID,2.06)

func hs_overpass() -> void:
	# The two green carriageways cross at a skew. The cap beams and
	# columns sit behind the pedestrian rail, never in the driving lane.
	for s in [1027.5,1045.5]:
		mount=route.frame(s).rotated_local(Vector3.UP,-.17)
		block(Vector3(0,7.28,0),Vector3(103,.84,17.36),HS_WALL)
		for i in range(-8,9,4):
			var girder:=HS_GIRDER if abs(i)==8 else Color("#53652c")
			block(Vector3(0,6.21,i),Vector3(103,1.41,.32),girder)
			for y in [5.51,6.88]: block(Vector3(0,y,i),Vector3(103,.12,1.22),girder.darkened(.16))
		for z in [-8.41,8.41]:
			block(Vector3(0,8.11,z),Vector3(103,.87,.28),HS_STONE)
			block(Vector3(0,9.07,z),Vector3(103,1.27,.137),GLASS)
			for x in range(-45,46,3): block(Vector3(x,8.84,z+.07),Vector3(.107,1.92,.108),STEEL)
		for x in [route.inner(s)-6.5,route.outer(s)+5.7]:
			block(Vector3(x,4.94,0),Vector3(2.75,1.19,16.96),HS_STONE)
			for z in [-5.21,5.21]:
				block(Vector3(x,2.27,z),Vector3(2.08,4.54,2.12),HS_WALL)
				block(Vector3(x,3.93,z),Vector3(2.71,1.35,3.31),HS_STONE)
				for y in [3.68,4.62]: block(Vector3(x,y,z),Vector3(3.08,.09,3.66),HS_FRAME)
		for x in [-4,2,6]: block(Vector3(x,5.38,0),Vector3(.15,.068,13.96),LINE)
	mount=route.frame(1054)
	var end:=route.outer(1054)+4.86
	for i in 14:
		var x:=end-2.74*i
		var h:=6.27+.19*mini(i,14-i)
		var q:=6.27+.19*mini(i+1,13-i)
		for z in [-1.44,1.44]:
			span(Vector3(x,h+1.4,z),Vector3(x-2.74,q+1.4,z),.086,2.35,Color("#987b61"))
			for y in [.4,1.72,2.5]:
				span(Vector3(x,h+y,z+.062),Vector3(x-2.74,q+y,z+.062),.09,.102,HS_CREAM)
			block(Vector3(x,h+1.51,z),Vector3(.156,2.68,.17),HS_FRAME)
		span(Vector3(x,h,0),Vector3(x-2.74,q,0),3.37,.56,HS_CREAM)
		span(Vector3(x,h+2.81,0),Vector3(x-2.74,q+2.81,0),3.35,.24,HS_FRAME)

func hs_apartments() -> void:
	for s in [1195,1221,1248,1275]:
		hd_flat(s,1,56,27.5,20.7)
	hd_store(1198,-1,26,2,"세탁소",Color("#87372d"),"공인중개사",5.24)
	for s in range(1172,1326,38):
		hd_flat(s,-1,46,49,28)
	hs_wall(1175,1357,1,2.75,3.13,Color("#877765"),HS_FRAME,2.11)
	hs_rail(1236,1352,-1,1.18,HS_FRAME)
	hd_wood(1232,1360,-1,5.95)
	hd_store(1362,1,17,3,"천지",Color("#70652b"),"",9.4)
	mount=hd_side(1398,1,13.1)
	block(Vector3(0,4.4,0),Vector3(15,8.8,42),Color("#955c47"))
	block(Vector3(-7.54,3.74,0),Vector3(.18,6.41,34),INK)
	for z in range(-16,17,8): block(Vector3(-7.67,3.74,z),Vector3(.42,7.1,.35),HS_WALL)
	hs_wall(1423,1461,1,2.43,3.76,HS_WALL,HS_STONE)
	hs_wall(1514,1573,1,3.54,2.68,HS_WALL,HS_STONE)
	hs_rail(1513,1588,1,.53,HS_FRAME)
	hd_wood(1515,1564,1,5.67)
	mount=hd_side(1589,1,11)
	block(Vector3(0,11,0),Vector3(11,22,15),HS_CREAM)
	for i in 5:
		block(Vector3(0,2.81+3.55*i,7.55),Vector3(9.73,2.39,.18),GLASS)
		block(Vector3(-5.49,2.81+3.55*i,0),Vector3(.18,2.39,13.78),GLASS)
	for x in [-4.35,0,4.35]: block(Vector3(x,11,7.74),Vector3(.53,22,.37),HS_STONE)
	text("HANKOOK  MOVING",Vector3(0,19.81,7.96),.69,INK)
	hs_wall(1601,1788,1,3.49,2.23,Color("#796955"),HS_STONE)
	hs_rail(1611,1784,1,.51,HS_FRAME)
	for s in range(1541,1883,27):
		var h:=61.2+(s%4)*3.04
		hd_flat(s,1,h,31 if s<1788 else 41,24.8)
		for x in [-7.29,7.29]:
			block(Vector3(x,h*.5,8.24),Vector3(2.12,h+.5,.61),HS_FRAME)
			for i in range(4,int(h),3):
				block(Vector3(x,i,8.58),Vector3(1.27,1.35,.11),GLASS)
		if s<1788:
			mount=hd_side(s,1,7.75)
			for z in [-8,0,8]: hd_pine(Vector3(0,1.9,z),9.42+(s+z)%5)
	mount=hd_side(1776,1,.92)
	block(Vector3(0,4.09,0),Vector3(.22,8.18,.22),STEEL)
	block(Vector3(-4.86,7.91,0),Vector3(9.96,.134,.134),HS_FRAME)
	for x in [-2,-4.6,-8.21]:
		block(Vector3(x,7.66,0),Vector3(.13,.63,.13),STEEL)
		block(Vector3(x,7.41,0),Vector3(.38,.36,.72),HS_CREAM)
		block(Vector3(x,7.42,.37),Vector3(.26,.25,.11),INK)
	var shops:=[[1805,"식당",INK,"미용실"],[1828,"공인중개사",HS_GRID,"수학학원"],[1851,"약국",BRICK,"의원"],[1872,"우남 공인중개사",Color("#225e90"),"부동산"]]
	for shop in shops:
		var s: int=shop[0]
		var brand: Color=shop[2]
		hd_store(s,1,20,3,shop[1],brand,shop[3],6.27)
		block(Vector3(-6.32,4.86,.61),Vector3(3.41,7.66,.21),HS_CREAM)
		text("\n".join(shop[1].left(3).split("")),Vector3(-6.32,4.82,.74),1.31,brand)
	mount=hd_side(1878,1,1.06)
	block(Vector3(0,.72,0),Vector3(.74,1.29,.72),BRICK)
	block(Vector3(0,1.4,0),Vector3(.87,.18,.84),BRICK)
	hs_tunnel()
	hs_construction()

# Through lanes come up on our left after the bend. Join adjacent
# sections in the same road frame so neither portal leaves a gap.
func hs_tunnel() -> void:
	for s in range(1548,1816,4):
		var e:=s+4.0
		var a:=route.inner(s)-.31
		var b:=route.inner(e)-.31
		var y:=lerpf(-5.84,-.14,smoothstep(1601,1815,s))
		var q:=lerpf(-5.84,-.14,smoothstep(1601,1815,e))
		mount=Transform3D.IDENTITY
		for i in 4:
			var x:=2.16+i*3.63
			span(route.spot(s,a-x,y-.137),route.spot(e,b-x,q-.137),3.86,.251,Color("#585759"))
			if i in [1,3] and s%8==4:
				span(route.spot(s,a-x+1.82,y+.02),route.spot(e,b-x+1.82,q+.02),.14,.028,LINE)
		for x in [0,15.02]:
			var p:=route.spot(s,a-x,0)
			var v:=route.spot(e,b-x,0)
			mount=Transform3D(Basis.looking_at(p.direction_to(v)),(p+v)*.5)
			var length:=p.distance_to(v)+.1
			block(Vector3(0,.37+y*.5,0),Vector3(.51,.91-y,length),HS_WALL)
			block(Vector3(0,.79,0),Vector3(.56,.16,length),HS_STONE)
			block(Vector3(0,1.01,1.2),Vector3(.12,.47,.21),STEEL)
			block(Vector3(0,1.26,0),Vector3(.187,.18,length),STEEL)
		mount=route.frame(s)
		block(Vector3(a-7.71,y*.5+.16,0),Vector3(.49,.46-y,4.28),HS_FRAME)
		if s%36==0:
			block(Vector3(a-7.71,4.56,0),Vector3(.16,9.11,.16),STEEL)
			block(Vector3(a-7.71,9.06,0),Vector3(6.91,.12,.12),STEEL)
			for side in [-1,1]: block(Vector3(a-7.71+side*3.34,9.07,0),Vector3(.76,.17,.36),HS_FRAME)
	mount=hd_side(1548,-1,8.55)
	block(Vector3(0,-2.89,0),Vector3(15.71,5.82,.53),INK)
	block(Vector3(0,-.11,0),Vector3(16.3,.57,1.39),HS_STONE)
	for x in [-5,-3,3,5]: block(Vector3(x,-.62,.38),Vector3(.67,.2,.14),LINE)
	mount=hd_side(1765,-1,.68)
	for x in [-14.62,0]: block(Vector3(x,3.21,0),Vector3(.36,6.42,.36),STEEL)
	block(Vector3(-7.31,6.54,0),Vector3(15.2,.43,.38),STEEL)
	block(Vector3(-7.31,7.29,0),Vector3(12,1.51,.24),HS_WALL)
	for i in range(-13,-1,2): block(Vector3(i,7.26,.18),Vector3(.089,1.54,.13),STEEL)

func hs_construction() -> void:
	for s in [1496,1553,1618,1689,1744,1820]:
		hd_flat(s,-1,57+s%15,78,27)
	hs_wall(1562,1825,-1,29,3.73,Color("#b3b7ae"),STEEL)
	for s in [1628,1722]:
		mount=hd_side(s,-1,46)
		var orange:=Color("#c87731")
		for x in [-1.23,1.23]:
			for z in [-1.21,1.21]: block(Vector3(x,24,z),Vector3(.24,48,.24),orange)
			for k in range(0,48,3):
				span(Vector3(x,k,-1.2),Vector3(x,k+3,1.2),.17,.17,orange)
				span(Vector3(1.2,k,x),Vector3(-1.2,k+3,x),.17,.17,orange)
		mount=mount.rotated_local(Vector3.UP,.76 if s==1628 else -.89)
		block(Vector3(12,48,0),Vector3(49,.51,1.83),orange)
		block(Vector3(-9,47,0),Vector3(5.21,3.13,2.37),HS_WALL)
		block(Vector3(2.49,46.92,0),Vector3(2.32,2.37,2.07),HS_CREAM)
		block(Vector3(2.49,47.23,1.06),Vector3(2.11,1.35,.16),GLASS)
		span(Vector3(0,54,0),Vector3(-10,48,0),.081,.081,HS_FRAME)
		span(Vector3(0,54,0),Vector3(35,48,0),.081,.081,HS_FRAME)
		span(Vector3(0,54,0),Vector3(1,48,0),.27,.27,orange)
		block(Vector3(28,39,0),Vector3(.06,18,.063),HS_FRAME)
		block(Vector3(28,29.91,0),Vector3(.71,.84,.68),YELLOW)

# The station street has low, bundled service cables. Each run changes
# side with the rail corridor. Use only short spans near the camera.
func hs_power_lines() -> void:
	for row in [[39,222,1],[242,403,1],[418,600,1],[624,825,-1],[1170,1380,1],[1584,1876,1]]:
		var side: int=row[2]
		var last:=Vector3.ZERO
		for s in range(row[0],row[1],26):
			mount=hd_side(s,side,1.48)
			block(Vector3(0,5.79,0),Vector3(.23,11.58,.23),HS_WALL)
			for h in [.59,1.19,1.79]:
				block(Vector3(0,h,0),Vector3(.26,.21,.26),YELLOW)
			block(Vector3(0,10.89,0),Vector3(2.57,.109,.118),HS_FRAME)
			var now:=mount*Vector3(0,10.96,0)
			if last!=Vector3.ZERO:
				mount=Transform3D.IDENTITY
				var axis:=route.right(s)
				for i in range(-1,3):
					var delta:=axis*i*.87-Vector3.UP*(2 if i==2 else 0)
					var middle:=(now+last)*.5+delta-Vector3.UP*.46
					var wire:=.051 if i==2 else .028
					span(last+delta,middle,wire,wire,INK)
					span(middle,now+delta,wire,wire,INK)
			last=now
