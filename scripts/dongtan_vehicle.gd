extends "res://scripts/test_vehicle.gd"

# Station-course details are separate so that the black-box test drive keeps
# its original vehicle models, dimensions and replay state.
var indicators: Array[MeshInstance3D]=[]

func build_body(paint: Color) -> void:
	if DisplayServer.get_name()=="headless": return
	if kind==&"shuttle":
		academy_van(paint)
	else:
		super.build_body(paint)
	if lane==&"parked" and track>0:
		work_gear(paint)
	if lane not in [&"local",&"parked",&"exit"]: return
	if lane==&"local" and kind==&"sedan":
		lamps.append(Art.box(self,Vector3(0,.748,2.08),Vector3(.85,.03,.011),STOP_LIGHT))
	for side in [-1,1]:
		var p:=Vector3(.62*side,.708,2.09)
		if kind==&"flatbed": p=Vector3(side*.554,.58,2.22)
		if kind==&"shuttle": p=Vector3(side*.73,.89,2.225)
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

func academy_van(paint: Color) -> void:
	truck(paint)
	Art.box(self,Vector3(0,1.49,.70),Vector3(1.94,1.02,2.94),paint)
	Art.box(self,Vector3(0,1.66,.72),Vector3(1.97,.68,2.96),GLASS)
	Art.box(self,Vector3(0,2.037,-.01),Vector3(1.95,.15,4.34),paint)
	for side in [-1,1]:
		for z in [-.68,.25,1.19,2.14]:
			Art.box(self,Vector3(.97*side,1.67,z),Vector3(.062,.72,.095),paint)
		Art.oval(self,Vector3(.81*side,2.15,1.91),Vector3(.18,.17,.21),Color("#e25b22"))
		lamps.append(Art.box(self,Vector3(side*.76,1.04,2.214),Vector3(.23,.13,.039),STOP_LIGHT))
	Art.box(self,Vector3(0,1.09,2.22),Vector3(1.22,.35,.035),BLACK)
	Art.sign_text(self,"어린이 보호",Vector3(0,1.09,2.25),.18,Color("#ffda46")).visibility_range_end=43
