local Road = require(if script then script.Parent.Road else "./Road")
local Driver = require(if script then script.Parent.Driver else "./Driver")
local Lessons = {}
local abs, max, min, clamp = math.abs, math.max, math.min, math.clamp
local RIGHT = math.pi / 2
local function car(g, key, x, z, yaw, speed, color, kind)
	local a = {
		active = true,
		x = x,
		z = z,
		y = 0,
		yaw = yaw,
		speed = speed,
		kind = kind or "sedan",
		paint = color,
		hw = 0.94,
		hl = 2.07,
		indicator = 0,
		brake = false,
	}
	if kind == "walk" then
		a.hw, a.hl = 0.23, 0.18
	end
	if kind == "bike" then
		a.hw, a.hl = 0.3, 0.84
	end
	g.actors[key] = a
	return a
end
local function move(a, dt, target, brake, accel)
	local old = a.speed
	a.speed = Road.approach(old, target, dt * (if target < old then brake or 6.5 else accel or 3.7))
	a.brake = a.speed < old or a.speed < 0.05
	a.x += math.sin(a.yaw) * a.speed * dt
	a.z -= math.cos(a.yaw) * a.speed * dt
end
local function tail(g, dt, attack)
	local a, p = g.actors.tail, g.p
	local gap = a.z - p.z
	if gap < -5 then
		a.active = false
		return
	end
	local speed = if attack then max(20, p.speed + 12) else max(0, p.speed + (gap - 15.5) * 0.65)
	move(a, dt, speed, 10, if attack then 28 else 4.4)
end

function Lessons.new(g)
	local id = g.d.key
	g.state.used = id ~= "ThirdLane" and id ~= "Ramp"
	if id == "Alley" then
		car(g, "bay", 5.25, 5.75, RIGHT, 0, "78a6a5").indicator = -1
		car(g, "yellow", -70, 2.55, RIGHT, 16, "e0b45d").active = false
		car(g, "opposite", 63, -2.55, -RIGHT, 7, "e8e5d5")
	elseif id == "ThirdLane" then
		car(g, "lead", 0, 97.5, 0, 60 / 3.6, "78a6a5")
		car(g, "tail", 0, 130.5, 0, 60 / 3.6, "93a478")
		car(g, "slow", 0, -39, 0, 0, "e0b45d").brake = true
		car(g, "left", -4.28, 102, 0, 60 / 3.6 - 1, "e8e5d5")
		car(g, "blue", 4.28, 170, 0, 21, "32659d").active = false
	elseif id == "Ramp" then
		g.state.clock = 0
		for i, s in { 36.2, 16, -4.5 } do
			local a = car(g, "turn" .. i, -1.2, -56, math.pi, 10.5, ({ "e0b45d", "6387a7", "e8e5d5" })[i])
			a.run = s
			a.x, a.y, a.z, a.yaw = Road.frame(g.d.left, s)
			a.indicator = -1
			car(
				g,
				"thru" .. i,
				({ -10.2, -32, -54 })[i],
				-9.45,
				RIGHT,
				0,
				({ "78a6a5", "93a478", "e0b45d" })[i]
			)
		end
		for i, k in { -1, 1 } do
			car(
				g,
				"south" .. i,
				-4.2,
				if i == 1 then -20.8 else -44,
				math.pi,
				0,
				if i == 1 then "e8e5d5" else "6387a7"
			)
			car(
				g,
				"walk" .. i,
				9 + k * 0.65,
				-12 - 5 * k,
				if k == 1 then math.pi else 0,
				0,
				if i == 1 then "e86f51" else "f2d06b",
				"walk"
			)
		end
	elseif id == "Night" then
		car(g, "tail", 1.95, 151, 0, 0, "82766e")
		car(g, "ped", 4.88, 0, -RIGHT, 2, "b89378", "walk").active = false
		for i = 1, 5 do
			car(
				g,
				"opp" .. i,
				-1.95,
				65 - 52 * i,
				math.pi,
				15 + i % 3,
				if i % 2 == 0 then "94a4b1" else "dedccf"
			)
		end
	elseif id == "School" then
		car(g, "tail", 1.92, 123.5, 0, 0, "eee8e5")
		for i, x in { 4.6, 5.7, 6.7, 8, 9.2, 4.45 } do
			local z = 34 + ({ -0.62, 0.42, -0.2, 0.48, -0.34, 0 })[i]
			car(
				g,
				"bike" .. i,
				x,
				z,
				-RIGHT,
				0,
				({ "e8eef2", "f2cf66", "4f79a4", "e26f55", "d6e2dc", "6d8092" })[i],
				"bike"
			).active =
				false
		end
	elseif id == "Crossing" then
		car(g, "ped", -9.90, 1, RIGHT, 1.75, "df6e35", "walk")
	end
end

