extends "res://scripts/course_scenery.gd"

# Landmarks in the order the driver sees them. All dimensions are in metres
# in the local road frame. Ordinary detail goes into the same spatial batches.
const TAUPE:=Color("#a79c87")
const CONCRETE:=Color("#9b9991")
const CHARCOAL:=Color("#3b4143")
const RAIL:=Color("#d7b35b")
const TEAL_FENCE:=Color("#3a6861")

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
	# On the way back the wall beside the gate is visible in profile.
	# The coloured school fence stops at the stone pier.
	mount=route.frame(0)
	var slats: Array[Color]=[Color("#32648a"),Color("#bf9237"),Color("#57854b"),Color("#984e36")]
	block(Vector3(5.1,.91,4),Vector3(.38,1.82,24),Color("#898575"))
	for k in 8:
		var z:=k*3-6.5
		for h in [1.9,3.51]:
			block(Vector3(5.09,h,z),Vector3(.09,.082,3.04),INK)
		for n in 16:
			var y:=1.69+.2*cos(n*TAU/16.0)
			block(Vector3(5.1,1.86+y*.5,z+n*.186-1.41),Vector3(.107,y,.123),slats[k%4])
		block(Vector3(5.1,2.84,z-1.51),Vector3(.165,2.07,.155),INK)
	for z in [-7.9,-6.17,-4.44]:
		var p:=Vector3(4.06,.45,z)
		block(p,Vector3(.66,.8,.66),Color("#79442a"),0,true)
		block(p+Vector3.UP*1.09,Vector3(.95,1.54,.96),Color("#426143"),0,true)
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
	side_access()
	for d in range(21,113,3):
		if city.curb_open(d): continue
		mount=route.frame(d)
		block(Vector3(6.9,1.34,0),Vector3(.46,2.66,3.14),Color("#877d6e"))
		block(Vector3(6.9,2.76,0),Vector3(.64,.17,3.11),TAUPE)
		block(Vector3(6.9,3.52,1.42),Vector3(.096,1.56,.096),INK)
		for y in [3,4.14]: block(Vector3(6.9,y,0),Vector3(.08,.083,3.15),INK)
	for d in [48,76,101]:
		mount=route.frame(d)
		block(Vector3(2.9,.71,0),Vector3(.11,.64,3.8),Color("#d7a327"))
		text("어린이 보호구역",Vector3(2.82,.72,0),.38,INK,-PI/2)
	for s in [251,289,447,535,689,727,1050,1264,1390,1527,1772]:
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
	var sign_name: String={"A TWOSOME PLACE":"카페","OOZY COFFEE":"커피","7-ELEVEN":"편의점","LUNA PC":"피시방","HAIR STUDIO":"미용실","PARIS BAGUETTE":"제과점",
		"공인중개사":"부동산","병점게임장":"게임장","병점 약국":"약국","NH   농협":"농협","CU     편의점":"편의점","헤어 스튜디오":"미용실"}.get(shop,shop.left(3))
	var blade_height:=4.7+fmod(s,4)*.39
	var face:=Vector3(x+side*.24,blade_height,1.04)
	block(Vector3(x,blade_height,1.04),Vector3(.411,3.48,1.49),LINE)
	block(Vector3(x,blade_height,1.04),Vector3(.45,3.37,1.39),brand)
	text("\n".join(sign_name.split("")),face,.51,LINE,PI*.5*side)
	if int(s) in [1918,1952,4121,4214]:
		# Return the windows around exposed side walls at the alley mouths.
		var front:=mount
		mount=front.translated_local(Vector3(width*.5,0,-7)).rotated_local(Vector3.UP,PI*.5)
		for i in levels:
			var y:=1.84+i*3.27
			block(Vector3(0,y,.08),Vector3(13.42,2.37,.17),GLASS)
			for j in range(-6,7,2): block(Vector3(j,y,.17),Vector3(.081,2.42,.13),STEEL)
			block(Vector3(0,y+.56,.18),Vector3(13.46,.077,.12),STEEL)
		block(Vector3(0,3.54,.26),Vector3(13.93,1.27,.34),brand)
		text(shop,Vector3(0,3.54,.46),.83)
		block(Vector3(0,2.86,.72),Vector3(13.89,.16,1.52),CHARCOAL)
		mount=front
	if int(s)%2==0 or shop=="병점게임장":
		for j in 2:
			block(Vector3(x*.69,.63+j*1.04,.65),Vector3(1.38,.96,.67),Color("#d0cec2"))
			block(Vector3(x*.69,.64+j*1.04,1),Vector3(.74,.74,.04),STEEL,0,true)
			for i in 4: block(Vector3(x*.69,.43+j*1.04+i*.14,1.04),Vector3(.71,.03,.04),LINE)
	else:
		span(Vector3(0,3.09,.46),Vector3(0,2.62,1.82),width*.9,.18,brand)
		block(Vector3(0,2.52,1.82),Vector3(width*.9,.25,.084),brand)
		for i in range(-2,3):
			block(Vector3(i*.39,1.6,.31),Vector3(.32,1.3,.081),Color("#64828b"))
		block(Vector3(0,1.24,.39),Vector3(2.02,.11,.097),LINE)
	block(Vector3(-x*.78,.78,.57),Vector3(.85,1.53,.17),brand)
	for i in 4: block(Vector3(-x*.78,.43+i*.245,.67),Vector3(.61,.102,.06),LINE)

# The blue city pair and the double-decker pair face the incoming driver.
# Positive lateral offsets are parked at the right kerb. The route distance,
# offset, body length and height also define the solid in the physics scene.
const BUSES := {
	&"blue":Vector4(205,-2.0,10.8,3.14),
	&"green":Vector4(222,-2.0,10.8,3.14),
	&"double":Vector4(591,-2.0,12.4,4.04),
	&"express":Vector4(608,-2.0,11.8,3.36),
	&"coach":Vector4(1548,4.0,11.98,3.59),
	&"yellow":Vector4(1561,4.0,8.32,2.94),
	&"schoolbus":Vector4(1572,4.0,8.32,2.94)
}
const BUS_WIDTH:=2.44

static func bus_frame(path: Route,spec: Vector4) -> Transform3D:
	var incoming:=spec.y<0
	var x:=path.median(spec.x)+spec.y if incoming else spec.y
	var axis:=path.frame(spec.x).translated_local(Vector3(x,0,0))
	return axis.rotated_local(Vector3.UP,PI) if incoming else axis

func bus_fleet() -> void:
	for kind in BUSES:
		var spec: Vector4=BUSES[kind]
		mount=bus_frame(route,spec)
		var half:=spec.z*.5
		var high:=spec.w
		var width:=BUS_WIDTH
		var deck: bool=kind==&"double"
		var coach: bool=kind==&"coach"
		var yellow: bool=kind in [&"yellow",&"schoolbus"]
		var paint:=Color("#e7e4d9")
		var band:=Color("#17669d")
		match kind:
			&"double": paint=Color("#138891")
			&"green": band=Color("#318d76")
			&"express": band=Color("#ad3741")
			&"yellow",&"schoolbus": paint=Color("#ecb528")
		var glass:=Color("#19282f")
		var window:=high-.78
		block(Vector3(0,.039,0),Vector3(width+.18,.036,spec.z+.12),Color("#323434"))
		block(Vector3(0,high*.5+.13,0),Vector3(width,high-.29,spec.z),paint)
		block(Vector3(0,high,0),Vector3(width-.13,.095,spec.z-.18),paint if yellow or coach else band)
		block(Vector3(0,high+.088,.3),Vector3(1.73,.17,3.72),CONCRETE)
		# Dark glazing, destination board and wipers on the approaching buses.
		block(Vector3(0,1.96,-half),Vector3(width-.15,1.48,.047),glass)
		if spec.y<0:
			var no: String={&"blue":"9",&"green":"",&"double":"4403",&"express":"광역"}[kind]
			var y:=3.31 if deck else high-.52
			if deck: block(Vector3(0,y,-half),Vector3(2.3,.86,.06),glass)
			block(Vector3(0,y,-half-.04),Vector3(1.96,.37,.06),INK)
			if no: text(no,Vector3(0,y,-half-.081),.29,Color("#ffbe42"),PI)
			for x in [-.94,.04]: span(Vector3(x,1.22,-half-.053),Vector3(x+.7,1.46,-half-.053),.026,.032,INK)
		block(Vector3(0,window,half),Vector3(2.24,1.01,.047),glass)
		for z in [-half,half]:
			block(Vector3(0,.37,z),Vector3(2.37,.22,.12),CHARCOAL)
			block(Vector3(0,.62,z*1.008),Vector3(.52,.15,.06),RAIL)
			for x in [-.94,.94]:
				block(Vector3(x,.77,z),Vector3(.32,.26,.09),BRICK if z>0 else LINE)
				block(Vector3(x,.94,z),Vector3(.32,.067,.1),Color("#dc7727"))
		for side in [-1,1]:
			var x: float=side*width*.5
			var out: float=x+side*.032
			if deck:
				for k in 10:
					var colour:=paint.lerp(Color("#daa831"),smoothstep(1,8,k))
					block(Vector3(x,2.12,(k-4.5)*spec.z*.1),Vector3(.021,.63,spec.z*.101),colour)
				block(Vector3(x,1.45,-.24),Vector3(.023,.8,9.24),glass)
				text("4403",Vector3(out,2.11,-1.97),.4,INK,side*PI*.5)
			elif not (yellow or coach):
				block(Vector3(x,high-1.52,0),Vector3(.028,.39,spec.z),band)
				block(Vector3(x,.45,0),Vector3(.03,.18,spec.z),band)
			block(Vector3(x,window,0),Vector3(.046,1.12,spec.z-.22),glass)
			for k in 7:
				block(Vector3(out,window,(k-3)*spec.z*.136),Vector3(.04,1.13,.067),CHARCOAL)
			if coach:
				for k in 3:
					var stripe: Color=[Color("#193058"),INK,Color("#ad3428")][k]
					for h in [.39+.104*k,1.65+.104*k]:
						block(Vector3(x,h,0),Vector3(.025,.069,spec.z),stripe)
				for layer in 3:
					var diameter:=1.59-.109*layer
					block(Vector3(out+side*layer*.019,1.17,.7),Vector3(.028,diameter,diameter),paint if layer==2 else (BRICK if layer==0 else INK),0,true)
				text("61",Vector3(out+side*.084,1.17,.7),.76,INK,side*PI*.5)
			if yellow:
				block(Vector3(x,1.39,0),Vector3(.024,.086,spec.z),LINE)
				for z in [-half+.33,half-.33]: block(Vector3(x*.8,high+.08,z),Vector3(.19,.17,.24),Color("#ce642a"),0,true)
			var axles: Array=[-half*.63,half*.38,half*.65] if deck else [-half*.61,half*.58]
			for z in axles:
				block(Vector3(x,.5,z),Vector3(.23,1,1.04),INK,0,true)
				block(Vector3(x+side*.107,.5,z),Vector3(.088,.56,.58),STEEL,0,true)
				block(Vector3(x+side*.15,.5,z),Vector3(.044,.29,.3),CHARCOAL,0,true)
			block(Vector3(x,2.56,-half-.07),Vector3(.46,.049,.084),INK)
			block(Vector3(x+side*.19,2.37,-half-.09),Vector3(.13,.39,.2),INK)
		if coach:
			for j in 8: block(Vector3(0,1.14+.087*j,half+.035),Vector3(1.94,.053,.055),CHARCOAL)
			block(Vector3(0,1.96,half+.03),Vector3(2.19,.25,.06),BRICK)
			for y in [1.75,2.17]: block(Vector3(0,y,half+.031),Vector3(2.18,.068,.066),INK)

