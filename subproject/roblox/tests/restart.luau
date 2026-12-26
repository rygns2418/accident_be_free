local Restart = require("../src/Restart")

local hold = Restart.new()
for _, mode in { "Loading", "Menu", "Paused", "Result" } do
	hold:press("Backspace", mode, false, 0)
	assert(hold:progress(2) == 0, "cannot arm in " .. mode)
end

for _, mode in { "Driving", "Replay" } do
	for _, source in { "Backspace", "Mouse", {} } do
		hold:press(source, mode, true, 0)
		assert(hold:progress(2) == 0, "blocked by glance or focus")
		hold:press(source, mode, false, 0)
		assert(hold:progress(0.99) < 1)
		assert(hold:cancel(source))
		assert(hold:progress(2) == 0, "released early")

		hold:press(source, mode, false, 3)
		assert(hold:progress(3.25) == 0.25, "short taps do not add up")
		assert(hold:cancel(), "glance, focus loss or state change interrupts hold")
		assert(hold:progress(5) == 0)

		hold:press(source, mode, false, 6)
		hold:press(source, mode, false, 6.25)
		hold:press({}, mode, false, 6.5)
		assert(not hold:cancel({}), "unrelated touch must not release the held key")
		assert(hold:progress(6.75) == 0.75, "repeat events do not reset the timer")
		assert(hold:progress(7) == 1, "one uninterrupted second required")
		assert(hold:cancel(source) and hold:progress(8) == 0)
	end
end
print("Restart hold guard passed")
