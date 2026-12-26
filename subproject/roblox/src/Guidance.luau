-- Map geometry and turn cues in the same local metres as Driver. Never use a
-- global distance counter: restarting at a checkpoint, reversing and rewinding
-- must all put the cue back at the position represented by the current frame.
local Road = require(if script then script.Parent.Road else "./Road")
local Guidance = {}
Guidance.__index = Guidance

local function branch(lines, x1, z1, x2, z2)
	table.insert(lines, { x1, z1, x2, z2 })
end

local function courseBranches(d, lines)
	local turns, signals = {}, {}
	for _, turn in d.turns do
		turns[turn[3]] = true
	end
	for _, light in d.lights do
		signals[light.at] = #light.cross > 0
	end
	for _, j in d.junctions do
		-- A pedestrian signal alone doesn't imply a cross street. At a
		-- turn, take the approach bearing before the road starts curving.
		if signals[j] == false and not turns[j] then
			continue
		end
		local x, _, z, yaw = Road.frame(d.points, j - 16)
		local a, b = math.cos(yaw), math.sin(yaw)
		x, z = x + b * 17, z - a * 17
		branch(lines, x - 53 * a, z - 53 * b, x + 53 * a, z + 53 * b)
		if turns[j] and j ~= d.markers[1] then
			branch(lines, x, z, x + 54 * b, z - 54 * a)
		end
	end
	-- These three secondary roads are baked into the traffic tracks.
	-- Use their final active indicator stretch, not the extrapolated track
	-- after cars have despawned or the long shared approach.
	local wanted = { slip = true, exit = true, surface = true }
	for _, spec in d.fleet do
		if not wanted[spec.role] then
			continue
		end
		wanted[spec.role] = nil
		local track = d.tracks[spec.path]
		local last = #track
		while last > 1 and track[last][5] == 0 do
			last -= 1
		end
		local first = last
		while first > 1 and track[first - 1][6] ~= 0 and track[first - 1][5] == 1 do
			first -= 1
		end
		local finish = track[last][1]
		for s = track[first][1], finish - 0.01, 7 do
			local x, _, z = Road.sample(track, s)
			local tx, _, tz = Road.sample(track, math.min(finish, s + 7))
			branch(lines, x, z, tx, tz)
		end
	end
end

local function shortPath(d, lines)
	local x, z = d.start[1], d.start[3]
	local gx, gz = d.goal[1], d.goal[3]
	if d.ramp then
		branch(lines, -60, gz, gx, gz)
		branch(lines, x, z, x, d.left[1][4])
		return d.ramp
	end
	local path = { { 0, x, 0, z } }
	local function add(px, pz)
		local prev = path[#path]
		local distance = math.sqrt((px - prev[2]) ^ 2 + (pz - prev[4]) ^ 2)
		table.insert(path, { prev[1] + distance, px, 0, pz })
	end
	if #d.entry > 0 then
		branch(lines, -53, gz, gx, gz)
		if d.key ~= "Alley" then
			branch(lines, x, z, x, gz - 53)
		end
		if d.key == "ThirdLane" then
			-- Move into the lane used by Lessons.blue while the separator is
			-- still dashed. This is a map path, not an instruction to cut in.
			for i = 0, 12 do
				add(Road.lerp(x, 4.28, Road.smooth(0, 12, i)), 58 - i * 2)
			end
			x = 4.28
		end
		-- Tangent arc from the approach lane to the outbound goal lane,
		-- matching the drivable right-turn radius in the short scenarios.
		local radius = 7.1
		for i = 0, 12 do
			local t = i * math.pi / 24
			add(x + radius * (1 - math.cos(t)), gz + radius * (1 - math.sin(t)))
		end
	end
	add(gx, gz)
	return path
end

function Guidance.new(d)
	local self = setmetatable({ d = d, branches = {}, s = 0 }, Guidance)
	if d.length then
		self.path = d.points
		courseBranches(d, self.branches)
	else
		self.path = shortPath(d, self.branches)
	end
	self.length = self.path[#self.path][1]
	return self
end

function Guidance:point(s)
	local x, _, z = Road.sample(self.path, math.clamp(s, 0, self.length))
	return x, z
end

function Guidance:update(p, state)
	local d = self.d
	if d.length or d.ramp then
		self.s = math.clamp(p.s, 0, self.length)
	else
		-- The short paths have few vertices and uneven spacing. Search all
		-- segments, including the other side of a turn after a replay seek.
		self.s = Road.project(self.path, 0, p.x, p.z, #self.path)
	end
	if d.length then
		local cue = d.signs[Road.index(d.signs, self.s)]
		self.symbol, self.place = cue[4], cue[2]
		self.action = if self.symbol == "P" then "정차" else cue[3]
		self.distance = math.max(0, cue[5] - self.s)
		return
	end
	local aligned = math.abs(p.z - d.goal[3]) < 2.6
	local joined = state.used and aligned and p.x > (if d.ramp then 22 else 7.5)
	local halfLength = p.hl or 2.06
	if d.ramp and not joined then
		self.symbol, self.action = "↗", "본선 합류"
		self.distance = math.max(0, d.yieldAt - self.s - halfLength)
		self.place = if math.round(self.distance) <= 3 then "본선 차량 주의" else "양보선까지"
	elseif d.key == "ThirdLane" and not state.used then
		self.symbol, self.action, self.place = "↗", "차로 변경", "3차로 진입"
		self.distance = math.max(0, p.z - 22)
	elseif #d.entry > 0 and not joined then
		self.symbol, self.action, self.place = "→", "우회전", "교차로까지"
		local target = d.crossZ + 4.9
		if d.key == "Alley" then
			self.place, target = "정지선까지", 6.2 + halfLength
		elseif d.key == "Crossing" then
			target = d.goal[3] + 1.75 + halfLength
		end
		self.distance = math.max(0, p.z - target)
		if self.distance <= 0.2 then
			self.place = "주변 확인"
		end
	else
		self.symbol, self.action, self.place = "↑", "직진", "목적지까지"
		self.distance = self.length - self.s
	end
end

return Guidance