local function alley(g, dt)
	local p, s, a = g.p, g.state, g.actors
	local cab = a.yellow
	local gap = Driver.nose(p) - 3.49
	local speed = max(0.1, math.cos(p.yaw) * p.speed)
	local looking = p.z <= 10.6 and p.look < -math.rad(5)
	if not cab.active and (looking or gap <= 0 or speed > 0.2 and gap / speed < 0.85) then
		cab.x = p.x - (if looking then 44 else max(4.74, 16 * (max(0, gap) / speed + 0.17)))
		cab.active = true
	end
	if looking and p.look < -math.rad(15) then
		s.seen = true
	end
	if cab.active then
		local hold = s.seen and not s.green and cab.x < 18.3
		move(cab, dt, if hold then min(16, math.sqrt(10 * max(0, 18.25 - cab.x))) else 16)
		if s.seen and cab.x >= 17 then
			s.red = true
		end
	end
	if not s.seen and cab.x > 5 and gap > 0.2 then
		cab.active = false
	end
	if not s.turnAt and p.x >= 0.5 and math.sin(p.yaw) > 0.20 and cab.x > 4.67 then
		s.turnAt = g.t
	end
	if s.turnAt and g.t - s.turnAt >= 6.8 then
		s.red = false
		s.green = true
	end
	local bay = a.bay
	if s.seen then
		local limit = if s.turnAt and g.t - s.turnAt >= 4.5 then 1 elseif cab.x > 5.25 then 0.695 else 0.085
		s.pull = Road.approach(s.pull or 0, limit, dt * 1.34)
		local u = s.pull
		local f = Road.smooth(0, 1, u)
		bay.x = 5.25 + 3.8 * u
		bay.z = 5.75 - 3.2 * f
		bay.yaw = math.atan2(3.8, 19.2 * u * (1 - u))
		bay.brake = u == limit
		if u == 1 then
			bay.x = 9.05 + (s.clearance or 0)
			bay.indicator = 0
			local v = min(12, math.sqrt(9 * max(0, cab.x - 6 - bay.x)))
			move(bay, dt, v, 8, 5.5)
			s.clearance = bay.x - 9.05
		end
	end
	move(a.opposite, dt, 7)
end

-- One observation window for the blue car, the cluster and the driving cue.
local CHECK_START, CHECK_END, SAFE_GAP = 88, 38, 18
function Lessons.rightCheck(g, d)
	local s, p = g.state, g.p
	if d.key ~= "ThirdLane" or s.seen or s.used then
		return nil
	end
	if p.z < CHECK_END then
		return "구간 종료", "차로 변경 구간을 지났습니다."
	end
	local distance = math.ceil(p.z - CHECK_START)
	if distance > 0 then
		return distance .. " m 후",
			string.format("앞차와 간격 확보   ·   %d m 후 우측 확인", distance)
	end
	if p.z - g.actors.lead.z < SAFE_GAP then
		return "간격 확보", "앞차와 간격을 벌린 뒤 우측을 확인하세요."
	end
	return "E", "지금 오른쪽 차량 확인   ·   E"
end
local function third(g, dt)
	local p, s, a = g.p, g.state, g.actors
	local blue, lead = a.blue, a.lead
	local zone = p.z <= CHECK_START and p.z >= CHECK_END
	local looking = zone and p.look > math.rad(5)
	local right = p.x + 0.94 * abs(math.cos(p.yaw)) + 2.06 * abs(math.sin(p.yaw))
	if not blue.active and (looking or right >= 1.48 and math.sin(p.yaw) * p.speed > 0.45) then
		blue.active = true
		blue.z = p.z + (if looking then 15.5 else 9.2)
		blue.speed = max(21, p.speed + (if looking then 13 else 16))
	end
	if blue.active then
		move(blue, dt, blue.speed)
		if
			not s.seen
			and zone
			and p.look >= math.rad(28)
			and not s.used
			and blue.z > p.z - 6
			and blue.z < p.z + 34
		then
			s.seen = g.t
			s.gap = p.z - lead.z
		end
		if blue.z < p.z - 4.64 then
			if s.seen then
				s.passed = true
			elseif right < 2.13 then
				blue.active = false
			end
		end
	end
	if s.seen and not s.braked and g.t - s.seen >= 0.30 - 1e-6 then
		s.braked = g.t
		g.events += 1
	end
	local target = if s.braked then 0 else 60 / 3.6
	if s.braked and s.gap >= SAFE_GAP and s.passed and p.speed == 0 and g.t - s.braked >= 2.2 then
		s.ease = s.ease or lead.z - 5.5
		if lead.z > max(6.5, s.ease) then
			target = 4.5
		end
	end
	move(lead, dt, min(target, math.sqrt(9 * max(0, lead.z - a.slow.z - 6))), 15)
	move(a.left, dt, a.left.speed)
	local middle = abs(p.x) < 2.13 and p.z > -12.8
	if g.t >= 2 and middle then
		if
			not s.seen and (p.speed < 9.5 or p.z - lead.z > 38)
			or s.seen and s.gap < SAFE_GAP and p.speed < 5.5
		then
			s.attack = true
		end
	end
	tail(g, dt, middle and s.attack)
	if p.x > 2.6 and p.x < 5.8 and p.z > -13.1 then
		s.used = true
	end
	if not s.used and p.z <= 22 and p.x < 2.13 then
		g:fail(
			"3차로 진입 실패",
			"앞차와 거리를 두고 E로 오른쪽을 확인하세요. 파란 차를 보낸 뒤 실선 전에 이동하세요."
		)
	end
