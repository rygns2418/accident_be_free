-- Local, asset-free traffic. The body pivot is the same ground reference as
-- the collision rectangle. All meshes point along local -Z.
local Models = {}
local S = 3.5
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local color = Color3.fromHex
local trim, glass, tire, bright = "252c32", "233b4a", "191d21", "c7d2d6"
local function part(model, paint, x, y, z, w, h, l, rot, shape)
	local o = Instance.new(if shape == "wedge" then "WedgePart" else "Part")
	o.Name = "Body"
	o.Size = V(w, h, l) * S
	o.CFrame = C(x * S, y * S, z * S) * (rot or CFrame.identity)
	o.Anchored = true
	o.CanCollide, o.CanTouch, o.CanQuery = false, false, false
	o.Color = color(paint)
	o.Material = Enum.Material.SmoothPlastic
	o.CastShadow = math.max(w, h, l) > 0.34
	if shape == "round" then
		o.Shape = Enum.PartType.Cylinder
	elseif shape == "ball" then
		o.Shape = Enum.PartType.Ball
	end
	o.Parent = model
	return o
end
local function root(label)
	local model = Instance.new("Model")
	model.Name = label
	local p = part(model, trim, 0, 0, 0, 0.05, 0.05, 0.05)
	p.Name = "Pivot"
	p.Transparency = 1
	model.PrimaryPart = p
	return { model = model, brakes = {}, signals = { {}, {} }, lights = {}, limbs = {} }
end
local function neon(p)
	p.Material = Enum.Material.Neon
	return p
end
local function wheel(m, x, y, z, r, w)
	local side = math.sign(x)
	part(m, tire, x, y, z, w, 2 * r, 2 * r, nil, "round")
	part(m, "84949d", x + side * w * 0.5, y, z, 0.024, r * 1.34, r * 1.34, nil, "round")
	part(m, trim, x + side * (w * 0.5 + 0.015), y, z, 0.013, r * 0.84, r * 0.84, nil, "round")
	part(m, bright, x + side * (w * 0.5 + 0.024), y, z, 0.013, r * 0.34, r * 0.34, nil, "round")
end
local function headlights(obj, m, x, y, z)
	local source = part(m, "f6fbff", x, y, z, 0.34, 0.082, 0.052)
	neon(source)
	local l = Instance.new("SpotLight")
	l.Angle = 70
	l.Brightness = 4.5
	l.Range = 60
	l.Enabled = false
	l.Parent = source
	table.insert(obj.lights, l)
end
local function lighting(obj, w, h, z)
	local m = obj.model
	for i, k in { -1, 1 } do
		local x = w * k
		table.insert(obj.brakes, part(m, "812128", x * 0.72, h, z + 0.012, w * 0.47, 0.122, 0.051))
		part(m, "f4efe4", x * 0.65, h - 0.037, z + 0.04, w * 0.18, 0.036, 0.016)
		table.insert(obj.signals[i], part(m, "965925", x * 0.9, h + 0.04, z + 0.044, 0.115, 0.048, 0.018))
		table.insert(obj.signals[i], part(m, "965925", x * 0.9, h + 0.04, -z - 0.025, 0.10, 0.047, 0.022))
		neon(part(m, "e6ebed", x * 0.67, h, -z - 0.018, w * 0.46, 0.081, 0.042))
	end
	part(m, "e6e6d8", 0, h - 0.18, z + 0.031, 0.52, 0.138, 0.026)
	part(m, "aab1aa", 0, h - 0.18, z + 0.046, 0.33, 0.056, 0.006)