# Retain a level path into the side streets. Do not carry the main
# sidewalk or the yellow rail through a driveway seen in the footage.
func side_access() -> void:
	for s in [66,886,2407.5,4315]:
		var w:=12.0
		if s==886: w=14.0
		if s==2407.5: w=13.0
		if s==4315: w=11.0
		mount=route.frame(s).translated_local(Vector3(route.outer(s),0,0))
		block(Vector3(10,-.055,0),Vector3(20.25,.1,w+.16),Color("#636262"))
		if s==2407.5:
			roadside_vehicle(Vector3(4.84,.01,-.6),PI*.53,Color("#e0e1d9"))
		if s==4315:
			for n in 10:
				block(Vector3(2.65,.024,n*1.06-4.81),Vector3(3.16,.02,.52),LINE)
			mount=mount.translated_local(Vector3(0,0,-4.94))
			for n in 4: bollard(4.8+n*1.72)
		if s==66:
			roadside_vehicle(Vector3(8,.02,1.29),PI*.58,LINE)
			for z in [-5.42,5.42]:
				block(Vector3(.88,.55,z),Vector3(.14,1.1,.14),INK)
				block(Vector3(.88,.84,z),Vector3(.16,.22,.16),YELLOW)
		if s==886:
			block(Vector3(3.56,.012,0),Vector3(3.9,.02,13.9),Color("#915650"))
			for z in range(-6,7,2):
				block(Vector3(.51,.47,z),Vector3(.095,.94,.095),Color("#ad5c29"))
				block(Vector3(.51,.74,z),Vector3(.108,.12,.108),YELLOW)
			for z in [-5.75,5.75]:
				block(Vector3(7,1.66,z),Vector3(.97,3.32,1.41),CONCRETE)
				block(Vector3(7,3.43,z),Vector3(1.76,.32,1.81),Color("#c36f35"))
			block(Vector3(7,3.53,0),Vector3(1.37,.29,12.8),Color("#b5703b"))
			for i in 10: block(Vector3(5.98,.052,-4.7+i*1.04),Vector3(2.46,.015,.48),YELLOW)
	mount=route.frame(62)
	lane_arrow(0,1)

# The hoarding and the exposed slabs close the view to the right before
# the station markings. The gap in the frontage aligns with the SUV exit.
func construction_frontage() -> void:
	for run in [[2250,2302],[2416,2504],[2538,2572]]:
		for s in range(run[0],run[1],4):
			mount=route.frame(s).translated_local(Vector3(route.outer(s)+4.82,0,0))
			block(Vector3(0,1.91,0),Vector3(.17,3.82,4.11),Color("#d1d1c9"))
			block(Vector3(0,.27,0),Vector3(.21,.52,4.1),Color("#984b3a"))
			block(Vector3(-.093,1.92,2),Vector3(.082,3.84,.086),STEEL)
			if s%12<4:
				block(Vector3(1,5.11,0),Vector3(.16,10.22,.15),STEEL)
				for h in [8.7,9.56]:
					span(Vector3(.97,h,0),Vector3(.97,h+.1,-12.12),.034,.034,CHARCOAL)
	for s in [2265,2431,2465,2498]:
		mount=route.frame(s).translated_local(Vector3(route.outer(s)+18.72,0,0))
		var levels:=4 if s==2465 else 3
		for level in levels:
			for i in range(-13,14,5):
				for x in [-9.1,8.4]:
					block(Vector3(x,level*3.47+1.71,i),Vector3(.82,3.44,.75),TAUPE)
			block(Vector3(0,level*3.47+3.27,0),Vector3(20,.47,29),CONCRETE)
		for i in range(-7,7):
			var color: Color=[Color("#238a80"),Color("#aa623d"),Color("#e2af37"),Color("#506a63")][posmod(i+int(s),4)]
			block(Vector3(-9.79,levels*3.47+1.46,i*2.06+.92),Vector3(.19,3.53,1.97),color)
			block(Vector3(-9.96,levels*3.47+1.67,i*2.06+1.92),Vector3(.098,4.04,.13),STEEL)
	for i in 4:
		var s:=2318+i*22
		mount=route.frame(s).translated_local(Vector3(route.outer(s)+13.85,0,0))
		var height:=12.5+i%3*4.25
		block(Vector3(0,height*.5,0),Vector3(16,height,21.81),Color("#ada89a"))
		for k in range(1,5+i%3):
			block(Vector3(-8.09,k*2.9-1,0),Vector3(.24,1.95,20.9),GLASS)
			for j in range(-9,10,3):
				block(Vector3(-8.24,k*2.9-1,j),Vector3(.19,2.12,.22),CONCRETE)
		block(Vector3(-8.35,3.62,0),Vector3(1.6,.33,21.84),CHARCOAL)
		block(Vector3(-8.32,3,0),Vector3(.9,.73,21.92),STEEL)
	# A row of tall, narrow blocks on the opposite side of the boulevard.
	for s in range(2290,2485,39):
		mount=route.frame(s)
		tower(Vector3(route.inner(s)-21.1,-1,0),15.2,23,76.0+s%24,Color("#c5c5bd"))
	# Back of the stopped blue and yellow bus at the surface lane.
	mount=route.frame(2602).translated_local(Vector3(3.83,0,5.08))
	block(Vector3(0,1.62,.01),Vector3(2.39,.32,.071),Color("#d89e35"))
	block(Vector3(0,1.07,.08),Vector3(1.76,.39,.07),Color("#324953"))
	for k in 5: block(Vector3(0,.91+.083*k,.129),Vector3(1.76,.027,.028),STEEL)
	for x in [-1,1]:
		block(Vector3(x,1.23,.06),Vector3(.18,.64,.069),BRICK)
		block(Vector3(x,.98,.101),Vector3(.174,.09,.042),LINE)
	block(Vector3(0,.65,.11),Vector3(.48,.14,.04),RAIL)

# Three separate direction panels over the last coach, with two smaller
# local destinations mounted above the crossbar.
func coach_junction_sign() -> void:
	var s:=City.COACH_JUNCTION-34
	mount=route.frame(s).translated_local(Vector3(route.outer(s)+1.06,0,0))
	var navy:=Color("#15406f")
	block(Vector3(0,3.78,0),Vector3(.22,7.56,.22),STEEL)
	block(Vector3(-4.75,7.07,0),Vector3(9.67,.21,.18),STEEL)
	for x in [-8.05,-5.05,-2.05]:
		block(Vector3(x,5.87,0),Vector3(.12,2.42,.12),STEEL)
		block(Vector3(x,5.87,.13),Vector3(2.99,2.19,.12),LINE)
		block(Vector3(x,5.87,.2),Vector3(2.9,2.09,.06),navy)
	for p in [Vector3(-7.81,6.31,.24),Vector3(-4.73,5.81,.24)]:
		block(p,Vector3(2.05,.47,.018),Color("#17634f"))
	text("오산 Osan",Vector3(-7.81,6.31,.26),.39)
	text("400  북오산IC",Vector3(-8.05,5.81,.25),.37)
	text("←",Vector3(-8.05,5.2,.25),.78)
	text("↑",Vector3(-6.08,5.9,.25),.79)
	text("화성시청",Vector3(-4.73,6.47,.25),.41)
	text("수원 Suwon",Vector3(-4.73,5.81,.26),.36)
	text("서동탄역",Vector3(-4.73,5.22,.25),.4)
	text("센트럴파크",Vector3(-2.05,6.56,.25),.37)
	text("동탄고등학교",Vector3(-2.05,6.15,.25),.36)
	text("동탄3동행정복지센터",Vector3(-2.05,5.73,.25),.269)
	text("→",Vector3(-2.05,5.19,.25),.77)
	for x in [-8.04,-4.77]:
		block(Vector3(x,7.63,0),Vector3(.12,1.11,.12),STEEL)
		block(Vector3(x,7.88,.13),Vector3(2.93,.87,.11),LINE)
		block(Vector3(x,7.88,.21),Vector3(2.86,.8,.065),navy)
	text("↑  나래울",Vector3(-8.04,7.88,.26),.37)
	text("↑ 화성시평생학습관",Vector3(-4.77,7.88,.26),.275)

