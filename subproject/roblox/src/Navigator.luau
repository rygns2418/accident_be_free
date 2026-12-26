-- A local, heading-up view. The full-course overview is a separate overlay.
local W = require(script.Parent.Widgets)
local Guidance = require(script.Parent.Guidance)
local Navigator = {}
Navigator.__index = Navigator
local WIDTH, HEIGHT = 144, 91
local CX, CY = WIDTH / 2, 67
local ROAD = Color3.fromHex("405869")
local EDGE = Color3.fromHex("086b78")
local TRAIL = Color3.fromHex("648f99")

-- Keep a small pool per layer instead of creating and destroying frames as the car moves.
local function level(map)
	return { parent = W.full(map), lines = {}, count = 0 }
end
local function line(pool, a, b, thickness, color)
	if
		math.min(a.X, b.X) > WIDTH
		or math.max(a.X, b.X) < 0
		or math.min(a.Y, b.Y) > HEIGHT
		or math.max(a.Y, b.Y) < 0
	then
		return
	end
	local delta = b - a
	if delta.Magnitude < 0.05 then
		return
	end
	pool.count += 1
	local item = pool.lines[pool.count]
	if not item then
		item = W.box(pool.parent, 0, 0, 1, 1, color, thickness / 2)
		item.AnchorPoint = Vector2.new(0.5, 0.5)
		pool.lines[pool.count] = item
	end
	local mid = (a + b) / 2
	item.Size = UDim2.fromOffset(delta.Magnitude + thickness * 0.75, thickness)
	item.Position = UDim2.fromOffset(mid.X, mid.Y)
	item.Rotation = math.deg(math.atan2(delta.Y, delta.X))
	item.BackgroundColor3 = color
	item.Visible = true
end

function Navigator.new(parent, d, touch, toggle)
	local map = W.box(parent, 5, 5, WIDTH, HEIGHT, Color3.fromHex("1b3041"), 10)
	map.Name = "MovingMap"
	map.ClipsDescendants = true
	local self = setmetatable({
		route = Guidance.new(d),
		map = map,
		roads = level(map),
		edge = level(map),
		path = level(map),
	}, Navigator)
	self.finish = W.box(map, 0, 0, 11, 11, W.yellow, 6)
	self.finish.Visible = false
	W.border(self.finish, W.bg, 2)
	local vehicle = W.box(map, CX - 10, CY - 10, 20, 20, Color3.fromHex("1672ad"), 10)
	W.border(vehicle, W.white, 1.5)
	W.lineSegment(vehicle, 5, 14, 10, 4, 3, W.white)
	W.lineSegment(vehicle, 10, 4, 15, 14, 3, W.white)
	self.arrow = W.mid(parent, 154, 2, 54, 52, "", 42, W.mint)
	self.distance = W.label(parent, 212, 5, 143, 45, "", 31, W.mint)
	self.action = W.label(parent, 165, 52, 248, 38, "", 20, W.text)
	self.place = W.right(parent, 165, 52, 248, 38, "", 15, W.sub, false)
	if d.length then
		W.btn(parent, 351, 12, 64, 32, if touch then "지도" else "M 지도", toggle, W.inactive, W.text, 13)
	end
	return self
end

function Navigator:plot(p)
	local r = self.route
	-- Match the car's yaw, independent of where the driver looks or which camera is active.
	local scale = 1.24
	local c, s = math.cos(p.yaw) * scale, math.sin(p.yaw) * scale
	local function project(x, z)
		local dx, dz = x - p.x, z - p.z
		return Vector2.new(CX + dx * c + dz * s, CY + dz * c - dx * s)
	end
	for _, b in r.branches do
		line(self.roads, project(b[1], b[2]), project(b[3], b[4]), 6, ROAD)
	end
	local from = math.max(0, r.s - 24)
	local prev = project(r:point(from))
	for shift = -21, 90, 3 do
		local at = math.min(r.length, r.s + shift)
		if at <= from then
			continue
		end
		local point = project(r:point(at))
		line(self.edge, prev, point, 10, EDGE)
		line(self.path, prev, point, 4.5, if shift <= 0 then TRAIL else W.mint)
		prev = point
		if at >= r.length then
			break
		end
	end
	self.finish.Visible = r.length - r.s <= 90
		and prev.X > 4
		and prev.X < WIDTH - 4
		and prev.Y > 4
		and prev.Y < HEIGHT - 4
	if self.finish.Visible then
		self.finish.Position = UDim2.fromOffset(prev.X - 5.5, prev.Y - 5.5)
	end
	for _, layer in { self.roads, self.edge, self.path } do
		for i = layer.count + 1, #layer.lines do
			layer.lines[i].Visible = false
		end
		layer.count = 0
	end
end

function Navigator:update(g)
	local r = self.route
	r:update(g.p, g.state)
	self.arrow.Text = r.symbol
	self.distance.Text = if r.distance > 999
		then string.format("%.1f km", r.distance / 1000)
		elseif r.distance <= 3 and r.action == "본선 합류" then "서행"
		else string.format("%d m", math.round(r.distance))
	self.action.Text = r.action
	self.place.Text = r.place
	-- A rewind or checkpoint jump refreshes the route immediately.
	if not self.last or math.abs(g.t - self.last) >= 1 / 24 then
		self.last = g.t
		self:plot(g.p)
	end
end
return Navigator
