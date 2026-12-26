-- Korean navigation is client-local. Only the next fixed line is preloaded.
-- A loading task cannot play anything: only a still-current cue may do that.
local service = game:GetService("SoundService")
local Voice = {}
Voice.__index = Voice

function Voice.new(chime)
	return setmetatable({ cache = {}, chime = chime }, Voice)
end

function Voice:prepare(key)
	if key == "chime" or self.cache[key] then
		return
	end
	local entry = {}
	self.cache[key] = entry
	task.spawn(function()
		local ok, reason = pcall(function()
			if not self.output then
				self.output = Instance.new("AudioDeviceOutput")
				self.output.Name = "Directions"
				self.output.Parent = service
			end
			local tts = Instance.new("AudioTextToSpeech")
			entry.clip = tts
			tts.Name = key
			tts.VoiceId = "902"
			tts.AutoLocalize = false
			tts.Volume = 0.72
			tts.Text = assert(script:GetAttribute(key), "missing navigation phrase")
			tts.Parent = service
			local wire = Instance.new("Wire")
			wire.SourceInstance = tts
			wire.TargetInstance = self.output
			wire.Parent = tts
			local status = tts:LoadAsync()
			assert(status == Enum.AssetFetchStatus.Success or tts.IsLoaded, tostring(status))
			entry.ready = true
		end)
		if not ok then
			if entry.clip then
				entry.clip:Destroy()
			end
			entry.error = tostring(reason)
			entry.retryAt = os.clock() + 60
		end
	end)
end

function Voice:stop()
	if self.active then
		self.active:Pause()
		self.active.TimePosition = 0
		self.active = nil
	end
	self.chime:Stop()
	self.pending = nil
end

function Voice:update(g, enabled)
	local d, state = g.d, g.state
	if not d.length then
		return false
	end
	if self.session ~= g or g.t < self.time then
		self:stop()
		self.last = if self.session == g then state.prompt else nil
		self.session = g
	end
	self.time = g.t
	if not enabled then
		if self.pending or self.active or self.chime.IsPlaying then
			self:stop()
		end
		self.last = state.prompt
		return false
	end
	local upcoming = d.prompts[state.promptIndex or 1]
	if upcoming and upcoming[1] - g.p.s < 250 then
		local entry = self.cache[upcoming[2]]
		if entry and entry.retryAt and os.clock() >= entry.retryAt then
			self.cache[upcoming[2]] = nil
		end
		self:prepare(upcoming[2])
	end
	if self.last ~= state.prompt then
		self.last = state.prompt
		self:stop()
		if self.last then
			local key = d.prompts[self.last][2]
			if key == "chime" then
				self.chime:Play()
			else
				self:prepare(key)
				self.pending = key
			end
		end
	end
	if self.pending then
		local entry = self.cache[self.pending]
		if entry.error or g.t - state.promptTime > 3 or g.p.s - d.prompts[self.last][1] > 10 then
			self.pending = nil
		elseif entry.ready then
			self.pending = nil
			local clip = entry.clip
			if pcall(function()
				clip.TimePosition = 0
				clip:Play()
			end) then
				self.active = clip
			end
		end
	end
	return self.active ~= nil and self.active.IsPlaying
end
return Voice
