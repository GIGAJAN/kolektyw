# The crackle of the live wire (#768, MOODBOARD "Live wires"), made in code like fuse_box_sound.gd: a second of dry spits
# that loops. The hum and the crack of a touch are the fuse box's. Nothing plays in --headless (see sfx.gd).
extends RefCounted

const RATE := 22050

static var _crackle: AudioStreamWAV

static func crackle() -> AudioStreamWAV:
	if _crackle != null:
		return _crackle
	var rng := RandomNumberGenerator.new()
	rng.seed = 768
	var bytes := PackedByteArray()
	bytes.resize(RATE * 2)
	var spit := 0.0
	for i in RATE:
		if rng.randf() < 0.0014:
			spit = rng.randf_range(0.4, 1.0)
		spit *= 0.985
		bytes.encode_s16(i * 2, int(rng.randf_range(-1.0, 1.0) * spit * 0.8 * 32767.0))
	_crackle = AudioStreamWAV.new()
	_crackle.format = AudioStreamWAV.FORMAT_16_BITS
	_crackle.mix_rate = RATE
	_crackle.data = bytes
	_crackle.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_crackle.loop_end = RATE
	return _crackle
