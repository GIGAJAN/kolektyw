# The quiet near sounds of the scrap collector's hideout (#1120): steam breathing at the lid, drips and ticking pipes, a creak of
# the loose tin on the roof and, on some days, his radio murmuring in the cellar until somebody comes down. All 3D with a short
# max_distance each, so none of it carries out of the thicket, and only sound: no noise for the guards, no noise bar.
# Numbers: data/depot6/heat_sounds.json. The players exist in --headless too (test/depot6_heat_traces_test.gd); nothing plays.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Acoustics := preload("res://scripts/acoustics.gd")

const RATE := 11025  # nothing here has much to say above 5 kHz, a small radio least of all
const RADIO_S := 22.0

var traces := {}  # set before it enters the tree: {radio: bool, ...}
var emitters := {}  # name -> {cfg, players, left}
var radio: AudioStreamPlayer3D  # null on a day he did not leave it on
var radio_on := false
var plays := 0
var _cfg: Dictionary
var _click: AudioStreamPlayer3D
var _away := 0.0
var _level := 0.0  # 0..1 of the radio's volume, for the fade

static var _streams: Dictionary = {}

func _ready() -> void:
	name = "HeatNodeSounds"
	_cfg = GameData.load_data("depot6/heat_sounds")
	for id: String in _cfg["emitters"]:
		var c: Dictionary = _cfg["emitters"][id]
		var players: Array[AudioStreamPlayer3D] = []
		for at: Array in c["at"]:
			players.append(_player("%s%d" % [id, players.size()], at, c, float(c["volume"])))
		emitters[id] = {"cfg": c, "players": players, "left": _rnd(c["first"])}
	if traces.get("radio", false):
		var r: Dictionary = _cfg["radio"]
		radio = _player("radio", r["at"], r, float(r["volume"]))
		radio.stream = stream("radio")
		_click = _player("radioClick", r["at"], r, float(r["clickVolume"]))
		_click.stream = stream("click")
		radio_on = true
		_level = 1.0
		_start_radio.call_deferred()
	else:
		set_physics_process(false)

