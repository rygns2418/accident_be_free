local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Road = require("../src/Road")
local Driver = require("../src/Driver")
local Rules = require("../src/Rules")
local Session = require("../src/Session")
local dt = 1 / 60
local function load(name)
	return serde.decode("json", fs.readFile(".work/" .. name .. ".route"))
end
local function failWith(g, reason)
	assert(
		g.result and not g.result.ok and g.result.title == reason,
		"expected " .. reason .. ", got " .. tostring(g.result and g.result.title)
	)
end
local function input(g, keys, count)
	for _ = 1, count do
		g:step(keys, dt)
	end
end
local function followCenter(d)
	local track = d.points or d.ramp
	local p = Session.new(d, false, 0, 1).p
	for s = 0, track[#track][1], 0.25 do
		p.x, p.y, p.z, p.yaw = Road.frame(track, s)
		p.s, p.side = s, 0
		assert(not Road.hit(d, p, {}), d.key .. " centre blocked at " .. s)
		if d.points then
			assert(not Road.inBus(d, p), "reserved lane on centre line at " .. s)
		end
	end
end
local function reserved(d)
	for _, band in d.busSpans do
		local a, b = band[1], band[2]
		assert(not Road.busEdge(d, a - 0.025) and not Road.busEdge(d, b + 0.025))
		assert(Road.busEdge(d, a + 0.025) and Road.busEdge(d, b - 0.025))
		local s = (a + b) / 2
		local edge = Road.busEdge(d, s)
		for _, practice in { true, false } do
			local g = Session.new(d, practice, s, 3)
			local p = g.p
			-- A taper can move the paint by 40 cm between the axles. Clear
			-- the widest point underneath either bumper, not just the centre.
			local outer = math.max(edge, Road.busEdge(d, s + 2.2), Road.busEdge(d, s - 2.2))
			p.x, p.y, p.z, p.yaw = Road.frame(d.points, s, outer + 1.15)
			Driver.project(p, d)
			assert(not Road.inBus(d, p), "false positive on general lane")
			if outer - edge > 0.32 then
				p.x, p.y, p.z, p.yaw = Road.frame(d.points, s, edge + 1.15)
				Driver.project(p, d)
				assert(Road.inBus(d, p), "rear corner missed the taper")
			end
			p.x, p.y, p.z, p.yaw = Road.frame(d.points, s, edge + 0.82)
			Driver.project(p, d)
			g:step({}, dt)
			failWith(g, "버스전용차로 침범")
			assert(g.ticks == 1)
		end
	end
end
local function turns(d)
	for _, v in d.turns do
		local s, side = v[1], v[2]
		for _, practice in { true, false } do
			local g = Session.new(d, practice, s, 1)
			Rules.course(g, s - 0.1, 0, dt)
			if practice then
				failWith(g, "방향지시등 미사용")
			else
				assert(not g.result)
			end
		end
		local g = Session.new(d, true, s, 1)
		g:signal(side)
		g.p.left = if side > 0 then 2 else 0
		Rules.course(g, s - 0.1, 0, dt)
		failWith(g, if side > 0 then "우측 미확인" else "좌측 미확인")
		if side > 0 then
			local h = Session.new(d, true, s, 1)
			h:signal(1)
			h.p.right = 2
			Rules.course(h, s - 0.1, 0, dt)
			failWith(h, "좌측 미확인")
		end
	end
end
for _, name in { "Station", "Home" } do
	local d = load(name)
	followCenter(d)
	reserved(d)
	turns(d)
	for _, cp in d.checkpoints do
		local g = Session.new(d, false, cp[1], 1)
		input(g, {}, 60)
		assert(not g.result and g.contacts == 0 and math.abs(g.p.s - cp[1]) < 0.04, cp[2])
	end
	local g = Session.new(d, true, 201, 1)
	g.p.speed = (g.limit + 5) / 3.6
	for _ = 1, 120 do
		Rules.course(g, g.p.s, 0, dt)
	end
	assert(not g.result and g.p.over == 0)
	g.p.speed = (g.limit + 7) / 3.6
	for _ = 1, 89 do
		Rules.course(g, g.p.s, 0, dt)
	end
	assert(not g.result)
	Rules.course(g, g.p.s, 0, dt)
	failWith(g, "제한속도 초과")
	local lane = if name == "Station" then -1.8 else 1.8
	local side = math.sign(lane)
	for _, missing in { "indicator", "check", "none" } do
		local w = Session.new(d, true, 200, 1)
		w.actors = {}
		if missing ~= "indicator" then
			w:signal(side)
		end
		if missing == "none" then
			w.p.left, w.p.right = 4, 4
		end
		w.p.side = lane + 0.01 * side
		Rules.course(w, 199.9, lane - 0.01 * side, dt)
		if missing == "indicator" then
			failWith(w, "방향지시등 미사용")
		elseif missing == "check" then
			failWith(w, if side < 0 then "좌측 미확인" else "우측 미확인")
		else
			assert(not w.result and w.p.left == 0 and w.p.right == 0)
		end
	end
	local slow = Session.new(d, true, 200, 1)
	slow.actors = {}
	for _ = 1, 550 do
		Rules.course(slow, slow.p.s, 0, dt)
	end
	failWith(slow, "주행 속도 부족")
	for _, practice in { false, true } do
		local light = d.lights[1]
		local f = Session.new(d, practice, light.bar - 2.05, 1)
		f.t = (25 - light.cycle) % 34
		Rules.course(f, f.p.s - 0.02, 0, dt)
		assert(f.violations == 1)
		if practice then
			failWith(f, "신호 위반")
		else
			assert(not f.result)
		end
	end
	local f = Session.new(d, false, 200, 1)
	f.actors.dummy = {
		active = true,
		x = f.p.x,
		y = f.p.y,
		z = f.p.z,
		hw = 0.94,
		hl = 2.05,
		kind = "sedan",
		speed = 0,
		yaw = f.p.yaw,
	}
	f:step({}, dt)
	assert(not f.result and f.contacts == 1 and f.p.shake > 0)
	f.actors.dummy = nil
	input(f, { stop = true }, 36)
	assert(f.p.speed < 0 and f.p.s < 200, "free drive cannot reverse after contact")
	print(name, "centre, stops, bus lanes, signs, speed, glances and gears OK")
end
followCenter(load("Ramp"))
local straight = load("School")
local p = Driver.new(straight, 0)
Driver.signal(p, 1)
for i = 1, 80 do
	Driver.step(p, straight, { turn = if i < 6 then 1 else 0 }, i * dt, dt)
end
assert(p.signal == 1, "a tap cancelled the indicator")
for i = 1, 50 do
	Driver.step(p, straight, { turn = 1 }, i * dt, dt)
end
assert(p.signal == 1, "indicator cancelled while steering")
for i = 1, 60 do
	Driver.step(p, straight, {}, i * dt, dt)
end
assert(p.signal == 0 and p.auto == 1 and p.grace > 0, "wheel return did not cancel")
for i = 1, 6 do
	Driver.step(p, straight, { look = 1 }, i * dt, dt)
end
assert(p.right == 0, "casual tap counted as a proper glance")
for i = 1, 15 do
	Driver.step(p, straight, { look = 1 }, i * dt, dt)
end
assert(p.right == 4)
for i = 1, 260 do
	Driver.step(p, straight, { gas = true }, i * dt, dt)
end
assert(p.right == 0 and p.speed * 3.6 > 40 and p.gear > 2, "artificial cap or stale check")
local third = Session.new(load("ThirdLane"), false, 0, 2)
assert(math.abs(third.p.speed * 3.6 - 60) < 0.001)
input(third, {}, 114)
assert(not third.state.seen and not third.state.braked)
input(third, { look = 1 }, 29)
assert(
	third.state.seen and third.state.braked and math.abs(third.state.braked - third.state.seen - 0.3) < 0.001
)
local t = third.t
third:rewind(0.6)
assert(third.t < t - 0.5 and not third.state.seen and not third.state.braked)
input(third, {}, 75)
assert(not third.state.braked, "rewind retained a future hazard")
local crossing = Session.new(load("Crossing"), false, 0, 1)
input(crossing, {}, 410)
assert(crossing.result and not crossing.result.ok, "drove straight through pedestrians")
print("Ramp centre, indicator, side checks, uncapped acceleration, crossing, lead brake and rewind OK")