func district() -> void:
	construction_frontage()
	super.district()
	bus_fleet()
	coach_junction_sign()
	for d in range(749,1000,12):
		if absf(route.signed_distance(d))<25 or absf(d-886)<10: continue
		mount=route.frame(d)
		block(Vector3(3.2,.7,0),Vector3(.15,.55,6.1),YELLOW)
		text("어린이 보호구역    천천히",Vector3(3.1,.7,0),.4,INK,-PI/2)
	for d in range(1098,1780,8):
		if absf(route.signed_distance(d))<24: continue
		mount=route.frame(d)
		var x:=route.outer(d)
		block(Vector3(x+11,.13,0),Vector3(11,1.12,8.44),Color("#77634c"))
		tree_detail(x+9,random.randf_range(7,10))
		for h in [.63,1.25]: block(Vector3(x+4.53,h,0),Vector3(.11,.11,8.24),Color("#854c32"))
		for i in 4:
			block(Vector3(x+4.53,.76,i*2-4),Vector3(.13,1.52,.13),TAUPE)
	for d in range(1910,1970,2):
		mount=route.frame(d)
		bollard(route.outer(d)-.11)
	avenue()
	for d in [190,438,655,884,1234,1667,1998,2275,2778,3034]:
		mount=route.frame(d)
		var x:=route.inner(d)-36
		for k in 3:
			var h: float=60.0+((d+17*k)%34)
			tower(Vector3(x-10*k,-3,-34*k),18.1,26,h,Color("#c9c4b7"))
			block(Vector3(x-10*k+9.08,h*.4,-34*k+6.8),Vector3(.41,h*.91,2.7),Color("#887a68"))
			text(str(101+(d+k)%27),Vector3(x-10*k+9.23,h*.68,-34*k),2.57,INK,PI*.5)
	frontage_road()
	station_street()

# The arch and the truck are visible one after the other on approach to
# the covered footbridge. Keep both on the far side of the driving lane.
func apartment_gate() -> void:
	var s:=544.5
	var stone:=Color("#b89172")
	var rim:=Color("#67483e")
	mount=route.frame(s).translated_local(Vector3(route.outer(s),0,0)).rotated_local(Vector3.UP,-PI/2)
	block(Vector3(0,-.068,-16),Vector3(14.8,.113,33),Color("#676669"))
	for i in 13:
		block(Vector3(-5.76+i*.96,.027,-2.29),Vector3(.45,.015,3.26),LINE)
	# Abutments, spring line and voussoirs. Local +Z faces the road.
	for side in [-1,1]:
		var x: float=6.02*side
		block(Vector3(x,2.92,-9),Vector3(2.16,5.84,2.77),stone)
		block(Vector3(x,1.14,-9),Vector3(2.32,2.28,2.88),rim)
		for h in [2.35,3.09,5.6]:
			block(Vector3(x,h,-9),Vector3(2.51,.22,3),TAUPE)
		block(Vector3(side*9.33,1.75,-9),Vector3(4.67,3.5,1),stone)
		block(Vector3(side*9.33,3.55,-9),Vector3(4.82,.19,1.15),rim)
		block(Vector3(side*6,1.4,-6.9),Vector3(.18,2.8,.2),CHARCOAL)
		block(Vector3(side*6,2.53,-6.9),Vector3(.42,.61,.42),LINE)
	for i in range(-9,10):
		var x:=i*.53
		var y:=3.26+2.63*sqrt(1.0-pow(x/5.05,2))
		block(Vector3(x,(y+7.21)*.5,-9),Vector3(.54,7.21-y,2.41),stone)
		block(Vector3(x,y,-9),Vector3(.54,.22,2.6),rim)
	for h in [6.12,7.15]:
		block(Vector3(0,h,-9),Vector3(14.65,.22,3),rim)
	text("한 빛 마 을",Vector3(0,6.65,-7.74),.5)
	mount=route.frame(607).translated_local(Vector3(route.outer(607)+1.75,0,0))
	block(Vector3(.41,-.066,0),Vector3(4.68,.12,22.25),Color("#555556"))
	# Leave the speed sign at 605 m clear of the tail of the tipper.
	mount=mount.translated_local(Vector3(0,0,-4.5))
	block(Vector3(0,.68,0),Vector3(2.16,.68,8.41),INK)
	block(Vector3(0,1.87,-3.24),Vector3(2.38,2.07,2.23),Color("#276457"))
	block(Vector3(0,2.31,-3.34),Vector3(2.41,.88,2.16),GLASS)
	block(Vector3(0,1.81,1.17),Vector3(2.39,1.56,6.38),Color("#625c50"))
	for k in range(-2,4):
		block(Vector3(0,1.87,k+.47),Vector3(2.51,1.44,.11),CONCRETE)
	for y in [1.11,1.82,2.58]:
		block(Vector3(0,y,1.17),Vector3(2.47,.13,6.51),CONCRETE)
	for side in [-1,1]:
		for z in [-3.36,.89,2.54,3.66]:
			block(Vector3(side*1.04,.53,z),Vector3(.42,1.06,1.1),INK,0,true)
			block(Vector3(side*1.26,.53,z),Vector3(.1,.54,.54),STEEL,0,true)
		block(Vector3(side*.84,.91,4.26),Vector3(.61,.19,.13),BRICK)
		block(Vector3(side*1.07,1.86,4.4),Vector3(.15,1.57,.13),CHARCOAL)

# Sparse evergreen crowns against the deciduous street trees. The rising
# ground behind the rail is built in short sections following the road.
func wooded_bank(start: int,end: int,setback: float) -> void:
	for s in range(start,end,8):
		var by_footbridge:=s>3200 and s<3264
		if (absf(route.signed_distance(s))<18 and not by_footbridge) or city.school_exit(s): continue
		mount=route.frame(s).translated_local(Vector3(route.outer(s)+setback,0,0))
		var crest:=mount
		var h:=2.5+.73*sin(s*.028)
		# Winter cut slopes along the bus road and above the masonry wall.
		# Lower the bank before each cross street so its sight lines stay open.
		var wooded:=s<1768 or by_footbridge
		if wooded:
			var slope:=.42 if by_footbridge else .34*smoothstep(16,42,absf(route.signed_distance(s)))
			var heel:=3.55 if by_footbridge else .34
			mount=crest.translated_local(Vector3(0,heel,0)).rotated_local(Vector3.BACK,slope)
			block(Vector3(7.5,-.78,0),Vector3(15.4,1.68,8.86),Color("#826543"))
			for n in 7:
				var bush_color: Color=[Color("#735038"),Color("#83633e"),Color("#635439")][(s+n)%3]
				block(Vector3(1.6+n*1.84,.49,sin(n*1.4+s)*2.34),Vector3(4.18,1.53,4.63),bush_color,s*.17+n,true)
			mount=crest
			h=heel+sin(slope)*14.5
		for k in 3:
			var rise:=h*(.28+.35*k)
			block(Vector3(2.1+k*4.23,rise*.5-.14,0),Vector3(4.5,rise+.28,8.91),Color("#756044") if k==0 else Color("#554e38"))
		block(Vector3(.54,1.05,0),Vector3(1.41,1.04,8.38),Color("#645b3a"),0,true)
		for i in 2:
			var x:=3.5+i*6.1+sin(s*.11)
			var z:=-2.6+i*4.25
			var top:=Vector3(x+.73*sin(s),8.5+i*2.14+sin(s*.35),z)
			if wooded: top.y+=h*x*.068
			span(Vector3(x,0,z),top,.26,.24,Color("#634537"))
			for j in 3:
				var a:=2.32*j+s
				var p:=top+Vector3(1.6*sin(a),j*.98-1,1.6*cos(a))
				span(top-Vector3.UP*(3-j*.4),p,.13,.16,CHARCOAL)
				if wooded and (s+i)%5!=0:
					for side in [-1,1]:
						var twig:=p+Vector3(cos(a+side)*1.42,1.47,sin(a+side)*1.52)
						span(p,twig,.063,.068,Color("#665143"))
					if j==0:
						block(p,Vector3(3.27,1.46,3.13),Color("#715539"),a,true)
				else:
					block(p,Vector3(4.62,2.36,4.13),Color("#44523a") if i==0 else Color("#354533"),a,true)

func avenue() -> void:
	apartment_gate()
	for area in [[1058,1768,5.25],[1957,2387,5.35],[2672,2876,5.2],[3044,3264,5.7],[3438,3598,5.5]]:
		wooded_bank(area[0],area[1],area[2])
	# Continue the planting into the side streets. The nearest tree trunks
	# are still outside the full width of traffic crossing the intersection.
	for j in [1215,1400,City.COACH_JUNCTION,1776,2191]:
		mount=route.frame(j)
		for k in 5:
			var x:=route.outer(j)+18.5+k*7.28
			block(Vector3(x,.82,-13.61),Vector3(7.42,2.32,7.4),Color("#66543e"))
			block(Vector3(x,2.1,-11.37),Vector3(8.74,2.07,3.94),Color("#495839"),0,true)
			mount=mount.translated_local(Vector3(0,0,-14))
			tree_detail(x,7.38+cos(k))
			mount=route.frame(j)
	# Distant apartment ends close the view along the long bends.
	for s in [150,427,705,1098,1270,1664,2077,2316,2672,2882,3240,3482]:
		mount=route.frame(s)
		for k in 3:
			var color:=Color("#cdc6bc") if k!=1 else Color("#a6afb0")
			var p:=Vector3(route.inner(s)-56.0-5*k,-1.5,35-k*35)
			var height: float=59.0+(s+7*k)%25
			if s==3482:
				p.x-=74
				height=16.0+3.5*k
			tower(p,21,22,height,color)
			block(p+Vector3(8,height*.5,11.1),Vector3(1.92,height,.65),CHARCOAL)
			block(p+Vector3(11,height*.5,0),Vector3(1.77,height,4.13),STEEL)
	# The bakery rounds the near corner. Its neighbour across the junction
	# has the conspicuous green band below the second floor windows.
	arcade(1918,1,17,"PARIS BAGUETTE",Color("#23446a"),"베이커리  ·  카페",5,5.7)
	var corner:=mount.translated_local(Vector3(-7.75,0,-4.44))
	for i in 7:
		mount=corner.rotated_local(Vector3.UP,-i*PI/12)
		block(Vector3(0,8.76,4.15),Vector3(1.33,17.56,1.05),GLASS)
		block(Vector3(.612,8.81,4.68),Vector3(.071,17.51,.09),STEEL)
		for j in 5:
			block(Vector3(0,3.41+j*3.29,4.72),Vector3(1.33,.91,.14),Color("#23446a") if j==0 else TAUPE)
	arcade(1952,1,16,"NH   농협",Color("#137450"),"내과  ·  건강검진",4)
	arcade(1968,1,15,"동탄 부동산",Color("#98482f"),"학원",5)
	# Utility cabinets beside the bus road.
	for d in [1057,1315,1758,2065,2270]:
		mount=route.frame(d).translated_local(Vector3(route.outer(d)+.94,0,0))
		block(Vector3(0,1.32,0),Vector3(.94,2.43,.86),CHARCOAL)
		block(Vector3(0,1.7,.44),Vector3(.73,1.49,.04),STEEL)
		block(Vector3(0,2.63,0),Vector3(1.31,.22,1.11),YELLOW)
		block(Vector3(0,.58,.02),Vector3(1,1.04,.94),YELLOW)
		for i in 3: span(Vector3(-.49+i*.37,.1,.51),Vector3(-.24+i*.37,1.07,.51),.06,.19,INK)

