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

function Models.player(view)
	local obj = root("Hybrid")
	local m = obj.model
	if view ~= 1 then
		sedan(obj, { kind = "sedan", paint = "356678" })
	else
		-- Leave the windscreen and side windows clear for shoulder checks.
		part(m, "386173", 0, 0.837, -1.54, 1.81, 0.117, 1.03, A(0.061, 0, 0))
		part(m, "17252d", 0, 0.759, -0.765, 1.859, 0.382, 0.615, A(0.049, 0, 0))
		part(m, "394753", 0, 0.953, -0.796, 1.861, 0.061, 0.543, A(0.12, 0, 0))
		part(m, "17232c", -0.36, 0.985, -0.73, 0.63, 0.095, 0.345, A(0.07, 0, 0))
		part(m, "111d22", -0.36, 0.96, -0.542, 0.605, 0.156, 0.035, A(0.14, 0, 0))
		part(m, "afb9bb", 0, 0.917, -0.453, 1.76, 0.014, 0.028)
		part(m, "17222a", 0.242, 0.95, -0.541, 0.412, 0.214, 0.047, A(-0.07, -0.13, 0))
		part(m, "1a4650", 0.24, 0.955, -0.511, 0.389, 0.186, 0.014, A(-0.07, -0.13, 0))
		for _, k in { -1, 1 } do
			part(m, "172129", k * 0.874, 1.243, -0.674, 0.087, 1.102, 0.095, A(0.713, 0, k * 0.073))
			part(m, "26333e", k * 0.892, 0.71, -0.017, 0.092, 0.32, 1.72)
			part(m, "c1c5c6", k * 0.864, 0.838, -0.017, 0.031, 0.018, 1.6)
			part(m, "202832", k * 1.004, 0.98, -0.496, 0.257, 0.174, 0.174)
			part(m, "8ca9b3", k * 1.004, 0.98, -0.404, 0.231, 0.14, 0.017)
		end
		local wheel = root("Wheel")
		for i = 1, 32 do
			local a = math.pi * i / 16
			part(
				wheel.model,
				if i == 32 then "a6dbd2" else "131c22",
				0.197 * math.sin(a),
				0.197 * math.cos(a),
				0,
				0.048,
				0.034,
				0.034,
				A(0, 0, -a)
			)
		end
		part(wheel.model, "202c31", 0, 0, 0, 0.397, 0.054, 0.028)
		part(wheel.model, "17222a", 0, -0.021, 0.009, 0.178, 0.121, 0.044)
		part(wheel.model, "687d83", 0, -0.11, 0, 0.046, 0.15, 0.028)
		wheel.model.Parent = m
		obj.wheel = wheel.model
	end
	if view == 1 then
		for _, s in { -1, 1 } do
			headlights(obj, m, s * 0.615, 0.721, -2.071)
		end
	else
		for _, s in { -1, 1 } do
			headlights(obj, m, s * 0.615, 0.721, -2.085)
		end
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
	if obj.wheel then
		obj.wheel:PivotTo(cf * C(-0.36 * S, 0.993 * S, -0.391 * S) * A(-0.334, 0, -v.angle * 14.6))
	end
	if obj.brake ~= v.brake then
		obj.brake = v.brake
		for _, p in obj.brakes do
			material(p, v.brake, red, redOff)
		end
	end
	local side = if v.hazard then 2 else v.signal or v.indicator or 0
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
