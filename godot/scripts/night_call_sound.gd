# The sounds of the night call (#1133): the old mechanical bell, made in code, and what is heard in the handset: real
# recordings approved by a person, already through the cheap-plastic telephone, with line noise and the final click
# (sounds/phone/, see CREDITS.txt there). "home" is your own allotment, then somebody out of breath at the mouthpiece.
extends RefCounted

const RATE := 22050         # of the bell made here
const VARIANTS: Array[String] = ["rails", "home"]
const DIR := "res://sounds/phone/"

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

static func handset(variant: String) -> AudioStream:
	return load(DIR + "call_%s.ogg" % variant)

# What is left on the line after the click: looped until you hang up (the loop is set in its .import).
static func dead_line() -> AudioStream:
	return load(DIR + "call_dead_line.ogg")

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
