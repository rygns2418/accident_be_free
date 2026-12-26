extends SceneTree
# Read-only bridge to the original procedural scenes. Run with a real rendering
# driver: the Godot dummy renderer does not retain the MultiMesh transforms.
const Art = preload("res://scripts/art.gd")
const Street = preload("res://scripts/street.gd")
const Downtown = preload("res://scripts/dongtan.gd")
const ReturnTrip = preload("res://scripts/home_course.gd")
const Crossing = preload("res://scripts/crossing.gd")
const Game = preload("res://scripts/game.gd")
const Lanes = preload("res://scripts/practice_lanes.gd")
const Car = preload("res://scripts/traffic.gd")
const OUTPUT := "res://subproject/roblox/.work/"
const MAPS := ["Alley", "ThirdLane", "Ramp", "Night", "School", "Station", "Home", "Crossing"]

# Capture the same spawn plan as the game. No physics steps or recording.
class CameraStub extends Node3D:
	var camera: Camera3D
var driver=CameraStub.new()
var traffic: Array[Car] = []
var colors := []
var tags := {}
var layout: Array = []
var data := {}
var stage

class Outbound extends Downtown:
	func add_vehicle(game, role: StringName, kind: StringName, s: float, x: float, paint: Color, pace: float, entry:=0.0, right_at:=INF) -> void:
		game.colors.append(paint.to_html(false))
		super(game,role,kind,s,x,paint,pace,entry,right_at)
	func bind_traffic(_game,_n: int) -> void:
		pass

class Inbound extends ReturnTrip:
	func add_vehicle(game, role: StringName, kind: StringName, s: float, x: float, paint: Color, pace: float, entry:=0.0, right_at:=INF) -> void:
		game.colors.append(paint.to_html(false))
		super(game,role,kind,s,x,paint,pace,entry,right_at)
	func bind_traffic(_game,_n: int) -> void:
		pass

func _init() -> void:
	run.call_deferred()

func v(p: Vector3) -> Array:
	return [p.x,p.y,p.z]

func pose(t: Transform3D) -> Array:
	return v(t.origin)+v(-t.basis.z.normalized())

func section(a) -> Array:
	if not a: return []
	return [a.start.x,a.start.z,a.right.x,a.right.z,a.length]

func tag_list(nodes, title: String) -> void:
	for obj in nodes: tags[obj]=title

func tag_lights(nodes, i: int) -> void:
	for k in nodes.size():
		tags[nodes[k]]="L%d_%d" % [i,k%3]

func gate(arm: Node3D, name: String, begin: float, end: float, angle: float) -> void:
	tag_list(arm.get_children(),name)
	data.gates[name]=pose(arm.global_transform)+[begin,end,angle]

func reserved(r, s: float) -> bool:
	return r.bus_lane(s) and r.clear_of_junction(s, 0)

func bus_data(r) -> void:
	# Preserve sub-metre start/end points even where the route is sampled
	# every metre. Actual intersections interrupt the bus lane, zebras do not.
	data.busHalfWidth=r.BUS_LINE_HALF_WIDTH
	data.busSpans=[]
	var active=false
	var begin=0.0
	var edges=[]
	for k in range(ceili(r.length*2)+1):
		var s=k*.5
		var current=reserved(r,s)
		if active!=current:
			var lo=s-.5
			var hi=s
			for n in 16:
				var mid=(lo+hi)*.5
				if reserved(r,mid)==active: lo=mid
				else: hi=mid
			if current: begin=hi
			else: data.busSpans.append([begin,lo])
			active=current
		if reserved(r,s+.25):
			var vertices=[]
			for side in [1,-1]:
				for d in ([s,s+.5] if side==1 else [s+.5,s]):
					var p=r.spot(d,r.bus_edge_x(d,side)-side*r.BUS_LINE_HALF_WIDTH)
					vertices.append([p.x,p.z])
			edges.append([s+.25,vertices])
	if active: data.busSpans.append([begin,r.length])
	save_file(data.key+".bus", JSON.stringify(edges))

