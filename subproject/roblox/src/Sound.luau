-- Immediate local effects using bundled Roblox sounds. Owners can point
-- these names to approved uploads of their own audio without changing code.
local service = game:GetService("SoundService")
local Voice = require(script.Parent.NavigationVoice)
local Sound = {}
Sound.__index = Sound
-- The built-in wind sample peaks at -31 dBFS; landing and horn peak at
-- -20 and -5 dBFS. Apply make-up gain only to these quiet bundled assets.
local function sample(name, path, loop, level, rate, gain)
	local s = Instance.new("Sound")
	s.Name = name
	local custom = script:GetAttribute(name)
	if custom and custom ~= "" then
		s.SoundId = custom
		gain = 1
	else
		s.SoundId = "rbxasset://sounds/" .. path
	end
	s.Volume = level * gain
	s.Looped = loop
	s.PlaybackSpeed = rate
	s.Parent = service
	return s, gain
end
function Sound.new()
	local self = setmetatable({ contacts = 0 }, Sound)
	self.wind, self.roadGain = sample("Road", "action_falling.ogg", true, 0, 0.7, 16)
	self.motor, self.motorGain = sample("Motor", "action_falling.ogg", true, 0, 0.32, 22)
	local eq = Instance.new("EqualizerSoundEffect")
	eq.HighGain = -48
	eq.MidGain = -12
	eq.LowGain = 4
	eq.Parent = self.motor
	self.relay = sample("Relay", "action_jump_land.mp3", false, 0.115, 2, 6)
	self.impact = sample("Impact", "action_jump_land.mp3", false, 0.42, 0.61, 3)
	self.beep = sample("Horn", "volume_slider.ogg", false, 0.36, 0.82, 1.5)
	self.voice = Voice.new(sample("RouteChime", "volume_slider.ogg", false, 0.17, 1.55, 1))
	return self
end
function Sound:horn()
	self.beep:Play()
end
function Sound:mute()
	self.voice:stop()
	self.wind:Stop()
	self.motor:Stop()
	self.wind.Volume, self.motor.Volume = 0, 0
	self.last = nil
end
function Sound:update(g, drive, dt, voiceEnabled)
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
	local speaking = self.voice:update(g, voiceEnabled ~= false)
	if not self.wind.IsPlaying then
		self.wind:Play()
	end
	if not self.motor.IsPlaying then
		self.motor:Play()
	end
	self.wind.PlaybackSpeed = 0.58 + math.min(0.82, speed * 0.026)
	local blend = 1 - math.exp(-dt * 12)
	local road = math.min(0.28, 0.008 * speed) * self.roadGain
	local motor = (
		if p.rpm > 0 then 0.12 + 0.11 * p.throttle else 0.075 * p.throttle + 0.045 * math.max(0, -p.power)
	) * self.motorGain
	local mix = if speaking then 0.63 else 1
	self.wind.Volume += (road * mix - self.wind.Volume) * blend
	self.motor.Volume += (motor * mix - self.motor.Volume) * blend
	self.motor.PlaybackSpeed = if p.ev
		then 0.36 + math.min(0.41, speed * 0.015)
		else 0.26 + math.min(0.65, p.rpm / 7600)
	local blink = (p.hazard or p.signal ~= 0) and p.blink < 0.41
	if blink ~= self.last and (self.last or blink) then
		self.relay.PlaybackSpeed = if blink then 2.32 else 1.93
		self.relay:Play()
	end
	self.last = blink
end
return Sound
