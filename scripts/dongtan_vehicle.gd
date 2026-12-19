extends "res://scripts/traffic.gd"

const BLACK := Color("#1c2025")
const SILVER := Color("#b6bcc1")
const GLASS := Color("#212d35")
const STOP_LIGHT := Color("#981620")
const DOOR_ANGLE:=.68
const DOOR_SIZE:=Vector3(.074,2.34,.91)
var kind: StringName
var track: float
var entry: float
# Fixed for the actor's lifetime, including replay and practice restores.
var right_at:=INF
var queued_start:=false
var indicators: Array[MeshInstance3D]=[]

func setup(at: Vector3,heading: Vector3,pace: float,paint: Color,lane_id: StringName) -> void:
	super.setup(at,heading,pace,paint,lane_id)
	if kind==&"shuttle":
		var hit: CollisionShape3D=get_child(0)
		hit.shape.size=Vector3(2.08,2.36,7.2)
		hit.position.y=1.39
	elif lane==&"delivery":
		var hit: CollisionShape3D=get_child(0)
		hit.shape.size=Vector3(1.96,3.04,4.46)
		hit.position.y=1.64
		var door:=CollisionShape3D.new()
		var panel:=BoxShape3D.new()
		panel.size=DOOR_SIZE
		door.shape=panel
		door.transform=delivery_door()
		add_child(door)

func build_body(paint: Color) -> void:
	if DisplayServer.get_name()=="headless": return
	if kind==&"shuttle":
		academy_bus(paint)
		return
	build_vehicle(paint)
	if lane==&"parked" and track>0:
		work_gear(paint)
	if lane==&"opposite" or lane==&"delivery": return
	if lane==&"district":
		lamps.append(Art.box(self,Vector3(0,.748,2.08),Vector3(.85,.03,.011),STOP_LIGHT))
	for side in [-1,1]:
		var p:=Vector3(.62*side,.708,2.09)
		if kind==&"flatbed": p=Vector3(side*.554,.58,2.22)
		var led:=Art.box(self,p,Vector3(.17 if kind==&"flatbed" else .24,.08 if kind!=&"sedan" else .032,.03),Color("#b05113"))
		led.visible=false
		led.material_override=Art.emissive(Color("#ff9e0b"),2.3)
		indicators.append(led)

func signal_lamps(turn: int,lit: bool) -> void:
	if indicators.is_empty(): return
	indicators[0].visible=lit and turn in [-1,2]
	indicators[1].visible=lit and turn in [1,2]

func work_gear(paint: Color) -> void:
	# Coiled hose and a folding warning triangle on the two utility trucks.
	if paint.b>paint.r:
		var coil:=TorusMesh.new()
		coil.outer_radius=.47
		coil.inner_radius=.31
		coil.rings=20
		coil.ring_segments=6
		for side in [-1,1]:
			for z in [.15,.32,.49]:
				var reel:=MeshInstance3D.new()
				reel.mesh=coil
				reel.material_override=Art.material(Color("#807361"))
				reel.position=Vector3(.46*side,1.69,z)
				reel.rotation.x=PI*.5
				reel.visibility_range_end=90
				add_child(reel)
	else:
		Art.box(self,Vector3(0,1.39,.1),Vector3(1.71,.35,1.24),Color("#787d78"))
	for k in 3:
		var angle:=TAU*k/3.0
		var p:=Vector3(0,1.51,1.95)+Vector3.DOWN.rotated(Vector3.BACK,angle)*.235
		Art.box(self,p,Vector3(.86,.092,.067),Color("#ff5922")).rotation.z=angle