# The abutment meets the curb here. Follow the outer edge of each
# three-metre section so the panel joints meet through the bend.
func retaining_wall(d: float) -> void:
	if d<city.bridge-20:
		super.retaining_wall(d)
		return
	var saved:=mount
	var a:=route.spot(d-1.5,route.outer(d-1.5)+.1)
	var b:=route.spot(d+1.5,route.outer(d+1.5)+.1)
	mount=Transform3D(Basis.looking_at(a.direction_to(b)).scaled_local(Vector3(1,1,a.distance_to(b)/3)),(a+b)*.5)
	var sun:=smoothstep(city.bridge+4,city.bridge+17,d)
	var stone:=Color("#9c9383").lerp(Color("#cabea7"),sun)
	var rng:=RandomNumberGenerator.new()
	rng.seed=int(d)
	# Recessed relief, a wide frame and contrasting formwork joints.
	block(Vector3(.43,2.38,0),Vector3(.82,4.76,3.13),stone)
	block(Vector3(.33,4.76,0),Vector3(.86,.16,3.1),stone.darkened(.14))
	block(Vector3(.26,.21,0),Vector3(.57,.4,3.04),Color("#948771"))
	for row in 3:
		var y:=1.06+1.38*row
		block(Vector3(.006,y,0),Vector3(.042,1.22,2.75),stone.darkened(.34))
		for col in 5:
			var z:=(col-2)*.546
			var notch:=rng.randf_range(.34,.86)
			for pair: Vector2 in [Vector2(0,notch),Vector2(notch,1.2)]:
				var c:=stone.darkened(rng.randf_range(.01,.09))
				block(Vector3(-.017,y-.60+(pair.x+pair.y)*.5,z),Vector3(.048,pair.y-pair.x-.02,.528),c)
	if d<city.bridge+15:
		block(Vector3(-.049,2.19,.51),Vector3(.04,.154,.16),CHARCOAL,0,true)
	# Leaf litter below the creepers and a narrow drainage strip below
	# the kerb. Keep both recessed outside the continuous yellow stripe.
	block(Vector3(-.085,.163,0),Vector3(.205,.041,3.02),Color("#715744"))
	block(Vector3(-.293,.009,0),Vector3(.15,.012,3.04),Color("#665c4f"))
	if int(d)%12==0:
		for k in 9: block(Vector3(-.296,.019,k*.069-.28),Vector3(.14,.006,.043),CHARCOAL)
	if sun>.08:
		var cover:=smoothstep(city.bridge+4,city.bridge+14,d)*(1.0-smoothstep(3367,3380,d))
		for n in roundi(cover*9):
			wall_vine(rng,4.76,-1,rng.randi_range(8,15))
		for n in 5:
			wall_vine(rng,.18,1,rng.randi_range(2,7))
		for n in 14:
			block(Vector3(-.118,.19,rng.randf_range(-1.5,1.5)),Vector3(.146,rng.randf_range(.021,.093),.34),Color("#705336").darkened(rng.randf_range(0,.26)),0,true)
	mount=saved

# A separate per-panel seed keeps the rest of the town independent of
# the small details on this wall.
func wall_vine(rng: RandomNumberGenerator,y: float,dir: int,steps: int) -> void:
	var bark:=Color("#533e30").lightened(rng.randf_range(.0,.09))
	var p:=Vector3(rng.randf_range(-.106,-.072),y,rng.randf_range(-1.44,1.44))
	for i in steps:
		var q:=p+Vector3(rng.randf_range(-.007,.007),dir*rng.randf_range(.18,.33),rng.randf_range(-.18,.18))
		if q.y<.21 or absf(q.z)>1.6: break
		var w:=lerpf(.022,.008,float(i)/steps)
		span(p,q,w,w,bark)
		var side:=1 if rng.randf()>.5 else -1
		var tip:=q+Vector3(-.009,dir*rng.randf_range(.08,.24),side*rng.randf_range(.14,.44))
		if tip.y>.18:
			span(q,tip,.011,.013,bark)
			span(tip,tip+Vector3(.006,dir*.17,side*rng.randf_range(-.11,.28)),.008,.008,bark)
		p=q

func winter_tree(x: float,base: float,h: float) -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=int(h*100)
	var bark:=Color("#534438")
	var root:=Vector3(x,base,0)
	var top:=root+Vector3(-1.25,h*.29,.17) if base>4 else root+Vector3(-.28,h*.42,.17)
	span(root,top,.29,.27,bark)
	for i in 7:
		var a:=i*2.4+h
		var v:=Vector3(cos(a),0,sin(a))
		var fork:=top.lerp(root,rng.randf_range(.01,.29))
		var elbow:=fork+(v*rng.randf_range(.12,.24)+Vector3.UP*rng.randf_range(.09,.23))*h
		span(fork,elbow,.108,.114,bark)
		for side in [-1,1]:
			var limb:=v.rotated(Vector3.UP,rng.randf_range(.24,.89)*side)
			var p:=elbow+(limb*.166+Vector3.UP*rng.randf_range(.052,.22))*h
			span(elbow,p,.05,.056,bark)
			for j in [-1,1]:
				var twig:=limb.rotated(Vector3.UP,j*.82)
				var q:=p+(twig*rng.randf_range(.074,.19)+Vector3.UP*rng.randf_range(.02,.17))*h
				span(p,q,.024,.023,bark)
				for k in [-1,1]:
					var tip:=(twig.rotated(Vector3.UP,k*.66)*.082+Vector3.UP*rng.randf_range(-.01,.14))*h
					span(q,q+tip,.014,.012,bark)

# Overhead direction board seen beyond the oncoming bus at 15:24:29.
func station_approach_signs() -> void:
	var s:=3457.0
	mount=route.frame(s).translated_local(Vector3(route.outer(s)+.71,0,0))
	block(Vector3(0,4.07,0),Vector3(.21,8.14,.21),STEEL)
	for h in [5.38,7.14]:
		block(Vector3(-3.47,h,0),Vector3(7.12,.114,.15),STEEL)
		block(Vector3(0,h,0),Vector3(.29,.27,.29),INK)
	mount=mount.translated_local(Vector3(-3.96,6.3,.13))
	var enamel:=Color("#164677")
	block(Vector3.ZERO,Vector3(6.64,3.06,.14),LINE)
	block(Vector3(0,0,.077),Vector3(6.55,2.97,.042),enamel)
	block(Vector3(2.22,-.31,.106),Vector3(1.94,.42,.021),Color("#226248"))
	block(Vector3(2.28,.32,.112),Vector3(.96,.59,.05),LINE,0,true)
	block(Vector3(2.28,.32,.14),Vector3(.9,.53,.04),enamel,0,true)
	text("1",Vector3(2.28,.32,.174),.39)
	text("병점(한신대)역",Vector3(0,1.19,.114),.37)
	text("Byeongjeom (Hanshin Univ.) Stn",Vector3(0,.819,.114),.144)
	text("화 성 시 청",Vector3(-2.21,-.39,.114),.355)
	text("Hwaseong City Hall",Vector3(-2.21,-.735,.114),.167)
	text("한신대학교",Vector3(-2.21,-1.157,.114),.34)
	text("수 원 Suwon",Vector3(2.22,-.31,.128),.29)
	text("병점구청",Vector3(2.22,-.851,.114),.375)
	text("Byeongjeom District Ofc",Vector3(2.22,-1.2,.114),.143)
	text("100m",Vector3(0,-1.204,.114),.317)
	block(Vector3(0,-.24,.12),Vector3(.137,1.38,.019),LINE)
	block(Vector3(0,-.56,.12),Vector3(2.3,.137,.018),LINE)
	for i in [-1,1]:
		span(Vector3(0,.55,.126),Vector3(i*.16,.302,.126),.082,.094,LINE)
		for dy in [-.16,.16]:
			span(Vector3(i*1.18,-.56,.126),Vector3(i*.95,-.56+dy,.126),.082,.094,LINE)
	s+=16
	mount=route.frame(s).translated_local(Vector3(route.outer(s)+.76,0,0))
	block(Vector3(0,3.3,0),Vector3(.153,6.6,.16),STEEL)
	block(Vector3(-1.57,5.47,0),Vector3(2.7,1.87,.14),INK)
	block(Vector3(-1.57,5.47,.075),Vector3(2.62,1.79,.071),YELLOW)
	text("어린이보호구역",Vector3(-1.57,6.0,.12),.334,INK)
	text("SCHOOL ZONE",Vector3(-1.57,5.59,.12),.247,INK)
	text("어린이 안전을 위해\n속도를 줄이세요",Vector3(-1.57,4.98,.12),.239,INK)

