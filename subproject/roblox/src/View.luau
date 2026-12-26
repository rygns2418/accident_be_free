local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local Road = require(script.Parent.Road)
local Models = require(script.Parent.Models)
local View = {}
View.__index = View
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local lights = { Color3.fromHex("24fb94"), Color3.fromHex("ffb429"), Color3.fromHex("ff3422") }
local dim = Color3.fromHex("202b31")
local function localPose(d, v)
	return C((d.origin[1] + v.x) * d.scale, v.y * d.scale, (d.origin[2] + v.z) * d.scale)
		* A(0, -v.yaw, 0)
		* A(v.pitch or 0, 0, 0)
end
local function lamp(p, on, col)
	local c = if on then col else dim
	if p.Color ~= c then
		p.Color = c
	end
	local mat = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	if p.Material ~= mat then
		p.Material = mat
	end
end
function View.new()
	local self = setmetatable({ pool = {}, fx = {}, tag = {}, camera = 1, nextSend = 0 }, View)
	local f = Instance.new("Folder")
	f.Name = "LocalDrive"
	f.Parent = workspace
	self.scene = f
	return self
end
function View:uncover()
	for p, amount in self.faded or {} do
		if p.Parent then
			p.LocalTransparencyModifier = amount
		end
	end
	self.faded = nil
end
function View:reset(d)
	self:uncover()
	for p, e in self.fx do
		if e.kind == "gate" and p.Parent then
			p.CFrame = e.pivot * e.offset
		end
	end
	self.occlusion = -1
	if self.open then
		self.open:Disconnect()
		self.close:Disconnect()
	end
	self.d = d
	for _, car in self.vehicles or {} do
		car.model:Destroy()
	end
	self.vehicles = {}
	self.scene:ClearAllChildren()
	self.own = nil
	self.pool = {}
	self.clock = -1
	self.nextSend = 0
	self.fx = {}
	local root = workspace:WaitForChild("Map"):WaitForChild(d.key)
	self.root = root
	local function register(p)
		if not p:IsA("BasePart") then
			return
		end
		local name = p.Name
		local id, index = name:match("^L(%d+)_(%d+)$")
		if id then
			self.fx[p] = { kind = "bulb", id = tonumber(id), index = tonumber(index) }
		elseif d.gates and d.gates[name] then
			local v = d.gates[name]
			local pivot = localPose(d, { x = v[1], y = v[2], z = v[3], yaw = math.atan2(v[4], -v[6]) })
			self.fx[p] = { kind = "gate", pivot = pivot, offset = pivot:ToObjectSpace(p.CFrame), data = v }
		elseif name:match("^Speed%d+$") then
			self.fx[p] = { kind = "speed", at = tonumber(name:sub(6)) }
		elseif
			name == "Arrow"
			or name == "AlleyRed"
			or name == "AlleyGreen"
			or name == "Flash"
			or name == "Walk"
			or name == "Wait"
			or name == "PedGo"
			or name == "PedStop"
		then
			self.fx[p] = { kind = name }
		end
	end
	self.open = root.DescendantAdded:Connect(register)
	self.close = root.DescendantRemoving:Connect(function(p)
		self.fx[p] = nil
	end)
	for _, p in root:GetDescendants() do
		register(p)
	end
	local night = d.key == "Night"
	Lighting.ClockTime = if night then 0.3 else 14.5
	Lighting.Brightness = if night then 1.2 else 2.28
	Lighting.Ambient = if night then Color3.fromRGB(67, 77, 101) else Color3.fromRGB(86, 92, 103)
	Lighting.OutdoorAmbient = if night then Color3.fromRGB(81, 94, 120) else Color3.fromRGB(148, 153, 158)
	Lighting.FogColor = if night then Color3.fromRGB(29, 44, 68) else Color3.fromRGB(198, 214, 225)
	Lighting.FogStart = if night then 75 else 365
	Lighting.FogEnd = if night then 430 else 1020
