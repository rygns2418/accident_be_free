-- One uninterrupted hold, measured in real time even during slow replay.
-- A cancelled input cannot arm itself again without a new press.
local Restart = {}
Restart.__index = Restart
local HOLD_SECONDS = 1

function Restart.new()
	return setmetatable({}, Restart)
end

function Restart:press(source, mode, blocked, now)
	if self.source or blocked or (mode ~= "Driving" and mode ~= "Replay") then
		return
	end
	self.source, self.started = source, now
end

function Restart:cancel(source)
	if not self.source or (source and source ~= self.source) then
		return false
	end
	self.source, self.started = nil, nil
	return true
end

function Restart:progress(now)
	if not self.source then
		return 0
	end
	return math.clamp((now - self.started) / HOLD_SECONDS, 0, 1)
end

return Restart
