extends "res://scripts/course_scenery.gd"

const TestRoute = preload("res://scripts/test_route.gd")
const ORANGE := Color("#ec522c")
const CONCRETE := Color("#a29d91")
const PANEL := Color("#bfad7c")
const MESH := Color("#494949")
const GUARD := Color("#ddd8ca")
const RUST := Color("#834744")
const PINK := Color("#e797a7")
const GREEN := Color("#5e9784")
const GIRDER := Color("#326780")
const ROAD_END := 4936
var pipe_mesh:=CylinderMesh.new()

func build(node: Node3D,path: Route) -> void:
	world=node
	route=path
	random.seed=1726
	leaves.radius=.5
	leaves.height=1
	leaves.radial_segments=10
	leaves.rings=5
	pipe_mesh.top_radius=1
	pipe_mesh.bottom_radius=1
	pipe_mesh.height=1
	pipe_mesh.radial_segments=16
	Art.box(world,Vector3(-1500,-4,-1400),Vector3(4200,1,3800),Color("#827869"))
	pavement()
	sides()
	signs()
	skyline()
	flush()
	# The elevated decks have their own layer so they do not cover the car
	# and nearby traffic when viewed straight down.
	groups.clear()
	var decks:=Node3D.new()
	world.add_child(decks)
	world=decks
	for s in TestRoute.OVERPASSES: bridge(s)
	flush()
	for part in decks.get_children():
		if part is VisualInstance3D: part.layers=4

func pavement() -> void:
	for s in range(-48,ROAD_END,4):
		var mid:=s+2
		var center:=route.median(mid)
		var edge:=route.outer(mid)
		var asphalt:=Color("#44454a") if s>=2680 and s<3560 else Color("#575654")
		strip(s,s+4,-24,14,0,asphalt)
		var red:=s<32 or (s>=1160 and s<1516)
		if red:
			for lane in [0.0,-3.6]:
				for dx in [-.9,.9]: paint(mid,lane+dx,.94,4.03,Color("#864846"),.011)
		if s<24: paint(mid,-1.8,.14,4.02,LINE)
		if s>=60 and s<138: paint(mid,0,.54,4.03,GREEN,.012)
		if s>=2464 and s<2664:
			for lane in [0.0,-3.6]: paint(mid,lane,.53,4.03,GREEN,.012)
		if s>=2692 and s<2936:
			var x:=3.74*smoothstep(2728,2774,mid)
			mount=route.frame(mid)
			block(Vector3(x,.018,0),Vector3(.57,.01,4.12),PINK,-atan((smoothstep(2728,2774,mid+2)-smoothstep(2728,2774,mid-2))*.935))
		if s%8==0 and (s>48):
			paint(mid,-1.8,.135,3.8,LINE)
			paint(mid,center-3.95,.135,3.8,LINE)
			if s>4230: paint(mid,-5.4,.135,3.8,LINE)
			if s>4520: paint(mid,1.8,.135,3.8,LINE)
		for x in [center-.38,center+.38]: paint(mid,x,.13,4.05,YELLOW)
		if (mid<2728 or mid>2782) and (mid<4506 or mid>4536) and (mid<4656 or mid>4730):
			paint(mid,edge-.26,.138,4.04,LINE if mid<3560 or mid>=4130 else YELLOW)
		if s>=2730 and s<2780:
			paint(mid,1.8,.13,2,LINE)
			paint(mid,5.6,.13,4,LINE)
		if s>=4656 and s<4730: paint(mid,5.4,.13,2,LINE)
	finish_surface()
	paint(23,-1.8,7.15,.41,LINE,.036)
	for s in [15,78,112,964,2150,2290,2460,2709,2832,3068,3625,4245,4533,4645]:
		for lane in [0.0,-3.6]:
			paint(s,lane,.23,4.4,LINE,.035)
			for side in [-1,1]: block(Vector3(lane+side*.32,.04,-1.55),Vector3(.21,.012,1.56),LINE,side*.46)
	for s in [348,981,2530,3835,4208]:
		for x in [-3.6,0.0]: lettering(s,x,"50")
	for s in [2102,2266,2644,2820]:
		lettering(s,-3.6,"부평")
		lettering(s,0,"주안산단")
	for s in [2584,2684,2744,2872,4025,4233]:
		lettering(s,-3.6,"↑")