func _player(node_name: String, at: Array, c: Dictionary, volume: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.name = node_name
	p.position = Vector3(at[0], at[1], at[2])
	p.max_distance = float(c["max"])
	p.unit_size = float(c["unit"])
	p.volume_db = Sfx.db(volume)
	p.bus = Acoustics.world_bus()
	add_child(p)
	return p

func _start_radio() -> void:
	if radio_on and Sfx.available() and radio.is_inside_tree():
		Acoustics.muffle(radio, true)
		radio.play()

func _play(p: AudioStreamPlayer3D, sound: AudioStream, volume: float, pitch: float) -> void:
	plays += 1
	p.stream = sound
	p.volume_db = Sfx.db(volume)
	p.pitch_scale = pitch
	if Sfx.available():
		Acoustics.muffle(p)
		p.play()

func _process(delta: float) -> void:
	for id: String in emitters:
		var e: Dictionary = emitters[id]
		e["left"] = float(e["left"]) - delta
		if float(e["left"]) > 0.0:
			continue
		var c: Dictionary = e["cfg"]
		var p: AudioStreamPlayer3D = (e["players"] as Array).pick_random()
		var volume := float(c["volume"])
		var sound: AudioStream
		if c.has("sound"):
			sound = Sfx.stream(String(c["sound"]))
		elif id == "steam":
			sound = stream("hiss%d" % (randi() % 3))
		elif id == "tin":
			sound = stream("creak%d" % (randi() % 2))
		elif randf() < float(c["knock"]):
			sound = Sfx.stream("pipeKnock")
			volume = float(c["knockVolume"])
		else:
			sound = stream("tick")
		e["left"] = _rnd(c["gap"]) + sound.get_length()
		_play(p, sound, volume * randf_range(0.7, 1.0), randf_range(0.9, 1.08))

func _physics_process(delta: float) -> void:
	if radio != null:
		step_radio(delta, listeners())

# The feet of every player here: my own, and in a joint raid the friends standing in this place (net_avatars.gd).
func listeners() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p in get_tree().get_nodes_in_group("player"):
		if p is Node3D:
			out.append((p as Node3D).global_position)
	var view := get_node_or_null("/root/Net/NetView")
	if view != null:
		for a in (view.get("avatars") as Dictionary).values():
			if (a as NetAvatar).is_shown():
				out.append((a as Node3D).global_position)
	return out

func step_radio(delta: float, feet: Array[Vector3]) -> void:
	var r: Dictionary = _cfg["radio"]
	var spot := to_global(radio.position)
	var on_stairs := feet.any(func(f: Vector3) -> bool:
		var at := to_local(f)
		return (r["boxes"] as Array).any(func(b: Array) -> bool:
			return at.x > b[0] and at.x < b[1] and at.y > b[2] and at.y < b[3] and at.z > b[4] and at.z < b[5]))
	if radio_on and on_stairs:
		radio_on = false
		_away = 0.0
		if Sfx.available():
			_click.play()
	elif not radio_on:
		var near := feet.any(func(f: Vector3) -> bool: return f.distance_to(spot) < float(r["near"]))
		_away = 0.0 if near else _away + delta
		if _away >= float(r["quiet"]):
			radio_on = true
			_start_radio()
	var to := 1.0 if radio_on else 0.0
	if _level != to:
		_level = move_toward(_level, to, delta / float(r["fade"]))
		radio.volume_db = Sfx.db(float(r["volume"]) * _level)
		if _level == 0.0:
			radio.stop()

func _exit_tree() -> void:
	for p in get_children():
		if p is AudioStreamPlayer3D:
			p.stop()
			p.stream = null

static func _rnd(range_pair: Array) -> float:
	return randf_range(float(range_pair[0]), float(range_pair[1]))

# ---- sounds made in code ----

static func stream(kind: String) -> AudioStreamWAV:
	if not _streams.has(kind):
		_streams[kind] = _render(kind)
	return _streams[kind]

static func _render(kind: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("heat node " + kind)
	var s: PackedFloat32Array
	match kind:
		"hiss0", "hiss1", "hiss2":
			s = _hiss(rng)
		"tick":  # cooling iron: one small dry tick
			s = _buffer(0.09)
			for i in s.size():
				var t := float(i) / RATE
				s[i] = rng.randf_range(-1.0, 1.0) * exp(-600.0 * t) + sin(TAU * 2350.0 * t) * exp(-90.0 * t) + 0.5 * sin(TAU * 3720.0 * t) * exp(-130.0 * t)
		"creak0", "creak1":
			s = _creak(rng)
		"click":
			s = _buffer(0.03)
			for i in s.size():
				var t := float(i) / RATE
				s[i] = rng.randf_range(-1.0, 1.0) * exp(-500.0 * t) + sin(TAU * 1100.0 * t) * exp(-250.0 * t)
		"radio":
			s = _radio(rng)
	var peak := 0.001
	for v in s:
		peak = maxf(peak, absf(v))
	var bytes := PackedByteArray()
	bytes.resize(s.size() * 2)
	for i in s.size():
		bytes.encode_s16(i * 2, int(s[i] / peak * 0.8 * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	if kind == "radio":
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = s.size()
	return w

static func _buffer(seconds: float) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(int(seconds * RATE))
	return s

# One breath of steam: it swells, wavers and dies away, never the same length twice.
static func _hiss(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var s := _buffer(rng.randf_range(2.0, 4.0))
	var low := 0.0
	var wob := 0.0
	var wob_to := 0.0
	for i in s.size():
		var x := rng.randf_range(-1.0, 1.0)
		low += (x - low) * 0.35
		if i % 1200 == 0:
			wob_to = rng.randf_range(0.35, 1.0)
		wob += (wob_to - wob) * 0.002
		s[i] = (x - low) * wob * pow(sin(PI * float(i) / s.size()), 1.5)
	return s

# A loose sheet of tin bent by a gust: it sticks and slips, each slip ringing the dry metal.
static func _creak(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var s := _buffer(rng.randf_range(0.5, 0.8))
	var next := 0
	var since := 1.0
	var pitch := rng.randf_range(620.0, 880.0)
	for i in s.size():
		var k := float(i) / s.size()
		if i >= next:
			since = 0.0
			next = i + int(RATE / lerpf(28.0, 75.0, sin(PI * k)) * rng.randf_range(0.7, 1.3))
		var ring := sin(TAU * pitch * since) + 0.6 * sin(TAU * pitch * 2.37 * since) + 0.3 * rng.randf_range(-1.0, 1.0)
		s[i] = ring * exp(-110.0 * since) * pow(sin(PI * k), 0.8)
		since += 1.0 / RATE
	return s

# A voice nobody can make out, far down a bad station: a buzzing throat through two moving resonances (mouth shapes picked at
# random, so no words and no tune), sentences with silences between them, weak static all the way through.
static func _radio(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var s := _buffer(RADIO_S)
	var n := s.size()
	var f := [500.0, 1400.0]
	var f_to := [500.0, 1400.0]
	var low := [0.0, 0.0]
	var band := [0.0, 0.0]
	var phase := 0.0
	var pitch := 110.0
	var pitch_to := 110.0
	var syl_left := 0
	var syl_len := 1
	var syl_amp := 0.0
	var talk_until := int(1.2 * RATE)
	var quiet_until := 0
	var hiss := 0.0
	var out := 0.0
	for i in n:
		if i >= talk_until and i >= quiet_until:
			quiet_until = i + int(rng.randf_range(0.8, 2.6) * RATE)
			talk_until = quiet_until + int(rng.randf_range(1.4, 4.0) * RATE)
		if syl_left <= 0:
			syl_len = int(rng.randf_range(0.09, 0.26) * RATE)
			syl_left = syl_len
			syl_amp = 0.0 if rng.randf() < 0.12 else rng.randf_range(0.4, 1.0)
			f_to = [rng.randf_range(300.0, 750.0), rng.randf_range(900.0, 2000.0)]
			pitch_to = rng.randf_range(95.0, 130.0)
		syl_left -= 1
		pitch += (pitch_to - pitch) * 0.001
		phase = fmod(phase + pitch / RATE, 1.0)
		var speaking := i >= quiet_until and i < n - RATE  # the last second is bare static: the loop joins there
		var env := sin(PI * float(syl_left) / syl_len) * syl_amp if speaking else 0.0
		var throat := (1.0 - 2.0 * phase + 0.15 * rng.randf_range(-1.0, 1.0)) * env
		var voice := 0.0
		for k in 2:
			f[k] += (f_to[k] - f[k]) * 0.004
			var g := 2.0 * sin(PI * f[k] / RATE)
			low[k] += g * band[k]
			band[k] += g * (throat - low[k] - 0.18 * band[k])
			voice += band[k] * (1.0 if k == 0 else 0.6)
		out += (voice - out) * 0.55  # a small speaker: no edge
		var x := rng.randf_range(-1.0, 1.0)
		hiss += (x - hiss) * 0.5
		var crackle := x * 0.9 if rng.randf() < 0.0004 else 0.0
		s[i] = out * 0.22 + (x - hiss) * 0.07 + crackle * 0.12
	return s