end

local function ramp(g, dt)
	local p, s, a = g.p, g.state, g.actors
	if p.z <= 26 then
		s.inRamp = true
	end
	local old = s.clock
	s.clock = (s.clock + dt) % (if s.inRamp then 20.3 else 2.4)
	local t = s.clock
	s.green = t >= 11.8
	for i = 1, 3 do
		local u = a["turn" .. i]
		local passed = u.run > 36
		local limit = if s.inRamp and (passed or t < 6.8) then 10.5 else 0
		u.speed = Road.approach(u.speed, limit, 8 * dt)
		u.run += u.speed * dt
		if not s.inRamp then
			u.run = ({ 36.2, 16, -4.5 })[i]
		end
		u.x, u.y, u.z, u.yaw = Road.frame(g.d.left, u.run)
		u.brake = u.speed < 0.1
		u.indicator = if u.x < 11 then -1 else 0
		local b = a["thru" .. i]
		if t < old and s.inRamp then
			u.run = ({ 36.2, 16, -4.5 })[i]
			b.x, b.speed = ({ -10.2, -32, -54 })[i], 0
		end
		local go = t >= 6.8 and t < 11.8 or b.x > -10
		move(b, dt, if go then 15.5 else 0, 8, 6)
		if i <= 2 then
			local c = a["south" .. i]
			if t < old then
				c.z, c.speed = if i == 1 then -20.8 else -44, 0
			end
			move(c, dt, if s.green or c.z > -20 then 14 else 0, 7, 4.5)
			local w = a["walk" .. i]
			w.z = -12 + (if i == 1 then 1 else -1) * (5 - 10 * Road.smooth(11.8, 18.7, t))
			w.speed = if t >= 11.8 and t <= 18.7 then 1.5 else 0
		end
	end
	if p.x >= 9.2 and p.z >= -8 and p.z <= 22 then
		s.used = true
	end
	if p.x < 22 and not s.green and abs(p.speed) < 0.7 then
		s.safe = false
	end
	local merging = p.x >= 13.8 and p.x <= 28.5 and (p.z <= -3.2 or p.x >= 15.2 and p.z <= -1.4)
	if merging and not s.safe then
		if s.green and t <= 19.2 then
			s.safe = true
		elseif not a.late then
			local time = clamp((p.z + 9.45) / max(1, math.cos(p.yaw) * p.speed), 0.55, 1.45)
			car(g, "late", p.x + math.sin(p.yaw) * p.speed * time - 22 * time, -9.45, RIGHT, 22, "e0b45d")
		end
	end
	if a.late then
		move(a.late, dt, 22)
	end
end

local function night(g, dt)
	local p, a, s = g.p, g.actors, g.state
	local nose = Driver.nose(p)
	local walker = a.ped
	for i = 1, 5 do
		local carOpp = a["opp" .. i]
		move(carOpp, dt, carOpp.speed)
		if carOpp.z > 160 then
			carOpp.z -= 260
		end
	end
	if not s.launch then
		for _, z in { 56, 38, 20, 2, -16 } do
			local fast = p.speed >= 13.4
			local dist = nose - z
			local desired = if fast
				then clamp(p.speed * 1.56, 20.6, 27.4)
				else clamp(max(p.speed, 5.5) * 1.56, 10.5, 22)
			if (fast or z == -16) and dist <= desired and dist >= 2.5 and p.speed > 0.25 then
				walker.active, walker.z = true, z
				walker.speed = clamp(3.08 / max(0.85, (dist - 0.30) / max(p.speed + 0.65, 4.5)), 1.75, 2.38)
				s.launch, s.initial = g.t, p.speed
				g.events += 1
				break
			end
		end
	end
	if walker.active then
		move(walker, dt, if walker.x > -8.8 then walker.speed else 0)
		if not s.braking and (p.brake or p.speed < s.initial - 1.8) then
			s.braking = g.t
		end
		if s.braking and not s.warned and not s.attack then
			if p.hazard and (s.hazardsAt or -100) >= s.launch - 1.5 then
				s.warned = true
			elseif g.t - s.braking >= 0.95 then
				s.attack = true
			end
		end
		if nose > walker.z + 0.25 and abs(p.speed) < 1.1 then
			s.yielded = true
		end
		if walker.x <= -0.15 then
			s.cleared = true
		end
		if nose < walker.z - 0.15 and (not s.yielded or not s.cleared) then
			g:fail(
				"보행자 양보 실패",
				"주차된 차 사이를 살피고 보행자 앞에서 멈추세요."
			)
		end
	end
	tail(g, dt, s.attack)
