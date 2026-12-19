extends "res://scripts/dongtan.gd"

# One continuous stream per direction. Each actor keeps a fixed route and
# a distance along it. Speeds, actual poses and distances are recorded by
# DriveCourse, including the turns, stop at the bus bay and cross traffic.
const STATION_STOP:=537.0
const OPPOSITE_TURN:=15.8
const SILVER_CAR:=Color("#a1a8ae")
const GREY_CAR:=Color("#48525d")

class StationBus extends Vehicle:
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
		Art.sign_text(self,"병점역",Vector3(0,2.6,-5.14),.23,gold).rotation.y=PI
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

func make_vehicle(kind: StringName) -> Vehicle:
	return StationBus.new() if kind in [&"city_bus",&"shuttle"] else super.make_vehicle(kind)

func extra_half_length(car: Vehicle) -> float:
	if car.kind==&"city_bus": return StationBus.HALF-Traffic.CAR_LENGTH*.5
	if car.kind==&"shuttle": return (7.2-Traffic.CAR_LENGTH)*.5
	return 0.0

func configure_practice(enabled: bool,run_seed: int) -> void:
	super.configure_practice(enabled,run_seed)
	if not hazards: return
	# Street crossings only. Exclude isolated walks and the protected turn.
	hazards.crossings=[753.0,1476.0,1901.0,2178.0,2530.0,2966.0,3183.0,3530.0]
	hazards.first_junction=hazards.crossings[posmod(run_seed,4)]
	hazards.brake_after-=720.0
	hazards.brake_until=route.marks[4]-155
	hazards.zebra_signals.clear()

func populate(game) -> void:
	driver=game.driver
	if driver.camera: driver.camera.far=365.0
	# The blue and yellow city bus leaves the station as the gate opens.
	# It follows the kerb to the last stop before the school crossing.
	add_vehicle(game,&"station_bus",&"city_bus",43,3.6,WHITE,10.3)
	vehicles[0].accel_rate=1.64
	# The grey SUV passes left to right across the exit before turning
	# away at the shops. It starts on the straight arm, outside the gate.
	add_vehicle(game,&"kerb",&"suv",-7.6,3.6,GREY_CAR,10.7,0.0,450.0)
	# Black SUV on the school approach. The box van and dark sedan can
	# arrive in the next lane while the driver is waiting under the viaduct.
	add_vehicle(game,&"local",&"suv",703,0,DARK,12.7,543)
	add_vehicle(game,&"kerb",&"suv",731,3.6,WHITE,13.2,543,753.0)
	add_vehicle(game,&"kerb",&"box",586,3.6,BLUE,13.8,676,753.0)
	add_vehicle(game,&"kerb",&"sedan",558,3.6,DARK,14.1,676,1476.0)
	add_vehicle(game,&"kerb",&"suv",1083,3.6,GREY_CAR,14.2,900,1476.0)
	# A dark pair at the major crossing, then the wider avenue and the
	# white SUV that shares the protected left at the tyre shops.
	add_vehicle(game,&"local",&"suv",1424,0,GREY_CAR,14.9,1254)
	add_vehicle(game,&"through",&"suv",1426,3.6,DARK,14.5,1254)
	add_vehicle(game,&"through",&"taxi",1397,3.6,WHITE,15.1,1254)
	add_vehicle(game,&"local",&"sedan",1813,0,DARK,15.8,1629)
	add_vehicle(game,&"local",&"suv",2687,0,WHITE,14.9,2510)
	for i in 8:
		var s: float=[1680,1864,2070,2098,2309,2442,2577,2690][i]
		var paint: Color=[WHITE,BLUE,SILVER_CAR,DARK][i%4]
		add_vehicle(game,&"through",&"suv" if i%3==1 else &"sedan",s,3.6,paint,14.7+.51*(i%4),s-184)
	for s in [2126,2251,2607,2719]:
		add_vehicle(game,&"through",&"box" if s==2126 else &"sedan",s,7.2,WHITE if s%2 else BLUE,14.6,s-133)
	# The yellow minibus leaves just before the park underpass.
	add_vehicle(game,&"kerb",&"shuttle",2881,3.6,Color("#efb823"),11.6,2731,3183.0)
	add_vehicle(game,&"kerb",&"sedan",2975,3.6,DARK,12.4,2818,3183.0)
	add_vehicle(game,&"local",&"suv",3295,0,WHITE,12.3,3111)
	# A separate queue alongside the right-turn lane. It continues on
	# the main road when the player turns toward the shops.
	for i in 4:
		var s:=3758.0-18*i
		add_vehicle(game,&"park_road",&"suv" if i%2==0 else &"sedan",s,-3.6,WHITE if i%3 else DARK,12.8,3568)
	add_vehicle(game,&"local",&"suv",4018,0,WHITE,12.1,3852)
	for s in [3983,4142,4222]:
		add_vehicle(game,&"shops",&"sedan",s,-3.6,SILVER_CAR if s%2 else WHITE,12.2,s-138)
	for i in 8:
		var kind: StringName=[&"suv",&"sedan",&"taxi",&"box"][i%4]
		var paint: Color=[DARK,SILVER_CAR,WHITE,BLUE][i%4]
		add_vehicle(game,&"opposite",kind,52.0*i+48,0,paint,13.8+i%3*.82)
	bind_traffic(game,4)

