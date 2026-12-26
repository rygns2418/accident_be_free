-- A local, heading-up view. The full-course overview is a separate overlay.
local W = require(script.Parent.Widgets)
local Guidance = require(script.Parent.Guidance)
local Navigator = {}
Navigator.__index = Navigator
local WIDTH, HEIGHT = 144, 91
local CY = HEIGHT * 0.73
local ROAD = Color3.fromHex("405869")
local EDGE = Color3.fromHex("086b78")
local TRAIL = Color3.fromHex("648f99")

-- Keep a small pool per layer instead of creating and destroying frames as the car moves.
local function level(map)
	return {
		parent = W.full(map),
		lines = {},
		count = 0,
		width = map.Size.X.Offset,
		height = map.Size.Y.Offset,
	}
end
local function line(pool, a, b, thickness, color)
	if
		math.min(a.X, b.X) > pool.width
		or math.max(a.X, b.X) < 0
		or math.min(a.Y, b.Y) > pool.height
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

local function mapPanel(self, parent, x, y, width, height)
	local map = W.box(parent, x, y, width, height, Color3.fromHex("172c3b"), 10)
	map.Name = "MovingMap"
	map.ClipsDescendants = true
	self.map = map
	self.cx, self.cy = width / 2, height * 0.73
	self.roads, self.edge, self.path = level(map), level(map), level(map)
	self.finish = W.box(map, 0, 0, 11, 11, W.yellow, 6)
	self.finish.Visible = false
	W.border(self.finish, W.bg, 2)
	local vehicle = W.box(map, self.cx - 10, self.cy - 10, 20, 20, Color3.fromHex("1672ad"), 10)
	W.border(vehicle, W.white, 1.5)
	W.lineSegment(vehicle, 5, 14, 10, 4, 3, W.white)
	W.lineSegment(vehicle, 10, 4, 15, 14, 3, W.white)
end

function Navigator.new(parent, d, touch, toggle)
	local self = setmetatable({ route = Guidance.new(d) }, Navigator)
	mapPanel(self, parent, 5, 5, WIDTH, HEIGHT)
	self.arrow = W.mid(parent, 154, 2, 54, 52, "", 42, W.mint)
	self.distance = W.label(parent, 212, 5, 143, 45, "", 31, W.mint)
	self.action = W.label(parent, 165, 47, 248, 27, "", 18, W.text)
	self.place = W.right(parent, 165, 47, 248, 27, "", 14, W.sub, false)
	self.following = W.label(parent, 165, 74, 248, 23, "", 13, W.sub, nil, false)
	if d.length then
		W.btn(parent, 351, 12, 64, 32, if touch then "지도" else "M 지도", toggle, W.inactive, W.text, 13)
	end
	return self
end

local function dashboard(gui)
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local base = W.full(gui, Color3.fromHex("081620"))
	local display = {}
	mapPanel(display, base, 3, 3, 202, 174)
	display.arrow = W.mid(base, 209, 6, 65, 64, "", 55, W.mint)
	display.distance = W.label(base, 276, 9, 150, 59, "", 36, W.mint)
	display.action = W.label(base, 221, 66, 202, 33, "", 27, W.white)
	display.place = W.label(base, 221, 103, 202, 30, "", 18, W.sub, nil, false)
	W.box(base, 221, 139, 192, 1, W.line)
	display.following = W.label(base, 221, 143, 204, 35, "", 15, W.mint)
	return display
end

local function plot(self, r, p)
	-- Match the car's yaw, independent of where the driver looks or which camera is active.
	local scale = (1.02 + 0.64 * math.clamp(1 - r.distance / 70, 0, 1)) * (self.cy / CY)
	local c, s = math.cos(p.yaw) * scale, math.sin(p.yaw) * scale
	local function project(x, z)
		local dx, dz = x - p.x, z - p.z
		return Vector2.new(self.cx + dx * c + dz * s, self.cy + dz * c - dx * s)
	end
	for _, b in r.branches do
		line(self.roads, project(b[1], b[2]), project(b[3], b[4]), (b[5] or 9) * scale * 0.62, ROAD)
	end
	local from = math.max(0, r.s - 24)
	local prev = project(r:point(from))
	for shift = -21, 90, 3 do
		local at = math.min(r.length, r.s + shift)
		if at <= from then
			continue
		end
		local point = project(r:point(at))
		line(self.edge, prev, point, 8 * scale, EDGE)
		line(self.path, prev, point, 3.6 * scale, if shift <= 0 then TRAIL else W.mint)
		prev = point
		if at >= r.length then
			break
		end
	end
	self.finish.Visible = r.length - r.s <= 90
		and prev.X > 4
		and prev.X < self.path.width - 4
		and prev.Y > 4
		and prev.Y < self.path.height - 4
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

local function meters(distance)
	return if distance >= 1000
		then string.format("%.1f km", distance / 1000)
		else string.format("%d m", math.round(distance))
end

function Navigator:update(g, own)
	local r = self.route
	r:update(g.p, g.state)
	local screen
	if own and own.display then
		own.navigation = own.navigation or dashboard(own.display)
		screen = own.navigation
	end
	self.arrow.Text = r.symbol
	self.distance.Text = if r.distance <= 3 and r.action == "본선 합류"
		then "서행"
		else meters(r.distance)
	self.action.Text = r.action
	self.place.Text = r.place
	self.following.Text = if r.nextAction
		then (if r.nextDistance < 1 then "이어서" else meters(r.nextDistance) .. " 뒤")
			.. "  "
			.. r.nextSymbol
			.. " "
			.. r.nextAction
		elseif g.d and g.d.length then "목적지에서 정차"
		else ""
	if screen then
		screen.arrow.Text, screen.distance.Text = r.symbol, self.distance.Text
		screen.action.Text, screen.place.Text = r.action, r.place
		screen.following.Text = self.following.Text
	end
	-- A rewind or checkpoint jump refreshes the route immediately.
	if not self.last or math.abs(g.t - self.last) >= 1 / 24 or self.screen ~= screen then
		self.last = g.t
		self.screen = screen
		plot(self, r, g.p)
		if screen then
			plot(screen, r, g.p)
		end
	end
end
return Navigator
