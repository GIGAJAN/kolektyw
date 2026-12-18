# The three numbers of the cellar phone (#433) and the hook for the garage call.
# The garage screen is built elsewhere (vehicles, #434): it sets `PhoneCalls.garage_handler = <Callable>` when it is ready.
# Until then the call only gives a short line of text (shown on the phone screen).
class_name PhoneCalls
extends RefCounted

static var garage_handler := Callable()

const GARAGE_TEXT := "Wiktor: \"Garaż? Przyjedź z kasą, pogadamy. Papierów nie trzeba.\""

# Opens the garage screen if one is connected; returns false when there is none yet (the phone then shows GARAGE_TEXT).
static func open_garage() -> bool:
	if garage_handler.is_valid():
		garage_handler.call()
		return true
	return false

# A dial ticking back then one line ringing (phone.js playDial), synthesised so it needs no file.
static func make_ring() -> AudioStreamWAV:
	var rate := 22050
	var n := int(1.3 * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 433
	for i in n:
		var t := float(i) / float(rate)
		var v := 0.0
		for k in 6:  # six dial ticks
			var u := t - 0.05 - k * 0.075
			if u >= 0.0:
				v += (rng.randf() * 2.0 - 1.0) * 0.5 * _env(u, 0.0005, 0.012) + sin(TAU * 1300.0 * u) * 0.2 * _env(u, 0.0005, 0.01)
		var r := t - 0.7  # then the low warbling ring
		if r >= 0.0:
			v += sin(TAU * 425.0 * r) * (0.5 + 0.5 * sin(TAU * 25.0 * r)) * 0.22 * _env(r, 0.01, 0.35)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w

static func _env(t: float, attack: float, decay: float) -> float:
	return minf(1.0, t / attack) * exp(-t / decay)