# The straight-ahead stream carries on into each cross street even after
# the reference curve has turned. The last lead stays on the public road.
func straight_exit(car: Vehicle) -> float:
	match car.lane:
		&"through": return route.marks[3]
		&"park_road": return route.marks[4]
		&"shops": return route.marks[5]
	return route.marks[6]

func traffic_active(car: Vehicle,s: float,horizon: float) -> bool:
	if car.lane==&"station_bus" and s<STATION_STOP: return true
	if absf(s-distance)>=horizon: return false
	if car.lane==&"opposite":
		if s>812 and s<1876: return false
		return s>route.marks[0]-42 and s<route.marks[6]+52
	return s<car.right_at+42 and s<straight_exit(car)+51

func traffic_merging(_car: Vehicle,_s: float) -> bool:
	return false

func indicator(car: Vehicle,s: float) -> int:
	if car.lane==&"station_bus": return int(s>STATION_STOP-65)
	if car.right_at<INF and s>=car.right_at-58: return 1
	if car.lane!=&"local": return 0
	for i in [3,4,5]:
		if s>route.marks[i]-56 and s<route.marks[i]+10: return -1 if i==3 else 1
	return 0

func turn_start(car: Vehicle) -> float:
	return car.right_at-(TURN_RADIUS+2.1)

func track(car: Vehicle,s: float) -> float:
	if car.lane==&"opposite":
		s=clampf(s,route.marks[0]+15,route.marks[6]-14)
		# Leave the two centre bus lanes and both pairs of platforms clear.
		var bus:=smoothstep(1970,2030,s)-smoothstep(2750,2798,s)
		return route.median(s)-1.86-3.6*bus-route.bus_widen(s,-1)
	if car.lane==&"station_bus":
		return 3.6+.31*smoothstep(STATION_STOP-42,STATION_STOP,s)
	if car.right_at<INF: return car.track+turn_x(s,car)
	return car.track

func traffic_point(car: Vehicle,s: float) -> Vector3:
	var x:=track(car,s)
	# The opposite carriageway is absent beside the viaduct. Cars feed
	# in from the school street or turn off at the far end. Never create
	# one at the rail ahead of the driver or let it drive into the wall.
	if car.lane==&"opposite":
		var corner:=0.0
		var sign_s:=1.0
		if s>route.school-OPPOSITE_TURN and s<=812:
			corner=route.school-OPPOSITE_TURN
		elif s>=1876 and s<1901+OPPOSITE_TURN:
			corner=1901+OPPOSITE_TURN
			sign_s=-1.0
		if corner>0:
			var run: float=absf(s-corner)
			var arc:=minf(run,TURN_RADIUS*PI*.5)
			var along:=sign_s*TURN_RADIUS*sin(arc/TURN_RADIUS)
			var side:=TURN_RADIUS*(1.0-cos(arc/TURN_RADIUS))+run-arc
			return route.frame(corner)*Vector3(track(car,corner)-side,0,-along)
	var start:=turn_start(car)
	if s>start:
		var angle:=minf(PI*.5,(s-start)/TURN_RADIUS)
		return route.spot(start+TURN_RADIUS*sin(angle),x)
	if s<route.marks[0]+15:
		var anchor:=route.marks[0]+15
		return route.frame(anchor)*Vector3(x,0,anchor-s)
	var turn:=straight_exit(car)
	var pivot:=turn-(26.0 if turn==route.marks[3] else 15.0)
	if s>pivot: return route.frame(pivot)*Vector3(x,0,pivot-s)
	return route.spot(s,x)

