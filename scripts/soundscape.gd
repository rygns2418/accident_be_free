extends Node

const SOUNDS = {
	"engine":preload("res://audio/powertrain.wav"), "tire":preload("res://audio/asphalt.wav"),
	"wind":preload("res://audio/air.wav"), "abs":preload("res://audio/abs.wav"),
	"relay":preload("res://audio/relay.wav"),
	"impact":preload("res://audio/impact.wav"), "horn":preload("res://audio/horn.wav"),
}
const PASS = preload("res://audio/pass.wav")
const CABIN = {
	"cabin":preload("res://audio/byeongjeom/cabin.wav"),
	"motor":preload("res://audio/byeongjeom/motor.wav"),
	"roll":preload("res://audio/byeongjeom/roll.wav"),
	"tick":preload("res://audio/byeongjeom/tick.wav"),
}
const GUIDANCE = {
	"under":preload("res://audio/byeongjeom/under.wav"),
	"park300":preload("res://audio/byeongjeom/park300.wav"),
	"parkroad":preload("res://audio/byeongjeom/parkroad.wav"),
	"bank300":preload("res://audio/byeongjeom/bank300.wav"),
	"bank":preload("res://audio/byeongjeom/bank.wav"),
	"hak300":preload("res://audio/byeongjeom/hak300.wav"),
	"hak":preload("res://audio/byeongjeom/hak.wav"),
	"homegate":preload("res://audio/byeongjeom/homegate.wav"),
	"humansia":preload("res://audio/byeongjeom/humansia.wav"),
	"surface":preload("res://audio/byeongjeom/surface.wav"),
	"bridge":preload("res://audio/byeongjeom/bridge.wav"),
	"central":preload("res://audio/byeongjeom/central.wav"),
	"left":preload("res://audio/byeongjeom/left.wav"),
	"right":preload("res://audio/byeongjeom/right.wav"),
	"right300":preload("res://audio/byeongjeom/right300.wav"),
	"left300":preload("res://audio/byeongjeom/left300.wav"),
	"chime":preload("res://audio/byeongjeom/chime.wav"),
	"near":preload("res://audio/byeongjeom/near.wav"),
}
var navigation: AudioStreamPlayer
var station_course:=false
var duck:=1.0
var sounds := {}
var outside: Array[AudioStreamPlayer3D] = []
var volume := 0.68
var last_blink := false
var running := false
var silent := false

# One second of periodic partials. Bake once so Web and desktop can both
# pitch the same small loop without streaming generated samples every frame.
static func traction_loop() -> AudioStreamWAV:
	const RATE := 12000
	var pcm := PackedByteArray()
	pcm.resize(RATE*2)
	for i in RATE:
		var t := TAU*i/RATE
		var phase := 192*t + .06*sin(7*t)
		var tone := .19*sin(phase) + .08*sin(2*phase) + .033*sin(3*phase+.1*sin(9*t))
		pcm.encode_s16(i*2, roundi(32767*tone*(1.0+.055*sin(5*t))))
	var loop := AudioStreamWAV.new()
	loop.mix_rate = RATE
	loop.format = AudioStreamWAV.FORMAT_16_BITS
	loop.data = pcm
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = RATE
	return loop

func _ready() -> void:
	silent = DisplayServer.get_name() == "headless"
	if not silent: setup_players()

func setup_players() -> void:
	navigation=AudioStreamPlayer.new()
	add_child(navigation)
	var library:=SOUNDS.merged(CABIN)
	library["traction"] = traction_loop()
	for key in library:
		var player := AudioStreamPlayer.new()
		player.stream = library[key]
		player.volume_db = -60
		add_child(player)
		sounds[key] = player
	for i in 3:
		var source := AudioStreamPlayer3D.new()
		source.stream = PASS
		source.max_distance = 52
		source.unit_size = 4.5
		source.volume_db = -60
		add_child(source)
		outside.append(source)

func guide(key: String) -> void:
	if silent or not running or not station_course or volume<.001: return
	navigation.stream=GUIDANCE[key]
	navigation.volume_linear=volume*(.58 if key=="chime" else 1.19)
	navigation.play()