func pedestrians() -> void:
	# Capture each original walk, including the gate, station forecourt and
	# waiting passengers. Draw the limbs dynamically instead of freezing pose 0.
	data.people=[]
	var scene=stage.scenery
	for info in scene.walkers:
		var person=info[0]
		var d: float=info[2]
		var reach=9.5 if d==544.5 else (7.5 if d==4315 else 5.1)
		var period=TAU/(1.35/reach if reach>6 else .21)
		if d==15: period=3.7
		if d==stage.route.marks[6]: period=25.0
		var frames=[]
		var count=ceili(period*4.0)
		for n in count+1:
			var t=period*n/count
			scene.animate(minf(t,period-.0001),d)
			var tr=person.global_transform
			var forward=-tr.basis.z.normalized()
			frames.append([t]+v(tr.origin)+[atan2(forward.x,-forward.z)])
		data.people.append({at=d,height=info[4],color=tint(person.get_child(2)).to_html(false),
			once=d==15,period=period,frames=frames})
	for info in scene.walkers: info[0].visible=false
	for s in scene.speed_displays:
		var board=scene.speed_displays[s]
		board.text="00"
		tags[board]="Speed"+str(roundi(s))

# Mirror Instruments.road_map in world metres. The display owns these lines,
# independent of the car paths, signal phases and lane violation geometry.
func map_road(lo: float,hi: float,width: int,path: Array) -> void:
	var lines=[]
	for i in range(1,path.size()):
		var a: Vector3=path[i-1]
		var b: Vector3=path[i]
		lines.append([a.x,a.z,b.x,b.z,width])
	data.mapRoads.append([lo,hi,lines])

func navigation(r) -> void:
	data.prompts=r.prompts
	data.promptAdvance=[]
	for i in r.prompts.size():
		# Ask the original speed-dependent cue function for its maximum
		# lead. Fixed prompts (including every 300 m cue) stay at zero.
		data.promptAdvance.append(roundi(r.prompts[i][0]-r.cue_distance(i,100.0)))
	data.mapRoads=[]
	for j in r.junctions:
		if r.crossing_only(j) or (not r.homebound and j==r.fork): continue
		var at: Transform3D=r.frame(j-16).translated_local(Vector3(0,0,-17))
		map_road(j-87,j+32,8,[at*Vector3(-53,0,0),at*Vector3(53,0,0)])
		var index: int=r.marks.find(j)
		if index>0 and r.signal_turns.has(index):
			map_road(j-87,j+32,11,[at.origin,at*Vector3(0,0,-54)])
	if r.homebound: return
	for j in [r.fork,r.bridge-20]:
		var branch=[]
		for k in range(int(r.split_start(j)-j),18,2):
			branch.append(r.spot(j+k,r.exit_offset(j+k,j)))
		map_road(j-128,j+47,9,branch)
	# Tile the parallel main road. Only tiles within the moving -24..+76 m
	# map window are needed, even when seeking backwards in replay.
	var lo: float=r.marks[4]-108
	for start in range(floori(lo)-24,ceili(r.school)+76,40):
		var through=[]
		for s in range(start,start+41,2):
			through.append(r.spot(s,r.main_edge(s)-3.6))
		map_road(maxf(lo,start-76),minf(r.school,start+64),10,through)
	var ramp=[]
	for k in range(-22,86,2):
		var s=r.marks[5]+k
		ramp.append(r.spot(s,r.ramp_offset(s)))
	map_road(r.marks[5]-96,r.marks[5]+96,8,ramp)

