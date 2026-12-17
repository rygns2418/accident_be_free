extends "res://scripts/drive_course.gd"

const Route = preload("res://scripts/dongtan_route.gd")
const Scenery = preload("res://scripts/course_scenery.gd")
var crossing: Array[Traffic]=[]

func _init() -> void:
	route=Route.new()

func build_scenery() -> void:
	build_sky(85)
	Scenery.new().build(self,route)

func barriers() -> void:
	# Match the solid gate pillars, bus separators, school fence and retaining
	# wall. Keep crosswalks and intersection mouths open for turning vehicles.
	for x in [-5.7,3.1]:
		Art.solid(self,route.spot(10,x,2.36),Vector3(1.2,4.72,1.56))
	for s in range(0,int(route.length),6):
		if absf(route.signed_distance(s))<22: continue
		var edges: Array[float]=[]
		if s>route.marks[0] and s<route.marks[1]:
			edges=[route.inner(s)-.31,route.outer(s)+.31]
		elif s>route.marks[1] and s<route.marks[2]:
			edges=[-12.65,-5.35]
		if s>route.marks[5] and s<route.marks[6]: edges.append(route.median(s))
		if s>route.marks[5]-55 and s<route.marks[5]+130: edges.append(2.21)
		for x in edges:
			var a:=route.spot(s-3,x,.55)
			var b:=route.spot(s+3,x,.55)
			var rail:=Art.solid(self,(a+b)*.5,Vector3(.14,1.1,a.distance_to(b)+.02))
			rail.basis=Basis.looking_at(a.direction_to(b))

func populate(game) -> void:
	# The same cars persist through pause, replay and rewind.
	for i in 11:
		var ahead:=i<5
		var s:=215.0+i*815 if ahead else 58.0*(i-5)+18.0
		var speed:=9.2+(i%3)*1.25 if ahead else 11.3+i%3
		var car: Traffic=game.add_car(route.at(s),route.forward(s),speed,(i+2)%6,&"local" if ahead else &"opposite")
		vehicles.append(car)
		offsets.append(s)
	for i in 2:
		crossing.append(game.add_car(Vector3.ZERO,Vector3.RIGHT,11.0,i+2,&"cross"))
	move_traffic(game,0.0)

func move_traffic(game, dt: float) -> void:
	for i in vehicles.size():
		var car:=vehicles[i]
		var s:=offsets[i]
		var opposite:=car.lane==&"opposite"
		var sign_dir: float=-1 if opposite else 1
		var pace:=car.cruise
		# Recycle oncoming cars beyond the mirror range, outside the driving view.
		if opposite and s<distance-125:
			s+=415.0
			car.speed=pace
		for j in route.lights.size():
			var gap: float=(route.lights[j]-s)*sign_dir-STOP-3
			if gap<-.25 or gap>38: continue
			if route.phase(j,game.elapsed)!=0:
				pace=minf(pace,sqrt(7.0*maxf(0,gap)))
		for k in vehicles.size():
			if i==k or vehicles[k].lane!=car.lane: continue
			var space: float=(offsets[k]-s)*sign_dir
			if space>0 and space<38: pace=minf(pace,sqrt(7.0*maxf(space-7,0)))
		if not opposite:
			var gap:=distance-s
			if gap>0 and gap<44 and absf((game.driver.position-route.at(distance)).dot(route.right(distance)))<2:
				pace=minf(pace,sqrt(8.0*maxf(0,gap-7)))
		for bend in [2,3]:
			if absf(s-route.marks[bend])<24: pace=minf(pace,5.0)
		var before:=car.speed
		car.speed=move_toward(car.speed,pace,dt*(5.8 if pace<before else 2.2))
		car.set_braking(car.speed<before-.01 or car.speed<.2)
		s+=dt*car.speed*sign_dir
		offsets[i]=s
		var active:=s>route.marks[1]+7 and s<route.marks[6]-12 and absf(s-distance)<295
		if not active:
			car.hide()
			car.collision_layer=0
			continue
		var offset:=0.0
		if opposite:
			offset=2*route.median(s)
			for k in [2,3,5]:
				var d:=route.marks[k]
				if absf(s-d)<14:
					offset=lerpf(2*route.median(d-16),2*route.median(d+16),smoothstep(d-14,d+14,s))
		var target:=route.spot(s,offset)
		var heading:=route.forward(s)*sign_dir
		place_car(game,car,target,heading,i)
	move_crossing(game,dt)

func move_crossing(game,dt: float) -> void:
	# Only straight intersections have a crossing stream. Keep the final part
	# of the red phase clear before releasing the waiting lane.
	for k in crossing.size():
		var car:=crossing[k]
		var present:=false
		for i in route.lights.size():
			var j:=route.lights[i]
			if absf(distance-j)>135 or route.marks.has(j): continue
			var t:=route.cycle(i,game.elapsed)-28.0-k*1.8
			var side:=1.0 if k==0 else -1.0
			var heading:=route.right(j)*side
			var origin:=route.spot(j,route.median(j))-route.forward(j)*side*2.1
			var p:=origin+heading*t*car.speed
			# The signal schedules entry. Once in the intersection a blocked
			# car continues from its real position until it has cleared the road.
			if car.visible and car.position.distance_squared_to(origin)<60*60:
				p=car.position+heading*car.speed*dt
				if (p-origin).dot(heading)>4.4*car.speed: continue
			elif absf(t)>4.4: continue
			place_car(game,car,p,heading)
			present=true
			break
		if not present:
			car.hide()
			car.collision_layer=0