# At the signal the retaining wall steps back from the kerb, revealing
# a painted recess, a fenced footway and the entrance beside the brick house.
func fork_frontage() -> void:
	station_approach_signs()
	for d in range(3344,3382,4):
		mount=route.frame(d)
		block(Vector3(7.7,2.12,0),Vector3(9.85,4.51,4.19),Color("#705e43"))
		if d%8==0 or d==3380: winter_tree(3.61+.51*cos(d),4.26,5.56+sin(d))
	mount=route.frame(3382.38)
	block(Vector3(3.6,1.87,0),Vector3(2.56,3.77,.33),CONCRETE)
	for d in range(3384,3413,3):
		mount=route.frame(d)
		if city.rail_clear(d,1.56) and not city.curb_open(d):
			for i in range(1,12):
				block(Vector3(route.outer(d)+.38,.62,i*.25-1.5),Vector3(.041,.865,.045),INK)
		var painted:=d<3391
		var h:=3.06 if painted else 1.74
		var x:=4.71 if painted else 5.6
		var color:=Color("#199dcc") if painted else Color("#b8ae9c")
		block(Vector3(x+4,h*.43,0),Vector3(7.64,h*.91,3.18),Color("#715d43"))
		block(Vector3(x+.1,h*.5,0),Vector3(.23,h,3.14),color)
		block(Vector3(x-.022,h-.02,0),Vector3(.16,.105,3.13),color.darkened(.21))
		for i in 5:
			block(Vector3(x-.034,h*.5,(i-2)*.546),Vector3(.057,h-.42,.53),color.darkened(.06))
		if painted:
			for j in 3:
				block(Vector3(x-.075,2.25+.117*(j%2),j*.26-.9),Vector3(.034,.245,.43),LINE,0,true)
			for j in 7:
				var z:=(j-3)*.414
				var y:=1.03+.24*cos(d+j*4.5)
				block(Vector3(x-.087,y*.5,z),Vector3(.052,y,.106),Color("#4c8046"))
				block(Vector3(x-.101,y,z),Vector3(.039,.37,.388),YELLOW,0,true)
				block(Vector3(x-.121,y,z),Vector3(.027,.177,.162),BRICK,0,true)
		else:
			block(Vector3(5.14,.198,0),Vector3(.94,.25,3.2),Color("#7c6043"))
			if d%6==0: winter_tree(7.53,1.24,8.84+cos(d))
	for d in [3393,3402,3408]:
		mount=route.frame(d)
		winter_tree(3.79,.13,9.6+sin(d))
	# The cabinet has a small yellow pitched roof and a striped kick plate.
	mount=route.frame(3397).translated_local(Vector3(3.47,0,0))
	block(Vector3(0,1.43,0),Vector3(.88,2.54,.81),CHARCOAL)
	block(Vector3(0,1.91,.421),Vector3(.69,1.27,.057),STEEL)
	for side in [-1,1]:
		span(Vector3(.68*side,2.71,0),Vector3(0,2.96,0),1.2,.11,YELLOW)
	block(Vector3(0,.7,.04),Vector3(.95,1.09,.91),YELLOW)
	for i in 3: span(Vector3(-.46+i*.34,.16,.52),Vector3(-.22+i*.34,1.22,.52),.07,.158,INK)
	# Two small roadside banners, one tied to the rail and one to the trees.
	for d in [3385,3405]:
		mount=route.frame(d)
		var p:=Vector3(2.434,.681,0) if d==3385 else Vector3(3.29,2.04,0)
		block(p,Vector3(.056,.744,4.39),Color("#252a42"))
		block(p+Vector3(-.026,.191,0),Vector3(.029,.346,4.37),YELLOW)
		text("병점역 생활권" if d==3385 else "방문 예약 접수",p+Vector3(-.059,.191,0),.272,INK,-PI*.5)
		text("신규 분양 안내" if d==3385 else "견본주택 개관",p+Vector3(-.05,-.177,0),.299,LINE,-PI*.5)
		if d==3405:
			for side in [-1,1]:
				for y in [-.33,.33]: span(p+Vector3(0,y,2.18*side),p+Vector3(.43,y,3*side),.014,.014,TAUPE)
	mount=route.frame(3416.5)
	block(Vector3(11.16,.018,0),Vector3(18.04,.08,7.15),Color("#746e66"))
	block(Vector3(10.05,-.02,-8.58),Vector3(6.08,.15,10.08),Color("#706a62"))
	roadside_vehicle(Vector3(9.4,.057,-6.15),1.49,LINE)
	roadside_vehicle(Vector3(9.4,.057,-9.21),1.68,CHARCOAL)
	mount=route.frame(3424)
	block(Vector3(17.7,4.15,0),Vector3(9.6,8.3,13.68),Color("#955f4d"))
	block(Vector3(17.7,8.3,0),Vector3(10,.34,14.11),CHARCOAL)
	block(Vector3(12.7,2.68,4.48),Vector3(2.6,.24,4.17),INK)
	block(Vector3(12.77,1.22,4.36),Vector3(.21,2.48,1.56),CHARCOAL)
	for z in [2.65,6.27]: block(Vector3(11.58,1.3,z),Vector3(.15,2.6,.15),CHARCOAL)
	for j in 3:
		for i in range(-2,3):
			block(Vector3(12.89,1.47+j*2.54,i*2.73),Vector3(.17,1.39,1.49),CHARCOAL)
			block(Vector3(12.831,1.47+j*2.54,i*2.73),Vector3(.11,1.19,1.32),GLASS)
		block(Vector3(16.53,1.47+j*2.54,6.84),Vector3(1.68,1.35,.17),GLASS)

# The east side of the flyover encloses the diverging lane. Behind the
# ramp, align the bank to the exit heading instead of the blue through line.
func flyover_banks() -> void:
	var fork:=city.bridge-20
	var end:=fork+12
	var x:=city.exit_offset(end,fork)+2.54
	var yaw:=-atan((city.exit_offset(end+1,fork)-city.exit_offset(end-1,fork))*.5)
	var edge:=route.frame(end).translated_local(Vector3(x,0,0)).rotated_local(Vector3.UP,yaw)
	for k in 8:
		mount=edge.translated_local(Vector3(0,0,-k*4.12-2.1))
		block(Vector3(2.35,2.13,0),Vector3(1.21,4.26,4.22),Color("#8f8676"))
		block(Vector3(7.7,1.9,0),Vector3(9.64,4.88,4.22),Color("#605b40"))
		block(Vector3(2.31,4.26,0),Vector3(1.65,.22,4.21),CONCRETE)
		for y in [.93,2,3.07]: block(Vector3(1.73,y,0),Vector3(.106,.073,4.2),CHARCOAL)
		if k>2: tree_detail(5,9.42+sin(k))
	fork_frontage()
	# The distant towers are viewed obliquely from the curve under the span.
	mount=route.frame(3394)
	for i in range(-1,4):
		tower(Vector3(-108-i*12,-2,-72-i*29),16.2,22,14+3.43*(i%3),Color("#c4beac"))
	mount=route.frame(city.bridge).rotated_local(Vector3.UP,-.34)
	for z in [-6,8]:
		for side in [-1,1]:
			block(Vector3(9+side*.85,2.58,z),Vector3(.17,4.56,8.03),CONCRETE)
			for j in range(-3,4):
				block(Vector3(9+side*.95,2.58,z+j),Vector3(.15,4.56,.086),Color("#6b6960"))
		for x_lamp in [-6,4]:
			block(Vector3(x_lamp,5.08,z),Vector3(.49,.13,1.91),Color("#fff6d5"))

	# The service road behind the pier is screened by a low planted bank.
	for k in range(-2,7):
		var z:=k*3.5
		block(Vector3(35,.49,z),Vector3(7.6,1.28,3.55),Color("#756445"))
		block(Vector3(32.3,1.46,z),Vector3(2.91,2.14,4.9),Color("#525b3d"),0,true)
		block(Vector3(31.14,1.41,z),Vector3(.12,2.81,.11),CHARCOAL)
		for y in [.47,1.32,2.17]:
			block(Vector3(31.14,y,z),Vector3(.086,.075,3.62),STEEL)
		if k%2: tree_detail(36.5,8.8)

