-- Run from subproject/roblox with .work/bin/lune run tests/guidance.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Guidance = require("../src/Guidance")

local function close(a, b)
	assert(math.abs(a - b) < 0.001, tostring(a) .. " expected " .. tostring(b))
end

for _, key in { "Station", "Home", "Alley", "ThirdLane", "Ramp", "Night", "School", "Crossing" } do
	local d = serde.decode("json", fs.readFile(".work/" .. key .. ".route"))
	local nav = Guidance.new(d)
	local function at(s, used)
		local x, z = nav:point(s)
		nav:update({ s = s, x = x, z = z }, { used = used })
		close(nav.s, s)
		assert(nav.distance >= 0 and nav.symbol and nav.place and nav.action)
	end
	local sx, sz = nav:point(-22)
	local gx, gz = nav:point(nav.length + 90)
	close(sx, d.start[1])
	close(sz, d.start[3])
	close(gx, d.goal[1])
	close(gz, d.goal[3])
	for s = 0, nav.length, 3 do
		at(s, key ~= "ThirdLane" or s > 80)
	end
	at(nav.length, true)
	close(nav.distance, 0)
	if d.length then
		assert(nav.symbol == "P" and nav.action == "정차")
		assert(#nav.branches > 10)
		for _, cue in d.signs do
			at(cue[1], false)
			assert(nav.symbol == cue[4] and nav.place == cue[2])
			close(nav.distance, cue[5] - cue[1])
		end
		for _, line in nav.branches do
			local span = math.sqrt((line[3] - line[1]) ^ 2 + (line[4] - line[2]) ^ 2)
			assert(span > 0 and span <= 106.001)
		end
	elseif key == "ThirdLane" then
		at(84, true)
		assert(nav.action == "우회전")
		at(0, false)
		assert(nav.action == "차로 변경")
		close(nav.distance, 90)
	elseif key == "Ramp" then
		at(d.yieldAt - 2.06, true)
		assert(nav.action == "본선 합류" and nav.place == "본선 차량 주의")
		close(nav.distance, 0)
	elseif key == "Alley" or key == "Crossing" then
		at(0, true)
		assert(nav.action == "우회전")
		close(nav.distance, if key == "Alley" then 23.74 else 63.69)
	else
		at(0, true)
		assert(nav.action == "직진")
		close(nav.distance, sz - gz)
	end
	print(key, nav.length, "m", #nav.branches, "branches")
end