end
local function school(g, dt)
	local p, a, s = g.p, g.actors, g.state
	local nose = Driver.nose(p)
	local gap = nose - 34
	if not s.pack and nose <= 75.5 then
		s.pack = true
		s.pace = clamp(9.4 / max(2.45, (gap - 12.5) / max(p.speed, 6.2)), 3.1, 4)
	end
	tail(g, dt, not s.pack and g.t > 3.6 and p.speed < 5.8)
	if not s.pack then
		return
	end
	for i = 1, 5 do
		local v = a["bike" .. i]
		v.active = v.x > -12.5
		if v.active then
			v.speed = s.pace
			move(v, dt, s.pace)
		end
	end
	local late = a.bike6
	if a.bike5.x <= 0.1 and not late.active and gap <= clamp(p.speed * 1.55, 4.6, 6.4) and p.speed > 0.2 then
		late.active = true
		late.speed = clamp(2.39 / max(0.45, (gap - 0.3) / max(p.speed, 4.2)), 3, 4.2)
		g.events += 1
	end
	if late.active then
		if late.x > -12.5 then
			move(late, dt, late.speed)
		else
			late.speed = 0
		end
		if gap > 0.25 and abs(p.speed) < 1.8 then
			s.yielded = true
		end
		if late.x < 0.1 then
			s.cleared = true
		end
	end
	if gap < -0.15 and not s.cleared then
		g:fail(
			"횡단보도 양보 실패",
			"자전거 무리 뒤에 남은 사람이 있는지 살핀 뒤 출발하세요."
		)
	end
end
local function crossing(g, dt)
	local p, s, w = g.p, g.state, g.actors.ped
	local gap = Driver.nose(p) - 4.5
	if not s.entered then
		if gap > 6 then
			s.stopped = false
		elseif gap >= 0 and abs(p.speed) < 0.01 then
			s.stopped = true
		elseif gap < 0 then
			s.entered = true
			s.failed = not s.cleared
		end
	end
	local x = -9.90 + g.t * 1.75
	local along = max(0, x - 2.2)
	local angle = min(RIGHT, along / 1.25)
	w.x = min(x, 2.2) + 1.25 * math.sin(angle)
	w.z = 1 + 1.25 * (1 - math.cos(angle)) + max(0, along - 1.25 * RIGHT)
	w.y, w.yaw = 0.16 * Road.smooth(1.55, 1.98, x), RIGHT + angle
	s.cleared = w.x >= 2.2
	if s.entered and (not s.stopped or s.failed) and (abs(p.speed) < 0.01 or gap <= -3.5 or s.cleared) then
		if s.failed then
			g:fail(
				"횡단보도 양보 실패",
				"가려진 보행자가 오른쪽 보도로 올라설 때까지 정지선 앞에서 기다리세요."
			)
		else
			g:fail(
				"일시정지 위반",
				"적색 신호입니다. 정지선 앞에서 완전히 멈춘 뒤 주변을 살피세요."
			)
		end
	end
	if p.x < -1.75 or p.z < -12.75 then
		g:fail("경로 이탈", "오른쪽 끝 차로를 따라 우회전하세요.")
	end
end
local updates =
	{ Alley = alley, ThirdLane = third, Ramp = ramp, Night = night, School = school, Crossing = crossing }
function Lessons.step(g, dt)
	updates[g.d.key](g, dt)
end
function Lessons.finish(g)
	local s, p, d = g.state, g.p, g.d
	local vertical = d.key == "Night" or d.key == "School"
	local sine, cosine = abs(math.sin(p.yaw)), abs(math.cos(p.yaw))
	local dx, dz = abs(p.x - d.goal[1]), abs(p.z - d.goal[3])
	local w, h = dx + sine * 2.06 + cosine * 0.94, dz + cosine * 2.06 + sine * 0.94
	if
		s.used
		and w <= (if vertical then 2.05 else 5)
		and h <= (if vertical then 5 else 2)
		and (not vertical or s.cleared)
		and (d.key ~= "Night" or s.yielded)
	then
		g:finish()
	elseif p.z > d.start[3] + 18 or p.z < d.goal[3] - 16 or p.x > d.goal[1] + 8 or p.x < -12 then
		g:fail("주행 경로 이탈", "민트색 도착 구역으로 진입하세요.")
	end
end
return Lessons
