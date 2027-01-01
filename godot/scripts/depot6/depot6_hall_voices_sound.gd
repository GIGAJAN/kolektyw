# The sound of the voices in the halls (#1136), made in code: two or three men taking turns, low and far off. A glottal pulse
# through three moving mouth resonances, a syllable envelope and a little breath for consonants; the shapes are picked at
# random, so there is never a word in any language. A short chuckle or two, once a wrench laid on sheet metal.
# Pure maths on its own buffers (safe on a worker thread). Test: test/hall_voices_test.gd.
extends RefCounted

const RATE := 11025
const PEAK := 0.8
const FADE_IN_S := 3.0  # it is noticed, it does not begin
const TRAIL_S := 7.0
const BLOCK := 64  # the mouth moves this often (samples)

static func render_job(job: Dictionary, seed_: int, seconds: float) -> void:
	var w := render(seed_, seconds, job)
	if not job["cancel"]:
		job["stream"] = w

# `log` (optional, for the test) gets what was said when: turns [from, to, voice, syllables], laughs and the wrench.
static func render(seed_: int, seconds: float, job := {}, log := {}) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var s := PackedFloat32Array()
	s.resize(int(seconds * RATE))

	var men: Array[Dictionary] = []
	var count := 2 + rng.randi() % 2
	for i in count:  # each his own pitch and size of mouth, one of them further off
		men.append({"pitch": [102.0, 114.0, 126.0][(i + seed_) % 3] + rng.randf_range(-3.0, 3.0),
				"mouth": [0.9, 1.0, 1.12][(i + seed_ / 3) % 3], "level": 1.0 - 0.18 * i})

	var turns: Array = []
	var laughs: Array = []
	var t := 0.3
	var who := 0
	var laugh_at: Array[float] = [seconds * rng.randf_range(0.3, 0.45)]
	if rng.randf() < 0.5:
		laugh_at.append(seconds * rng.randf_range(0.62, 0.78))
	var wrench_at := seconds * rng.randf_range(0.48, 0.58)
	var wrench := -1.0
	while t < seconds - 2.0:
		if job.get("cancel", false):
			return null
		var man := men[who]
		if not laugh_at.is_empty() and t >= laugh_at[0]:
			laugh_at.remove_at(0)
			laughs.append(t)
			t = _laugh(s, t, man, rng) + rng.randf_range(0.4, 1.0)
		if wrench < 0.0 and t >= wrench_at:
			wrench = t
			_wrench(s, t, rng)
			t += rng.randf_range(0.7, 1.4)
		var rate := rng.randf_range(3.2, 4.8)  # syllables a second
		var syllables := rng.randi_range(3, 12)
		var from := t
		t = _phrase(s, t, man, rate, syllables, rng)
		turns.append([from, t, who, syllables])
		t += rng.randf_range(1.8, 4.0) if rng.randf() < 0.18 else rng.randf_range(0.25, 1.1)
		who = (who + 1 + rng.randi() % (count - 1)) % count

	# muffled (two soft low-passes), in from nothing and trailing off
	var a := 0.0
	var b := 0.0
	var peak := 0.001
	var n := s.size()
	for i in n:
		a += (s[i] - a) * 0.62
		b += (a - b) * 0.62
		var at := float(i) / RATE
		var v := b * minf(1.0, at / FADE_IN_S) * clampf((seconds - at) / TRAIL_S, 0.0, 1.0)
		s[i] = v
		peak = maxf(peak, absf(v))
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(s[i] / peak * PEAK * 32767.0))
	log["voices"] = men
	log["turns"] = turns
	log["laughs"] = laughs
	log["wrench"] = wrench
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	return w

# One man's sentence from `from`; returns when it ends. The pitch sinks towards its end.
static func _phrase(s: PackedFloat32Array, from: float, man: Dictionary, rate: float, syllables: int, rng: RandomNumberGenerator) -> float:
	var t := from
	var mouth := [500.0, 1200.0]
	for k in syllables:
		var along := float(k) / maxf(1.0, syllables - 1.0)
		var long := rng.randf_range(0.75, 1.25) / rate
		var next := [rng.randf_range(300.0, 680.0), rng.randf_range(850.0, 1700.0)]
		var pitch := float(man["pitch"]) * lerpf(1.08, 0.9, along) * rng.randf_range(0.96, 1.04)
		var amp := float(man["level"]) * rng.randf_range(0.55, 1.0) * (1.0 - 0.3 * along)
		_syllable(s, t, long * rng.randf_range(0.95, 1.18), pitch, pitch * lerpf(0.99, 0.93, along), mouth, next, float(man["mouth"]), amp,
				rng.randf_range(0.0, 0.5), rng)
		mouth = next
		t += long
	return t