func academy_bus(paint: Color) -> void:
	# Parked by the school fence. A continuous window band, tall rear door
	# and long wheelbase distinguish the minibus from the light trucks.
	Art.shell(self,[Vector4(.96,.24,3.51,0),Vector4(1.04,.42,3.6,0),
		Vector4(1.04,1.45,3.6,0),Vector4(1.01,2.48,3.46,.11),
		Vector4(.91,2.65,3.37,.12)],paint)
	Art.box(self,Vector3(0,1.95,3.592),Vector3(1.53,.81,.056),GLASS)
	var glass:=Art.box(self,Vector3(0,1.86,-3.493),Vector3(1.54,1.16,.063),GLASS)
	glass.rotation.x=-.21
	Art.box(self,Vector3(0,.44,3.62),Vector3(1.59,.096,.08),BLACK)
	Art.box(self,Vector3(0,.7,3.61),Vector3(.53,.155,.048),Color("#ede6ba"))
	Art.box(self,Vector3(0,1.24,3.61),Vector3(1.14,.32,.035),BLACK)
	Art.sign_text(self,"어린이 보호",Vector3(0,1.24,3.64),.17,Color("#ffda46")).visibility_range_end=44
	for side in [-1,1]:
		Art.box(self,Vector3(1.022*side,1.94,.06),Vector3(.042,.88,5.7),GLASS)
		for z in [-1.86,-.92,.02,.96,1.9]:
			Art.box(self,Vector3(1.048*side,1.94,z),Vector3(.021,.89,.072),BLACK)
		Art.box(self,Vector3(1.046*side,1.37,1.49),Vector3(.016,.14,2.64),Color("#65964b"))
		Art.box(self,Vector3(1.046*side,1.13,1.97),Vector3(.016,.15,1.7),Color("#a5ba4b"))
		Art.box(self,Vector3(side*.704,.93,3.617),Vector3(.129,.51,.051),STOP_LIGHT)
		Art.oval(self,Vector3(side*.62,2.49,3.56),Vector3(.15,.15,.12),Color("#b73520"))
		Art.box(self,Vector3(side*1.12,1.7,-3.07),Vector3(.186,.31,.11),BLACK)
		for z in [-2.14,2.04]:
			Art.wheel(self,Vector3(side*.966,.421,z),.42,.24,BLACK)
			Art.wheel(self,Vector3(side*1.09,.421,z),.242,.026,SILVER)
			Art.wheel(self,Vector3(side*1.11,.421,z),.109,.026,BLACK)
	var shadow:=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=Vector2(3,8.33)
	shadow.mesh=plane
	shadow.position.y=.05
	shadow.material_override=Art.ground_shadow()
	shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)

func build_vehicle(paint: Color) -> void:
	if kind in [&"flatbed",&"box"]:
		truck(paint)
	else:
		super.build_body(paint)
		if kind==&"suv":
			Art.box(self,Vector3(0,1.22,.57),Vector3(1.57,.67,2.25),GLASS)
			Art.box(self,Vector3(0,1.581,.54),Vector3(1.59,.093,2.51),paint)
			Art.box(self,Vector3(0,1.5,1.81),Vector3(1.61,.08,.24),BLACK)
			Art.box(self,Vector3(0,.93,1.82),Vector3(1.67,.22,.36),paint)
			Art.box(self,Vector3(0,1.29,1.72),Vector3(1.44,.41,.06),Color("#1c242a"))
			Art.box(self,Vector3(0,1.04,1.98),Vector3(1.57,.052,.063),STOP_LIGHT)
			for side in [-1,1]:
				Art.box(self,Vector3(side*.764,1.26,1.55),Vector3(.108,.61,.39),paint)
				Art.box(self,Vector3(side*.717,1.64,.26),Vector3(.054,.049,2.06),SILVER)
				lamps.append(Art.box(self,Vector3(side*.814,.78,2.055),Vector3(.081,.33,.052),STOP_LIGHT))
			lamps[0].position=Vector3(0,1.48,1.94)
			lamps[0].scale=Vector3(.62,.051,.052)
		elif kind==&"taxi":
			Art.box(self,Vector3(0,1.58,0),Vector3(.48,.17,.17),Color("#e4af42"))
	# Tiny trim and spokes are only visible nearby, particularly in the mirrors.
	for part: MeshInstance3D in find_children("*","MeshInstance3D",true,false):
		if part.mesh==Art.box_mesh and part.scale.length()<1.2 and not part in lamps:
			if part.visibility_range_end==0: part.visibility_range_end=43

func delivery_door() -> Transform3D:
	# Swing only the pavement-side door. Physics uses this same hinge.
	var hinge:=Transform3D(Basis(Vector3.UP,DOOR_ANGLE),Vector3(.92,1.94,2.19))
	return hinge.translated_local(Vector3(0,0,DOOR_SIZE.z*.5))

func delivery_box(paint: Color) -> void:
	var white:=Color("#e6e5de")
	var red:=Color("#dc382a")
	Art.box(self,Vector3(0,2.29,-.71),Vector3(1.84,1.63,.12),paint)
	Art.box(self,Vector3(0,1.94,-.67),Vector3(1.93,2.4,.062),Color("#333737"))
	Art.box(self,Vector3(0,3.14,.74),Vector3(1.96,.083,2.91),white)
	Art.box(self,Vector3(0,.74,.74),Vector3(1.93,.09,2.91),SILVER)
	# The left door is latched. A narrow view into the open half reveals
	# the floor and cartons instead of a painted rectangle.
	Art.box(self,Vector3(-.46,1.94,2.18),Vector3(.91,2.34,.074),white)
	Art.box(self,Vector3(-.51,3.01,2.22),Vector3(.8,.19,.019),red)
	Art.box(self,Vector3(-.16,1.94,2.23),Vector3(.043,2.33,.04),SILVER)
	Art.box(self,Vector3(-.27,1.18,2.26),Vector3(.29,.043,.041),BLACK)
	var door:=Art.box(self,Vector3.ZERO,DOOR_SIZE,white)
	door.transform=delivery_door().scaled_local(DOOR_SIZE)
	var lining:=Vector3(.011,2.19,.8)
	var panel:=Art.box(self,Vector3.ZERO,lining,Color("#6a6b65"))
	panel.transform=delivery_door().translated_local(Vector3(-.04,0,0)).scaled_local(lining)
	for k in 2:
		Art.box(self,Vector3(.29,.99+.405*k,1.14),Vector3(.53,.402,.68),Color("#b68c5e"))
		Art.box(self,Vector3(.29,.99+.405*k,1.484),Vector3(.088,.4,.02),Color("#ebd4ad"))
	for side in [-1,1]:
		Art.box(self,Vector3(.937*side,1.94,.74),Vector3(.06,2.34,2.9),white)
		Art.box(self,Vector3(.956*side,1.94,2.17),Vector3(.042,2.39,.062),SILVER)
		# Diagonal blue, red and gold bands along the cargo box.
		for k in 3:
			var p:=Vector3(.974*side,1.72+.127*k,.59)
			var stripe:=Art.box(self,p,Vector3(.013,.11,2.91),[Color("#efaa1c"),red,paint][k])
			stripe.rotation.x=-.655
		Art.box(self,Vector3(.974*side,2.61,-.22),Vector3(.013,.91,.89),paint)

