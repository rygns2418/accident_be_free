extends SceneTree

const Route=preload("res://scripts/dongtan_route.gd")
const Drive=preload("res://scripts/dongtan.gd")
const District=preload("res://scripts/byeongjeom_streets.gd")
class Survey extends District:
	var visitor: Callable
	var stripes: Array[Transform3D]=[]
	var bars: Array[Transform3D]=[]
	var road_marks: Array[Transform3D]=[]
	var defects: Array[String]=[]
	var laying_walk:=false

	func zebra(w: City.Walk) -> void:
		laying_walk=true
		super.zebra(w)
		laying_walk=false

	func block(p: Vector3,size: Vector3,tint: Color,yaw:=0.0,rounded:=false) -> void:
		super.block(p,size,tint,yaw,rounded)
		if size.y>.04 or rounded or (tint!=LINE and tint!=YELLOW and tint!=Color("#f6be4d")): return
		var tr:=mount*Transform3D(Basis(Vector3.UP,yaw).scaled_local(size),p)
		if size.x>2 and is_equal_approx(size.z,.42): bars.append(tr)
		elif laying_walk: stripes.append(tr)
		elif minf(size.x,size.z)<.4: road_marks.append(tr)

	func quad(surface: SurfaceTool,s: float,e: float,x1: float,x2: float,x3: float,x4: float,y: float,tint: Color) -> void:
		super.quad(surface,s,e,x1,x2,x3,x4,y,tint)
		if y<.012 or y>.04: return
		var mid:=(s+e)*.5
		if city.split_at(mid)>0 and minf(x1,x3)>=city.outer(mid)-.17: return
		if not city.paint_clear(mid,maxf(0,(e-s)*.5-.001)):
			defects.append("Longitudinal paint crosses reserved area at %.2f m"%s)

	# Check the *generated* footprints in each pedestrian crossing's frame.
	# The ordinary clearance sweep intentionally ignores objects at road level.
	func inspect_paint() -> void:
		for w in city.walks+city.side_walks:
			var walk: City.Walk=w
			var inv:=walk.axis.affine_inverse()
			var count:=0
			for stripe in stripes:
				var tr:=inv*stripe
				if absf(tr.origin.z)>2.0 or absf(tr.origin.x)>40: continue
				count+=1
				if absf(tr.basis.z.x)>.02 or tr.origin.x<walk.left or tr.origin.x>walk.right:
					defects.append("Skewed or misplaced zebra at %.1f m"%walk.center)
			var width:=walk.right-walk.left
			if count==0 or width/count<.85 or width/count>1.09:
				defects.append("Incomplete crosswalk at %.1f m"%walk.center)
			if walk.stop>=0:
				if walk.center-walk.depth*.5-walk.stop-.21<2:
					defects.append("Stop bar too close at %.1f m"%walk.center)
				var found:=false
				for bar in bars:
					var local:=inv*bar
					if absf(local.origin.z-(walk.center-walk.stop))<.12 and absf(local.origin.x)<18:
						found=true
				if not found: defects.append("Missing stop bar at %.1f m"%walk.center)
			for stroke in road_marks:
				if stroke.origin.distance_squared_to(walk.axis.origin)>40*40: continue
				var local:=inv*stroke
				var dx:=(absf(local.basis.z.x)+absf(local.basis.x.x))*.5
				var dz:=(absf(local.basis.z.z)+absf(local.basis.x.z))*.5
				var low: float=-walk.depth*.5 if walk.stop<0 else walk.stop-walk.center-.21
				if local.origin.z+dz< -walk.depth*.5 or local.origin.z-dz> -low: continue
				if local.origin.x+dx<=walk.left or local.origin.x-dx>=walk.right: continue
				defects.append("Paint inside crossing at %.1f m, offset %s, size %s"%[walk.center,local.origin,local.basis.get_scale()])
		for index in [0,1,2,3,6]:
			var j:=route.marks[index]
			var boundary:=false
			for stroke in road_marks:
				if stroke.origin.distance_squared_to(route.at(j))>18*18: continue
				var s:=route.curve.get_closest_offset(stroke.origin)
				if absf(s-j)>12.8: continue
				var x:=(stroke.origin-route.at(s)).dot(route.right(s))
				if absf(stroke.basis.z.normalized().dot(route.forward(s)))<.86: continue
				if absf(x)<.77: defects.append("Centre-path paint in turn at %.1f m"%s)
				if absf(s-j)<3.5 and absf(x+1.8)<.17: boundary=true
			if index in [2,3] and not boundary:
				defects.append("Missing outside lane boundary at %.1f m"%j)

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
				hits.get_or_add(kind+str(half.snapped(Vector3.ONE*.005)),[]).append("%.1fm x=%.1f"%[data[1],data[2]])
				return

func sample_lane(s: float,x: float) -> void:
	var p:=route.spot(s,x,.91)
	test_points.get_or_add(Vector2i(floori(p.x/10),floori(p.z/10)),[]).append([p,s,x])

func _initialize() -> void:
	for i in range(0,int(route.length*2)):
		var s:=i*.5
		sample_lane(s,0)
		var bus:=route.bus_lane(s) or (s>1021 and s<1136)
		var left:=route.median(s)+(3.6 if bus else 0.0)
		for lane in [-3,-2,-1,1]:
			var x: float=lane*Route.LANE
			if x-left<1.56 or route.outer(s)-x<1.56: continue
			# The far right lane is intentionally occupied at the works
			# and the sheltered stop. Sweep both shoulders beyond them.
			if lane==1 and (absf(s-323)<13 or absf(s-518)<13 or absf(s-2602)<8): continue
			if lane<0 and s>=route.marks[5]-13 and s<=route.marks[5]+28: continue
			sample_lane(s,x)
		var split:=route.split_at(s)
		if split>0:
			sample_lane(s,route.exit_offset(s,split))
	var g:=Drive.new()
	root.add_child(g)
	var scene:=Survey.new()
	scene.visitor=scan
	scene.build(g,route)
	scene.inspect_paint()
	if scene.defects.is_empty(): print("PASS crossing footprints, stop line spacing and turn guides")
	else:
		for defect in scene.defects.slice(0,16): push_error(defect)
	for part in g.find_children("*","MeshInstance3D",true,false):
		if not part.get_parent() is Drive: continue
		scan(part.transform,"building")
	for j in route.lights:
		scan(g.signal_mount(j).translated_local(Vector3(2.84,2.91,0)).scaled_local(Vector3(.18,5.82,.18)),"pole")
	for key in hits:
		print(key,": ",hits[key].slice(0,10))
	if hits.is_empty(): print("PASS through and adjacent lanes, exit branches, gate and station have clear vehicle corridors")
	else: push_error("Scenery intersects the route")
	quit(int(not hits.is_empty() or not scene.defects.is_empty()))