end
local function sedan(obj, v)
	local m, paint = obj.model, v.paint
	local suv = v.kind == "suv" or v.kind == "taxi"
	local top = if suv then 1.68 else 1.46
	local sill = if suv then 0.98 else 0.87
	local len = if suv then 2.11 else 2.05
	part(m, trim, 0, 0.34, 0, 1.79, 0.28, 4.08)
	part(m, paint, 0, (sill + 0.33) / 2, 0, 1.86, sill - 0.33, len * 2)
	part(m, paint, 0, sill + 0.017, -1.54, 1.73, 0.068, 1.02, A(0.066, 0, 0))
	part(m, glass, 0, (top + sill) / 2, 0.19, 1.69, top - sill, 1.9)
	part(m, glass, 0, (top + sill) / 2, -1.12, 1.69, top - sill, 0.74, nil, "wedge")
	part(m, glass, 0, (top + sill) / 2, 1.45, 1.69, top - sill, 0.65, A(0, math.pi, 0), "wedge")
	part(m, paint, 0, top + 0.01, 0.19, 1.65, 0.065, 1.96)
	part(m, trim, 0, 0.535, -len - 0.008, 0.95, 0.214, 0.035)
	part(m, trim, 0, 0.40, len, 0.95, 0.072, 0.025)
	part(m, "474e52", 0, 0.726, len + 0.013, 1.36, 0.052, 0.019)
	part(m, bright, 0, 0.47, -len - 0.027, 0.9, 0.021, 0.011)
	for _, k in { -1, 1 } do
		part(m, trim, k * 0.849, (top + sill) / 2, 0.08, 0.04, top - sill, 0.108)
		part(m, paint, k * 0.852, (top + sill) / 2, 1.11, 0.055, top - sill, 0.113)
		part(
			m,
			paint,
			k * 0.853,
			(top + sill) / 2,
			-1.12,
			0.05,
			0.043,
			math.sqrt(0.74 ^ 2 + (top - sill) ^ 2),
			A(-math.atan((top - sill) / 0.74), 0, 0)
		)
		part(m, bright, k * 0.895, sill + 0.012, 0.08, 0.03, 0.028, 3.17)
		part(m, paint, k * 0.978, sill + 0.11, -0.765, 0.23, 0.118, 0.171)
		for _, z in { -0.075, 1.02 } do
			part(m, bright, k * 0.939, sill - 0.12, z, 0.024, 0.03, 0.166)
		end
		for _, z in { -1.34, 1.34 } do
			wheel(m, k * 0.853, 0.325, z, 0.325, 0.2)
		end
	end
	if v.kind == "taxi" then
		part(m, "72c6b3", 0, top + 0.143, 0, 0.45, 0.196, 0.22)
	end
	lighting(obj, 0.93, sill - 0.162, len)
	table.insert(obj.brakes, part(m, "8b2428", 0, top + 0.015, 1.187, 0.52, 0.045, 0.035))
end
local function tall(obj, v)
	local m = obj.model
	local bus = v.kind == "city_bus" or v.kind == "shuttle"
	local z = v.hl
	local w = if bus then 1.16 else 0.97
	local height = if v.kind == "city_bus" then 3.1 elseif v.kind == "shuttle" then 2.52 else 2.1
	local paint = if v.kind == "city_bus" then "248a9c" else v.paint
	local front = if bus then 0 else 1.16 - z
	local half = if bus then z else 1.16
	part(m, trim, 0, 0.47, 0, w * 1.9, 0.42, z * 2)
	part(m, paint, 0, 0.93, front, 2 * w, 1.03, half * 2)
	part(m, glass, 0, (1.34 + height) / 2, front, w * 1.99, height - 1.34, half * 2)
	part(m, if bus then "f3f3e7" else paint, 0, height, front, 2 * w, 0.136, half * 2)
	if bus then
		for _, k in { -1, 1 } do
			for i = -3, 3 do
				part(m, "192b32", k * w, (height + 1.36) / 2, i * half / 3.6, 0.04, height - 1.36, 0.076)
			end
			part(m, "f7efdf", k * w, 0.93, 0, 0.025, 0.36, z * 1.96)
		end
		for _, sign in { -1, 1 } do
			part(m, trim, 0, height - 0.26, sign * (z + 0.012), 1.96, 0.32, 0.037)
			for i = -5, 5 do
				neon(
					part(
						m,
						"61f3a0",
						i * 0.131,
						height - 0.26,
						sign * (z + 0.035),
						0.098,
						if i % 2 == 0 then 0.107 else 0.144,
						0.016
					)
				)
			end
		end
		part(m, "d5d9ce", 0, height + 0.13, 0.72, 1.86, 0.22, 3.8)
	else
		local van = v.kind == "box"
		part(
			m,
			if van then "e5e5dd" else paint,
			0,
			if van then 1.65 else 0.83,
			1.17,
			2 * w,
			if van then 2.45 else 0.44,
			z * 2 - 2.31
		)
		if van then
			for _, x in { -0.74, 0, 0.74 } do
				part(m, "778389", x, 1.67, z + 0.034, 0.046, 2.36, 0.038)
			end
		end
	end
	for _, k in { -1, 1 } do
		for _, side in { -1, 1 } do
			wheel(m, (w - 0.05) * k, 0.405, side * z * 0.638, 0.405, 0.237)
		end
	end
	lighting(obj, w, 0.76, z)
