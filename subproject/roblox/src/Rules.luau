local Road = require(if script then script.Parent.Road else "./Road")
local Rules = { speedBuffer = 5, overSeconds = 1.5, slowSeconds = 9 }
local abs = math.abs
local function signed(p, side)
	return not p.hazard and (p.signal == side or p.signal == 0 and p.grace > 0 and p.auto == side)
end

local function missing(p, side, turn, practice)
	if not signed(p, side) then
		return "signal"
	end
	if not turn and not practice then
		return
	end
	if turn and side > 0 and p.left <= 0 then
		return if p.right <= 0 then "both" else "left"
	end
	if side > 0 and p.right <= 0 then
		return "right"
	end
	if side < 0 and p.left <= 0 then
		return "left"
	end
end
local function requireMove(g, side, turn, reason)
	if reason == "signal" then
		g:fail(
			"방향지시등 미사용",
			if side > 0
				then "움직이기 전에 X로 오른쪽 깜빡이를 켜세요."
				else "움직이기 전에 Z로 왼쪽 깜빡이를 켜세요."
		)
	elseif reason then
		local title = if reason == "both" then "좌우" elseif reason == "left" then "좌측" else "우측"
		local msg = if turn and side > 0
			then "우회전 전에 Q와 E로 양쪽을 살피세요. 확인은 4초간 유효합니다."
			elseif side < 0 then "Q로 왼쪽을 살핀 뒤 진입하세요."
			else "E로 오른쪽을 살핀 뒤 진입하세요."
		g:fail(title .. " 미확인", msg)
	else
		local p = g.p
		p.left, p.right, p.grace, p.used = 0, 0, 0, p.lastLook ~= 0
	end
end

local function across(line, x, z)
	local rx, rz = x - line[1], z - line[2]
	return rx * line[3] + rz * line[4], rx * line[4] - rz * line[3]
end
function Rules.short(g, ox, oz)
	local d, p = g.d, g.p
	if p.speed <= 0 then
		p.pending = 0
		return
	end
	for i, line in d.lines do
		local a = across(line, ox, oz)
		local b = across(line, p.x, p.z)
		if a == 0 or a * b > 0 or (p.lastLine == i and g.t - p.lastMove < 0.7) then
			continue
		end
		local t = a / (a - b)
		local _, at = across(line, Road.lerp(ox, p.x, t), Road.lerp(oz, p.z, t))
		if at >= 0 and at <= line[5] then
			local side = math.sign(b - a)
			requireMove(g, side, false, missing(p, side, false, false))
			p.lastLine, p.lastMove, p.pending = i, g.t, 0
			break
		end
	end
	-- The ramp has a yield line, but no intersection turn or lane crossing.
	if #d.entry == 0 or g.result then
		return
	end
	local _, at = across(d.entry, p.x, p.z)
	if at < 0 or at > d.entry[5] or (d.key == "Crossing" and not g.state.entered) then
		p.pending = 0
		return
	end
	local dot = math.sin(p.yaw) * d.entry[3] - math.cos(p.yaw) * d.entry[4]
	if abs(dot) < math.sin(math.rad(5)) then
		p.pending = 0
		return
	end
	local side = math.sign(dot)
	if p.turn == side then
		return
	end
	if p.pending ~= side then
		p.pending, p.reason = side, missing(p, side, true, false)
	end
	if abs(dot) < math.sin(math.rad(14)) then
		return
	end
	p.turn, p.pending = side, 0
	requireMove(g, side, true, if signed(p, side) then p.reason else "signal")
end
function Rules.maneuver(d, prev, lat, s, x)
	if s < prev then
		return 0
	end
	for _, v in d.turns do
		if prev < v[1] and s >= v[1] then
			return 2 * v[2]
		end
	end
	local _, _, _, _, old = Road.bounds(d.points, prev)
	local _, _, _, _, new = Road.bounds(d.points, s)
	if old ~= 0 or new ~= 0 then
		if old == 0 then
			old = new
		end
		if new == 0 then
			new = old
		end
		if lat < old and x >= new then
			return 1, new
		elseif lat > old and x <= new then
			return -1, new
		end
	end
	if x ~= lat then
		for i, line in d.dividers do
			if lat < line and x >= line or lat > line and x <= line then
				local _, _, _, mask = Road.bounds(d.points, Road.lerp(prev, s, (line - lat) / (x - lat)))
				if bit32.btest(mask, 2 ^ (i - 1)) then
					return math.sign(x - lat), line
				end
			end
		end
	end
	return 0