func road_speed(car: Vehicle,s: float) -> float:
	var pace:=car.cruise
	var dense:=1.0-smoothstep(786,860,s)+smoothstep(2900,3120,s)
	pace=lerpf(pace,minf(pace,10.9+(pace-13.0)*.31),dense)
	if s>4200: pace=minf(pace,8.5)
	if car.lane==&"opposite":
		pace=minf(pace,bend_speed(s,route.school-8,5.4,9))
		pace=minf(pace,bend_speed(s,1901+8,5.4,9))
	var start:=turn_start(car)
	if s>start-60: pace=minf(pace,bend_speed(s,start+TURN_RADIUS*PI*.25,5.5,TURN_RADIUS*PI*.25))
	for i in [3,4,5]:
		var j:=route.marks[i]
		if j>=straight_exit(car) or absf(s-j)>71: continue
		pace=minf(pace,bend_speed(s,j,6.2 if i==3 else 5.3,19.0 if i==3 else 11.0))
	return pace

func turn_clearance(car: Vehicle,s: float) -> float:
	if car.lane==&"station_bus":
		if distance<5 and s<44: return 0
		return maxf(0,STATION_STOP-s)
	if car.lane==&"opposite":
		var gate:=route.marks[6]
		if s>=gate+7 and s<gate+44 and distance<gate+10 and distance>gate-14:
			return s-gate-7
		# The reverse movement at both right turns is an unprotected
		# left. Wait outside the swept path of the through lane.
		for j in [route.marks[4],route.marks[5]]:
			if s<j+14 or s>j+57: continue
			for k in vehicles.size():
				var other:=vehicles[k]
				if not other.visible or straight_exit(other)!=j: continue
				var gap: float=j-offsets[k]
				if gap> -8 and gap<maxf(25,other.speed*4.9+9): return s-j-14
	if car.lane in [&"park_road",&"shops"]:
		# A late arrival also leaves room for a vehicle which is already
		# committed to the turn and can no longer wait behind the line.
		var j:=straight_exit(car)
		if s<j-9 and s>j-48:
			for k in vehicles.size():
				if not vehicles[k].visible or vehicles[k].lane!=&"opposite": continue
				if offsets[k]<j+14 and offsets[k]>j-11: return j-9-s
	return INF

func signal_line(car: Vehicle,_s: float,light: float) -> float:
	if car.lane==&"opposite":
		if route.crossing_only(light): return route.stop_line(light)+9.0
		return light+30.0 if light==route.marks[3] else light+18.2
	if light>minf(car.right_at,straight_exit(car)): return INF
	return route.stop_line(light)

func crossing_open(j: float,k: int) -> bool:
	if route.crossing_only(j) or j==route.marks[6] or j==route.flyover_signal: return false
	if j in [route.marks[3],route.marks[4],route.marks[5]]: return k==0
	return k<2 or j in [route.school,route.marks[2],2178.0,3530.0,4026.0]

func crossing_axis(j: float,side: float) -> Transform3D:
	# At a turn, continue into the departure street. The tangent at the
	# middle of a curve points diagonally across both pavements.
	if j in [route.marks[3],route.marks[4],route.marks[5]]:
		var span:=27.0 if j==route.marks[3] else 15.0
		var x:=3.6 if j==route.marks[3] else (-3.6 if j==route.marks[4] else 0.0)
		return route.frame(j+span).translated_local(Vector3(x,0,span))
	var axis:=route.frame(j).translated_local(Vector3(0,0,side*2.1))
	return axis.rotated_local(Vector3.UP,-side*PI*.5)