func lettering(s: float,x: float,words: String) -> void:
	var mark:=Art.sign_text(world,words,route.spot(s,x,.047),1.18 if words=="50" else .66,LINE)
	mark.basis=route.frame(s).basis*Basis(Vector3.RIGHT,-PI/2).scaled_local(Vector3(1,3.15,1))
	mark.visibility_range_end=92
	mark.double_sided=false

func sides() -> void:
	for s in range(-48,ROAD_END,4):
		var mid:=s+2
		mount=route.frame(mid)
		var edge:=route.outer(mid)
		var median:=route.median(mid)
		var left:=2*median-2.7
		if s<172 or (s>=708 and s<1580) or (s>=2016 and s<2280) or (s>=2528 and s<3396) or s>=3440:
			barricade(left,mid)
		if (s>=2528 and s<2660) or (s>=3560 and s<4132) or s>=4352:
			barricade(median,mid)
		else:
			for z in [-1,1]:
				block(Vector3(median,.42,z),Vector3(.1,.84,.1),ORANGE)
				block(Vector3(median,.64,z),Vector3(.11,.14,.11),LINE)
		if s<72 or (s>=2900 and s<3440):
			concrete(edge+.28)
		elif s<176 or (s>=2536 and s<2660) or (s>=2784 and s<2900) or (s>=3440 and s<3560) or (s>=4372 and s<4508) or (s>=4536 and s<4656) or s>=4732:
			barricade(edge+.32,mid)
		elif s>=2660 and s<2784:
			barricade(6.25,mid)
			if s>=2764:
				block(Vector3(2.05,.39,0),Vector3(.12,.78,.12),YELLOW)
				block(Vector3(2.05,.59,0),Vector3(.13,.14,.13),LINE)
		elif s>=4656 and s<4732:
			barricade(9.96,mid)
		elif (s>=412 and s<536) or (s>=4080 and s<4372):
			block(Vector3(2.55,.65,0),Vector3(.18,.31,4.09),STEEL)
			block(Vector3(2.64,.4,0),Vector3(.12,.82,.14),INK)
		if s<192:
			wall(left-1,4.25,false,true)
		elif s<746 or (s>=1512 and s<1772) or (s>=1836 and s<2140) or (s>=2264 and s<2472):
			block(Vector3(left,1.87,0),Vector3(.32,3.8,4.09),Color("#b8b6ae"))
			block(Vector3(left+.18,.32,0),Vector3(.05,.18,4.06),ORANGE)
		elif s<1512 or (s>=2520 and s<2800):
			wall(left-1,4.6,false,true)
		if (s>=176 and s<412) or (s>=536 and s<1508) or (s>=1744 and s<1988):
			wall(2.8,6.65,true)
		elif s>=1508 and s<1744:
			wall(2.88,7.3,false,false,true)
		elif s>=1988 and s<2940:
			wall(10.64 if s>=2496 else 2.91,7.4,false)
		elif (s>=3152 and s<3368) or (s>=3620 and s<3696):
			wall(7.18 if s<3400 else 3.4,5.8,false)
		elif s>=3560 and s<4080:
			wall(3.75,2.48,false)
		if s%32==0:
			var lamp_x:=maxf(edge+1.15,3.45)
			if s>=2520 and s<3560: lamp_x=7.04
			if s>=4640 and s<=4732: lamp_x=10.55
			lamp(lamp_x)
			if s>=2880 or s%64==0: lamp(left-1.7,-1)
		if s%24==0 and ((s>=60 and s<180) or (s>=1980 and s<2100) or (s>=1452 and s<1500) or (s>=4392 and s<4452)):
			chevron(edge+.25)
		if s%12==0 and ((s>=2632 and s<2936) or (s>=3136 and s<3416)):
			pipe_stack(5.42 if s>=3136 else 8.62)

