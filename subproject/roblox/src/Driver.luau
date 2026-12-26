local Road = require(if script then script.Parent.Road else "./Road")
local Driver = {}
local abs, clamp = math.abs, math.clamp
local smooth, approach = Road.smooth, Road.approach
local up = { 16, 28, 39, 53, 67 }
local loadAt = { 10, 16, 26, 37, 46 }
local ratios = { 4.64, 2.83, 1.84, 1.39, 1, 0.77 }

function Driver.new(d, s)
	local x, y, z, yaw, pitch = d.start[1], d.start[2], d.start[3], 0, 0
	if d.length then
		x, y, z, yaw, pitch = Road.frame(d.points, s)
	end
	local speed = if d.key == "ThirdLane" then 60 / 3.6 elseif d.key == "Crossing" then 40 / 3.6 else 0
	return {
		x = x,
		y = y,
		z = z,
		yaw = yaw,
		pitch = pitch,
		side = 0,
		s = s,
		axis = yaw,
		along = 0,
		speed = speed,
		peak = speed,
		gear = if speed > 15 then 5 elseif speed > 10 then 4 else 1,
		reverseWait = 0,
		steer = 0,
		angle = 0,
		throttle = 0,
		pressure = 0,
		shift = 0,
		brake = false,
		manual = false,
		look = 0,
		left = 0,
		right = 0,
		lastLook = 0,
		hold = 0,
		used = false,
		signal = 0,
		hazard = false,
		arm = 0,
		neutral = 0,
		auto = 0,
		grace = 0,
		blink = 0,
		kick = 0,
		shake = 0,
		roll = 0,
		power = 0,
		soc = 0.61,
		ev = true,
		engineHold = 0,
		hw = 0.94,
		hl = 2.06,
		distance = 0,
		rpm = 0,
		slow = 0,
		over = 0,
		off = 0,
		lastLine = 9999,
		lastMove = -20,
		turn = 0,
		pending = 0,
	}
end
function Driver.signal(p, side)
	p.hazard = side == 0 and not p.hazard
	p.signal = if side == p.signal then 0 else side
	p.arm, p.neutral, p.auto, p.grace, p.blink = 0, 0, 0, 0, 0
end
local function indicators(p, dt, target)
	p.grace = math.max(0, p.grace - dt)
	p.blink = (p.blink + dt) % 0.82
	if p.signal == 0 then
		return
	end
	local q, t = p.steer * p.signal, target * p.signal
	if p.arm < 0.14 then
		p.arm = if q >= 0.52 and t >= 0.52 then p.arm + dt else 0
		return
	end
	p.neutral = if q <= 0.08 and t <= 0.08 then p.neutral + dt else 0
	if p.neutral >= 0.30 or q <= -0.22 then
		p.auto, p.grace = p.signal, 1
		p.signal, p.arm, p.neutral = 0, 0, 0
	end
end
local function view(p, target, dt)
	p.look += (target * math.rad(58) - p.look) * (1 - math.exp(-dt * 11))
	p.left, p.right = math.max(0, p.left - dt), math.max(0, p.right - dt)
	local side = if abs(p.look) < math.rad(5) then 0 else math.sign(p.look)
	if side ~= p.lastLook then
		p.lastLook, p.hold, p.used = side, 0, false
	end
	if abs(p.look) < math.rad(30) or p.used then
		p.hold = 0
		return
	end
	p.hold += dt
	if p.hold >= 0.15 - 1e-6 then
		if side == 1 then
			p.right = 4
		else
			p.left = 4
		end
	end
end
local function transmission(p, dt, speed, grade)
	local kmh = p.speed * 3.6
	p.shift = math.max(0, p.shift - dt)
	if kmh < 5 then
		p.gear, p.shift = 1, 0
	elseif p.shift <= 0 then
		local n = p.gear
		local load = if p.brake then 0 else p.throttle
		if n < 6 and kmh >= up[n] + loadAt[n] * load then
			p.gear, p.shift = n + 1, 0.48
		elseif n > 1 and kmh < up[n - 1] + loadAt[n - 1] * load * 0.75 - 7 then
			p.gear, p.shift = n - 1, 0.32
		end
	end
	local acc = (p.speed - speed) / dt
	-- Estimate wheel power before collision response, as in the original game.
	local pace = abs(p.speed)
	local kw = 1.59 * pace * ((acc + grade) * math.sign(p.speed) + 0.15 + 0.00025 * pace * pace)
	local demand = math.max(0, kw)
	local regen = clamp(-kw, 0, 38.6) * smooth(0.4, 2.8, pace) * (1 - smooth(0.79, 0.87, p.soc))
	p.engineHold = math.max(0, p.engineHold - dt)
	if p.speed < 0.4 then
		p.ev, p.engineHold = true, 0
	elseif demand > 24 or (p.soc < 0.43 and demand > 0) then
		p.ev, p.engineHold = false, 1.5
	elseif p.engineHold == 0 and demand < 10 and (p.soc > 0.5 or p.brake) then
		p.ev = true
	end
	local assist = if p.ev then demand else demand * 0.24 * smooth(0.45, 0.6, p.soc)
	local charge = if not p.ev and p.soc < 0.51 and demand > 0 then 7 else 0
	p.soc = clamp(p.soc + (regen * 0.78 + charge - math.min(38.6, assist) / 0.92) * dt / 5400, 0, 1)
	local rpm = if p.ev then 0 else clamp(pace * ratios[p.gear] * 102.2, 1100, 6000)
	p.rpm += (rpm - p.rpm) * (1 - math.exp(-dt * 10))
	if p.ev and p.rpm < 25 then
		p.rpm = 0
	end
	local output = if kw <= 0 or p.brake
		then -regen / 38.6
		else 0.47 * p.throttle + 0.53 * smooth(0, 80, demand)
	p.power += (output - p.power) * (1 - math.exp(-dt * 8))
	p.kick += (clamp(acc, -10.5, 5) * 0.0036 - p.kick) * (1 - math.exp(-dt * 7))
