# The pattern shop of the warehouse now and then lets out one short, quiet, dry creak of timber (#1278), somewhere among the
# figures. Synthesized here, numbers in store_inside.json "CREAK". Only the player hears it: guards listen to noise events, not to this.
class_name Depot6StoreCreak
extends AudioStreamPlayer3D

const GameData := preload("res://scripts/game_data.gd")
const RATE := 22050
var _wait: Array
var _left := 0.0

static func cfg() -> Dictionary:
	return GameData.load_data("depot6/store_inside")["CREAK"]

func _init() -> void:
	var c := cfg()
	name = "StoreCreak"
	position = Vector3(c["pos"][0], c["pos"][1], c["pos"][2])
	volume_db = float(c["db"])
	max_db = float(c["db"])  # never louder close by
	max_distance = float(c["reach"])
	unit_size = 4.0
	stream = synth(float(c["peak"]))
	_wait = c["wait"]
	_left = randf_range(_wait[0], _wait[1])

func _process(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	_left = randf_range(_wait[0], _wait[1])
	pitch_scale = randf_range(0.85, 1.1)
	play()

# Wood under strain sticks and slips: a run of small knocks, each ringing two dull tones of the board, coming slower towards
# the end. Scaled so that the loudest sample is `peak`.
static func synth(peak: float) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1278
	var wave := PackedFloat32Array()
	wave.resize(int(RATE * 0.8))
	var t := 0.02
	var gap := 0.022
	while t < 0.6:
		var hit := rng.randf_range(0.35, 1.0) * sin(PI * clampf(t / 0.62, 0.05, 0.95))
		var f := rng.randf_range(330.0, 410.0)
		var from := int(t * RATE)
		for i in mini(int(RATE * 0.06), wave.size() - from):
			var s := float(i) / RATE
			wave[from + i] += hit * exp(-s * 110.0) * (sin(TAU * f * s) + 0.6 * sin(TAU * f * 2.37 * s) + rng.randf_range(-0.25, 0.25) * exp(-s * 300.0))
		t += gap * rng.randf_range(0.7, 1.35)
		gap *= 1.07
	var top := 0.0001
	for v in wave:
		top = maxf(top, absf(v))
	var data := PackedByteArray()
	data.resize(wave.size() * 2)
	for i in wave.size():
		data.encode_s16(i * 2, int(wave[i] / top * peak * 32767.0))
	var out := AudioStreamWAV.new()
	out.format = AudioStreamWAV.FORMAT_16_BITS
	out.mix_rate = RATE
	out.data = data
	return out
