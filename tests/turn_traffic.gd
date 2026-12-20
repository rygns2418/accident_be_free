extends "res://tests/controls.gd"

const Station = preload("res://scripts/dongtan.gd")
const Car = Station.Traffic
const STEP:=.05

func run() -> void:
	g=load("res://main.tscn").instantiate()
	g.profile.persist=false
	root.add_child(g)
	g.set_physics_process(false)
	await check_turn(2,"Geumgok")
	await check_turn(3,"Humansia")
	g.sound.shutdown()
	g.free()
	quit(1 if failed else 0)

func overlap(a: Car,b: Car) -> bool:
	var delta:=a.position-b.position
	if delta.length_squared()>32: return false
	var half_a: Vector3=a.get_child(0).shape.size*.5
	var half_b: Vector3=b.get_child(0).shape.size*.5
	for axis: Vector3 in [a.basis.x,a.basis.z,b.basis.x,b.basis.z]:
		var ra:=absf(axis.dot(a.basis.x))*half_a.x+absf(axis.dot(a.basis.z))*half_a.z
		var rb:=absf(axis.dot(b.basis.x))*half_b.x+absf(axis.dot(b.basis.z))*half_b.z
		if absf(axis.dot(delta))>=ra+rb: return false
	return true

# An opposing driver has passed the stop line but is waiting to turn
# left. The cross street gets green before that driver clears the turn.
func check_turn(mark: int,label: String) -> void:
	await start(Game.Route.INDEX)
	var road:=g.course as Station
	var r:=road.route
	var j:=r.marks[mark]
	road.distance=j-25
	g.driver.transform=r.frame(road.distance)
	var turn:=road.vehicles.find_custom(func(c): return c.lane==&"opposite" and c.cruise>0)
	var oncoming:=road.vehicles[turn]
	var queue:=r.stop_line(j)-2.85
	for i in road.vehicles.size():
		var car:=road.vehicles[i]
		car.hide()
		car.speed=0
		if car==oncoming:
			road.offsets[i]=j+17
		elif car.lane==&"humansia" and mark==3:
			road.offsets[i]=queue
			queue-=10
		else:
			car.entry=INF
			continue
		var s:=road.offsets[i]
		var p:=road.traffic_point(car,s)
		var ahead:=road.traffic_point(car,s+(-1 if car==oncoming else 1))
		road.place_car(g,car,p,p.direction_to(ahead),i)
	var light:=r.lights.find(j)
	var phase_start:=fposmod(23.0-r.cycle(light,0),34.0)
	var axis:=r.forward(j+18)
	var origin:=r.at(j+18)-axis*18
	var entered:={}
	var cleared:={}
	var contact:=false
	var exited:=false
	var peak:=0.0
	for tick in 1000:
		g.elapsed=phase_start+tick*STEP
		var before:=oncoming.position
		road.move_traffic(g,STEP)
		# World displacement catches acceleration on the wider outside
		# arc, even when the nominal speed along the route looks correct.
		if road.offsets[turn]<j-20: exited=true
		if not exited and absf(road.offsets[turn]-j)<11:
			peak=maxf(peak,oncoming.position.distance_to(before)/STEP)
		for car in g.traffic:
			if not car.visible or car.lane not in [&"cross",&"humansia"]: continue
			var progress: float=(car.position-origin).dot(axis)
			if progress< -12: entered[car]=true
			if progress>12 and entered.has(car): cleared[car]=true
			if not exited and overlap(oncoming,car): contact=true
		if cleared.size()>=2 and exited: break
	check(exited and peak>4 and peak<12,
		"%s opposing turn clears at a measured peak of %.1f km/h"%[label,peak*3.6])
	check(not contact and cleared.size()>=2,
		"%s both crossing cars pass the late left turn without contact"%label)