func pipe_stack(x: float) -> void:
	for layer in 2:
		for k in 2:
			var piece:=MeshInstance3D.new()
			piece.mesh=pipe_mesh
			var radius:=.95 if k==0 else .86
			var pos:=Vector3(x,1.05+layer*1.89,-4+.03*k)
			piece.transform=mount*Transform3D(Basis(Vector3.RIGHT,PI*.5).scaled_local(Vector3(radius,11.7,radius)),pos)
			piece.material_override=Art.material(Color("#372f2c") if k==0 else Color("#161616"))
			piece.visibility_range_end=180
			world.add_child(piece)

func barricade(x: float,s: int) -> void:
	for i in 2:
		var z:=i*2.0-1.0
		var tint:=GUARD if i==0 else (ORANGE if s<2400 or s>3380 else Color("#b4433b"))
		block(Vector3(x,.18,z),Vector3(.56,.37,1.99),tint)
		block(Vector3(x,.55,z),Vector3(.32,.53,1.95),tint)
		for y in [.25,.51]: block(Vector3(x,y,z),Vector3(.34,.075,1.64),tint.darkened(.14))
	if s%12==2:
		block(Vector3(x,.932,0),Vector3(.085,.31,.085),INK)
		block(Vector3(x,1.1,0),Vector3(.17,.19,.13),ORANGE,0,true)

func concrete(x: float) -> void:
	block(Vector3(x,.5,0),Vector3(.47,1,4.03),CONCRETE)
	block(Vector3(x,.19,0),Vector3(.74,.38,4.03),Color("#817f75"))
	block(Vector3(x-.246,.78,0),Vector3(.03,.19,3.98),Color("#c85a38"))
	block(Vector3(x,1.1,0),Vector3(.11,.24,.11),ORANGE)

func wall(x: float,h: float,ochre: bool,temporary:=false,stone:=false) -> void:
	var side:=1 if x>0 else -1
	var face:=x-side*.18
	var base:=.39 if temporary else 1.12
	var wall_tint:=PANEL if ochre else (Color("#849394") if temporary else MESH)
	if stone: wall_tint=CONCRETE
	block(Vector3(x,base*.5,0),Vector3(.52,base,4.1),Color("#878278"))
	block(Vector3(x,(h+base)*.5,0),Vector3(.3,h-base,4.12),wall_tint)
	block(Vector3(face,h*.5,1.98),Vector3(.23,h,.137),RUST if temporary else STEEL)
	for y in [base,h-.1,(base+h)*.5]:
		block(Vector3(face,y,0),Vector3(.113,.105,4.08),Color("#696762"))
	if stone:
		for j in 10: block(Vector3(face,1.3+j*.6,0),Vector3(.09,.09,4.08),Color("#797467"))
		return
	if temporary: return
	var from:=h-2.1 if ochre else base
	if ochre: block(Vector3(face,h-1,0),Vector3(.092,2,4.04),MESH)
	for k in 12:
		block(Vector3(face-side*.07,(h+from)*.5,k*.333-1.84),Vector3(.052,h-from,.044),STEEL)
	for k in 3:
		block(Vector3(face-side*.07,from+(h-from)*k*.333,0),Vector3(.058,.055,4.04),STEEL)
	if h>5:
		var prior:=mount
		mount=mount.translated_local(Vector3(x-side*.14,h+.49,0)).rotated_local(Vector3.BACK,side*.35)
		block(Vector3.ZERO,Vector3(.24,1.16,4.09),MESH)
		block(Vector3(-side*.1,0,1.98),Vector3(.24,1.16,.1),STEEL)
		mount=prior

func lamp(x: float,side:=1) -> void:
	block(Vector3(x,4.73,0),Vector3(.132,9.46,.132),STEEL)
	block(Vector3(x-side*1.71,9.38,0),Vector3(3.46,.105,.138),STEEL)
	block(Vector3(x-side*3.33,9.29,0),Vector3(1.26,.22,.44),INK)
	block(Vector3(x-side*3.36,9.17,0),Vector3(1.08,.044,.39),LINE)

