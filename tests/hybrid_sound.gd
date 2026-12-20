extends SceneTree

const Soundscape = preload("res://scripts/soundscape.gd")
var sound := Soundscape.new()
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if ok: print("PASS ", label)
	else:
		failed = true
		push_error(label)

func run() -> void:
	root.add_child(sound)
	# Exercise the real players and mix against Godot's dummy audio driver.
	if sound.silent:
		sound.silent = false
		sound.setup_players()
	var traction: AudioStreamPlayer = sound.sounds.traction
	var loop: AudioStreamWAV = traction.stream
	var pcm := loop.data
	var peak := 0
	for i in range(0, pcm.size(), 2):
		peak = maxi(peak, absi(pcm.decode_s16(i)))
	check(loop.loop_mode == AudioStreamWAV.LOOP_FORWARD and loop.loop_end*2 == pcm.size()
		and peak > 5500 and peak < 11000 and pcm.decode_s16(0) == 0 and absi(pcm.decode_s16(pcm.size()-2)) < 1700,
		"soft electric motor loop closes near a zero crossing")
	for course in [false, true]:
		var ice: AudioStreamPlayer = sound.sounds.motor if course else sound.sounds.engine
		var car := {"speed":0., "rpm":0., "ev":true, "hybrid_power":0., "throttle":0.,
			"hard_braking":false, "hazard_lit":false, "active_view":0}
		sound.station_course = course
		sound.activate(true)
		sound.update(car, [], 1.)
		check(ice.volume_linear < .0001 and traction.volume_linear < .0001 and ice.pitch_scale > 0.,
			"quiet EV stop, course="+str(course))
		car.speed = 3.
		car.hybrid_power = .34
		sound.update(car, [], 1.)
		var launch := traction.volume_linear
		var pitch := traction.pitch_scale
		check(launch > .01 and ice.volume_linear < .0001, "electric launch without combustion")
		car.speed = 8.
		car.hybrid_power = -.54
		sound.update(car, [], 1.)
		var regen := traction.volume_linear
		check(traction.pitch_scale > pitch and regen > .01 and regen < launch, "regeneration follows road speed")
		car.hybrid_power = 0.
		sound.update(car, [], 1.)
		check(traction.volume_linear < regen*.5, "coasting is quieter than charging")
		car.ev = false
		car.rpm = 2800.
		car.throttle = .75
		car.hybrid_power = .9
		sound.update(car, [], 1.)
		var full := ice.volume_linear
		check(full > launch and ice.pitch_scale > 1., "engine load follows throttle and rpm")
		if course:
			var assist := traction.volume_linear
			sound.guide("chime")
			sound.update(car, [], 1.)
			check(ice.volume_linear < full*.5 and traction.volume_linear < assist*.5
				and sound.navigation.playing, "navigation ducks the drivetrain")
		car.ev = true
		car.rpm = 0.
		sound.update(car, [], 1./60.)
		check(ice.volume_linear > 0. and ice.volume_linear < full, "engine fades during EV transition")
		sound.update(car, [], 1.)
		check(ice.volume_linear < .0001, "combustion stops in EV")
		sound.activate(false)
		check(not traction.playing and not ice.playing, "pause ends both layers")
	sound.shutdown()
	# Dummy mixes on a real-time worker even with --fixed-fps.
	OS.delay_msec(100)
	await process_frame
	sound.free()
	quit(1 if failed else 0)
