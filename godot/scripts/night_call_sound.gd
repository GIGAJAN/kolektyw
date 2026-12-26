# The sounds of the night call (#1133), all made in code: the old mechanical bell, and what is heard in the handset.
# The handset sound is baked whole into one wav, through an old telephone of cheap plastic (narrow band, a hollow shell, a
# carbon microphone, a noisy line), so there is no audio bus to build and remove. "home" is your own allotment at night, heard from the hut: the plots have no
# recordings of their own, so it is made here (only the far dog is borrowed from depot 6).
# Heavy part (handset) is pure arithmetic on arrays: night_call.gd runs it on a worker thread while the bell rings.
extends RefCounted

const RATE := 22050
const SECONDS := 20.0
const VARIANTS: Array[String] = ["rails", "home"]
const FAR_DOG := "res://places/depot/sounds/farDog.wav"
const STEPS_FROM := 9.3     # "home": the first step
const STEP_GAP := 1.05
const STEPS := 7            # after the last one there is only the wind

# The old telephone of cheap plastic: everything in the handset goes through this.
const BAND_LOW := 350.0     # Hz, nothing under it
const BAND_HIGH := 3000.0   # Hz, nothing over it
const BAND_Q: Array[float] = [0.518, 0.707, 1.932]  # three biquads a side = a steep 6th order edge
const SHELL := [[950.0, 4.0, 7.0], [1900.0, 5.0, 6.0], [2700.0, 6.0, 4.0]]  # the thin cup rings: Hz, Q, dB
const COMB_SECONDS := 0.00068  # one very short echo inside the cup: boxy, nasal
const COMB_GAIN := 0.35
const MIC_DRIVE := {"rails": 1.5, "home": 1.7}  # how hard the carbon microphone is hit
const MIC_LOPSIDED := 0.7   # the other half of the wave gives less: even harmonics
const MIC_SQUEEZE := 0.5    # compression: loud moments pull the level down
const LEVEL := {"rails": 0.55, "home": 0.48}  # peak of the content, the line comes on top
const BUZZ_HZ := 1450.0     # the loose shell rattling on loud moments
const BUZZ_OVER := 0.22     # envelope over which it starts
const BUZZ_GAIN := 0.12
const HISS_PEAK := 0.16     # hiss, hum and crackle together
const HUM_GAIN := 0.004     # each harmonic of the 50 Hz mains that gets through (350-650 Hz)
const DROPS := [[3.9, 0.055], [7.45, 0.07]]  # the contact lets go: at, for (never on the steps or the last silence)
const CLICK_PEAK := 0.6

# The recorded sounds "home" borrows, as samples at RATE. Main thread only (it loads).
static func clips() -> Dictionary:
	return {"dog": _samples(load(FAR_DOG))}

# The files are imported compressed, so they are played into a buffer instead of read.
static func _samples(st: AudioStream) -> PackedFloat32Array:
	var mix := AudioServer.get_mix_rate()
	var play := st.instantiate_playback()
	play.start()
	var got := play.mix_audio(1.0, int(st.get_length() * mix))
	var out := PackedFloat32Array()
	out.resize(int(got.size() * RATE / mix))
	for i in out.size():
		var at := i * mix / RATE
		var a := int(at)
		var b := mini(a + 1, got.size() - 1)
		out[i] = lerpf(got[a].x + got[a].y, got[b].x + got[b].y, at - a) * 0.5
	return out

# One ring: a clapper beating between two gongs for a second, then they die away.
static func bell() -> AudioStreamWAV:
	var out := _silence(1.7)
	var rng := _rng(433)
	var t := 0.0
	var k := 0
	while t < 1.0:
		var f := 1180.0 if k % 2 == 0 else 1420.0
		var from := int(t * RATE)
		var hit := rng.randf_range(0.75, 1.0)
		for i in mini(int(0.6 * RATE), out.size() - from):
			var u := float(i) / RATE
			var v := sin(TAU * f * u) * exp(-u / 0.16) + 0.55 * sin(TAU * f * 2.76 * u) * exp(-u / 0.07) \
					+ 0.25 * sin(TAU * f * 5.4 * u) * exp(-u / 0.025)
			if u < 0.004:  # the clapper itself
				v += rng.randf_range(-1.0, 1.0) * 0.8
			out[from + i] += v * hit * minf(1.0, u / 0.0008)
		t += 0.042 * rng.randf_range(0.95, 1.05)
		k += 1
	_normalize(out, 0.8)
	_edges(out, 0.001, 0.05)
	return _wav(out)

