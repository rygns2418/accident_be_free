-- Driving always takes place in metres, using the Godot map axes, +X right and -Z ahead.
-- Studs enter the calculation only at the workspace boundary in View.
local Road = {}
local sqrt, abs, sin, cos = math.sqrt, math.abs, math.sin, math.cos
function Road.approach(a, b, amount)
	return a + math.clamp(b - a, -amount, amount)
end
function Road.smooth(lo, hi, x)
	local t = math.clamp((x - lo) / (hi - lo), 0, 1)
	return t * t * (3 - 2 * t)
end
function Road.lerp(a, b, t)
	return a + (b - a) * t
end

function Road.index(list, s)
	local lo, hi = 1, #list
	while lo < hi do
		local m = math.ceil((lo + hi) / 2)
		if list[m][1] <= s then
			lo = m
		else
			hi = m - 1
		end
	end
	return lo
end
-- Sample any baked track. A sample stores distance, x/y/z and optional metadata.
function Road.sample(track, s)
	local i = math.min(Road.index(track, s), #track - 1)
	local a, b = track[i], track[i + 1]
	local f = (s - a[1]) / (b[1] - a[1])
	return a[2] + f * (b[2] - a[2]), a[3] + f * (b[3] - a[3]), a[4] + f * (b[4] - a[4]), a, b, f
end

function Road.frame(track, s, side)
	local x, y, z, a, b, f = Road.sample(track, s)
	local ax, ay, az = Road.sample(track, s - 0.85)
	local bx, by, bz = Road.sample(track, s + 0.85)
	local dx, dz = bx - ax, bz - az
	local len = math.max(0.0001, sqrt(dx * dx + dz * dz))
	local yaw = math.atan2(dx, -dz)
	return x - (side or 0) * dz / len, y, z + (side or 0) * dx / len, yaw, math.atan2(by - ay, len), a, b, f
end

-- The car is free to steer. Find its projection locally on the road after each
-- physics step, never snapping it to a lane, an intersection exit or the guide.
function Road.project(points, near, x, z, span)
	local i = math.floor(near) + 1
	local best, s = math.huge, 0
	for k = math.max(1, i - (span or 5)), math.min(#points - 1, i + (span or 5)) do
		local a, b = points[k], points[k + 1]
		local dx, dz = b[2] - a[2], b[4] - a[4]
		local rx, rz = x - a[2], z - a[4]
		local f = math.clamp((dx * rx + dz * rz) / math.max(0.00001, dx * dx + dz * dz), 0, 1)
		local dist = (rx - f * dx) ^ 2 + (rz - f * dz) ^ 2
		if dist < best then
			best, s = dist, a[1] + f * (b[1] - a[1])
		end
	end
	local px, y, pz, yaw, pitch = Road.frame(points, s)
	local lat = (x - px) * cos(yaw) + (z - pz) * sin(yaw)
	return s, lat, y, pitch, yaw, (x - px) * sin(yaw) - (z - pz) * cos(yaw)
end
function Road.bounds(points, s)
	local _, _, _, a, b, u = Road.sample(points, s)
	local near = if u < 0.5 then a else b
	local function number(k)
		if (a[k] == 0) ~= (b[k] == 0) or abs(a[k] - b[k]) > 1 then
			return near[k]
		end
		return a[k] + (b[k] - a[k]) * u
	end
	return number(5), number(6), number(7), near[8], number(9)
end

function Road.rampY(z)
	local u = math.clamp((27 - z) / 33.2, 0, 1)
	local f = if u < 0.12
		then 0.5 * u * u / 0.12
		elseif u > 0.88 then 0.88 - 0.5 * (1 - u) ^ 2 / 0.12
		else u - 0.06
	return 2.65 * (f / 0.88 - 1)
end

local CELL = 18
local function bucket(x, z)
	return math.floor(x / CELL) * 8192 + math.floor(z / CELL)
end
function Road.prepare(d)
	if d.grid then
		return
	end
	d.grid = {}
	for _, w in d.walls do
		local dx, dz = abs(w[5]) * w[3] + abs(w[6]) * w[4] + 2.5, abs(w[6]) * w[3] + abs(w[5]) * w[4] + 2.5
		for ix = math.floor((w[1] - dx) / CELL), math.floor((w[1] + dx) / CELL) do
			for iz = math.floor((w[2] - dz) / CELL), math.floor((w[2] + dz) / CELL) do
				local key = ix * 8192 + iz
				d.grid[key] = d.grid[key] or {}
				table.insert(d.grid[key], w)
			end
		end
	end
end

-- Minimum separation axis of two oriented rectangles. Keep the normal for
-- sliding along walls or backing away from a bumper in free drive.
function Road.overlap(p, x, z, hw, hl, ux, uz)
	local dx, dz = p.x - x, p.z - z
	local ax, az = cos(p.yaw), sin(p.yaw)
	local r, t = abs(ax * ux + az * uz), abs(ax * uz - az * ux)
	local n1, n2 = dx * ax + dz * az, dz * ax - dx * az
	local d1, d2 = 0.94 + hw * r + hl * t - abs(n1), 2.06 + hw * t + hl * r - abs(n2)
	if d1 <= 0 or d2 <= 0 then
		return
	end
	local n3, n4 = dx * ux + dz * uz, dz * ux - dx * uz
	local d3, d4 = hw + 0.94 * r + 2.06 * t - abs(n3), hl + 0.94 * t + 2.06 * r - abs(n4)
	if d3 <= 0 or d4 <= 0 then
		return
	end
	local d = math.min(d1, d2, d3, d4)
	if d == d3 then
		return d, ux * math.sign(n3), uz * math.sign(n3)
	end
	if d == d4 then
		return d, -uz * math.sign(n4), ux * math.sign(n4)
	end
	if d == d1 then
		return d, ax * math.sign(n1), az * math.sign(n1)
	end
	return d, -az * math.sign(n2), ax * math.sign(n2)
end
function Road.hit(d, p, actors)
	local walls = d.grid[bucket(p.x, p.z)]
	if walls then
		for _, w in walls do
			local delta, nx, nz = Road.overlap(p, w[1], w[2], w[3], w[4], w[5], w[6])
			if delta then
				return if w[7] == 1 then "bus" else "wall", delta, nx, nz
			end
		end
	end
	for _, v in actors do
		if not v.active or abs(v.x - p.x) > 10 or abs(v.z - p.z) > 10 or abs(v.y - p.y) > 2.5 then
			continue
		end
		local delta, nx, nz = Road.overlap(p, v.x, v.z, v.hw, v.hl, cos(v.yaw), sin(v.yaw))
		if delta then
			return v.kind, delta, nx, nz, v
		end
	end
end
function Road.busEdge(d, s)
	for _, band in d.busSpans do
		if s < band[1] then
			break
		end
		if s <= band[2] then
			local _, _, _, a, b, f = Road.sample(d.points, s)
			local edge = if a[7] == 0 then b[7] elseif b[7] == 0 then a[7] else Road.lerp(a[7], b[7], f)
			return edge - d.busHalfWidth
		end
	end
	return nil
end
function Road.inBus(d, p)
	if p.side > 1.2 then
		return false
	end
	local near = false
	for _, band in d.busSpans do
		if p.s >= band[1] - 3.6 and p.s <= band[2] + 3.6 then
			near = true
			break
		end
	end
	if not near then
		return false
	end
	local r, t = cos(p.yaw), sin(p.yaw)
	for i = -1, 1 do
		for k = -1, 1 do
			local x, z = p.x + 0.94 * i * r + 2.06 * k * t, p.z + 0.94 * i * t - 2.06 * k * r
			local s, side = Road.project(d.points, p.s, x, z, 8)
			local line = Road.busEdge(d, s)
			if line and side < line and side > Road.bounds(d.points, s) then
				return true
			end
		end
	end
	for _, tip in d.tips do
		local x, z = tip[1] - p.x, tip[2] - p.z
		if abs(x * r + z * t) < 0.94 and abs(x * t - z * r) < 2.06 then
			return true
		end
	end
	return false
end

function Road.phase(d, id, time)
	local t = (time + (if id == 0 then 0 else d.lights[id].cycle)) % 34
	return if t < 20 then 0 elseif t < 23 then 1 else 2
end
return Road