end
local function human(obj, v)
	local m, bike = obj.model, v.kind == "bike"
	local y = if bike then 0.18 else 0
	part(m, "efbf98", 0, 1.572 + y, 0, 0.28, 0.326, 0.27, nil, "ball")
	part(m, if bike then "eff0ed" else "423833", 0, 1.668 + y, 0.024, 0.309, 0.21, 0.309, nil, "ball")
	part(m, v.paint, 0, 1.104 + y, 0, 0.45, 0.674, 0.31, A(if bike then -0.27 else 0, 0, 0))
	for _, k in { -1, 1 } do
		local leg = part(m, "33415a", 0.117 * k, 0.438 + y, 0, 0.181, 0.79, 0.19)
		local arm = part(
			m,
			v.paint,
			0.27 * k,
			1.1 + y,
			if bike then -0.22 else 0,
			0.139,
			0.62,
			0.166,
			A(if bike then 0.91 else 0, 0, 0)
		)
		table.insert(obj.limbs, { leg, k, leg.CFrame })
		if not bike then
			table.insert(obj.limbs, { arm, -k, arm.CFrame })
		end
	end
	if bike then
		for _, z in { -0.546, 0.546 } do
			part(m, "22323c", 0, 0.325, z, 0.072, 0.65, 0.65, nil, "round")
			part(m, "889fa7", 0, 0.325, z, 0.076, 0.56, 0.56, nil, "round")
			part(m, "202b30", 0, 0.325, z, 0.083, 0.1, 0.1, nil, "round")
		end
		part(m, "e6b253", 0, 0.47, 0, 0.09, 0.08, 1.12)
		part(m, "d5e4e8", 0, 0.79, -0.45, 0.05, 0.88, 0.065, A(0.16, 0, 0))
		part(m, trim, 0, 1.159, -0.46, 0.58, 0.046, 0.046)
		part(m, "d77d33", 0, 0.74, 0.05, 0.056, 0.62, 0.077, A(0.1, 0, 0))
	end
end
function Models.actor(v)
	local obj = root(v.kind)
	if v.kind == "walk" or v.kind == "bike" then
		human(obj, v)
		if v.height then
			obj.model:ScaleTo(v.height)
			for _, pair in obj.limbs do
				pair[3] = pair[3].Rotation + pair[3].Position * v.height
			end
		end
	elseif v.kind == "shuttle" or v.kind == "city_bus" or v.kind == "box" or v.kind == "flatbed" then
		tall(obj, v)
	else
		sedan(obj, v)
	end
	return obj
end

-- Cabin dimensions are in metres. Build parts in each panel's local plane
-- before converting to studs so the bezels, glass and keys stay coplanar.
local function mounted(m, frame, paint, x, y, z, w, h, l, rot, shape)
	local p = frame * V(x, y, z)
	local body = part(m, paint, p.X, p.Y, p.Z, w, h, l, frame.Rotation * (rot or CFrame.identity), shape)
	body.CastShadow = false
	return body
end

local function screen(m, frame, name, width, px, py)
	local glassPanel = mounted(m, frame, "0a151e", 0, 0, -0.004, width, width * py / px, 0.008)
	glassPanel.Name = name
	local gui = Instance.new("SurfaceGui")
	gui.Name = name .. "UI"
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(px, py)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.Parent = glassPanel
	return gui
end

