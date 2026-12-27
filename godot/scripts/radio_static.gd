# The low static under the cellar radio's words (#1134), built in code as a looped WAV. No voice is made in code: the far
# announcer waits for a real recording (data/news.json RADIO "voiceFile"). Level: RADIO "staticBed".
extends RefCounted

const RATE := 22050

static var _made: AudioStreamWAV   # made once, every radio loops the same one

static func stream(seconds: float) -> AudioStreamWAV:
	if _made != null:
		return _made
	var n := int(seconds * RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1134
	var data := PackedByteArray()
	data.resize(n * 2)
	var soft := 0.0
	for i in n:
		var x := rng.randf_range(-1.0, 1.0)
		soft += (x - soft) * 0.5
		var crackle := x * 4.0 if rng.randf() < 0.0004 else 0.0
		data.encode_s16(i * 2, int(clampf((x - soft) * 0.8 + crackle * 0.2, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = n
	_made = w
	return w
