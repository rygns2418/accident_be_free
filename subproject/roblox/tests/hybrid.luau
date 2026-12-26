local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Driver = require("../src/Driver")
local Session = require("../src/Session")
local school = serde.decode("json", fs.readFile(".work/School.route"))
local dt = 1 / 60
local g = Session.new(school, false, 0, 1)
local function drive(keys, ticks)
	for _ = 1, ticks do
		g:step(keys, dt)
		assert(not g.result, "unexpected lesson end during hybrid test")
	end
end

local initial = g.p.soc
drive({}, 60)
assert(g.p.ev and g.p.rpm == 0 and g.p.power == 0 and g.p.soc == initial, "engine or battery active at rest")
drive({ gas = true }, 30)
assert(g.p.speed > 0 and g.p.ev and g.p.rpm == 0 and g.p.soc < initial, "launch must draw from the battery")
local eco = g.p.power
drive({ gas = true }, 210)
assert(
	eco > 0 and g.p.power > eco and not g.p.ev and g.p.engineHold > 0,
	"sustained demand must start the engine"
)
assert(g.p.gear >= 2 and g.p.rpm > 1500 and g.p.rpm <= 6000, "engine rpm must follow the loaded transmission")

local before, at = table.clone(g.p), g.t
drive({ stop = true }, 24)
local braking = table.clone(g.p)
assert(
	braking.speed < before.speed and braking.power < 0 and braking.soc > before.soc,
	"no regenerative braking"
)
assert(
	not braking.ev and braking.engineHold > 0 and braking.engineHold < before.engineHold,
	"engine cut out on a short deceleration"
)
drive({ hard = true }, 120)
assert(g.p.speed == 0 and g.p.ev and g.p.rpm == 0, "engine must settle to silent EV at rest")
local charged = g.p.soc
drive({ hard = true }, 60)
assert(g.p.soc == charged and charged < initial, "stationary brakes must not create energy")

-- Select the saved frame just before braking, allowing for floating-point tick accumulation.
g:rewind(g.t - at - 0.001)
local function checkPowertrain(expected, where)
	for _, field in
		{
			"speed",
			"gear",
			"shift",
			"throttle",
			"pressure",
			"brake",
			"ev",
			"engineHold",
			"rpm",
			"power",
			"soc",
		}
	do
		assert(g.p[field] == expected[field], where .. ": unexpected " .. field)
	end
end
assert(g.t == at, "rewind missed the pre-braking frame")
checkPowertrain(before, "rewind")
drive({ stop = true }, 24)
checkPowertrain(braking, "repeat braking after rewind")

-- Lift-off recovers less energy than braking, and a full battery limits recovery.
local coast = table.clone(before)
local full = table.clone(before)
full.soc = 0.95
for i = 1, 24 do
	Driver.step(coast, school, {}, i * dt, dt)
	Driver.step(full, school, { stop = true }, i * dt, dt)
end
assert(
	coast.power < 0 and coast.soc > before.soc and coast.soc < braking.soc,
	"lift-off regeneration should be lighter than braking"
)
assert(
	full.speed == braking.speed and full.soc == 0.95,
	"full battery must limit recovery without weakening brakes"
)
local low = Driver.new(school, 0)
low.soc = 0.4
for i = 1, 30 do
	Driver.step(low, school, { gas = true }, i * dt, dt)
end
assert(not low.ev and low.rpm > 0 and low.soc > 0.4, "low battery launch must engage the engine and recharge")
print("Hybrid launch, engine rpm, charge limits, regenerative braking and rewind OK")
