-- Lune offline build. All scenery becomes native Parts in an ordinary place.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local r = require("@lune/roblox")
local args = require("@lune/process").args
local V, CF, RGB, E = r.Vector3.new, r.CFrame, r.Color3, r.Enum
local output = args[1] or ".work/Rebuilt.rbxl"
local full = args[2] == "full"
local test = full or args[2] == "test"
assert(not test or output:match("^%.work[/\\]"), "Use a temporary test file in .work")
assert(not fs.isFile(output .. ".lock"), "Close this place in Roblox Studio first")
local g = r.Instance.new("DataModel")
local function new(class, name, parent)
	local object = r.Instance.new(class)
	object.Name = name
	object.Parent = parent
	return object
end
local function scriptFile(class, parent, name, path)
	local object = new(class, name, parent)
	object.Source = fs.readFile(path)
	return object
end
local workspace = g:GetService("Workspace")
workspace.StreamingEnabled = true
workspace.StreamingMinRadius = 320
workspace.StreamingTargetRadius = 1024
workspace.FallenPartsDestroyHeight = -500
local light = g:GetService("Lighting")
-- Setting the serialized technology keeps older loaders from opening the
-- place in retired Compatibility lighting before applying the current style.
light.Technology = E.Technology.ShadowMap
light.LightingStyle = E.LightingStyle.Realistic
light.PrioritizeLightingQuality = false
light.ShadowSoftness = 0.4
light.TimeOfDay = "14:30:00"
light.Brightness = 2.35
light.GeographicLatitude = 37
light.EnvironmentDiffuseScale = 0.4
light.EnvironmentSpecularScale = 0.38
light.GlobalShadows = true
light.Ambient = RGB.fromRGB(86, 92, 103)
light.OutdoorAmbient = RGB.fromRGB(148, 153, 158)
light.FogColor = RGB.fromRGB(200, 214, 225)
light.FogStart = 450
light.FogEnd = 1180
local cam = new("Camera", "Camera", workspace)
cam.CFrame = CF.lookAt(V(3, 16, 77), V(-4, 9, 12))
cam.Focus = CF.new(-4, 9, 12)
cam.FieldOfView = 61
workspace.CurrentCamera = cam
local storage = g:GetService("ReplicatedStorage")
local maps = new("Folder", "Map", workspace)
local routeData = new("Folder", "Routes", storage)
local code = new("Folder", "Drive", storage)
local server = g:GetService("ServerScriptService")
local starterGui = g:GetService("StarterGui")
starterGui.ScreenOrientation = E.ScreenOrientation.LandscapeSensor
-- This solo trainer has no in-game messaging. Do not cover the navigation panel.
local chat = g:GetService("TextChatService")
chat.ChatVersion = E.ChatVersion.TextChatService
chat.CreateDefaultTextChannels = false
chat.CreateDefaultCommands = false
new("ChatWindowConfiguration", "ChatWindowConfiguration", chat).Enabled = false
new("ChatInputBarConfiguration", "ChatInputBarConfiguration", chat).Enabled = false
local player = g:GetService("StarterPlayer")
local starter = new("StarterPlayerScripts", "StarterPlayerScripts", player)
new("RemoteEvent", "StreamRoad", storage)

local paints = {}
local function color(hex)
	if not paints[hex] then
		paints[hex] = RGB.fromHex(hex)
	end
	return paints[hex]
end
local function partTemplate(className, name)
	local p = r.Instance.new(className)
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.Material = E.Material.SmoothPlastic
	p.TopSurface = E.SurfaceType.Smooth
	p.BottomSurface = E.SurfaceType.Smooth
	return p
end
local templates = {
	B = partTemplate("Part", "Block"),
	C = partTemplate("Part", "Cylinder"),
	O = partTemplate("Part", "Crown"),
	N = partTemplate("Part", "Light"),
	S = partTemplate("Part", "Sign"),
	P = partTemplate("Part", "Lamp"),
	W = partTemplate("WedgePart", "Edge"),
	R = partTemplate("Part", "Strip"),
}
templates.C.Shape = E.PartType.Cylinder
-- Native ball Parts collapse all three diameters to the smallest one.
-- Use the built-in Sphere mesh for ellipsoids, including tree crowns and cars.
new("SpecialMesh", "Profile", templates.O).MeshType = E.MeshType.Sphere
templates.N.Material = E.Material.Neon
templates.P.Transparency = 1
templates.S.Transparency = 1
for _, key in { "S", "N", "P", "W", "R" } do
	templates[key].CastShadow = false
end
local function sign(p, label, w, h)
	local gui = new("SurfaceGui", "Face", p)
	gui.Face = E.NormalId.Back
	gui.CanvasSize = r.Vector2.new(math.max(48, math.round(104 * w / h)), 104)
	gui.SizingMode = E.SurfaceGuiSizingMode.FixedSize
	gui.LightInfluence = 0.15
	gui.MaxDistance = math.clamp(h * 130, 110, 600)
	gui.ClipsDescendants = false
	local text = new("TextLabel", "Text", gui)
	text.Size = r.UDim2.fromScale(1, 1)
	text.TextColor3 = p.Color
	text.BackgroundTransparency = 1
	text.FontFace = r.Font.fromEnum(E.Font.GothamBold)
	text.TextScaled = true
	text.Text = label
