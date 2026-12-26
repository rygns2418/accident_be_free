-- Full-course views share a fixed projection. The small menu map marks the
-- chosen start, while the driving overlay follows progress and vehicle yaw.
local W = require(script.Parent.Widgets)
local Road = require(script.Parent.Road)
local Guidance = require(script.Parent.Guidance)

-- map_point rotations and origin captions in DongtanRoute and HomeRoute.
-- Translation and scale are fitted to the available panel here.
local layouts = {
	Station = { math.pi + 0.18, "금호어울림" },
	Home = { 1.13, "병점역" },
}
local GRID = Color3.fromHex("203944")
local TRAIL = Color3.fromHex("7493a1")

local function projection(points, angle, w, h, compact)
	local c, s = math.cos(angle), math.sin(angle)
	local function rotate(x, z)
		return x * c - z * s, x * s + z * c
	end
	local minX, maxX, minY, maxY = math.huge, -math.huge, math.huge, -math.huge
	for _, p in points do
		local x, y = rotate(p[2], p[4])
		minX, maxX = math.min(minX, x), math.max(maxX, x)
		minY, maxY = math.min(minY, y), math.max(maxY, y)
	end
	local width = w - (if compact then 156 else 34)
	local height = h - (if compact then 20 else 72)
	local scale = math.min(width / math.max(1, maxX - minX), height / math.max(1, maxY - minY))
	local ox, oy = (w - (minX + maxX) * scale) / 2, (h - (minY + maxY) * scale) / 2
	return function(px, pz)
		local x, y = rotate(px, pz)
		return ox + x * scale, oy + y * scale
	end
end

