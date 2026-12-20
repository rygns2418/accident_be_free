extends "res://scripts/dongtan_vehicle.gd"

const HALF:=5.08

func build_body(paint: Color) -> void:
	if kind==&"shuttle":
		super.build_body(paint)
		if DisplayServer.get_name()!="headless": rear_lights(.704,3.651,.95)
		return
	var hit: CollisionShape3D=get_child(0)
	hit.shape.size=Vector3(2.44,2.87,HALF*2)
	hit.position.y=1.58
	if DisplayServer.get_name()=="headless": return
	var blue:=Color("#145086")
	var gold:=Color("#e7af23")
	Art.shell(self,[Vector4(1.12,.25,4.98,0),Vector4(1.22,.41,HALF,0),
		Vector4(1.22,1.55,HALF,0),Vector4(1.2,2.89,5.01,0),
		Vector4(1.13,3.04,4.94,.02)],paint)
	Art.box(self,Vector3(0,1.09,HALF),Vector3(2.33,.86,.06),blue)
	Art.box(self,Vector3(0,2.04,HALF),Vector3(2.33,1.14,.07),GLASS)
	Art.box(self,Vector3(0,1.97,-HALF),Vector3(2.31,1.54,.07),GLASS)
	Art.box(self,Vector3(0,2.61,-5.12),Vector3(1.68,.32,.02),BLACK)
	var incoming:=lane==&"opposite"
	var display:=Color("#67f1bb") if incoming else gold
	Art.sign_text(self,"시내버스" if incoming or lane==&"bus_lane" else "병점역",Vector3(0,2.6,-5.14),.23,display).rotation.y=PI
	if incoming:
		Art.box(self,Vector3(.92,2.6,-5.14),Vector3(.37,.18,.04),Color("#de4124"))
		Art.box(self,Vector3(0,.89,-5.08),Vector3(2.37,.37,.08),blue)
		Art.box(self,Vector3(0,.54,-5.13),Vector3(.54,.157,.05),gold)
		for side in [-1,1]:
			Art.box(self,Vector3(side*.91,.81,-5.13),Vector3(.43,.18,.083),SILVER)
	Art.box(self,Vector3(0,.49,HALF),Vector3(2.39,.37,.11),gold)
	Art.box(self,Vector3(0,.52,5.15),Vector3(.55,.15,.034),BLACK)
	Art.box(self,Vector3(0,3.09,.4),Vector3(1.67,.19,3.2),SILVER)
	rear_lights(1.067,5.14,.97)
	for side in [-1,1]:
		Art.box(self,Vector3(side*1.213,2.04,.04),Vector3(.036,1.16,9.95),GLASS)
		for z in range(-4,5):
			Art.box(self,Vector3(side*1.24,2.04,z),Vector3(.026,1.17,.061),BLACK)
		Art.box(self,Vector3(side*1.222,1.23,0),Vector3(.03,.41,10.08),blue)
		Art.box(self,Vector3(side*1.222,.51,0),Vector3(.03,.26,10.08),gold)
		Art.box(self,Vector3(side*1.32,2.06,-4.87),Vector3(.21,.39,.12),BLACK)
		for z in [-3.14,2.87]:
			Art.wheel(self,Vector3(side*1.154,.5,z),.5,.23,BLACK)
			Art.wheel(self,Vector3(side*1.272,.5,z),.295,.037,SILVER)

func rear_lights(x: float,z: float,y: float) -> void:
	for side in [-1,1]:
		lamps.append(Art.box(self,Vector3(side*x,y,z),Vector3(.16,.35,.038),STOP_LIGHT))
		var led:=Art.box(self,Vector3(side*x,y+.28,z),Vector3(.16,.108,.038),Color("#b05113"))
		led.material_override=Art.emissive(Color("#ff9e0b"),2.3)
		led.hide()
		indicators.append(led)
