-- Everyone drives a separate simulation. Only the streaming focus moves on
-- the server. Never accept positions, game outcomes or scripts from clients.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Http = game:GetService("HttpService")
Players.CharacterAutoLoads = false

local focus = {}
local routes = {}
local markers = Instance.new("Folder")
markers.Name = "Streaming"
markers.Parent = workspace
for _, folder in ReplicatedStorage.Routes:GetChildren() do
	local json = {}
	for i = 1, folder:GetAttribute("Count") do
		json[i] = folder[tostring(i)].Value
	end
	local d = Http:JSONDecode(table.concat(json))
	routes[folder.Name] = {
		origin = folder:GetAttribute("Origin"),
		scale = d.scale,
		points = d.points,
		start = d.start,
		goal = d.goal,
	}
end
local function attach(player)
	if focus[player] then
		return
	end
	local p = Instance.new("Part")
	p.Name = "DriverFocus"
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.Transparency = 1
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.Anchored = true
	p.Position = Vector3.new(0, 5, 60)
	p.Parent = markers
	focus[player] = { part = p, last = -1 }
	player.ReplicationFocus = p
end
Players.PlayerAdded:Connect(attach)
for _, plr in Players:GetPlayers() do
	attach(plr)
end
Players.PlayerRemoving:Connect(function(player)
	local state = focus[player]
	if state then
		state.part:Destroy()
		focus[player] = nil
	end
end)
ReplicatedStorage.StreamRoad.OnServerEvent:Connect(function(plr, key, index)
	if type(key) ~= "string" or type(index) ~= "number" or index ~= index then
		return
	end
	local state, r = focus[plr], routes[key]
	if not state or not r or os.clock() - state.last < 0.085 then
		return
	end
	state.last = os.clock()
	if r.points then
		local p = r.points[math.clamp(math.floor(index) + 1, 1, #r.points)]
		state.part.Position = r.origin + Vector3.new(p[2], p[3] + 2, p[4]) * r.scale
	else
		local u = math.clamp(index, 0, 1)
		local x = r.start[1] + (r.goal[1] - r.start[1]) * u
		local z = r.start[3] + (r.goal[3] - r.start[3]) * u
		state.part.Position = r.origin + Vector3.new(x, 2, z) * r.scale
	end
end)