end
function View:effects(g)
	local d, s, t = self.d, g.state, g.t
	for p, e in self.fx do
		local kind = e.kind
		if kind == "bulb" then
			local phase
			if d.length then
				phase = Road.phase(d, e.id, t)
				if d.key == "Station" and e.id == d.arrow and phase == 0 then
					phase = 2
				end
			else
				local timer = s.clock
				phase = if e.id == 1
					then (if timer < 11.8 then 0 elseif timer > 19 then 1 else 2)
					else (if timer >= 6.8 and timer < 11.8 then 2 else 0)
			end
			local col = if d.length then lights[e.index + 1] else lights[3 - e.index]
			lamp(p, phase == e.index, col)
		elseif kind == "gate" then
			local v = e.data
			local amount = Road.smooth(v[7], v[8], g.p.s)
			if e.prev ~= amount then
				p.CFrame = e.pivot * A(0, 0, v[9] * amount) * e.offset
				e.prev = amount
			end
		elseif kind == "speed" and math.abs(g.p.s - e.at) < 92 then
			local face = p:FindFirstChild("Face")
			local text = face and face:FindFirstChild("Text")
			local speed = math.round(math.abs(g.p.speed) * 3.6)
			if text and e.prev ~= speed then
				text.Text = tostring(speed)
				text.TextColor3 = if speed > 30 then lights[3] else lights[1]
				e.prev = speed
			end
		elseif kind == "Arrow" then
			local face = p:FindFirstChild("Face")
			if face then
				face.Enabled = Road.phase(d, d.arrow, t) == 0
			end
		elseif kind == "AlleyRed" or kind == "AlleyGreen" then
			local red = kind == "AlleyRed"
			lamp(p, red == (s.red or false), if red then lights[3] else lights[1])
		elseif kind == "Flash" then
			lamp(p, t % 0.88 < 0.44, lights[2])
		elseif kind == "Walk" or kind == "Wait" then
			p.Transparency = if (kind == "Walk") == not s.cleared then 0 else 1
		elseif kind == "PedGo" then
			lamp(p, s.green and (s.clock < 17.6 or t % 0.5 < 0.29), lights[1])
		elseif kind == "PedStop" then
			lamp(p, not s.green, lights[3])
		end
	end
end

function View:focus(v)
	local d = self.d
	local value = if d.length
		then v.s
		else math.clamp((d.start[3] - v.z) / math.max(1, d.start[3] - d.goal[3]), 0, 1)
	ReplicatedStorage.StreamRoad:FireServer(d.key, value)
	return localPose(d, v).Position
end
function View:load(v)
	local at = self:focus(v)
	local player = Players.LocalPlayer
	-- The server keeps this point in focus after the pre-fetch expires.
	local ok = pcall(function()
		player:RequestStreamAroundAsync(at, 6)
	end)
	if not ok then
		task.wait(0.2)
	end
	self:focus(v)
	local untilTime = os.clock() + 4
	repeat
		local parts = workspace:GetPartBoundsInBox(C(at), V(64, 20, 64))
		for _, part in parts do
			if part:IsDescendantOf(self.root) then
				return true
			end
		end
		task.wait(0.1)
	until os.clock() >= untilTime
	return false
end

