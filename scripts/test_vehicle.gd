extends "res://scripts/traffic.gd"

const BLACK := Color("#1c2025")
const SILVER := Color("#b6bcc1")
const GLASS := Color("#212d35")
const STOP_LIGHT := Color("#981620")
var kind: StringName
var track: float
var release: float
var entry: float

func build_body(paint: Color) -> void:
	if DisplayServer.get_name()=="headless": return
	if kind in [&"canvas",&"flatbed",&"box"]:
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

func truck(paint: Color) -> void:
	var box:=kind==&"box"
	var cover:=kind==&"canvas"
	Art.box(self,Vector3(0,.43,0),Vector3(1.73,.26,4.22),BLACK)
	Art.box(self,Vector3(0,.99,-1.46),Vector3(1.86,1.11,1.42),paint)
	Art.box(self,Vector3(0,1.64,-1.41),Vector3(1.79,.69,1.27),GLASS)
	Art.box(self,Vector3(0,1.99,-1.41),Vector3(1.84,.084,1.35),paint)
	Art.box(self,Vector3(0,.93,.74),Vector3(1.94,.54,2.89),paint)
	Art.box(self,Vector3(0,1.185,.74),Vector3(1.88,.066,2.8),BLACK)
	Art.box(self,Vector3(0,.347,2.09),Vector3(1.91,.096,.19),SILVER)
	Art.box(self,Vector3(0,.56,2.16),Vector3(.52,.158,.054),Color("#d6be74"))
	if cover or box:
		var h:=1.24 if cover else 2.06
		var color:=BLACK if cover else Color("#dcdedc")
		Art.box(self,Vector3(0,1.16+h*.5,.735),Vector3(1.93,h,2.88),color)
		Art.box(self,Vector3(0,1.16+h*.5,2.183),Vector3(1.75,h-.19,.036),Color("#101518") if cover else paint)
		for j in 6:
			Art.box(self,Vector3(0,1.16+h,.286+j*.48-.72),Vector3(1.96,.073,.04),color.lightened(.12))
		for side in [-1,1]:
			Art.box(self,Vector3(side*.88,1.16+h*.5,2.21),Vector3(.049,h,.06),color.lightened(.21))
			if box: Art.box(self,Vector3(side*.19,1.16+h*.5,2.22),Vector3(.057,h,.066),SILVER)
	else:
		for j in 6: Art.box(self,Vector3(-.83+j*.33,1.53,-.66),Vector3(.05,.96,.06),SILVER)
		Art.box(self,Vector3(0,2,-.66),Vector3(1.78,.07,.06),SILVER)
	for j in 3: Art.box(self,Vector3(0,.81+.12*j,2.194),Vector3(1.82,.012,.018),SILVER)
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
