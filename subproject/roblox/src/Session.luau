local Road = require(if script then script.Parent.Road else "./Road")
local Driver = require(if script then script.Parent.Driver else "./Driver")
local Lessons = require(if script then script.Parent.Lessons else "./Lessons")
local Traffic = require(if script then script.Parent.Traffic else "./Traffic")
local Rules = require(if script then script.Parent.Rules else "./Rules")
local Prompts = require(if script then script.Parent.Prompts else "./Prompts")

local Session = {}
Session.__index = Session
local abs = math.abs
function Session.new(d, practice, start, seed)
	Road.prepare(d)
	local s = math.clamp(start or 0, 0, d.length or 0)
	local g = setmetatable({
		d = d,
		p = Driver.new(d, s),
		t = 0,
		practice = practice and d.length ~= nil,
		start = s,
		state = {},
		actors = {},
		limit = 0,
		violations = 0,
		contacts = 0,
		events = 0,
		frames = {},
		ticks = 0,
	}, Session)
	if d.length then
		g.limit = d.zones[Road.index(d.zones, s)][2]
		Traffic.new(g, seed or 0)
		Traffic.step(g, 0)
	else
		Lessons.new(g)
	end
	g:record()
	return g
end
function Session:fail(title, tip)
	if self.result then
		return
	end
	self.result = { ok = false, title = title, tip = tip }
end
function Session:finish()
	if self.result then
		return
	end
	self.result = {
		ok = true,
		title = if self.d.length then self.d.signs[#self.d.signs][2] .. " 도착" else "주행 완료",
		tip = if self.violations > 0
			then "이번 주행에서 적색 신호를 " .. self.violations .. "번 통과했습니다."
			elseif
				self.contacts > 0
			then "주행 중 접촉이 있었습니다. 다음에는 차간 거리와 옆 공간을 더 확보하세요."
			else "도착 구역까지 안전하게 주행했습니다.",
	}
end
function Session:signal(side)
	Driver.signal(self.p, side)
	if self.p.hazard then
		self.state.hazardsAt = self.t
	end
end
local function copyActors(items)
	local result = {}
	for k, v in items do
		result[k] = table.clone(v)
	end
	return result
end
function Session:record()
	local frame =
		{ p = table.clone(self.p), actors = copyActors(self.actors), state = table.clone(self.state) }
	for _, key in { "ticks", "t", "limit", "contacts", "violations", "events" } do
		frame[key] = self[key]
	end
	if #self.frames >= 81 then
		table.remove(self.frames, 1)
	end
	table.insert(self.frames, frame)
end
function Session:rewind(seconds)
	local i = #self.frames
	while i > 1 and self.frames[i].t > self.t - (seconds or 4) do
		i -= 1
	end
	local frame = self.frames[i]
	for k, v in frame do
		if k == "actors" then
			self.actors = copyActors(v)
		elseif type(v) == "table" then
			self[k] = table.clone(v)
		else
			self[k] = v
		end
	end
	self.result, self.touching = nil, nil
	for k = #self.frames, i + 1, -1 do
		self.frames[k] = nil
	end
end

local function collision(g, ox, oz, oyaw)
	local p, d = g.p, g.d
	local kind, depth, nx, nz, actor = Road.hit(d, p, g.actors)
	if not kind then
		g.touching = nil
		return
	end
	if not g.touching then
		g.contacts += 1
		p.shake = 0.26
	end
	g.touching = true
	if not d.length or g.practice and kind ~= "wall" then
		if kind == "walk" or kind == "bike" then
			g:fail(
				if kind == "walk" then "보행자와 충돌" else "자전거와 충돌",
				"시야가 가려진 곳에서는 속도를 줄이고 건너는 사람이 있는지 확인하세요."
			)
		elseif actor == g.actors.tail and d.key == "Night" then
			g:fail("뒤차 추돌", "급제동 직후 F로 비상등을 켜 뒤차에 알리세요.")
		elseif actor and actor.cross then
			g:fail(
				"교차 차량과 충돌",
				"신호가 바뀌어도 교차로에 남은 차를 확인하세요."
			)
		elseif kind == "wall" then
			g:fail("시설물과 접촉", "앞머리와 뒷바퀴가 지나갈 공간을 확보하세요.")
		else
			g:fail("차량과 충돌", "속도를 줄이고 앞뒤 간격과 옆 차로를 확인하세요.")
		end
		return
	end
	-- Preserve the tangential component on a scrape. A frontal contact can
	-- stop the car but never ends free drive or disables the reverse pedal.
	local dx, dz = p.x - ox, p.z - oz
	local impact = math.min(0, dx * nx + dz * nz)
	p.x, p.z = p.x - impact * nx, p.z - impact * nz
	if Road.hit(d, p, g.actors) then
		p.x, p.z, p.yaw = ox, oz, oyaw
	end
	if depth > 0.02 and actor and actor.speed > 0 then
		actor.speed = 0
	end
	if impact < 0 then
		local normal = abs(math.sin(p.yaw) * nx - math.cos(p.yaw) * nz)
		if normal > 0.52 then
			p.speed = 0
		else
			p.speed *= 1 - normal * 0.06
		end
	end
	Driver.project(p, d)
end
function Session:step(keys, dt)
	if self.result then
		return
	end
	local p, d = self.p, self.d
	local ox, oz, oyaw, s, side = p.x, p.z, p.yaw, p.s, p.side
	self.t += dt
	self.ticks += 1
	Driver.step(p, d, keys, self.t, dt)
	Driver.project(p, d)
	if d.length then
		Traffic.step(self, dt)
		if Road.inBus(d, p) then
			self:fail(
				"버스전용차로 침범",
				"파란 경계선 오른쪽의 일반 차로를 이용하세요."
			)
		end
	else
		Lessons.step(self, dt)
	end
	if not self.result then
		collision(self, ox, oz, oyaw)
	end
	if not self.result then
		if d.length then
			Rules.course(self, s, side, dt)
			Prompts.advance(self)
		else
			Rules.short(self, ox, oz)
			if not self.result then
				Lessons.finish(self)
			end
		end
	end
	if self.ticks % 6 == 0 or self.result then
		self:record()
	end
end
return Session