# The return footage shows a second surface street beside the cutting,
# then a railway screen behind the oncoming lanes after the junction.
func return_landmarks() -> void:
	for s in range(2583,2924,3):
		mount=route.frame(s)
		var x:=city.return_edge(s)-7.36-city.return_bay(s)
		block(Vector3(x-.18,.092,0),Vector3(.32,.19,3.27),CONCRETE)
		if s<2643 or s>=2764:
			fence(x-.46,INK,false)
		if s<2829:
			block(Vector3(-22.57,.52,0),Vector3(.39,1.04,3.18),CONCRETE)
			block(Vector3(-22.56,1.16,0),Vector3(.18,.19,3.18),STEEL)
		if s>=2680 and s<2760:
			block(Vector3(x-1.3,1.4,0),Vector3(.31,2.8,3.2),Color("#726247"))
			if s%6==0:
				span(Vector3(x+.33,.027,-1),Vector3(x+2.84,.027,.86),.16,.012,LINE)
	for s in [2680,2694]:
		mount=route.frame(s)
		roadside_vehicle(Vector3(-31.88,.008,0),PI,Color("#f5c746") if s==2680 else LINE,true)
	mount=route.frame(2621)
	for x in [-22.53,-31.21]:
		block(Vector3(x,3.44,0),Vector3(.28,6.88,.28),STEEL)
	block(Vector3(-26.87,6.8,0),Vector3(8.98,.38,.32),STEEL)
	block(Vector3(-26.87,6.18,-.23),Vector3(7.96,1.25,.29),CHARCOAL)
	text("동탄신도시    ↑     기흥",Vector3(-26.87,6.18,-.395),.48,LINE,PI)
	# A planted island is visible at the mouth of the cutting, before the
	# right slip diverges. The opposite lane stays on its own side of it.
	for s in range(2831,2916,4):
		var left:=city.return_edge(s+2)-.07
		var width:=maxf(0.0,route.median(s)-left-2.6)
		if width<.62: continue
		mount=route.frame(s)
		var x:=route.median(s)-1.23-width*.5
		block(Vector3(x,.08,0),Vector3(width,.23,4.14),TAUPE)
		block(Vector3(x,.48,0),Vector3(width-.14,.77,4.12),Color("#595637"))
		if width>4.4 and s%8==7:
			block(Vector3(x,2.36,0),Vector3(.17,4.72,.17),Color("#675040"))
			for n in 3:
				block(Vector3(x+.56*sin(n*2.04),4.21+n*.38,.63*cos(n*2.04)),Vector3(3.49,1.47,3.51),Color("#475338"),s*.21,true)
	# Cover the far end of the open trench below the surface crossing.
	mount=route.frame(2829)
	block(Vector3(-14.04,-.46,0),Vector3(16.55,.84,.65),CONCRETE)
	for s in range(2990,3262,4):
		mount=route.frame(s)
		var x:=city.return_edge(s)-10.4
		var h:=clampf((s-2990)*.107,1.2,4.22)
		block(Vector3(x,h*.5,0),Vector3(.44,h,4.33),Color("#78695b"))
		block(Vector3(x,h,0),Vector3(.58,.17,4.36),CONCRETE)
		if s>3058:
			block(Vector3(x,h+.56,0),Vector3(.17,1.13,4.37),TEAL_FENCE)
			block(Vector3(x+.15,h*.5,1.98),Vector3(.16,h+2.39,.13),CHARCOAL)
			if s%24==2:
				block(Vector3(x-1.62,5.68,0),Vector3(.17,11.36,.17),STEEL)
				span(Vector3(x-1.62,10.86,0),Vector3(x-5.32,9.4,0),.14,.11,CHARCOAL)
				block(Vector3(x-4.01,9.42,0),Vector3(4.93,.16,.14),CHARCOAL)
	# Return traffic alone crosses the striped table under the flyover.
	mount=route.frame(city.bridge+2)
	for x in [-16.2,-19.8]:
		for k in range(-4,5):
			block(Vector3(x+.373*k,.033,0),Vector3(.378,.018,2.04),LINE if k%2 else YELLOW,-.25)

func frontage_road() -> void:
	flyover_banks()
	return_landmarks()
	# Green panels and expansion posts on the depressed carriageway.
	for d in range(2651,2829,3):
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
		for d in range(-62 if j==city.fork else -24,14,2):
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
	mount=route.frame(city.school+13).translated_local(Vector3(14.1,0,0))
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
			span(Vector3(0,y,z),Vector3(-91,y-3,z+46),.061,.061,CHARCOAL)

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
			# Keep the girder behind the face of the hanging direction sign.
			var length:=8.43 if x==0 and z==8 else 9.92
			block(Vector3(x,6.07,z),Vector3(.19,1.28,length),Color("#586b3b"))
			block(Vector3(x,5.22,z),Vector3(.32,.12,10.24),Color("#485632"))

func school_front() -> void:
	# The turquoise mural is a low boundary. The building sits behind the
	# schoolyard fence, with a separate stairwell on the near gable.
	mount=route.frame(city.school+62)
	for i in range(-9,10):
		var z:=i*4.12
		block(Vector3(9.86,.35,z),Vector3(.16,.72,4.12),Color("#4b8790"))
		block(Vector3(10.37,3.53,z),Vector3(.12,2.16,.12),Color("#30534b"))
		for y in [3.06,3.74,4.55]:
			block(Vector3(10.37,y,z),Vector3(.062,.064,4.18),TEAL_FENCE)
		for j in 4:
			block(Vector3(10.37,3.61,z+.83*j),Vector3(.044,1.84,.044),TEAL_FENCE)
		if i%2==0:
			for j in 3:
				block(Vector3(9.87,1.04+sin(j*1.62)*.36,z+j*.83),Vector3(.15,1.13,1.88),LINE,0,true)
	for z in range(-39,42,5):
		block(Vector3(15.35,8,z),Vector3(.43,16,.32),Color("#87594a"))
	for y in [4.21,7.86,11.51,15.16]:
		block(Vector3(15.35,y,0),Vector3(.52,.31,83),TAUPE)
		for x in range(18,43,4):
			block(Vector3(x,y-1.38,41.55),Vector3(2.74,2.16,.17),GLASS)
			block(Vector3(x,y-1.38,41.68),Vector3(.09,2.16,.11),LINE)
	block(Vector3(19,8.45,42),Vector3(5.1,16.9,3.42),Color("#895746"))
	block(Vector3(19,8.83,43.74),Vector3(2.21,14.54,.21),GLASS)
	for j in 9: block(Vector3(19,1.87+j*1.73,43.91),Vector3(2.34,.12,.24),TAUPE)
	block(Vector3(28.96,16.13,0),Vector3(27.72,.41,83.65),TAUPE)
	for d in [3665,3675,3691,3709,3723,3739]:
		mount=route.frame(d)
		tree_detail(8.64,8.7)
	mount=route.frame(3742)
	for k in [-1,1]:
		block(Vector3(11,1.88,k*4.6),Vector3(1.7,3.76,1.87),Color("#81594b"))
		block(Vector3(11,3.81,k*4.6),Vector3(1.96,.29,2.16),TAUPE)
	# A low-rise street on the far side of the signal, then the white
	# warehouse wall, open-air parking decks and residential blocks.
	for d in [3688,3719,3869,3892]:
		mount=route.frame(d)
		var x: float=-19.0 if d<3800 else route.inner(d)-10.3
		tower(Vector3(x,0,0),9,19,9.84 if d<3800 else 12.8,Color("#b69d88"))
		block(Vector3(x+4.57,3.48,0),Vector3(.23,.91,17.82),Color("#495e61"))
		if d<3800:
			for z in [-6,0,6]: roadside_vehicle(Vector3(-12.44,.16,z),PI*.41,LINE if z else INK)
	for d in [3884,3931,3960,3991,4034]:
		mount=route.frame(d)
		tower(Vector3(42,-1,0),14,24,34+d%11,Color("#ccbeaa"))
		for i in range(-10,11,5):
			block(Vector3(34.53,18,i),Vector3(1.41,38,.51),Color("#a0604e"))
	garage_entry()

func garage_entry() -> void:
	# The end bay of the garage faces the kerb, beyond the P sign. Use
	# the garage frame for the opening and the local road frame for the
	# pavement so that the 12 m cut in the kerb stays aligned on the bend.
	mount=route.frame(City.GARAGE_ENTRY-22)
	for i in range(-18,23,4):
		block(Vector3(12.27,6,i),Vector3(.33,12,.55),LINE)
	block(Vector3(12.27,8.24,-22),Vector3(.33,7.52,.55),LINE)
	block(Vector3(18,5.85,24.18),Vector3(7.61,2.07,.27),BRICK)
	text("고객 주차장",Vector3(18,5.85,24.35),.95)
	mount=mount.translated_local(Vector3(12.2,0,-21)).rotated_local(Vector3.UP,-PI/2)
	block(Vector3(0,2.12,.05),Vector3(5.84,4.24,.34),Color("#151b21"))
	block(Vector3(0,4.36,.39),Vector3(6.44,.54,1.46),LINE)
	block(Vector3(0,4.23,1.16),Vector3(5.93,.34,.15),Color("#dda23d"))
	for k in range(-5,6):
		span(Vector3(k*.51-.114,4.08,1.25),Vector3(k*.51+.114,4.38,1.25),.05,.22,INK)
	for side in [-1,1]:
		block(Vector3(side*2.96,2.06,.38),Vector3(.45,4.12,1.47),CONCRETE)
		block(Vector3(side*2.96,.92,1.13),Vector3(.47,1.84,.12),CHARCOAL)
		for k in 4:
			block(Vector3(side*2.96,.24+k*.46,1.21),Vector3(.47,.21,.09),YELLOW)
		block(Vector3(side*1.96,.81,.97),Vector3(.38,1.62,.49),BRICK)
		block(Vector3(side*1.96,1.21,1.24),Vector3(.32,.41,.08),INK)
	block(Vector3(0,.98,.95),Vector3(3.86,.125,.14),LINE)
	for k in range(-4,5,2): block(Vector3(k*.415,.98,.95),Vector3(.39,.13,.15),BRICK)
	mount=route.frame(City.GARAGE_ENTRY)
	var edge:=route.outer(City.GARAGE_ENTRY)
	block(Vector3(edge+3.49,-.044,0),Vector3(7.32,.076,12.07),Color("#585859"))
	for side in [-1,1]:
		block(Vector3(edge+3.78,.07,side*5.86),Vector3(6.93,.16,.22),TAUPE)
	# A blade facing approaching traffic, at the outer end of the driveway.
	block(Vector3(edge+4.98,2.23,-5.23),Vector3(.16,4.46,.15),CHARCOAL)
	block(Vector3(edge+3.08,3.32,-5.23),Vector3(4.12,1.21,.16),BRICK)
	text("고객주차장  →",Vector3(edge+3.08,3.36,-5.13),.47)