local forward = A(0, math.pi / 2, 0)
local function dashboard(obj)
	local m = obj.model
	local flat = CFrame.identity
	-- The raised instrument brow and central display follow the driver's
	-- line of sight. Their screens are populated by the live driving UI.
	local cluster = C(-0.36, 0.999, -0.838) * A(-0.155, 0, 0)
	local display = C(0.262, 1.008, -0.786) * A(0, -0.225, 0) * A(-0.155, 0, 0)
	mounted(m, flat, "1b2228", 0, 0.669, -0.913, 1.77, 0.41, 0.468)
	mounted(m, flat, "22292f", 0, 0.939, -0.973, 1.77, 0.156, 0.115)
	mounted(m, flat, "30353b", 0, 1.021, -1.029, 1.78, 0.068, 0.277, A(0.066, 0, 0))
	mounted(m, cluster, "1b2026", 0, 0, -0.076, 0.503, 0.206, 0.122)
	mounted(m, cluster, "4b545b", 0, 0, -0.015, 0.471, 0.182, 0.01)
	mounted(m, cluster, "0c1117", 0, 0, -0.010, 0.457, 0.174, 0.008)
	mounted(m, cluster, "2e353d", 0, 0.111, -0.047, 0.49, 0.021, 0.145)
	obj.cluster = screen(m, cluster, "Cluster", 0.395, 384, 144)
	mounted(m, display, "12171b", 0, 0, -0.035, 0.542, 0.227, 0.044)
	mounted(m, display, "68747a", 0, 0, -0.013, 0.53, 0.215, 0.01)
	mounted(m, display, "090f13", 0, 0, -0.007, 0.524, 0.208, 0.008)
	obj.display = screen(m, display, "Navigation", 0.442, 428, 180)
	mounted(m, display, "879299", -0.24, 0.063, 0.004, 0.019, 0.034, 0.034, forward, "round")
	mounted(m, display, "1f2428", -0.24, 0.063, 0.014, 0.007, 0.028, 0.028, forward, "round")
	mounted(m, display, "f1f4f6", -0.24, 0.072, 0.018, 0.002, 0.006, 0.003)
	for _, side in { -1, 1 } do
		for i = 1, (if side == -1 then 4 else 6) do
			local y = -0.078 + (i - 1) * 0.031
			mounted(m, display, "242b32", side * 0.24, y, -0.001, 0.03, 0.024, 0.005)
			mounted(
				m,
				display,
				"a6b4bd",
				side * 0.24,
				y,
				0.002,
				if i % 2 == 0 then 0.012 else 0.008,
				0.002,
				0.002
			)
		end
	end
	-- A continuous walnut strip, thin metal lip and long horizontal vents.
	local shelf = C(0, 0.845, -0.712) * A(-0.094, 0, 0)
	mounted(m, shelf, "705448", 0, 0, 0, 1.77, 0.119, 0.081).Material = Enum.Material.Wood
	mounted(m, shelf, "a7b0b3", 0, -0.062, 0.024, 1.77, 0.009, 0.04).Material = Enum.Material.Metal
	mounted(m, shelf, "181e24", 0, -0.151, 0.007, 1.76, 0.165, 0.083)
	for _, side in { -1, 1 } do
		local x = 0.73 * side
		mounted(m, flat, "2b333b", x, 1.005, -0.826, 0.303, 0.106, 0.175)
		mounted(m, flat, "a2a9ad", x, 0.966, -0.726, 0.227, 0.076, 0.062)
		mounted(m, flat, "0f1319", x, 0.966, -0.694, 0.213, 0.065, 0.009)
		for n = -1, 1 do
			mounted(m, flat, "44505b", x, 0.966 + n * 0.015, -0.688, 0.211, 0.004, 0.011)
		end
		mounted(m, flat, "bec4c6", x, 0.966, -0.679, 0.061, 0.007, 0.008)
		for n = -2, 2 do
			mounted(m, flat, "161d23", x, 1.06, -0.844 + n * 0.012, 0.157, 0.003, 0.007)
		end
	end
	mounted(m, shelf, "11191d", 0.271, -0.014, 0.043, 0.69, 0.054, 0.008)
	for i = -1, 1 do
		mounted(m, shelf, "47535c", 0.271, -0.014 + i * 0.012, 0.048, 0.687, 0.003, 0.006)
	end
	mounted(m, shelf, "1c2126", 0.177, -0.014, 0.052, 0.061, 0.051, 0.016)
	for i = -1, 1 do
		local a = i * math.pi * 2 / 3
		neon(
			mounted(
				m,
				shelf,
				"d03f39",
				0.177 + math.sin(a) * 0.008,
				-0.014 - math.cos(a) * 0.008,
				0.061,
				0.029,
				0.003,
				0.003,
				A(0, 0, a)
			)
		)
	end
	neon(mounted(m, shelf, "357588", 0.708, -0.044, 0.042, 0.348, 0.004, 0.005))
end

