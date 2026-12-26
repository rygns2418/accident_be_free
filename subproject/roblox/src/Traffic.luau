local Road = require(if script then script.Parent.Road else "./Road")
local Traffic = {}
local abs, min, max, sin, cos = math.abs, math.min, math.max, math.sin, math.cos
local function position(d, v)
	local track = d.tracks[v.path]
	local x, y, z, yaw, pitch, a, b, f = Road.frame(track, v.s)
	v.x, v.y, v.z = x, y, z
	v.yaw, v.pitch = if v.dir == 1 then yaw else yaw + math.pi, pitch * v.dir
	v.indicator = a[6]
	v.limit = Road.lerp(a[7], b[7], math.clamp(f, 0, 1))
	return a[5] == 1 and v.s >= track[1][1] and v.s <= track[#track][1]
end

function Traffic.new(g, seed)
	local d, p = g.d, g.p
	local count = 0
	for i, spec in d.fleet do
		local dir = if spec.role == "opposite" then -1 else 1
		local s = spec.start
		if dir < 0 and spec.entry == 0 and spec.speed > 0 and p.s > 0 then
			s = p.s + 35 + count * 48
			count += 1
		end
		local v = {
			s = s,
			path = spec.path,
			kind = spec.kind,
			role = spec.role,
			paint = spec.paint,
			dir = dir,
			hw = spec.wide / 2,
			hl = spec.long / 2,
			speed = if spec.entry > 0 then 0 else spec.speed,
			active = false,
			stop = 1,
			live = spec.entry == 0,
			brake = false,
		}
		position(d, v)
		g.actors[i] = v
	end
	g.actors.runner =
		{ active = false, cross = true, kind = "sedan", paint = "993f35", hw = 0.94, hl = 2.07, speed = 0 }
	for i = 1, 4 do
		g.actors["cross" .. i] = {
			active = false,
			cross = true,
			kind = if i == 2 then "suv" else "sedan",
			paint = ({ "e4e5e2", "53647a", "363d45", "b8a998" })[i],
			hw = 0.94,
			hl = 2.07,
			speed = 11,
		}
	end
	local st = g.state
	local profile = d.profiles[seed % #d.profiles + 1]
	st.brakeAfter, st.secondBrake, st.runAfter, st.reaction, st.afterWalk = table.unpack(profile)
	if st.secondBrake < 0 then
		st.secondBrake = math.huge
	end
	st.brakeCount = 0
	g.actors.runner.paint = ({ "adbbc2", "993f35", "9ea785" })[profile[6] - 1]
	st.danger = false
end

local function crossTraffic(g)
	local d, p = g.d, g.p
	local closest, which = math.huge, 0
	for k, l in d.lights do
		if #l.cross == 0 then
			continue
		end
		local delta = abs(l.at - p.s)
		if delta < closest then
			closest, which = delta, k
		end
	end
	local j = d.lights[which]
	for i = 1, 4 do
		local v = g.actors["cross" .. i]
		v.active = false
		if not j or closest > 160 then
			continue
		end
		local arm = j.cross[i]
		local t = (g.t + j.cycle) % 34
		-- Keep the crossing empty during the player's protected phase.
		if not arm or t < 23.75 or t >= 33.6 then
			continue
		end
		local s = (t - 26.7 - (i - 1) * 1.12) * v.speed
		if abs(s) > 39 then
			continue
		end
		v.x, v.y, v.z = arm[1] + arm[4] * s, arm[2] + arm[5] * s, arm[3] + arm[6] * s
		v.yaw = math.atan2(arm[4], -arm[6])
		v.active = true
	end
end

-- Only a clear gap with room to react can become a practice incident.
local function clearBehind(g)
	local p = g.p
	for i = 1, #g.d.fleet do
		local a = g.actors[i]
		if not a.active or a.dir < 0 then
			continue
		end
		local back = p.s - a.s
		if back < -3 or back > max(12, a.speed * 1.3 + 4) then
			continue
		end
		local _, lat = Road.project(g.d.points, a.s, a.x, a.z, 10)
		if abs(lat - p.side) < 2.25 then
			return false
		end
	end
	return true
end
local function tryBrake(g)
	local d, p, st = g.d, g.p, g.state
	local nextAt = if not st.braked then st.brakeAfter else max(st.braked + 550, st.secondBrake)
	if st.brakeCount >= 2 or p.s < nextAt or p.s >= d.brakeUntil then
		return
	end
	local best, dist = nil, 49
	for i = 1, #d.fleet do
		local a = g.actors[i]
		if not a.active or a.dir < 0 then
			continue
		end
		local gap = a.s - p.s
		if gap <= 0 or gap >= dist then
			continue
		end
		local _, lat = Road.project(d.points, a.s, a.x, a.z, 10)
		if abs(lat - p.side) < 2.1 then
			dist, best = gap, i
		end
	end
	if not best or best == st.lastBrake or dist < 17 then
		return
	end
	local lead = g.actors[best]
	if lead.brake or lead.speed < 7 or lead.indicator ~= 0 then
		return
	end
	if lead.role ~= "local" and lead.role ~= "slip" and lead.role ~= "exit" and lead.role ~= "surface" then
		return
	end
	local travel = lead.speed * lead.speed / 12.8
	local remaining = dist + travel - 4.25
	if remaining < p.speed * 1.35 + p.speed ^ 2 / 12.5 + 2 or remaining > p.speed * 4.6 then
		return
	end
	for _, s in { lead.s, lead.s + travel + 7 } do
		local x, _, z, a = Road.sample(d.tracks[lead.path], s)
		local _, lat = Road.project(d.points, s, x, z, 10)
		if a[5] == 0 or abs(lat - p.side) > 0.8 then
			return
		end
	end
	for _, j in d.junctions do
		if abs(j - p.s) < 21 and (not table.find(d.zebras, j) or p.s - j + 16 < st.afterWalk) then
			return
		end
		if lead.s > j - 40 - travel and lead.s < j + 23 then
			return
		end
	end
	if not clearBehind(g) then
		return
	end
	lead.emergency = g.t + max(lead.speed / 6.4 + 1.25, remaining / p.speed + 0.65)
	st.braked, st.recover, st.danger = p.s, lead.emergency + 4, true
	st.brakeCount += 1
	st.lastBrake = best
	g.events += 1
end

local ACROSS = 5.25
local function runnerPose(g)
	local v, s = g.actors.runner, g.state
	local x, y, z, yaw = Road.frame(g.d.points, s.runAt, s.runX)
	v.x, v.y, v.z = x + sin(yaw) * ACROSS, y, z - cos(yaw) * ACROSS
	v.yaw = yaw - math.pi / 2
end
local function incident(g, dt)
	local d, p, st = g.d, g.p, g.state
	local runner = g.actors.runner
	st.danger = (st.recover or 0) > g.t
	if not g.practice then
		return
	end
	if st.runAccel then
		if runner.active then
			runner.speed = min(12, runner.speed + dt * st.runAccel)
			st.runX -= runner.speed * dt
			runnerPose(g)
			if not st.clearedRun then
				st.clearX = min(st.clearX, p.side - 4.2)
				st.danger = true
				if st.runX < st.clearX then
					st.clearedRun = true
					st.recover = g.t + 4
				end
			end
			if st.runX < -52 then
				runner.active = false
			end
		end
	elseif not st.danger and p.s >= st.runAfter - 115 then
		if st.runAt and (p.s > st.runAt + 15 or p.s < st.runAt - 140) then
			runner.active = false
			st.runAt = nil
		end
		if not st.runAt then
			for i, l in d.lights do
				local ahead = l.at - p.s
				if
					not l.runner
					or l.at < st.runAfter
					or ahead > 115
					or ahead < 36
					or Road.phase(d, i, g.t) ~= 0
				then
					continue
				end
				st.runAt, st.runX, st.runId = l.at, 16.5, i
				runner.active, runner.speed, runner.brake = true, 0, true
				runnerPose(g)
				break
			end
		end
		if st.runAt and p.speed >= 7.5 and not p.brake then
			local gap = st.runAt + ACROSS - p.s
			local eta = gap / p.speed
			local cycle = (g.t + d.lights[st.runId].cycle) % 34
			local free = gap >= p.speed * 1.35 + p.speed ^ 2 / 12.5 + 5
				and eta >= 3.3
				and eta <= st.reaction
				and cycle + eta <= 19.7
			if free and clearBehind(g) then
				for i = 1, #d.fleet do
					local a = g.actors[i]
					if not a.active or a.dir < 0 or a.s < p.s or a.s > st.runAt + 11 then
						continue
					end
					local _, lat = Road.project(d.points, a.s, a.x, a.z, 10)
					if
						abs(lat - p.side) < 2.1 and a.s < p.s + gap * 0.75
						or lat > p.side + 2.1 and lat < 19.5 and a.s > st.runAt - 18
					then
						free = false
						break
					end
				end
				if free then
					local lateral = st.runX - p.side
					st.runAccel = 2 * lateral / (eta * eta)
					if st.runAccel * eta > 12 then
						st.runAccel = 72 / max(0.1, 12 * eta - lateral)
					end
					runner.brake = false
					st.clearX = p.side - 4.2
					st.danger = true
					g.events += 1
				end
			end
		end
	end
	if not st.danger and p.speed >= 7.5 and not p.brake then
		tryBrake(g)
	end
end

local function runnerClearance(g, v)
	local st = g.state
	if not st.runAccel or not g.actors.runner.active then
		return math.huge
	end
	local gap = (st.runAt + ACROSS - v.s) * v.dir - 2.54 - v.hl
	if gap < -0.03 or gap > 80 then
		return math.huge
	end
	local _, x = Road.project(g.d.points, v.s, v.x, v.z, 10)
	if x > st.runX + 3.6 then
		return math.huge
	end
	local free = max(st.runX - x - 3.2, 0)
	local speed = g.actors.runner.speed
	local eta = (math.sqrt(speed ^ 2 + 2 * st.runAccel * free) - speed) / st.runAccel
	if (gap + 5 + 2 * v.hl) / max(v.speed, 0.1) < eta then
		return math.huge
	end
	return max(0, gap)
end

-- Hold conflicting streams before the actual point of no return. Station
-- forecourt, the homebound bus taper and the through/turn conflicts share
-- the same approach check. Distances are relative to the exported junctions.
local function crossingClearance(g, v)
	local d, p, s = g.d, g.p, v.s
	local home = d.key == "Home"
	local gate = d.markers[7]
	if v.dir < 0 then
		local hold = if home then 7 else 6
		if
			s >= gate + hold
			and s < gate + 48
			and p.s < gate + 9
			and (p.s > gate - 9 or p.s > gate - 17 and p.speed > 2)
		then
			return s - gate - hold
		end
	end
	if v.role == "station_bus" and p.s < 5 and s < 44 then
		return 0
	end
	if home and (v.role == "bus_lane" or v.role == "local") then
		local bar = d.lights[d.arrow].bar
		local line = bar - 5.58
		if v.role == "bus_lane" and s > line - 62 and s <= line then
			local function conflict(a)
				return a.s < line + 33 and a.s > line - math.max(18, a.speed * 5 + 9)
			end
			if conflict(p) and math.abs(p.side) < 2.1 then
				return line - s
			end
			for i = 1, #d.fleet do
				local a = g.actors[i]
				if a.active and a.role == "local" and conflict(a) then
					return line - s
				end
			end
		elseif v.role == "local" and s > bar - 60 and s < bar - 3 then
			for i = 1, #d.fleet do
				local a = g.actors[i]
				if a.active and a.role == "bus_lane" and a.s > line and a.s < line + 33 then
					return bar - 3 - s
				end
			end
		end
	end
	local function occupied(lane, j, front, tail)
		for k = 1, #d.fleet do
			local a = g.actors[k]
			if not a.active or (a.role ~= lane and not (lane == "inner" and a.role == "bus_lane")) then
				continue
			end
			local dist = (j - a.s) * a.dir
			if dist > -tail and dist < max(14, a.speed * front + 8) then
				return true
			end
		end
		return false
	end
	if v.dir < 0 then
		local start = if home then 5 else 3
		local hold = if home then 14 else 10
		for k = start, start + 1 do
			local j = d.markers[k]
			if s >= j + hold and s < j + 56 then
				local other = if home
					then (if k == 5 then "park_road" else "shops")
					else (if k == 3 then "inner" else "adjacent")
				if occupied(other, j + 4, 4.9, 8) then
					return s - j - hold
				end
			end
		end
	elseif home and (v.role == "park_road" or v.role == "shops") then
		local j = d.markers[if v.role == "park_road" then 5 else 6]
		if s > j - 48 and s < j - 9 and occupied("opposite", j, 0, 11) then
			return j - 9 - s
		end
	elseif v.role == "humansia" then
		local j = d.markers[4]
		if s <= j - 16 and s > j - 50 and occupied("adjacent", j + 2, 4.5, 6) then
			return j - 16 - s
		end
	elseif v.role == "left" then
		local j = d.lights[8].at
		if s > j - 29 and s <= j - 6 and occupied("opposite", j + 2, 4.5, 6) then
			return j - 6 - s
		end
	end
	return math.huge
end

local function signalClearance(g, v, spec)
	local clear = min(crossingClearance(g, v), runnerClearance(g, v))
	for _, stop in spec.stops do
		local gap = (stop[2] - v.s) * v.dir - v.hl - 0.78
		if gap < -0.78 or gap > 68 then
			continue
		end
		local phase = Road.phase(g.d, stop[1], g.t)
		if spec.role == "humansia" and stop[1] > 0 and g.d.lights[stop[1]].at == g.d.markers[4] then
			local t = (g.t + g.d.lights[stop[1]].cycle) % 34
			phase = if t >= 23.5 and t < 30.5 then 0 else 2
		end
		if phase == 2 or phase == 1 and (v.speed < 1 or v.speed * v.speed <= 8 * gap) then
			clear = min(clear, max(0, gap))
		end
	end
	if spec.role == "station_bus" then
		clear = min(clear, max(0, 537 - v.s))
	end
	if spec.role == "bus_lane" then
		local stop = g.d.stops[v.stop]
		if stop then
			local gap = stop - v.s
			if gap < 0.12 then
				v.depart = v.depart or g.t + 5.5
				if g.t >= v.depart then
					v.stop += 1
					v.depart = nil
				else
					clear = 0
				end
			else
				clear = min(clear, gap)
			end
		end
	end
	return clear
end
local function leadGap(v, other)
	local dx, dz = other.x - v.x, other.z - v.z
	if abs(dx) > 72 or abs(dz) > 72 then
		return
	end
	local rx, rz = cos(v.yaw), sin(v.yaw)
	local along = dx * rz - dz * rx
	if along <= 0 or abs(dx * rx + dz * rz) > v.hw + other.hw + 0.20 or cos(v.yaw - other.yaw) < 0.65 then
		return
	end
	return max(0, along - v.hl - other.hl - 1.75)
end

local function follow(v, other, speed, clear)
	local gap = leadGap(v, other)
	if not gap then
		return speed, clear
	end
	local lead = max(0, other.speed)
	local safe = math.sqrt(lead ^ 2 + 6 * gap)
	local matching = max(0, lead + 0.55 * (gap - 1.12 * v.speed))
	return min(speed, safe, matching), min(clear, gap)
end
local function release(g, i, v, spec)
	if v.live then
		return true
	end
	if g.p.s < spec.entry or abs(g.p.s - v.s) > 252 or g.p.s > spec.entry + 48 and v.s - g.p.s < 80 then
		return false
	end
	for j = 1, #g.d.fleet do
		local a = g.actors[j]
		if j ~= i and a.active and abs(a.x - v.x) < 7 and abs(a.z - v.z) < 7 then
			return false
		end
	end
	if abs(g.p.x - v.x) < 6 and abs(g.p.z - v.z) < 6 then
		return false
	end
	v.live = true
	return true
end

local function pedestrians(g)
	for i, info in g.d.people do
		local k = "walk" .. i
		if abs(info.at - g.p.s) >= 80 or info.once and g.t >= info.period then
			g.actors[k] = nil
			continue
		end
		local a = g.actors[k]
		if not a then
			a = {
				kind = "walk",
				hw = 0.23,
				hl = 0.18,
				active = true,
				paint = info.color,
				height = info.height,
				phase = i * 0.87,
			}
			g.actors[k] = a
		end
		local t = g.t % info.period
		local x, y, z, b, c, f = Road.sample(info.frames, t)
		a.x, a.y, a.z = x, y, z
		a.yaw = if f < 0.5 then b[5] else c[5]
		a.speed = math.sqrt((b[2] - c[2]) ^ 2 + (b[4] - c[4]) ^ 2) / (c[1] - b[1])
	end
end

function Traffic.step(g, dt)
	pedestrians(g)
	local d, p = g.d, g.p
	crossTraffic(g)
	incident(g, dt)
	for i, spec in d.fleet do
		local v = g.actors[i]
		local diff = v.s - p.s
		if spec.speed == 0 then
			v.active = abs(diff) < 222
			v.brake = v.dir == -1
			continue
		end
		if v.dir == -1 and spec.entry == 0 and diff < -144 then
			local last = p.s + 176
			for j = 1, #d.fleet do
				local a = g.actors[j]
				if a.dir < 0 and a.speed > 0 and d.fleet[j].entry == 0 then
					last = max(last, a.s + 41)
				end
			end
			v.s, v.speed, v.active = last, spec.speed, false
			diff = v.s - p.s
		end
		if abs(diff) > (if v.active then 315 else 252) then
			v.active = false
			if v.dir == -1 and v.live then
				v.s -= spec.speed * dt
			end
			continue
		end
		if not release(g, i, v, spec) then
			continue
		end
		v.active = position(d, v)
		if not v.active then
			if v.dir == -1 or spec.role == "adjacent" then
				v.s += v.dir * dt * spec.speed
			end
			continue
		end
		local clearance = signalClearance(g, v, spec)
		local target = min(v.limit, math.sqrt(6 * clearance))
		for j = 1, #d.fleet do
			local a = g.actors[j]
			if i == j or not a.active or a.dir ~= v.dir or abs(v.s - a.s) > 80 then
				continue
			end
			target, clearance = follow(v, a, target, clearance)
		end
		if v.dir > 0 then
			target, clearance = follow(v, p, target, clearance)
		end
		if v.emergency and g.t < v.emergency then
			target = 0
		end
		local old = v.speed
		local speed = Road.approach(old, target, dt * (if old > target then 6.4 else spec.accel))
		local delta = min(clearance, dt * speed)
		v.brake = speed < old - 0.015 or speed < 0.15
		v.speed = if clearance <= 0.001 then 0 else speed
		if delta > 0 then
			-- Convert arc length to the actor's own distance on bends.
			local x, y, z = Road.sample(d.tracks[v.path], v.s + v.dir * 0.65)
			local factor = math.clamp(
				0.65 / math.max(0.01, math.sqrt((x - v.x) ^ 2 + (y - v.y) ^ 2 + (z - v.z) ^ 2)),
				0.45,
				1.8
			)
			v.s += v.dir * min(clearance, delta * factor)
			position(d, v)
		end
	end
end
return Traffic