func setup_course() -> void:
	var r=stage.route
	data.length=r.length
	bus_data(r)
	navigation(r)
	data.zones=[]
	data.caution=[]
	data.stops=[]
	data.gates={}
	data.lights=[]
	data.junctions=r.junctions
	data.tips=[]
	data.turns=[]
	data.signs=[]
	data.roads=[]
	data.points=[]
	data.markers=r.marks
	data.checkpoints=r.practice_points
	data.dividers=Lanes.HOME_LINES if r.homebound else Lanes.STATION_LINES
	data.tracks=[]
	data.fleet=[]
	for tip in r.bus_line_ends: data.tips.append([tip.x,tip.z])
	for zone in r.speed_zones: data.zones.append([zone.x,zone.y])
	for area in r.caution_points: data.caution.append([area.x,area.y])
	for k in r.signal_turns:
		data.turns.append([Lanes.turn_at(r,k),sign(r.signal_turns[k]),r.marks[k]])
	for i in r.lights.size():
		var j=r.lights[i]
		var arms=[]
		for k in 4:
			if stage.crossing_open(j,k):
				arms.append(pose(stage.crossing_axis(j,1 if k%2==0 else -1)))
		data.lights.append({at=j,bar=r.stop_line(j),cycle=r.cycle(i,0.0),cross=arms})
		tag_lights(stage.lamps[i],i+1)
	data.arrow=r.lights.find(r.marks[3 if r.homebound else 0])+1
	tags[stage.gate_arrow]="Arrow"
	if r.homebound:
		gate(stage.scenery.exit_arm,"ExitGate",0,2.7,-1.48)
		gate(stage.gate_arm,"Gate",4429,4436,1.48)
	else:
		gate(stage.gate_arm,"Gate",r.marks[6]-3,r.marks[6]+5,-1.48)
		data.rampLine=r.marks[5]+r.RAMP_BAR
		tag_lights(stage.scenery.fork_lamps,0)
	var guide=[]
	var custom_guide=false
	for n in range(ceili(r.length)+1):
		var s=minf(n,r.length)
		var mask=0
		for k in data.dividers.size():
			if Lanes._divider(r,s,data.dividers[k]): mask |= 1<<k
		# Longitudinal metre, real world coordinates, median, outer edge,
		# first general lane edge, divider bits, optional curved divider.
		data.points.append([s]+v(r.at(s))+[r.median(s),r.driving_edge(s),
			r.bus_edge_x(s,1) if r.bus_lane(s) and r.clear_of_junction(s,0) else 0,
			mask,r.ramp_divider(s) if r.ramp_approach(s) else 0])
		var plotted: Vector3=r.guidance(s)
		guide.append([s]+v(plotted))
		if not plotted.is_equal_approx(r.at(s)): custom_guide=true
		var nav=r.instruction(s)
		if data.signs.is_empty() or data.signs.back().slice(1)!=nav:
			data.signs.append([s]+nav)
		var road=r.lane_hint(s)
		if data.roads.is_empty() or data.roads.back()[1]!=road: data.roads.append([s,road])
	# Share the metre samples when guidance follows the physical road.
	if custom_guide: data.mapPath=guide
	stage.populate(self)
	data.stops=Array(stage.bus_stops())
	var paths={}
	for i in stage.vehicles.size():
		var car=stage.vehicles[i]
		var start=stage.offsets[i]
		var key=[car.lane,car.track,car.right_at,car.cruise,
			car.kind==&"flatbed",car.entry>0 and car.lane==&"opposite"]
		var ext=car.get_child(0).shape.size
		var item={kind=car.kind,role=car.lane,start=start,paint=colors[i],speed=car.cruise,
			entry=car.entry,accel=car.accel_rate,wide=ext.x,long=ext.z,stops=[]}
		for k in r.lights.size():
			var bar=stage.signal_line(car,r.lights[k],r.lights[k])
			if is_finite(bar): item.stops.append([k+1,bar])
		if car.lane==&"surface": item.stops.append([0,data.rampLine])
		if not paths.has(key):
			paths[key]=data.tracks.size()+1
			var path=[]
			# Compress common paths in the build step. Keep discontinuities,
			# inactive intervals, speed changes and indicators as samples.
			for s in range(-60,ceili(r.length)+68,2):
				var point=stage.traffic_point(car,s)
				var valid=stage.traffic_active(car,s,INF) or car.cruise==0
				var limit=stage.road_speed(car,s)
				path.append([s]+v(point)+[int(valid),stage.indicator(car,s),limit])
			data.tracks.append(path)
		item.path=paths[key]
		data.fleet.append(item)
	# Generate incident profiles with the original controller. The player and
	# traffic still decide at runtime whether each event has a safe opening.
	data.profiles=[]
	for seed in 128:
		stage.configure_practice(true,seed)
		var h=stage.hazards
		data.profiles.append([h.brake_after,
			h.second_brake_after if is_finite(h.second_brake_after) else -1,
			h.first_junction,h.reaction_time,h.after_walk,h.color])
	var hazards=stage.hazards
	data.brakeUntil=hazards.brake_until
	data.zebras=hazards.zebra_signals
	var allowed=hazards.crossings
	if allowed.is_empty():
		allowed=[368.0,1400.0,r.COACH_JUNCTION,2191.0,2520.0,r.GARAGE_SIGNAL,r.length-343]
	for lamp in data.lights:
		lamp.runner=allowed.has(lamp.at)
	stage.configure_practice(false,0)
	pedestrians()

