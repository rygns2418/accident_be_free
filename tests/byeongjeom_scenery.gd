extends SceneTree

const Route=preload("res://scripts/dongtan_route.gd")
const Drive=preload("res://scripts/dongtan.gd")
const District=preload("res://scripts/byeongjeom_streets.gd")
class Survey extends District:
	var visitor: Callable
	func flush() -> void:
		for cell in groups:
			for datum in groups[cell]:
				visitor.call(datum[0],"batch")
# Sweep the intended travel lane at 50 cm intervals. Collect the transforms
# before MultiMesh upload because headless rendering has no GPU buffers.
const R:=1.02
var route:=Route.new()
var hits:={}
var test_points:={}
func scan(tr: Transform3D,kind: String) -> void:
	var half:=tr.basis.get_scale()*.5
	var p:=tr.origin
	if absf(tr.basis.z.normalized().y)>.67:
		tr.basis=Basis(tr.basis.x,tr.basis.z,-tr.basis.y)
		half=tr.basis.get_scale().abs()*.5
	if p.y-half.y>7 or p.y+half.y<.26: return
	var size:=maxf(half.x,half.z)
	var key:=Vector2i(floori(p.x/10),floori(p.z/10))
	var r:=ceili((size+2)/10)
	for i in range(-r,r+1):
		for j in range(-r,r+1):
			var k:=key+Vector2i(i,j)
			if not test_points.has(k): continue
			for data in test_points[k]:
				var delta: Vector3=data[0]-p
				if absf(delta.y)>half.y+.58: continue
				if absf(delta.x)>size+R or absf(delta.z)>size+R: continue
				if absf(delta.dot(tr.basis.x.normalized()))>half.x+R: continue
				if absf(delta.dot(tr.basis.z.normalized()))>half.z+R: continue
				hits.get_or_add(kind+str(half.snapped(Vector3.ONE*.005)),[]).append(roundi(data[1]))
				return

func _initialize() -> void:
	for i in range(0,int(route.length*2)):
		var p:=route.at(i*.5)+Vector3.UP*.91
		test_points.get_or_add(Vector2i(floori(p.x/10),floori(p.z/10)),[]).append([p,i*.5])
	var g:=Drive.new()
	root.add_child(g)
	var scene:=Survey.new()
	scene.visitor=scan
	scene.build(g,route)
	for part in g.find_children("*","MeshInstance3D",true,false):
		if not part.get_parent() is Drive: continue
		scan(part.transform,"building")
	for j in route.lights:
		scan(g.signal_mount(j).translated_local(Vector3(2.84,2.91,0)).scaled_local(Vector3(.18,5.82,.18)),"pole")
	for key in hits:
		print(key,": ",hits[key].slice(0,10))
	if hits.is_empty(): print("PASS gate, branches, crossing signals and station have a clear driving corridor")
	else: push_error("Scenery intersects the route")
	quit(int(not hits.is_empty()))