func activate(active: bool) -> void:
	if silent or active == running: return
	running = active
	last_blink = false
	if not active:
		navigation.stop()
		sounds.tick.stop()
	duck=1.0
	for key in ["engine","traction","tire","wind","abs","motor","roll","cabin"]:
		if active and not station_course and key in CABIN: continue
		if active and station_course and key=="engine": continue
		if active:
			sounds[key].volume_db = -60
			sounds[key].play()
		else:
			sounds[key].stop()
	for source in outside:
		if active:
			source.volume_db = -60
			source.play()
			source.seek(outside.find(source)*0.44)
		else: source.stop()

func cue(key: String, level := 0.6, pitch := 1.0) -> void:
	if silent or volume < 0.001: return
	var player: AudioStreamPlayer = sounds[key]
	player.volume_db = linear_to_db(volume * level)
	player.pitch_scale = pitch
	player.play()

func bed(key: String, loudness: float, pitch: float, blend: float) -> void:
	var p: AudioStreamPlayer = sounds[key]
	p.volume_linear = lerpf(p.volume_linear, volume*duck*loudness, blend)
	p.pitch_scale = lerpf(p.pitch_scale,pitch,blend)

func update(car, traffic: Array, dt: float) -> void:
	if not running or silent: return
	var v := absf(car.speed)
	var cabin: float = 0.73 if car.active_view == 0 else 1.0
	var a := 1.0-exp(-dt*12)
	var base:=.4 if station_course else 1.0
	# Bring out low-speed drive sounds without boosting highway noise or alerts.
	var drive_gain:=lerpf(1.8,1.0,smoothstep(4.0,22.0,v))
	if station_course:
		duck=lerpf(duck,.44 if navigation.playing else 1.0,1.0-exp(-dt*6))
	# Electric traction follows road speed even when engine rpm is zero.
	# A descending tone under regenerative braking fades out at a standstill.
	var moving := smoothstep(.05,1.15,v) * (1.0-.6*smoothstep(10,22,v))
	var load := clampf(car.hybrid_power,-1.0,1.0)
	var assist := .11*smoothstep(0,.6,load) if car.ev else .045*maxf(0,load)
	var regen := maxf(0,-load) * .092
	bed("traction", drive_gain*cabin*moving*(.016+assist+regen), minf(2.85,.54+.115*v),a)
	# "motor" and "engine" both synthesize four-cylinder combustion.
	# Use just the active cabin's loop at its own reference rpm.
	var combustion := 0.0 if car.ev else smoothstep(450,850,car.rpm)
	var rpm := maxf(760,car.rpm)
	if station_course:
		var inside:=1.0 if car.active_view==0 else .62
		bed("cabin",inside*(.07+.04*combustion),.96,a)
		bed("motor",drive_gain*inside*combustion*(.14+.29*car.throttle),rpm/2670.0,a)
		bed("roll",drive_gain*inside*.36*smoothstep(.2,15,v),clampf(.65+.027*v,.65,1.56),a)
	else:
		bed("engine",drive_gain*cabin*combustion*(.10+.14*car.throttle),rpm/2400.0,a)
	bed("tire",drive_gain*minf(.42,v*.024)*cabin*base,.64+.047*v,a)
	bed("wind",.035+v*v*.0007,.83+v*.019,a)
	bed("abs",.46 if car.hard_braking and v>3.0 else 0.0,.76+v*.026,a)
	if last_blink != car.hazard_lit:
		cue("tick" if station_course else "relay",.36 if car.hazard_lit else .23,1.0 if car.hazard_lit else .84)
		last_blink = car.hazard_lit
	var nearest: Array = []
	for other in traffic:
		if not other.visible or other.speed < 1: continue
		var d: float = car.position.distance_squared_to(other.position)
		if d > 52*52: continue
		var at := 0
		while at < nearest.size() and d > nearest[at][0]: at += 1
		if at < 3: nearest.insert(at,[d,other])
	for i in outside.size():
		var src := outside[i]
		if i >= nearest.size():
			src.volume_linear = lerpf(src.volume_linear,0.0,a)
			continue
		var other = nearest[i][1]
		var direction: Vector3 = other.position-car.position
		var closing: float = (car.velocity-other.direction*other.speed).dot(direction.normalized())
		src.global_position = other.global_position+Vector3.UP*.7
		src.pitch_scale = clampf(.8+other.speed*.015+closing*.009,.55,1.68)
		src.volume_linear = lerpf(src.volume_linear,volume*duck*cabin*minf(.67,other.speed*.035),a)

func shutdown() -> void:
	if silent: return
	activate(false)
	for player in sounds.values(): player.stop()
	silent=true
