# The cellar radio (port of src/market/radio.js). Press E: it is switched on, a short tuning sweep, and you stand in front of the
# set itself (#681): the tuning knob moves the needle over the marks of the scale, and today's bulletin sits there one item to a
# mark, typed out below; the marks after it only hiss. Text comes from news_logic.gd; numbers from data/news.json "RADIO".
# The game pauses while you are at it, Esc or E steps back and switches it off. The set: radio_set.gd; the walk: walk_up_view.gd.
# Once in many days one more line follows the first item, about your last raid (radio_knows.gd, #1134).
# Baked by tools/bake_place.gd (place_setup.json "stations" -> "radio"). The sound is synthesised here (no sound file).
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const Acoustics := preload("res://scripts/acoustics.gd")
const News := preload("res://scripts/news_logic.gd")
const Aftermath := preload("res://scripts/elevator_aftermath.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const RadioSet := preload("res://scripts/radio_set.gd")
const WalkUpView := preload("res://scripts/walk_up_view.gd")
const Knows := preload("res://scripts/radio_knows.gd")
const Static := preload("res://scripts/radio_static.gd")

@export var radio_pos := Vector3(1.9, 0.95, -1.8)  # on the school desk (place_setup.json localProps)

var is_open := false
var shown_text := ""  # whole bulletin text of the last opening (for the test)
var is_on := false
var tuned := 0        # the mark of the scale the needle is on
var _gs: Node
var _cfg: Dictionary
var _look: Dictionary
var _items: Array = []
var _set: RadioSet
var _view: WalkUpView
var _typed := 0.0
var _player: AudioStreamPlayer3D
var _bed: AudioStreamPlayer3D  # the low static under the words
var _voice: AudioStreamPlayer3D  # the recorded announcer on a mark with news; null while there is no recording
var _duck := 1.0               # the static's (and the voice's) share of its volume
var _knows := {}               # the line waiting for the first item to end (radio_knows.gd), {} = none today
var _extra := ""               # that line once it has begun to type
var _wait := 0.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_gs = get_node("/root/GameState")
	_cfg = GameData.load_data("news")["RADIO"]
	_look = GameData.load_data("radio_and_bed")["RADIO_SET"]
	_player = AudioStreamPlayer3D.new()
	_player.bus = Acoustics.world_bus()
	_player.position = radio_pos
	_player.unit_size = float(_cfg["refDistance"])
	_player.volume_db = linear_to_db(float(_cfg["sweepVolume"]))
	_player.stream = make_sweep(float(_cfg["sweepSeconds"]))
	add_child(_player)
	_bed = _extra_player(Static.stream(float(_cfg["staticSeconds"])))
	var file := String(_cfg["voiceFile"])
	if file != "" and ResourceLoader.exists(file):
		_voice = _extra_player(load(file) as AudioStream)
		_voice.finished.connect(_voice.play)  # a loop, however the file was imported
	_rng.randomize()  # not worldSeed: each player has his own
	var it := InteractableScript.new()
	it.prompt_text = "Włącz radio"
	it.max_distance = float(_cfg["interactDistance"])
	it.position = radio_pos
	it.add_box(Vector3(0.6, 0.4, 0.4))
	it.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(it)
	it.used.connect(open)
	_set = RadioSet.new()
	_set.name = "RadioSet"
	_set.position = radio_pos - Vector3(0, float(_look["caseBelow"]), 0)
	_set.rotation_degrees.y = float(_look["yawDeg"])
	add_child(_set)
	_set.build(_look, not _other_radios_away())
	_view = WalkUpView.new()
	_set.add_child(_view)
	_view.setup(_look)
	_view.focus_changed.connect(func(_id: String) -> void: _say())
	_view.left.connect(_release)

func _extra_player(stream: AudioStream) -> AudioStreamPlayer3D:
	var p := _player.duplicate() as AudioStreamPlayer3D
	p.stream = stream
	add_child(p)
	return p

# This set takes the place of the licensed pack's radio and of the box radio baked into the room from the JS game.
# True when the pack's school desk stands under it (without the pack there is nothing to stand on).
func _other_radios_away() -> bool:
	var desk := false
	var props := get_parent().get_node_or_null("LocalProps")
	if props != null:
		for p in props.get_children():
			var n := p as Node3D
			if n == null or n is StaticBody3D or Vector2(n.position.x - radio_pos.x, n.position.z - radio_pos.z).length() > 0.3:
				continue
			if n.position.y > 0.4:
				n.visible = false
			else:
				desk = true
	for n in get_parent().find_children("back_cabinet_*", "VisualInstance3D", true, false):
		if ((n as VisualInstance3D).global_transform * (n as VisualInstance3D).get_aabb()).position.y > 0.77:
			(n as Node3D).visible = false
	return desk

# Tuning sweep: a sine gliding up through hiss, 16-bit mono WAV built in code (radio.js makeSweep).
static func make_sweep(seconds: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(seconds * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 432
	for i in n:
		var t := float(i) / float(n)
		phase += TAU * (300.0 + 1800.0 * t * t) / float(rate)
		var env := sin(PI * t)
		var s := (sin(phase) * 0.25 + rng.randf_range(-1.0, 1.0) * 0.35) * env
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w

static func item_text(it: Dictionary) -> String:
	var p := String(it["headline"]) + "\n" + String(it["detail"])
	if String(it["meaning"]) != "":
		p += "\n» " + String(it["meaning"])
	if String(it["note"]) != "":
		p += "\n(" + String(it["note"]) + ")"
	return p

# Plain text of the bulletin items (each of them is typed out at its own mark of the scale).
static func bulletin_text(items: Array) -> String:
	return "\n\n".join(items.map(item_text))

func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if not is_open or k == null or not k.pressed or k.echo:
		return
	if k.physical_keycode == KEY_ESCAPE or k.is_action_pressed("interact"):
		close()
		get_viewport().set_input_as_handled()

func open(instant := false) -> void:
	if is_open or _view.is_open():
		return
	is_open = true
	_items = News.todays_bulletin(_gs).filter(func(it: Dictionary) -> bool: return not Aftermath.stale(_gs, it))
	var word := Aftermath.radio_item(_gs)  # after the launch (#868): first on the scale
	if not word.is_empty():
		_items.push_front(word)
		_gs.save_game()  # heard is heard, also after loading
	_knows = Knows.pick(_gs, _rng)
	shown_text = bulletin_text(_items)
	get_tree().paused = true
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	tuned = 0
	_switch(true)
	var controls := _set.controls()
	for c: Dictionary in controls:
		if c["id"] == "power":
			c["get"] = func() -> bool: return is_on
			c["set"] = _switch
		else:
			c["get"] = func() -> int: return tuned
			c["set"] = _tune
	_view.enter(get_parent().get_node_or_null("Player") as Node3D, controls, "scale", instant)
	_say()

func close(instant := false) -> void:
	if not is_open:
		return
	is_open = false
	_switch(false)
	_view.leave(instant)

func _release() -> void:
	get_tree().paused = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _exit_tree() -> void:
	for p: AudioStreamPlayer3D in [_bed, _voice]:
		if p != null:
			p.stop()
			p.stream = null
	if _view.is_open():
		is_open = false
		_release()

# ---- the two things you can do to it ----

func _switch(on: bool) -> void:
	is_on = on
	if on:
		Acoustics.muffle(_player, true)
		_player.play()
	else:
		_player.stop()
	_set.show_power(on)
	_tune(tuned)

func _tune(mark: float) -> void:
	tuned = int(mark)
	_typed = 0.0
	_extra = ""  # turned away: the line is gone for good
	_wait = 0.0
	_duck = 1.0
	_hum()
	_set.show_tuned(tuned, tuned < _items.size())
	_say()

# Static whenever the set is on; the recorded announcer, if there is one, only on a mark with news.
func _hum() -> void:
	_levels()
	_run(_bed, is_on)
	_run(_voice, is_on and tuned < _items.size())

func _run(p: AudioStreamPlayer3D, on: bool) -> void:
	if p == null:
		return
	if not on:
		p.stop()
	elif not p.playing:
		Acoustics.muffle(p, true)
		p.play()

func _levels() -> void:
	_bed.volume_db = linear_to_db(float(_cfg["staticBed"]) * _duck)
	if _voice != null:
		_voice.volume_db = linear_to_db(float(_cfg["voiceMurmur"]) * _duck)

# What this mark of the scale says: one item of the bulletin (the last mark takes whatever is left), or nothing.
func heard() -> String:
	if not is_on or tuned >= _items.size():
		return ""
	return bulletin_text(_items.slice(tuned) if tuned == _set.marks - 1 else [_items[tuned]])

func _say() -> void:
	if _view.caption == null:
		return
	_view.caption.lines[1].visible_characters = -1   # a half-typed text would be measured too low
	var knob := _view.screen.focused == "power"
	var foot := ("Kliknij albo Enter: %s" % ("wyłącz" if is_on else "włącz")) if knob else ("← →: kręć gałką" if is_on else "↑: włącznik")
	foot += "    Esc: odejdź"
	if not is_on:
		_view.caption.write("Radio", "Wyłączone.", foot)
		return
	var n := _items.size()
	var body := heard() if tuned < n else "Szum i trzaski. Tu dziś nikt nie nadaje."
	if _extra != "":
		body += "\n" + _extra
	_view.caption.write(String(_look["stations"][tuned]), body,
		"Wiadomość %d z %d    %s" % [tuned + 1, n, foot] if tuned < n else foot)
	_type(0.0)

# Typewriter effect; runs while paused (process_mode ALWAYS).
func _process(delta: float) -> void:
	if is_open and is_on and _view.caption != null and _view.caption.visible:
		_type(delta * float(_cfg["typeSpeed"]))
		_tell(delta)

# The other line: after the first item has been typed out and a short silence, the static sinks and it follows.
func _tell(delta: float) -> void:
	var l: Label = _view.caption.lines[1]
	var cfg: Dictionary = Knows.config()
	if not _knows.is_empty() and tuned == 0 and (_wait > 0.0 or l.visible_characters < 0):
		_wait += delta
		if _wait >= float(cfg["waitSeconds"]):
			var typed := l.text.length()
			_extra = String(_knows["text"])
			Knows.say(_gs, _knows, _rng)
			_knows = {}
			_wait = 0.0
			_typed = typed
			_say()
	var low := (_wait > 0.0 and tuned == 0) or (_extra != "" and l.visible_characters >= 0)
	_duck = move_toward(_duck, float(cfg["dip"]) if low else 1.0, delta * 2.0)
	_levels()

func _type(more: float) -> void:
	var l: Label = _view.caption.lines[1]
	_typed += more
	l.visible_characters = int(_typed) if _typed < l.text.length() else -1
