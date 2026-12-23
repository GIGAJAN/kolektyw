# The sounds of the title stairwell (#689), made in code like stone_sound.gd, no files: a bare bulb's mains hum, wind through a
# broken window (gusts, then long calm, never rhythmic), the dry click of a fuse, the creak and thud of a tin door, a soft step.
# The stairwell owns this node, so leaving the menu takes every sound with it. Loudness: data/menu.json stairwell.sounds.
# At the allotment gate (#1049, "outdoors" in its numbers) nothing rings: door and step are dry, the hum is the lamp's, the wind goes
# through the dead trees, and now and then a dog barks far away (the depot's farDog.wav).
# The volume setting turns the master bus, so it applies here by itself.
extends Node

const Sfx := preload("res://scripts/sfx.gd")

const RATE := 11025
const WIND_SECONDS := 19.0
const LOOPS := ["hum", "wind"]
const SHOTS := ["click", "door", "step"]

const FAR_DOG := "res://places/depot/sounds/farDog.wav"

signal started(n: String)  # a sound has begun: the tests listen, a click is over in 0.09 s

static var force := false  # the headless test sets it: otherwise nothing plays without a sound card (see sfx.gd)
static var _cache: Dictionary = {}

var players := {}  # name -> AudioStreamPlayer
var _outdoors := {}  # {"first": s, "every": [s, s]} of the dog; empty = the stairwell
var _dog_in := 0.0
var _at := {}      # loop -> where it was stopped, so a page change in the menu does not restart the wind

func setup(volumes: Dictionary) -> void:
	_outdoors = volumes.get("outdoors", {})
	set_process(not _outdoors.is_empty())
	_dog_in = float(_outdoors.get("first", 0.0))
	for n: String in LOOPS + SHOTS + ([] if _outdoors.is_empty() else ["dog"]):
		var p := AudioStreamPlayer.new()
		p.volume_db = Sfx.db(float(volumes[n]))
		add_child(p)
		players[n] = p

func _process(delta: float) -> void:
	if not (players["wind"] as AudioStreamPlayer).playing:  # the title is deaf
		return
	_dog_in -= delta
	if _dog_in <= 0.0:
		_dog_in = randf_range(_outdoors["every"][0], _outdoors["every"][1])
		play("dog")

static func allowed() -> bool:
	return force or Sfx.available()

func start_loops() -> void:
	if not allowed():
		return
	for n: String in LOOPS:
		var p: AudioStreamPlayer = players[n]
		if not p.playing:
			p.stream = stream(n)
			p.play(float(_at.get(n, 0.0)))

func play(n: String) -> void:
	if not allowed():
		return
	var p: AudioStreamPlayer = players[n]
	if p.playing and p.get_playback_position() < 0.06:
		return  # a dial being dragged would machine-gun the click
	p.stream = stream(n, not _outdoors.is_empty())
	p.pitch_scale = randf_range(0.95, 1.05)
	p.play()
	started.emit(n)

func stop_all() -> void:
	for n: String in players:
		var p: AudioStreamPlayer = players[n]
		if n in LOOPS and p.playing:
			_at[n] = p.get_playback_position()
		p.stop()

# Also lets the headless tests quit without leaked audio streams.
func _exit_tree() -> void:
	stop_all()
	for n: String in players:
		(players[n] as AudioStreamPlayer).stream = null

static func stream(n: String, dry := false) -> AudioStreamWAV:
	if n == "dog":
		return load(FAR_DOG)
	var key := n + ("_dry" if dry else "")
	if not _cache.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = 689 + (LOOPS + SHOTS).find(n)  # the same sound every run
		var s: PackedFloat32Array
		match n:
			"hum": s = _hum()
			"wind": s = _wind(rng)
			"click": s = _click(rng)
			"door": s = _door(rng) if dry else _echo(_door(rng))
			_: s = _step(rng) if dry else _echo(_step(rng))
		_cache[key] = _wav(s, n in LOOPS)
	return _cache[key]

