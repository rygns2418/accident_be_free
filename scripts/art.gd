extends RefCounted

static var materials: Dictionary = {}
static var emissive_materials: Dictionary = {}
static var box_mesh := BoxMesh.new()
static var typeface: Font = preload("res://fonts/Pretendard-Bold.woff2")

static func material(tint: Color) -> StandardMaterial3D:
	if not materials.has(tint):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint
		mat.roughness = 0.88
		materials[tint] = mat
	return materials[tint]

static func emissive(tint: Color, energy := 1.45) -> StandardMaterial3D:
	var key := "%s:%.2f" % [tint.to_html(true), energy]
	if not emissive_materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint
		mat.emission_enabled = true
		mat.emission = tint
		mat.emission_energy_multiplier = energy
		mat.roughness = 0.35
		emissive_materials[key] = mat
	return emissive_materials[key]

static func box(parent: Node3D, at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = box_mesh
	mesh.material_override = material(tint)
	mesh.position = at
	mesh.scale = size
	parent.add_child(mesh)
	return mesh

static func solid(parent: Node3D, at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	hit.shape = shape
	body.add_child(hit)
	parent.add_child(body)
	return body

static func sign_text(parent: Node3D, wording: String, at: Vector3, height: float, tint: Color, yaw := 0.0) -> Label3D:
	var label := Label3D.new()
	label.font = typeface
	label.text = wording
	label.font_size = 80
	label.pixel_size = height / 80.0
	label.outline_size = 0
	label.modulate = tint
	label.position = at
	label.rotation.y = yaw
	parent.add_child(label)
	return label

# A bevelled outline with a different width and length at each height.
static func shell(parent: Node3D, levels: Array, tint: Color) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	for level: Vector4 in levels:
		var x := level.x
		var y := level.y
		var z := level.z
		var offset := level.w
		var ring := PackedVector3Array()
		for corner in [Vector2(-x * 0.77, -z), Vector2(x * 0.77, -z), Vector2(x, -z * 0.82), Vector2(x, z * 0.82), Vector2(x * 0.77, z), Vector2(-x * 0.77, z), Vector2(-x, z * 0.82), Vector2(-x, -z * 0.82)]:
			ring.append(Vector3(corner.x, y, corner.y + offset))
		rings.append(ring)
	for j in range(1, rings.size()):
		for i in range(8):
			var n := (i + 1) % 8
			for v in [rings[j-1][i], rings[j-1][n], rings[j][n], rings[j-1][i], rings[j][n], rings[j][i]]:
				surface.add_vertex(v)
	var lid: PackedVector3Array = rings.back()
	for i in range(1, 7):
		for v in [lid[0], lid[i], lid[i+1]]:
			surface.add_vertex(v)
	surface.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.mesh = surface.commit()
	mesh.material_override = material(tint)
	parent.add_child(mesh)
	return mesh

static func wheel(parent: Node3D, at: Vector3, radius: float, width: float, tint: Color) -> void:
	var key := Vector2(radius,width)
	if not tire_meshes.has(key):
		var cyl := CylinderMesh.new()
		cyl.top_radius = radius
		cyl.bottom_radius = radius
		cyl.height = width
		cyl.rings = 0
		cyl.radial_segments = 20 if radius >= .3 else 12
		tire_meshes[key] = cyl
	var tire := MeshInstance3D.new()
	tire.mesh = tire_meshes[key]
	tire.position = at
	tire.rotation.z = PI / 2
	if radius<.3:
		tire.visibility_range_end=32.0
		tire.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tire.material_override = material(tint)
	parent.add_child(tire)

static var rounded_mesh: SphereMesh
static var cycle_tire: TorusMesh
static func oval(parent: Node3D, at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	if not rounded_mesh:
		rounded_mesh = SphereMesh.new()
		rounded_mesh.radius = .5
		rounded_mesh.height = 1
		rounded_mesh.radial_segments = 12
		rounded_mesh.rings = 6
	var model := MeshInstance3D.new()
	model.mesh = rounded_mesh
	model.position = at
	model.scale = size
	model.material_override = material(tint)
	parent.add_child(model)
	return model

static func bicycle_wheel(rig: Node3D, z: float) -> Node3D:
	if not cycle_tire:
		cycle_tire = TorusMesh.new()
		cycle_tire.inner_radius = .255
		cycle_tire.outer_radius = .30
		cycle_tire.rings = 24
		cycle_tire.ring_segments = 6
	var hub := Node3D.new()
	rig.add_child(hub)
	hub.position=Vector3(0,.30,z)
	var tire := MeshInstance3D.new()
	tire.mesh=cycle_tire
	tire.rotation.z=PI/2
	tire.material_override=material(Color("#182028"))
	hub.add_child(tire)
	wheel(hub,Vector3.ZERO,.038,.081,Color("#8a9494"))
	for j in 6:
		var spoke := box(hub,Vector3.ZERO,Vector3(.01,.009,.53),Color("#7a888f"))
		spoke.rotation.x=j*PI/6
		spoke.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spoke.visibility_range_end=26
	box(hub,Vector3(0,.22,0),Vector3(.034,.049,.031),Color("#f2a14a"))
	return hub

static var finishes := {}
static var tire_meshes := {}
static func finish(tint: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var id := Vector3i(tint.to_rgba32(),roundi(roughness*100),roundi(metallic*100))
	if not finishes.has(id):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint
		mat.roughness = roughness
		mat.metallic = metallic
		mat.clearcoat_enabled = true
		mat.clearcoat = .46
		mat.clearcoat_roughness = .22
		finishes[id] = mat
	return finishes[id]

# A taller five-door body keeps the parked car's occlusion and collision footprint.
static func utility_body(parent: Node3D, paint: Color, length: float) -> void:
	var z := length*.5
	var trim := Color("#1a2229")
	var enamel := finish(paint,.33,.29)
	var glass := finish(Color("#233343"),.19,.38)
	shell(parent,[Vector4(.893,.219,z-.09,0),Vector4(.95,.414,z,0),Vector4(.95,.526,z,0)],trim)
	shell(parent,[Vector4(.95,.46,z,0),Vector4(.96,.955,z,0),Vector4(.925,1.16,z-.135,.038)],paint).material_override=enamel
	shell(parent,[Vector4(.919,1.145,1.747,.242),Vector4(.89,1.351,1.627,.281),Vector4(.781,1.901,1.297,.495)],trim).material_override=glass
	shell(parent,[Vector4(.792,1.878,1.34,.491),Vector4(.743,1.967,1.218,.492)],paint).material_override=enamel
	box(parent,Vector3(0,.743,-z-.013),Vector3(.919,.329,.026),trim)
	for i in 4:
		box(parent,Vector3(0,.631+i*.071,-z-.029),Vector3(.844,.023,.02),Color("#75828b"))
	box(parent,Vector3(0,.762,z+.016),Vector3(.502,.143,.019),Color("#d6dfdb"))
	var plate := sign_text(parent,"31마 "+str(2581+int(paint.b*3871)),Vector3(0,.766,z+.029),.079,trim)
	plate.visibility_range_end=18
	for side: float in [-1.,1.]:
		box(parent,Vector3(side*.597,1.97,.46),Vector3(.057,.053,2.311),trim)
		box(parent,Vector3(side*.948,1.091,.128),Vector3(.023,.027,3.38),Color("#9facb2"))
		box(parent,Vector3(side*.965,1.265,-.937),Vector3(.186,.117,.19),paint).material_override=enamel
		for dz: float in [-.045,1.127]:
			var post:=box(parent,Vector3(side*.849,1.513,dz),Vector3(.045,.773,.117),trim)
			post.rotation.z=side*.184
			box(parent,Vector3(side*.96,.982,dz-.106),Vector3(.03,.036,.206),paint.lightened(.23))
		for wz: float in [-1.414,1.414]:
			wheel(parent,Vector3(side*1.01,.38,wz),.232,.036,Color("#8a9597"))
			wheel(parent,Vector3(side*1.036,.38,wz),.116,.018,trim)
	var contact:=MeshInstance3D.new()
	var patch:=PlaneMesh.new()
	patch.size=Vector2(2.88,length+.9)
	contact.mesh=patch
	contact.position.y=.048
	contact.material_override=ground_shadow()
	contact.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(contact)

static func car(parent: Node3D, paint: Color) -> Array[MeshInstance3D]:
	var black := Color("#171e25")
	var chrome := Color("#aebcc3")
	var body := finish(paint,.28,.32)
	var glass := finish(Color("#233441"),.13,.56)
	var variant := posmod(roundi(paint.r*64)+roundi(paint.b*47),3)
	var hatch := variant==1
	var roof := 1.52 if hatch else (1.40 if variant==2 else 1.46)
	var end := 1.57 if hatch else 1.33
	var crest := 1.32 if hatch else 1.07
	shell(parent,[Vector4(.81,.17,1.92,0),Vector4(.91,.31,2.05,0),Vector4(.91,.4,2.05,0)],black)
	shell(parent,[Vector4(.89,.29,2.01,0),Vector4(.933,.43,2.06,0),Vector4(.94,.69,2.056,0),Vector4(.926,.82,2.008,.012),Vector4(.88,.92,1.83,.056),Vector4(.858,.94,1.52,.08)],paint).material_override=body
	shell(parent,[Vector4(.865,.917,end,.124),Vector4(.818,1.09,end-.17,.165),Vector4(.704,roof-.044,crest-.31,.207)],black).material_override=glass
	shell(parent,[Vector4(.708,roof-.056,crest-.31,.21),Vector4(.673,roof-.013,crest-.34,.205),Vector4(.55,roof,crest-.47,.213)],paint).material_override=body
	box(parent,Vector3(0,.58,-2.053),Vector3(1.02,.236,.024),black)
	for y: float in [.505,.559,.613,.667]:
		box(parent,Vector3(0,y,-2.068),Vector3(.978,.014,.016),Color("#697983"))
	box(parent,Vector3(0,.349,-2.05),Vector3(1.29,.06,.036),black)
	box(parent,Vector3(0,.74,2.04),Vector3(1.37,.054,.025),Color("#481b21"))
	box(parent,Vector3(0,.859,1.99),Vector3(1.31,.031,.048),paint).material_override=body
	box(parent,Vector3(0,.557,2.064),Vector3(.62,.201,.012),black)
	box(parent,Vector3(0,.557,2.073),Vector3(.548,.14,.014),Color("#dfe5e4"))
	var plate := sign_text(parent, str(12+variant*7)+"가 "+str(1354+int(paint.g*5000)),Vector3(0,.554,2.083),.093,Color("#1a2027"))
	plate.visibility_range_end = 26
	box(parent,Vector3(0,.772,2.062),Vector3(.121,.056,.02),chrome)
	var lamps: Array[MeshInstance3D] = []
	lamps.append(box(parent,Vector3(0,roof-.075,crest-.074),Vector3(.42,.024,.058),Color("#721d23")))
	for j in 4:
		var frac := .16+j*.19
		var trim_z := lerpf(end-.005,crest-.103,frac)
		box(parent,Vector3(0,lerpf(1.09,roof-.044,frac),trim_z+.009),Vector3(1.06,.005,.008),Color("#354753"))
	var wheels: Array[Node3D] = []
	for side: float in [-1.0,1.0]:
		var led := box(parent,Vector3(side*.604,.752,-2.031),Vector3(.45,.107,.07),chrome)
		led.material_override = finish(Color("#b9cdd4"),.23,.51)
		box(parent,Vector3(side*.6,.771,-2.07),Vector3(.421,.028,.019),Color.WHITE).material_override=emissive(Color("#eaf5ff"),.65)
		box(parent,Vector3(side*.617,.724,2.041),Vector3(.438,.142,.055),Color("#481019"))
		lamps.append(box(parent,Vector3(side*.614,.748,2.074),Vector3(.408,.057,.018),Color("#951f21")))
		lamps.append(box(parent,Vector3(side*.762,.703,2.065),Vector3(.124,.039,.028),Color("#86191c")))
		box(parent,Vector3(side*.689,.327,2.044),Vector3(.173,.038,.028),Color("#9d2728"))
		box(parent,Vector3(side*.934,.33,0),Vector3(.04,.066,1.86),black)
		box(parent,Vector3(side*.929,.822,0),Vector3(.022,.022,3.15),paint.lightened(.12))
		box(parent,Vector3(side*.865,.93,.09),Vector3(.022,.023,2.18),chrome)
		var rear_post := box(parent,Vector3(side*.657,(roof+.92)*.5,(end+.12+crest-.092)*.5),Vector3(.086,.063,.81 if not hatch else .71),paint)
		rear_post.rotation.x=.652 if not hatch else .812
		rear_post.rotation.y=side*.203
		rear_post.material_override=body
		var post := box(parent,Vector3(side*.789,(roof+.91)*.5,.196),Vector3(.042,roof-.93,.082),black)
		post.rotation.z = side*.29
		for z: float in [-.05,.93]:
			box(parent,Vector3(side*.94,.77,z),Vector3(.026,.034,.184),chrome)
			box(parent,Vector3(side*.941,.61,z+.132),Vector3(.012,.42,.013),paint.darkened(.46))
		box(parent,Vector3(side*.969,1.02,-.71),Vector3(.216,.111,.178),paint).material_override=body
		box(parent,Vector3(side*.969,1.02,-.608),Vector3(.19,.089,.023),chrome).material_override=glass
		for z: float in [-1.26,1.25]:
			var hub := Node3D.new()
			parent.add_child(hub)
			hub.position = Vector3(side*.888,.34,z)
			wheel(hub,Vector3.ZERO,.34,.184,Color("#151a1e"))
			wheel(hub,Vector3(side*.095,0,0),.233,.014,Color("#636e72"))
			wheel(hub,Vector3(side*.105,0,0),.19,.014,Color("#19212a"))
			for j in 5:
				var spoke := box(hub,Vector3(side*.117,0,0),Vector3(.019,.037,.422),chrome)
				spoke.rotation.x = j*PI/5
				spoke.visibility_range_end = 22.0
				spoke.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			wheel(hub,Vector3(side*.128,0,0),.062,.017,black)
			wheels.append(hub)
	parent.set_meta("wheel_set",wheels)
	var shadow := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.68,5.04)
	shadow.mesh = plane
	shadow.position.y = .048
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.material_override = ground_shadow()
	parent.add_child(shadow)
	return lamps

static var shadow_material: ShaderMaterial
static func ground_shadow() -> ShaderMaterial:
	if not shadow_material:
		shadow_material = ShaderMaterial.new()
		shadow_material.shader=preload("res://shaders/contact.gdshader")
	return shadow_material

static func animate_wheels(body: Node3D, distance: float, angle:=0.0) -> void:
	if not body.has_meta("wheel_set"): return
	var wheels: Array = body.get_meta("wheel_set")
	for i in wheels.size():
		wheels[i].rotation = Vector3(-distance/.34,-angle if i%2==0 else 0.0,0.0)