local function cabinShell(obj)
	local m, flat = obj.model, CFrame.identity
	-- Bonnet centre crease and recessed wipers just below the glass.
	mounted(m, flat, "365e71", 0, 0.886, -1.54, 1.76, 0.104, 1.035, A(-0.084, 0, 0))
	for i, side in { -1, 1 } do
		mounted(
			m,
			flat,
			"466f81",
			0.673 * side,
			0.941,
			-1.546,
			0.089,
			0.013,
			0.963,
			A(-0.084, -0.097 * side, 0)
		)
		mounted(m, flat, "192024", 0.384 * side, 1.035, -1.196, 0.698, 0.015, 0.029, A(0, 0.069, 0))
		mounted(m, flat, "222a30", 0.335 * side, 1.027, -1.166, 0.436, 0.015, 0.024, A(0, 0.261, 0))
		-- Slim A-pillars leave the side glass open for head checks.
		local pillar = C(0.871 * side, 1.384, -0.545) * A(0.787, 0, 0.044 * side)
		mounted(m, pillar, "10151b", 0, 0, 0, 0.086, 1.203, 0.068)
		mounted(m, pillar, "262c33", 0, 0, 0.012, 0.074, 1.203, 0.064)
		mounted(m, pillar, "434950", -0.032 * side, 0, 0.045, 0.004, 1.201, 0.003)
		local door = C(0.877 * side, 0, 0)
		mounted(m, door, "1c232a", 0, 0.677, 0, 0.105, 0.711, 1.872)
		mounted(m, door, "30373e", 0, 1.035, 0, 0.109, 0.046, 1.872)
		mounted(m, door, "6a5144", -0.052 * side, 0.914, 0, 0.012, 0.108, 1.662).Material = Enum.Material.Wood
		mounted(m, door, "9ba7ad", -0.058 * side, 0.856, 0, 0.008, 0.008, 1.662)
		neon(mounted(m, door, "35687b", -0.055 * side, 0.973, 0, 0.005, 0.004, 1.662))
		mounted(m, door, "0c1217", -0.061 * side, 0.926, -0.461, 0.011, 0.067, 0.25)
		mounted(m, door, "b4bbbf", -0.073 * side, 0.938, -0.479, 0.018, 0.018, 0.157, A(-0.097, 0, 0))
		mounted(m, door, "273138", -0.053 * side, 0.746, -0.123, 0.153, 0.079, 0.929)
		-- Indicator repeaters share the same blink phase as the exterior.
		mounted(m, door, "181f24", 0.112 * side, 1.116, -0.655, 0.255, 0.061, 0.088, A(0, 0, side * 0.339))
		local mirror = C(side * 1.173, 1.176, -0.637) * A(0, if side < 0 then 0.378 else -0.554, 0)
		mounted(m, mirror, "294c60", 0, 0, -0.059, 0.26, 0.157, 0.08)
		mounted(m, mirror, "131c22", 0, 0, -0.016, 0.271, 0.169, 0.03)
		mounted(m, mirror, "748c98", 0, 0, 0, 0.243, 0.141, 0.004)
		table.insert(
			obj.signals[i],
			mounted(m, mirror, "944a1c", 0.127 * side, -0.039, 0.004, 0.008, 0.041, 0.006)
		)
	end
end

