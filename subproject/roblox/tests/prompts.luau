local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Prompts = require("../src/Prompts")
local Session = require("../src/Session")
for _, key in { "Station", "Home" } do
	local d = serde.decode("json", fs.readFile(".work/" .. key .. ".route"))
	for _, speed in { 0, 11, 16, 30 } do
		local g = { d = d, state = {}, p = { speed = speed }, t = 0 }
		for i, line in d.prompts do
			local lead = math.clamp(speed * 5 - 44, 0, d.promptAdvance[i])
			g.p.s = line[1] - lead - 0.01
			Prompts.advance(g)
			assert((g.state.prompt or 0) == i - 1)
			g.t += 5
			g.p.s += 0.02
			Prompts.advance(g)
			assert(g.state.prompt == i and g.state.promptTime == g.t)
			g.t += 1
			g.p.s -= 3
			Prompts.advance(g)
			assert(g.state.promptIndex == i + 1 and g.state.promptTime < g.t)
		end
	end
	local g = Session.new(d, false, d.prompts[3][1] + 20, 1)
	g:step({}, 1 / 60)
	assert(g.state.promptIndex == 4 and not g.state.prompt, "stale checkpoint cue")
	g:record()
	g.p.s = d.prompts[4][1]
	g.t += 1
	Prompts.advance(g)
	g:record()
	assert(g.state.prompt == 4)
	g:rewind(0.9)
	assert(g.state.promptIndex == 4 and not g.state.prompt)
	print(key, #d.prompts, "cue positions, speed advance, checkpoint and rewind passed")
end
