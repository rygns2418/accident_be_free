-- Independent two-sided lane audit. Compare rectangles on the baked actor
-- paths with the Godot bus-lane footprints, down to bumper corners in turns.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Road = require("../src/Road")
local function read(name)
	return serde.decode("json", fs.readFile(".work/" .. name))
end
local function cell(x, z)
	return math.floor(x / 9) * 8192 + math.floor(z / 9)
end
local function index(name)
	local grid = {}
	for _, row in read(name .. ".bus") do
		local s, poly = table.unpack(row)
		local xmin, xmax, zmin, zmax = math.huge, -math.huge, math.huge, -math.huge
		local axes = {}
		for k, v in poly do
			local w = poly[k % 4 + 1]
			local x, z = v[1], v[2]
			xmin, xmax, zmin, zmax =
				math.min(x, xmin), math.max(x, xmax), math.min(z, zmin), math.max(z, zmax)
			local rx, rz = z - w[2], w[1] - x
			local lo, hi = math.huge, -math.huge
			for _, pt in poly do
				local t = pt[1] * rx + pt[2] * rz
				lo, hi = math.min(lo, t), math.max(hi, t)
			end
			axes[k] = { rx, rz, lo, hi }
		end
		local strip = { s = s, v = poly, axes = axes, x0 = xmin, x1 = xmax, z0 = zmin, z1 = zmax }
		for ix = math.floor((xmin - 6) / 9), math.floor((xmax + 6) / 9) do
			for iz = math.floor((zmin - 6) / 9), math.floor((zmax + 6) / 9) do
				local key = ix * 8192 + iz
				grid[key] = grid[key] or {}
				table.insert(grid[key], strip)
			end
		end
	end
	return grid
end
local function overlap(q, x, z, r, t, w, h)
	for _, a in q.axes do
		local center = x * a[1] + z * a[2]
		local radius = w * math.abs(r * a[1] + t * a[2]) + h * math.abs(t * a[1] - r * a[2])
		if center + radius <= a[3] or center - radius >= a[4] then
			return false
		end
	end
	local umin, umax, vmin, vmax = math.huge, -math.huge, math.huge, -math.huge
	for _, pt in q.v do
		local dx, dz = pt[1] - x, pt[2] - z
		local u, v = dx * r + dz * t, dz * r - dx * t
		umin, umax = math.min(umin, u), math.max(umax, u)
		vmin, vmax = math.min(vmin, v), math.max(vmax, v)
	end
	return umax > -w and umin < w and vmax > -h and vmin < h
end
local function intrusion(grid, x, z, yaw, w, h)
	local group = grid[cell(x, z)]
	if not group then
		return nil
	end
	local r, t = math.cos(yaw), math.sin(yaw)
	local rx, rz = w * math.abs(r) + h * math.abs(t), w * math.abs(t) + h * math.abs(r)
	for _, q in group do
		if x + rx < q.x0 or x - rx > q.x1 or z + rz < q.z0 or z - rz > q.z1 then
			continue
		end
		if overlap(q, x, z, r, t, w, h) then
			return q.s
		end
	end
	return nil
end
local bad = 0
for _, key in { "Station", "Home" } do
	local d = read(key .. ".route")
	local grid = index(key)
	local samples = 0
	local busUses = 0
	for i, v in d.fleet do
		if v.role == "bus_lane" then
			assert(v.kind == "city_bus")
			busUses += 1
			continue
		end
		local path = d.tracks[v.path]
		local start = if v.speed == 0 then v.start else d.busSpans[1][1] - 75
		local finish = if v.speed == 0 then v.start else d.busSpans[#d.busSpans][2] + 75
		-- Forward actors begin at their actual spawn, so a later turn pocket
		-- cannot be driven through earlier junctions. Oncoming cars recycle.
		if v.speed > 0 and v.role ~= "opposite" then
			start = math.max(v.start, start)
		end
		if v.speed > 0 and v.role == "opposite" and v.entry > 0 then
			finish = math.min(v.start, finish)
		end
		local first, last
		for s = start, finish, 0.25 do
			local x, _, z, yaw, _, info = Road.frame(path, s)
			if info[5] == 0 then
				continue
			end
			samples += 1
			local at = intrusion(grid, x, z, yaw, v.wide * 0.5, v.long * 0.5)
			if at then
				first = first or s
				last = s
			end
		end
		if first then
			bad += 1
			print(key, i, v.role, v.kind, v.start, "suspect", first, last)
		end
	end
	assert(samples > 5000 and busUses > 0)
	print(key, "footprints tested", samples)
end
assert(bad == 0, "ordinary traffic enters bus reservations")
