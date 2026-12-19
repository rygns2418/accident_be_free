extends "res://scripts/home_traffic.gd"

const Inbound = preload("res://scripts/home_route.gd")
const Streets = preload("res://scripts/home_scenery.gd")

func _init() -> void:
	route=Inbound.new()

func build_scenery() -> void:
	setup_lighting()
	install_scenery(Streets.new(),route.marks[3])

func school_mast(j: float) -> bool:
	return j in [672.0,753.0,3530.0,4424.0]

func signal_mount(j: float) -> Transform3D:
	var home:=route as Inbound
	return home.mast_axis(j)

func refresh_gate(t: float) -> void:
	# Both the left-turn queue and the parallel through lanes get green.
	gate_arrow.visible=route.phase(route.lights.find(route.marks[3]),t)==0
	var streets:=scenery as Streets
	streets.exit_arm.rotation.z=-1.48*smoothstep(0,2.7,display_distance)
	gate_arm.rotation.z=1.48*smoothstep(4429,4436,display_distance)

func barriers() -> void:
	for x in [-5.7,3.1]:
		var post:=Art.solid(self,route.spot(4430,x,2.36),Vector3(1.2,4.72,1.56))
		post.basis=route.frame(4430).basis
	for item in [Vector2(5,-1.76),Vector2(5,2.37),Vector2(4439,-1.74)]:
		barrier_segment(item.x,item.y,item.y,2.25)
	for s in range(42,4410,3):
		if not route.rail_clear(s,1.57): continue
		if s>=3283 and s<=3317: barrier_segment(s,-1.24,-1.24,1.5)
		elif route.center_rail(s) or route.service_road(s):
			barrier_segment(s,route.median(s-1.5),route.median(s+1.5),1.5)
		if route.bus_widen(s,1)>1.4: barrier_segment(s,-1.94,-1.94,1.5)
		if s>4344: barrier_segment(s,route.outer(s)+.44,route.outer(s)+.44,1.5)