# `variant`: "rails" or "home"; `from` = clips(). About SECONDS long, ends with a dry click.
static func handset(variant: String, from: Dictionary) -> AudioStreamWAV:
	var rng := _rng(hash(variant))
	var out := _silence(SECONDS)
	if variant == "rails":
		_rails(out, rng)
	else:
		_home(out, rng, from)
	_telephone(out, variant)
	var line := _line(SECONDS, rng)
	for i in out.size():
		out[i] += line[i]
	for d: Array in DROPS:
		var from_i := int(d[0] * RATE)
		var length := int(d[1] * RATE)
		for i in length:
			out[from_i + i] *= maxf(0.0, 1.0 - minf(i, length - i) / (0.003 * RATE))
	# the line goes dead: a dry plastic click, then only its own noise
	var at := int((SECONDS - 0.25) * RATE)
	var click := _silence(0.25)
	for i in int(0.006 * RATE):
		click[i] = (rng.randf_range(-0.5, 0.5) + (1.0 if i < 20 else 0.0)) * exp(-i / (0.002 * RATE))
	_band(click)
	_shell(click)
	_normalize(click, CLICK_PEAK)
	for i in range(at, out.size()):
		out[i] = line[i] * 0.6 + click[mini(i - at, click.size() - 1)]
	_edges(out, 0.05, 0.0)
	return _wav(out)

# What is left on the line after the click: looped until you hang up.
static func dead_line() -> AudioStreamWAV:
	var out := _line(4.5, _rng(17)).slice(int(0.5 * RATE))  # past the filters' first moments
	for i in out.size():
		out[i] *= 0.6
	var w := _wav(out)
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = out.size()
	return w

# Band, cup, carbon microphone, band again, then the plastic buzzing along.
static func _telephone(out: PackedFloat32Array, variant: String) -> void:
	_band(out)
	_shell(out)
	_normalize(out, MIC_DRIVE[variant])
	var env := 0.0
	var fall := exp(-1.0 / (0.04 * RATE))
	for i in out.size():
		var x := out[i]
		env = maxf(absf(x), env * fall)
		x /= 1.0 + MIC_SQUEEZE * env
		out[i] = tanh(x) if x >= 0.0 else tanh(x * MIC_LOPSIDED) / MIC_LOPSIDED * 0.8
	_band(out)
	_normalize(out, LEVEL[variant])
	env = 0.0
	for i in out.size():
		env = maxf(absf(out[i]), env * fall)
		if env > BUZZ_OVER:
			var t := float(i) / RATE
			out[i] += sin(TAU * BUZZ_HZ * t) * absf(sin(TAU * 67.0 * t)) * (env - BUZZ_OVER) * BUZZ_GAIN
	_normalize(out, LEVEL[variant])