func setup_short(i: int) -> void:
	data.crossZ=stage.cross_z
	data.entry=section(stage.turn_entry)
	data.lines=[]
	for span in stage.lane_dividers: data.lines.append(section(span))
	if i==0:
		stage.set_signal(false)
		tag_list([stage.signals[0]],"AlleyRed")
		tag_list([stage.signals[1]],"AlleyGreen")
	if i==1:
		data.changeLane=[Game.S2_RIGHT_LANE_X,Street.S2_MERGE_DEADLINE_Z]
	if i==2:
		data.ramp=[]
		data.left=[]
		var game=Game.new()
		var left=game.make_s3_left_curve()
		# The helper is never put in the tree. Free the nodes normally
		# adopted by Game._ready() when running the original game.
		game.hud.root.free()
		game.hud.free()
		game.preview.free()
		game.sound.free()
		game.free()
		for k in ceili(left.get_baked_length())+1:
			var p=left.sample_baked(k)
			data.left.append([k,p.x,0,p.y])
		for k in ceili(stage.merge_path.get_baked_length())+1:
			var p=stage.merge_path.sample_baked(k)
			data.ramp.append([k,p.x,Street.s3_height_at(p.y),p.y])
		data.yieldAt=stage.yield_distance
		tag_list(stage.s3_ped_green+stage.s3_ped_walk_icons,"PedGo")
		tag_list(stage.s3_ped_red+stage.s3_ped_wait_icons,"PedStop")
		tag_lights(stage.s3_ns_lamps,1)
		tag_lights(stage.s3_ew_lamps,2)
	if i==3: tag_list(stage.s4_hazards,"Flash")
	if i==4: tag_list(stage.s5_bus_hazards,"Flash")
	if i==7:
		data.stopZ=Crossing.Road.STOP_Z
		data.south=Crossing.Road.SOUTH
		tag_list(stage.walk_lights,"Walk")
		tag_list(stage.wait_lights,"Wait")

func tint(node) -> Color:
	var m=node.material_override
	if m is BaseMaterial3D: return m.albedo_color
	if m is ShaderMaterial:
		var c=m.get_shader_parameter("tint")
		if c is Color: return c
	return Color("#79847e")

func shape(tr: Transform3D, col: Color, kind: String, tag: String="") -> void:
	# Record the scaled X and Y basis vectors, with a right-handed frame.
	# Cylinders in Roblox use local X. Godot cylinders use local Y.
	var b=tr.basis
	var size=b.get_scale().abs()
	if size.x<.0005 or size.y<.0005 or size.z<.0005: return
	var ac=b.orthonormalized()
	if kind=="C":
		ac=ac*Basis(Vector3.BACK,PI/2)
		size=Vector3(size.y,size.x,size.z)
	layout.append([kind, col.to_html(false),tag]+v(tr.origin)+v(size)+v(ac.x)+v(ac.y))

func mesh_record(node, tr, group) -> void:
	var mesh=node.mesh
	if not mesh or mesh is PlaneMesh: return
	var col=tint(node)
	if mesh is ArrayMesh:
		var a=mesh.surface_get_arrays(0)
		var points=a[Mesh.ARRAY_VERTEX]
		var paint=a[Mesh.ARRAY_COLOR]
		if paint:
			for k in range(0,points.size(),6):
				layout.append(["Q",paint[k].to_html(false),""]+v(tr*points[k])+v(tr*points[k+1])+v(tr*points[k+2])+v(tr*points[k+5]))
			return
		if stage.stage_index==7 and node.material_override is ShaderMaterial:
			for k in range(0,points.size(),3):
				layout.append(["T",col.to_html(false),""]+v(tr*points[k])+v(tr*points[k+1])+v(tr*points[k+2]))
			return
		var box=mesh.get_aabb()
		tr=tr.translated_local(box.get_center()).scaled_local(box.size)
	elif mesh is CylinderMesh:
		tr=tr.scaled_local(Vector3(mesh.top_radius+mesh.bottom_radius,mesh.height,mesh.top_radius+mesh.bottom_radius))
		shape(tr,col,"C",group)
		return
	elif mesh is SphereMesh:
		tr=tr.scaled_local(Vector3(mesh.radius*2,mesh.height,mesh.radius*2))
		shape(tr,col,"O",group)
		return
	elif mesh is BoxMesh: tr=tr.scaled_local(mesh.size)
	var lit=node.material_override is BaseMaterial3D and node.material_override.emission_enabled
	shape(tr,col,"N" if lit else "B",group)