local function trace(points, xy)
	-- Same 12 m samples as DriveRoute.overview_points. Reduce long straight
	-- stretches before allocating GUI objects for the road and the trail.
	local raw = {}
	local first = points[1]
	local x, y = xy(first[2], first[4])
	for i = 13, #points + 11, 12 do
		local p = points[math.min(i, #points)]
		local tx, ty = xy(p[2], p[4])
		table.insert(raw, { x, y, tx, ty, first[1] })
		first, x, y = p, tx, ty
	end
	return Guidance.strip(raw, 0.32)
end

local function circle(parent, x, y, size, color)
	return W.box(parent, x - size / 2, y - size / 2, size, size, color, size / 2)
end

local function endpoint(parent, w, h, pos, text, start, compact)
	local left = pos.X < w / 2
	local shade = if start then W.mint else W.yellow
	local title = if start then "출발" else "도착"
	local align = if left then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
	circle(parent, pos.X, pos.Y, 14, W.bg)
	circle(parent, pos.X, pos.Y, 9, shade)
	if compact then
		local x = if left then 4 else w - 68
		local y = math.clamp(pos.Y, 21, h - 21)
		W.label(parent, x, y - 18, 64, 16, title, 9, shade, align)
		W.label(parent, x, y - 1, 64, 19, text, 10, W.text, align)
	else
		local x = if left then 10 else w - 148
		W.label(parent, x, 3, 138, 24, title .. "  " .. text, 12, shade, align)
	end
end

local function maneuvers(parent, d, points, xy, occupied)
	for _, cue in d.signs do
		if cue[4] ~= "←" and cue[4] ~= "→" and cue[4] ~= "↗" then
			continue
		end
		local x, _, z = Road.sample(points, cue[5])
		local pos = Vector2.new(xy(x, z))
		-- The gate and parking turns are often only one or two pixels
		-- from an endpoint. Keep the endpoint legible at this zoom.
		local free = true
		for _, pin in occupied do
			if (pin - pos).Magnitude < 17 then
				free = false
				break
			end
		end
		if free then
			table.insert(occupied, pos)
			local dot = circle(parent, pos.X, pos.Y, 16, W.bg)
			W.border(dot, W.mint, 1)
			local dir = if cue[4] == "←" then -1 else 1
			W.lineSegment(dot, 8 - dir * 2, 4, 8 + dir * 2, 8, 2, W.white)
			W.lineSegment(dot, 8 + dir * 2, 8, 8 - dir * 2, 12, 2, W.white)
			if cue[4] == "↗" then
				dot.Rotation = -45
			end
		end
	end
end

return function(parent, d, x, y, w, h)
	local compact = h < 150
	local layout = layouts[d.key] or { 0, d.signs[1][2] }
	local points = d.mapPath or d.points
	local xy = projection(points, layout[1], w, h, compact)
	local map = W.box(parent, x, y, w, h, Color3.fromHex("172c35"), 9)
	map.Name = if compact then "RoutePreview" else "RouteOverview"
	for dx = 12, w - 8, 24 do
		W.box(map, dx, 1, 1, h - 2, GRID)
	end
	for dy = 12, h - 8, 24 do
		W.box(map, 1, dy, w - 2, 1, GRID)
	end
	local lines = trace(points, xy)
	local road, path = W.full(map), W.full(map)
	local stroke = if compact then 2.5 else 3.5
	local segments = {}
	for i, line in lines do
		local x1, y1, x2, y2, at = table.unpack(line)
		W.lineSegment(road, x1, y1, x2, y2, stroke + 4, W.line)
		local item = W.lineSegment(path, x1, y1, x2, y2, stroke, W.mint)
		segments[i] = { at, item, x1, y1, x2 - x1, y2 - y1 }
	end
	local origin = Vector2.new(xy(d.start[1], d.start[3]))
	local finish = Vector2.new(xy(d.goal[1], d.goal[3]))
	endpoint(map, w, h, origin, layout[2], true, compact)
	endpoint(map, w, h, finish, d.signs[#d.signs][2], false, compact)
	if compact then
		local pin = circle(map, 0, 0, 11, W.mint)
		W.border(pin, W.white, 2)
		return function(p)
			local a, b = xy(p.x, p.z)
			pin.Position = UDim2.fromOffset(a - 5.5, b - 5.5)
		end
	end

	maneuvers(map, d, points, xy, { origin, finish })
	local vehicle = circle(map, 0, 0, 19, Color3.fromHex("1672ad"))
	W.border(vehicle, W.white, 1.5)
	W.lineSegment(vehicle, 4.5, 13, 9.5, 5, 2.5, W.white)
	W.lineSegment(vehicle, 9.5, 5, 14.5, 13, 2.5, W.white)
	local width = w - 78
	local bar = W.box(map, 12, h - 17, width, 4, W.line, 2)
	local fill = W.box(bar, 0, 0, 0, 4, W.mint, 2)
	local percent = W.right(map, w - 64, h - 28, 54, 24, "", 12, W.text)
	local partial = W.box(path, 0, 0, 1, stroke, TRAIL, stroke / 2)
	partial.AnchorPoint = Vector2.new(0.5, 0.5)
	local index = 1
	return function(p)
		local a, b = xy(p.x, p.z)
		vehicle.Position = UDim2.fromOffset(a - 9.5, b - 9.5)
		vehicle.Rotation = math.deg(p.yaw + layout[1])
		local s = math.clamp(p.s, 0, d.length)
		local current = Road.index(segments, s)
		-- Recolour only the segments crossed since the last frame. Moving
		-- backwards or seeking across the route restores the remaining path.
		for i = math.min(index, current), math.max(index, current) - 1 do
			segments[i][2].BackgroundColor3 = if i < current then TRAIL else W.mint
		end
		index = current
		local from, item, x1, y1, dx, dy = table.unpack(segments[index])
		local to = if index == #segments then d.length else segments[index + 1][1]
		local f = math.clamp((s - from) / (to - from), 0, 1)
		partial.Rotation = item.Rotation
		partial.Position = UDim2.fromOffset(x1 + dx * f / 2, y1 + dy * f / 2)
		partial.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) * f, stroke)
		fill.Size = UDim2.fromOffset(width * s / d.length, 4)
		percent.Text = string.format("%d%%", math.floor(100 * s / d.length))
	end
end
