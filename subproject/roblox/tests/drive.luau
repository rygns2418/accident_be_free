-- Closed-loop drive, using only steering, pedals, signals and the two side looks.
local fs = if not script then require("@lune/fs") else nil
local serde = if not script then require("@lune/serde") else nil
local Session = require(if script then script.Parent.Drive.Session else "../src/Session")
local Road = require(if script then script.Parent.Drive.Road else "../src/Road")
local function steer(p, points)
	local x, _, z = Road.sample(points, p.s + 3.55)
	local rx, rz = x - p.x, z - p.z
	local lateral = rx * math.cos(p.yaw) + rz * math.sin(p.yaw)
	local lock =
		math.min(math.rad(32) / (1 + 0.013 * p.speed ^ 2), math.atan(2.85 * 9 / math.max(1, p.speed ^ 2)))
	local ratio = math.clamp(math.atan(2.85 * 2 * lateral / math.max(0.1, rx ^ 2 + rz ^ 2)) / lock, -1, 1)
	return math.sign(ratio) * (math.sqrt(0.62 ^ 2 + 4 * 0.38 * math.abs(ratio)) - 0.62) / 0.76
end

local function drive(key, practice, seed, session, onStep)
	local d = if session then session.d else serde.decode("json", fs.readFile(".work/" .. key .. ".route"))
	local g = session or Session.new(d, practice, 0, seed)
	local sent, checked = {}, {}
	local reacted, scanned = -1, -10
	local slowest = 0
	local events = 0
	for step = 1, 50000 do
		if g.result then
			break
		end
		local p = g.p
		local s, v = p.s, p.speed
		local goal = math.min(48, g.limit) / 3.6
		for _, zone in d.zones do
			local gap = zone[1] - s
			if gap > 0 and gap < 70 then
				goal = math.min(goal, math.sqrt((zone[2] / 3.6) ^ 2 + 3.8 * math.max(0, gap - 8)))
			end
		end
		if s > d.length - 160 then
			goal = math.min(goal, 7.4)
		end
		if s < d.markers[if key == "Station" then 2 else 1] + 12 then
			goal = 6
		end
		local look = 0
		for i, turn in d.turns do
			local ahead = turn[3] - s
			if ahead >= 46 or ahead < -13 then
				continue
			end
			goal = math.min(goal, if i == 1 then 3.7 else 4.45)
			local side = turn[2]
			if not sent[i] then
				if p.signal ~= side then
					g:signal(side)
				end
				sent[i] = s
			end
			if turn[1] > s and turn[1] - s < 12 and v > 0.8 then
				if g.t - scanned >= 2.6 then
					scanned = g.t
				end
				local t = g.t - scanned
				if t < 0.32 then
					look = -1
				elseif side > 0 and t >= 0.55 and t < 0.9 then
					look = 1
				end
				if p.left > 0 and (side < 0 or p.right > 0) then
					checked[i] = true
				end
			end
		end
		for i, l in d.lights do
			local gap = l.bar - s - 4
			if gap >= -1 and gap <= 68 and Road.phase(d, i, g.t) ~= 0 then
				goal = math.min(goal, math.sqrt(math.max(0, gap) * 5))
			end
		end
		local crossing = false
		for _, a in g.actors do
			if not a.active then
				continue
			end
			if a.s and a.dir == 1 and a.s - s > 0 and a.s - s < 55 then
				local _, x = Road.project(d.points, a.s, a.x, a.z, 12)
				if math.abs(x) < 2.1 then
					goal = math.min(
						goal,
						math.sqrt(math.max(a.s - s - 10, 0) * 4.5 + math.min(v, a.speed) ^ 2 * 0.55)
					)
				end
			end
			if a.speed > 0.3 and math.abs(math.sin(a.yaw - p.axis)) > 0.92 then
				local x, z = a.x - p.x, a.z - p.z
				local ahead = x * math.sin(p.axis) - z * math.cos(p.axis)
				local lat = x * math.cos(p.axis) + z * math.sin(p.axis)
				if ahead > 0 and ahead < 65 and math.abs(lat) < 16 and lat * math.sin(a.yaw - p.axis) < 3 then
					crossing = true
					if reacted < 0 then
						reacted = g.t
					end
					if g.t - reacted > 0.7 then
						goal = math.min(goal, math.sqrt(math.max(ahead - 10, 0) * 4))
					end
				end
			end
		end
		if not crossing then
			reacted = -1
		end
		goal = math.min(goal, math.sqrt(math.max(d.length - s - 1.2, 0) * 4))
		g:step({
			gas = v < goal - 0.08,
			stop = v > 0 and (v > goal + 0.25 or goal < 0.6 or s > d.length - 3.9),
			turn = steer(p, d.points),
			look = look,
		}, 1 / 60)
		if onStep then
			onStep(g, step)
		end
		slowest = math.max(slowest, p.slow)
		if g.events ~= events then
			events = g.events
			print(
				key,
				"event",
				events,
				math.floor(s),
				math.floor(v * 3.6),
				g.state.runAt,
				g.state.runAccel,
				g.state.brakeCount
			)
		end
		if step % 6000 == 0 then
			print(key, step, math.floor(s), math.floor(g.t), slowest)
		end
	end
	print(
		key,
		practice,
		"result",
		g.result and g.result.title,
		g.p.s,
		g.t,
		g.events,
		g.contacts,
		g.violations,
		#sent,
		#checked
	)
	if not (g.result and g.result.ok) then
		for name, a in g.actors do
			if a.active and (a.x - g.p.x) ^ 2 + (a.z - g.p.z) ^ 2 < 410 then
				print(name, a.role, a.x, a.z, a.speed, a.s)
			end
		end
		print("driver", g.p.x, g.p.z, g.p.speed, g.p.s, g.p.side)
	end
	assert(
		g.result and g.result.ok and #sent == 5 and #checked == 5 and g.violations == 0 and g.contacts == 0
	)
	if not practice then
		assert(g.events == 0)
	elseif seed == 1 then
		assert(g.state.runAccel and g.state.brakeCount >= 1)
	end
end
if script then
	return drive
end
local args = require("@lune/process").args
if args[1] then
	drive(args[1], args[2] ~= "free", tonumber(args[3]) or 1)
else
	for _, name in { "Station", "Home" } do
		drive(name, true, 1)
	end
end
