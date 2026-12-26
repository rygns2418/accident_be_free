local W = require(script.Parent.Widgets)
local Models = require(script.Parent.Models)
local Mirror = {}
Mirror.__index = Mirror
local C, A, V = CFrame.new, CFrame.Angles, Vector3.new
local flip = V(-1, 1, 1)
local MAX_SCENERY = 580
function Mirror.new(parent, d)
	local self = setmetatable({ pool = {}, near = {}, next = 0, refresh = 0 }, Mirror)
	self.box = W.box(parent, 0, 0, 247, 147, W.bg, 12)
	self.box.Visible = false
	local viewport = Instance.new("ViewportFrame")
	viewport.BorderSizePixel = 0
	viewport.Size = UDim2.fromOffset(231, 103)
	viewport.Position = UDim2.fromOffset(8, 8)
	self.night = d.key == "Night"
	viewport.BackgroundColor3 = Color3.fromHex(if self.night then "142536" else "bfd2dc")
	viewport.Ambient = if self.night then Color3.fromRGB(73, 88, 114) else Color3.fromRGB(187, 187, 187)
	viewport.LightColor = if self.night then Color3.fromRGB(98, 103, 131) else Color3.fromRGB(249, 242, 231)
	viewport.Parent = self.box
	local cam = Instance.new("Camera")
	cam.FieldOfView = 43
	cam.Parent = viewport
	viewport.CurrentCamera = cam
	self.camera, self.world = cam, viewport
	self.text = W.mid(self.box, 0, 112, 247, 31, "", 15, W.text)
	self.origin = V(d.origin[1], 0, d.origin[2]) * d.scale
	self.params = OverlapParams.new()
	self.params.FilterType = Enum.RaycastFilterType.Include
	self.params.FilterDescendantsInstances = { workspace.Map[d.key] }
	return self
end

-- Reflect the road at its real position. In particular the lane boundary
-- must move across the glass when changing lanes, just like the car beside it.
-- Flip the local X axis too so the result stays a right-handed rotation.
local function reflection(cf, origin)
	return CFrame.fromMatrix((cf.Position - origin) * flip, -cf.RightVector * flip, cf.UpVector * flip)
end
local function backdrop(src, world)
	local dest = Instance.new(if src:IsA("WedgePart") then "WedgePart" else "Part")
	dest.Anchored = true
	dest.CanCollide, dest.CanTouch, dest.CanQuery = false, false, false
	if src:IsA("Part") then
		dest.Shape = src.Shape
		if src:FindFirstChild("Profile") then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = dest
		end
	end
	dest.Size = src.Size
	dest.Material = Enum.Material.SmoothPlastic
	dest.Parent = world
	return dest
end

-- Reuse the part copies as the car moves. Keep the strip around the road
-- first and give the remaining budget to the closest large scenery.
function Mirror:scenery(base, side, size, now)
	local facing = base.LookVector
	if
		self.side == side
		and now < self.refresh
		and (base.Position - self.position).Magnitude < 5 * size
		and facing:Dot(self.facing) > 0.989
	then
		return
	end
	self.side, self.refresh, self.position, self.facing = side, now + 0.48, base.Position, facing
	local box = base * C(V(5 * side, 3, 29) * size)
	local potential = workspace:GetPartBoundsInBox(box, V(40, 15, 68) * size, self.params)
	local choices, score = {}, {}
	for _, part in potential do
		if part.Transparency >= 0.96 then
			continue
		end
		local isRoad = part.Parent.Name == "Road"
		if not isRoad and part.Size.Magnitude < 2 and part.Material ~= Enum.Material.Neon then
			continue
		end
		local distance = (part.Position - base.Position).Magnitude
		score[part] = distance - math.min(130, part.Size.Magnitude * 0.65) - (if isRoad then 340 else 0)
		table.insert(choices, part)
	end
	if #choices > MAX_SCENERY then
		table.sort(choices, function(a, b)
			return score[a] < score[b]
		end)
	end
	local keep = {}
	for i = 1, math.min(#choices, MAX_SCENERY) do
		local src = choices[i]
		local dest = self.near[src] or backdrop(src, self.world)
		keep[src] = dest
		dest.CFrame = reflection(src.CFrame, self.origin)
		dest.Color = src.Color
		dest.Transparency = src.Transparency
		if src.Material == Enum.Material.Neon then
			dest.Material = Enum.Material.Neon
		elseif dest.Material == Enum.Material.Neon then
			dest.Material = Enum.Material.SmoothPlastic
		end
	end
	for src, dest in self.near do
		if not keep[src] then
			dest:Destroy()
		end
	end
	self.near = keep
end
local function pose(a, scale)
	return C(V(a.x, a.y, a.z) * flip * scale) * A(0, a.yaw, 0) * A(a.pitch or 0, 0, 0)
end
-- A glance and a turn signal can both reveal the mirror. Only an actual
-- glance can satisfy a check. Looking at the mirror never changes game state.
function Mirror:draw(g, d, awaitingGlance)
	local p = g.p
	local side = if math.abs(p.look) > 0.19 then math.sign(p.look) else p.signal
	-- An indicator alone would show an empty lane before the approaching
	-- car enters the lesson. Let an actual glance reveal the side view.
	if awaitingGlance and side == 1 and p.look <= 0.19 then
		side = 0
	end
	local visible = side ~= 0 or p.speed < 0
	local now = os.clock()
	local changed = not self.box.Visible or side ~= self.side
	self.box.Visible = visible
	if not visible or (not changed and now < self.next) then
		return
	end
	self.next = now + 1 / 24
	self.text.Text = if side == 1 then "오른쪽 거울" elseif side == -1 then "왼쪽 거울" else "후방"
	W.pin(self.box, if side == 1 then 1 elseif side == -1 then 0 else 0.5, 0.5, -side * 29, -10)
	local size = d.scale
	local base = C(self.origin + V(p.x, p.y, p.z) * size) * A(0, -p.yaw, 0) * A(p.pitch or 0, 0, 0)
	self:scenery(base, side, size, now)
	local reflected = pose(p, size)
	local view = V(-side, 1.21, if side == 0 then 1.94 else -0.25) * size
	self.camera.CFrame = reflected
		* CFrame.lookAt(view, view + V(-side * 0.39, if side == 0 then -0.37 else -0.17, 1))
	for _, obj in self.pool do
		obj.shown = false
	end
	for k, a in g.actors do
		if not a.active then
			continue
		end
		local cf = pose(a, size)
		local pos = reflected:PointToObjectSpace(cf.Position)
		if pos.Z < -7 or pos.Z > 57 * size or math.abs(pos.X) > 18 * size then
			continue
		end
		local obj = self.pool[k]
		if not obj then
			obj = Models.actor(a)
			self.pool[k] = obj
		end
		obj.shown = true
		obj.model.Parent = self.world
		Models.move(obj, cf, a, g.t, self.night, true)
	end
	for _, obj in self.pool do
		if not obj.shown then
			obj.model.Parent = nil
		end
	end
end
return Mirror
