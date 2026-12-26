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
	local peak = 0
	local function at(s, used, stopped)
		local x, z = nav:point(s)
		nav:update({ s = s, x = x, z = z }, { used = used, stopped = stopped })
		close(nav.s, s)
		assert(nav.distance >= 0 and nav.symbol and nav.place and nav.action)
		peak = math.max(peak, #nav.branches)
		if nav.nextAction then
			assert(nav.nextDistance >= 0 and nav.nextSymbol and nav.nextPlace)
		else
			assert(not (nav.nextDistance or nav.nextSymbol or nav.nextPlace))
		end
	end
	local function hasRoad(width)
		for _, line in nav.branches do
			if line[5] == width then
				return true
			end
		end
		return false
	end
	local sx, sz = nav:point(-22)
	local gx, gz = nav:point(nav.length + 90)
	close(sx, d.start[1])
	close(sz, d.start[3])
	close(gx, d.goal[1])
	close(gz, d.goal[3])
	for s = 0, nav.length, 3 do
		at(s, key ~= "ThirdLane" or s > 80, s >= 53)
	end
	at(nav.length, true, true)
	close(nav.distance, 0)
	assert(not nav.nextAction)
	if d.length then
		assert(nav.symbol == "P" and nav.action == "정차")
		assert(#d.mapRoads > 10)
		for i, cue in d.signs do
			at(cue[1], false)
			assert(nav.symbol == cue[4] and nav.place == cue[2])
			close(nav.distance, cue[5] - cue[1])
			local following = d.signs[i + 1]
			if following then
				assert(nav.nextSymbol == following[4] and nav.nextPlace == following[2])
				close(nav.nextDistance, following[5] - cue[5])
			else
				assert(not nav.nextAction)
			end
		end
		for _, road in d.roads do
			at(road[1], false)
			assert(nav.laneHint == road[2])
		end
		for _, group in d.mapRoads do
			assert(group[1] < group[2] and #group[3] > 0)
			for _, line in group[3] do
				local span = math.sqrt((line[3] - line[1]) ^ 2 + (line[4] - line[2]) ^ 2)
				assert(span > 0 and span <= 106.001)
				assert(line[5] >= 8 and line[5] <= 11)
			end
		end
		assert(#d.prompts == #d.promptAdvance)
		assert(d.prompts[1][2] == "chime" and d.promptAdvance[1] == 0)
		for i, prompt in d.prompts do
			if i > 1 then
				assert(prompt[1] > d.prompts[i - 1][1])
			end
			if string.find(prompt[2], "300") then
				assert(d.promptAdvance[i] == 0)
			end
		end
		-- Seek forward and backward through the service road, forks and
		-- pedestrian-only signals. There must be no stale streets or cues.
		if key == "Station" then
			assert(#d.prompts == 10 and d.promptAdvance[3] == 52)
			at(3375)
			assert(hasRoad(8) and hasRoad(10) and nav.laneHint == "파란색 유도선")
			at(166)
			assert(#nav.branches == 0)
			at(2942)
			assert(hasRoad(9) and hasRoad(10) and not hasRoad(8))
			at(368)
			assert(#nav.branches == 1 and hasRoad(8))
			at(1200)
			assert(nav.nextAction == "우측 지상 차로" and nav.nextDistance == 0)
		else
			assert(#d.prompts == 11 and d.promptAdvance[6] == 46)
			at(850)
			assert(nav.laneHint == "분홍색 유도선")
			at(1476)
			assert(hasRoad(8) and not hasRoad(9) and not hasRoad(10))
			at(562)
			assert(#nav.branches == 0)
			at(2778)
			assert(hasRoad(8) and hasRoad(11))
		end
	elseif key == "ThirdLane" then
		local rightX, rightZ = nav:point(44 + math.sqrt(14 ^ 2 + 4.28 ^ 2))
		close(rightX, 4.28)
		close(rightZ, 54)
		at(84, true)
		assert(nav.action == "우회전" and not nav.nextAction)
		at(0, false)
		assert(nav.action == "차로 변경" and nav.nextAction == "우회전")
		close(nav.distance, 90)
		close(nav.nextDistance, 35.1)
	elseif key == "Ramp" then
		at(d.yieldAt - 2.06, true)
		assert(nav.action == "본선 합류" and nav.place == "본선 차량 주의")
		close(nav.distance, 0)
	elseif key == "Alley" or key == "Crossing" then
		if key == "Crossing" then
			at(0, true)
			assert(nav.action == "일시정지" and nav.nextAction == "우회전")
			close(nav.distance, 53.44)
			close(nav.nextDistance, 10.25)
			at(53, true, true)
			close(nav.distance, 10.69)
		else
			at(0, true)
			close(nav.distance, 23.74)
		end
		assert(nav.action == "우회전")
		assert(not nav.nextAction)
	else
		at(0, true)
		assert(nav.action == "직진")
		close(nav.distance, sz - gz)
	end
	print(key, nav.length, "m", peak, "peak road segments")
end