function View:draw(g, mode, preview)
	local d, p = self.d, g.p
	local base = localPose(d, p)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local now = os.clock()
	if now >= self.nextSend then
		self:focus(p)
		self.nextSend = now + 0.34
	end
	if now >= self.clock then
		self:effects(g)
		self.clock = now + 0.052
	end
	local eye = if preview then 2 elseif math.abs(p.look) > 0.055 then 1 else mode
	local night = d.key == "Night"
	-- Reuse the complete cabin, including both live displays, across
	-- camera changes and temporary shoulder checks from chase view.
	if not (preview and d.length) and (not self.own or self.camera ~= eye) then
		local key = if eye == 1 then 1 else 2
		if self.own then
			self.own.model.Parent = nil
		end
		self.camera = eye
		self.own = self.vehicles[key] or Models.player(eye)
		self.vehicles[key] = self.own
		self.own.model.Parent = self.scene
	end
	if self.own then
		Models.move(self.own, base, p, g.t, night)
	end
	for name, obj in self.pool do
		local a = g.actors[name]
		if not a or not a.active or (a.x - p.x) ^ 2 + (a.z - p.z) ^ 2 > 220 ^ 2 then
			obj.model:Destroy()
			self.pool[name] = nil
		end
	end
	for name, v in g.actors do
		if not v.active or (v.x - p.x) ^ 2 + (v.z - p.z) ^ 2 > 220 ^ 2 then
			continue
		end
		local obj = self.pool[name]
		if not obj then
			obj = Models.actor(v)
			obj.model.Parent = self.scene
			self.pool[name] = obj
		end
		Models.move(obj, localPose(d, v), v, g.t, night)
	end
	cam.CameraType = Enum.CameraType.Scriptable
	local fov, transform
	local scale = d.scale
	if preview then
		-- The fork runs right beside a retaining wall. Stay over the lane,
		-- and frame the car to the right of the course selector.
		local shift = math.sin(now * 0.21)
		local pos = base
			* V(
				(-0.70 + shift * 0.42) * scale,
				(if d.length then 2.08 else 2.75) * scale,
				(if d.length then 3 else 7.45) * scale
			)
		transform = CFrame.lookAt(
			pos,
			base
				* V(
					(if d.length then -3.54 else -2.5) * scale,
					0.56 * scale,
					(if d.length then -11 else -6) * scale
				)
		)
		fov = 51
	elseif eye == 1 then
		local shake = (p.shake / 0.26) ^ 2
		local k = g.t * 132
		local bob = math.sin(p.distance * 2.72) * math.min(math.abs(p.speed) * 0.00032, 0.0035) * 0.68
		transform = base
			* C((-0.36 + p.roll * 0.48) * scale, (1.38 + bob) * scale, (0.02 + p.kick * 0.65) * scale)
			* A(0, -p.look, 0)
			* A(
				-0.115 + p.kick * 0.68 + 0.022 * shake * math.sin(k),
				0,
				p.roll * 0.68 + 0.025 * shake * math.cos(k * 0.68)
			)
		fov = math.clamp(
			66 + math.max(0, 1.48 - cam.ViewportSize.X / math.max(1, cam.ViewportSize.Y)) * 29,
			66,
			94
		)
	elseif eye == 2 then
		local dist = 7.15 + math.abs(p.speed) * 0.065
		local pos = base * V(0, (2.59 + math.abs(p.speed) * 0.03) * scale, dist * scale)
		transform = CFrame.lookAt(pos, base * V(0, 0.47 * scale, -5.7 * scale))
			* A(0, 0, p.shake * 0.09 * math.sin(g.t * 125))
		fov = 60
	else
		transform = base * C(0, 23 * scale, -3.8 * scale) * A(-math.pi / 2, 0, 0)
		fov = 61
	end
	cam.FieldOfView = fov
	cam.CFrame = transform
	cam.Focus = base * C(0, 0, -scale * 5)
	if eye == 1 then
		if self.faded then
			self:uncover()
		end
	elseif now >= self.occlusion then
		-- Pass under overhead structures without losing the car in chase view.
		-- Never hide other vehicles or people, or objects in the driver's view.
		self.occlusion = now + 0.09
		local hidden = {}
		local targets = {
			base * V(0, scale, 0),
			base * V(-0.65 * scale, scale, -scale),
			base * V(0.65 * scale, scale, -scale),
		}
		for _, part in cam:GetPartsObscuringTarget(targets, { self.scene }) do
			if part:IsDescendantOf(self.root) then
				hidden[part] = if self.faded and self.faded[part]
					then self.faded[part]
					else part.LocalTransparencyModifier
				part.LocalTransparencyModifier = 0.95
			end
		end
		for part, amount in self.faded or {} do
			if part.Parent and not hidden[part] then
				part.LocalTransparencyModifier = amount
			end
		end
		self.faded = hidden
	end
end
return View