end
function Driver.step(p, d, keys, time, dt)
	local short = not d.length
	local gas, service, hard = keys.gas, keys.stop, keys.hard
	local steer = keys.turn or 0
	if gas or service or hard then
		p.manual = true
	end
	local coast = not p.manual
		and ((d.key == "ThirdLane" and time <= 1.4) or (d.key == "Crossing" and time <= 3.7))
	local v = p.speed
	if not service then
		p.reverseWait = 0
	elseif v > 0 or gas or hard then
		p.reverseWait = 0.5
	else
		p.reverseWait = math.max(0, p.reverseWait - dt)
	end
	local back = service and not gas and not hard and v <= 0 and p.reverseWait <= 0
	local pedal = gas and not service and not hard and v >= 0
	p.brake = hard or (service and not back) or (gas and v < 0) or false
	p.throttle = approach(p.throttle, if pedal or back then 1 else 0, dt * (if pedal or back then 4.6 else 7))
	p.pressure = approach(p.pressure, if p.brake and not hard then 1 else 0, dt * 4.2)
	local grade = if short then 0 else math.sin(p.pitch) * 5
	if hard then
		p.speed = approach(v, 0, 10.5 * dt)
	elseif p.brake then
		local force = if short then 8.6 * (0.92 + 0.08 * p.pressure) else 1.2 + 5.6 * p.pressure
		p.speed = approach(v, 0, force * dt)
	elseif back then
		p.speed = math.min(0, v - (2.6 * p.throttle + math.sin(p.pitch) * 5 - 0.085 * v * v) * dt)
	elseif v < 0 then
		p.speed = approach(v, 0, dt * (3.3 + 0.085 * v * v))
	elseif pedal then
		local rate = (if d.key == "Night" then 4.4 else 3.7)
			/ (1 + (if short then smooth(5, 8, v) else 1) * 0.0025 * v * v)
		p.speed += math.max(
			0,
			rate * (1 + 0.1 * (1 - smooth(1.5, 5, v))) * (0.30 + 0.70 * p.throttle) - grade
		) * dt
	elseif not coast then
		local creep = if not short and v > 0.04 then 1.05 else 0
		local recovery = (if short then 0.95 else 0.46) * smooth(0.4, 2.8, v)
		p.speed = approach(v, creep, math.max(0.12, 0.2 + 0.0008 * v * v + recovery + grade) * dt)
	end
	transmission(p, dt, v, grade)
	local pace = abs(p.speed)
	local weight = smooth(3, 60 / 3.6, pace)
	local rate = 2.65 - 0.75 * weight
	if steer == 0 or p.steer * steer < 0 then
		rate = 2.5 + 3.5 * smooth(0, 0.65, abs(p.steer)) + 0.4 * weight
	end
	p.steer = approach(p.steer, steer, dt * rate)
	local limit = if short
		then math.atan(2.85 * 0.204 / (1 + pace * 0.037))
		else math.rad(32) / (1 + 0.013 * pace * pace)
	limit = math.min(limit, math.atan(2.85 * 9 / math.max(1, pace * pace)))
	p.angle = limit * Road.lerp(p.steer, p.steer * abs(p.steer), if short then 0.15 else 0.38)
	indicators(p, dt, steer)
	view(p, keys.look or 0, dt)
	local rateYaw = p.speed * math.tan(p.angle) / 2.85
	p.yaw += rateYaw * dt
	p.roll += (clamp(-rateYaw * p.speed * 0.003, -0.035, 0.035) - p.roll) * (1 - math.exp(-dt * 6.2))
	p.distance += p.speed * dt
	p.x += math.sin(p.yaw) * p.speed * dt
	p.z -= math.cos(p.yaw) * p.speed * dt
	p.peak = math.max(p.peak, pace)
	p.shake = math.max(0, p.shake - dt)
end
function Driver.project(p, d)
	if d.length then
		p.s, p.side, p.y, p.pitch, p.axis, p.along = Road.project(d.points, p.s, p.x, p.z)
	elseif d.key == "Ramp" then
		p.s, p.side = Road.project(d.ramp, p.s, p.x, p.z)
		p.y = Road.rampY(p.z)
		local a = math.cos(p.yaw) * 0.5
		p.pitch = math.atan(Road.rampY(p.z - a) - Road.rampY(p.z + a))
	end
end
function Driver.nose(p)
	return p.z - 2.06 * abs(math.cos(p.yaw)) - 0.94 * abs(math.sin(p.yaw))
end
return Driver