func chevron(x: float) -> void:
	block(Vector3(x,1.38,0),Vector3(.081,2.76,.08),STEEL)
	block(Vector3(x,2.17,0),Vector3(.89,1.28,.07),YELLOW)
	var before:=mount
	for side in [-1,1]:
		mount=before.translated_local(Vector3(x,2.17+side*.3,.05)).rotated_local(Vector3.BACK,-side*.6)
		block(Vector3.ZERO,Vector3(.227,.83,.03),INK)
	mount=before

func bridge(s: int) -> void:
	var foot:=s<2500
	var depth:=4.4 if foot else 12.8
	var tint:=Color("#3d615c") if foot else GIRDER
	mount=route.frame(s).rotated_local(Vector3.UP,.07 if foot else -.055)
	block(Vector3(-4,6.12,0),Vector3(66,1.05,depth),tint)
	block(Vector3(-4,6.75,0),Vector3(66,.35,depth+.42),CONCRETE)
	for k in 6: block(Vector3(-4,5.47,depth*(k/5.0-.5)),Vector3(66,.32,.26),INK)
	for x in [9,-21]:
		block(Vector3(x,2.81,0),Vector3(1.76,5.62,depth*.91),CONCRETE)
		block(Vector3(x,5.24,0),Vector3(3.26,.66,depth),STEEL)
	for side in [-1,1]:
		for x in range(-36,30,2):
			block(Vector3(x,7.54,side*depth*.5),Vector3(.07,1.33,.07),INK)
		for y in [7.25,7.58,8.16]:
			block(Vector3(-4,y,side*depth*.5),Vector3(66,.055,.071),STEEL)
		for x in range(-36,30,3):
			block(Vector3(x,6.13,side*(depth*.5+.03)),Vector3(.095,1.04,.105),tint.darkened(.21))
	var face:=depth*.5+.16
	if not foot:
		block(Vector3(-1.75,6.23,face),Vector3(3.6,.8,.15),BLUE)
		text("가좌IC고가교" if s==4532 else ("방축고가교" if s==3560 else "주안산단고가교"),Vector3(-1.75,6.25,face+.085),.38)
		for x in [-6.35,2.45]: speed_sign(Vector3(x,6.15,face))
	if s in [2980,4532]:
		block(Vector3(-1.7,7.64,face),Vector3(17,1.42,.13),LINE)
		text("인천대로 지하차도 공사시행안내",Vector3(-1.7,7.73,face+.09),.73,RUST)
		block(Vector3(-1.7,7.07,face+.083),Vector3(17,.12,.03),BLUE)

func speed_sign(p: Vector3) -> void:
	block(p,Vector3(1.02,1.02,.15),BRICK,0,true)
	block(p+Vector3(0,0,.048),Vector3(.828,.828,.132),LINE,0,true)
	text("50",p+Vector3(0,.02,.121),.57,INK)