func station_square(square: Transform3D) -> void:
	# The last building has circular upper windows, an orange roof hoarding
	# and a single red awning. A street continues between it and the stair.
	mount=square.translated_local(Vector3(-14.75,0,-46.85))
	var stone:=Color("#bea88b")
	block(Vector3(0,8,-7),Vector3(19,16,14),stone)
	for k in range(-9,10,3):
		block(Vector3(k,8,.07),Vector3(.16,16,.17),CONCRETE)
	for y in [4.08,7.95,11.71,15.98]:
		block(Vector3(0,y,.17),Vector3(19.31,.26,.49),TAUPE)
	for k in 3:
		var y:=2.01+3.82*k
		block(Vector3(-4.31,y,.11),Vector3(8.01,2.13,.28),GLASS)
		block(Vector3(4.93,y,.14),Vector3(7.44,2.11,.31),INK)
		for x in [-6,-4,-2,3,5,7]: block(Vector3(x,y,.32),Vector3(.089,2.1,.11),STEEL)
	for p in [Vector2(.45,5.63),Vector2(.45,9.73),Vector2(4.62,13.82),Vector2(7.42,13.82)]:
		block(Vector3(p.x,p.y,.37),Vector3(2.09,2.09,.26),CHARCOAL,0,true)
		block(Vector3(p.x,p.y,.48),Vector3(1.78,1.78,.21),Color("#84a2a1"),0,true)
		span(Vector3(p.x-.58,p.y-.58,.59),Vector3(p.x+.58,p.y+.58,.59),.068,.082,CHARCOAL)
	block(Vector3(-3,13.86,.32),Vector3(12.42,3.64,.48),Color("#ab3f27"))
	text("중화요리 전문점",Vector3(-3,14.64,.59),1.02)
	text("짜장면  3,900원   짬뽕  7,900원",Vector3(-3,13.11,.59),.62,YELLOW)
	block(Vector3(4.65,7.54,.35),Vector3(9.21,1.33,.28),Color("#383758"))
	text("청년 문화 커뮤니티",Vector3(4.65,7.54,.53),.64)
	block(Vector3(4.15,3.23,1.18),Vector3(8.65,.31,2.27),BRICK)
	block(Vector3(4.15,2.98,2.28),Vector3(8.65,.39,.18),Color("#962c28"))
	block(Vector3(-4.57,4.31,.46),Vector3(7.42,1.11,.28),BLUE)
	text("공인중개사",Vector3(-4.57,4.31,.63),.59)
	for i in range(4):
		mount=square.translated_local(Vector3(17.71+8*i,0,-46-i*3.8))
		tower(Vector3(0,0,-11),14.53,19,14+i*2.16,Color("#b8ac98"))
	mount=square.translated_local(Vector3(16.11,0,-42.5))
	block(Vector3(0,7.35,-4),Vector3(13.28,14.71,8),Color("#3b5454"))
	for x in range(-6,7,2): block(Vector3(x,7.35,.07),Vector3(.1,14.64,.19),STEEL)
	for y in range(0,15,3): block(Vector3(0,y,.08),Vector3(13.31,.13,.18),CHARCOAL)
	block(Vector3(0,3.6,.24),Vector3(13.31,1.31,.28),Color("#364035"))
	text("OLIVE   YOUNG",Vector3(0,3.64,.41),.76)
	for i in range(-1,2):
		mount=square.translated_local(Vector3(12*i-1,0,-91))
		tower(Vector3.ZERO,11.6,17,15.7+1.72*i,Color("#996650"))
	mount=square
	block(Vector3(-1.55,-.084,-64),Vector3(7.28,.12,42),Color("#555356"))
	for d in [45,59,73]:
		for side in [-1,1]:
			block(Vector3(-1.55+5.28*side,.022,-d),Vector3(3.38,.19,14.04),TAUPE)
			block(Vector3(-1.55+4.33*side,3.21,-d),Vector3(.19,6.42,.19),STEEL)

# Bicycles parked in front of the coffee shop, behind the pedestrian path.
# Twelve straight rim sections fit the same instanced batches as the rails.
func bicycle_stand(first: float,count: int,rental:=false) -> void:
	for i in count:
		var s:=first+i*.82
		var color: Color=YELLOW if rental else [CHARCOAL,BRICK,BLUE,STEEL,INK][i]
		mount=route.frame(s).translated_local(Vector3(route.outer(s)+3.51,.15,0)).rotated_local(Vector3.UP,-.28+.1*(i%3))
		block(Vector3(-.54,.06,0),Vector3(.11,.12,.83),STEEL)
		var seat:=Vector3(.18,.93,0)
		var chain:=Vector3(.05,.34,0)
		var head:=Vector3(-.41,.89,0)
		for side in [-1,1]:
			var hub:=Vector3(.54*side,.33,0)
			for j in 12:
				var a:=TAU*j/12
				var b:=TAU*(j+1)/12
				var start:=hub+Vector3(cos(a),sin(a),0)*.32
				span(start,hub+Vector3(cos(b),sin(b),0)*.32,.053,.054,INK)
				if j%3==1: span(start,hub,.018,.012,STEEL)
			span(hub,head if side<0 else seat,.046,.052,color)
		span(Vector3(.54,.33,0),chain,.046,.05,color)
		span(chain,head,.052,.061,color)
		span(seat,chain,.041,.06,color)
		span(head,seat,.046,.048,color)
		span(head,Vector3(-.35,1.11,0),.039,.045,CHARCOAL)
		block(Vector3(-.35,1.11,0),Vector3(.047,.059,.56),INK)
		block(seat,Vector3(.25,.075,.14),INK,0,true)
		if rental: block(Vector3(-.59,1,0),Vector3(.32,.23,.36),YELLOW)

func station_shops() -> void:
	# The opposite view reveals which businesses share a facade and
	# the gap between the hearing-aid corner and the tall glass cafe.
	var fronts:=[
		[4214,22.1,"행복 공인중개사",Color("#287989"),"학원"],
		[4235,15.5,"7-ELEVEN",Color("#24724b"),"노래연습장"],
		[4250,14.4,"LUNA PC",Color("#263547"),"PC"],
		[4265,14.7,"병점 국수",Color("#8b4939"),"학원"],
		[4280,14.7,"PARIS BAGUETTE",Color("#193e64"),"베이커리"],
		[4294,12.4,"약천  건강식품",Color("#277e91"),"다이어트"],
		[4305,9.1,"안경",Color("#b59246"),"병점 경희한의원"],
		[4323,4.7,"OK 약국",Color("#ac332b"),""],
		[4335,18.7,"A TWOSOME PLACE",Color("#224450"),""],
		[4354,18.6,"OOZY COFFEE",Color("#263e30"),""],
	]
	for k in fronts.size():
		var f: Array=fronts[k]
		arcade(f[0],1,f[1],f[2],f[3],f[4],3+k%4,5.14)
		match k:
			1:
				for i in 3: block(Vector3(0,2.94+i*.086,.724),Vector3(15.32,.087,.032),[BRICK,LINE,YELLOW][i])
			6:
				block(Vector3(0,9.33,.34),Vector3(8.93,2.48,.47),Color("#35445a"))
				text("보청기",Vector3(0,9.31,.609),1.52)
				var corner:=mount
				mount=corner.translated_local(Vector3(-4.57,0,-6.98)).rotated_local(Vector3.UP,-PI*.5)
				block(Vector3(0,9.34,.107),Vector3(13.78,2.46,.16),Color("#35445a"))
				text("보청기",Vector3(-2.92,9.31,.237),1.37)
				mount=corner
			7:
				block(Vector3(1.37,4.61,1.07),Vector3(1.45,1.83,.26),LINE)
				text("약",Vector3(1.37,4.61,1.245),1.2,BRICK)
			8:
				block(Vector3(0,5.84,1.11),Vector3(18.58,11.53,.18),Color("#365a68"))
				for i in range(-9,10): block(Vector3(i,5.86,1.24),Vector3(.055,11.41,.061),CONCRETE)
				for y in [.27,3.12,6.25,9.41,11.48]: block(Vector3(0,y,1.245),Vector3(18.52,.07,.08),LINE)
				block(Vector3(0,4.01,1.35),Vector3(14.3,1.18,.14),Color("#244452"))
				text("A TWOSOME PLACE",Vector3(0,4.04,1.45),.927)
				block(Vector3(4.85,4.02,1.45),Vector3(.31,.31,.043),BRICK,0,true)
			9:
				block(Vector3(0,.153,1.91),Vector3(17.4,.025,3.28),Color("#5a7549"))
				block(Vector3(0,5.17,.36),Vector3(17.2,1.17,.51),LINE)
				text("GUNGSEOCHAE  HAIR",Vector3(0,5.17,.652),.784,CHARCOAL)
		if k in [2,5,8,9]:
			block(Vector3(-4,1.13,2.63),Vector3(1.02,1.96,.16),f[3],-.25)
			text(["PC","건강","커피","커피"][[2,5,8,9].find(k)],Vector3(-4,1.64,2.75),.29,LINE,-.25)
			for j in 4: block(Vector3(-4.04,.57+j*.15,2.74),Vector3(.72,.062,.048),LINE,-.25)

func station_exchange() -> void:
	# The return-side yield sign faces the bus leaving the station.
	mount=route.frame(4168).translated_local(Vector3(route.inner(4168)-.81,0,0)).rotated_local(Vector3.UP,PI)
	block(Vector3(0,1.64,0),Vector3(.114,3.28,.113),STEEL)
	for k in 12:
		block(Vector3(0,3.73-k*.086,.089),Vector3(1.21-k*.103,.088,.051),LINE)
	block(Vector3(0,3.75,.126),Vector3(1.32,.105,.058),BRICK)
	for side in [-1,1]:
		span(Vector3(.628*side,3.75,.126),Vector3(0,2.684,.126),.066,.095,BRICK)
	text("양보",Vector3(0,3.43,.184),.238,INK)
	# An access road cuts the railway-side pavement just after the crossing.
	mount=route.frame(4263.5)
	block(Vector3(-20.5,-.064,0),Vector3(23,.12,13.13),Color("#595856"))
	for d in [-6.13,6.13]:
		block(Vector3(-20.5,.07,d),Vector3(21.54,.16,.23),TAUPE)
		block(Vector3(-11.4,.56,d),Vector3(.16,1.12,.16),STEEL)
	roadside_vehicle(Vector3(-17.66,0,-4.2),-1.38,STEEL)
	# A clear walk behind the 4324 m crossing interrupts seats and glazing.
	for s in [4294,4314,4334]:
		mount=route.frame(s).translated_local(Vector3(-12.67,0,0))
		block(Vector3(0,3.39,0),Vector3(3.92,.27,19.99),Color("#663d36"))
		block(Vector3(0,3.23,0),Vector3(3.76,.114,19.98),CHARCOAL)
		block(Vector3(.87,3.165,0),Vector3(.08,.064,19.67),LINE)
		for i in [-8,-4,0,4,8]:
			if absf(s-i-4324)<4: continue
			block(Vector3(-1.61,1.82,i),Vector3(.137,2.51,3.91),GLASS)
			block(Vector3(-1.48,1.57,i),Vector3(.19,3.13,.2),CHARCOAL)
			block(Vector3(-1.32,1.57,i),Vector3(.17,1.77,1.27),LINE)
			for j in 4:
				block(Vector3(-1.21,2.18-j*.39,i),Vector3(.067,.163,.95),BLUE if j==0 else STEEL)
			block(Vector3(-.67,.59,i),Vector3(.76,.17,2.73),TAUPE)
			for side in [-1,1]:
				block(Vector3(-.67,.35,i+.96*side),Vector3(.54,.42,.14),CHARCOAL)
		var z:=5.85 if s==4334 else 8.09
		block(Vector3(1.21,2.91,z),Vector3(.087,.72,.096),STEEL)
		block(Vector3(1.21,2.51,z),Vector3(1.28,.68,.15),BLUE)
		text("13A" if s==4314 else "버스",Vector3(1.21,2.51,z+.096),.36)
	# Arched roofs flank the crossing. Their uprights stay behind the
	# tapered outside edge even where a waiting bus is nearest the station.
	for s in [4350,4367]:
		mount=route.frame(s)
		var center: float=-13.04 if s==4350 else -12.23
		canopy(Vector3(center,2.1,0),2.22,11.78,Color("#32807a"))
		block(Vector3(center-1.94,1.35,0),Vector3(.17,2.7,11.77),GLASS)