# Three or four closed-mouth "hm" pushes of breath, smaller each time.
static func _laugh(s: PackedFloat32Array, from: float, man: Dictionary, rng: RandomNumberGenerator) -> float:
	var t := from
	var pushes := rng.randi_range(3, 4)
	for k in pushes:
		var pitch := float(man["pitch"]) * (1.12 - 0.05 * k)
		var mouth := [430.0, 1050.0]
		_syllable(s, t, 0.11, pitch, pitch * 0.9, mouth, mouth, float(man["mouth"]), 0.7 * (1.0 - 0.18 * k), 1.0, rng)
		t += rng.randf_range(0.17, 0.21)
	return t

static func _syllable(s: PackedFloat32Array, from: float, long: float, pitch0: float, pitch1: float, f0: Array, f1: Array,
		size: float, amp: float, breath: float, rng: RandomNumberGenerator) -> void:
	var start := int(from * RATE)
	var n := mini(int(long * RATE), s.size() - start)
	var y1 := [0.0, 0.0, 0.0]
	var y2 := [0.0, 0.0, 0.0]
	var c1 := [0.0, 0.0, 0.0]
	var c2 := [0.0, 0.0, 0.0]
	var gain := [0.0, 0.0, 0.0]
	var weight := [1.0, 0.55, 0.15]
	var wide := [90.0, 120.0, 200.0]
	var phase := 0.0
	var last := 0.0
	var breathy := 0.0
	var wobble := 1.0  # no throat holds a note exactly
	for i in n:
		var k := float(i) / n
		if i % BLOCK == 0:
			wobble = rng.randf_range(0.975, 1.025)
			for m in 3:
				var f := (2400.0 if m == 2 else lerpf(f0[m], f1[m], minf(1.0, k * 1.6))) * size
				var r := exp(-PI * float(wide[m]) / RATE)
				c1[m] = 2.0 * r * cos(TAU * f / RATE)
				c2[m] = -r * r
				gain[m] = (1.0 - r) * 2.0 * sin(TAU * f / RATE) * float(weight[m])
		phase = fmod(phase + lerpf(pitch0, pitch1, k) * wobble / RATE, 1.0)
		var g := 0.0  # the throat: slow to open, quick to shut
		if phase < 0.42:
			g = 0.5 - 0.5 * cos(PI * phase / 0.42)
		elif phase < 0.6:
			g = cos(PI * 0.5 * (phase - 0.42) / 0.18)
		var noise := rng.randf_range(-1.0, 1.0)
		breathy += (noise - breathy) * 0.5
		var into := (g - last) * 9.0 + (noise - breathy) * (0.035 + breath * 0.5 * maxf(0.0, 1.0 - k * 5.0))
		last = g
		var v := 0.0
		for m in 3:
			var y: float = into * gain[m] + c1[m] * y1[m] + c2[m] * y2[m]
			y2[m] = y1[m]
			y1[m] = y
			v += y
		var env := sin(PI * minf(1.0, k * 1.15 + 0.02))
		s[start + i] += v * amp * maxf(0.0, env) * sqrt(maxf(0.0, env))

# A wrench put down on a sheet of tin: a small click, a few dull rings, a second smaller touch.
static func _wrench(s: PackedFloat32Array, from: float, rng: RandomNumberGenerator) -> void:
	for touch: Array in [[0.0, 1.0], [0.13, 0.45]]:
		var start := int((from + touch[0]) * RATE)
		for i in mini(int(0.6 * RATE), s.size() - start):
			var t := float(i) / RATE
			var v := sin(TAU * 410.0 * t) * exp(-14.0 * t) + 0.8 * sin(TAU * 1130.0 * t) * exp(-18.0 * t) \
					+ 0.5 * sin(TAU * 1870.0 * t) * exp(-24.0 * t) + 0.4 * rng.randf_range(-1.0, 1.0) * exp(-300.0 * t)
			s[start + i] += v * 0.09 * float(touch[1]) * minf(1.0, t / 0.004)