# 50 Hz and its overtones; whole numbers of cycles in one second, so the loop has no seam.
static func _hum() -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(RATE)
	for i in RATE:
		var t := float(i) / RATE
		s[i] = 0.6 * sin(TAU * 50.0 * t) + sin(TAU * 100.0 * t) * 0.5 + sin(TAU * 150.0 * t) * 0.18 + sin(TAU * 400.0 * t) * 0.04
	return s

# Two gusts of different length with calm between; the ends are silent, so the loop has no seam.
static func _wind(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(int(WIND_SECONDS * RATE))
	var lp := 0.0
	var slow := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var g := _gust(t, 1.0, 5.5) + 0.65 * _gust(t, 10.5, 3.2) + 0.3 * _gust(t, 12.8, 4.0)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.04 + 0.1 * g)  # a stronger gust is brighter
		slow = lerpf(slow, lp, 0.02)
		s[i] = (lp - slow) * (0.07 + g) * clampf(minf(t, WIND_SECONDS - t) / 0.8, 0.0, 1.0)
	return s

static func _gust(t: float, start: float, length: float) -> float:
	var x := (t - start) / length
	return pow(sin(PI * x), 2.0) * (0.85 + 0.15 * sin(t * 5.3) * sin(t * 2.1)) if x > 0.0 and x < 1.0 else 0.0

# A porcelain fuse seating: two tiny metallic ticks, dry.
static func _click(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(int(0.09 * RATE))
	for i in s.size():
		var v := 0.0
		for tick: Array in [[0.0, 1.0], [0.028, 0.6]]:
			var t := float(i) / RATE - float(tick[0])
			if t >= 0.0:
				v += float(tick[1]) * (rng.randf_range(-1.0, 1.0) * exp(-600.0 * t) + sin(TAU * 2300.0 * t) * exp(-160.0 * t) + 0.5 * sin(TAU * 3900.0 * t) * exp(-220.0 * t))
		s[i] = v
	return s

# A dry hinge squeal that rises as the tin door swings, then a dull clunk.
static func _door(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(int(0.75 * RATE))
	var phase := 0.0
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var v := 0.0
		if t < 0.5:
			phase += lerpf(190.0, 340.0, t / 0.5) * (1.0 + 0.04 * sin(TAU * 11.0 * t)) / RATE
			var grain := 0.55 + 0.45 * signf(sin(TAU * 37.0 * t))  # the hinge sticks and slips
			v = (fposmod(phase, 1.0) - 0.5) * grain * sin(PI * t / 0.5) * 0.5
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.25)
		var u := t - 0.5
		if u >= 0.0:
			v += sin(TAU * 110.0 * u) * exp(-22.0 * u) + lp * exp(-40.0 * u) + 0.25 * sin(TAU * 610.0 * u) * exp(-30.0 * u)
		s[i] = v
	return s

# A shoe on gritty concrete.
static func _step(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(int(0.2 * RATE))
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.18)
		s[i] = lp * exp(-28.0 * t) * minf(1.0, t / 0.008) + 0.35 * sin(TAU * 80.0 * t) * exp(-35.0 * t)
	return s

# The concrete stairwell rings a little: a few weak, late copies.
static func _echo(dry: PackedFloat32Array) -> PackedFloat32Array:
	var s := dry.duplicate()
	s.resize(dry.size() + int(0.2 * RATE))
	for tap: Array in [[0.031, 0.22], [0.067, 0.13], [0.113, 0.08], [0.171, 0.05]]:
		var d := int(float(tap[0]) * RATE)
		for i in dry.size():
			s[i + d] += dry[i] * float(tap[1])
	return s

# Every sound is normalised to the same peak: the loudness is in the data file.
static func _wav(s: PackedFloat32Array, looped: bool) -> AudioStreamWAV:
	var peak := 0.001
	for v in s:
		peak = maxf(peak, absf(v))
	var bytes := PackedByteArray()
	bytes.resize(s.size() * 2)
	for i in s.size():
		bytes.encode_s16(i * 2, int(s[i] / peak * 0.85 * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	if looped:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = s.size()
	return w