func signs() -> void:
	for s in [63,422,1116,1488,2240,2488,3900,4356]:
		mount=route.frame(s)
		block(Vector3(3.1,3,0),Vector3(.12,6,.12),STEEL)
		block(Vector3(2.08,5.8,0),Vector3(2.16,.086,.086),STEEL)
		speed_sign(Vector3(1.26,5.75,.07))
	for s in [2584,2674,2890,4696]:
		mount=route.frame(s)
		var main: bool=s==2584 or s==4696
		var x:=7.03 if s<4600 else 9.71
		block(Vector3(x,3.22,0),Vector3(.15,6.44,.15),STEEL)
		block(Vector3(x-1.29,5.57,0),Vector3(4.18,2.27,.126),LINE)
		block(Vector3(x-1.29,5.57,.075),Vector3(4.07,2.16,.083),Color("#246148") if main else BLUE)
		text("제한속도" if main else "↑   부평",Vector3(x-1.29,5.99,.13),.56)
		text("50 km/h" if main else "주안산단  ↗",Vector3(x-1.29,5.19,.13),.47)
	mount=route.frame(16)
	block(Vector3(2.65,1.54,0),Vector3(.082,3.08,.08),STEEL)
	var warning:=mount
	for i in 17:
		var w:=1.23-.068*i
		block(Vector3(2.65,2.08+i*.075,0),Vector3(w,.083,.105),BRICK)
		if i>1 and i<14: block(Vector3(2.65,2.08+i*.075,.06),Vector3(w-.24,.08,.03),YELLOW)
	block(Vector3(2.58,2.54,.085),Vector3(.092,.59,.024),INK)
	mount=warning.translated_local(Vector3(2.72,2.56,.089)).rotated_local(Vector3.BACK,.74)
	block(Vector3.ZERO,Vector3(.093,.37,.024),INK)
	mount=route.frame(4748)
	var x:=6.6
	block(Vector3(x,2.19,0),Vector3(1.9,4.41,.28),LINE)
	var prev:=mount
	for i in 5:
		for side in [-1,1]:
			mount=prev.translated_local(Vector3(x+side*.464,i*.77+.73,.16)).rotated_local(Vector3.BACK,-side*.72)
			block(Vector3.ZERO,Vector3(1.23,.32,.054),BRICK)
	mount=prev
	block(Vector3(x,1.47,.22),Vector3(1.49,1.49,.18),BLUE,0,true)
	text("↙",Vector3(x,1.47,.32),1.13)
	for i in [-1,1]: block(Vector3(x+.68*i,4.49,0),Vector3(.27,.23,.26),ORANGE,0,true)

func power_line(s: int,x: float) -> void:
	mount=route.frame(s)
	block(Vector3(x,5.52,0),Vector3(.24,11.04,.24),STEEL)
	block(Vector3(x,10.46,0),Vector3(2.4,.135,.146),INK)
	for i in [-1,0,1]:
		var a:=route.spot(s,x+i*.92,10.78)
		for j in range(1,5):
			var b:=route.spot(s+j*10,x+i*.92,10.78-.86*sin(j*PI/4))
			mount=Transform3D(Basis.looking_at(a.direction_to(b)),(a+b)*.5)
			block(Vector3.ZERO,Vector3(.033,.033,a.distance_to(b)+.016),INK)
			a=b

