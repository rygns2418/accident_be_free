extends Node

const SOUNDS = {
	"engine":preload("res://audio/powertrain.wav"), "tire":preload("res://audio/asphalt.wav"),
	"wind":preload("res://audio/air.wav"), "abs":preload("res://audio/abs.wav"),
	"relay":preload("res://audio/relay.wav"), "shift":preload("res://audio/shift.wav"),
	"impact":preload("res://audio/impact.wav"), "horn":preload("res://audio/horn.wav"),
}
const PASS = preload("res://audio/pass.wav")
var sounds := {}
var outside: Array[AudioStreamPlayer3D] = []
var volume := 0.68
var last_blink := false
var running := false
var silent := false

func _ready() -> void:
	silent = DisplayServer.get_name() == "headless"
	if silent: return
	for key in SOUNDS:
		var player := AudioStreamPlayer.new()
		player.stream = SOUNDS[key]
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

func activate(active: bool) -> void:
	if silent or active == running: return
	running = active
	last_blink = false
	for key in ["engine","tire","wind","abs"]:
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
	p.volume_linear = lerpf(p.volume_linear, volume*loudness, blend)
	p.pitch_scale = lerpf(p.pitch_scale,pitch,blend)

func update(car, traffic: Array, dt: float) -> void:
	if not running or silent: return
	var v := absf(car.speed)
	var cabin: float = 0.73 if car.active_view == 0 else 1.0
	var a := 1.0-exp(-dt*12)
	bed("engine",(0.145+0.15*car.throttle+v*.003)*cabin,car.rpm/2400.0,a)
	bed("tire",minf(.42,v*.024)*cabin,.64+.047*v,a)
	bed("wind",.035+v*v*.0007,.83+v*.019,a)
	bed("abs",.46 if car.hard_braking and v>3.0 else 0.0,.76+v*.026,a)
	if last_blink != car.hazard_lit:
		cue("relay",.36 if car.hazard_lit else .23,1.0 if car.hazard_lit else .84)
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
		src.volume_linear = lerpf(src.volume_linear,volume*cabin*minf(.67,other.speed*.035),a)

func shutdown() -> void:
	if silent: return
	activate(false)
	for player in sounds.values(): player.stop()
	silent=true
