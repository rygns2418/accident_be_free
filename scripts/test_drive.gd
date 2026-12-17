extends "res://scripts/drive_course.gd"

const TestRoute = preload("res://scripts/test_route.gd")
const Scenery = preload("res://scripts/test_scenery.gd")

func _init() -> void:
	route=TestRoute.new()

func build_scenery() -> void:
	var clouds:=ShaderMaterial.new()
	clouds.shader=preload("res://shaders/overcast.gdshader")
	build_sky(82,clouds)
	for child in get_children():
		if child is WorldEnvironment:
			child.environment.sky.radiance_size=Sky.RADIANCE_SIZE_128
			child.environment.ambient_light_color=Color("#e2e6ed")
			child.environment.ambient_light_energy=.52
			child.environment.tonemap_exposure=.74
		if child is DirectionalLight3D:
			child.light_color=Color("#fff4e3")
			child.light_energy=.21
	Scenery.new().build(self,route)

func signal_mount(_j: float) -> Transform3D:
	return route.frame(25)

func barriers() -> void:
	for s in range(-10,int(route.length)+10,6):
		var edge:=route.outer(s)+.09
		if s>=2730 and s<2766: edge=6.0
		elif s>=4656 and s<4732: edge=9.7
		for x in [edge,route.median(s)]:
			var a:=route.spot(s-3,x,.48)
			var b:=route.spot(s+3,x,.48)
			var rail:=Art.solid(self,(a+b)*.5,Vector3(.12,.96,a.distance_to(b)+.06))
			rail.basis=Basis.looking_at(a.direction_to(b))

const Vehicle = preload("res://scripts/test_vehicle.gd")
const PEARL := Color("#dfdfda")
const DARK := Color("#283238")
const GRAPHITE := Color("#494b50")
const SILVER := Color("#929598")
const NAVY := Color("#253646")
const L := -3.6
const R := 3.6
var fleet: Array[Vehicle]=[]

# A car's route distance is recorded by the same eight-second buffer as the
# player. Entry and departure cues use only restored distance and time.
func add_vehicle(game,role: StringName,kind: StringName,s: float,x: float,paint: Color,pace: float,entry: float,release:=0.0) -> void:
	var car:=Vehicle.new()
	car.kind=kind
	car.track=x
	car.release=release
	car.entry=entry
	add_child(car)
	car.setup(route.spot(s,x),route.forward(s),pace,paint,role)
	car.hide()
	car.collision_layer=0
	game.traffic.append(car)
	fleet.append(car)
	offsets.append(s)

func populate(game) -> void:
	# The left queue moves first. The SUV holds its brakes after the green.
	add_vehicle(game,&"lead",&"suv",7.35,0,DARK,0,0,16.4)
	add_vehicle(game,&"left",&"sedan",11.6,L,GRAPHITE,0,0,12.9)
	add_vehicle(game,&"left",&"suv",1.2,L,PEARL,0,0,14.7)
	add_vehicle(game,&"overtake",&"sedan",-19,L,DARK,0,0,16)
	add_vehicle(game,&"pass",&"flatbed",2224,L,PEARL,10,1970)
	add_vehicle(game,&"pass",&"sedan",2072,L,PEARL,13,1920)
	add_vehicle(game,&"pass",&"suv",1960,L,NAVY,14,1900)
	add_vehicle(game,&"pass",&"flatbed",2230,L,PEARL,12,2318)
	add_vehicle(game,&"pass",&"taxi",2540,L,PEARL,16,2628)
	add_vehicle(game,&"pass",&"suv",2990,L,NAVY,17,3070)
	add_vehicle(game,&"pass",&"sedan",3240,L,DARK,19,3320)
	add_vehicle(game,&"through",&"suv",3460,0,NAVY,16,3240)
	add_vehicle(game,&"through",&"sedan",3790,L,PEARL,19,3570)
	add_vehicle(game,&"through",&"suv",3940,L,DARK,20,3720)
	# The third lane fills up before the last overpass. A new lane opens
	# on the right under it, with the small covered truck at its head.
	add_vehicle(game,&"white",&"sedan",4416,0,PEARL,3.6,4363)
	add_vehicle(game,&"canvas",&"canvas",4541,R,PEARL,3.0,4515)
	add_vehicle(game,&"van",&"suv",4611,R,Color("#c8c4ac"),4.5,4572)
	add_vehicle(game,&"merge",&"sedan",4666,2*R,SILVER,4.2,4650)
	add_vehicle(game,&"box",&"box",4684,2*R,PEARL,3.4,4623)
	for i in 8:
		var kind: StringName=[&"suv",&"sedan",&"flatbed",&"suv"][i%4]
		var tint: Color=[GRAPHITE,DARK,PEARL,NAVY][i%4]
		var s:=4395.0+i*26
		add_vehicle(game,&"queue",kind,s,L,tint,4.3,s-49)
		add_vehicle(game,&"queue",&"box" if i%4==2 else &"sedan",s+12,2*L,PEARL if i%2==0 else DARK,4.2,s-28)
	for i in 7:
		add_vehicle(game,&"opposite",&"flatbed" if i==3 else &"sedan",78+i*64,0,[PEARL,DARK,SILVER][i%3],13.6,0)
	move_traffic(game,0)

