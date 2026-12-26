-- Map geometry and turn cues in the same local metres as Driver. Never use a
-- global distance counter: restarting at a checkpoint, reversing and rewinding
-- must all put the cue back at the position represented by the current frame.
local Road = require(if script then script.Parent.Road else "./Road")
local Guidance = {}
Guidance.__index = Guidance

local function branch(lines, x1, z1, x2, z2)
	table.insert(lines, { x1, z1, x2, z2 })
end

-- Reduce a continuous strip of lines at the scale of its display. The fifth
-- field (road width or start distance) stays attached to the start vertex.
local function simplify(lines, out, first, last, tolerance2)
	local a, b = lines[first], lines[last]
	if first == last then
		table.insert(out, a)
		return
	end
	local dx, dz = b[3] - a[1], b[4] - a[2]
	local length2 = math.max(dx * dx + dz * dz, 1e-6)
	local worst, split = tolerance2, nil
	for i = first, last - 1 do
		local rx, rz = lines[i][3] - a[1], lines[i][4] - a[2]
		local f = math.clamp((rx * dx + rz * dz) / length2, 0, 1)
		local error2 = (rx - f * dx) ^ 2 + (rz - f * dz) ^ 2
		if error2 > worst then
			worst, split = error2, i
		end
	end
	if split then
		simplify(lines, out, first, split, tolerance2)
		simplify(lines, out, split + 1, last, tolerance2)
	else
		table.insert(out, { a[1], a[2], b[3], b[4], a[5] })
	end
end

function Guidance.strip(lines, tolerance)
	local out = {}
	if #lines > 0 then
		simplify(lines, out, 1, #lines, tolerance ^ 2)
	end
	return out
end

-- A signal is not always a side road. Use the actual exported map windows
-- and re-evaluate only when a boundary is crossed (including replay seeks).
local function visibleRoads(self)
	if self.windowStart and self.s >= self.windowStart and self.s < self.windowEnd then
		return
	end
	local lo, hi = -math.huge, math.huge
	table.clear(self.branches)
	for _, group in self.groups do
		if self.s < group[1] then
			hi = math.min(hi, group[1])
		elseif self.s >= group[2] then
			lo = math.max(lo, group[2])
		else
			lo, hi = math.max(lo, group[1]), math.min(hi, group[2])
			for _, piece in group[3] do
				table.insert(self.branches, piece)
			end
		end
	end
	self.windowStart, self.windowEnd = lo, hi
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
		if d.changeLane then
			-- HUD.route_points draws the change over this dashed segment.
			-- The lesson itself still decides when the player has merged.
			add(x, 68)
			x = d.changeLane[1]
			add(x, 54)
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
		self.path = d.mapPath or d.points
		self.groups = {}
		for _, road in d.mapRoads do
			local lines = Guidance.strip(road[3], 0.1)
			if #lines > 0 then
				table.insert(self.groups, { road[1], road[2], lines })
			end
		end
		visibleRoads(self)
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
	self.nextSymbol, self.nextAction, self.nextPlace, self.nextDistance = nil, nil, nil, nil
	if d.length or d.ramp then
		self.s = math.clamp(p.s, 0, self.length)
	else
		-- The short paths have few vertices and uneven spacing. Search all
		-- segments, including the other side of a turn after a replay seek.
		self.s = Road.project(self.path, 0, p.x, p.z, #self.path)
	end
	if d.length then
		visibleRoads(self)
		local index = Road.index(d.signs, self.s)
		local cue, following = d.signs[index], d.signs[index + 1]
		self.laneHint = d.roads[Road.index(d.roads, self.s)][2]
		self.symbol, self.place = cue[4], cue[2]
		self.action = if self.symbol == "P" then "정차" else cue[3]
		self.distance = math.max(0, cue[5] - self.s)
		if following then
			self.nextSymbol, self.nextPlace = following[4], following[2]
			self.nextAction = if self.nextSymbol == "P" then "정차" else following[3]
			-- Measured from the current maneuver, not from the moving car.
			-- Two instructions may describe the same fork.
			self.nextDistance = math.max(0, following[5] - cue[5])
		end
		return
	end
	local aligned = math.abs(p.z - d.goal[3]) < 2.6
	local joined = state.used and aligned and p.x > (if d.ramp then 22 else 7.5)
	local halfLength = p.hl or 2.06
	if d.ramp and not joined then
		self.symbol, self.action = "↗", "본선 합류"
		self.distance = math.max(0, d.yieldAt - self.s - halfLength)
		self.place = if math.round(self.distance) <= 3 then "본선 차량 주의" else "양보선까지"
	elseif d.changeLane and not state.used then
		self.symbol, self.action, self.place = "↗", "차로 변경", "3차로 진입"
		self.distance = math.max(0, p.z - d.changeLane[2])
		self.nextSymbol, self.nextAction, self.nextPlace = "→", "우회전", "교차로"
		self.nextDistance = d.changeLane[2] - (d.crossZ + 4.9)
	elseif d.stopZ and not state.stopped and not state.entered then
		self.symbol, self.action, self.place = "!", "일시정지", "정지선까지"
		self.distance = math.max(0, p.z - halfLength - d.stopZ)
		self.nextSymbol, self.nextAction, self.nextPlace = "→", "우회전", "교차로"
		self.nextDistance = d.stopZ - d.south
	elseif #d.entry > 0 and not joined then
		self.symbol, self.action, self.place = "→", "우회전", "교차로까지"
		local target = d.crossZ + 4.9
		if d.key == "Alley" then
			self.place, target = "정지선까지", 6.2 + halfLength
		elseif d.south then
			target = d.south + halfLength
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