# Wheels over rail joints far off: clack-clack, clack-clack, a long gap. The same loudness from start to end: it
# neither comes nor goes.
static func _rails(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var low := 0.0
	var mid := 0.0
	var wind := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var white := rng.randf_range(-1.0, 1.0)
		low += (white - low) * 0.11   # the rumble, around 400 Hz: the handset lets nothing lower through
		mid += (low - mid) * 0.11
		wind += (white - wind) * 0.25
		out[i] = mid * 0.55 + wind * 0.035 * (1.0 + 0.6 * sin(TAU * 0.13 * t) * sin(TAU * 0.07 * t + 1.0))
	var t := 0.9
	while t < SECONDS - 1.3:
		for pair in [0.0, 0.42]:
			for axle in [0.0, 0.13]:
				_clack(out, t + pair + axle, 0.3 if axle == 0.0 else 0.24, rng)
		t += 1.7
	_edges(out, 0.8, 0.3)

static func _clack(out: PackedFloat32Array, at: float, gain: float, rng: RandomNumberGenerator) -> void:
	var from := int(at * RATE)
	for i in mini(int(0.09 * RATE), out.size() - from):
		var u := float(i) / RATE
		var v := rng.randf_range(-1.0, 1.0) * exp(-u / 0.008) * 0.7 + sin(TAU * 520.0 * u) * exp(-u / 0.022) \
				+ sin(TAU * 930.0 * u) * exp(-u / 0.012) * 0.5
		out[from + i] += v * gain * minf(1.0, u / 0.001)

# Your own allotment, heard from the hut: gusts over the plots, a loose sheet of tin, boards, one dog far off, then slow
# steps on trodden earth and gravel coming up to the door. They stop. Only the wind.
static func _home(out: PackedFloat32Array, rng: RandomNumberGenerator, from: Dictionary) -> void:
	var low := 0.0
	var mid := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var white := rng.randf_range(-1.0, 1.0)
		low += (white - low) * 0.14
		mid += (low - mid) * 0.2
		var gust := 0.6 + 0.3 * sin(TAU * 0.16 * t + 4.0) + 0.1 * sin(TAU * 0.41 * t + 1.0)
		out[i] = mid * 0.28 * gust * gust
	for k: Array in [[1.4, 0.17], [3.3, 0.2], [3.62, 0.09], [6.9, 0.14], [11.8, 0.07]]:
		_tin(out, k[0], k[1], rng)
	_creak(out, 2.3, 0.7, 0.05, rng)
	_creak(out, 7.6, 0.9, 0.04, rng)
	_add(out, from["dog"], 4.7, 0.12)
	for n in STEPS:
		_step(out, STEPS_FROM + n * STEP_GAP + rng.randf_range(-0.05, 0.05), 0.22 + 0.78 * pow(float(n) / (STEPS - 1), 1.3), rng)
	_edges(out, 0.8, 0.0)

# A loose sheet of tin knocked by the wind.
static func _tin(out: PackedFloat32Array, at: float, gain: float, rng: RandomNumberGenerator) -> void:
	var from := int(at * RATE)
	for i in mini(int(0.5 * RATE), out.size() - from):
		var u := float(i) / RATE
		var v := sin(TAU * 430.0 * u) * exp(-u / 0.12) + sin(TAU * 717.0 * u) * exp(-u / 0.09) * 0.7 \
				+ sin(TAU * 1130.0 * u) * exp(-u / 0.05) * 0.4 + rng.randf_range(-0.6, 0.6) * exp(-u / 0.01)
		out[from + i] += v * gain * minf(1.0, u / 0.003)

# Boards giving: wood sticking and slipping, a run of small ticks that slows down.
static func _creak(out: PackedFloat32Array, at: float, seconds: float, gain: float, rng: RandomNumberGenerator) -> void:
	var from := int(at * RATE)
	var next := 0
	var tick := 0
	for i in int(seconds * RATE):
		if i == next:
			tick = i
			next += int(RATE / lerpf(85.0, 40.0, i / (seconds * RATE)) * rng.randf_range(0.85, 1.15))
		var u := float(i - tick) / RATE
		out[from + i] += sin(TAU * 640.0 * u) * exp(-u / 0.004) * gain * sin(PI * i / (seconds * RATE))

# One boot on earth and gravel: the heel, then the grit rolling under the sole.
static func _step(out: PackedFloat32Array, at: float, gain: float, rng: RandomNumberGenerator) -> void:
	var from := int(at * RATE)
	var grain := 0.0
	var soft := 0.0
	for i in mini(int(0.3 * RATE), out.size() - from):
		var u := float(i) / RATE
		var roll := exp(-u / 0.035) + 0.7 * exp(-pow((u - 0.13) / 0.045, 2.0))  # heel, toe
		if rng.randf() < 2600.0 * roll / RATE:
			grain = rng.randf_range(-1.0, 1.0)
		soft += (grain - soft) * 0.45
		grain *= 0.93
		out[from + i] += (soft * 0.9 * roll + sin(TAU * 330.0 * u) * exp(-u / 0.025) * 0.35) * gain * minf(1.0, u / 0.004)

static func _add(out: PackedFloat32Array, clip: PackedFloat32Array, at: float, gain: float) -> void:
	var from := int(at * RATE)
	for i in mini(clip.size(), out.size() - from):
		out[from + i] += clip[i] * gain

# The steep narrow band.
static func _band(out: PackedFloat32Array) -> void:
	for q in BAND_Q:
		for high: bool in [true, false]:
			var w: float = TAU * (BAND_LOW if high else BAND_HIGH) / RATE
			var alpha := sin(w) / (2.0 * q)
			var c := cos(w)
			var b := ((1.0 + c) if high else (1.0 - c)) * 0.5
			_biquad(out, b, -2.0 * b if high else 2.0 * b, b, 1.0 + alpha, -2.0 * c, 1.0 - alpha)

# The thin plastic cup: its resonances and the echo off its far wall.
static func _shell(out: PackedFloat32Array) -> void:
	for r: Array in SHELL:
		var w: float = TAU * r[0] / RATE
		var q: float = r[1]
		var alpha := sin(w) / (2.0 * q)
		var a := pow(10.0, float(r[2]) / 40.0)
		_biquad(out, 1.0 + alpha * a, -2.0 * cos(w), 1.0 - alpha * a, 1.0 + alpha / a, -2.0 * cos(w), 1.0 - alpha / a)
	var late := int(round(COMB_SECONDS * RATE))
	for i in range(out.size() - 1, late - 1, -1):
		out[i] += out[i - late] * COMB_GAIN

static func _biquad(out: PackedFloat32Array, b0: float, b1: float, b2: float, a0: float, a1: float, a2: float) -> void:
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	for i in out.size():
		var x := out[i]
		var y := (b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2) / a0
		x2 = x1
		x1 = x
		y2 = y1
		y1 = y
		out[i] = y

# Hiss, the mains hum and a sparse crackle, through the same telephone.
static func _line(seconds: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var noise := _silence(seconds)
	var pop := 0.0
	for i in noise.size():
		if rng.randf() < 3.0 / RATE:  # about three crackles a second
			pop = rng.randf_range(-0.3, 0.3)
		var hum := 0.0
		for k in range(7, 14):
			hum += sin(TAU * 50.0 * k * i / RATE)
		noise[i] = rng.randf_range(-0.03, 0.03) + pop + hum * HUM_GAIN
		pop *= 0.8
	_band(noise)
	_shell(noise)
	_normalize(noise, HISS_PEAK)
	return noise

static func _rng(seed_: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	return rng

static func _silence(seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * RATE))
	return out

static func _normalize(out: PackedFloat32Array, peak: float) -> void:
	var top := 0.0001
	for v in out:
		top = maxf(top, absf(v))
	for i in out.size():
		out[i] *= peak / top

static func _edges(out: PackedFloat32Array, rise: float, fall: float) -> void:
	var a := int(rise * RATE)
	var b := int(fall * RATE)
	for i in a:
		out[i] *= float(i) / a
	for i in b:
		out[out.size() - 1 - i] *= float(i) / b

static func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w
