-- Immediate local effects using bundled Roblox sounds. Owners can point
-- these names to approved uploads of their own audio without changing code.
local service = game:GetService("SoundService")
local Sound = {}
Sound.__index = Sound
local function sample(name, path, loop, level, rate)
	local s = Instance.new("Sound")
	s.Name = name
	local custom = script:GetAttribute(name)
	s.SoundId = if custom and custom ~= "" then custom else "rbxasset://sounds/" .. path
	s.Volume = level
	s.Looped = loop
	s.PlaybackSpeed = rate
	s.Parent = service
	return s
end
function Sound.new()
	local self = setmetatable({ contacts = 0 }, Sound)
	self.wind = sample("Road", "action_falling.ogg", true, 0, 0.7)
	self.motor = sample("Motor", "action_falling.ogg", true, 0, 0.32)
	local eq = Instance.new("EqualizerSoundEffect")
	eq.HighGain = -48
	eq.MidGain = -12
	eq.LowGain = 4
	eq.Parent = self.motor
	self.relay = sample("Relay", "action_jump_land.mp3", false, 0.115, 2)
	self.impact = sample("Impact", "action_jump_land.mp3", false, 0.42, 0.61)
	self.beep = sample("Horn", "volume_slider.ogg", false, 0.36, 0.82)
	return self
end
function Sound:horn()
	self.beep:Play()
end
function Sound:mute()
	self.wind:Stop()
	self.motor:Stop()
	self.last = nil
end
function Sound:update(g, drive)
	local p = g.p
	if g.contacts > self.contacts then
		self.impact:Play()
	end
	self.contacts = g.contacts
	if not drive then
		self:mute()
		return
	end
	local speed = math.abs(p.speed)
	if not self.wind.IsPlaying then
		self.wind:Play()
	end
	if not self.motor.IsPlaying then
		self.motor:Play()
	end
	self.wind.PlaybackSpeed = 0.58 + math.min(0.82, speed * 0.026)
	self.wind.Volume = math.min(0.28, 0.008 * speed)
	self.motor.Volume = if p.rpm > 0 then 0.12 + 0.11 * p.throttle else 0.022 * p.throttle
	self.motor.PlaybackSpeed = 0.26 + math.min(0.65, p.rpm / 7600)
	local blink = (p.hazard or p.signal ~= 0) and p.blink < 0.41
	if blink ~= self.last and (self.last or blink) then
		self.relay.PlaybackSpeed = if blink then 2.32 else 1.93
		self.relay:Play()
	end
	self.last = blink
end
return Sound
