-- Ensure the ordinary Studio place is self-contained and matches its sources.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local name = require("@lune/process").args[1] or "AccidentBefree.rbxl"
local place = roblox.deserializePlace(fs.readFile(name))
local world = place:GetService("Workspace")
local storage = place:GetService("ReplicatedStorage")
local server = place:GetService("ServerScriptService")
local player = place:GetService("StarterPlayer")
local expected = {}
for _, f in fs.readDir("src") do
	local module = f:match("^(.+)%.luau$")
	if module then
		local script = if module == "Start.client"
			then player.StarterPlayerScripts.AccidentBefree
			elseif module == "Focus.server" then server.RoadFocus
			else storage.Drive[module]
		assert(script.Source == fs.readFile("src/" .. f), f .. " differs from the embedded script")
		assert(not script.Source:find("PORT_REPORT"), "Studio-only source in release")
		expected[script:GetFullName()] = true
	end
end
local chat = place:GetService("TextChatService")
for _, key in { "Station", "Home" } do
	local d = serde.decode("json", fs.readFile(".work/" .. key .. ".route"))
	for _, cue in d.prompts do
		assert(
			cue[2] == "chime" or storage.Drive.NavigationVoice:GetAttribute(cue[2]),
			"missing phrase " .. cue[2]
		)
	end
end
assert(not chat.ChatWindowConfiguration.Enabled and not chat.ChatInputBarConfiguration.Enabled)
assert(
	world.Map.Station["0000 m"].Signs["우리마트"].Face.Text.Text == "우리마트",
	"guide sign missing"
)
assert(world.StreamingEnabled and world.StreamingMinRadius >= 300)
assert(world.CurrentCamera and world.CurrentCamera:IsA("Camera"))
assert(#world.Map:GetChildren() == 8 and #storage.Routes:GetChildren() == 8)
local total, scripts, remotes = 0, 0, 0
for _, item in place:GetDescendants() do
	if item:IsA("BasePart") then
		local size = item.Size
		assert(
			item.Anchored
				and math.min(size.X, size.Y, size.Z) > 0.0099
				and math.max(size.X, size.Y, size.Z) <= 2048.01
		)
		local cf = item.CFrame
		assert(cf.Position.Magnitude < 50000 and math.abs(cf.RightVector:Dot(cf.UpVector)) < 0.002)
		total += 1
	elseif item:IsA("LuaSourceContainer") then
		assert(expected[item:GetFullName()], "unexpected script: " .. item:GetFullName())
		scripts += 1
	elseif item:IsA("RemoteEvent") then
		assert(item.Name == "StreamRoad")
		remotes += 1
	end
end
assert(total >= 200000 and scripts > 10 and remotes == 1)
for _, id in { "Station", "Home", "Alley", "ThirdLane", "Ramp", "Night", "School", "Crossing" } do
	local items = world.Map[id]:GetDescendants()
	assert(#items >= 1000)
	local folder = storage.Routes[id]
	local segments = {}
	for i = 1, folder:GetAttribute("Count") do
		segments[i] = folder[tostring(i)].Value
	end
	local text = table.concat(segments)
	local data = serde.decode("json", text)
	assert(data.key == id and #data.walls >= 30)
	if fs.isFile(".work/" .. id .. ".route") then
		assert(text == fs.readFile(".work/" .. id .. ".route"), "stale road data: " .. id)
	end
	if data.length then
		assert(data.length > 4400 and #data.profiles == 128 and #data.turns == 5)
		assert(world.Map[id]:FindFirstChild("Arrow", true).Face.Text.Text ~= "")
	end
	print(id, #items, "instances", #text, "route bytes")
end
print(name, total, "parts,", scripts, "matching scripts,", remotes, "streaming remote")
