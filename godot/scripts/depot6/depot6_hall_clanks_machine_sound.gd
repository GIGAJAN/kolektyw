# The machine heard running in an empty hall (#1137), made in code. One loop per machine, longer than 8 s and seamless by
# construction: every tone makes a whole number of turns in it, knocks wrap round its end and the noise is cross-faded into
# itself. Spin-up and run-down are the player's pitch and volume (depot6_hall_clanks_machine.gd), so they fit any moment.
extends RefCounted

const RATE := 22050
const KINDS := ["lathe", "press"]
const PEAK := 0.7
const FADE_S := 0.5  # the noise's cross-fade
# the press's strokes, s between two: slightly uneven, together the length of its loop
const STROKES := [1.42, 1.53, 1.34, 1.56, 1.41, 1.5]

static var _cache: Dictionary = {}

static func stream(kind: String) -> AudioStreamWAV:
	if not _cache.has(kind):
		var w := _wav(_lathe() if kind == "lathe" else _press() if kind == "press" else _clicks())
		if kind != "clicks":
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_end = w.data.size() / 2
		_cache[kind] = w
	return _cache[kind]

static func _lathe() -> PackedFloat32Array:
	var n := 9 * RATE
	var seconds := float(n) / RATE
	var rng := RandomNumberGenerator.new()
	rng.seed = 609
	var rumble := _noise(rng, n, 0.035)
	var hiss := _noise(rng, n, 0.8)
	var s := PackedFloat32Array()
	s.resize(n)
	var prev := 0.0
	var slow := TAU / seconds  # one turn per loop: every wobble below is a whole multiple of it
	for i in n:
		var t := float(i) / RATE
		var load_ := 1.0 + 0.12 * sin(slow * 3.0 * t) + 0.07 * sin(slow * 11.0 * t + 1.0)
		var v := 0.0
		for h: Array in [[50.0, 0.32], [100.0, 0.5], [150.0, 0.14], [200.0, 0.1], [300.0, 0.05]]:  # mains hum
			v += float(h[1]) * sin(TAU * float(h[0]) * t + float(h[0]))
		var wobble := 2.4 * sin(slow * 14.0 * t) + 1.3 * sin(slow * 5.0 * t + 2.0)  # the gears follow the spindle
		v += (0.13 * sin(TAU * 437.0 * t + wobble) + 0.07 * sin(TAU * 618.0 * t + wobble * 1.4)) * load_
		v += rumble[i] * 3.2 * load_
		var swarf := maxf(0.0, sin(slow * 2.0 * t - 1.2) + 0.35 * sin(slow * 7.0 * t))  # comes and goes
		v += (hiss[i] - prev) * 0.22 * swarf * (0.6 + 0.4 * sin(slow * 59.0 * t))
		prev = hiss[i]
		s[i] = v
	for turn in 14:  # an uneven tick once a turn of the chuck
		var at := (turn + rng.randf_range(-0.05, 0.05)) * seconds / 14.0
		_knock(s, rng, at, rng.randf_range(0.3, 0.5), [[760.0, 0.5, 60.0], [1630.0, 0.25, 80.0]], 0.5)
	return s

static func _press() -> PackedFloat32Array:
	var seconds := 0.0
	for g: float in STROKES:
		seconds += g
	var n := int(roundf(seconds * RATE))
	seconds = float(n) / RATE
	var rng := RandomNumberGenerator.new()
	rng.seed = 610
	var rumble := _noise(rng, n, 0.025)
	var s := PackedFloat32Array()
	s.resize(n)
	var slow := TAU / seconds
	for i in n:
		var t := float(i) / RATE
		var wheel := 1.0 + 0.3 * sin(slow * 19.0 * t) + 0.1 * sin(slow * 4.0 * t)  # the flywheel, a bit out of true
		s[i] = rumble[i] * 3.6 * wheel + (0.2 * sin(TAU * roundf(47.0 * seconds) / seconds * t) + 0.09 * sin(TAU * roundf(94.0 * seconds) / seconds * t)) * wheel
	var at := 0.3
	for g: float in STROKES:
		var hard := rng.randf_range(0.85, 1.0)
		_knock(s, rng, at, hard * 1.5, [[58.0, 1.0, 9.0], [97.0, 0.6, 13.0], [181.0, 0.3, 20.0]], 0.5)  # the thump
		_knock(s, rng, at + 0.11, hard * 0.55, [[612.0, 0.7, 26.0], [1377.0, 0.5, 34.0], [2290.0, 0.25, 50.0]], 0.7)  # the clack
		at += g
	return s

# A motor's last clicks as it comes to rest: fewer and fainter.
static func _clicks() -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 611
	var s := PackedFloat32Array()
	s.resize(int(2.8 * RATE))
	var at := 0.5
	var gap := 0.16
	var hard := 1.0
	while at < 2.5:
		_knock(s, rng, at, hard, [[540.0, 0.6, 45.0], [1290.0, 0.3, 65.0]], 0.6)
		at += gap
		gap *= 1.35
		hard *= 0.82
	return s

# Low-passed noise of n samples whose end runs into its start.
static func _noise(rng: RandomNumberGenerator, n: int, bright: float) -> PackedFloat32Array:
	var tail := int(FADE_S * RATE)
	var raw := PackedFloat32Array()
	raw.resize(n + tail)
	var low := 0.0
	for i in n + tail:
		low = lerpf(low, rng.randf_range(-1.0, 1.0), bright)
		raw[i] = low
	var out := raw.slice(0, n)
	for i in tail:
		var a := float(i) / tail * PI / 2.0  # equal power, so the join is not quieter
		out[i] = raw[i] * sin(a) + raw[n + i] * cos(a)
	return out

# A struck part at `when` s; what runs past the end goes on at the start.
static func _knock(s: PackedFloat32Array, rng: RandomNumberGenerator, when: float, hard: float, tones: Array, tick: float) -> void:
	var start := int(when * RATE)
	var low := 0.0
	for j in int(0.6 * RATE):
		var t := float(j) / RATE
		low = lerpf(low, rng.randf_range(-1.0, 1.0), 0.4)
		var v := low * tick * exp(-90.0 * t)
		for k: Array in tones:
			v += float(k[1]) * sin(TAU * float(k[0]) * t) * exp(-float(k[2]) * t)
		var i := posmod(start + j, s.size())
		s[i] += v * hard * minf(1.0, t / 0.004)

static func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var peak := 0.001
	for v in samples:
		peak = maxf(peak, absf(v))
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(samples[i] / peak * PEAK * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	return w