func station_street() -> void:
	school_front()
	bicycle_stand(4271.7,3,true)
	bicycle_stand(4348.5,5)
	bicycle_stand(1941,4,true)
	# These face the return driver. The outbound road has its own markings.
	for x in [-3.6,-7.2]:
		zone_plate(City.SCHOOL_TABLE+6,x,"기점",true)
		diamond(3715,x)
		mount=route.frame(City.SCHOOL_TABLE-15).translated_local(Vector3(x,0,0)).rotated_local(Vector3.UP,PI)
		for k in 32:
			var a:=TAU*k/32
			var b:=TAU*(k+1)/32
			span(Vector3(cos(a)*1.19,.033,sin(a)*2.09),Vector3(cos(b)*1.19,.033,sin(b)*2.09),.13,.012,LINE)
		for spec in [[0,"30",1.06],[6,"보호구역",.68],[9,"어린이",.73]]:
			var axis:=route.frame(City.SCHOOL_TABLE-15-spec[0]).translated_local(Vector3(x,.055,0)).rotated_local(Vector3.UP,PI)
			var mark:=Art.sign_text(world,spec[1],axis.origin,spec[2],LINE)
			mark.basis=axis.basis*Basis(Vector3.RIGHT,-PI/2).scaled_local(Vector3(1,2.68,1))
			mark.visibility_range_end=65
	zigzag(3750,-5.4,12)
	# Warehouses opposite the parking garage and acoustic panels on the right.
	for d in range(3758,3810,23):
		mount=route.frame(d)
		var x:=route.inner(d)-12.72
		block(Vector3(x,3.96,0),Vector3(14.45,7.92,22.86),Color("#c4beb3"))
		block(Vector3(x,8.08,0),Vector3(15.2,.33,23.02),Color("#81766a"))
		for k in [-7,0,7]:
			block(Vector3(x+7.27,5.44,k),Vector3(.17,1.73,4.7),GLASS)
			block(Vector3(x+7.42,5.44,k),Vector3(.14,1.73,.11),STEEL)
		block(Vector3(x+7.24,2.01,0),Vector3(.14,4,6.05),CHARCOAL)
		roadside_vehicle(Vector3(x+10.2,.18,-6),PI,LINE)
	for d in range(3927,4047,3):
		mount=route.frame(d)
		block(Vector3(route.outer(d)+3.82,2.79,0),Vector3(.15,5.59,3.11),Color("#798282"))
		block(Vector3(route.outer(d)+3.67,2.84,1.49),Vector3(.2,5.68,.15),CHARCOAL)
		for h in [1.6,3.7,5.53]:
			block(Vector3(route.outer(d)+3.66,h,0),Vector3(.14,.14,3.08),CHARCOAL)
	for s in [3772,3804]:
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
	# The white car is on a forecourt just before the unloading space.
	mount=route.frame(4125).translated_local(Vector3(route.outer(4125),0,0))
	block(Vector3(5.4,-.059,0),Vector3(11,.11,8.16),Color("#69686a"))
	roadside_vehicle(Vector3(5.35,.015,-1.39),-1.37,LINE)
	for side in [-1,1]:
		block(Vector3(1.44,.027,side*3.66),Vector3(2.26,.055,.59),Color("#cf9d43"))
		block(Vector3(3.99,.56,side*3.68),Vector3(.28,1.12,.26),Color("#aa4832"))
	mount=route.frame(4195)
	block(Vector3(19,-.063,0),Vector3(36,.11,15),Color("#535252"))
	for k in 8:
		block(Vector3(4,.026,k*1.06-3.7),Vector3(2.71,.027,.48),LINE)
	for i in 4:
		roadside_vehicle(Vector3(21+5*i,0,-5),PI*.5,STEEL if i%2 else INK)
	for s in [3996,4030,4058]:
		arcade(s,-1,25,"공인중개사" if s==4058 else "창고",CHARCOAL,"",3,7.1)
	for d in range(4120,4280,24):
		mount=route.frame(d)
		tower(Vector3(-36,0,0),17,22,random.randf_range(8,19),Color("#b4ada5"))
		tree_detail(-26 if d<4175 or city.station_access(d) else -11,random.randf_range(5,9))
	for k in 4:
		arcade(4121+k*16,1,15.8,["한식","헤어 스튜디오","세탁","병점게임장"][k],[BRICK,CHARCOAL,INK,Color("#176589")][k],"치과" if k%2 else "학원",4+k%3,9.1 if k==0 else 6.4)
	station_shops()
	station_exchange()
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
	station_square(square)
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
	for k in range(-2,8):
		block(Vector3(k*3.04-1.52,-.005,-11.61),Vector3(.085,.04,6.64),LINE)
		block(Vector3(k*3.04,.096,-13.18),Vector3(1.62,.193,.25),YELLOW)

	station_platforms()

func station_platforms() -> void:
	# The railway roof sits low in the view from the ticket machine. Only
	# the skyline beyond the track should rise above the overhead wires.
	for k in range(-3,4):
		var p:=Vector3(k*29,0,-99-k%3*13)
		var h: float=[32,47,56,29,34,35,43][k+3]
		tower(p,21.5,24,h,Color("#b6b2a8") if k else Color("#9da8b2"))
		for x in [-8,-4,4,8]:
			block(p+Vector3(x,h*.5,12.08),Vector3(1.07,h,.91),TAUPE)
	block(Vector3(0,.42,-21),Vector3(91,.84,3.35),CONCRETE)
	block(Vector3(0,.89,-19.62),Vector3(91,.08,.37),RAIL)
	block(Vector3(0,3.38,-20.93),Vector3(92,.24,3.94),CHARCOAL)
	for x in range(-42,43,6):
		block(Vector3(x,2,-20.72),Vector3(.21,3.54,.21),STEEL)
		block(Vector3(x,2.27,-18.73),Vector3(.101,2.89,.11),STEEL)
		block(Vector3(x+2.9,2.31,-18.71),Vector3(5.7,2.08,.13),Color("#465f66"))
		block(Vector3(x+2.9,1.37,-18.58),Vector3(6.03,.15,.11),BLUE)
		block(Vector3(x+2.9,2.31,-18.59),Vector3(.11,2.08,.13),CONCRETE)
		if x%12==0:
			span(Vector3(x,6.78,-23),Vector3(x+1.42,7.92,-23),.096,.094,INK)
			block(Vector3(x,7.93,-25),Vector3(.21,.13,7.07),CHARCOAL)
			for z in [-24,-26]: block(Vector3(x,7.19,z),Vector3(.12,1.44,.12),STEEL)
	for z in [-24,-26]: block(Vector3(0,6.52,z),Vector3(103,.061,.068),INK)
	# Blue attendant's booth, glass on three sides and a reader under the hood.
	block(Vector3(-4.74,.27,10.68),Vector3(4.52,.45,7.48),TAUPE)
	block(Vector3(-4.6,1.46,10.53),Vector3(2.59,2.42,3.59),BLUE)
	block(Vector3(-4.6,2.12,10.53),Vector3(2.68,1.18,3.66),GLASS)
	block(Vector3(-4.6,2.78,10.53),Vector3(3.14,.29,4.03),Color("#d5d2be"))
	for x in [-5.94,-3.27]:
		for z in [8.74,10.53,12.32]:
			block(Vector3(x,2.11,z),Vector3(.107,1.26,.108),LINE)
	block(Vector3(-3.12,1.37,12.41),Vector3(.72,2.16,.61),BLUE)
	block(Vector3(-3.12,1.71,12.74),Vector3(.58,.93,.08),INK)
	block(Vector3(-3.12,1.83,12.8),Vector3(.34,.19,.055),BRICK)
	block(Vector3(-4.61,1.05,12.35),Vector3(2.09,.79,.086),LINE)
	text("주차 정산",Vector3(-4.61,1.07,12.43),.33,BLUE)
	for k in range(-2,8):
		# This row faces the driver. Layer the windscreen, paired lamps and
		# grille over the shared parked-car mesh without adding physics bodies.
		var x:=k*3.04
		span(Vector3(x,1.48,-10.68),Vector3(x,.94,-9.99),1.68,.086,Color("#344855"))
		block(Vector3(x,.61,-9.48),Vector3(1.12,.39,.12),INK)
		block(Vector3(x,.55,-9.39),Vector3(.47,.13,.07),LINE)
		for side in [-1,1]:
			block(Vector3(x+.71*side,.74,-9.43),Vector3(.36,.14,.07),LINE)
			block(Vector3(x+.97*side,1,-10.47),Vector3(.23,.125,.21),STEEL)
		if k%3==0:
			for side in [-1,1]: block(Vector3(x+.65*side,1.57,-11.58),Vector3(.07,.09,1.7),INK)
