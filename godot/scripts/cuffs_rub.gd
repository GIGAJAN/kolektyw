# Rubbing the handcuffs through on a sharp edge (#241 stage 2). NOT a pause: the raid goes on around you. Once a beat the
# chain's link drops into the worn groove; press A and D in turn while it sits there (you see your own hands: cuff_rub_view.gd, #955). A good stroke counts, a press off the beat or the
# same key twice takes one back, and EVERY stroke is loud. `strokes` good ones and the cuffs give way. Walking forward / back,
# Esc or E again stops and the progress is lost. Numbers: data/cuffing.json RUB. Test drives press() / step() by hand.
extends CanvasLayer

signal stroke(good: bool)
signal opened
signal stopped

const GameData := preload("res://scripts/game_data.gd")
const ControlsScript := preload("res://scripts/controls.gd")
const HandsView := preload("res://scripts/cuff_hands_view.gd")
const RubView := preload("res://scripts/cuff_rub_view.gd")
const WirePickScript := preload("res://scripts/wire_pick.gd")

const LEFT := -1
const RIGHT := 1

var cfg: Dictionary
var time := 0.0        # seconds since the start; the marker is at 0.5 on every beat
var progress := 0      # good strokes so far
var last_side := 0
var done := false
var _used_beat := -1   # one good stroke a beat: no rattling A D inside one window
var _e_down := false   # E pressed again: we stop when it comes UP, so the interactor does not start us again at once
var _rasp: AudioStreamPlayer
var _view: Node3D      # your hands; null where nothing is drawn (headless)

func _init() -> void:
	cfg = GameData.load_data("cuffing")["RUB"]

func _ready() -> void:
	layer = 4
	_rasp = AudioStreamPlayer.new()
	_rasp.stream = make_rasp()
	_rasp.volume_db = linear_to_db(float(cfg["raspVolume"]))
	add_child(_rasp)
	var keys := [ControlsScript.label("move_left"), ControlsScript.label("move_right")]
	_view = HandsView.open(RubView, self, "%s / %s na zmianę, gdy ogniwo w rowku   Esc: przerwij" % keys)

func beat() -> float:
	return float(cfg["beatSeconds"])

# 0..1 along the beat; 0.5 = the link is in the middle of the groove.
func marker() -> float:
	return fposmod(time, beat()) / beat()

func on_beat() -> bool:
	return absf(marker() - 0.5) * beat() <= float(cfg["windowSeconds"]) * 0.5

func step(dt: float) -> void:
	if done or dt <= 0.0:
		return
	time += dt

func press(side: int) -> void:
	if done:
		return
	var now := int(floor(time / beat()))
	var good := on_beat() and side != last_side and now != _used_beat
	last_side = side
	if good:
		_used_beat = now
		progress += 1
	else:
		progress = maxi(0, progress - int(cfg["missPenalty"]))
	if is_instance_valid(_view):
		_view.call("stroke", side, good)
	_rasp.pitch_scale = randf_range(0.93, 1.07) * (1.0 if good else 0.82)
	_rasp.play()
	stroke.emit(good)
	if progress >= int(cfg["strokes"]):
		done = true
		_end_view("opened")
		opened.emit()

func stop() -> void:
	if done:
		return
	done = true
	progress = 0
	stopped.emit()

func close() -> void:
	done = true
	_end_view("stopped")
	queue_free()

func _end_view(how: String) -> void:
	if is_instance_valid(_view):
		_view.call("end", how)   # it shows the end by itself, then goes

func _input(event: InputEvent) -> void:
	if done or not event is InputEventKey:
		return
	var k := event as InputEventKey
	if k.is_action("interact"):
		if k.pressed and not k.echo:
			_e_down = true
		elif not k.pressed and _e_down:
			stop()
		return
	if not k.pressed or k.echo:
		return
	if k.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()   # Esc must not also open the pause menu
		stop()
	elif k.is_action("move_left"):
		press(LEFT)
	elif k.is_action("move_right"):
		press(RIGHT)

func _process(delta: float) -> void:
	if done:
		return
	if DisplayServer.get_name() != "headless" and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		stop()
		return
	if Input.is_action_pressed("move_forward") or Input.is_action_pressed("move_back"):
		stop()
		return
	step(minf(delta, 0.05))

# ---- sounds, made in code ---------------------------------------------------------------------------------------

# A short dry metal rasp: hiss chopped into grains (the teeth of the torn sheet), a little ring under it.
static func make_rasp() -> AudioStreamWAV:
	var rate := 22050
	var length := 0.2
	var n := int(length * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 241
	var lp := 0.0
	for i in n:
		var t := float(i) / float(rate)
		var noise := rng.randf() * 2.0 - 1.0
		lp += 0.45 * (noise - lp)
		var teeth := pow(absf(sin(PI * t * 95.0)), 3.0)
		var env := minf(1.0, t / 0.012) * minf(1.0, (length - t) / 0.06)
		var v := ((noise - lp) * 0.8 + sin(TAU * 2900.0 * t) * 0.12) * (0.2 + 0.8 * teeth) * env
		data.encode_s16(i * 2, int(clampf(v * 0.85, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w

# The cuffs drop: the same latch and two clanks as with the wire.
func play_open(parent: Node) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = WirePickScript.make_tick(1300.0, 0.45, [0.0, 0.16, 0.24])
	p.volume_db = linear_to_db(float((GameData.load_data("cuffing")["PICK"] as Dictionary)["openVolume"]))
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