func truck(paint: Color) -> void:
	var box:=kind==&"box"
	Art.box(self,Vector3(0,.43,0),Vector3(1.73,.26,4.22),BLACK)
	Art.box(self,Vector3(0,.99,-1.46),Vector3(1.86,1.11,1.42),paint)
	Art.box(self,Vector3(0,1.64,-1.41),Vector3(1.79,.69,1.27),GLASS)
	Art.box(self,Vector3(0,1.99,-1.41),Vector3(1.84,.084,1.35),paint)
	if lane==&"delivery":
		delivery_box(paint)
	else:
		Art.box(self,Vector3(0,.93,.74),Vector3(1.94,.54,2.89),paint)
		Art.box(self,Vector3(0,1.185,.74),Vector3(1.88,.066,2.8),BLACK)
		for j in 3: Art.box(self,Vector3(0,.81+.12*j,2.194),Vector3(1.82,.012,.018),SILVER)
	Art.box(self,Vector3(0,.347,2.09),Vector3(1.91,.096,.19),SILVER)
	Art.box(self,Vector3(0,.56,2.16),Vector3(.52,.158,.054),Color("#d6be74"))
	if box and lane!=&"delivery":
		var h:=2.06
		var color:=Color("#dcdedc")
		Art.box(self,Vector3(0,1.16+h*.5,.735),Vector3(1.93,h,2.88),color)
		Art.box(self,Vector3(0,1.16+h*.5,2.183),Vector3(1.75,h-.19,.036),paint)
		for j in 6:
			Art.box(self,Vector3(0,1.16+h,.286+j*.48-.72),Vector3(1.96,.073,.04),color.lightened(.12))
		for side in [-1,1]:
			Art.box(self,Vector3(side*.88,1.16+h*.5,2.21),Vector3(.049,h,.06),color.lightened(.21))
			Art.box(self,Vector3(side*.19,1.16+h*.5,2.22),Vector3(.057,h,.066),SILVER)
	elif not box:
		for j in 6: Art.box(self,Vector3(-.83+j*.33,1.53,-.66),Vector3(.05,.96,.06),SILVER)
		Art.box(self,Vector3(0,2,-.66),Vector3(1.78,.07,.06),SILVER)
	var wheels: Array[Node3D]=[]
	for side in [-1,1]:
		Art.box(self,Vector3(side*.85,1.55,-2.04),Vector3(.084,.89,.096),paint)
		Art.box(self,Vector3(side*.98,1.59,-1.83),Vector3(.18,.26,.135),BLACK)
		Art.box(self,Vector3(side*.72,.795,-2.19),Vector3(.3,.24,.04),Color("#fff4d4"))
		Art.box(self,Vector3(side*.68,.55,2.154),Vector3(.5,.232,.07),BLACK)
		lamps.append(Art.oval(self,Vector3(side*.761,.58,2.19),Vector3(.17,.17,.05),STOP_LIGHT))
		Art.oval(self,Vector3(side*.554,.58,2.19),Vector3(.16,.16,.05),Color("#c77820"))
		for z in [-1.33,1.37]:
			var hub:=Node3D.new()
			add_child(hub)
			hub.position=Vector3(side*.86,.34,z)
			Art.wheel(hub,Vector3.ZERO,.34,.19,BLACK)
			Art.wheel(hub,Vector3(side*.1,0,0),.19,.02,SILVER)
			wheels.append(hub)
	set_meta("wheel_set",wheels)
	var shadow:=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=Vector2(2.78,5.18)
	shadow.mesh=plane
	shadow.position.y=.049
	shadow.material_override=Art.ground_shadow()
	shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)