local function steering(obj)
	local rim = root("Steering")
	local m = rim.model
	local count, radius = 40, 0.193
	local length = 2 * (radius + 0.021) * math.tan(math.pi / count)
	for i = 1, count do
		local a = math.pi * 2 * i / count
		local x, y = math.sin(a), math.cos(a)
		local grip = math.abs(x) > 0.867
		local width = if grip then 0.04 else 0.036
		part(
			m,
			if grip then "22282e" else "181f25",
			radius * x,
			radius * y,
			0,
			length,
			width,
			width,
			A(0, 0, -a),
			"round"
		)
	end
	part(m, "879da6", 0, radius, 0, 0.007, 0.037, 0.037, nil, "round")
	for _, side in { -1, 1 } do
		-- Thumb rests, satin spokes and paired rocker controls.
		part(m, "20272e", side * 0.164, 0.059, 0, 0.031, 0.058, 0.028, A(0, 0, -side * 0.27))
		part(m, "22292f", side * 0.113, -0.003, -0.004, 0.136, 0.06, 0.033)
		part(m, "a1aeb3", side * 0.119, -0.003, 0.013, 0.097, 0.052, 0.012)
		part(m, "0f151a", side * 0.119, -0.003, 0.019, 0.088, 0.046, 0.01)
		for _, offset in { -0.018, 0.018 } do
			local x = side * 0.119 + offset
			part(m, "282e34", x, -0.003, 0.024, 0.034, 0.042, 0.005)
			part(m, "a6afb3", x, -0.003, 0.027, 0.021, 0.008, 0.008, nil, "round")
			part(m, "cbd5d7", x, 0.011, 0.027, 0.008, 0.002, 0.002)
			part(m, "cbd5d7", x, -0.017, 0.027, 0.008, 0.002, 0.002)
		end
		part(m, "343e44", side * 0.041, -0.111, 0, 0.028, 0.158, 0.024, A(0, 0, -side * 0.206))
		part(m, "929da3", side * 0.035, -0.111, 0.011, 0.008, 0.143, 0.008, A(0, 0, -side * 0.206))
	end
	part(m, "3c464d", 0, -0.011, 0.003, 0.048, 0.146, 0.146, forward, "round")
	part(m, "10171d", 0, -0.011, 0.026, 0.014, 0.136, 0.136, forward, "round")
	part(m, "272e34", 0, -0.011, 0.034, 0.019, 0.129, 0.129, forward, "round")
	rim.model.Parent = obj.model
	obj.wheel = rim.model
	local stalk = root("IndicatorLever")
	part(stalk.model, "151b21", -0.15, 0, 0, 0.292, 0.027, 0.027, nil, "round")
	part(stalk.model, "272f35", -0.27, 0, 0, 0.098, 0.04, 0.04, nil, "round")
	part(stalk.model, "8f9a9f", -0.292, 0, 0, 0.005, 0.041, 0.041, nil, "round")
	stalk.model.Parent = obj.model
	obj.stalk = stalk.model
	part(obj.model, "151b21", -0.36, 0.942, -0.587, 0.132, 0.106, 0.231, A(-0.508, 0, 0))
	part(obj.model, "252d34", -0.185, 0.994, -0.556, 0.262, 0.028, 0.028, nil, "round")
	part(obj.model, "11181d", -0.104, 0.994, -0.556, 0.106, 0.04, 0.04, nil, "round")
end

function Models.player(view)
	local obj = root("Hybrid")
	if view == 1 then
		cabinShell(obj)
		dashboard(obj)
		steering(obj)
	else
		sedan(obj, { kind = "sedan", paint = "356678" })
	end
	for _, s in { -1, 1 } do
		headlights(obj, obj.model, s * 0.615, 0.721, if view == 1 then -2.071 else -2.085)
	end
	return obj
end

local function material(p, on, lit, off)
	p.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	p.Color = if on then lit else off
end
local red, redOff, amber, amberOff = color("ff3022"), color("781c20"), color("ffb627"), color("944a1c")
function Models.move(obj, cf, v, t, night, mirrored)
	if obj.prev ~= cf then
		obj.model:PivotTo(cf)
		obj.prev = cf
	end
	if obj.wheel and obj.angle ~= v.angle then
		obj.angle = v.angle
		obj.wheel:PivotTo(cf * C(-0.36 * S, 1.077 * S, -0.401 * S) * A(-0.21, 0, -v.angle * 14.6))
	end
	if obj.brake ~= v.brake then
		obj.brake = v.brake
		for _, p in obj.brakes do
			material(p, v.brake, red, redOff)
		end
	end
	local side = if v.hazard then 2 else v.signal or v.indicator or 0
	if obj.stalk and obj.lever ~= side then
		obj.lever = side
		local tilt = if side == 2 then 0 else -side * 0.083
		obj.stalk:PivotTo(cf * C(-0.36 * S, 0.994 * S, -0.556 * S) * A(0, 0, tilt))
	end
	if mirrored and side ~= 2 then
		side = -side
	end
	local flash = if (v.blink or t % 0.82) < 0.41 then side else 0
	if obj.flash ~= flash then
		obj.flash = flash
		for i, list in obj.signals do
			for _, p in list do
				material(p, flash == 2 or flash == i * 2 - 3, amber, amberOff)
			end
		end
	end
	if obj.night ~= night then
		obj.night = night
		for _, l in obj.lights do
			l.Enabled = night
		end
	end
	for _, pair in obj.limbs do
		local f = pair[2]
			* math.sin((t + (v.phase or 0)) * (if v.kind == "bike" then 11 elseif v.height then 5.7 else 8))
			* 0.45
			* math.min(1, v.speed)
		local limb = S * 0.31 * (v.height or 1)
		pair[1].CFrame = cf * pair[3] * C(0, limb, 0) * A(f, 0, 0) * C(0, -limb, 0)
	end
end
return Models
