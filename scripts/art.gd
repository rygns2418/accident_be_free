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
static func shell(parent: Node3D, levels: Array, tint: Color) -> void:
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

static func wheel(parent: Node3D, at: Vector3, radius: float, width: float, tint: Color) -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = width
	cyl.radial_segments = 12
	var tire := MeshInstance3D.new()
	tire.mesh = cyl
	tire.position = at
	tire.rotation.z = PI / 2
	tire.material_override = material(tint)
	parent.add_child(tire)

static func car(parent: Node3D, paint: Color) -> Array[MeshInstance3D]:
	shell(parent, [Vector4(0.85, 0.31, 1.94, 0), Vector4(0.95, 0.66, 2.07, 0), Vector4(0.91, 0.93, 1.98, 0)], paint)
	shell(parent, [Vector4(0.85, 0.92, 1.27, 0.15), Vector4(0.70, 1.48, 0.76, 0.23)], Color("#304959"))
	shell(parent, [Vector4(0.71, 1.47, 0.78, 0.23), Vector4(0.70, 1.52, 0.75, 0.23)], paint)
	box(parent, Vector3(0, 0.56, -2.04), Vector3(0.81, 0.15, 0.09), Color("#283437"))
	box(parent, Vector3(0, 0.54, 2.055), Vector3(0.46, 0.13, 0.045), Color("#eee8d5"))
	var lamps: Array[MeshInstance3D] = []
	for side: float in [-1.0, 1.0]:
		box(parent, Vector3(side * 0.60, 0.77, -2.02), Vector3(0.43, 0.13, 0.09), Color("#ffefbb"))
		lamps.append(box(parent, Vector3(side * 0.61, 0.76, 2.03), Vector3(0.41, 0.13, 0.08), Color("#8c3034")))
		box(parent, Vector3(side * 0.96, 1.05, -0.65), Vector3(0.22, 0.14, 0.28), paint)
		box(parent, Vector3(side * 0.81, 1.17, 0.26), Vector3(0.08, 0.48, 0.09), Color("#3b4142"))
		for z: float in [-1.26, 1.25]:
			wheel(parent, Vector3(side * 0.88, 0.36, z), 0.35, 0.19, Color("#242e35"))
			wheel(parent, Vector3(side * 0.987, 0.36, z), 0.19, 0.024, Color("#a7b1b1"))
	return lamps