func visit(node, group: String="") -> void:
	if tags.has(node): group=tags[node]
	if node is Node3D and not node.visible and group=="": return
	if node is MultiMeshInstance3D:
		var batch=node.multimesh
		var kind="O" if batch.mesh is SphereMesh else "B"
		for k in batch.instance_count:
			shape(node.global_transform*batch.get_instance_transform(k),batch.get_instance_color(k),kind)
	elif node is MeshInstance3D:
		mesh_record(node,node.global_transform,group)
	elif node is Label3D:
		var t=node.global_transform
		var height=node.font_size*node.pixel_size
		var width=node.font.get_string_size(node.text, HORIZONTAL_ALIGNMENT_LEFT, -1, node.font_size).x*node.pixel_size
		var size=Vector3(maxf(width*1.12,height*.8),height*1.32,.004)
		shape(t.scaled_local(size),node.modulate,"S",group)
		layout.back().append(node.text)
	elif node is CSGPolygon3D:
		var p=node.polygon
		layout.append(["T",node.material.albedo_color.to_html(false),""]+v(node.to_global(Vector3(p[0].x,p[0].y,-node.depth)))+v(node.to_global(Vector3(p[1].x,p[1].y,-node.depth)))+v(node.to_global(Vector3(p[2].x,p[2].y,-node.depth))))
	elif node is CollisionShape3D:
		var tr=node.global_transform
		if node.shape is BoxShape3D:
			var size=node.shape.size*tr.basis.get_scale().abs()
			var axis=tr.basis.x.normalized()
			data.walls.append([tr.origin.x,tr.origin.z,size.x*.5,size.z*.5,axis.x,axis.z,int(node.get_parent().is_in_group(&"parked_coach"))])
		elif node.shape is ConvexPolygonShape3D:
			var p=node.shape.points
			for k in range(2,p.size()-2,2):
				var a=tr*p[k-2]
				var b=tr*p[k]
				var x=a.direction_to(b)
				data.walls.append([(a.x+b.x)/2,(a.z+b.z)/2,a.distance_to(b)/2,.04,x.x,x.z,0])
	elif node is OmniLight3D:
		var tr=node.global_transform
		shape(tr.scaled_local(Vector3.ONE*.03),node.light_color,"P",group)
		layout.back().append(node.omni_range)
	for obj in node.get_children(): visit(obj,group)

func save_file(path: String, contents: String) -> void:
	var file=FileAccess.open(OUTPUT+path,FileAccess.WRITE)
	file.store_string(contents)
	file.close()

func run() -> void:
	if DisplayServer.get_name()=="headless":
		push_error("Export needs a renderer")
		quit(1)
		return
	for requested in OS.get_cmdline_user_args():
		if not MAPS.has(requested):
			push_error("Unknown route: "+requested)
			driver.free()
			quit(1)
			return
	for i in [5,6,0,1,2,3,4,7]:
		var name=MAPS[i]
		if OS.get_cmdline_user_args().size()>0 and not OS.get_cmdline_user_args().has(name): continue
		var crossing=Crossing.new() if i==7 else null
		stage=Outbound.new() if i==5 else (Inbound.new() if i==6 else (crossing.road if crossing else Street.new()))
		root.add_child(stage)
		stage.build(i)
		if i in [0,1]: stage.finish_world(false)
		data={key=name,stage=i,start=v(stage.start),goal=v(stage.goal),walls=[]}
		tags.clear()
		colors.clear()
		layout.clear()
		traffic.clear()
		if i in [5,6]:
			var scene_count=stage.get_child_count()
			setup_course()
			for k in scene_count: visit(stage.get_child(k))
		else:
			setup_short(i)
			if crossing:
				crossing.populate_queue(traffic)
				crossing.walker.free()
			visit(stage)
		save_file(name+".json",JSON.stringify(data))
		save_file(name+".scene",JSON.stringify(layout))
		print("EXPORTED ",name," ",layout.size()," objects, ",data.walls.size()," barriers")
		stage.free()
		stage=null
		await process_frame
	driver.free()
	tags.clear()
	traffic.clear()
	Art.materials.clear()
	Art.emissive_materials.clear()
	Art.finishes.clear()
	Art.tire_meshes.clear()
	Art.rounded_mesh=null
	Art.cycle_tire=null
	Art.shadow_material=null
	Art.box_mesh=null
	Art.typeface=null
	await process_frame
	quit()
