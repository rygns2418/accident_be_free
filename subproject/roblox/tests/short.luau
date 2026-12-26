-- Reproduce the Godot input scenarios at 60 Hz without teleporting the driver.
local fs = if not script then require("@lune/fs") else nil
local serde = if not script then require("@lune/serde") else nil
local Session = require(if script then script.Parent.Drive.Session else "../src/Session")
local Road = require(if script then script.Parent.Drive.Road else "../src/Road")
local args = if script then {} else require("@lune/process").args
local function target(p, x, z)
	local rx, rz = x - p.x, z - p.z
	local lateral = rx * math.cos(p.yaw) + rz * math.sin(p.yaw)
	local cap = math.min(
		math.atan(2.85 * 0.204 / (1 + 0.037 * p.speed)),
		math.atan(2.85 * 9 / math.max(1, p.speed ^ 2))
	)
	local ratio = math.clamp(math.atan(2.85 * 2 * lateral / math.max(0.1, rx ^ 2 + rz ^ 2)) / cap, -1, 1)
	return math.sign(ratio) * (math.sqrt(0.85 ^ 2 + 0.6 * math.abs(ratio)) - 0.85) / 0.3
end
local function turn(p, lane, z, r)
	local nextZ = z + r
	local center = lane + r
	local look = 3.8
	if p.z >= nextZ + look then
		return target(p, lane, p.z - look)
	end
	if p.x >= center then
		return target(p, p.x + look, z)
	end
	local arc = if p.z > nextZ then nextZ - p.z else math.atan2(nextZ - p.z, center - p.x) * r
	arc += look
	if arc >= r * math.pi / 2 then
		return target(p, center + arc - r * math.pi / 2, z)
	end
	return target(p, center - r * math.cos(arc / r), nextZ - r * math.sin(arc / r))
end
local function check(t)
	return if t < 0.38 then -1 elseif t < 0.82 then 1 else 0
end
local function drive(d, omit, session, onStep)
	local key = d.key
	local g = session or Session.new(d, false, 0, 1)
	local scan, laneStart, waiting = nil, nil, true
	if key == "ThirdLane" and omit ~= "lane" then
		g:signal(1)
	end
	for i = 1, 3000 do
		local p, a, t, s = g.p, g.actors, g.t, g.state
		local speed, brake, stop, look, steer = 4.8, false, false, 0, 0
		local v, z = p.speed, p.z
		if key == "Alley" then
			if not scan then
				speed = 4.5
				brake = z <= 10
				look = if z < 12 then -1 else 0
				if s.seen and a.yellow.x > 5.25 and v == 0 then
					scan = t + (if omit == "left" then 4.25 else 0)
					if omit ~= "signal" then
						g:signal(1)
					end
				end
			else
				steer = turn(p, 0, d.goal[3], 7.1)
				brake = t - scan < 0.68 or (s.turnAt and t - s.turnAt > 0.28 and s.red)
				if t >= scan and t - scan < 0.40 then
					look = 1
				end
			end
		elseif key == "Crossing" then
			if not scan then
				speed = 10.8
				brake = z < 15.2
				if s.cleared and s.stopped and v == 0 then
					scan = t
					if omit ~= "signal" then
						g:signal(1)
					end
				end
			else
				brake = t - scan < 0.93
				look = check(t - scan)
				steer = turn(p, 0, d.goal[3], 7.1)
			end
		elseif key == "ThirdLane" then
			if not s.passed then
				speed = if z > 78 then 11.8 else 0
				stop = z > 78 and v > 12.2
				if z <= 78 and (not s.seen or t - s.seen < 0.28 or t - s.seen > 0.90) then
					look = 1
				end
			else
				laneStart = laneStart or z
				speed = if z > 0 then 7.5 else 4.8
				if z > 20 then
					steer = target(p, 4.28 * Road.smooth(0, 14, laneStart - z + 3.8), z - 3.8)
				else
					steer = turn(p, 4.28, d.goal[3], 7.1)
				end
				if z < 8 and not scan then
					assert(s.used and p.signal == 0, "lane signal should cancel on wheel return")
					scan = t
					if omit ~= "signal" then
						g:signal(1)
					end
				end
				if scan then
					look = check(t - scan)
				end
			end
		elseif key == "Ramp" then
			speed = if z > 9.5 then 6.8 else 4.4
			if z < 3.1 and waiting then
				waiting = not (s.clock >= 12.7 and s.clock < 16)
				brake = waiting
			end
			if not waiting then
				speed = if p.x < 24 then 5.8 else 9.5
			end
			local x, _, nextZ = Road.sample(d.ramp, p.s + 3.8)
			steer = target(p, x, nextZ)
		elseif key == "Night" then
			speed = 14.6
			if s.launch and t - s.launch > 0.33 and not (s.cleared and s.yielded) then
				brake = true
				if not p.hazard and omit ~= "hazard" then
					g:signal(0)
				end
			elseif s.cleared and p.hazard then
				g:signal(0)
			end
		elseif key == "School" then
			speed = 8.1
			if z < 51 and not s.cleared then
				speed = 3.1
				stop = v > 3.46
				brake = a.bike6.active
			end
		end
		if scan and ((omit == "left" and look == -1) or (omit == "right" and look == 1)) then
			look = 0
		end
		g:step({
			gas = not brake and not stop and v < speed,
			hard = brake,
			stop = stop,
			look = look,
			turn = steer,
		}, 1 / 60)
		if onStep then
			onStep(g, i)
		end
		if args[3] == "debug" and i % 30 == 0 then
			print(
				string.format("%.2f  x %.2f z %.2f v %.2f  yaw %.2f  turn %.2f", t, p.x, p.z, v, p.yaw, steer),
				p.signal,
				look,
				s.clock,
				s.red,
				s.seen,
				s.braked
			)
		end
		if g.result then
			break
		end
	end
	print(
		key,
		omit or "normal",
		math.floor(g.t * 100) / 100,
		math.round(g.p.x * 10) / 10,
		math.round(g.p.z * 10) / 10,
		g.result and g.result.title
	)
	if omit then
		local titles = {
			lane = "방향지시등 미사용",
			signal = "방향지시등 미사용",
			left = "좌측 미확인",
			right = "우측 미확인",
			hazard = "뒤차 추돌",
		}
		return g.result and not g.result.ok and g.result.title == titles[omit]
	end
	if key == "Ramp" then
		assert(
			g.p.turn == 0 and g.p.left == 0 and g.p.right == 0 and g.p.signal == 0,
			"ramp follows its own lane"
		)
	end
	if not (g.result and g.result.ok) and args[3] == "debug" then
		print(g.state, g.p)
	end
	return g.result and g.result.ok and g.contacts == 0
end
if script then
	return drive
end
local failed = 0
for _, key in
	(if args[1] then { args[1] } else { "Alley", "ThirdLane", "Ramp", "Night", "School", "Crossing" })
do
	local d = serde.decode("json", fs.readFile(".work/" .. key .. ".route"))
	local function run(omit)
		if not drive(d, omit) then
			failed += 1
		end
	end
	if args[2] and args[2] ~= "normal" then
		run(args[2])
		continue
	end
	run(nil)
	if args[1] then
		continue
	end
	if key == "ThirdLane" then
		run("lane")
	end
	if key == "Night" then
		run("hazard")
	end
	if key == "Alley" or key == "ThirdLane" or key == "Crossing" then
		for _, reason in { "signal", "left", "right" } do
			run(reason)
		end
	end
end
assert(failed == 0, tostring(failed) .. " short scenarios did not match")