func skyline() -> void:
	for s in range(-24,53,5):
		mount=route.frame(s)
		block(Vector3(10.2,0,0),Vector3(13,7+random.randf_range(-.6,.8),8),Color("#524941"),.08,true)
		if s%10==6:
			block(Vector3(4.58,1.14,0),Vector3(.41,2.3,.38),RUST)
			block(Vector3(4.58,2.27,0),Vector3(.54,.22,.48),YELLOW)
	var palette: Array[Color]=[Color("#a6aca9"),Color("#c3b297"),Color("#a87158"),Color("#aba19d"),Color("#d2d1c8")]
	for s in range(0,ROAD_END,40):
		if s<176 or (s>392 and s<520) or (s>2800 and s<4100):
			for x in [10,-19]: power_line(s,x)
		for side in [-1,1]:
			var x:=float(side)*random.randf_range(30,51)-6.0
			var near: bool=s<192 or (s>=406 and s<546) or (s>719 and s<1290 and side<0) or (s>=1730 and s<=2180) or (s>2820 and s<3960) or s>4530
			if not near and s%120!=0: continue
			mount=route.frame(s)
			if side>0 and (s>=4510 or s<120): continue
			var h:=random.randf_range(12,22) if near else random.randf_range(28,67)
			if s>2800 and s<3900: h=random.randf_range(7,14)
			tower(Vector3(x,-1,0),19,29,h,palette[random.randi()%5])
			if s>2800 and s<4110:
				block(Vector3(x,4,0),Vector3(19.2,1,29.4),BLUE if s%80==0 else RUST)
				for i in 3:
					block(Vector3(x+side*i*2.7,h+.74,4),Vector3(1.1,3,1),STEEL)
	# Green glass at the junction, excavator beside the first steel overpass.
	mount=route.frame(63)
	tower(Vector3(18.6,0,0),13,15,24,Color("#a8a297"))
	block(Vector3(18.6,15.5,7.62),Vector3(12.8,16.6,.31),Color("#b8afa5"))
	block(Vector3(14.66,11.4,7.88),Vector3(2.78,22.7,.32),Color("#387575"))
	text("학생센터",Vector3(19.75,21.55,7.85),1.31,INK)
	mount=route.frame(2964).translated_local(Vector3(6.1,0,0))
	block(Vector3(0,.64,0),Vector3(2.61,1.08,4.86),INK)
	block(Vector3(0,1.61,0),Vector3(2.9,1.18,4.04),ORANGE)
	block(Vector3(-.71,2.71,0),Vector3(1.31,1.57,2.05),GLASS)
	block(Vector3(-.71,3.57,0),Vector3(1.51,.17,2.27),ORANGE)
	var machine:=mount
	mount=machine.translated_local(Vector3(.6,3.15,1.98)).rotated_local(Vector3.RIGHT,-.78)
	block(Vector3.ZERO,Vector3(.49,.53,5.07),ORANGE)
	block(Vector3(.28,-.28,0),Vector3(.1,.17,4),INK)
	mount=machine.translated_local(Vector3(.6,3.02,4.55)).rotated_local(Vector3.RIGHT,.99)
	block(Vector3.ZERO,Vector3(.39,.42,4.9),ORANGE)
	for s in [92,443,473,3007,3776,3832,3920]:
		mount=route.frame(s)
		var high: bool=s==92 or s==3832
		tower(Vector3(16.8,0,0),13,22,26 if high else 13,Color("#a86b52") if s>3000 else Color("#b9b0a2"))
		if high: block(Vector3(10.12,12,0),Vector3(.5,23,17),Color("#518c92"))
	for s in range(4488,4610,4):
		mount=route.frame(s)
		block(Vector3(12,2.56,0),Vector3(.3,5.15,4.1),Color("#71898e"))
		block(Vector3(11.79,2.65,1.96),Vector3(.13,5.4,.13),STEEL)
		if s%12==0: block(Vector3(12,5.59,0),Vector3(.06,1.2,.06),INK)
	for s in range(4090,4510,8):
		mount=route.frame(s)
		var h:=random.randf_range(4,10)
		block(Vector3(8,h*.5,0),Vector3(.24,h,.27),Color("#51443e"))
		for k in 7:
			var prev:=mount
			mount=mount.translated_local(Vector3(8,h*.6,k*.31-1)).rotated_local(Vector3.BACK,random.randf_range(-.76,.76))
			block(Vector3(0,h*.24,0),Vector3(.078,h*.6,.076),Color("#564c43"))
			mount=prev
		for k in 3:
			block(Vector3(9,1.45,k*2.55-3),Vector3(5,3.7,5),Color("#78664d"),k*.7,true)
	# The office and warehouse façades dominate the final merge.
	for s in [4628,4666,4704,4742,4780,4818,4856,4894]:
		mount=route.frame(s)
		var h:=random.randf_range(24,43) if s<4780 else random.randf_range(40,59)
		var tint:=Color("#55575c") if s<4780 else Color("#dedcd4")
		tower(Vector3(24,0,0),21,34,h,tint)
		block(Vector3(13.37,h*.55,0),Vector3(.46,h*.73,25),Color("#396588") if s>=4780 else GLASS)
		for k in range(-12,13,3): block(Vector3(13.1,h*.55,k),Vector3(.14,h*.73,.16),STEEL)
		for k in range(8,int(h)-2,4): block(Vector3(13.1,k,0),Vector3(.14,.2,25),STEEL)
		for k in [-11,0,11]: block(Vector3(13.12,3.6,k),Vector3(1.23,7.2,1.3),CONCRETE)
		if s>=4780:
			block(Vector3(23,h*.61,17.12),Vector3(11,h*.68,.4),Color("#305378"))
			for k in range(12,int(h)-2,4): block(Vector3(23,k,17.39),Vector3(11,.18,.15),STEEL)
