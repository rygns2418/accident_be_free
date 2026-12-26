-- A fixed 384 × 144 glass surface. Static ticks never get rebuilt while driving.
local W = require(script.Parent.Widgets)
local C = Color3.fromHex
local Instruments = {}
Instruments.__index = Instruments
local function polar(degrees, radius)
	local a = math.rad(degrees)
	return radius * math.cos(a), radius * math.sin(a)
end
local function pointer(needle, deg)
	local x, y = polar(deg, 24)
	needle.Position = UDim2.fromOffset(70 + x, 70 + y)
	needle.Rotation = deg
end

local function dial(parent, offset, hybrid)
	local face = W.box(parent, offset, 2, 140, 140, C("0e1d28"), 70)
	W.border(face, C("446477"), 2)
	W.box(face, 6, 6, 128, 128, C("09131d"), 64)
	local count = if hybrid then 32 else 40
	for i = 0, count do
		local u = i / count
		local deg = 140 + 260 * u
		local major = i % 4 == 0
		local tint = if hybrid
			then (if u < 0.27 then C("5dc9ff") elseif u < 0.74 then W.mint else W.yellow)
			elseif major then W.white
			else C("5ca7d8")
		local x, y = polar(deg, 64)
		local a, b = polar(deg, if major then 55 else 60)
		W.lineSegment(face, 70 + x, 70 + y, 70 + a, 70 + b, if major then 2.5 else 1.5, tint)
		if not hybrid and major then
			local tx, ty = polar(deg, 44)
			W.mid(face, 55 + tx, 60 + ty, 30, 20, tostring(i * 5), 10, W.text)
		end
	end
	if hybrid then
		W.mid(face, 40, 23, 60, 25, "ECO", 12, W.mint)
		W.mid(face, 91, 61, 42, 21, "PWR", 10, W.yellow)
		W.mid(face, 6, 61, 42, 21, "CHG", 10, C("69c5ff"))
	else
		W.mid(face, 41, 101, 58, 22, "km/h", 10, W.sub)
	end
	local needle = W.box(face, 70, 70, 60, 3, if hybrid then W.mint else C("ff8367"), 2)
	needle.AnchorPoint = Vector2.new(0.5, 0.5)
	W.border(W.box(face, 64, 64, 12, 12, C("162531"), 6), C("bacbd2"), 2)
	return needle, face
end

function Instruments.new(gui)
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local base = W.full(gui, C("071018"))
	local self = setmetatable({}, Instruments)
	self.velocity = dial(base, 2, false)
	local power, face = dial(base, 242, true)
	self.power = power
	self.battery = W.box(face, 38, 106, 64, 11, C("234354"), 3)
	self.charge = W.box(self.battery, 2, 2, 1, 7, W.mint, 2)
	W.box(face, 103, 109, 3, 5, W.sub, 1)
	self.soc = W.mid(face, 36, 116, 68, 18, "", 10, W.sub)
	self.check = W.box(face, 3, 3, 134, 134, C("0b2634"), 67)
	self.checkDistance = W.mid(self.check, 6, 34, 122, 39, "", 20, W.white)
	W.mid(self.check, 6, 76, 122, 27, "우측 확인", 15, W.mint)
	self.left = W.mid(base, 133, 0, 38, 37, "←", 30)
	self.right = W.mid(base, 213, 0, 38, 37, "→", 30)
	self.gear = W.mid(base, 165, 0, 54, 35, "", 23, W.text)
	self.speed = W.mid(base, 142, 32, 100, 55, "", 48, W.white)
	W.mid(base, 149, 83, 86, 20, "km/h", 11, W.sub)
	self.status = W.mid(base, 140, 107, 104, 24, "", 13, W.mint)
	return self
end

function Instruments:update(p, speed, tint, gear, left, right, check)
	self.check.Visible = check ~= nil and p.signal == 1
	self.checkDistance.Text = check or ""
	self.speed.Text, self.speed.TextColor3 = speed, tint
	self.left.TextColor3, self.right.TextColor3 = left, right
	self.gear.Text = gear
	self.status.Text = if p.brake then "BRAKE" elseif p.ev then "EV" else "HYBRID"
	self.status.TextColor3 = if p.brake then W.error elseif p.ev then W.mint else W.text
	self.charge.Size = UDim2.fromOffset(math.round(60 * p.soc), 7)
	self.soc.Text = string.format("%d%%", math.round(p.soc * 100))
	pointer(self.velocity, 140 + 260 * math.min(1, math.abs(p.speed) * 3.6 / 200))
	pointer(self.power, 210 + p.power * (if p.power < 0 then 70 else 190))
end
return Instruments
