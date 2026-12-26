-- Keep the cursor in the recorded simulation state, including during mute.
-- A load or a rewind therefore never replays all the earlier instructions.
local Prompts = {}
function Prompts.advance(g)
	local d, p, state = g.d, g.p, g.state
	local i = state.promptIndex or 1
	while d.prompts[i] do
		local at = d.prompts[i][1]
		local lead = math.clamp(p.speed * 5 - 44, 0, d.promptAdvance[i])
		if p.s < at - lead then
			break
		end
		if p.s - at < 5 then
			state.prompt, state.promptTime = i, g.t
		end
		i += 1
	end
	state.promptIndex = i
end
return Prompts