end
local function speed(g, dt)
	local d, p = g.d, g.p
	local kmh = math.round(abs(p.speed) * 3.6)
	p.over = if kmh > g.limit + Rules.speedBuffer then p.over + dt else 0
	if p.over >= Rules.overSeconds - 1e-6 then
		g:fail(
			"제한속도 초과",
			string.format("%d km/h 구간입니다. 지금 속도는 %d km/h예요.", g.limit, kmh)
		)
		return
	end
	local min = if g.limit == 60 then 25 elseif g.limit == 50 then 22 else 12
	local clear = kmh < min and p.speed >= 0 and p.s > 140 and p.s < d.length - 343 and not g.state.danger
	if clear then
		for _, v in d.turns do
			if p.s > v[3] - 55 and p.s < v[3] + 18 then
				clear = false
				break
			end
		end
		for _, v in d.caution do
			if abs(p.s - v[1]) < v[2] then
				clear = false
				break
			end
		end
		for i, v in d.lights do
			local gap = v.bar - p.s
			if gap > -3 and gap < 65 and Road.phase(d, i, g.t) ~= 0 then
				clear = false
				break
			end
		end
		for _, a in g.actors do
			if a.active then
				local dx, dz = a.x - p.x, a.z - p.z
				local ahead = dx * math.sin(p.yaw) - dz * math.cos(p.yaw)
				local side = dx * math.cos(p.yaw) + dz * math.sin(p.yaw)
				if ahead > -2 and ahead < 40 and (abs(side) < 2.5 or a.cross) then
					clear = false
					break
				end
			end
		end
	end
	p.slow = if clear then p.slow + dt else 0
	if p.slow >= Rules.slowSeconds then
		g:fail(
			"주행 속도 부족",
			"앞이 트인 도로에서 9초간 "
				.. min
				.. " km/h 미만으로 주행했습니다. 주변 흐름을 확인하세요."
		)
	end
end

local function gapCheck(g, x)
	local p = g.p
	for _, v in g.actors do
		if not v.active or v.dir == -1 or not v.s or abs(v.s - p.s) > 45 then
			continue
		end
		local _, lateral = Road.project(g.d.points, v.s, v.x, v.z, 9)
		if abs(lateral - x) > 1.62 or math.cos(v.yaw - p.axis) < 0.72 then
			continue
		end
		local ahead = v.s > p.s
		local following = if ahead then p.speed else v.speed
		local closing = (p.speed - v.speed) * (if ahead then 1 else -1)
		if abs(v.s - p.s) - v.hl - 2.06 < math.max(1 + 0.48 * following, 1.4 * closing) then
			g:fail(
				"진입 간격 부족",
				if ahead
					then "진입할 차로의 앞차와 거리를 확보하세요."
					else "옆 차로에서 다가오는 뒤차를 먼저 보내세요."
			)
			return
		end
	end
end

function Rules.course(g, prev, lat, dt)
	local p, d = g.p, g.d
	local s, x = p.s, p.side
	g.limit = d.zones[Road.index(d.zones, s)][2]
	local median, outer = Road.bounds(d.points, s)
	local near = false
	for _, j in d.junctions do
		if abs(j - s) < 15 then
			near = true
			break
		end
	end
	local wrong = math.cos(p.yaw - p.axis) < -0.05
	local left = x < median + 0.45
	local outside = if near then abs(x) > math.max(9, -median) else left or x > outer - 0.64
	p.off = if wrong or outside then p.off + dt else 0
	if
		s <= 0.001 and p.along < -7
		or p.off > 0.85
		or (not near and (x > outer + 0.3 or x < median - 3.65))
	then
		local fork = d.rampLine and s > d.rampLine and s < d.rampLine + 60 and left
		g:fail(
			if left and not fork then "중앙선 침범" else "경로 이탈",
			if fork
				then "병점역은 분리봉 오른쪽의 파란 유도선을 따라갑니다."
				else "지정된 도로 안에서 진행 방향을 확인하세요."
		)
		return
	end
	for i, light in d.lights do
		if prev + 2.06 < light.bar and s + 2.06 >= light.bar and Road.phase(d, i, g.t) == 2 then
			g.violations += 1
			if g.practice then
				g:fail("신호 위반", "적색 신호에 앞범퍼가 정지선을 넘었습니다.")
				return
			end
		end
	end
	if g.practice then
		local movement, line = Rules.maneuver(d, prev, lat, s, x)
		local side, turn = math.sign(movement), abs(movement) == 2
		if
			movement ~= 0
			and p.speed >= 0
			and (turn or abs(p.lastLine - line) > 0.1 or g.t - p.lastMove > 0.7)
		then
			requireMove(g, side, turn, missing(p, side, turn, true))
			if not turn and not g.result then
				p.lastLine, p.lastMove = line, g.t
				gapCheck(g, line + side * 1.8)
			end
		end
		if not g.result then
			speed(g, dt)
		end
	end
	if g.result then
		return
	end
	if s > d.length - 4.5 and abs(x) < 1.49 and p.along < 2.6 and abs(p.speed) < 0.08 and not wrong then
		g:finish()
	elseif s >= d.length - 0.2 and p.along > 5 then
		g:fail("도착 구역 통과", "민트색 구역 안에서 완전히 정차하세요.")
	end
end
return Rules