func lane_offset(car: Vehicle,s: float) -> float:
	match car.lane:
		&"opposite": return route.median(s)-2.35
		&"lead": return R*smoothstep(2728,2765,s)+2.5*smoothstep(2830,2940,s)
		&"canvas": return R*(1.0-smoothstep(4608,4638,s))
		&"merge": return R*(2.0-smoothstep(4692,4724,s))
		&"box": return R*(2.0-smoothstep(4685,4710,s))
	return car.track

func pace_at(car: Vehicle,s: float) -> float:
	if car.lane==&"opposite": return car.cruise
	if s>=4320:
		if car.lane==&"box": return 7.4
		if car.lane==&"merge" and s<4716:
			return 5.9-2.5*smoothstep(4696,4716,s)
		var flow:=3.6-1.75*smoothstep(4560,4580,s)+4.4*smoothstep(4596,4640,s)
		flow-=3.55*smoothstep(4663,4690,s)
		flow+=3.6*smoothstep(4706,4776,s)
		if car.lane==&"queue": flow*=.81
		return flow
	if car.lane in [&"pass",&"through"]:
		return lerpf(car.cruise,4.0,smoothstep(4230,4320,s))
	if car.lane==&"left": return lerpf(23.6,4.0,smoothstep(4230,4320,s))
	if car.lane==&"overtake": return lerpf(22.6,4.0,smoothstep(4230,4320,s))
	if s<320: return lerpf(10.0,16.9,smoothstep(65,320,s))
	if s<1880: return lerpf(16.9,21.6,smoothstep(428,830,s))
	if s<2210: return lerpf(21.6,7.1,smoothstep(1880,2210,s))
	if s<2500: return lerpf(7.1,10.9,smoothstep(2270,2400,s))
	return 10.9-4.9*smoothstep(2530,2600,s)+7.8*smoothstep(2630,2758,s)

func following(speed: float,space: float,other_speed: float) -> float:
	if space<=0.0 or space>95: return INF
	var room:=space-6.6-speed*.55
	return minf(sqrt(maxf(0.0,other_speed*other_speed+8.0*room)),maxf(0,other_speed+room*.72))

func move_traffic(game,dt: float) -> bool:
	var player_x: float=(game.driver.position-route.at(distance)).dot(route.right(distance))
	for i in fleet.size():
		var car:=fleet[i]
		var s:=offsets[i]
		var opposite:=car.lane==&"opposite"
		if opposite and s<distance-106 and distance<3590:
			s+=448.0
			offsets[i]=s
		var gap:=s-distance
		var end:=2990.0 if car.lane==&"lead" else route.length+100
		if gap < -104 or gap>245 or s>end or (opposite and s>3610) or (car.lane==&"pass" and car.entry>s and distance<car.entry):
			car.hide()
			car.collision_layer=0
			continue
		var x:=lane_offset(car,s)
		var pace:=pace_at(car,s)
		var waiting: bool=game.elapsed<car.release or distance<car.entry
		if gap>75 and car.lane==&"lead" and s<2728:
			pace=minf(pace,maxf(5.0,game.driver.speed+(75.0-gap)*.28))
		if waiting: pace=0
		if not opposite and not waiting:
			var merging:=car.lane in [&"canvas",&"merge",&"box"]
			var future_x:=lane_offset(car,s+14) if merging else x
			if gap<0 and minf(absf(x-player_x),absf(future_x-player_x))<2.18:
				pace=minf(pace,following(car.speed,-gap,game.driver.speed))
			for k in fleet.size():
				var space:=offsets[k]-s
				if space<=0 or space>94 or fleet[k].lane==&"opposite" or not fleet[k].visible: continue
				var other:=lane_offset(fleet[k],offsets[k])
				if minf(absf(other-x),absf(other-future_x))<2.21:
					pace=minf(pace,following(car.speed,space,fleet[k].speed))
		var old:=car.speed
		var accel:=2.7 if car.lane!=&"lead" else 1.83
		car.speed=0.0 if waiting else move_toward(old,pace,dt*(6.6 if pace<old else accel))
		car.set_braking(not opposite and (car.speed<old-.003 or car.speed<.25))
		var sign_dir: float=-1 if opposite else 1
		s+=dt*car.speed*sign_dir
		offsets[i]=s
		var target:=route.spot(s,lane_offset(car,s))
		var ahead:=route.spot(s+sign_dir,lane_offset(car,s+sign_dir))
		if place_car(game,car,target,target.direction_to(ahead)): return true
	return false
