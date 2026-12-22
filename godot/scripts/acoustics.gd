# Echo of the room you stand in (#968, stage 1 of #967): builds the audio bus "Room" with one reverb (sending to
# Master), checks the camera against the boxes of this place (data/acoustics.json "GODOT") a few times a second and
# blends the reverb to that room's preset. World sounds go on world_bus(); menu, UI, coins, stamp and music stay on
# Master, dry. Added by place_sounds.gd. No muffling yet (stage 3).
extends Node

const GameData := preload("res://scripts/game_data.gd")
const BUS := &"Room"
const DRY := "dry"
const CLAP_RATE := 22050

@export var place_id := ""

var room := ""  # id of the box the listener is in, "" = outside all of them
var preset := DRY

var _cfg: Dictionary = {}
var _reverb: AudioEffectReverb
var _from: Dictionary = {}
var _to: Dictionary = {}
var _now: Dictionary = {}
var _blend := 1.0  # 0..1, 1 = arrived
var _check_in := 0.0
var _clap: AudioStreamWAV

# The bus for sounds that happen in the world; Master when the echo is off or no place has built it.
static func world_bus() -> StringName:
	return BUS if AudioServer.get_bus_index(BUS) >= 0 else &"Master"

func _ready() -> void:
	_cfg = GameData.load_data("acoustics")["GODOT"] as Dictionary
	if not bool(_cfg["enabled"]):  # the off switch for a weak PC: no bus, no effects, everything stays on Master
		_remove_bus()
		set_process(false)
		return
	_reverb = _build_bus()
	_now = _values(DRY)
	_from = _now
	_to = _now
	_apply()

func _exit_tree() -> void:
	for p in get_children():
		if p is AudioStreamPlayer:
			p.stop()
			p.stream = null
	if _reverb != null:  # the bus outlives the scene: the next screen must not ring like the last room
		_now = _values(DRY)
		_apply()

func _process(delta: float) -> void:
	_check_in -= delta
	if _check_in <= 0.0:
		_check_in = 1.0 / float(_cfg["checksPerSecond"])
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			_enter(room_at(camera.global_position))
	if _blend >= 1.0:
		return
	_blend = minf(1.0, _blend + delta / float(_cfg["blendSeconds"]))
	for key in _to:
		_now[key] = lerpf(float(_from[key]), float(_to[key]), _blend)
	_apply()

# The id of the first box of this place that holds the point, or "".
func room_at(at: Vector3) -> String:
	for box: Dictionary in (_cfg["rooms"] as Dictionary).get(place_id, []):
		var a := box["a"] as Array
		var b := box["b"] as Array
		var y := box["y"] as Array
		if at.x >= float(a[0]) and at.x <= float(b[0]) and at.z >= float(a[1]) and at.z <= float(b[1]) \
				and at.y >= float(y[0]) and at.y <= float(y[1]):
			return String(box["id"])
	return ""

func _enter(id: String) -> void:
	if id == room:
		return
	room = id
	preset = DRY
	for box: Dictionary in (_cfg["rooms"] as Dictionary).get(place_id, []):
		if String(box["id"]) == id:
			preset = String(box["preset"])
	_from = _now.duplicate()
	_to = _values(preset)
	_blend = 0.0

func _values(name_: String) -> Dictionary:
	return ((_cfg["presets"] as Dictionary)[name_] as Dictionary).duplicate()

# Every key of a preset is a property of AudioEffectReverb.
func _apply() -> void:
	for key in _now:
		_reverb.set(key, _now[key])

# One bus, one reverb, however many places have been loaded before.
func _build_bus() -> AudioEffectReverb:
	var i := AudioServer.get_bus_index(BUS)
	if i < 0:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, BUS)
		AudioServer.set_bus_send(i, &"Master")
	if AudioServer.get_bus_effect_count(i) == 0:
		AudioServer.add_bus_effect(i, AudioEffectReverb.new())
	return AudioServer.get_bus_effect(i, 0) as AudioEffectReverb

func _remove_bus() -> void:
	var i := AudioServer.get_bus_index(BUS)
	if i >= 0:
		AudioServer.remove_bus(i)

# TEMPORARY (stage 5 removes it): a clap to compare how places ring.
func _unhandled_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo or k.alt_pressed or k.ctrl_pressed:
		return
	if k.physical_keycode == OS.find_keycode_from_string(String(_cfg["clap"]["key"])):
		clap()

func clap() -> AudioStreamPlayer:
	if _clap == null:
		_clap = _make_clap()
	var p := AudioStreamPlayer.new()
	p.stream = _clap
	p.bus = world_bus()
	p.volume_db = linear_to_db(float(_cfg["clap"]["volume"]))
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()
	return p

# A short burst of noise that dies in a few hundredths of a second (16-bit mono), made in code.
func _make_clap() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 968
	var samples := int(CLAP_RATE * 0.12)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var last := 0.0
	for n in samples:
		var t := float(n) / CLAP_RATE
		var noise := rng.randf_range(-1.0, 1.0)
		var bright := noise - last * 0.6  # takes the rumble out: hands, not a thud
		last = noise
		var env := minf(1.0, t / 0.001) * exp(-t / 0.018)
		data.encode_s16(n * 2, int(clampf(bright * env * 0.6, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = CLAP_RATE
	wav.data = data
	return wav