end
local total = 0
local function add(templateParent, row, scale, x0, z0)
	local id, hex, tag = row[1], row[2], row[3]
	local p = templates[id]:Clone()
	local sx, sy, sz = row[7] * scale, row[8] * scale, row[9] * scale
	p.Size = V(math.max(0.01, sx), math.max(0.01, sy), math.max(0.01, sz))
	p.Color = color(hex)
	local x = V(row[10], row[11], row[12]).Unit
	local z = x:Cross(V(row[13], row[14], row[15])).Unit
	local at = V((row[4] + x0) * scale, row[5] * scale, (row[6] + z0) * scale)
	p.CFrame = CF.fromMatrix(at, x, z:Cross(x), z)
	if id == "O" and math.abs(sx - sy) < 0.05 and sz < sy * 0.58 then
		-- Use a true disc for the face of a signal or speed-limit sign.
		p:FindFirstChild("Profile"):Destroy()
		p.Shape = E.PartType.Cylinder
		p.Size = V(sz, sx, sx)
		p.CFrame = CF.fromMatrix(at, z, x, z:Cross(x))
		if tag == "" then
			p.Name = "Disc"
		end
	elseif id == "O" and sy > 2 and sx > 3 and sz > 3 then
		p.Material = E.Material.Grass
	end
	if tag ~= "" then
		p.Name = tag
		p.CastShadow = false
	elseif math.min(sx, sy, sz) < 0.12 then
		p.CastShadow = false
	elseif id == "B" and sy > 12 and sx > 6 and sz > 6 then
		p.Name = "Building"
		p.Material = E.Material.Concrete
	end
	if id == "R" or id == "W" then
		if math.min(sx, sy, sz) > 0.1 then
			p.CanCollide = true
			p.Material = if hex == "555456" or hex == "525152"
				then E.Material.Asphalt
				else E.Material.Concrete
		end
	elseif id == "B" and sy <= 0.51 and sx > 9 and sz > 9 then
		p.CanCollide = true
		if hex == "47494a" then
			p.Material = E.Material.Asphalt
		end
	elseif id == "S" then
		if tag == "" then
			p.Name = row[16]
		end
		sign(p, row[16], sx, sy)
	elseif id == "P" then
		local glow = new("PointLight", "Glow", p)
		glow.Range = math.min(60, row[16] * scale)
		glow.Color = p.Color
		glow.Brightness = 2.0
	end
	p.Parent = templateParent
	total += 1
end

local names = { "Station", "Home", "Alley", "ThirdLane", "Ramp", "Night", "School", "Crossing" }
for _, name in names do
	local dir = new("Folder", name, maps)
	local info = fs.readFile(".work/" .. name .. ".route")
	local data = serde.decode("json", info)
	-- Keep JSON pieces small and end on a UTF-8 character boundary.
	local folder = new("Folder", name, routeData)
	local first, idx = 1, 0
	while first <= #info do
		local last = math.min(first + 94999, #info)
		while last < #info and string.byte(info, last + 1) >= 128 and string.byte(info, last + 1) < 192 do
			last -= 1
		end
		idx += 1
		local item = new("StringValue", tostring(idx), folder)
		item.Value = string.sub(info, first, last)
		first = last + 1
	end
	folder:SetAttribute("Count", idx)
	folder:SetAttribute("Length", data.length or 0)
	folder:SetAttribute("Origin", V(data.origin[1], 0, data.origin[2]) * data.scale)
	folder:SetAttribute("Scale", data.scale)
	local files = fs.readFile(".work/" .. name .. ".parts")
	local count = total
	local buckets = {}
	for line in string.gmatch(files, "[^\r\n]+") do
		local group, band, rows = table.unpack(serde.decode("json", line))
		if not buckets[group] then
			buckets[group] = new("Folder", group, dir)
		end
		local parent = buckets[group]:FindFirstChild(band) or new("Folder", band, buckets[group])
		for _, row in rows do
			add(parent, row, data.scale, data.origin[1], data.origin[2])
		end
	end
	print(name, total - count)
end
local function source()
	local files = fs.readDir("src")
	table.sort(files)
	for _, file in files do
		local name = file:match("^(.*)%.luau$")
		if not name then
			continue
		end
		if name == "Start.client" then
			scriptFile("LocalScript", starter, "AccidentBefree", "src/" .. file)
		elseif name == "Focus.server" then
			scriptFile("Script", server, "RoadFocus", "src/" .. file)
		else
			scriptFile("ModuleScript", code, name, "src/" .. file)
		end
	end
	-- Share the original offline script's fixed Korean lines, never recorded audio.
	local lines = fs.readFile("../../tools/byeongjeom_navigation.ps1")
	for key, phrase in lines:gmatch('%s+(%w+) = "([^"\r\n]+)"') do
		if phrase:sub(-1) == "." then
			code.NavigationVoice:SetAttribute(key, phrase)
		end
	end
	if test then
		scriptFile("Script", server, "PortTest", "tests/Studio.server.luau")
		local run = starter:FindFirstChild("AccidentBefree")
		run.Source = run.Source .. "\n" .. fs.readFile("tests/Studio.client.luau")
		new("RemoteEvent", "PortReport", storage)
		if full then
			scriptFile("ModuleScript", storage, "CourseChecks", "tests/drive.luau")
			scriptFile("ModuleScript", storage, "ShortChecks", "tests/short.luau")
		end
	end
end
source()
local binary = r.serializePlace(g)
assert(#binary < 100 * 1024 * 1024 and total > 185000)
fs.writeFile(output, binary)
print("Wrote", output, #binary, "bytes", total, "native parts")
